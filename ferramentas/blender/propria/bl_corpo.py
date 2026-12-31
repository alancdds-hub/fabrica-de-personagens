"""Corpo e roupa dentro do Blender: monta, posa, fotografa a prévia e exporta. Quem chama é bl_propria.py (--corpo)."""
from __future__ import annotations

import base64
import json
import math
import zlib
from pathlib import Path

import bpy
import numpy as np
from mathutils import Quaternion, Vector

import cabelo
import corpo as corpo_
import medidas
import medidas_corpo
import formas_corpo
import pesos
import pintura
import pintura_roupa
import poses
import roupa

FRENTE_NO_BLENDER = np.array([1, -1, 1])


def anel_do_pescoco(p, r) -> dict:
    """A beira do pescoço do rosto (anel 20), em volta, já nas coordenadas do corpo: pontos e normais exatos."""
    q = r.montar()[0]
    i = np.nonzero(r.at[:, 1] > 19.99)[0]
    a = r.at[i, 0] % (2 * np.pi)
    i = i[np.argsort(a)]
    return dict(v=q["v"][i] + [0, p["avanco"], p["altura_do_queixo"]], n=q["n"][i], a=np.sort(a))


_feitos = {}


def novo_corpo(p, r):
    """Um corpo por pessoa e por vez: montar custa uns segundos."""
    if p["sexo"] not in _feitos:
        _feitos[p["sexo"]] = corpo_.Corpo(medidas_corpo.CORPOS[p["sexo"]], anel_do_pescoco(p, r))
    return _feitos[p["sexo"]]


def juntas(p, r) -> dict:
    """{osso: (pai, junta, ponta)} em cm, no corpo. O pescoço, a cabeça e os olhos são do rosto."""
    k = novo_corpo(p, r)
    j = {q: np.array(v, float) for q, v in k.m["juntas"].items()}
    o = {"Hips": (None, j["hips"], j["spine"]), "Spine": ("Hips", j["spine"], j["chest"]), "Chest": ("Spine", j["chest"], j["upper"]),
         "UpperChest": ("Chest", j["upper"], np.array([0, j["upper"][1], k.m["marcos"][1]]))}
    for s, l in corpo_.LADO.items():
        q = {n: v * [s, 1, 1] for n, v in j.items()}
        o[l + "Shoulder"] = ("UpperChest", q["ombro_i"], q["ombro"])
        o[l + "UpperArm"] = (l + "Shoulder", q["ombro"], q["cotovelo"])
        o[l + "LowerArm"] = (l + "UpperArm", q["cotovelo"], q["punho"])
        o[l + "Hand"] = (l + "LowerArm", q["punho"], q["punho"] + [s * k.m["mao"]["palma"], 0, 0])
        o[l + "UpperLeg"] = ("Hips", q["quadril"], q["joelho"])
        o[l + "LowerLeg"] = (l + "UpperLeg", q["joelho"], q["tornozelo"])
        o[l + "Foot"] = (l + "LowerLeg", q["tornozelo"], q["dedos_do_pe"])
        o[l + "Toes"] = (l + "Foot", q["dedos_do_pe"], q["dedos_do_pe"] + [0, 5, 0])
        for dedo, pts in k.juntas_da_mao[s].items():
            pai = l + "Hand"
            for n, nome in enumerate(("Metacarpal", "Proximal", "Distal") if dedo == "Thumb" else ("Proximal", "Intermediate", "Distal")):
                o[l + dedo + nome] = (pai, pts[n], pts[n + 1])
                pai = l + dedo + nome
    return o


def posar(arm, nome):
    """Põe uma das poses de poses.py, com o jeito do plugin: giro nos eixos da pessoa, somado ao do pai."""
    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = (1, 0, 0, 0)
    for osso, (x, y, z) in poses.ossos(nome).items():
        gx, gy, gz = [Quaternion(e, math.radians(a)) for e, a in (((1, 0, 0), x), ((0, 0, 1), y), ((0, -1, 0), z))]
        pb = arm.pose.bones[osso]
        rep = pb.bone.matrix_local.to_quaternion()
        pb.rotation_quaternion = rep.inverted() @ (gy @ gx @ gz) @ rep
    bpy.context.view_layer.update()


