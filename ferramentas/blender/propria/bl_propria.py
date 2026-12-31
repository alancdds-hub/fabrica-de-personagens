"""Roda DENTRO do Blender (quem chama é gerar.py): monta a cabeça e os cabelos da base própria, exporta e fotografa.

    blender -b --python bl_propria.py -- --sexo f --saida <pasta> [--previa <foto.png>] [--cenas ...] [--exportar]
"""
from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector

AQUI = Path(__file__).resolve().parent
sys.path[:0] = [str(AQUI), str(AQUI.parent)]


# Vigia: a base própria nunca abre arquivo do VRoid (seção 6 do plano). Tentou, para tudo.
def _vigia(evento, args):
    if evento == "open" and args and isinstance(args[0], (str, bytes)):
        c = (args[0].decode(errors="replace") if isinstance(args[0], bytes) else args[0]).replace("\\", "/").lower()
        if c.endswith(".vroid") or "/personagens/female" in c or "/personagens/male" in c:
            raise RuntimeError(f"a base própria não pode abrir arquivo do VRoid: {c}")


sys.addaudithook(_vigia)

import bl_comum as c  # noqa: E402
import cabelo  # noqa: E402
import medidas  # noqa: E402
import pintura  # noqa: E402
import rosto  # noqa: E402

FRENTE_NO_BLENDER = np.array([1, -1, 1])        # a frente da pessoa é -y no Blender


def mundo(v, p):
    """Do espaço da cabeça (cm) para o do Blender (m), já na altura da pessoa."""
    return (np.asarray(v, float) * p.get("escala", 1.0) + [0, p["avanco"], p["altura_do_queixo"]]) * FRENTE_NO_BLENDER * .01


def imagem(nome, px):
    h, w = px.shape[:2]
    im = bpy.data.images.new(nome, w, h, alpha=True)
    im.pixels.foreach_set(px.astype(np.float32).ravel())      # linha 0 = embaixo, como o v do UV
    im.pack()
    return im


def para_linear(cor):
    return tuple((x / 12.92) if x <= .04045 else ((x + .055) / 1.055) ** 2.4 for x in cor)


def material(nome, im, cor, sombra, contorno=None, dois_lados=False, grosso=.0006, corte=-.05, macio=.95):
    """MToon do VRM 1.0. `cor` e `sombra` em sRGB; a sombra já vem multiplicada pela cor."""
    m = bpy.data.materials.new(nome)
    m.use_nodes = True
    e = m.vrm_addon_extension.mtoon1
    e.enabled = True
    e.alpha_mode = "OPAQUE"
    e.double_sided = dois_lados
    e.pbr_metallic_roughness.base_color_factor = (*para_linear(cor), 1)
    e.pbr_metallic_roughness.base_color_texture.index.source = im
    t = e.extensions.vrmc_materials_mtoon
    t.shade_multiply_texture.index.source = im
    t.shade_color_factor = para_linear(sombra)
    t.shading_shift_factor = corte
    t.shading_toony_factor = macio
    t.gi_equalization_factor = .9
    t.rim_lighting_mix_factor = 1.0
    t.parametric_rim_color_factor = (0, 0, 0)
    if contorno:
        t.outline_width_mode = "worldCoordinates"
        t.outline_width_factor = grosso
        t.outline_color_factor = para_linear(contorno)
        t.outline_lighting_mix_factor = 0.0
    else:
        t.outline_width_mode = "none"
    m["propria"] = json.dumps(dict(cor=cor, sombra=sombra, contorno=contorno, grosso=grosso, corte=corte, macio=macio, imagem=im.name, dois=dois_lados))
    return m


def objeto(nome, partes, materiais, p, arm):
    """Junta as partes numa malha só, com UV e normais nossas."""
    v = mundo(np.concatenate([q["v"] for q in partes]), p)
    n = np.concatenate([q["n"] for q in partes]) * FRENTE_NO_BLENDER
    uv = np.concatenate([q["uv"] for q in partes])
    f, mat, soma = [], [], 0
    for q in partes:
        f.append(np.asarray(q["f"])[:, ::-1] + soma)       # o espelho do y vira a face
        mat += [q["mat"]] * len(q["f"])
        soma += len(q["v"])
    f = np.concatenate(f)
    me = bpy.data.meshes.new(nome)
    me.from_pydata(v.tolist(), [], f.tolist())
    for m in materiais:
        me.materials.append(m)
    me.polygons.foreach_set("material_index", mat)
    me.polygons.foreach_set("use_smooth", [True] * len(f))
    camada = me.uv_layers.new(name="UVMap")
    camada.data.foreach_set("uv", uv[f.ravel()].astype(np.float32).ravel())
    me.normals_split_custom_set_from_vertices(n.tolist())
    me.update()
    ob = bpy.data.objects.new(nome, me)
    bpy.context.scene.collection.objects.link(ob)
    if arm is not None:
        ob.parent = arm
        ob.modifiers.new("Esqueleto", "ARMATURE").object = arm
    return ob


