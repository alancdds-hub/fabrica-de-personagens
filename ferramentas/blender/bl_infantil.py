"""A16, parte 2 — Corpo de criança (roda dentro do Blender; o infantil.py chama isto sozinho).

  blender -b --python bl_infantil.py -- --corpo pecas/corpo_careca.vrm --sexo f --saida pecas/corpo_infantil.vrm

Criança de vila, de uns 9 anos, no mesmo esqueleto humanoide da base. O que este arquivo faz:

  - põe os ossos nas medidas de criança (MEDIDAS): 1,25 m, membros curtos, cabeça grande para o corpo. São as mesmas
    medidas para menino e menina;
  - leva junto só o que a roupa infantil deixa ver: cabeça, pescoço, mãos, antebraços e canelas. TRONCO, OMBROS,
    COXAS E PÉS NÃO EXISTEM neste corpo: ali só há roupa. Por isso o plugin nunca mostra criança sem a roupa completa;
  - arredonda um pouco o rosto (queixo mais curto, olhos um pouco maiores), igual nas expressões;
  - tira os ossos e as molas do busto.

ManequimInfantil é o boneco de costura das roupas infantis: tubos lisos feitos por conta, na memória. Nunca é gravado.
Não altera o corpo_careca.vrm.
"""
from __future__ import annotations

import argparse
import os
import sys
import time
import traceback
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bl_comum as c  # noqa: E402
import bl_molde  # noqa: E402
from bl_molde import curva, suave  # noqa: E402

VERSAO = 1
ARQUIVO = "corpo_infantil.vrm"
ALTURA = 1.25
# Lugar de cada junta (metros): x para fora e z para cima. O y (frente e costas) encolhe junto com a grossura.
MEDIDAS = {
    "C_Hips": (0, 0.640), "C_Spine": (0, 0.678), "C_Chest": (0, 0.768), "C_UpperChest": (0, 0.862),
    "C_Neck": (0, 0.980), "L_Shoulder": (0.018, 0.958), "L_UpperArm": (0.092, 0.948), "L_LowerArm": (0.254, 0.948),
    "L_Hand": (0.412, 0.948), "L_UpperLeg": (0.060, 0.612), "L_LowerLeg": (0.060, 0.356), "L_Foot": (0.060, 0.066),
    "L_ToeBase": (0.060, 0.018),
}
ALTURA_DA_CABECA = 0.236   # do queixo ao alto
PESCOCO = 0.016            # quanto o queixo fica acima da junta do pescoço
RAIO_CANELA, RAIO_ANTEBRACO, RAIO_PESCOCO = 0.0385, 0.0255, 0.0345
MAO = 0.80
FRENTE = 0.84              # encolhe o y das juntas do tronco
# Onde a pele começa e acaba (o resto é só roupa).
PELE_DO_BRACO, PELE_DA_PERNA, PELE_DO_TORNOZELO, PELE_DA_GOLA = 0.170, 0.425, 0.074, 0.930
# Meia grossura da perna e do braço do manequim, por altura (perna) e por distância do meio (braço). A pele visível é
# alisada para caber dentro disto.
PERNA = [(0.05, 0.030), (0.075, 0.0285), (0.24, 0.0425), (0.30, 0.0410), (0.356, 0.0430), (0.45, 0.0505), (0.56, 0.0570), (0.60, 0.0570)]
BRACO = [(0.055, 0.030), (0.092, 0.036), (0.17, 0.0315), (0.254, 0.0285), (0.30, 0.0285), (0.412, 0.0215), (0.425, 0.0215)]


def curto(nome: str) -> str:
    return nome.replace("J_Bip_", "")


