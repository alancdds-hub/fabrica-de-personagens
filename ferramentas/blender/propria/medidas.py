"""TODOS os números da base própria. Mudar a cara de alguém é mudar um número daqui e rodar gerar.py.

Proporções escolhidas à mão por nós. Na versão 2 do rosto (bp1.1b) o VRoid serviu de molde de forma: os números de
medir_molde.py foram lidos numa tabela e mudados de propósito (docs/PROPORCOES_ROSTO.md). Centímetros, com o queixo em z = 0.
Colunas dos anéis: frente (y, z) | lado (meia-largura, y, z) | atrás (y, z) | quadrado da frente | bico do queixo.
"bico" alto = rosto em V; baixo = maxilar quadrado.
"""
from __future__ import annotations

import copy

from superficie import EZ, W, YF, ZF, ZS

VERSAO = "bp1.1b"

ANEIS_F = [
    [-1.30, 20.90, 0.25, -1.60, 20.90, -1.90, 20.90, 2.00, 1.00],   # 0
    [1.90, 20.40, 3.35, -1.60, 20.45, -5.20, 20.32, 2.00, 1.00],   # 1
    [4.90, 19.00, 5.80, -1.60, 19.00, -7.85, 18.83, 2.05, 1.00],   # 2
    [6.75, 17.00, 7.10, -1.60, 17.00, -9.45, 16.76, 2.10, 1.00],   # 3
    [7.62, 15.00, 7.56, -1.60, 15.00, -9.98, 14.71, 2.15, 1.00],   # 4
    [7.80, 13.30, 7.60, -1.60, 13.45, -10.02, 12.80, 2.20, 1.00],   # 5
    [7.52, 11.60, 7.50, -1.50, 12.00, -9.80, 10.90, 2.30, 1.10],   # 6
    [7.08, 9.75, 7.34, -1.40, 10.50, -9.35, 9.25, 2.35, 1.30],   # 7
    [7.14, 7.95, 7.22, -1.30, 9.10, -8.70, 7.85, 2.32, 1.55],   # 8
    [7.55, 6.10, 7.02, -1.15, 7.75, -8.00, 6.65, 2.28, 1.75],   # 9
    [7.82, 4.45, 6.70, -1.05, 6.50, -7.45, 5.60, 2.20, 1.85],   # 10
    [7.52, 2.75, 6.30, -1.00, 5.55, -6.75, 4.65, 2.12, 2.00],   # 11
    [6.98, 1.20, 5.85, -0.95, 4.80, -6.15, 3.75, 2.05, 2.10],   # 12
    [6.25, 0.22, 5.28, -0.95, 4.10, -5.65, 2.85, 2.00, 2.10],   # 13
    [4.90, -0.05, 4.62, -1.10, 3.45, -5.25, 1.85, 2.00, 1.85],   # 14
    [3.30, 0.12, 3.95, -1.35, 2.35, -4.98, 0.75, 2.00, 1.50],   # 15
    [2.15, -0.25, 3.45, -1.50, 0.75, -4.80, -0.45, 2.00, 1.30],   # 16
    [1.75, -1.20, 3.22, -1.55, -0.85, -4.76, -1.45, 2.00, 1.00],   # 17
    [1.62, -2.35, 3.18, -1.60, -2.20, -4.82, -2.60, 2.00, 1.00],   # 18
    [1.66, -3.65, 3.38, -1.75, -3.45, -5.10, -3.75, 2.00, 1.00],   # 19
    [1.95, -5.10, 3.90, -1.90, -4.85, -5.70, -5.10, 2.00, 1.00],   # 20
]