def pesar(ob, partes, osso_de):
    """Peso por parte: nome do osso, ou {osso: vetor de pesos}."""
    soma = 0
    for q in partes:
        idx = range(soma, soma + len(q["v"]))
        pesos = osso_de(q)
        if isinstance(pesos, str):
            pesos = {pesos: np.ones(len(q["v"]))}
        for osso, w in pesos.items():
            g = ob.vertex_groups.get(osso) or ob.vertex_groups.new(name=osso)
            for i, x in zip(idx, w):
                if x > .002:
                    g.add([i], float(x), "REPLACE")
        soma += len(q["v"])


# ---------------------------------------------------------------- esqueleto: 54 ossos, os mesmos em toda peça
# Eixos de repouso do humanoide do Godot (Y do osso, Z do osso, nos eixos do Godot). O osso TEM de nascer com estes eixos:
# se não, o importador guarda uma pose diferente do repouso e o olho (ou o braço) entra girado.
EIXOS = {
    "Eye": ((0, 0, 1), (0, -1, 0)), "Shoulder": ((1, 0, 0), (0, 1, 0)), "UpperArm": ((1, 0, 0), (0, -1, 0)), "LowerArm": ((1, 0, 0), (0, 0, 1)),
    "Hand": ((1, 0, 0), (0, -1, 0)), "UpperLeg": ((0, -1, 0), (0, 0, 1)), "LowerLeg": ((0, -1, 0), (0, 0, -1)), "Foot": ((0, 0, 1), (0, 1, 0)),
    "Toes": ((0, 0, 1), (0, -1, 0)), "Thumb": ((.8165, 0, .5774), (.5774, 0, -.8165)), "Dedo": ((1, 0, 0), (0, -1, 0)),
}


def eixos_do_osso(nome):
    lado = -1 if nome.startswith("Right") else 1
    curto = nome.replace("Left", "").replace("Right", "")
    for parte, chave in (("Thumb", "Thumb"), ("Index", "Dedo"), ("Middle", "Dedo"), ("Ring", "Dedo"), ("Little", "Dedo")):
        if curto.startswith(parte):
            curto = chave
    y, z = EIXOS.get(curto, ((0, 1, 0), (0, 0, 1)))
    no_blender = lambda e: Vector((e[0] * lado, -e[2], e[1]))
    return no_blender(y), no_blender(z)


def esqueleto(p, r, extras=()):
    """O corpo dá as juntas; a cabeça, o pescoço e os olhos são os do rosto. `extras` são os ossos de balanço do cabelo."""
    import bl_corpo
    lugares = {     # osso: (pai, cabeça, ponta) no espaço da cabeça (cm)
        **{k: (pai, a - [0, p["avanco"], p["altura_do_queixo"]], b - [0, p["avanco"], p["altura_do_queixo"]]) for k, (pai, a, b) in bl_corpo.juntas(p, r).items()},
        "Neck": ("UpperChest", (0, -1.9, p["osso_do_pescoco"]), (0, -1.5, 1.6)), "Head": ("Neck", (0, -1.5, 1.6), (0, -1.5, 12)),
    }
    return armar(p, r, lugares, extras)