class Ajuste:
    """Leva cada osso, e a pele presa nele, do lugar de adulto para o de criança."""

    def __init__(self, arm, corpo, rosto):
        self.velho = {b.name: np.array(b.head_local) for b in arm.data.bones}
        self.pai = {b.name: b.parent.name if b.parent else None for b in arm.data.bones}
        self.nomes = list(self.velho)
        cab = {curto(n): p for n, p in self.velho.items()}
        PR = np.array([v.co for v in rosto.data.vertices])
        PC = np.array([v.co for v in corpo.data.vertices])
        alto, queixo = PC[:, 2].max(), PR[:, 2].min()
        self.s_cabeca = ALTURA_DA_CABECA / (alto - queixo)
        cabeca = cab["C_Head"]
        z_cabeca = ALTURA - (alto - cabeca[2]) * self.s_cabeca
        # Grossura: pela medida da pele de verdade no meio da canela, do antebraço e do pescoço.
        def raio(eixo, a, b, onde, centro):
            t = a + (b - a) * onde
            outros = [i for i in range(3) if i != eixo]
            q = PC[np.abs(PC[:, eixo] - t[eixo]) < 0.012] - centro(t)
            q = q[np.linalg.norm(q[:, outros], axis=1) < 0.075][:, outros]
            return (q.max(0) - q.min(0)).mean() / 2
        perna = RAIO_CANELA / raio(2, cab["L_LowerLeg"], cab["L_Foot"], 0.35, lambda t: t)
        braco = RAIO_ANTEBRACO / raio(0, cab["L_LowerArm"], cab["L_Hand"], 0.5, lambda t: t)
        pesc = RAIO_PESCOCO / raio(2, cab["C_Neck"], cab["C_Head"], 0.45, lambda t: t)
        self.grossura = {"perna": perna, "braco": braco, "pescoco": pesc}
        novo: dict[str, np.ndarray] = {}
        escala: dict[str, np.ndarray] = {}
        zd = MEDIDAS["C_Neck"][1]
        for n in self.nomes:  # pais antes dos filhos
            k, p = curto(n), self.velho[n]
            lado = -1.0 if "_R_" in n else 1.0
            chave = k.replace("R_", "L_") if k.startswith("R_") else k
            if n == "Root":
                novo[n], escala[n] = np.zeros(3), np.ones(3)
                continue
            if k == "C_Head":
                novo[n] = np.array([0, novo["J_Bip_C_Neck"][1] + (p[1] - cab["C_Neck"][1]) * pesc, z_cabeca])
                escala[n] = np.full(3, self.s_cabeca)
                continue
            if chave in MEDIDAS:
                x, z = MEDIDAS[chave]
                if chave in ("L_LowerLeg", "L_Foot", "L_ToeBase"):
                    pai = self.pai[n]
                    y = novo[pai][1] + (p[1] - self.velho[pai][1]) * (perna if chave != "L_ToeBase" else 0.80)
                else:
                    y = p[1] * FRENTE
                novo[n] = np.array([x * lado, y, z])
            else:  # dedos e olhos: andam com o pai, encolhidos por igual
                pai = self.pai[n]
                novo[n] = novo[pai] + (p - self.velho[pai]) * escala[pai]
            if chave in ("L_Hand",) or any(s in n for s in ("Index", "Middle", "Ring", "Little", "Thumb")):
                escala[n] = np.full(3, MAO)
            elif "FaceEye" in n:
                escala[n] = np.full(3, self.s_cabeca)
            elif "Arm" in n or "Shoulder" in n:
                escala[n] = np.array([1, braco, braco])
            elif "Leg" in n:
                escala[n] = np.array([perna, perna, 1])
            elif "Foot" in n or "Toe" in n:
                escala[n] = np.full(3, 0.80)
            else:
                escala[n] = np.array([pesc, pesc, 1])
        # O comprimento de braços, pernas e pescoço vem das juntas.
        for a, b, eixo in (("UpperArm", "LowerArm", 0), ("LowerArm", "Hand", 0), ("UpperLeg", "LowerLeg", 2),
                           ("LowerLeg", "Foot", 2)):
            for s in ("L", "R"):
                na, nb = f"J_Bip_{s}_{a}", f"J_Bip_{s}_{b}"
                escala[na][eixo] = (novo[nb] - novo[na])[eixo] / (self.velho[nb] - self.velho[na])[eixo]
        escala["J_Bip_C_Neck"][2] = (z_cabeca - zd) / (cabeca[2] - cab["C_Neck"][2])
        self.novo, self.escala = novo, escala
        self.queixo = queixo
        self.olho = cab_olho(rosto)

    def levar(self, P: np.ndarray, W: np.ndarray, grupos: list[str]) -> np.ndarray:
        saida = np.zeros_like(P)
        soma = np.zeros((len(P), 1))
        for i, n in enumerate(grupos):
            if n in self.novo:
                w = W[:, i:i + 1]
                saida += w * (self.novo[n] + (P - self.velho[n]) * self.escala[n])
                soma += w
        return saida / np.maximum(soma, 1e-9)

    def rosto_de_crianca(self, P: np.ndarray) -> np.ndarray:
        """Ainda no tamanho de adulto: queixo mais curto, bochecha cheia e olhos um pouco maiores. É função do lugar,
        por isso pele do rosto, nuca, olhos e expressões andam juntos."""
        P = P.copy()
        ox, oy, oz = self.olho
        frente = suave(0.045, -0.02, P[:, 1])
        # Do olho ao queixo encolhe 13%; debaixo do queixo volta a zero na altura do pescoço.
        encurta = 0.13 * (oz - np.maximum(P[:, 2], self.queixo)).clip(0) * suave(self.queixo - 0.05, self.queixo, P[:, 2])
        P[:, 2] += encurta * suave(0.06, 0.0, P[:, 1])
        cheio = np.exp(-(((P[:, 2] - (self.queixo + 0.030)) / 0.024) ** 2)) * frente
        P[:, 0] *= 1 + 0.075 * cheio
        for lado in (1, -1):
            d = P - np.array([ox * lado, oy, oz])
            perto = suave(0.052, 0.022, np.linalg.norm(d[:, [0, 2]] * [1.0, 1.25], axis=1)) * suave(0.02, -0.02, P[:, 1])
            maior = self.maior_olho * perto
            P[:, 0] += d[:, 0] * maior * 0.6
            P[:, 2] += d[:, 2] * maior
        return P


