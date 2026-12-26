"""TODOS os números da base própria. Mudar a cara de alguém é mudar um número daqui e rodar gerar.py.

Proporções escolhidas à mão por nós. Na versão 2 do rosto (bp1.1b) o VRoid serviu de molde de forma: os números de
medir_molde.py foram lidos numa tabela e mudados de propósito (docs/PROPORCOES_ROSTO.md). Centímetros, com o queixo em z = 0.
Colunas dos anéis: frente (y, z) | lado (meia-largura, y, z) | atrás (y, z) | quadrado da frente | bico do queixo.
"bico" alto = rosto em V; baixo = maxilar quadrado.
"""
from __future__ import annotations

import copy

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
