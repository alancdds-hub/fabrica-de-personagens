"""TODOS os números da criança da base própria, e a malha da pele que a roupa infantil deixa ver (só contas, sem Blender).

Um corpo só, neutro, igual para menino e menina: criança de vila de uns 9 anos, de 1,23 m. O que existe dele é cabeça, pescoço,
mãos, antebraços e canelas. TRONCO, OMBROS, COXAS E PÉS NÃO SÃO FEITOS: ali só há roupa, e o plugin nunca mostra criança sem a
roupa completa. Não há forma, traço nem perfil para ela.

As juntas (x, z) e as grossuras de braço e perna são as de ../bl_infantil.py, em que os moldes infantis foram desenhados.
O rosto é um só, nas medidas da cabeça feminina; só o crânio é o de cada sexo, porque é nele que os cabelos daquele sexo assentam.
Centímetros, com a frente em y positivo.
"""
from __future__ import annotations

import numpy as np

import medidas
import pesos
from bl_infantil import BRACO, MEDIDAS, PERNA
from corpo import LADO, NB, NP, PI, UV, Corpo, Costura, normais_da_malha
from superficie import EZ, NF, W, YB, YF, YS, ZB, ZF, ZS, curva, suave

VERSAO = "bp2.6"
ALTURA_DO_QUEIXO = 101.0        # o zero da cabeça; o queixo, mais curto que o de adulto, fica 1 cm acima dele
AVANCO = .95                    # quanto a cabeça fica à frente do eixo do corpo
ESCALA = {"f": 1.033, "m": .982}        # a cabeça em relação à do adulto: o alto fica na mesma altura nos dois

# O rosto, a partir da feição 101 feminina.
TRACOS = {"rosto_queixo": -.90, "rosto_fino": -.55, "rosto_macas": -.60, "rosto_mandibula": -.15}
ROSTO = dict(
    olho=dict(x=3.40, z=8.75, l=2.18, cima=2.04, baixo=1.42, inclina=.05, iris=1.92, iris_alto=1.16, iris_z=.12, iris_x=-.22, vira=.72, plano=.80,
              topo=medidas.REDONDO["topo"], base=medidas.REDONDO["base"]),
    cilio=dict(fino=.08, grosso=.28, rabo=(.30, .10), fios=0, baixo=.04, vinco=.38),
    sobrancelha=dict(x0=1.85, comp=3.40, z=11.80, arco=.50, sobe=.0, grossura=.22, ponta=.58),
    nariz=dict(z=5.75, sai=.78, largo=.58, ponte=.0, torto=.0, arrebita=.30),
    boca=dict(z=3.80, l=1.34, canto=.32, labio=.40),
    relevo=dict(orbita=.30, maca=.08, labio=.10, queixo=.06, vinco_queixo=.10, supercilio=.0, covinha=.0),
    orelha=dict(alto=5.0, largo=2.85, z=8.4, y=-.7, abre=.36),
)
SEM_MEDIDA = {"inclina", "iris_alto", "vira", "topo", "base", "fios", "ponta", "ponte", "labio", "abre"}     # razões e listas, e não centímetros
# Anéis de baixo do pescoço (frente e atrás, meia-largura, altura): ele desce liso até sumir na gola.
PESCOCO = {18: (1.55, -4.75, 3.12, -2.40), 19: (1.50, -4.75, 3.12, -4.90), 20: (1.50, -4.75, 3.15, -7.40)}
REDONDO = {10: 1.65, 11: 1.62, 12: 1.58, 13: 1.52, 14: 1.45}            # o "bico" dos anéis do queixo: baixo = queixo redondo
BOCHECHA = .38                  # o rosado, igual nos dois

# y de cada junta (as alturas e os lados estão em bl_infantil.MEDIDAS)
FRENTE = {"C_Hips": .3, "C_Spine": .6, "C_Chest": .6, "C_UpperChest": .0, "C_Neck": -1.0, "L_Shoulder": -.8, "L_UpperArm": -.8, "L_LowerArm": -.8,
          "L_Hand": -.8, "L_UpperLeg": .2, "L_LowerLeg": .0, "L_Foot": -.9, "L_ToeBase": 7.5}
MAO = dict(largo=5.3, grosso=2.0, palma=5.4, raio=.60, ponta=.45, dedos=[(1.95, 5.3, 5.0, 3.0), (.65, 5.5, 5.6, .8), (-.65, 5.35, 5.2, -1.5), (-1.88, 4.85, 4.1, -5.0)],
           polegar=dict(base=(.9, 1.27, -.45), ossos=(2.4, 2.1, 1.8), raio=(.82, .66, .48)))