def objeto(nome, v, tri, uvt, mat, normais, materiais, arm=None):
    """Malha com UV por canto e normais nossas. Entra em cm, no espaço do corpo."""
    me = bpy.data.meshes.new(nome)
    f = np.asarray(tri)[:, ::-1]                       # o espelho do y vira a face
    me.from_pydata((np.asarray(v) * FRENTE_NO_BLENDER * .01).tolist(), [], f.tolist())
    for m in materiais:
        me.materials.append(m)
    me.polygons.foreach_set("material_index", np.asarray(mat, np.int32))
    me.polygons.foreach_set("use_smooth", [True] * len(f))
    camada = me.uv_layers.new(name="UVMap")
    camada.data.foreach_set("uv", np.asarray(uvt)[:, ::-1].astype(np.float32).ravel())
    me.normals_split_custom_set_from_vertices((np.asarray(normais) * FRENTE_NO_BLENDER).tolist())
    me.update()
    ob = bpy.data.objects.new(nome, me)
    bpy.context.scene.collection.objects.link(ob)
    if arm is not None:
        ob.parent = arm
        ob.modifiers.new("Esqueleto", "ARMATURE").object = arm
    return ob


def pesar(ob, pesos: dict):
    for osso, w in pesos.items():
        if w.max() > .002:
            g = ob.vertex_groups.new(name=osso)
            for i in np.nonzero(w > .002)[0]:
                g.add([int(i)], float(w[i]), "REPLACE")


def cor_lisa(bl, nome, h, contorno=(.20, .13, .16), dois=False):
    im = bpy.data.images.get("branca") or bl.imagem("branca", pintura.branca())
    cor = medidas.srgb(h)
    return bl.material(nome, im, cor, tuple(x * y for x, y in zip(cor, (.74, .72, .80))), contorno, dois_lados=dois, grosso=.0006)


def manequim(bl, p, k, arm=None, valores=None):
    """O corpo pintado de camiseta, calça e sapatilha fechadas: é assim que a silhueta se confere."""
    pele = medidas.srgb(p["cores"]["pele"])
    mats = [bl.material("pele", bpy.data.images.get("branca") or bl.imagem("branca", pintura.branca()), pele, medidas.sombra_da_pele(pele), (.36, .19, .17), grosso=.00055),
            cor_lisa(bl, "camiseta", "6f8fae"), cor_lisa(bl, "calca", "4b5160"), cor_lisa(bl, "sapato", "3a3436")]
    c = k.v[k.tri].mean(1)
    j = k.m["juntas"]
    mat = np.zeros(len(k.tri), int)
    meia_manga = j["ombro"][0] + 13
    for i, parte in enumerate(k.parte):
        if parte == "tronco":
            mat[i] = 1 if c[i, 2] > j["spine"][2] - 1 else 2
            if np.hypot(c[i, 0], c[i, 1] + 1) < (7.2 if p["sexo"] == "f" else 9) and c[i, 2] > j["ombro"][2] + .6:
                mat[i] = 0
        elif parte.startswith("braco") and abs(c[i, 0]) < meia_manga:
            mat[i] = 1
        elif parte.startswith("perna"):
            mat[i] = 2 if c[i, 2] > j["tornozelo"][2] + 1 else 3
    v, n = mover(k.v, k.normais(), k.tri, valores or {}, k)
    return objeto("Corpo", v, k.tri, k.uvt, mat, n, mats, arm)


_pecas = {}


def pecas(p, k, qual):
    """As peças prontas de um dos roupa.CONJUNTOS ("vila", "povo" ou "treino"), feitas uma vez só."""
    if (p["sexo"], qual) not in _pecas:
        _pecas[p["sexo"], qual] = [q.pronta() for q in roupa.CONJUNTOS[qual](k, p["sexo"])]
    return _pecas[p["sexo"], qual]


def mover(v, n, tri, valores, k, quadril=None):
    """Pontos e normais com as formas ligadas."""
    novo = n.copy()
    for nome, x in valores.items():
        if abs(x) > 1e-6:
            novo = novo + formas_corpo.virar(nome, v, tri, k, quadril) * x
    return formas_corpo.aplicar(valores, v, k, quadril), novo / np.maximum(np.linalg.norm(novo, axis=1, keepdims=True), 1e-9)