ANEIS_M = [
    [-1.30, 22.00, 0.25, -1.60, 22.00, -1.90, 22.00, 2.00, 1.00],   # 0
    [2.00, 21.52, 3.35, -1.60, 21.52, -5.30, 21.45, 2.00, 1.00],   # 1
    [5.05, 20.10, 5.75, -1.60, 20.10, -8.05, 19.94, 2.10, 1.00],   # 2
    [6.95, 18.10, 7.05, -1.60, 18.10, -9.62, 17.85, 2.20, 1.00],   # 3
    [7.70, 15.90, 7.45, -1.60, 15.90, -10.25, 15.57, 2.30, 1.00],   # 4
    [7.88, 14.00, 7.47, -1.60, 14.08, -10.25, 13.50, 2.35, 1.00],   # 5
    [7.75, 12.50, 7.36, -1.50, 12.72, -10.02, 11.80, 2.42, 1.10],   # 6
    [7.18, 10.60, 7.18, -1.40, 11.10, -9.58, 10.15, 2.42, 1.30],   # 7
    [7.25, 8.75, 7.08, -1.30, 9.65, -9.00, 8.75, 2.40, 1.55],   # 8
    [7.58, 6.80, 6.96, -1.15, 8.25, -8.40, 7.50, 2.36, 1.80],   # 9
    [7.75, 4.95, 6.78, -1.05, 7.00, -7.95, 6.40, 2.32, 2.00],   # 10
    [7.60, 3.05, 6.68, -1.00, 5.95, -7.35, 5.40, 2.28, 2.30],   # 11
    [7.36, 1.40, 6.44, -0.95, 5.05, -6.85, 4.45, 2.30, 2.50],   # 12
    [6.85, 0.26, 5.94, -0.95, 3.90, -6.45, 3.45, 2.35, 2.65],   # 13
    [5.45, -0.05, 5.30, -1.15, 3.50, -6.20, 2.35, 2.10, 2.00],   # 14
    [3.85, 0.12, 4.60, -1.45, 2.35, -6.05, 1.15, 2.05, 1.60],   # 15
    [2.75, -0.30, 4.35, -1.65, 0.75, -5.98, -0.15, 2.00, 1.30],   # 16
    [2.30, -1.45, 4.28, -1.75, -0.95, -6.00, -1.55, 2.00, 1.00],   # 17
    [2.15, -3.00, 4.38, -1.85, -2.70, -6.15, -3.05, 2.00, 1.00],   # 18
    [2.20, -4.70, 4.75, -2.00, -4.40, -6.55, -4.65, 2.00, 1.00],   # 19
    [2.55, -6.30, 5.50, -2.15, -5.95, -7.20, -6.20, 2.00, 1.00],   # 20
]

FEMININO = dict(
    sexo="f", nome="feminino", aneis=ANEIS_F,
    altura_do_queixo=139.7,          # pessoa de 1,61 m; o pescoço encurtou 1,4 cm (BP1.3) e a emenda ficou no mesmo lugar
    osso_do_pescoco=-4.0,
    # olho: centro, meia-largura, altura para cima e para baixo, inclinação, íris; vira = quanto a íris olha para o lado da pele (0 a 1)
    olho=dict(x=3.30, z=9.30, l=2.22, cima=1.90, baixo=1.34, inclina=0.13, iris=1.70, iris_alto=1.18, iris_z=0.16, iris_x=-0.22, vira=.95),
    cilio=dict(fino=0.08, grosso=0.42, rabo=(0.62, 0.40), fios=2, baixo=0.05, vinco=0.42),
    sobrancelha=dict(x0=1.65, comp=4.10, z=12.15, arco=0.62, sobe=0.05, grossura=0.20, ponta=0.55),
    # nariz: altura da ponta, quanto sai, largura, dorso cheio (0 = curvo e arrebitado, 1 = reto), arrebita
    nariz=dict(z=5.95, sai=1.28, largo=0.66, ponte=0.12, torto=0.0, arrebita=0.18),
    boca=dict(z=3.60, l=1.66, canto=0.30, labio=0.75),
    relevo=dict(orbita=0.34, maca=0.20, labio=0.17, queixo=0.10, vinco_queixo=0.16, supercilio=0.0, covinha=0.10),
    orelha=dict(alto=5.3, largo=3.0, z=8.6, y=-0.7, abre=0.36),
    avanco=1.3, cores_do_busto=("e9e2d3", "5d7a86"),
    cores=dict(pele="f7dcc8", olhos="3f9d8f", cabelo="8a4258", sobrancelha="6d3545"),
)

