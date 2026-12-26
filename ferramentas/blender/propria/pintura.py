"""Texturas pintadas por conta, sem imagem de ninguém. A pele, a íris e o cabelo são claros: a cor vem do material."""
from __future__ import annotations

import numpy as np

from rosto import CELULAS, U_DE_A, V_DE_T, com_tracos, contorno_boca
from superficie import achar, casca, suave


def _mistura(cor, para, quanto):
    return cor + (np.asarray(para, float) - cor) * quanto[..., None]


def pele(pessoa: dict, lado: int = 1024) -> np.ndarray:
    """Branco com um pouco de vermelho na bochecha, no lábio e na ponta do nariz; sombra do queixo no pescoço; orelha."""
    v, u = np.mgrid[0:lado, 0:lado]
    v, u = (v + .5) / lado, (u + .5) / lado
    a = np.sign(u - .5) * np.interp(np.abs(u - .5), [q[1] for q in U_DE_A], [q[0] for q in U_DE_A])
    t = np.interp(v, [q[1] for q in V_DE_T][::-1], [q[0] for q in V_DE_T][::-1])
    p = com_tracos(pessoa, None)
    pos = casca(p["aneis"], a, t)
    x, z = pos[..., 0], pos[..., 2]
    ax = np.abs(x)
    frente = (np.abs(a) < 1.5) & (t < 14.2) & (t > 5)
    f = pessoa["sexo"] == "f"
    cor = np.ones((lado, lado, 3))
    b, n = p["boca"], p["nariz"]
    # bochecha
    lado_a = float(achar(p["aneis"], np.array(p["olho"]["x"] + .45), np.array(p["olho"]["z"] * .68))[0])
    q = np.exp(-(((np.abs(a) - lado_a) / .20) ** 2) - ((z - p["olho"]["z"] * .68) / .85) ** 2) * frente
    cor = _mistura(cor, (1.0, .80, .76), q * (.55 if f else .10))
    # ponta do nariz e a sombrinha embaixo dele
    q = np.exp(-((x / .55) ** 2) - ((z - n["z"]) / .42) ** 2) * frente
    cor = _mistura(cor, (1.0, .86, .82), q * .45)
    zq = n["z"] - .62 + .10 * np.cos(np.clip(x / (n["largo"] * .75), -1, 1) * np.pi)
    q = suave(.13, .05, np.abs(z - zq)) * suave(n["largo"] * .80, n["largo"] * .45, ax) * frente
    cor = _mistura(cor, (.80, .60, .55), q * (.75 if f else .85))
    # lábios, medidos do contorno da boca na pose em que a malha foi montada
    meia = contorno_boca(p, {"cima": .42, "baixo": .55})
    k = b["labio"]
    corte = np.interp(ax, meia[:9, 0], meia[:9, 1])
    base = np.interp(ax, meia[8:, 0][::-1], meia[8:, 1][::-1])
    q = suave(b["l"] * 1.02, b["l"] * .55, ax)
    cima = suave(corte + .36 * k * (q + .1) + .06, corte + .36 * k * q - .04, z) * (z > corte - .2) * q
    baixo = suave(base - .46 * k * (q + .1) - .06, base - .46 * k * q + .04, z) * (z < base + .2) * q
    cor = _mistura(cor, (.97, .71, .68) if f else (.93, .76, .71), np.clip(cima * (1.0 if f else .6) + baixo * .85, 0, 1) * frente * (.62 if f else .40))
    q = np.exp(-(((x + .15) / .34) ** 2) - ((z - base + .20) / .085) ** 2) * frente
    cor = _mistura(cor, (1.0, .93, .92), q * (.85 if f else .0))
    q = np.exp(-((x / .62) ** 2) - ((z - base + (.62 if f else .55)) / .07) ** 2) * frente
    cor = _mistura(cor, (.86, .66, .61), q * .55)
    # sombra do maxilar no pescoço: nasce na quina do queixo, corre por baixo do maxilar e some atrás da orelha
    aa = np.abs(a)
    fim = 17.15 - 3.0 * suave(.35, 2.0, aa)
    q = suave(fim + .10, fim - .04, t) * suave(13.70, 13.95, t) * suave(2.05, 1.95, aa)
    cor = _mistura(cor, (.90, .76, .71), q * .85)
    # orelha: concha e dobra mais escuras
    m = (v > .868) & (u < .16)
    pp, qq = (u - .01) / .13, (v - .93) / .115
    s = np.exp(-(((pp - .44) / .20) ** 2) - ((qq - .02) / .17) ** 2) * .95
    r, ang = np.hypot((pp - .50) / .36, (qq - .13) / .30), np.arctan2(qq - .13, pp - .50)
    s = np.maximum(s, suave(.16, .05, np.abs(r - .88)) * suave(-1.2, -.5, ang) * .8)
    cor = np.where(m[..., None], _mistura(np.ones_like(cor), (.83, .62, .57), np.clip(suave(.22, .55, s), 0, 1)), cor)
    return np.concatenate([np.clip(cor, 0, 1), np.ones((lado, lado, 1))], 2)


