"""TODOS os números da base própria. Mudar a cara de alguém é mudar um número daqui e rodar gerar.py.

Proporções decididas por nós (nada foi medido em modelo de ninguém). Centímetros, com o queixo em z = 0.
Colunas dos anéis: frente (y, z) | lado (meia-largura, y, z) | atrás (y, z) | quadrado da frente | bico do queixo.
"bico" alto = rosto em V; baixo = maxilar quadrado.
"""
from __future__ import annotations

import copy

VERSAO = "bp1.1"

ANEIS_F = [
    # yf     zf      w     ys    zs      yb     zb     nf    ez
    [-1.3, 22.70, 0.25, -1.6, 22.70, -1.9, 22.70, 2.00, 1.0],   # 0 topo
    [1.9, 22.10, 3.30, -1.6, 22.15, -5.2, 22.00, 2.00, 1.0],
    [4.9, 20.40, 5.65, -1.6, 20.40, -8.1, 20.20, 2.05, 1.0],
    [6.85, 18.00, 6.95, -1.6, 18.00, -9.8, 17.70, 2.10, 1.0],
    [7.65, 15.50, 7.45, -1.6, 15.50, -10.5, 15.10, 2.15, 1.0],  # 4 testa
    [7.80, 13.20, 7.45, -1.6, 13.40, -10.5, 12.70, 2.20, 1.0],
    [7.55, 11.20, 7.12, -1.6, 11.60, -10.0, 10.70, 2.30, 1.2],  # 6 sobrancelha
    [7.10, 9.20, 6.82, -1.6, 10.00, -9.3, 9.20, 2.35, 1.5],     # 7 olho
    [7.10, 7.40, 6.74, -1.6, 8.70, -8.6, 8.10, 2.40, 1.9],
    [7.10, 5.60, 6.52, -1.6, 7.50, -8.0, 7.20, 2.35, 2.3],      # 9 base do nariz
    [7.00, 4.00, 6.22, -1.6, 6.50, -7.6, 6.50, 2.28, 2.7],      # 10 boca
    [6.80, 2.40, 5.92, -1.6, 5.55, -7.3, 5.90, 2.20, 3.0],
    [6.55, 1.00, 5.60, -1.7, 4.85, -7.0, 5.30, 2.12, 3.1],      # 12 queixo
    [5.95, 0.16, 5.25, -1.8, 4.35, -6.8, 4.80, 2.05, 3.0],
    [4.75, -0.05, 4.85, -2.0, 3.90, -6.6, 4.20, 2.05, 2.4],     # 14 debaixo do queixo
    [3.10, 0.20, 3.95, -2.5, 3.20, -6.4, 3.40, 2.00, 1.9],
    [1.70, 0.05, 3.15, -2.8, 1.70, -6.25, 2.00, 2.00, 1.4],     # 16 garganta
    [1.05, -1.60, 2.80, -2.9, -0.70, -6.15, 0.00, 2.00, 1.0],
    [0.75, -4.00, 2.75, -3.1, -3.40, -6.30, -2.60, 2.00, 1.0],  # 18 pescoço
    [0.55, -6.60, 3.05, -3.3, -6.10, -6.80, -5.20, 2.00, 1.0],
    [0.70, -8.80, 3.70, -3.5, -8.30, -7.50, -7.60, 2.00, 1.0],  # 20 base: a emenda com o corpo (BP1.2)
]

ANEIS_M = [
    [-1.3, 23.50, 0.25, -1.6, 23.50, -1.9, 23.50, 2.00, 1.0],
    [2.0, 22.90, 3.30, -1.6, 22.90, -5.3, 22.80, 2.00, 1.0],
    [5.1, 21.10, 5.60, -1.6, 21.10, -8.3, 20.90, 2.10, 1.0],
    [7.05, 18.60, 6.85, -1.6, 18.60, -10.0, 18.30, 2.20, 1.0],
    [7.70, 16.00, 7.28, -1.6, 16.00, -10.7, 15.60, 2.30, 1.0],
    [7.85, 13.70, 7.28, -1.6, 13.80, -10.7, 13.20, 2.35, 1.0],
    [7.85, 11.80, 7.00, -1.6, 12.00, -10.2, 11.20, 2.45, 1.1],
    [7.20, 9.90, 6.72, -1.6, 10.30, -9.6, 9.60, 2.45, 1.3],
    [7.15, 8.00, 6.74, -1.6, 8.70, -9.0, 8.40, 2.45, 1.6],
    [7.25, 6.00, 6.62, -1.6, 7.10, -8.5, 7.30, 2.45, 1.9],
    [7.20, 4.20, 6.50, -1.6, 5.80, -8.2, 6.40, 2.45, 2.2],
    [7.15, 2.50, 6.36, -1.6, 4.60, -8.0, 5.70, 2.45, 2.6],
    [7.05, 1.05, 6.20, -1.7, 3.70, -7.8, 5.10, 2.45, 2.9],
    [6.55, 0.10, 5.95, -1.9, 3.05, -7.6, 4.50, 2.40, 3.1],
    [5.60, -0.12, 5.50, -2.2, 2.60, -7.5, 3.90, 2.25, 2.8],
    [3.90, 0.10, 4.90, -2.6, 2.05, -7.4, 3.00, 2.10, 2.0],
    [2.45, -0.20, 4.45, -2.9, 0.90, -7.35, 1.60, 2.00, 1.3],
    [1.80, -1.90, 4.30, -3.0, -1.10, -7.40, -0.40, 2.00, 1.0],
    [1.35, -4.20, 4.40, -3.2, -3.60, -7.60, -2.90, 2.00, 1.0],
    [1.10, -6.70, 4.95, -3.4, -6.10, -8.10, -5.40, 2.00, 1.0],
    [1.30, -8.90, 6.00, -3.6, -8.10, -8.80, -7.60, 2.00, 1.0],
]