MASCULINO = dict(
    sexo="m", nome="masculino", aneis=ANEIS_M,
    altura_do_queixo=154.0,          # pessoa de 1,76 m: 8 cabeças
    osso_do_pescoco=-5.4,
    olho=dict(x=3.38, z=10.35, l=2.12, cima=1.54, baixo=1.00, inclina=0.13, iris=1.50, iris_alto=1.14, iris_z=0.12, iris_x=-0.20, vira=.95),
    cilio=dict(fino=0.08, grosso=0.30, rabo=(0.42, 0.12), fios=0, baixo=0.035, vinco=0.36),
    sobrancelha=dict(x0=1.35, comp=4.45, z=11.90, arco=0.46, sobe=0.66, grossura=0.37, ponta=0.62),
    nariz=dict(z=6.45, sai=1.58, largo=0.74, ponte=0.80, torto=0.0, arrebita=0.10),
    boca=dict(z=3.95, l=1.98, canto=0.20, labio=0.45),
    relevo=dict(orbita=0.44, maca=0.20, labio=0.14, queixo=0.16, vinco_queixo=0.20, supercilio=0.22, covinha=0.24),
    orelha=dict(alto=5.8, largo=3.2, z=9.4, y=-0.8, abre=0.34),
    avanco=1.6, cores_do_busto=("7f8f6b", "5b4636"),
    cores=dict(pele="ecc3a0", olhos="6f8f7a", cabelo="7a5c44", sobrancelha="4f3a2d"),
)

PESSOAS = {"f": FEMININO, "m": MASCULINO}