def armar(p, r, lugares, extras=()):
    """O esqueleto a partir das juntas ({osso: (pai, cabeça, ponta)} no espaço da cabeça) e dos olhos do rosto `r`."""
    for g, s in (("Left", 1), ("Right", -1)):
        o, n = r.centro_da_iris(rosto.com_tracos(p, None), s)
        o = o - n * rosto.RAIO_DO_OLHO
        lugares[g + "Eye"] = ("Head", tuple(o), tuple(o + [0, 2, 0]))
    humanos = set(lugares)
    soltos = {nome for nome, *_ in extras}                    # os de balanço seguem a mecha
    for nome, pai, a, b in extras:
        lugares[nome] = (pai, a, b)
    dados = bpy.data.armatures.new("GeneralSkeleton")
    arm = bpy.data.objects.new("GeneralSkeleton", dados)
    bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    falta = list(lugares)
    while falta:                                               # o pai nasce antes do filho
        nome = next(k for k in falta if lugares[k][0] is None or lugares[k][0] not in falta)
        falta.remove(nome)
        pai, a, b = lugares[nome]
        eb = dados.edit_bones.new(nome)
        a, b = Vector(mundo(a, p)), Vector(mundo(b, p))
        if nome in soltos:
            eb.head, eb.tail = a, b
        else:
            y, z = eixos_do_osso(nome)
            eb.head, eb.tail = a, a + y * (b - a).length
            eb.align_roll(z)
        if pai:
            eb.parent = dados.edit_bones[pai]
    bpy.ops.object.mode_set(mode="OBJECT")
    e = c.ext(arm)
    e.spec_version = "1.0"
    hb = e.vrm1.humanoid.human_bones
    de_para = {n[0].lower() + n[1:]: n for n in humanos}
    for nome, prop in hb.human_bone_name_to_human_bone().items():
        chave = str(getattr(nome, "value", nome))
        if chave in de_para:
            prop.node.bone_name = de_para[chave]
    m = e.vrm1.meta
    m.vrm_name = f"Base própria, {p['nome']}"
    m.authors.clear()
    m.authors.add().value = "Fábrica de Personagens"
    return arm


# ---------------------------------------------------------------- busto vestido provisório: some na BP1.2
def busto(p, cores):
    f = p["sexo"] == "f"
    partes = []

    def tubo(linhas, mat, n=40):
        ang = np.linspace(0, 2 * math.pi, n + 1)
        v = np.concatenate([np.stack([rx * np.sin(ang), cy + ry * np.cos(ang), np.full(n + 1, z)], 1) for z, cy, rx, ry in linhas])
        k, i = np.meshgrid(np.arange(len(linhas) - 1), np.arange(n), indexing="ij")
        a, b, cc, d = (k * (n + 1) + i).ravel(), (k * (n + 1) + i + 1).ravel(), ((k + 1) * (n + 1) + i).ravel(), ((k + 1) * (n + 1) + i + 1).ravel()
        fs = np.concatenate([np.stack([a, cc, b], 1), np.stack([cc, d, b], 1)])
        tri = v[fs]
        fn = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
        if (fn[:, 0] * tri.mean(1)[:, 0]).sum() < 0:
            fs, fn = fs[:, ::-1], -fn
        nv = np.zeros_like(v)
        for q in range(3):
            np.add.at(nv, fs[:, q], fn)
        nv = nv.reshape(len(linhas), n + 1, 3)
        nv[:, 0] = nv[:, -1] = nv[:, 0] + nv[:, -1]
        partes.append(dict(nome="busto", v=v, f=fs, uv=np.full((len(v), 2), .5), mat=mat, n=rosto.normalizar(nv.reshape(-1, 3))))

    from superficie import curva
    k = .90 if f else 1.16
    z = np.concatenate([np.linspace(-7.6, -12, 9), np.linspace(-13, -27, 8)])
    rx = curva(-z, [(7.6, 4.6), (8.4, 6.0), (9.6, 9.6), (11, 13.4), (13, 16.0), (16, 16.8), (27, 14.8)]) * k
    ry = curva(-z, [(7.6, 4.6), (9, 5.4), (12, 6.8), (17, 8.9), (27, 9.4)]) * (1 if f else 1.12)
    sobe = 2.3 if f else 2.6                          # pescoço de adulto, sem ser comprido
    tubo([(a + sobe, -1.95 + .06 * (-a - 7.6), b, d) for a, b, d in zip(z, rx, ry)], 0)
    g = 1.04 if f else 1.24
    zz = np.linspace(-5.6, -9.2, 6)
    tubo([(a + sobe, -1.95 - .02 * i, (3.9 + .24 * i ** 1.35) * g, (4.45 + .22 * i ** 1.3) * (g * .96)) for i, a in enumerate(zz)], 1)
    tubo([(-5.6 + sobe, -1.95, 3.9 * g, 4.45 * g * .96), (-5.5 + sobe, -1.95, 3.7 * g, 4.25 * g * .96), (-7.0 + sobe, -1.95, 3.6 * g, 4.1 * g * .96)], 1)
    im = bpy.data.images.get("branca") or imagem("branca", pintura.branca())
    mats = []
    for nome, h in zip(("Provisorio_Blusa", "Provisorio_Gola"), cores):
        cor = medidas.srgb(h)
        mats.append(material(nome, im, cor, tuple(x * y for x, y in zip(cor, (.74, .72, .80))), "33222a", grosso=.0007) if False else
                    material(nome, im, cor, tuple(x * y for x, y in zip(cor, (.74, .72, .80))), (.20, .13, .16), grosso=.0007))
    return partes, mats


