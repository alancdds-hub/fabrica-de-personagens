"""TODOS os números da base própria. Mudar a cara de alguém é mudar um número daqui e rodar gerar.py.

Proporções decididas por nós (nada foi medido em modelo de ninguém). Centímetros, com o queixo em z = 0.
Colunas dos anéis: frente (y, z) | lado (meia-largura, y, z) | atrás (y, z) | quadrado da frente | bico do queixo.
"bico" alto = rosto em V; baixo = maxilar quadrado.
"""
from __future__ import annotations

import copy

VERSAO = "bp1.1"

ANEIS_F = [
    [-1.30, 20.90, 0.25, -1.60, 20.90, -1.90, 20.90, 2.00, 1.00],   # 0
    [1.90, 20.40, 3.35, -1.60, 20.45, -5.20, 20.32, 2.00, 1.00],   # 1
    [4.90, 19.00, 5.80, -1.60, 19.00, -8.10, 18.83, 2.05, 1.00],   # 2
    [6.85, 17.00, 7.12, -1.60, 17.00, -9.80, 16.76, 2.10, 1.00],   # 3
    [7.65, 15.00, 7.58, -1.60, 15.00, -10.50, 14.71, 2.15, 1.00],   # 4
    [7.80, 13.30, 7.60, -1.60, 13.45, -10.50, 12.93, 2.20, 1.00],   # 5
    [7.55, 11.60, 7.48, -1.60, 12.00, -10.00, 11.10, 2.30, 1.20],   # 6
    [7.10, 9.60, 7.32, -1.60, 10.40, -9.30, 9.60, 2.35, 1.50],   # 7
    [7.10, 7.77, 7.33, -1.60, 9.11, -8.60, 8.48, 2.31, 1.89],   # 8
    [7.10, 5.93, 7.25, -1.60, 7.83, -8.00, 7.57, 2.28, 2.19],   # 9
    [7.00, 4.24, 6.62, -1.60, 5.55, -7.60, 6.86, 2.18, 2.35],   # 10
    [6.80, 2.55, 6.38, -1.60, 4.75, -7.30, 6.25, 2.12, 2.55],   # 11
    [6.55, 1.07, 5.88, -1.70, 4.00, -7.00, 5.62, 2.06, 2.65],   # 12
    [5.95, 0.17, 5.38, -1.80, 3.30, -6.80, 5.09, 2.02, 2.50],   # 13
    [4.75, -0.04, 4.90, -2.00, 2.55, -6.60, 4.46, 2.00, 2.10],   # 14
    [3.10, 0.21, 4.42, -2.50, 1.75, -6.40, 3.61, 2.00, 1.80],   # 15
    [1.70, 0.06, 3.95, -2.80, 0.75, -6.25, 2.12, 2.00, 1.40],   # 16
    [1.05, -1.18, 3.62, -2.90, -0.75, -6.15, 0.00, 2.00, 1.00],   # 17
    [0.75, -2.95, 3.45, -3.10, -2.51, -6.30, -1.92, 2.00, 1.00],   # 18
    [0.55, -4.87, 3.60, -3.30, -4.51, -6.80, -3.84, 2.00, 1.00],   # 19
    [0.70, -6.50, 4.10, -3.50, -6.13, -7.50, -5.61, 2.00, 1.00],   # 20
]