# ------------------------------------------------------------------ feições (BP2.1): cada uma é uma peça de rosto
# "101" é o rosto aprovado, sem mudança nenhuma: as receitas antigas dependem dele. As outras partem dele com `tracos` (os de TRACOS,
# somados na medida) e com os números trocados de cada grupo. O cabelo segue os traços de largura (cabelo.acompanhar), menos os três
# primeiros penteados, em que maçã acima de uns .5 fura as mechas do lado. O pescoço (anéis 16 a 20) e os ossos são os mesmos em todas.
# "desenho" é o que pintura.py acrescenta na pele, de 0 a 1: lado do nariz, narinas, filtro, maçã, sulco, olheira, órbita e queixo.
FEICOES = {
    "f": {
        "101": dict(rotulo="Serena"),
        "102": dict(rotulo="Delicada", tracos={"rosto_fino": .55, "rosto_queixo": -.30, "rosto_macas": -.10},
                    olho=dict(x=3.24, z=9.15), nariz=dict(z=6.05, sai=1.05, largo=.56, arrebita=.32), boca=dict(z=3.55, l=1.36, canto=.34, labio=.95),
                    sobrancelha=dict(z=12.20, arco=.82, sobe=-.10, grossura=.15, comp=3.80), desenho=dict(narinas=.35)),
        "103": dict(rotulo="Marcante", tracos={"rosto_mandibula": .55, "rosto_macas": .75, "rosto_queixo": .15},
                    olho=dict(x=3.36, z=9.40), nariz=dict(z=5.80, sai=1.50, largo=.70, ponte=.80, arrebita=.06), boca=dict(z=3.55, l=2.00, canto=.20, labio=1.05),
                    sobrancelha=dict(z=11.95, arco=.42, sobe=.55, grossura=.27, comp=4.30), relevo=dict(labio=.24, covinha=.18),
                    desenho=dict(lado_do_nariz=.40, narinas=.45, maca=.45, filtro=.35)),
        "104": dict(rotulo="Redonda", tracos={"rosto_fino": -.60, "rosto_queixo": -.55, "rosto_macas": -.35, "rosto_mandibula": .35},
                    olho=dict(x=3.44, z=9.10), nariz=dict(z=5.95, sai=1.08, largo=.86, ponte=.02, arrebita=.24), boca=dict(z=3.45, l=1.58, canto=.38, labio=1.00),
                    sobrancelha=dict(x0=1.85, z=12.00, arco=.70, sobe=-.32, grossura=.23, comp=3.50), relevo=dict(labio=.22, covinha=0.0),
                    desenho=dict(narinas=.45)),
        "105": dict(rotulo="Nobre", tracos={"rosto_fino": .30, "rosto_queixo": .45, "rosto_macas": .35},
                    olho=dict(x=3.22, z=9.55), nariz=dict(z=5.75, sai=1.58, largo=.60, ponte=1.10, arrebita=-.04), boca=dict(z=3.40, l=1.74, canto=.10, labio=.70),
                    sobrancelha=dict(z=12.45, arco=.95, sobe=.30, grossura=.17, comp=4.35), relevo=dict(covinha=.20),
                    desenho=dict(lado_do_nariz=.50, narinas=.40, maca=.35, olheira=.30, filtro=.30)),
        "106": dict(rotulo="Alegre", tracos={"rosto_macas": .55, "rosto_queixo": -.45, "rosto_fino": .15, "rosto_mandibula": -.20},
                    olho=dict(x=3.40, z=9.30), nariz=dict(z=6.15, sai=1.12, largo=.72, ponte=.10, arrebita=.36), boca=dict(z=3.60, l=1.92, canto=.46, labio=.85),
                    sobrancelha=dict(x0=1.70, z=12.35, arco=.92, sobe=.08, grossura=.19, comp=3.95), relevo=dict(labio=.18, covinha=.24),
                    desenho=dict(narinas=.40, maca=.20, sulco=.15)),
        "107": dict(rotulo="Severa", tracos={"rosto_queixo": .55, "rosto_mandibula": .35, "rosto_fino": .20},
                    olho=dict(x=3.26, z=9.35), nariz=dict(z=5.60, sai=1.46, largo=.66, ponte=.95, arrebita=.02), boca=dict(z=3.35, l=1.60, canto=.02, labio=.62),
                    sobrancelha=dict(x0=1.35, z=11.80, arco=.30, sobe=.72, grossura=.22, comp=4.45), relevo=dict(covinha=.10, labio=.18),
                    desenho=dict(lado_do_nariz=.55, narinas=.45, maca=.50, sulco=.25, olheira=.40, filtro=.40)),
    },
    "m": {
        "101": dict(rotulo="Simples (o de antes)"),
        "102": dict(rotulo="Sereno", tracos={"rosto_macas": .25, "rosto_mandibula": .10},
                    nariz=dict(largo=.78, sai=1.62), boca=dict(l=1.95, labio=.75), sobrancelha=dict(grossura=.35, arco=.50), relevo=dict(labio=.20),
                    desenho=dict(lado_do_nariz=.70, narinas=.70, filtro=.50, maca=.55, olheira=.45, orbita=.60, queixo=.50)),
        "103": dict(rotulo="Bruto", tracos={"rosto_mandibula": .75, "rosto_macas": .40, "rosto_fino": -.25},
                    olho=dict(x=3.34, z=10.15), nariz=dict(z=6.20, sai=1.70, largo=1.00, ponte=.95, arrebita=.0), boca=dict(z=3.80, l=2.25, canto=.02, labio=.70),
                    sobrancelha=dict(x0=1.10, z=11.45, arco=.22, sobe=.62, grossura=.48, comp=4.70), relevo=dict(supercilio=.42, covinha=.34, labio=.20),
                    desenho=dict(lado_do_nariz=.85, narinas=.85, filtro=.50, maca=.80, sulco=.55, olheira=.50, orbita=.90, queixo=.85)),
        "104": dict(rotulo="Fino", tracos={"rosto_fino": .62, "rosto_mandibula": -.10, "rosto_queixo": .10},
                    olho=dict(x=3.26, z=10.15), nariz=dict(z=6.50, sai=1.40, largo=.60, ponte=.55, arrebita=.20), boca=dict(z=3.90, l=1.66, canto=.24, labio=.85),
                    sobrancelha=dict(x0=1.45, z=12.05, arco=.62, sobe=.40, grossura=.25, comp=4.20), relevo=dict(supercilio=.10, labio=.20),
                    desenho=dict(lado_do_nariz=.50, narinas=.55, filtro=.40, maca=.35, orbita=.35, queixo=.25)),
        "105": dict(rotulo="Bonachão", tracos={"rosto_fino": -.90, "rosto_queixo": -.50, "rosto_macas": -.20},
                    olho=dict(x=3.52, z=10.10), nariz=dict(z=6.30, sai=1.62, largo=1.12, ponte=.35, arrebita=.22), boca=dict(z=3.80, l=2.20, canto=.42, labio=1.00),
                    sobrancelha=dict(x0=1.60, z=12.10, arco=.70, sobe=.02, grossura=.42, comp=4.00), relevo=dict(covinha=.05, labio=.22),
                    desenho=dict(lado_do_nariz=.45, narinas=.75, filtro=.40, maca=.20, sulco=.60, olheira=.30, orbita=.35, queixo=.40)),
        "106": dict(rotulo="Nobre", tracos={"rosto_queixo": .60, "rosto_macas": .40, "rosto_fino": .30},
                    olho=dict(x=3.28, z=10.50), nariz=dict(z=6.05, sai=1.92, largo=.70, ponte=1.20, arrebita=-.05), boca=dict(z=3.75, l=1.86, canto=.06, labio=.55),
                    sobrancelha=dict(x0=1.30, z=12.15, arco=.72, sobe=.80, grossura=.30, comp=4.55), relevo=dict(supercilio=.30, covinha=.36),
                    desenho=dict(lado_do_nariz=.80, narinas=.60, filtro=.45, maca=.90, sulco=.35, olheira=.55, orbita=.75, queixo=.55)),
        "107": dict(rotulo="Jovial", tracos={"rosto_queixo": -.35, "rosto_macas": .40, "rosto_mandibula": -.30, "rosto_fino": .10},
                    olho=dict(x=3.42, z=10.05), nariz=dict(z=6.60, sai=1.35, largo=.80, ponte=.25, arrebita=.34), boca=dict(z=3.95, l=2.12, canto=.44, labio=.75),
                    sobrancelha=dict(x0=1.55, z=12.35, arco=.78, sobe=.18, grossura=.31, comp=4.10), relevo=dict(supercilio=.08, covinha=.22, labio=.18),
                    desenho=dict(lado_do_nariz=.40, narinas=.60, filtro=.40, maca=.25, sulco=.25, orbita=.30, queixo=.30)),
        "108": dict(rotulo="Calejado", tracos={"rosto_mandibula": .45, "rosto_queixo": .35, "rosto_macas": .65, "rosto_fino": .10},
                    olho=dict(x=3.30, z=10.30), nariz=dict(z=6.05, sai=1.82, largo=.92, ponte=1.10, arrebita=-.02), boca=dict(z=3.60, l=2.05, canto=-.06, labio=.60),
                    sobrancelha=dict(x0=1.25, z=11.70, arco=.35, sobe=.35, grossura=.40, comp=4.50), relevo=dict(supercilio=.38, covinha=.20, labio=.16),
                    desenho=dict(lado_do_nariz=.90, narinas=.70, filtro=.50, maca=.95, sulco=.75, olheira=.80, orbita=.95, queixo=.70)),
    },
}