# ---------------------------------------------------------------- prévia que imita o MToon do Godot
LUZES = {"estudio": (15, 12), "lado": (62, 25), "alto": (-35, 58)}      # giro e altura da luz (graus)


def no_de_previa(m):
    d = json.loads(m["propria"])
    q = bpy.data.materials.new("previa_" + m.name)
    q.use_nodes = True
    nt = q.node_tree
    nt.nodes.clear()
    N = nt.nodes.new
    L = nt.links.new
    out, em, tx, geo, luz = N("ShaderNodeOutputMaterial"), N("ShaderNodeEmission"), N("ShaderNodeTexImage"), N("ShaderNodeNewGeometry"), N("ShaderNodeCombineXYZ")
    tx.image = bpy.data.images[d["imagem"]]
    luz.name = "luz"

    def conta(op, a, b=None, c_=None):
        n = N("ShaderNodeMath")
        n.operation = op
        for i, x in enumerate((a, b, c_)):
            if x is None:
                continue
            if isinstance(x, (int, float)):
                n.inputs[i].default_value = x
            else:
                L(x, n.inputs[i])
        return n.outputs[0]

    def ponto(a, b):
        n = N("ShaderNodeVectorMath")
        n.operation = "DOT_PRODUCT"
        L(a, n.inputs[0])
        L(b, n.inputs[1])
        return n.outputs["Value"]

    nl = ponto(geo.outputs["Normal"], luz.outputs[0])
    # o MToon do Godot vira a normal que aponta para longe da câmera: é daí que saem as manchas
    vira = conta("SUBTRACT", conta("MULTIPLY", conta("GREATER_THAN", ponto(geo.outputs["Normal"], geo.outputs["Incoming"]), 0.0), 2.0), 1.0)
    alto = 1 * (1 - d["macio"]) + d["corte"] * d["macio"]
    f = conta("DIVIDE", conta("SUBTRACT", conta("MULTIPLY", nl, vira), d["corte"]), alto - d["corte"])
    f = conta("MINIMUM", conta("MAXIMUM", f, 0.0), 1.0)

    def mix(fator, a, b, tipo="MIX"):
        n = N("ShaderNodeMix")
        n.data_type = "RGBA"
        n.blend_type = tipo
        if isinstance(fator, (int, float)):
            n.inputs["Factor"].default_value = fator
        else:
            L(fator, n.inputs["Factor"])
        ent = [i for i in n.inputs if i.type == "RGBA"]
        for i, x in zip(ent, (a, b)):
            if isinstance(x, tuple):
                i.default_value = (*x, 1)
            else:
                L(x, i)
        return next(o for o in n.outputs if o.type == "RGBA")

    claro, escuro = para_linear(d["cor"]), para_linear(d["sombra"])
    soma = mix(f, tuple(x * .90 + y * .287 for x, y in zip(escuro, claro)), tuple(x * 1.187 for x in claro))
    L(mix(1.0, soma, tx.outputs[0], "MULTIPLY"), em.inputs[0])
    L(em.outputs[0], out.inputs[0])
    q.use_backface_culling = not d["dois"]
    return q


