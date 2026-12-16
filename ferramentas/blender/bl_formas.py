"""F2.3 / F2.4 — Formas de corpo e rosto (roda dentro do Blender; o formas.py chama).

Modo "criar" (F2.3):
  Abre pecas/corpo_formas.blend (ou cria a partir do corpo_careca.vrm) e põe no corpo e
  no rosto as formas (shape keys) que ainda não existem, feitas por conta (regiões dos ossos
  e do rosto). São PONTOS DE PARTIDA: o Alan abre o .blend e esculpe por cima (roteiro em
  docs/F2_ROTEIRO_FORMAS.md). Forma que já existe não é refeita (não estraga o que foi
  esculpido), a não ser com --refazer NOME[,NOME] ou --refazer todas.
  Salva o .blend, exporta pecas/corpo_formas.vrm e faz a folha pecas/previas_formas.png.

Modo "copiar" (F2.4):
  Lê as formas do corpo_formas.vrm e copia para cada peça (roupa acompanha o corpo,
  cabelo perto do rosto acompanha o rosto). Cada ponto da peça pega o movimento do ponto
  mais perto da pele, com força menor quanto mais longe a peça estiver da pele.
  Regrava a peça (.vrm) e põe a lista de formas no .json dela.

Todas as formas valem de -1 a 1 (o negativo faz o contrário: cintura -1 = mais larga).
"""
from __future__ import annotations

import argparse
import json
import math
import sys
import time
import traceback
from pathlib import Path

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.interpolate import poly_3d_calc

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bl_comum as c  # noqa: E402

# ----------------------------------------------------------------------------------------
# Utilidades
# ----------------------------------------------------------------------------------------


def suave(a: float, b: float, x: float) -> float:
    """0 antes de a, 1 depois de b, curva suave no meio (b < a inverte)."""
    if a == b:
        return 1.0 if x >= b else 0.0
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def sino(x: float, centro: float, largura: float) -> float:
    return math.exp(-((x - centro) / largura) ** 2)


def sinal(x: float) -> float:
    return 1.0 if x >= 0 else -1.0


class Pesos:
    """Lê o peso de cada osso em cada vértice (grupos de vértices do VRoid = nomes dos ossos)."""

    def __init__(self, obj: bpy.types.Object):
        idx = {g.index: g.name for g in obj.vertex_groups}
        self.v: list[dict[str, float]] = []
        for v in obj.data.vertices:
            self.v.append({idx[g.group]: g.weight for g in v.groups if g.group in idx})

    def de(self, i: int, *trechos: str) -> float:
        """Soma dos pesos dos ossos cujo nome contém algum dos trechos."""
        return min(1.0, sum(w for n, w in self.v[i].items() if any(t in n for t in trechos)))


def chave(co: Vector) -> tuple[int, int, int]:
    return (round(co.x * 1e5), round(co.y * 1e5), round(co.z * 1e5))


def geometria(obj: bpy.types.Object, perto: float, longe: float) -> tuple[list[Vector], list[float]]:
    """Normais e atenuação de borda, juntando vértices no mesmo lugar.

    A malha do VRoid vem cortada nas costuras de UV (vértices repetidos no mesmo ponto).
    Sem juntar, cada lado da costura teria normal diferente e a costura pareceria borda,
    e a forma abriria uma rachadura ali. A atenuação é 0 só na borda de verdade
    (costura corpo/rosto, pescoço) e 1 longe dela, para não abrir buraco entre malhas."""
    me = obj.data
    k = [chave(v.co) for v in me.vertices]
    soma: dict[tuple, Vector] = {}
    for v, kv in zip(me.vertices, k):
        soma[kv] = soma.get(kv, Vector()) + v.normal
    normais = [soma[kv].normalized() for kv in k]
    contagem: dict[frozenset, int] = {}
    for p in me.polygons:
        for a, b in p.edge_keys:
            e = frozenset((k[a], k[b]))
            contagem[e] = contagem.get(e, 0) + 1
    borda = {kv for e, n in contagem.items() if n == 1 for kv in e}
    if not borda:
        return normais, [1.0] * len(me.vertices)
    kd = c.kdtree([Vector((x / 1e5, y / 1e5, z / 1e5)) for x, y, z in borda])
    return normais, [suave(perto, longe, kd.find(v.co)[2]) for v in me.vertices]