# ------------------------------------------------------------------ tipos de olho (BP2.1): servem em qualquer feição
# Cada um troca números do olho e do cílio e tem um desenho de íris (pintura.iris). O lugar do olho (x, z) é da feição.
# "topo" e "base" são o contorno das pálpebras (rosto.TOPO e BASE). "plano" traz o canto de fora do olho para a frente (cm) e "vira"
# menor deixa a íris mais de frente: é o que mantém aberto, no três quartos, o olho do outro lado do rosto.
REDONDO = dict(topo=[(0, .02), (.05, .40), (.16, .76), (.32, .97), (.48, 1.0), (.66, .96), (.83, .74), (.95, .36), (1, .05)],
               base=[(0, -.02), (.07, .34), (.22, .78), (.45, 1.0), (.66, .97), (.84, .68), (.96, .28), (1, -.05)])
PUXADO = dict(topo=[(0, .02), (.07, .28), (.20, .62), (.40, .90), (.60, 1.0), (.78, .92), (.91, .62), (.97, .28), (1, .05)],
              base=[(0, -.02), (.10, .30), (.28, .74), (.46, .98), (.64, .90), (.84, .50), (.96, .16), (1, -.05)])
CAIDO = dict(topo=[(0, .02), (.05, .30), (.16, .70), (.33, .97), (.50, .99), (.69, .82), (.85, .52), (.96, .20), (1, .05)],
             base=[(0, -.02), (.09, .18), (.27, .56), (.52, .90), (.74, 1.0), (.89, .72), (.97, .26), (1, -.05)])