ANEIS_M = [
    [-1.30, 22.00, 0.25, -1.60, 22.00, -1.90, 22.00, 2.00, 1.00],   # 0
    [2.00, 21.52, 3.35, -1.60, 21.52, -5.30, 21.45, 2.00, 1.00],   # 1
    [5.10, 20.10, 5.75, -1.60, 20.10, -8.30, 19.94, 2.10, 1.00],   # 2
    [7.05, 18.10, 7.05, -1.60, 18.10, -10.00, 17.85, 2.20, 1.00],   # 3
    [7.70, 15.90, 7.45, -1.60, 15.90, -10.70, 15.57, 2.30, 1.00],   # 4
    [7.85, 14.00, 7.45, -1.60, 14.08, -10.70, 13.62, 2.35, 1.00],   # 5
    [7.85, 12.56, 7.30, -1.60, 12.72, -10.20, 12.00, 2.45, 1.10],   # 6
    [7.20, 10.45, 7.10, -1.60, 10.92, -9.60, 10.15, 2.45, 1.30],   # 7
    [7.15, 8.58, 7.09, -1.60, 9.19, -9.00, 8.97, 2.40, 1.72],   # 8
    [7.25, 6.59, 7.00, -1.60, 7.53, -8.50, 7.89, 2.35, 2.12],   # 9
    [7.20, 4.70, 6.75, -1.60, 6.01, -8.20, 7.00, 2.30, 2.52],   # 10
    [7.15, 2.82, 6.33, -1.60, 4.74, -8.00, 6.28, 2.25, 2.88],   # 11
    [7.05, 1.19, 5.84, -1.70, 3.84, -7.80, 5.65, 2.20, 3.08],   # 12
    [6.55, 0.11, 5.35, -1.90, 3.22, -7.60, 5.02, 2.16, 2.99],   # 13
    [5.60, -0.08, 4.97, -2.20, 2.79, -7.50, 4.39, 2.12, 2.62],   # 14
    [3.90, 0.11, 4.72, -2.60, 2.31, -7.40, 3.39, 2.10, 2.00],   # 15
    [2.45, -0.14, 4.62, -2.90, 1.02, -7.35, 1.81, 2.00, 1.30],   # 16
    [1.80, -1.34, 4.62, -3.00, -0.78, -7.40, -0.28, 2.00, 1.00],   # 17
    [1.35, -2.97, 4.70, -3.20, -2.55, -7.60, -2.05, 2.00, 1.00],   # 18
    [1.10, -4.74, 5.05, -3.40, -4.32, -8.10, -3.82, 2.00, 1.00],   # 19
    [1.30, -6.30, 5.80, -3.60, -5.73, -8.80, -5.38, 2.00, 1.00],   # 20
]

FEMININO = dict(
    sexo="f", nome="feminino", aneis=ANEIS_F,
    altura_do_queixo=141.1,          # pessoa de 1,62 m: 7,7 cabeças
    # olho: centro, meia-largura, altura para cima e para baixo, inclinação, íris
    olho=dict(x=3.52, z=9.45, l=2.22, cima=1.88, baixo=1.32, inclina=0.13, iris=1.60, iris_alto=1.22, iris_z=0.18, iris_x=-0.06),
    cilio=dict(fino=0.08, grosso=0.42, rabo=(0.62, 0.40), fios=2, baixo=0.05, vinco=0.42),
    sobrancelha=dict(x0=1.75, comp=4.10, z=12.25, arco=0.62, sobe=0.05, grossura=0.20, ponta=0.55),
    nariz=dict(z=6.40, sai=1.34, largo=0.74, ponte=0.36, torto=0.0, arrebita=0.10),
    boca=dict(z=3.98, l=1.70, canto=0.15, labio=0.75),
    relevo=dict(orbita=0.42, maca=0.24, labio=0.24, queixo=0.24, vinco_queixo=0.24, supercilio=0.0, covinha=0.10),
    orelha=dict(alto=5.2, largo=3.0, z=8.7, y=-1.5, abre=0.36),
    avanco=2.6, cores_do_busto=("e9e2d3", "5d7a86"),
    cores=dict(pele="f7dcc8", olhos="3f9d8f", cabelo="8a4258", sobrancelha="6d3545"),
)

MASCULINO = dict(
    sexo="m", nome="masculino", aneis=ANEIS_M,
    altura_do_queixo=154.0,          # pessoa de 1,76 m: 8 cabeças
    olho=dict(x=3.42, z=10.5, l=2.10, cima=1.36, baixo=0.92, inclina=0.11, iris=1.27, iris_alto=1.16, iris_z=0.12, iris_x=-0.05),
    cilio=dict(fino=0.07, grosso=0.20, rabo=(0.34, 0.08), fios=0, baixo=0.035, vinco=0.36),
    sobrancelha=dict(x0=1.40, comp=4.30, z=12.35, arco=0.42, sobe=0.62, grossura=0.33, ponta=0.62),
    nariz=dict(z=6.85, sai=1.60, largo=0.88, ponte=0.80, torto=0.0, arrebita=0.0),
    boca=dict(z=4.25, l=2.05, canto=0.06, labio=0.45),
    relevo=dict(orbita=0.60, maca=0.20, labio=0.17, queixo=0.34, vinco_queixo=0.28, supercilio=0.28, covinha=0.28),
    orelha=dict(alto=5.8, largo=3.3, z=9.5, y=-1.5, abre=0.34),
    avanco=2.9, cores_do_busto=("7f8f6b", "5b4636"),
    cores=dict(pele="ecc3a0", olhos="6f8f7a", cabelo="7a5c44", sobrancelha="4f3a2d"),
)

PESSOAS = {"f": FEMININO, "m": MASCULINO}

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


def pessoa(sexo: str) -> dict:
    return copy.deepcopy(PESSOAS[sexo])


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