# Onde há pele: canela (z) e antebraço (x). O que passa da roupa mais curta fica escondido nela.
CANELA = (42.5, 40.6, 38.7, 36.9, 35.1, 33.3, 31.4, 29.0, 26.0, 22.5, 19.0, 15.5, 12.0, 9.6, 7.4)
ANTEBRACO = (17.0, 19.0, 21.0, 22.6, 24.0, 25.4, 26.8, 28.3, 30.5, 33.0, 35.5, 38.0, 39.8, 41.2)
POR_DENTRO = .15                # a pele é mais fina que o boneco de costura: nunca atravessa a roupa
PUNHO = [(17.0, 9.0), (31.0, 9.0), (36.0, 2.10), (41.2, 1.58)]        # o braço afina até a mão


def junta(nome: str) -> np.ndarray:
    x, z = MEDIDAS[nome]
    return np.array([x * 100, FRENTE[nome], z * 100])


def pessoa(sexo: str) -> dict:
    """Os números da cabeça, no formato de medidas.pessoa, com `escala` (a cabeça é feita no tamanho da de adulto daquele sexo)."""
    p, comum = medidas.pessoa(sexo), medidas.pessoa("f")
    k = ESCALA["f"] / ESCALA[sexo]
    for traco, v in TRACOS.items():
        medidas.somar_traco(comum, traco, v)
    meu, dela = np.array(p["aneis"], float), np.array(comum["aneis"], float)
    for i, (frente, atras, largo, z) in PESCOCO.items():
        dela[i, [YF, YB, W, ZF, ZS, ZB]] = frente, atras, largo, z, z, z
        dela[i, YS] = (frente + atras) / 2
    for i, bico in REDONDO.items():
        dela[i, EZ] = bico
    dela[:, [YF, ZF, W, YS, ZS, YB, ZB]] *= k
    # Do crânio para o rosto: a frente troca entre os anéis 3 e 6 (testa), o lado e a nuca entre o 6 e o 9 (orelha).
    n = np.arange(len(meu))
    na_frente, no_lado = suave(3, 6, n), suave(6, 9, n)
    for colunas, w in (((YF, ZF, NF, EZ), na_frente), ((W, YS, ZS, YB, ZB), no_lado)):
        for c in colunas:
            meu[:, c] += (dela[:, c] - meu[:, c]) * w
    p["aneis"] = meu.tolist()
    for grupo, numeros in ROSTO.items():
        p[grupo] = {q: (v if q in SEM_MEDIDA else tuple(x * k for x in v) if isinstance(v, tuple) else v * k) for q, v in numeros.items()}
    p.update(nome="criança", feicao="infantil", desenho={}, escala=ESCALA[sexo], avanco=AVANCO, altura_do_queixo=ALTURA_DO_QUEIXO,
             pintar_como="m", bochecha=BOCHECHA)
    return p


def juntas(k: "Membros") -> dict:
    """{osso: (pai, junta, ponta)} em cm, no corpo: os mesmos 54 ossos do adulto (os olhos são do rosto)."""
    j = {n: junta(n) for n in MEDIDAS}
    alto = np.array([0, -1.5 * ESCALA["f"] + AVANCO, 1.6 * ESCALA["f"] + ALTURA_DO_QUEIXO])
    o = {"Hips": (None, j["C_Hips"], j["C_Spine"]), "Spine": ("Hips", j["C_Spine"], j["C_Chest"]), "Chest": ("Spine", j["C_Chest"], j["C_UpperChest"]),
         "UpperChest": ("Chest", j["C_UpperChest"], j["C_Neck"]), "Neck": ("UpperChest", j["C_Neck"], alto), "Head": ("Neck", alto, alto + [0, 0, 10])}
    for s, l in LADO.items():
        q = {n[2:]: v * [s, 1, 1] for n, v in j.items() if n.startswith("L_")}
        for osso, pai, a, b in (("Shoulder", "UpperChest", "Shoulder", "UpperArm"), ("UpperArm", l + "Shoulder", "UpperArm", "LowerArm"),
                                ("LowerArm", l + "UpperArm", "LowerArm", "Hand"), ("UpperLeg", "Hips", "UpperLeg", "LowerLeg"),
                                ("LowerLeg", l + "UpperLeg", "LowerLeg", "Foot"), ("Foot", l + "LowerLeg", "Foot", "ToeBase")):
            o[l + osso] = (pai, q[a], q[b])
        o[l + "Hand"] = (l + "LowerArm", q["Hand"], q["Hand"] + [s * MAO["palma"], 0, 0])
        o[l + "Toes"] = (l + "Foot", q["ToeBase"], q["ToeBase"] + [0, 4, 0])
        for dedo, pts in k.juntas_da_mao[s].items():
            pai = l + "Hand"
            for n, nome in enumerate(("Metacarpal", "Proximal", "Distal") if dedo == "Thumb" else ("Proximal", "Intermediate", "Distal")):
                o[l + dedo + nome] = (pai, pts[n], pts[n + 1])
                pai = l + dedo + nome
    return o