def cab_olho(rosto) -> np.ndarray:
    """Centro do olho esquerdo, pela íris."""
    me = rosto.data
    i = next(i for i, m in enumerate(me.materials) if "EYEIRIS" in m.name.upper())
    vs = {v for p in me.polygons if p.material_index == i for v in p.vertices}
    P = np.array([me.vertices[v].co for v in vs])
    P = P[P[:, 0] > 0]
    return (P.min(0) + P.max(0)) / 2


def pesos(o) -> tuple[np.ndarray, list[str]]:
    W = np.zeros((len(o.data.vertices), len(o.vertex_groups)))
    for v in o.data.vertices:
        for g in v.groups:
            W[v.index, g.group] = g.weight
    return W, [g.name for g in o.vertex_groups]


def mover_malha(o, aj: Ajuste) -> None:
    W, grupos = pesos(o)
    chaves = o.data.shape_keys.key_blocks if o.data.shape_keys else []
    for dados in [o.data.vertices] + [k.data for k in chaves]:
        P = np.empty(len(o.data.vertices) * 3, dtype=np.float32)
        dados.foreach_get("co", P)
        Q = aj.levar(aj.rosto_de_crianca(P.reshape(-1, 3).astype(float)), W, grupos)
        dados.foreach_set("co", Q.astype(np.float32).ravel())
    o.data.update()


def recortar(o) -> int:
    """Deixa só a pele que a roupa infantil mostra."""
    bm = bmesh.new()
    bm.from_mesh(o.data)

    def fica(p) -> bool:
        x, z = abs(p.x), p.z
        if x > PELE_DO_BRACO:
            return True
        if z > PELE_DA_GOLA:
            return x < 0.062 or z > MEDIDAS["C_Neck"][1] + 0.02
        return PELE_DO_TORNOZELO < z < PELE_DA_PERNA and x < 0.13
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if not all(fica(v.co) for v in f.verts)], context="FACES")
    soltos = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=soltos, context="VERTS")
    restam = len(bm.faces)
    bm.to_mesh(o.data)
    bm.free()
    o.data.update()
    return restam