# ----------------------------------------------------------------------------------------
# Formas do CORPO (malha Body). Cada função devolve o deslocamento de um vértice.
# Medidas em metros; o corpo do VRoid tem ~1,58 m (fem.) e ~1,74 m (masc.).
# ----------------------------------------------------------------------------------------

BRACO = ("Shoulder", "UpperArm", "LowerArm", "Hand", "Thumb", "Index", "Middle", "Ring", "Little")
EXTREMOS = ("Head", "Neck", "Hand", "Thumb", "Index", "Middle", "Ring", "Little", "Foot", "ToeBase")
BUSTO = ("Bust",)


def formas_corpo(body: bpy.types.Object, ossos: dict[str, Vector]) -> dict[str, list[Vector]]:
    me = body.data
    P = Pesos(body)
    normais, borda = geometria(body, 0.005, 0.02)
    z_quadril = ossos["J_Bip_L_UpperLeg"].z
    z_cintura = ossos["J_Bip_C_Spine"].z + 0.45 * (ossos["J_Bip_C_Chest"].z - ossos["J_Bip_C_Spine"].z)
    z_barriga = ossos["J_Bip_C_Spine"].z + 0.02
    y_eixo = ossos["J_Bip_C_Spine"].y
    ombro_e = ossos["J_Bip_L_UpperArm"]
    ombro_d = ossos["J_Bip_R_UpperArm"]

    f: dict[str, list[Vector]] = {n: [] for n in (
        "corpo_busto", "corpo_cintura", "corpo_quadril", "corpo_coxas", "corpo_ombros",
        "corpo_bracos", "corpo_peito", "corpo_barriga", "corpo_peso")}
    for i, v in enumerate(me.vertices):
        co, n = v.co, normais[i]
        braco = P.de(i, *BRACO)
        tronco = 1.0 - braco
        busto = P.de(i, *BUSTO)
        a = borda[i]
        nada = Vector((0.0, 0.0, 0.0))

        # Busto: cresce para fora e um pouco para a frente.
        f["corpo_busto"].append((n * 0.012 + Vector((0, -0.006, 0))) * busto * a)

        # Cintura: aperta em direção ao eixo do corpo, numa faixa em volta da cintura.
        radial = Vector((co.x, co.y - y_eixo, 0.0))
        g = sino(co.z, z_cintura, 0.06) * tronco * (1 - busto)
        f["corpo_cintura"].append(-radial.normalized() * 0.018 * g * a if radial.length > 1e-6 else nada)

        # Quadril: alarga para os lados e um pouco o bumbum.
        g = sino(co.z, z_quadril - 0.03, 0.07) * tronco
        d = Vector((sinal(co.x) * 0.018 * suave(0.0, 0.10, abs(co.x)), max(n.y, 0.0) * 0.010, 0.0))
        f["corpo_quadril"].append(d * g * a)

        # Coxas: mais grossas (perna de cima).
        w = P.de(i, "UpperLeg") * suave(z_quadril - 0.38, z_quadril - 0.15, co.z)
        f["corpo_coxas"].append(n * 0.010 * w * a)

        # Ombros: mais largos (deltoide) em volta da junta do ombro.
        dist = min((co - ombro_e).length, (co - ombro_d).length)
        g = math.exp(-(dist / 0.07) ** 2)
        f["corpo_ombros"].append((n * 0.010 + Vector((sinal(co.x) * 0.008, 0, 0))) * g * a)

        # Braços: mais grossos (bíceps e antebraço), mãos ficam iguais.
        w = P.de(i, "UpperArm", "LowerArm")
        f["corpo_bracos"].append(n * 0.008 * w * a)

        # Peito (peitoral): frente do tórax, fora do busto.
        w = P.de(i, "Chest") * max(0.0, -n.y) * (1 - busto) * tronco
        f["corpo_peito"].append(n * 0.012 * w * a)

        # Barriga: frente da barriga para a frente.
        g = sino(co.z, z_barriga, 0.07) * max(0.0, -n.y) * tronco
        f["corpo_barriga"].append((Vector((0, -0.025, 0)) + n * 0.005) * g * a)

        # Peso: o corpo todo mais cheio (menos cabeça, pescoço, mãos e pés).
        w = 1.0 - P.de(i, *EXTREMOS)
        f["corpo_peso"].append(n * 0.012 * w * a)

    # Músculo: mistura de braços, ombros, peito e coxas.
    f["corpo_musculo"] = [b * 1.0 + o * 0.8 + p * 0.7 + x * 0.5 for b, o, p, x in zip(
        f["corpo_bracos"], f["corpo_ombros"], f["corpo_peito"], f["corpo_coxas"])]
    return f