OLHOS = {
    "f": {
        "101": dict(rotulo="Amendoado", iris=1, olho=dict(vira=.72, plano=.80)),
        "102": dict(rotulo="Redondo", iris=2, olho=dict(vira=.72, plano=.80, l=2.12, cima=2.12, baixo=1.52, inclina=.05, iris=1.90, iris_alto=1.16, iris_z=.12, **REDONDO),
                    cilio=dict(grosso=.38, rabo=(.46, .30), vinco=.38)),
        "103": dict(rotulo="Puxado", iris=3, olho=dict(vira=.72, plano=.85, l=2.34, cima=1.56, baixo=1.05, inclina=.19, iris=1.50, iris_alto=1.16, iris_z=.12, **PUXADO),
                    cilio=dict(grosso=.44, rabo=(.80, .42), vinco=.34)),
        "104": dict(rotulo="Caído", iris=4, olho=dict(vira=.72, plano=.80, l=2.26, cima=1.68, baixo=1.36, inclina=-.02, iris=1.62, iris_alto=1.16, iris_z=.08, **CAIDO),
                    cilio=dict(grosso=.38, rabo=(.60, .02), vinco=.46)),
    },
    "m": {
        "101": dict(rotulo="Amendoado", iris=1, olho=dict(vira=.72, plano=.80), cilio=dict(grosso=.34, baixo=.055)),
        "102": dict(rotulo="Redondo", iris=2, olho=dict(vira=.72, plano=.80, l=2.04, cima=1.78, baixo=1.22, inclina=.05, iris=1.66, iris_z=.10, **REDONDO),
                    cilio=dict(grosso=.30, rabo=(.32, .10), baixo=.055)),
        "103": dict(rotulo="Puxado", iris=3, olho=dict(vira=.72, plano=.85, l=2.24, cima=1.20, baixo=.78, inclina=.17, iris=1.28, iris_z=.10, **PUXADO),
                    cilio=dict(grosso=.36, rabo=(.56, .20), baixo=.055, vinco=.30)),
        "104": dict(rotulo="Caído", iris=4, olho=dict(vira=.72, plano=.80, l=2.16, cima=1.32, baixo=1.02, inclina=-.02, iris=1.42, iris_z=.06, **CAIDO),
                    cilio=dict(grosso=.32, rabo=(.44, -.02), baixo=.06, vinco=.42)),
    },
}