def detalhe(pessoa: dict, lado: int = 256) -> np.ndarray:
    """Cores prontas, uma por quadradinho: branco do olho (com a sombra da pálpebra), dente, língua, linhas."""
    f = pessoa["sexo"] == "f"
    px = np.ones((lado, lado, 4))
    cores = dict(branco="fdfbfb", dente="fbf7f2", lingua="d9777a", boca="7d3038", cilio="2a191d" if f else "2b1d1b", cilio_baixo="6d4038" if f else "5e4034",
                 vinco="b87f6c" if f else "a87358", linha_boca="8d4640" if f else "7a4236", brilho="ffffff", labio="a9504f", narina="b06f5c")
    for nome, h in cores.items():
        u0, v0, u1, v1 = [int(round(q * lado)) for q in CELULAS[nome]]
        c = np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])
        px[v0:v1, u0:u1, :3] = c
        if nome == "branco":        # sombra da pálpebra de cima: borda macia
            yy, xx = np.linspace(0, 1, v1 - v0)[:, None], np.linspace(-1, 1, u1 - u0)[None]
            s = suave(.60, .74, yy + .10 * xx**2)
            px[v0:v1, u0:u1, :3] = c + (np.array([.70, .69, .80]) - c) * (s * .85)[..., None]
        if nome == "dente":
            xx = np.abs(np.linspace(-1, 1, u1 - u0))[None]
            px[v0:v1, u0:u1, :3] = c * (1 - .25 * suave(.5, 1, xx))[..., None]
    return px


def iris(lado: int = 512) -> np.ndarray:
    """Cinza com um toque de cor: aro e topo escuros, luz embaixo, raios e pupila. A cor do olho multiplica isto."""
    y, x = np.mgrid[0:lado, 0:lado]
    x, y = (x + .5) / lado * 2 - 1, (y + .5) / lado * 2 - 1      # y para cima
    r = np.hypot(x, y)
    cor = np.array([.60, .60, .64]) + (np.array([.98, .98, .93]) - [.60, .60, .64]) * suave(.35, -.80, y)[..., None]
    baixo = np.exp(-((x / .60) ** 2) - ((y + .60) / .30) ** 2)
    cor = _mistura(cor, (1.55, 1.50, 1.30), baixo * .80)
    ang = np.arctan2(y, x)
    raio = (.5 + .5 * np.cos(ang * 22 + 1.5 * np.sin(ang * 5))) * suave(.40, .62, r) * suave(.93, .80, r)
    cor = _mistura(cor, (1.30, 1.28, 1.15), raio * .30 * suave(.5, -.3, y))
    cor = _mistura(cor, (.30, .27, .36), suave(-.05, .62, y) * .74)
    cor = _mistura(cor, (.20, .17, .24), suave(.80, .90, r) * .88)
    pup = suave(1.10, .94, np.hypot(x / .33, (y + .01) / .40))
    cor = np.clip(_mistura(cor, (.10, .07, .12), pup * .96), 0, 1)
    return np.concatenate([cor, np.ones((lado, lado, 1))], 2)


def branca(lado: int = 8) -> np.ndarray:
    return np.ones((lado, lado, 4))


def pele_do_corpo(lado: int = 1024) -> np.ndarray:
    """Branca, para emendar com o pescoço do rosto sem degrau de cor; um calor leve na palma, nos dedos e nas unhas."""
    from corpo import UV
    v, u = np.mgrid[0:lado, 0:lado]
    v, u = (v + .5) / lado, (u + .5) / lado
    cor = np.ones((lado, lado, 3))
    for nome in ("mao_e", "mao_d"):
        u0, v0, u1, v1 = UV[nome]
        a, b = (u - u0) / (u1 - u0), (v - v0) / (v1 - v0)
        no = (a > -.02) & (a < 1.02) & (b > -.02) & (b < 1.02)
        # cada dedo tem uma faixa em pé: a ponta é embaixo, e as costas do dedo ficam no meio
        for k in range(5):
            m0, m1 = (.02 + k * .20, .18 + k * .20) if k < 4 else (.82, .99)
            c = (a - m0) / (m1 - m0)
            d = (b - .50) / .49
            dentro = no & (c > -.05) & (c < 1.05) & (d > -.02)
            cor = _mistura(cor, (1.0, .90, .87), suave(.42, .05, d) * dentro * .55)
            # a unha: uma ovalzinha rosada com a beira clara
            q = np.hypot((c - UNHA[k][0]) / .125, (d - .125) / .088)
            cor = _mistura(cor, (1.0, .83, .80), suave(1.08, .90, q) * dentro)
            cor = _mistura(cor, (.80, .58, .54), suave(.20, .06, np.abs(q - 1.06)) * dentro * .35)
    return np.concatenate([np.clip(cor, 0, 1), np.ones((lado, lado, 1))], 2)


# onde fica o meio das costas do dedo em volta (0 a 1): do indicador ao mínimo, e o polegar
UNHA = [(.5,), (.5,), (.5,), (.5,), (.5,)]