def preparar_previa(objs, arm):
    sc = bpy.context.scene
    for o in objs:
        extra = []
        for i, s in enumerate(o.material_slots):
            d = json.loads(s.material["propria"])
            s.material = no_de_previa(s.material)
            extra.append(d)
        me = o.data
        n = len(me.materials)
        algum = [d for d in extra if d["contorno"]]
        if algum:
            for d in extra:
                m = bpy.data.materials.new("linha")
                m.use_nodes = True
                m.node_tree.nodes.clear()
                out = m.node_tree.nodes.new("ShaderNodeOutputMaterial")
                if d["contorno"]:
                    em = m.node_tree.nodes.new("ShaderNodeEmission")
                    em.inputs[0].default_value = (*para_linear(d["contorno"]), 1)
                    m.node_tree.links.new(em.outputs[0], out.inputs[0])
                else:
                    t = m.node_tree.nodes.new("ShaderNodeBsdfTransparent")
                    m.node_tree.links.new(t.outputs[0], out.inputs[0])
                m.use_backface_culling = True
                me.materials.append(m)
            s = o.modifiers.new("contorno", "SOLIDIFY")
            s.thickness, s.offset, s.use_flip_normals, s.use_rim, s.material_offset = algum[0]["grosso"], 1, True, False, n
    sc.render.film_transparent = False
    w = bpy.data.worlds.new("fundo")
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (.62, .66, .72, 1)
    for e in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"):
        try:
            sc.render.engine = e
            break
        except TypeError:
            pass
    sc.eevee.taa_render_samples = 16
    sc.view_settings.view_transform = "Standard"
    cam = bpy.data.cameras.new("c")
    co = bpy.data.objects.new("c", cam)
    sc.collection.objects.link(co)
    sc.camera = co
    cam.clip_start = .05
    return co


def acender(nome):
    g, h = [math.radians(x) for x in LUZES[nome]]
    d = Vector((math.sin(g) * math.cos(h), -math.cos(g) * math.cos(h), math.sin(h)))
    for m in bpy.data.materials:
        if m.name.startswith("previa_"):
            n = m.node_tree.nodes["luz"]
            for i in range(3):
                n.inputs[i].default_value = d[i]