# ------------------------------------------------------------------ expressões: 20 formas, com nomes nossos
# Cada forma muda números do olho (por lado), da sobrancelha e da boca. Quem usa: rosto.py.
FORMAS_DE_EXPRESSAO = {
    "olho_piscar_e": dict(olho=dict(fecha=1.0), lado=1),
    "olho_piscar_d": dict(olho=dict(fecha=1.0), lado=-1),
    "olho_sorrindo": dict(olho=dict(sorri=1.0), macas=0.35),
    "olho_arregalado": dict(olho=dict(abre=1.0)),
    "olho_semicerrado": dict(olho=dict(semi=1.0)),
    "olho_bravo": dict(olho=dict(bravo=1.0)),
    "olho_triste": dict(olho=dict(triste=1.0)),
    "sobrancelha_sobe": dict(sobr=dict(dz=0.95, arco=0.15)),
    "sobrancelha_desce": dict(sobr=dict(dz=-0.55)),
    "sobrancelha_triste": dict(sobr=dict(dentro=0.85, fora=-0.40)),
    "sobrancelha_brava": dict(sobr=dict(dentro=-0.95, fora=0.45, junta=0.30)),
    "boca_a": dict(boca=dict(l=0.92, cima=0.42, baixo=1.65, canto=-0.05, desce=0.75)),
    "boca_i": dict(boca=dict(l=1.18, cima=0.22, baixo=0.42, canto=0.12, desce=0.10)),
    "boca_u": dict(boca=dict(l=0.48, cima=0.30, baixo=0.42, canto=-0.05, bico=0.45, desce=0.15)),
    "boca_e": dict(boca=dict(l=1.05, cima=0.32, baixo=0.85, canto=0.05, desce=0.35)),
    "boca_o": dict(boca=dict(l=0.62, cima=0.55, baixo=1.15, canto=-0.10, bico=0.25, desce=0.55)),
    "boca_sorriso": dict(boca=dict(l=1.28, canto=0.62), macas=0.30),
    "boca_triste": dict(boca=dict(l=0.88, canto=-0.58)),
    "boca_cerrada": dict(boca=dict(l=1.05, cima=0.20, baixo=0.24, canto=-0.22, dentes=1.0)),
    "boca_rindo": dict(boca=dict(l=1.30, cima=0.12, baixo=1.75, canto=0.72, desce=0.60), macas=0.45),
}

# ------------------------------------------------------------------ traços do bonito ao feio (seção 3.2 do plano)
# Valem de -1 a 1. "aneis" = quanto a meia-largura (w), a frente (z) ou o avanço (y) muda, por número do anel.
TRACOS = {
    "rosto_fino": dict(w={7: -.10, 8: -.25, 9: -.42, 10: -.52, 11: -.50, 12: -.45, 13: -.38, 14: -.30}, menos="largo", mais="fino"),
    "rosto_mandibula": dict(w={8: .10, 9: .28, 10: .46, 11: .55, 12: .52, 13: .42, 14: .25}, ez={10: -.4, 11: -.6, 12: -.7, 13: -.6, 14: -.4},
                            zs={10: -.2, 11: -.35, 12: -.4, 13: -.3, 14: -.15}, menos="delicada", mais="pesada"),
    "rosto_queixo": dict(zf={10: 0, 11: -.45, 12: -.95, 13: -1.2, 14: -1.1, 15: -.6}, yf={11: .12, 12: .42, 13: .50, 14: .40}, menos="curto", mais="comprido"),
    "rosto_macas": dict(maca=.55, w={7: .15, 8: .26, 9: .16, 10: -.12, 11: -.16}, menos="lisas", mais="salientes"),
    "rosto_nariz": dict(nariz=dict(sai=1.05, largo=.42, ponte=.50, z=-.32), menos="pequeno", mais="grande"),
    "rosto_nariz_torto": dict(nariz=dict(torto=.95, ponte=.30), menos="para a direita", mais="para a esquerda"),
    "rosto_olhos": dict(olho=dict(l=.32, cima=.46, baixo=.30, iris=.26), menos="pequenos", mais="grandes"),
    "rosto_olhos_distancia": dict(olho=dict(x=.44), sobr=dict(x0=.38), menos="juntos", mais="afastados"),
    "rosto_olhos_inclinacao": dict(olho=dict(inclina=.18), menos="caídos", mais="puxados"),
    "rosto_boca": dict(boca=dict(l=.62), menos="pequena", mais="larga"),
    "rosto_sobrancelha": dict(sobr=dict(grossura=.17, dz=-.12), menos="fina", mais="grossa"),
    "rosto_assimetria": dict(torto=1.3, menos="para um lado", mais="para o outro"),
    "rosto_orelhas": dict(orelha=dict(abre=.42, alto=.5), menos="coladas", mais="de abano"),
}