def alisar(o, aj: Ajuste) -> None:
    """Canela, antebraço e pescoço viram tubos lisos em volta do osso, um pouco mais finos que o manequim: pele neutra,
    que nunca atravessa a roupa. Perto da mão e do queixo a pele fica como está."""
    P = np.array([v.co for v in o.data.vertices])
    lado = np.where(P[:, 0] < 0, -1.0, 1.0)
    X = np.abs(P[:, 0])
    n = {k: aj.novo["J_Bip_" + k] for k in ("L_UpperLeg", "L_LowerLeg", "L_Foot", "L_LowerArm", "C_Neck")}

    def tubo_liso(quem, a, b, ca, cb, raio, quanto, so_encolhe=False):
        """a, b: as duas medidas atravessadas; ca, cb: o meio; devolve a e b no tubo."""
        r = np.maximum(np.hypot(a - ca, b - cb), 1e-6)
        alvo = np.minimum(r, raio) if so_encolhe else raio
        f = np.where(quem, 1 + (alvo / r - 1) * quanto, 1.0)
        return ca + (a - ca) * f, cb + (b - cb) * f

    z = P[:, 2]
    perna = z < 0.5
    cy = curva(z, [(n["L_Foot"][2], n["L_Foot"][1]), (n["L_LowerLeg"][2], n["L_LowerLeg"][1]), (n["L_UpperLeg"][2], n["L_UpperLeg"][1])])
    # Tira antes o quanto a panturrilha fica para trás do osso, senão o tubo sairia repuxado.
    meio = np.zeros(len(P))
    for c0 in np.linspace(0.06, 0.44, 39):
        perto = perna & (np.abs(z - c0) < 0.0101)
        if perto.any():
            q = P[perna & (np.abs(z - c0) < 0.02)]
            meio[perto] = (q[:, 1].max() + q[:, 1].min()) / 2 - cy[perto]
    P[:, 1] -= np.where(perna, meio, 0)
    X, P[:, 1] = tubo_liso(perna, X, P[:, 1], n["L_LowerLeg"][0], cy, curva(z, PERNA) - 0.0015, 1.0)
    ey, ez = n["L_LowerArm"][1], n["L_LowerArm"][2]
    braco = ~perna & (X > 0.13)
    P[:, 1], P[:, 2] = tubo_liso(braco, P[:, 1], P[:, 2], ey, ez, curva(X, BRACO) - 0.0015, suave(0.395, 0.345, X))
    pescoco = ~perna & (X < 0.11)
    fino = curva(z, [(0.90, RAIO_PESCOCO), (0.99, RAIO_PESCOCO), (1.012, 0.10)])
    X, P[:, 1] = tubo_liso(pescoco, X, P[:, 1], 0.0, n["C_Neck"][1] - 0.006, fino, 1.0, True)
    P[:, 0] = X * lado
    o.data.vertices.foreach_set("co", P.astype(np.float32).ravel())
    o.data.update()


def mover_ossos(arm, aj: Ajuste) -> None:
    molas = c.ext(arm).spring_bone1
    while len(molas.springs):
        molas.springs.remove(0)
    pontas = {b.name: np.array(b.tail_local) for b in arm.data.bones}
    bpy.context.view_layer.objects.active = arm
    with bpy.context.temp_override(active_object=arm, object=arm):
        bpy.ops.object.mode_set(mode="EDIT")
        eb = arm.data.edit_bones
        for b in list(eb):
            if b.name.startswith("J_Sec_"):  # ossos de balanço do busto
                eb.remove(b)
        for b in eb:
            b.use_connect = False
        for b in eb:
            if b.name == "Root":
                continue
            # A direção do osso não muda, só o lugar e o tamanho: assim as animações e o cabelo servem iguais.
            v = (pontas[b.name] - aj.velho[b.name]) * float(np.median(aj.escala[b.name]))
            b.head = Vector(aj.novo[b.name])
            b.tail = Vector(aj.novo[b.name] + v)
        bpy.ops.object.mode_set(mode="OBJECT")


def fazer(corpo: Path, sexo: str, saida: Path) -> dict:
    c.cena_vazia()
    arm = c.importar_vrm(corpo)
    pele, rosto = c.corpo(), c.rosto()
    aj = Ajuste(arm, pele, rosto)
    aj.maior_olho = 0.12 if sexo == "f" else 0.27  # o olho do masculino é menor: na criança os dois ficam parecidos
    mover_malha(pele, aj)
    mover_malha(rosto, aj)
    mover_ossos(arm, aj)
    faces = recortar(pele)
    alisar(pele, aj)
    W, grupos = pesos(pele)
    for o in (pele, rosto):
        for vg in [g for g in o.vertex_groups if g.name.startswith("J_Sec_")]:
            o.vertex_groups.remove(vg)
        c.remover_grupos_vazios(o)
    c.ext(arm).vrm1.meta.vrm_name = "corpo_infantil"
    P = np.array([v.co for v in rosto.data.vertices])
    dados = {
        "versao": VERSAO, "nome": "corpo_infantil", "tipo": "corpo", "sexo": sexo, "origem": "ajustada", "infantil": True,
        "procedencia": "vroid_derivada",
        "base": corpo.name, "malhas": c.resumo_cena(), "faces_de_pele": faces, "salto_mm": 0.0, "avisos": [],
        "cabeca": round(aj.s_cabeca, 5), "grossura": {k: round(float(v), 4) for k, v in aj.grossura.items()},
        "queixo": round(float(P[:, 2].min()), 4),
        "ossos_do_adulto": sorted(b for b in aj.velho if b.startswith("J_Sec_")),
        "notas": ["só cabeça, pescoço, mãos, antebraços e canelas: o resto é a roupa infantil"],
    }
    c.exportar_vrm(saida, arm)
    return dados