def fotografar(co, p, arquivo, giro, alto=0.0, luz="estudio", tamanho=(420, 480), campo=.36, alvo_z=7.2, silhueta=False):
    sc = bpy.context.scene
    sc.render.film_transparent = silhueta            # a folha pinta de preto o que não é fundo
    acender(luz)
    alvo = Vector(mundo((0, -1.0, alvo_z), p))
    g, h = math.radians(giro), math.radians(alto)
    co.data.angle = math.radians(20)
    d = campo / 2 / math.tan(math.radians(10))
    co.location = alvo + Vector((math.sin(g) * math.cos(h), -math.cos(g) * math.cos(h), math.sin(h))) * d
    co.rotation_euler = (alvo - co.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.resolution_x, sc.render.resolution_y = tamanho
    sc.render.filepath = str(arquivo)
    bpy.ops.render.render(write_still=True)


def folha(arquivos, colunas, destino):
    ims = []
    for a in arquivos:
        im = bpy.data.images.load(str(a))
        w, h = im.size
        px = np.empty(w * h * 4, np.float32)
        im.pixels.foreach_get(px)
        px = px.reshape(h, w, 4)
        if "_sil" in Path(a).stem:
            px = np.concatenate([np.repeat(1 - (px[..., 3:] > .5), 3, 2), np.ones((h, w, 1))], 2)
        ims.append(px)
        bpy.data.images.remove(im)
        Path(a).unlink()
    h, w = ims[0].shape[:2]
    linhas = -(-len(ims) // colunas)
    tudo = np.ones((h * linhas, w * colunas, 4), np.float32)
    for i, px in enumerate(ims):
        y = (linhas - 1 - i // colunas) * h
        tudo[y:y + h, (i % colunas) * w:(i % colunas + 1) * w] = px
    im = bpy.data.images.new("folha", w * colunas, h * linhas)
    im.pixels.foreach_set(tudo.ravel())
    im.filepath_raw = str(destino)
    im.file_format = "PNG"
    im.save()


# ---------------------------------------------------------------- montar
def montar_rosto(p, r, arm, tracos=None, expressao=None, olhos=None):
    cores = {k: medidas.srgb(h) for k, h in p["cores"].items()}
    sombra = medidas.sombra_da_pele(cores["pele"])
    mats = [
        material(rosto.MATERIAIS[0], imagem("propria_pele", pintura.pele(p)), cores["pele"], sombra, (.36, .19, .17), grosso=.00055),
        material(rosto.MATERIAIS[1], imagem("propria_detalhe", pintura.detalhe(p)), (1, 1, 1), (.90, .88, .92), dois_lados=True),
        material(rosto.MATERIAIS[2], bpy.data.images.get("propria_iris") or imagem("propria_iris", pintura.iris(medidas.OLHOS[p["sexo"]][olhos]["iris"] if olhos else 1)), cores["olhos"], tuple(x * .92 for x in cores["olhos"])),
        material(rosto.MATERIAIS[3], bpy.data.images.get("branca") or imagem("branca", pintura.branca()), cores["sobrancelha"], tuple(x * .86 for x in cores["sobrancelha"]), dois_lados=True),
    ]
    partes = r.montar(tracos, expressao, olhos)
    ob = objeto("Face", partes, mats, p, arm)

    def osso(q):
        if q["nome"].startswith(("iris", "brilho")):
            return "LeftEye" if q["nome"].endswith("_e") else "RightEye"
        if q["nome"] == "pele":
            # da base do crânio para baixo, o pescoço; a linha acompanha o maxilar
            t = r.at[:, 1]
            w = 1 - np.clip((t - 15.6) / 2.6, 0, 1)
            w = w * w * (3 - 2 * w)
            return {"Head": w, "Neck": 1 - w}
        return "Head"

    pesar(ob, partes, osso)
    return ob, partes


def formas_no_rosto(ob, p, r, partes, tracos=False):
    base = np.concatenate([q["v"] for q in partes])
    ob.shape_key_add(name="Basis", from_mix=False)

    def por(nome, novo):
        k = ob.shape_key_add(name=nome, from_mix=False)
        k.data.foreach_set("co", mundo(novo, p).astype(np.float32).ravel())

    for nome in medidas.FORMAS_DE_EXPRESSAO:
        por(nome, np.concatenate([q["v"] for q in r.montar(None, {nome: 1.0})]))
    if tracos:
        # -1 e +1 não são o mesmo movimento ao contrário só por diferença pequena: vale a média dos dois lados
        for nome in medidas.TRACOS:
            a = np.concatenate([q["v"] for q in r.montar({nome: 1.0}, None)])
            b = np.concatenate([q["v"] for q in r.montar({nome: -1.0}, None)])
            por(nome, base + (a - b) / 2)
        # olho maior ou deslocado pede outro movimento para fechar: correção = quanto o piscar muda por unidade do traço
        for nome in medidas.CORRECOES:
            for ex in medidas.CORRECOES[nome]:
                g = [np.concatenate([q["v"] for q in r.montar({nome: s}, {ex: 1.0})]) - np.concatenate([q["v"] for q in r.montar({nome: s}, None)]) for s in (1.0, -1.0)]
                por(f"{ex}@{nome}", base + (g[0] - g[1]) / 2)
        # tipo de olho: liga ou não liga, então a diferença é exata, e a correção também
        juntas = lambda *a: np.concatenate([q["v"] for q in r.montar(*a)])
        for tipo in medidas.OLHOS[p["sexo"]]:
            nome = f"olhos_{p['sexo']}{tipo}"
            parado = juntas(None, None, tipo)
            por(nome, parado)
            for ex in medidas.EXPRESSOES_DO_OLHO:
                por(f"{ex}@{nome}", base + (juntas(None, {ex: 1.0}, tipo) - parado) - (juntas(None, {ex: 1.0}) - base))


def triangulos(ob):
    return sum(len(q.vertices) - 2 for q in ob.data.polygons)


def main():
    a = argparse.ArgumentParser()
    a.add_argument("--sexo", required=True)
    a.add_argument("--saida", required=True)
    a.add_argument("--cabelo", default="")
    a.add_argument("--previa")
    a.add_argument("--vistas", default="0,38,90,180")
    a.add_argument("--luzes", default="estudio")
    a.add_argument("--expressoes", default="", help="lista nome:peso+nome:peso separada por vírgula; vazio = neutro")
    a.add_argument("--tracos", default="", help="idem, para os traços")
    a.add_argument("--campo", type=float, default=.36)
    a.add_argument("--alvo", type=float, default=7.2)
    a.add_argument("--colunas", type=int, default=0)
    a.add_argument("--tamanho", default="420x480")
    a.add_argument("--exportar", action="store_true")
    a.add_argument("--so", default="", choices=["", "rosto", "cabelo", "roupa", "costura", "infantil"],
                   help="exportar só os rostos e os olhos, só os cabelos, só a roupa de roupa.py, só a costurada ou só o corpo e a roupa de criança")
    a.add_argument("--pecas", default="", help="com --so costura ou infantil: só estas peças, separadas por vírgula")
    a.add_argument("--feicoes", default="101", help="prévia: números de medidas.FEICOES, separados por vírgula")
    a.add_argument("--olhos", default="", help="prévia: números de medidas.OLHOS, separados por vírgula; vazio = o olho de antes")
    a.add_argument("--corpo", action="store_true", help="trabalha no corpo e na roupa (bl_corpo.py), e não no rosto e no cabelo")
    a.add_argument("--poses", default="natural", help="corpo: nomes de poses.py, separados por vírgula")
    a.add_argument("--ponto", default="", help="corpo: para onde a câmera olha, em metros, [x, y, z] do Blender")
    a.add_argument("--roupa", default="", help="corpo: vila, povo ou treino; vazio = manequim pintado")
    a.add_argument("--formas", default="", help="corpo: busto:1+quadril:-1, separadas por vírgula")
    a = a.parse_args(c.argumentos())
    p = medidas.pessoa(a.sexo)
    saida = Path(a.saida)
    saida.mkdir(parents=True, exist_ok=True)
    r = rosto.Rosto(p)
    if a.corpo:
        import bl_corpo
        return bl_corpo.main(sys.modules[__name__], a, p, r, saida)
    ler = lambda s: {q.split(":")[0]: float(q.split(":")[1]) for q in s.split("+") if q}
    if a.previa:
        casos = [(q, o, t, e) for q in a.feicoes.split(",") for o in a.olhos.split(",") for t in (a.tracos.split(",") if a.tracos else [""])
                 for e in (a.expressoes.split(",") if a.expressoes else [""])]
        fotos = []
        p101, r101 = p, r                            # o cabelo nasce sempre na feição 101 e acompanha as outras
        for i, (q, o, t, e) in enumerate(casos):
            c.cena_vazia()
            if p["feicao"] != q:
                p = medidas.pessoa(a.sexo, q)
                r = rosto.Rosto(p)
            objs = [montar_rosto(p, r, None, ler(t), ler(e), o or None)[0]]
            pb, mb = busto(p, p["cores_do_busto"])
            objs.append(objeto("Busto", pb, mb, p, None))
            if a.cabelo:
                largura = cabelo.largura_da_feicao(a.sexo, q)
                for traco, valor in ler(t).items():
                    largura[traco] = largura.get(traco, 0.0) + valor
                objs += [montar_cabelo(p101, r101, a.cabelo, None, largura)[0]]
            co = preparar_previa(objs, None)
            print("RESULTADO_TRI", {o.name: triangulos(o) for o in objs})
            for luz in a.luzes.split(","):
                for v in a.vistas.split(","):
                    preto = v.endswith("s")          # "90s": a silhueta do perfil, em preto
                    g, _, h = v.rstrip("s").partition("/")
                    fotos.append(saida / f"_{a.sexo}_{i}_{luz}_{len(fotos)}{'_sil' if preto else ''}.png")
                    fotografar(co, p, fotos[-1], float(g), float(h or 0), luz, tuple(int(x) for x in a.tamanho.split("x")), a.campo, a.alvo, preto)
        folha(fotos, a.colunas or len(a.vistas.split(",")) * (len(a.luzes.split(",")) if len(casos) > 1 else 1), a.previa)
        print("RESULTADO_FOTO", a.previa)
    if a.exportar:
        import bl_exportar
        bl_exportar.tudo(sys.modules[__name__], p, r, saida, so=a.so, pecas=a.pecas)


def montar_cabelo(p, r, nome, arm, largura=None):
    """`largura` ({traço: valor}) é só da prévia: no modelo pronto quem soma as formas é o plugin."""
    partes, mechas = cabelo.montar(p, r, nome)
    if cabelo.acompanha(nome):
        usados = {t: x for t, x in (largura or {}).items() if x and t in cabelo.LEVAM_O_CABELO}
        for q in partes:
            q["v"] = q["v"] + sum(cabelo.acompanhar(r, q["v"], t) * x for t, x in usados.items())
    cor = medidas.srgb(p["cores"]["cabelo"])
    m = material("Propria_Cabelo", bpy.data.images.get("propria_cabelo") or imagem("propria_cabelo", cabelo.textura()), cor, medidas.sombra_do_cabelo(cor),
                 tuple(x * .30 for x in cor), dois_lados=False, grosso=.0007)
    return objeto("Hair", partes, [m], p, arm), partes, mechas


main()
