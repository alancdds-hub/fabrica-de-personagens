"""F2.3 / F2.4 — Formas de corpo e rosto (roda dentro do Blender; o formas.py chama).

Modo "criar" (F2.3):
  Abre pecas/corpo_formas.blend (ou cria a partir do corpo_careca.vrm) e põe no corpo e
  no rosto as formas (shape keys) que ainda não existem, feitas por conta (regiões dos ossos
  e do rosto). São PONTOS DE PARTIDA: o Alan abre o .blend e esculpe por cima (roteiro em
  docs/F2_ROTEIRO_FORMAS.md). Forma que já existe não é refeita (não estraga o que foi
  esculpido), a não ser com --refazer NOME[,NOME] ou --refazer todas.
  Salva o .blend, exporta pecas/corpo_formas.vrm e faz a folha pecas/previas_formas.png.

A cópia para as roupas e os cabelos fica em bl_formas_pecas.py.

Todas as formas valem de -1 a 1 (o negativo faz o contrário: cintura -1 = mais larga).
"""
from __future__ import annotations

import argparse
import math
import sys
import traceback
from pathlib import Path

import bpy
from mathutils import Vector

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


def alisar(obj: bpy.types.Object, deltas: list[Vector], voltas: int) -> list[Vector]:
    """Média com os vizinhos. Pontos repetidos na costura do UV andam juntos."""
    me = obj.data
    numero: dict[tuple, int] = {}
    de = [numero.setdefault(chave(v.co), len(numero)) for v in me.vertices]
    valor = [Vector()] * len(numero)
    for i, d in zip(de, deltas):
        valor[i] = d
    vizinhos: list[set[int]] = [set() for _ in numero]
    for e in me.edges:
        a, b = de[e.vertices[0]], de[e.vertices[1]]
        if a != b:
            vizinhos[a].add(b)
            vizinhos[b].add(a)
    for _ in range(voltas):
        valor = [v * 0.5 + sum((valor[j] for j in viz), Vector()) * (0.5 / len(viz)) if viz and v.length > 0 else v
                 for v, viz in zip(valor, vizinhos)]
    return [valor[i] for i in de]


# ----------------------------------------------------------------------------------------
# Formas do CORPO (malha Body). Cada função devolve o deslocamento de um vértice.
# Medidas em metros; o corpo do VRoid tem ~1,58 m (fem.) e ~1,74 m (masc.).
# ----------------------------------------------------------------------------------------

BRACO = ("Shoulder", "UpperArm", "LowerArm", "Hand", "Thumb", "Index", "Middle", "Ring", "Little")
EXTREMOS = ("Head", "Neck", "Hand", "Thumb", "Index", "Middle", "Ring", "Little", "Foot", "ToeBase")
BUSTO = ("Bust",)