# ----------------------------------------------------------------------------------------
# Formas do ROSTO (malha Face). Pontos de referência medidos na própria malha.
# ----------------------------------------------------------------------------------------


def marcos_rosto(face: bpy.types.Object, ossos: dict[str, Vector]) -> dict[str, Vector]:
    vs = face.data.vertices
    olho_e = ossos["J_Adj_L_FaceEye"]
    olho_d = ossos["J_Adj_R_FaceEye"]
    ze = (olho_e.z + olho_d.z) / 2
    meio = [v for v in vs if abs(v.co.x) < 0.003]
    nariz = min((v for v in meio if ze - 0.07 < v.co.z < ze - 0.015), key=lambda v: v.co.y).co.copy()
    queixo = min((v for v in meio if v.co.z < nariz.z - 0.03 and v.normal.y < -0.8),
                 key=lambda v: v.co.z).co.copy()
    boca_z = (nariz.z + queixo.z) / 2
    return {"olho_e": olho_e, "olho_d": olho_d, "ze": Vector((0, 0, ze)), "nariz": nariz,
            "queixo": queixo, "boca": Vector((0, nariz.y, boca_z))}


def formas_rosto(face: bpy.types.Object, ossos: dict[str, Vector]) -> dict[str, list[Vector]]:
    m = marcos_rosto(face, ossos)
    ze, nariz, queixo, boca_z = m["ze"].z, m["nariz"], m["queixo"], m["boca"].z
    y_olhos = m["olho_e"].y
    normais, borda = geometria(face, 0.004, 0.015)
    f: dict[str, list[Vector]] = {n: [] for n in (
        "rosto_queixo", "rosto_mandibula", "rosto_fino", "rosto_macas", "rosto_nariz", "rosto_olhos")}
    for i, v in enumerate(face.data.vertices):
        co, n = v.co, normais[i]
        a = borda[i]
        frente = suave(y_olhos + 0.03, y_olhos, co.y)  # só a parte da frente da cabeça

        # Queixo mais comprido (e um pouco para a frente).
        g = math.exp(-((co - queixo).length / 0.022) ** 2)
        f["rosto_queixo"].append(Vector((0, -0.002, -0.006)) * g * a)

        # Mandíbula mais larga: lados da parte de baixo do rosto.
        w = suave(nariz.z, boca_z, co.z) * suave(0.0, 0.045, abs(co.x)) * frente
        f["rosto_mandibula"].append(Vector((sinal(co.x) * 0.005, 0, 0)) * w * a)

        # Rosto mais fino: aperta os lados do rosto abaixo dos olhos.
        w = suave(ze - 0.01, boca_z, co.z) * frente
        f["rosto_fino"].append(Vector((-co.x * 0.12, 0, 0)) * w * a)

        # Maçãs do rosto mais altas e cheias.
        alvo_x = abs(m["olho_e"].x) + 0.022
        d2 = math.hypot(abs(co.x) - alvo_x, co.z - (ze - 0.024))
        g = math.exp(-(d2 / 0.014) ** 2) * frente
        f["rosto_macas"].append(n * 0.004 * g * a)

        # Nariz maior: ponta para a frente e mais largo.
        g = math.exp(-((co - nariz).length / 0.012) ** 2)
        f["rosto_nariz"].append(Vector((co.x * 0.25, -0.004, 0)) * g * a)

        # Olhos maiores: aumenta em volta do centro de cada olho (de frente).
        olho = m["olho_e"] if co.x >= 0 else m["olho_d"]
        r = math.hypot(co.x - olho.x, co.z - olho.z)
        w = suave(0.030, 0.016, r) * frente
        f["rosto_olhos"].append(Vector((co.x - olho.x, 0, co.z - olho.z)) * 0.12 * w * a)
    return f


# ----------------------------------------------------------------------------------------
# Criar (F2.3)
# ----------------------------------------------------------------------------------------