def material_da_pele(bl, p):
    pele = medidas.srgb(p["cores"]["pele"])
    im = bpy.data.images.get("propria_corpo") or bl.imagem("propria_corpo", pintura.pele_do_corpo())
    return bl.material("Propria_Corpo_PELE", im, pele, medidas.sombra_da_pele(pele), (.36, .19, .17), grosso=.00055)


def vestir(bl, p, k, arm, qual, valores=None):
    """O corpo, sem os triângulos que a roupa tapa, e as peças."""
    valores = valores or {}
    ps = pecas(p, k, qual)
    if qual == "povo":                             # sapato e faixa são por cima da roupa de vila
        ps = [q for q in pecas(p, k, "vila") if q.encaixe != "calcado"] + ps
    tapado = np.any([q.esconde for q in ps], 0)
    fica = ~tapado[k.tri].all(1)
    v, n = mover(k.v, k.normais(), k.tri, valores, k)
    corpo = objeto("Corpo", v, k.tri[fica], k.uvt[fica], np.zeros(int(fica.sum()), int), n, [material_da_pele(bl, p)], arm)
    pesar(corpo, pesos.do_corpo(k))
    objs = [corpo]
    for q in ps:
        v, n = mover(q.v, q.n, q.tri, valores, k, q.quadril)
        ob = objeto(q.nome, v, q.tri, q.uvt, np.zeros(len(q.tri), int), n, [material_do_pano(bl, q)], arm)
        pesar(ob, q.w)
        objs.append(ob)
    return objs


def material_do_pano(bl, q):
    im = bl.imagem("propria_" + q.nome, pintura_roupa.pintar(q))
    return bl.material(f"Propria_{q.nome}_CLOTH", im, (1, 1, 1), (.72, .70, .80), (.20, .13, .16), dois_lados=q.encaixe in ("cima", "faixa"), grosso=.0007)