# ----------------------------------------------------------------------------- manequim de costura

def tubo_de(centros, raios_a, raios_b, eixo_a, eixo_b, nc=36):
    """Pontos (linhas x nc) de um tubo de seção oval."""
    a = 2 * np.pi * np.arange(nc) / nc
    return (centros[:, None] + raios_a[:, None, None] * np.sin(a)[None, :, None] * np.array(eixo_a)
            + raios_b[:, None, None] * -np.cos(a)[None, :, None] * np.array(eixo_b))


class ManequimInfantil(bl_molde.Manequim):
    """Boneco liso para costurar: tronco reto, sem forma nenhuma, igual para menino e menina. Só existe na memória:
    dele saem as medidas e os pesos dos ossos das roupas."""

    def __init__(self, caminho: Path, sexo: str):
        super().__init__(caminho, sexo)
        # A pele visível não tem todos os ossos (não há tronco): a roupa usa os do esqueleto.
        self.ossos = [b.name for b in self.arm.data.bones if b.name.startswith("J_Bip_")]
        self.tubos()
        self.de_crianca()

    def de_crianca(self) -> None:
        """As medidas que os moldes leem, iguais para menino e menina."""
        self.sexo = "m"  # os moldes não fazem diferença de corpo entre menino e menina
        self.altura = ALTURA
        self.z_virilha = 0.562
        self.z_quadril = 0.632
        self.z_cintura = 0.715

    def tubos(self) -> None:
        """O boneco liso, a partir das juntas (`cab`) e dos nomes de `ossos`. A base própria também o usa."""
        cab = self.cab
        P, F, W = [], [], []
        n = {o: i for i, o in enumerate(self.ossos)}

        def por(malha, peso):
            soma = sum(len(x) for x in P)
            nl, nc = malha.shape[:2]
            i, j = np.meshgrid(np.arange(nl - 1), np.arange(nc), indexing="ij")
            a, b = (i * nc + j).ravel() + soma, (i * nc + (j + 1) % nc).ravel() + soma
            F.append(np.concatenate([np.stack([a, b, b + nc], 1), np.stack([a, b + nc, a + nc], 1)]))
            P.append(malha.reshape(-1, 3))
            w = np.zeros((nl, nc, len(self.ossos)))
            for osso, valor in peso.items():
                w[..., n["J_Bip_" + osso]] = np.broadcast_to(valor, (nl, nc))
            W.append(w.reshape(-1, len(self.ossos)))

        z = np.linspace(0.545, 1.03, 98)
        larg = curva(z, [(0.545, 0.088), (0.60, 0.100), (0.64, 0.100), (0.72, 0.094), (0.80, 0.097), (0.88, 0.102), (0.935, 0.098),
                         (0.965, 0.070), (0.985, 0.040), (1.03, 0.033)])
        fundo = curva(z, [(0.545, 0.066), (0.60, 0.078), (0.64, 0.079), (0.72, 0.074), (0.80, 0.075), (0.88, 0.074), (0.935, 0.064),
                          (0.965, 0.050), (0.985, 0.040), (1.03, 0.034)])
        meio = curva(z, [(0.545, 0.002), (0.72, -0.004), (0.88, 0.006), (0.96, cab["C_Neck"][1] - 0.006), (1.03, cab["C_Neck"][1] - 0.004)])
        sobe = lambda a, b: suave(a, b, z)[:, None]  # noqa: E731
        p1, p2, p3, p4 = sobe(0.63, 0.70), sobe(0.73, 0.81), sobe(0.83, 0.90), sobe(0.965, 1.0)
        tronco = tubo_de(np.stack([0 * z, meio, z], 1), larg, fundo, (1, 0, 0), (0, 1, 0), 48)
        por(tronco, {"C_Hips": 1 - p1, "C_Spine": p1 * (1 - p2), "C_Chest": p2 * (1 - p3), "C_UpperChest": p3 * (1 - p4),
                     "C_Neck": p4})
        for lado, s in (("L", 1.0), ("R", -1.0)):
            ex, ey, ez = 0.0, cab["L_UpperArm"][1], cab["L_UpperArm"][2]
            x = np.linspace(0.055, 0.425, 75)
            r = curva(x, BRACO)
            meia = tubo_de(np.stack([x * s, 0 * x + ey, 0 * x + ez - 0.004 * suave(0.12, 0.06, x)], 1), r, r * 1.04, (0, s, 0), (0, 0, 1), 28)
            o1, o2, o3 = suave(0.065, 0.125, x)[:, None], suave(0.225, 0.283, x)[:, None], suave(0.39, 0.425, x)[:, None]
            por(meia, {f"{lado}_Shoulder": 1 - o1, f"{lado}_UpperArm": o1 * (1 - o2), f"{lado}_LowerArm": o2 * (1 - o3), f"{lado}_Hand": o3})
            zp = np.linspace(0.60, 0.05, 110)
            q, jo, to = cab["L_UpperLeg"], cab["L_LowerLeg"], cab["L_Foot"]
            cy = curva(zp, [(to[2], to[1]), (jo[2], jo[1]), (q[2], q[1])])
            rp = curva(zp, PERNA)
            perna = tubo_de(np.stack([0 * zp + 0.060 * s, cy, zp], 1), rp, rp, (s, 0, 0), (0, 1, 0), 36)
            c1, c2, c3 = suave(0.62, 0.55, zp)[:, None], suave(0.395, 0.317, zp)[:, None], suave(0.085, 0.055, zp)[:, None]
            por(perna, {"C_Hips": 1 - c1, f"{lado}_UpperLeg": c1 * (1 - c2), f"{lado}_LowerLeg": c2 * (1 - c3), f"{lado}_Foot": c3})
        self.P, self.F, self.W = np.concatenate(P), np.concatenate(F), np.concatenate(W)
        self.W /= np.maximum(self.W.sum(1, keepdims=True), 1e-9)
        # Normais para fora, seja qual for o lado em que o tubo foi enrolado.
        inicio = 0
        for malha, face in zip(P, F):
            centro = malha.mean(0)
            t = self.P[face]
            nrm = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
            eixo = t.mean(1) - centro
            longo = np.argmax(malha.max(0) - malha.min(0))
            eixo[:, longo] = 0
            if (nrm * eixo).sum() < 0:
                self.F[inicio:inicio + len(face)] = self.F[inicio:inicio + len(face), ::-1]
            inicio += len(face)
        self.N = np.zeros_like(self.P)
        self.bvh = BVHTree.FromPolygons(self.P.tolist(), self.F.tolist())
        self.braco = self._peso("UpperArm", "LowerArm", "Hand")
        self.sem_braco = self.braco < 0.5


def main() -> int:
    p = argparse.ArgumentParser()
    p.add_argument("--corpo", required=True)
    p.add_argument("--sexo", required=True)
    p.add_argument("--saida", required=True)
    a = p.parse_args(c.argumentos())
    inicio, saida = time.time(), Path(a.saida)
    try:
        dados = fazer(Path(a.corpo), a.sexo, saida)
        dados["segundos"] = round(time.time() - inicio, 1)
        c.salvar_json(saida.with_suffix(".json"), dados)
        print(f"RESULTADO_OK corpo_infantil {a.sexo}: {dados['faces_de_pele']} faces de pele, cabeça {dados['cabeca']}, "
              f"grossura {dados['grossura']}", flush=True)
        return 0
    except Exception as e:  # noqa: BLE001
        print("RESULTADO_ERRO corpo_infantil", repr(e), traceback.format_exc().replace("\n", " | "), flush=True)
        return 1


if __name__ == "__main__":
    codigo = main()
    sys.stdout.flush()
    os._exit(codigo)