# Traço que muda o olho muda também quanto a pálpebra anda para fechar: estas formas ganham uma correção.
CORRECOES = {
    "rosto_olhos": ("olho_piscar_e", "olho_piscar_d", "olho_sorrindo", "olho_semicerrado"),
    "rosto_assimetria": ("olho_piscar_e", "olho_piscar_d"),
}


# O tipo de olho muda o contorno, então toda expressão do olho ganha uma correção para cada tipo.
EXPRESSOES_DO_OLHO = tuple(nome for nome, d in FORMAS_DE_EXPRESSAO.items() if "olho" in d)


def pessoa(sexo: str, feicao: str = "101") -> dict:
    """Os números de uma feição. O "101" sai igual aos blocos FEMININO e MASCULINO."""
    p = copy.deepcopy(PESSOAS[sexo])
    f = FEICOES[sexo][feicao]
    for nome, valor in f.get("tracos", {}).items():
        somar_traco(p, nome, valor)
    for grupo in ("olho", "nariz", "boca", "sobrancelha", "relevo"):
        p[grupo].update(f.get(grupo, {}))
    p["feicao"], p["desenho"] = feicao, dict(f.get("desenho", {}))
    return p


def somar_traco(p: dict, nome: str, v: float) -> None:
    """Soma `v` vezes o traço nos números de `p` (anéis, nariz, olho...)."""
    t = TRACOS[nome]
    for chave, col in (("w", W), ("zf", ZF), ("yf", YF), ("zs", ZS), ("ez", EZ)):
        for i, d in t.get(chave, {}).items():
            p["aneis"][i][col] += v * d
    for grupo in ("nariz", "olho", "boca", "orelha"):
        for k, d in t.get(grupo, {}).items():
            p[grupo][k] += v * d
    for k, d in t.get("sobr", {}).items():
        p["sobrancelha"][{"dz": "z"}.get(k, k)] += v * d
    p["relevo"]["maca"] += v * t.get("maca", 0.0)
    if "torto" in t:
        p["torto"] = p.get("torto", 0.0) + v * t["torto"]


def com_olhos(p: dict, tipo: str) -> dict:
    """Troca o olho de `p` pelo do tipo pedido, no mesmo lugar do rosto."""
    d = OLHOS[p["sexo"]][tipo]
    p["olho"].update(d.get("olho", {}))
    p["cilio"].update(d.get("cilio", {}))
    return p


def srgb(h: str) -> tuple[float, float, float]:
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))


def sombra_da_pele(cor: tuple[float, float, float]) -> tuple[float, float, float]:
    """A cor da sombra nasce da pele: mais escura, um pouco mais viva e um pouco mais quente. Nunca rosa em pele escura.
    A mesma conta está em testes/foto_propria.gd e vai para o pintor.gd na BP1.3."""
    import colorsys
    h, s, v = colorsys.rgb_to_hsv(*cor)
    if h > 0.5:
        h -= 1.0
    claro = min(max((v - 0.35) / 0.6, 0.0), 1.0)
    h = (h - 0.018 * claro) % 1.0
    return colorsys.hsv_to_rgb(h, min(1.0, s * 1.30 + 0.09 * claro), v * (0.68 + 0.16 * claro))


def sombra_do_cabelo(cor: tuple[float, float, float]) -> tuple[float, float, float]:
    """Mais escura e um pouco para o roxo, sem salto duro: a luz e a sombra são da mesma mecha."""
    r, g, b = cor
    return (r * .70, g * .64, b * .72)