def camera(co, p, arquivo, giro, bl, alto=0.0, campo=1.86, alvo=None, tamanho=(520, 940), luz="estudio", silhueta=False):
    sc = bpy.context.scene
    sc.render.film_transparent = silhueta
    bl.acender(luz)
    alvo = Vector(alvo if alvo is not None else (0, 0, (.84 if p["sexo"] == "f" else .91)))
    g, h = math.radians(giro), math.radians(alto)
    co.data.angle = math.radians(20)
    d = campo / 2 / math.tan(math.radians(10))
    co.location = alvo + Vector((math.sin(g) * math.cos(h), -math.cos(g) * math.cos(h), math.sin(h))) * d
    co.rotation_euler = (alvo - co.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.resolution_x, sc.render.resolution_y = tamanho
    sc.render.filepath = str(arquivo)
    bpy.ops.render.render(write_still=True)


def main(bl, a, p, r, saida: Path):
    import bl_comum as c
    k = novo_corpo(p, r)
    print("RESULTADO_TRI corpo", len(k.tri), "pontos", len(k.v), {q: int((k.parte == q).sum()) for q in sorted(set(k.parte))})
    if a.previa:
        fotos = []
        ler = lambda s: {(q.split(":")[0] if q.startswith("corpo_") else "corpo_" + q.split(":")[0]): float(q.split(":")[1]) for q in s.split("+") if q}
        for pose, forma in [(x, y) for y in a.formas.split(",") for x in a.poses.split(",")]:
            c.cena_vazia()
            arm = bl.esqueleto(p, r)
            objs = [bl.montar_rosto(p, r, arm)[0]]
            if a.roupa:
                objs += vestir(bl, p, k, arm, a.roupa, ler(forma))
            else:
                corpo = manequim(bl, p, k, arm, ler(forma))
                pesar(corpo, pesos.do_corpo(k))
                objs.append(corpo)
            print("RESULTADO_TRI", {o.name: bl.triangulos(o) for o in objs})
            if a.cabelo:
                objs.append(cabelo_na_cabeca(bl, p, r, a.cabelo, arm))
            posar(arm, pose)
            co = bl.preparar_previa(objs, None)
            for v in a.vistas.split(","):
                preto = v.endswith("s")
                g, _, h = v.rstrip("s").partition("/")
                fotos.append(saida / f"_{a.sexo}_{len(fotos)}{'_sil' if preto else ''}.png")
                camera(co, p, fotos[-1], float(g), bl, float(h or 0), a.campo if a.campo > .37 or a.ponto else (1.80 if a.sexo == "f" else 1.95), json.loads(a.ponto) if a.ponto else None,
                       tuple(int(x) for x in a.tamanho.split("x")), silhueta=preto)
        bl.folha(fotos, a.colunas or len(a.vistas.split(",")), a.previa)
        print("RESULTADO_FOTO", a.previa)


def cabelo_na_cabeca(bl, p, r, nome, arm):
    ob, partes, _ = bl.montar_cabelo(p, r, nome, arm)
    bl.pesar(ob, partes, lambda q: "Head")
    return ob


# ---------------------------------------------------------------- exportar
def _pontos(caminho: Path):
    """Por superfície do .vrm pronto: (material, posições em cm no nosso eixo). O exportador reparte e reordena os pontos."""
    from bl_mascara import Glb
    g = Glb(caminho)
    for malha in g.json["meshes"]:
        for q in malha["primitives"]:
            v = g.acessor(q["attributes"]["POSITION"]).astype(float) * 100
            yield g.json["materials"][q["material"]]["name"], v[:, [0, 2, 1]]


def _de_quem(p, v):
    """De que ponto nosso veio cada ponto do arquivo."""
    from mathutils.kdtree import KDTree
    t = KDTree(len(v))
    for i, q in enumerate(v):
        t.insert(q, i)
    t.balance()
    achado = [t.find(q) for q in p]
    if max(d for _, _, d in achado) > .01:
        raise RuntimeError("o arquivo exportado não bate com a malha")
    return np.array([i for _, i, _ in achado])


def _empacotar(d, giro):
    """O formato de _formas do plugin (nucleo/formas.gd): quais pontos andam, quanto, e quanto a normal muda. Em metros, eixos do Godot."""
    d, giro = d[:, [0, 2, 1]] * .01, giro[:, [0, 2, 1]]
    quais = np.nonzero((np.abs(d).max(1) >= 2e-5) | (np.abs(giro).max(1) > .004))[0]
    cru = quais.astype("<i4").tobytes()
    cru += (np.round(d[quais] * 2 ** 17) / 2 ** 17).astype("<f4").tobytes()
    cru += (np.round(giro[quais] * 2 ** 9) / 2 ** 9).astype("<f4").tobytes()
    return [len(quais), base64.b64encode(zlib.compress(cru, 9)).decode("ascii")]


def _gravar(caminho: Path, dados):
    caminho.parent.mkdir(parents=True, exist_ok=True)
    caminho.write_text(json.dumps(dados, ensure_ascii=False, separators=(",", ":")), encoding="utf-8", newline="\n")


def formas_da_peca(caminho: Path, sexo, k, v=None, tri=None, quadril=None, outras=None, solto=None):
    """_formas/<peça>.json. Sem malha (cabelo), só a posição anda. `outras` = {forma: o que cada ponto anda, em cm}.
    `solto` = quanto cada ponto de `v` acompanha o corpo (0 a 1)."""
    superficies = {}
    for material, p in _pontos(caminho):
        i = _de_quem(p, v) if v is not None else None
        if v is None and sum(len(x) for x in superficies.values()):
            continue
        guardadas = {}
        for nome, (sexos, *_) in formas_corpo.FORMAS.items():
            if sexo not in sexos:
                continue
            d = formas_corpo.andar(nome, p, k) if v is None else formas_corpo.andar_a_saia(nome, v, k, np.full(len(v), -1) if quadril is None else quadril)[i]
            n = formas_corpo.virar(nome, v, tri, k, quadril)[i] if v is not None else np.zeros_like(d)
            if solto is not None:
                d, n = d * solto[i][:, None], n * solto[i][:, None]
            if np.abs(d).max() > 2e-3:
                guardadas[nome] = _empacotar(d, n)
        for nome, andar in (outras or {}).items():
            guardadas[nome] = _empacotar(andar(p), np.zeros_like(p))
        superficies[f"{material}|{len(p)}"] = guardadas
    if any(superficies.values()):
        _gravar(caminho.parent / "_formas" / f"{caminho.stem}.json", dict(versao=1, nome=caminho.stem, superficies=superficies))
    return sorted({n for x in superficies.values() for n in x})


def mascara_da_peca(caminho: Path, q, corpo_vrm: Path, k):
    """_mascaras/<peça>.json: a pele que a peça tapa, no formato de nucleo/mascara_pele.gd."""
    _, p = next(_pontos(corpo_vrm))
    tapado = np.where(q.esconde[_de_quem(p, k.v)], -1, 0).astype("<i8")
    _gravar(caminho.parent / "_mascaras" / f"{caminho.stem}.json",
            dict(versao=1, nome=caminho.stem, tapado=base64.b64encode(tapado.tobytes()).decode("ascii"), movidos="", posicoes="", normais=""))


def formas_dos_cabelos(p, r, saida: Path):
    """O cabelo vai com o corpo (busto, ombros...) e, nos penteados novos, com a largura do rosto."""
    k = novo_corpo(p, r)
    cabeca = np.array([0, p["avanco"], p["altura_do_queixo"]])
    com_o_rosto = {t: lambda q, t=t: cabelo.acompanhar(r, q - cabeca, t) for t in cabelo.LEVAM_O_CABELO}
    for nome in [n for n, d in cabelo.LISTA.items() if d["sexo"] == p["sexo"]]:
        formas_da_peca(saida / f"{nome}.vrm", p["sexo"], k, outras=com_o_rosto if cabelo.acompanha(nome) else None)


def exportar(bl, p, r, saida: Path, so_roupa=False):
    """corpo.vrm e as peças de roupa.py, com ficha, formas e máscara de cada uma. `so_roupa`: sem refazer o corpo, que já está na pasta."""
    import bl_comum as c
    from bl_exportar import ficha, limpar_vrm
    k = novo_corpo(p, r)

    def gravar(nome, fazer, **mais):
        c.cena_vazia()
        arm = bl.esqueleto(p, r)
        ob = fazer(arm)
        caminho = saida / f"{nome}.vrm"
        c.exportar_vrm(caminho, arm)
        limpar_vrm(caminho)
        d = ficha(caminho, p, [ob], ossos=len(arm.data.bones), **mais)
        print("RESULTADO_ARQUIVO", nome, d["triangulos"], caminho.stat().st_size)
        return caminho

    def fazer_corpo(arm):
        ob = objeto("Corpo", k.v, k.tri, k.uvt, np.zeros(len(k.tri), int), k.normais(), [material_da_pele(bl, p)], arm)
        pesar(ob, pesos.do_corpo(k))
        return ob

    corpo_vrm = saida / "corpo.vrm"
    if so_roupa and not corpo_vrm.exists():
        raise RuntimeError(f"falta {corpo_vrm}: gere o corpo antes (gerar.py sem --so)")
    formas = {n: dict(nome=x[3], minimo=x[1], maximo=x[2], menos=x[4], mais=x[5]) for n, x in formas_corpo.FORMAS.items() if p["sexo"] in x[0]}
    if not so_roupa:
        corpo_vrm = gravar("corpo", fazer_corpo, formas=formas, altura=[.88, 1.12], regioes={n: [round(x, 4) for x in u] for n, u in corpo_.UV.items()},
                           partes={n: int((k.parte == n).sum()) for n in sorted(set(k.parte))}, cores=dict(pele=p["cores"]["pele"]))
        formas_da_peca(corpo_vrm, p["sexo"], k, k.v, k.tri)
    for qual in roupa.CONJUNTOS:
        for q in pecas(p, k, qual):
            def fazer_peca(arm, q=q):
                ob = objeto(q.nome, q.v, q.tri, q.uvt, np.zeros(len(q.tri), int), q.n, [material_do_pano(bl, q)], arm)
                pesar(ob, q.w)
                return ob
            caminho = gravar(q.nome, fazer_peca, encaixe=q.encaixe, uso=qual if qual != "treino" else "só conferência das formas", cores=pintura_roupa.CORES[q.nome],
                             regioes=sorted(set(q.parte.tolist())), retangulos=[dict(nome=m["nome"], uv=[round(x, 4) for x in m["ret"]]) for m in q.mapas])
            formas_da_peca(caminho, p["sexo"], k, q.v, q.tri, q.quadril)
            mascara_da_peca(caminho, q, corpo_vrm, k)
    if so_roupa:
        return
    # a pessoa inteira num .blend, para abrir e olhar (não é usado por nada)
    c.cena_vazia()
    arm = bl.esqueleto(p, r)
    bl.montar_rosto(p, r, arm)
    vestir(bl, p, k, arm, "vila")
    bpy.ops.wm.save_as_mainfile(filepath=str(saida / "corpo.blend"), check_existing=False)