class Membros(Corpo):
    """Antebraços com mãos e canelas, e mais nada. As mãos são as contas de corpo.py, no tamanho de MAO."""

    def __init__(self):
        Costura.__init__(self)          # e não Corpo.__init__, que faria um tronco
        braco = junta("L_LowerArm")
        self.eixo_do_braco = braco[1:]
        self.m = dict(mao=MAO, juntas=dict(punho=tuple(junta("L_Hand")), tornozelo=tuple(junta("L_Foot"))), meio_da_mao=tuple(braco[1:]))
        self.i_anel = np.zeros(0, int)
        self.B, self.P = {}, {}
        for s in (1, -1):
            self.B[s] = np.array([self._volta_do_braco(s, x) for x in ANTEBRACO])
            self.P[s] = np.array([self._volta_da_perna(s, z) for z in CANELA])
        self._maos()
        self.v = np.array(self.v)
        self._faces()

    @staticmethod
    def meio_da_perna(z):
        return curva(z, [(junta(n)[2], junta(n)[1]) for n in ("L_Foot", "L_LowerLeg", "L_UpperLeg")])

    def _volta_do_braco(self, s, x):
        y, z = self.eixo_do_braco
        r = min(float(curva(x / 100, BRACO)) * 100 - POR_DENTRO, float(np.interp(x, *zip(*PUNHO))))
        fino = 1 - .22 * float(suave(30, 41, x))            # o punho é mais largo que alto, como a palma
        return [self._novo([s * x, y - np.sin(t) * r, z + np.cos(t) * r * fino]) for t in -PI / 4 + 2 * PI * np.arange(NB) / NB]

    def _volta_da_perna(self, s, z):
        r, a = float(curva(z / 100, PERNA)) * 100 - POR_DENTRO, PI / 2 + (np.arange(NP) - 8) * 2 * PI / NP
        return [self._novo([s * (junta("L_LowerLeg")[0] + np.sin(q) * r), float(self.meio_da_perna(z)) + np.cos(q) * r, z]) for q in a]

    def _faces(self):
        for s, l in ((1, "e"), (-1, "d")):
            self._grade(self.B[s], "braco_" + l, UV["braco_" + l], 10)
            self._grade(self.P[s], "perna_" + l, UV["perna_" + l], 18)
            self._faces_da_mao(s, "mao_" + l)
        self.tri, self.uvt, self.parte = np.array(self.tri), np.array(self.uvt), np.array(self.parte)
        self._virar_para_fora()

    def rumo(self, p, h=.05):
        """Para fora do osso: quem pergunta é _virar_para_fora."""
        fora = p - np.stack([p[:, 0], np.full(len(p), self.eixo_do_braco[0]), np.full(len(p), self.eixo_do_braco[1])], 1)
        perna = p[:, 2] < CANELA[0] + 1
        meio = np.stack([np.sign(p[:, 0]) * junta("L_LowerLeg")[0], self.meio_da_perna(p[:, 2]), p[:, 2]], 1)
        return np.where(perna[:, None], p - meio, fora)

    def normais(self, v=None, calma=1):
        return normais_da_malha(self.v if v is None else v, self.tri, calma)

    def pesos(self) -> dict[str, np.ndarray]:
        w = {o: np.zeros(len(self.v)) for o in pesos.OSSOS}
        x, z = np.abs(self.v[:, 0]), self.v[:, 2]
        perna = z < CANELA[0] + 1
        cotovelo, punho = suave(22.5, 28.3, x), suave(38.6, 41.8, x)
        coxa = suave(31.7, 39.5, z)
        for s, l in LADO.items():
            lado = self.v[:, 0] * s > 0
            braco, dela = lado & ~perna, lado & perna
            w[l + "UpperArm"], w[l + "LowerArm"], w[l + "Hand"] = braco * (1 - cotovelo), braco * cotovelo * (1 - punho), braco * cotovelo * punho
            w[l + "UpperLeg"], w[l + "LowerLeg"] = dela * coxa, dela * (1 - coxa)
        pesos.das_maos(self, w)
        return pesos.limitar(w)