def por_forma(obj: bpy.types.Object, nome: str, deltas: list[Vector], refazer: bool) -> str:
    me = obj.data
    if me.shape_keys is None:
        obj.shape_key_add(name="Basis", from_mix=False)
    blocos = me.shape_keys.key_blocks
    if nome in blocos and not refazer:
        return "mantida"
    if max((d.length for d in deltas), default=0.0) < 1e-5:
        return "vazia (este corpo não tem a região)"
    k = blocos[nome] if nome in blocos else obj.shape_key_add(name=nome, from_mix=False)
    k.slider_min = -1.0
    k.slider_max = 1.0
    k.value = 0.0
    base = me.shape_keys.reference_key.data
    for i, d in enumerate(deltas):
        k.data[i].co = base[i].co + d
    return "criada" if not refazer else "refeita"


def criar(a: argparse.Namespace) -> dict:
    pecas = Path(a.pecas)
    blend = pecas / "corpo_formas.blend"
    if blend.exists():
        bpy.ops.wm.open_mainfile(filepath=str(blend))
    else:
        c.cena_vazia()
        c.importar_vrm(pecas / "corpo_careca.vrm")
    arm = c.armature()
    ossos = {b.name: b.head_local.copy() for b in arm.data.bones}
    body, face = c.corpo(), c.rosto()
    refazer = set(a.refazer.split(",")) if a.refazer else set()
    todas = "todas" in refazer
    resultado = {}
    for obj, formas in ((body, formas_corpo(body, ossos)), (face, formas_rosto(face, ossos))):
        for nome, deltas in formas.items():
            resultado[nome] = por_forma(obj, nome, deltas, todas or nome in refazer)
    bpy.ops.wm.save_as_mainfile(filepath=str(blend))
    c.exportar_vrm(pecas / "corpo_formas.vrm", arm)
    if not a.sem_previa:
        previa_formas(body, face, pecas / "previas_formas.png")
    return resultado


def previa_formas(body: bpy.types.Object, face: bpy.types.Object, saida: Path) -> None:
    """Folha: cada forma em +1 (corpo de três-quartos, rosto de perto)."""
    import bl_previa as pv
    pv.configurar_cena()
    pasta = saida.parent / "_previas_formas"
    pasta.mkdir(exist_ok=True)
    imagens = []
    cena = bpy.context.scene
    txt = None
    for obj in (body, face):
        for k in obj.data.shape_keys.key_blocks[1:]:
            if not k.name.startswith(("corpo_", "rosto_")):
                continue
            for valor in (0.0, 1.0):
                if obj is face:
                    pv.enquadrar([face], angulo=30, so_altura=True)
                    cena.camera.data.ortho_scale *= 1.2
                    cena.camera.location.z -= cena.camera.data.ortho_scale * 0.06
                else:
                    pv.enquadrar([body], angulo=35, so_altura=True)
                cam = cena.camera
                if txt is None:
                    txt = bpy.data.objects.new("rotulo", bpy.data.curves.new("rotulo", "FONT"))
                    txt.data.align_x = "CENTER"
                    mat = bpy.data.materials.new("rotulo")
                    mat.diffuse_color = (0.05, 0.05, 0.05, 1.0)
                    txt.data.materials.append(mat)
                    cena.collection.objects.link(txt)
                    txt.parent = cam
                # Rótulo preso à câmera, embaixo da imagem.
                txt.data.size = cam.data.ortho_scale * 0.05
                txt.location = (0.0, -cam.data.ortho_scale * 0.46, -1.0)
                txt.data.body = f"{k.name} {'+1' if valor else '0'}"
                k.value = valor
                arq = pasta / f"{k.name}_{int(valor)}.png"
                pv.render(arq)
                k.value = 0.0
                imagens.append(arq)
    pv.COLUNAS = 6
    pv.folha(imagens, saida)


# ----------------------------------------------------------------------------------------
# Copiar (F2.4)
# ----------------------------------------------------------------------------------------