def formas_corpo(body: bpy.types.Object, ossos: dict[str, Vector], feminino: bool) -> dict[str, list[Vector]]:
    me = body.data
    P = Pesos(body)
    normais, borda = geometria(body, 0.005, 0.02)
    z_quadril = ossos["J_Bip_L_UpperLeg"].z
    z_cintura = ossos["J_Bip_C_Spine"].z + 0.45 * (ossos["J_Bip_C_Chest"].z - ossos["J_Bip_C_Spine"].z)
    z_barriga = ossos["J_Bip_C_Spine"].z + 0.02
    y_eixo = ossos["J_Bip_C_Spine"].y
    ombro_e = ossos["J_Bip_L_UpperArm"]
    ombro_d = ossos["J_Bip_R_UpperArm"]
    z_joelho, z_tornozelo = ossos["J_Bip_L_LowerLeg"].z, ossos["J_Bip_L_Foot"].z
    x_ombro, x_cotovelo, x_punho = (abs(ossos[f"J_Bip_L_{o}"].x) for o in ("UpperArm", "LowerArm", "Hand"))
    x_biceps, x_antebraco = x_ombro + 0.52 * (x_cotovelo - x_ombro), x_cotovelo + 0.30 * (x_punho - x_cotovelo)
    # No corpo masculino o quadril alarga menos, e ombro e peito crescem mais.
    robusto = 1.0 if feminino else 1.35
    largura_quadril = 0.018 if feminino else 0.012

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

        # Perna para o lado da outra perna cresce menos, senão as coxas se atravessam.
        perna = P.de(i, "UpperLeg", "LowerLeg")
        dentro = max(0.0, -n.x * sinal(co.x)) * perna
        livre = 1.0 - 0.75 * dentro
        frente, tras = max(0.0, -n.y), max(0.0, n.y)
        radial = Vector((co.x, co.y - y_eixo, 0.0))
        radial = radial.normalized() if radial.length > 1e-6 else nada

        # Busto: cresce para fora e um pouco para a frente.
        f["corpo_busto"].append((n * 0.012 + Vector((0, -0.006, 0))) * busto * a)

        # Cintura: aperta em direção ao eixo do corpo, numa faixa em volta da cintura.
        g = sino(co.z, z_cintura, 0.065) * tronco * (1 - busto)
        f["corpo_cintura"].append(-radial * 0.016 * g * a)

        # Quadril: alarga para os lados e um pouco o bumbum.
        g = sino(co.z, z_quadril - 0.03, 0.08) * tronco
        d = Vector((sinal(co.x) * largura_quadril * suave(0.02, 0.11, abs(co.x)), tras * 0.010, 0.0))
        f["corpo_quadril"].append(d * g * livre * a)

        # Coxas: mais grossas (perna de cima), sem engrossar o joelho.
        w = P.de(i, "UpperLeg") * suave(z_joelho + 0.03, z_joelho + 0.22, co.z)
        f["corpo_coxas"].append(n * 0.013 * w * livre * a)

        # Ombros: mais largos (deltoide) em volta da junta do ombro.
        dist = min((co - ombro_e).length, (co - ombro_d).length)
        g = math.exp(-(dist / 0.075) ** 2)
        f["corpo_ombros"].append((n * 0.011 + Vector((sinal(co.x) * 0.008, 0, 0))) * robusto * g * a)

        # Braços: bíceps e antebraço cheios, cotovelo e punho finos, mãos iguais.
        w = P.de(i, "UpperArm") * (0.45 + 0.55 * sino(abs(co.x), x_biceps, 0.075))
        w += P.de(i, "LowerArm") * (0.25 + 0.6 * sino(abs(co.x), x_antebraco, 0.07))
        f["corpo_bracos"].append(n * 0.013 * w * a)

        # Peito (peitoral): frente do tórax, fora do busto.
        w = P.de(i, "Chest") * frente * (1 - busto) * tronco
        f["corpo_peito"].append(n * 0.013 * robusto * w * a)

        # Barriga: redonda, para a frente e um pouco para os lados.
        g = sino(co.z, z_barriga, 0.10 if co.z > z_barriga else 0.08) * tronco * (1 - busto)
        f["corpo_barriga"].append((Vector((0, -0.040, -0.004)) * frente + radial * 0.012 * (1 - tras)) * g * a)

        # Peso: cada região engorda o que é natural nela. Cabeça, mãos e pés não mudam.
        cheio = sino(co.z, z_barriga, 0.15)
        w = P.de(i, "Hips", "Spine", "Chest", *BUSTO) * (0.010 + 0.011 * cheio) * (1 - 0.35 * busto)
        w += P.de(i, "UpperLeg") * (0.009 + 0.010 * suave(z_joelho, z_quadril - 0.05, co.z)) * livre
        w += P.de(i, "LowerLeg") * (0.004 + 0.005 * suave(z_tornozelo + 0.08, z_tornozelo + 0.25, co.z)) * livre
        w += P.de(i, "Shoulder") * 0.007 + P.de(i, "Neck") * 0.003
        w += P.de(i, "UpperArm") * (0.008 + 0.005 * sino(abs(co.x), x_biceps, 0.09)) + P.de(i, "LowerArm") * 0.005
        barriga = frente * cheio * tronco * (1 - busto) * (1 - perna)
        f["corpo_peso"].append((n * w + Vector((0, -0.014, 0)) * barriga) * a)

    # Músculo: mistura de braços, ombros, peito e coxas.
    f["corpo_musculo"] = [b * 1.0 + o * 0.8 + p * 0.9 + x * 0.6 for b, o, p, x in zip(
        f["corpo_bracos"], f["corpo_ombros"], f["corpo_peito"], f["corpo_coxas"])]
    # As formas saem de regras por região: alisar entre vizinhos tira os degraus do meio.
    for nome in f:
        f[nome] = alisar(body, f[nome], 3)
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
        g = math.exp(-(d2 / 0.018) ** 2) * frente
        f["rosto_macas"].append(n * 0.0045 * g * a)

        # Nariz maior: ponta para a frente e mais largo.
        g = math.exp(-((co - nariz).length / 0.012) ** 2)
        f["rosto_nariz"].append(Vector((co.x * 0.35, -0.0055, 0)) * g * a)

        # Olhos maiores: aumenta em volta do centro de cada olho (de frente).
        olho = m["olho_e"] if co.x >= 0 else m["olho_d"]
        r = math.hypot(co.x - olho.x, co.z - olho.z)
        w = suave(0.036, 0.020, r) * frente * suave(0.006, 0.018, abs(co.x))  # sem repuxar o nariz
        f["rosto_olhos"].append(Vector((co.x - olho.x, 0, co.z - olho.z)) * 0.18 * w * a)
    # Sem degrau perto da orelha. Olho, nariz e maçãs não: ali cílio, íris e pele são malhas que andam juntas.
    for nome in ("rosto_mandibula", "rosto_fino", "rosto_queixo"):
        f[nome] = alisar(face, f[nome], 12)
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
    for obj, formas in ((body, formas_corpo(body, ossos, pecas.parent.name == "female")), (face, formas_rosto(face, ossos))):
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


def main() -> int:
    p = argparse.ArgumentParser()
    p.add_argument("modo", choices=["criar"])
    p.add_argument("--pecas", required=True, help="pasta personagens/<sexo>/pecas")
    p.add_argument("--refazer", default="", help="criar: formas a refazer (NOME,NOME ou 'todas')")
    p.add_argument("--sem-previa", action="store_true")
    a = p.parse_args(c.argumentos())
    try:
        r = criar(a)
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