FEMININO = dict(
    sexo="f", nome="feminino", aneis=ANEIS_F,
    altura_do_queixo=139.0,          # pessoa de 1,62 m: 7,1 cabeças
    # olho: centro, meia-largura, altura para cima e para baixo, inclinação, íris
    olho=dict(x=3.42, z=9.05, l=2.12, cima=1.62, baixo=1.12, inclina=0.13, iris=1.50, iris_z=0.16, iris_x=-0.08),
    cilio=dict(fino=0.07, grosso=0.30, rabo=(0.62, 0.40), fios=2, baixo=0.05, vinco=0.42),
    sobrancelha=dict(x0=1.75, comp=3.85, z=12.05, arco=0.62, sobe=0.05, grossura=0.17, ponta=0.55),
    nariz=dict(z=6.00, sai=1.28, largo=0.68, ponte=0.36, torto=0.0, arrebita=0.10),
    boca=dict(z=3.72, l=1.42, canto=0.13, labio=0.9),
    relevo=dict(orbita=0.42, maca=0.24, labio=0.24, queixo=0.24, vinco_queixo=0.24, supercilio=0.0, covinha=0.10),
    orelha=dict(alto=5.3, largo=3.0, z=8.6, y=-1.5, abre=0.36),
    avanco=2.6, cores_do_busto=("e9e2d3", "5d7a86"),
    cores=dict(pele="f7dcc8", olhos="3f9d8f", cabelo="b5613c", sobrancelha="8a4a33"),
)

MASCULINO = dict(
    sexo="m", nome="masculino", aneis=ANEIS_M,
    altura_do_queixo=152.5,          # pessoa de 1,76 m: 7,5 cabeças
    olho=dict(x=3.22, z=9.95, l=1.86, cima=0.92, baixo=0.62, inclina=0.11, iris=1.08, iris_z=0.10, iris_x=-0.05),
    cilio=dict(fino=0.07, grosso=0.20, rabo=(0.34, 0.08), fios=0, baixo=0.035, vinco=0.36),
    sobrancelha=dict(x0=1.30, comp=4.20, z=11.45, arco=0.42, sobe=0.62, grossura=0.33, ponta=0.62),
    nariz=dict(z=6.20, sai=1.62, largo=0.88, ponte=0.80, torto=0.0, arrebita=0.0),
    boca=dict(z=3.72, l=1.95, canto=0.05, labio=0.45),
    relevo=dict(orbita=0.60, maca=0.20, labio=0.17, queixo=0.34, vinco_queixo=0.28, supercilio=0.28, covinha=0.28),
    orelha=dict(alto=6.0, largo=3.4, z=9.0, y=-1.5, abre=0.34),
    avanco=2.9, cores_do_busto=("7f8f6b", "5b4636"),
    cores=dict(pele="ecc3a0", olhos="8a6236", cabelo="4b3a38", sobrancelha="3b2b29"),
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
    "rosto_mandibula": dict(w={9: .15, 10: .42, 11: .62, 12: .70, 13: .66, 14: .50}, ez={10: -.4, 11: -.7, 12: -.8, 13: -.8, 14: -.6},
                            zs={10: -.2, 11: -.4, 12: -.5, 13: -.45, 14: -.3}, menos="delicada", mais="pesada"),
    "rosto_queixo": dict(zf={10: 0, 11: -.35, 12: -.75, 13: -.95, 14: -.90, 15: -.5}, yf={11: .12, 12: .42, 13: .50, 14: .40}, menos="curto", mais="comprido"),
    "rosto_macas": dict(maca=.38, w={7: .12, 8: .22, 9: .18}, menos="lisas", mais="salientes"),
    "rosto_nariz": dict(nariz=dict(sai=.75, largo=.30, ponte=.30, z=-.22), menos="pequeno", mais="grande"),
    "rosto_nariz_torto": dict(nariz=dict(torto=.62, ponte=.25), menos="para a direita", mais="para a esquerda"),
    "rosto_olhos": dict(olho=dict(l=.24, cima=.30, baixo=.18, iris=.17), menos="pequenos", mais="grandes"),
    "rosto_olhos_distancia": dict(olho=dict(x=.36), sobr=dict(x0=.30), menos="juntos", mais="afastados"),
    "rosto_olhos_inclinacao": dict(olho=dict(inclina=.13), menos="caídos", mais="puxados"),
    "rosto_boca": dict(boca=dict(l=.45), menos="pequena", mais="larga"),
    "rosto_sobrancelha": dict(sobr=dict(grossura=.17, dz=-.12), menos="fina", mais="grossa"),
    "rosto_assimetria": dict(torto=1.0, menos="para um lado", mais="para o outro"),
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