class Fonte:
    """Uma malha do corpo com formas, pronta para consulta do ponto mais perto."""

    def __init__(self, obj: bpy.types.Object, prefixo: str, perto: float, longe: float):
        me = obj.data
        self.verts = [v.co.copy() for v in me.vertices]
        self.polys = [list(p.vertices) for p in me.polygons]
        self.bvh = BVHTree.FromPolygons(self.verts, self.polys)
        base = me.shape_keys.reference_key.data
        self.formas = {k.name: [k.data[i].co - base[i].co for i in range(len(base))]
                       for k in me.shape_keys.key_blocks[1:] if k.name.startswith(prefixo)}
        self.perto, self.longe = perto, longe

    def deslocamentos(self, ponto: Vector) -> dict[str, Vector] | None:
        loc, _, idx, dist = self.bvh.find_nearest(ponto)
        if loc is None or dist > self.longe:
            return None
        forca = 1.0 - suave(self.perto, self.longe, dist)
        poly = self.polys[idx]
        pesos = poly_3d_calc([self.verts[i] for i in poly], loc)
        return {nome: sum((d[i] * w for i, w in zip(poly, pesos)), Vector()) * forca
                for nome, d in self.formas.items()}


def ler_fontes(corpo_formas: Path) -> list[Fonte]:
    c.cena_vazia()
    c.importar_vrm(corpo_formas)
    body, face = c.corpo(), c.rosto()
    if body.data.shape_keys is None:
        raise RuntimeError("corpo_formas.vrm não tem formas (rode 'formas.py criar' antes)")
    # Roupa larga (saia, capa) fica longe da pele: segue até 15 cm, com força caindo.
    return [Fonte(body, "corpo_", 0.04, 0.15), Fonte(face, "rosto_", 0.005, 0.03)]


def copiar_uma(vrm: Path, fontes: list[Fonte], saida: Path) -> dict:
    c.cena_vazia()
    arm = c.importar_vrm(vrm)
    criadas: set[str] = set()
    for obj in c.malhas():
        me = obj.data
        acumulado: dict[str, list[Vector]] = {}
        for i, v in enumerate(me.vertices):
            for fonte in fontes:
                d = fonte.deslocamentos(v.co)
                if not d:
                    continue
                for nome, vec in d.items():
                    acumulado.setdefault(nome, [Vector()] * len(me.vertices))[i] = vec
        for nome, deltas in acumulado.items():
            if max(d.length for d in deltas) < 1e-5:
                continue
            if por_forma(obj, nome, deltas, refazer=True) != "vazia (este corpo não tem a região)":
                criadas.add(nome)
    c.exportar_vrm(saida, arm)
    return {"formas": sorted(criadas)}


def copiar(a: argparse.Namespace) -> dict:
    fontes = ler_fontes(Path(a.pecas) / "corpo_formas.vrm")
    lista = json.loads(Path(a.trabalhos).read_text(encoding="utf-8"))
    resultado = {}
    for t in lista:
        inicio = time.time()
        try:
            r = copiar_uma(Path(t["entrada"]), fontes, Path(t["saida"]))
            js = Path(t["entrada"]).with_suffix(".json")
            if js.exists() and Path(t["saida"]) == Path(t["entrada"]):
                dados = json.loads(js.read_text(encoding="utf-8"))
                dados["formas"] = r["formas"]
                c.salvar_json(js, dados)
            resultado[Path(t["entrada"]).stem] = r["formas"]
            print("RESULTADO_OK", Path(t["entrada"]).stem, len(r["formas"]), "formas",
                  round(time.time() - inicio, 1), "s", flush=True)
        except Exception as e:  # noqa: BLE001
            traceback.print_exc()
            print("RESULTADO_ERRO", Path(t["entrada"]).stem, repr(e), flush=True)
            resultado[Path(t["entrada"]).stem] = f"erro: {e!r}"
    return resultado


def main() -> int:
    p = argparse.ArgumentParser()
    p.add_argument("modo", choices=["criar", "copiar"])
    p.add_argument("--pecas", required=True, help="pasta personagens/<sexo>/pecas")
    p.add_argument("--refazer", default="", help="criar: formas a refazer (NOME,NOME ou 'todas')")
    p.add_argument("--sem-previa", action="store_true")
    p.add_argument("--trabalhos", help="copiar: JSON com lista de {entrada, saida}")
    a = p.parse_args(c.argumentos())
    try:
        r = criar(a) if a.modo == "criar" else copiar(a)
        for k, v in r.items():
            print("FORMA", k, v, flush=True)
        return 0 if not any(isinstance(v, str) and v.startswith("erro") for v in r.values()) else 1
    except Exception as e:  # noqa: BLE001
        traceback.print_exc()
        print("RESULTADO_ERRO", repr(e), flush=True)
        return 1


if __name__ == "__main__":
    codigo = main()
    sys.stdout.flush()
    import os
    os._exit(codigo)
