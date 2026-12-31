"""Os penteados da BP2.2: seis de mulher (103 a 108) e seis de homem (102 a 107). Só dados; quem faz a malha é cabelo.py.

Os três de penteados.py são os da primeira versão e não se mexem: há receitas com eles. Estes acompanham a largura do rosto
(cabelo.acompanhar). A mecha é a de lá, e mais:
    arco   no lugar de `raiz` e `via`: (de, até), dois lugares (ângulo, altura), pelo caminho mais curto rente à cabeça
    pontos, meio   no lugar de `raiz` e `via`: por onde passa no ar, em cm, e a linha em volta da qual está (rabo)
    caminho, meio, grosso   mecha redonda já traçada ponto a ponto (trança, coque e a mecha que amarra)
    corrente   qual das `correntes` com `pontos` a balança; sem isso, ela segue a cabeça
"""
from __future__ import annotations

import numpy as np

import penteados
from penteados import _volta, chanel, comprido, curto, forro, g
from superficie import PI, curva, normalizar, passar, suave

LISTA = penteados.LISTA | {
    "cabelo_f103": dict(sexo="f", nome="Curto na altura do queixo"),
    "cabelo_f104": dict(sexo="f", nome="Comprido ondulado"),
    "cabelo_f105": dict(sexo="f", nome="Médio com ondas"),
    "cabelo_f106": dict(sexo="f", nome="Rabo de cavalo"),
    "cabelo_f107": dict(sexo="f", nome="Coque baixo"),
    "cabelo_f108": dict(sexo="f", nome="Trança no ombro"),
    "cabelo_m102": dict(sexo="m", nome="Curto penteado"),
    "cabelo_m103": dict(sexo="m", nome="Raspado"),
    "cabelo_m104": dict(sexo="m", nome="Curto bagunçado"),
    "cabelo_m105": dict(sexo="m", nome="Médio repartido"),
    "cabelo_m106": dict(sexo="m", nome="Comprido para trás"),
    "cabelo_m107": dict(sexo="m", nome="Preso na nuca"),
}

# A linha do cabelo de quem o usa preso ou para trás: testa, têmpora, costeleta, volta da orelha e nuca.
LINHA_F = [(0, 16.9), (.40, 16.7), (.80, 15.3), (1.02, 13.0), (1.16, 10.4), (1.26, 9.9), (1.38, 11.6), (1.56, 12.2), (1.80, 11.8), (2.05, 9.0), (2.45, 6.3), (2.85, 5.0), (PI, 4.9)]
LINHA_M = [(0, 17.7), (.35, 17.8), (.66, 17.0), (.88, 15.3), (1.05, 13.0), (1.15, 10.2), (1.25, 8.6), (1.36, 9.6), (1.47, 11.8), (1.62, 12.5), (1.85, 12.2), (2.05, 9.6), (2.4, 6.9), (2.8, 5.5), (PI, 5.4)]


# ------------------------------------------------------------------ peças que se repetem
def sortear(semente):
    s = np.random.default_rng(semente)
    return s, lambda q: s.uniform(-q, q)


def em_volta(meio, fora):
    """Os dois lados de uma linha, ponto a ponto: (para o lado, para fora). `fora` = para onde fica a face de fora."""
    t = normalizar(np.gradient(meio, axis=0))
    lado = normalizar(np.cross(t, np.broadcast_to(np.asarray(fora, float), meio.shape)))
    return lado, np.cross(lado, t)


def puxadas(no, linha, angulos, largo, alto, sorte, abre=.10):
    """Mechas penteadas da linha do cabelo até o nó, rentes à cabeça. `abre` = quanto cada uma chega ao nó pelo seu lado."""
    saida = []
    for i, a in enumerate(angulos):
        z = float(curva(abs(g(a)), linha))
        d = (g(a) - no[0] + PI) % (2 * PI) - PI
        h = alto * (1.12 if i % 2 else .92) + sorte.uniform(-.05, .05)
        saida.append(dict(arco=((g(a), z - .15), (no[0] + d * abre, no[1] + (z - no[1]) * abre)), solta=(-1.0, h * .7, h, h, .15), largo=largo + sorte.uniform(-.15, .15),
                          cola=1.0, n=10, fino=.55, ponta=2.2, cheio=.20, raiz_larga=.75))
    return saida


def feixe(meio, raios, quantas, largo, fora=(0, -1, 0), curtas=.16, onda=0.0, cheio=.40, n=13):
    """Rabo: mechas em volta da linha `meio`, com o raio dado em cada ponto dela. `curtas` = quanto a mais curta perde da ponta."""
    u = np.linspace(0, 1, 60)
    linha, no = passar(meio, u)
    raio = curva(u, list(zip(no, raios)))
    lado, frente = em_volta(linha, fora)
    saida = []
    for j in range(quantas):
        q = np.linspace(0, 59 * (1 - curtas * (j * .618 % 1)), 9).round().astype(int)
        r = raio[q] * (1 - .55 * u[q] ** 6)
        giro = 2 * PI * (j + .5) / quantas + onda * np.sin(u[q] * 2 * PI + j * 1.3)
        saida.append(dict(pontos=linha[q] + lado[q] * (np.cos(giro) * r)[:, None] + frente[q] * (np.sin(giro) * r * .85)[:, None],
                          meio=linha[q], largo=largo, n=n, fino=.55, ponta=2.0, cheio=cheio, raiz_larga=.55, corrente=0))
    return saida


def amarra(lugar, para, raio, grosso=.32, fora=(0, -1, 0), **mais):
    """A mecha enrolada que segura o rabo: um anel em `lugar`, atravessado pela direção `para`."""
    para, lugar = normalizar(np.asarray(para, float)), np.asarray(lugar, float)
    lado = normalizar(np.cross(para, fora))
    a = np.linspace(0, 2 * PI, 14, endpoint=False)[:, None]
    return dict(caminho=lugar + (np.cos(a) * lado + np.sin(a) * np.cross(lado, para)) * raio, meio=np.repeat(lugar[None], 14, 0),
                grosso=np.tile([grosso * 1.5, grosso], (14, 1)), fechado=True, cantos=6, **mais)


def tranca(meio, largo, voltas, fora, fim=.62):
    """Três mechas que se cruzam em volta da linha `meio`; `largo` = meia-largura no começo, e `fim` a parte dela que sobra na ponta."""
    u = np.linspace(0, 1, int(voltas * 12) + 1)
    linha, no = passar(meio, u)
    lado, frente = em_volta(linha, np.stack([np.interp(u, no, q) for q in np.asarray(fora, float).T], 1))
    w = largo * (1 + (fim - 1) * u**1.5) * np.interp(u, [0, .05, 1], [.75, 1, 1])
    saida = []
    for k in range(3):
        f = 2 * PI * (voltas * u + k / 3)
        saida.append(dict(caminho=linha + lado * (np.sin(f) * w * .56)[:, None] + frente * (np.sin(2 * f) * w * .34)[:, None],
                          meio=linha - frente * (w * .8)[:, None], grosso=np.stack([w * .56, w * .44], 1), cantos=6, corrente=0))
    return saida


def rolo(centro, para, raio, grosso, voltas=1.9, gira=0.0, alto=.75):
    """Coque: uma mecha grossa enrolada em caracol, com a face para `para`."""
    para, c = normalizar(np.asarray(para, float)), np.asarray(centro, float)
    x = normalizar(np.cross([0, 0, 1.0], para))
    y = np.cross(para, x)
    u = np.linspace(0, 1, int(voltas * 15))
    a, r = gira + 2 * PI * voltas * u, raio * (1 - u) ** .8
    caminho = c + (np.cos(a) * r)[:, None] * x + (np.sin(a) * r)[:, None] * y + (alto * raio * (1 - (r / raio) ** 2) - .1)[:, None] * para
    w = grosso * np.interp(u, [0, .12, .8, 1], [.35, 1, .95, .6])
    return dict(caminho=caminho, meio=np.repeat((c - para * raio * .9)[None], len(u), 0), grosso=np.stack([w * .92, w], 1), cantos=8)


def soltas_na_frente(raiz_x=0.0, z=3.0, largo=.75, lados=(1, -1)):
    """Uma mecha fina de cada lado, da têmpora à maçã, para quem está de cabelo preso."""
    return [dict(raiz=(raiz_x + 1.6 * q, 3.6), via=[(g(q * 46), 15.2), (g(q * 62), 10.6), (g(q * 62), 6.0), (g(q * (55 + 3 * q)), z + .8 * q)], solta=(-.2, .50, .75, .85, .55), largo=largo,
                 n=13, fino=.40, ponta=1.7, cheio=.45) for q in lados]


def franja(raiz, folhas, **mais):
    """Folhas vistas de frente: três pontos (x, altura), a meia-largura e quanto cada uma levanta."""
    return [dict(raiz=raiz, via=[("x", *a), ("x", *b), ("x", *c)], solta=(-.35, h + .15, h, .15), largo=w, **(dict(n=12, fino=.42, ponta=1.8, cheio=.42) | mais)) for a, b, c, w, h in folhas]


# ------------------------------------------------------------------ mulher
def comprido_ondulado(p):
    """Comprido até o meio das costas, em ondas que vão juntas, e pontas cheias que acabam numa curva só. A frente é a do comprido 102."""
    _, tr = sortear(12)
    risca = lambda a: (.5, float(np.interp(np.cos(g(a)), [-1, .2, 1], [-3.8, 0.4, 4.8])))
    # vai fechando para as costas; as mechas de fora fecham mais, para passar por trás do ombro e não por dentro dele
    junta = lambda a, k: 180 - (180 - a) * k * (1 - .44 * (1 - k) * suave(75, 105, abs(180 - a)))
    onda = lambda a, z: 7.5 * np.sin(-z * .27 + g(a) * 1.5)      # em graus: vizinhas quase juntas, e por isso não há coluna
    barra = lambda a: -21.8 + .060 * abs(180 - a)
    mechas = []
    for a in np.linspace(78, 282, 8):
        mechas.append(dict(raiz=risca(a), via=[(g(a), 15.0), (g(a), 7.0), (g(junta(a, .74)), -3.0), (g(junta(a, .58)), -10.0), (g(junta(a, .54)), barra(a) + 3.0)],
                           solta=(-.3, -.1, -.1, .1, .2, .0), largo=3.1, n=10, fino=.86, ponta=3.0, cheio=.18))
    for a in np.linspace(72, 288, 8):
        a += tr(5)
        v = lambda z, k: (g(junta(a, k) + onda(a, z)), z)
        mechas.append(dict(raiz=risca(a), via=[(g(a), 15.4), v(8.0, 1.0), v(1.0, .84), v(-6.0, .68), v(-13.0, .58), v(barra(a) + tr(.7), .50)],
                           solta=(-.35, .40, .55, .65, .95, .95, .55 + tr(.2)), largo=3.3 + tr(.4), n=19, fino=.85 - .25 * suave(85, 105, abs(180 - a)), ponta=2.2, cheio=.28))
    for a, z, w in ((90, -7.5, 2.3), (118, -17.6, 2.5), (150, -15.5, 2.5), (182, -20.2, 2.6), (212, -16.5, 2.5), (242, -18.2, 2.5), (270, -8.0, 2.3)):
        v = lambda q, k: (g(junta(a, k) + 1.5 * onda(a + 14, q)), q)
        mechas.append(dict(raiz=risca(a), via=[(g(a), 16.2), v(9.5, 1.0), v((9.5 + z) / 2 + 1.5, .84), v(z + 4.5, .68), v(z, .56)],
                           solta=(-.35, .75, 1.0, 1.25, 1.35, .95), largo=w, n=17, fino=.72, ponta=2.1, cheio=.32))
    base = comprido(p)
    return base | dict(mechas=mechas + base["mechas"][26:], semente=12,
                       correntes=[dict(para=a, raio=r, alturas=z) for a, r, z in (
                           (PI, 10.4, (2.0, -7.0, -16.0)), (2.25, 10.2, (2.0, -7.0, -16.0)), (-2.25, 10.2, (2.0, -7.0, -16.0)), (.95, 9.6, (2.0, -8.0)), (-.95, 9.6, (2.0, -8.0)))])


def medio(p):
    """Até o ombro, com ondas largas e a ponta virada para fora; risca do lado e franja comprida jogada."""
    _, tr = sortear(31)
    risca = lambda a: (-1.7 + .6 * (np.cos(g(a)) < -.3), float(np.interp(np.cos(g(a)), [-1, .2, 1], [-3.4, 1.0, 4.6])))
    onda = lambda a, z: 6.0 * np.sin(-z * .42 + g(a) * 2.0)
    barra = lambda a: -4.6 + .012 * abs(180 - a)
    mechas = []
    for a in np.linspace(76, 284, 9):
        mechas.append(dict(raiz=risca(a), via=[(g(a), 15.0), (g(a), 7.0), (g(a), 1.0), (g(a), barra(a) + 1.2)], solta=(-.3, -.1, -.1, .0, -.3), largo=2.8, n=9, fino=.80, ponta=2.8, cheio=.20))
    for a in np.linspace(68, 292, 10):
        a += tr(4)
        v = lambda z, k=0.0: (g(a + onda(a, z) + k), z)
        mechas.append(dict(raiz=risca(a), via=[(g(a), 15.5), v(9.5), v(4.0), v(-.5), v(barra(a) + tr(.8), 4 * np.sign(180 - a))], solta=(-.35, .45, .70, .50, .55, 1.5 + tr(.3)),
                           largo=2.7 + tr(.4), n=16, fino=.60, ponta=2.2, cheio=.34))
    for a, z, w in ((86, -.4, 1.7), (112, -3.6, 2.0), (140, .8, 2.0), (168, -2.8, 2.2), (197, .4, 2.1), (226, -3.2, 2.0), (252, .2, 1.9), (274, -1.8, 1.7)):
        v = lambda q, k=0.0: (g(a + 1.5 * onda(a + 20, q) + k), q)
        mechas.append(dict(raiz=risca(a), via=[(g(a), 16.2), v(11.0), v((11 + z) / 2), v(z, 6 * np.sign(180 - a))], solta=(-.35, .80, 1.10, 1.05, 1.9), largo=w, n=15, fino=.48, ponta=1.9, cheio=.40))
    for q in (1, -1):               # emolduram o rosto
        mechas.append(dict(raiz=(-1.7, 3.6), via=[(g(45 * q), 15.5), (g(60 * q), 10.7), (g(66 * q), 5.4), (g(57 * q), .5), (g(66 * q), -3.4 + .2 * q)], solta=(-.1, .80, .95, .70, .55, 1.4), largo=1.75, n=15, fino=.50, ponta=1.9, cheio=.42))
        mechas.append(dict(raiz=(-1.7, 3.6), via=[(g(56 * q), 14.6), (g(70 * q), 9.0), (g(64 * q), 4.1), (g(72 * q), .5 + .3 * q)], solta=(-.1, 1.15, 1.35, 1.1, 1.8), largo=1.1, n=15, fino=.50, ponta=1.9, cheio=.42))
    mechas += forro((-1.7, 3.8), ((("x", 1.0, 16.8), ("x", 3.6, 14.8), ("x", 5.6, 12.6), (g(58), 9.0)), (("x", -.2, 16.8), ("x", 1.8, 15.2), ("x", 3.8, 13.4)), (("x", -3.4, 16.4), ("x", -5.2, 14.2), (g(-56), 10.0))))
    mechas += franja((-1.7, 4.6), (((.6, 17.2), (3.2, 15.0), (6.6, 10.6), 1.7, .75), ((-.4, 17.3), (1.8, 15.2), (5.2, 11.6), 1.35, .65), ((1.4, 16.8), (4.6, 14.2), (7.4, 8.6), 1.6, .55),
                                   ((-2.8, 16.8), (-4.4, 14.4), (-6.8, 10.0), 1.5, .50), ((-1.0, 17.2), (.6, 15.4), (3.2, 12.8), .70, .95), ((-2.4, 17.0), (-3.4, 15.0), (-5.0, 12.2), .60, .80)), fino=.45)
    return dict(volume=dict(lado=1.35, frente=.70, tras=1.65, topo=2.3), semente=31, mechas=mechas, perfil=((-60, .6), (-6, .6), (-1, -.6), (3, -.4), (7, .4), (10, .45), (13.4, 0), (30, 0)),
                linha=[(0, 16.6), (.5, 16.0), (.95, 13.8), (1.25, 11.2), (1.45, 8.8), (1.7, 7.0), (2.2, 5.0), (PI, 3.4)])


def rabo_de_cavalo(p):
    """Rabo alto: tudo penteado para trás até o nó, com franja leve e uma mecha solta de cada lado."""
    s, _ = sortear(41)
    mechas = puxadas((PI, 17.4), LINHA_F, np.linspace(-172, 172, 23), 1.75, .34, s)
    meio = [(0, -10.2, 18.0), (0, -12.6, 18.4), (0, -14.8, 15.6), (0, -15.2, 9.5), (0, -14.0, 2.5), (0, -13.6, -4.5), (0, -14.6, -10.5)]
    mechas.append(amarra((0, -11.0, 18.25), (0, -1, .25), 1.25, fora=(0, 0, 1)))
    mechas += feixe(meio, (.8, 1.0, 1.9, 2.4, 2.3, 1.9, 1.0), 9, 1.65, fora=(0, -.7, .7), onda=.35, n=15)
    mechas += feixe(meio, (.3, .4, .9, 1.0, .9, .6, .2), 3, 1.5, fora=(0, -.7, .7), curtas=.05, n=11)
    mechas += franja((.2, 3.4), (((.6, 17.0), (.9, 14.6), (.4, 12.0), .95, .55), ((1.6, 16.8), (2.6, 14.4), (3.0, 11.8), 1.15, .50), ((2.6, 16.4), (4.4, 13.8), (5.6, 11.0), 1.2, .45),
                                 ((-.4, 17.0), (-1.0, 14.6), (-1.6, 11.8), 1.05, .60), ((-1.6, 16.8), (-2.9, 14.3), (-3.8, 11.6), 1.15, .50), ((-2.6, 16.4), (-4.6, 13.7), (-6.0, 10.6), 1.2, .45),
                                 ((.2, 17.0), (-.1, 14.9), (.0, 12.6), .50, .90)), n=11)
    mechas += soltas_na_frente(z=2.6)
    return dict(volume=dict(lado=.55, frente=.45, tras=.65, topo=1.15), semente=41, mechas=mechas, linha=LINHA_F, solta_da_touca=.16, touca=dict(na=84),
                correntes=[dict(pontos=[(0, -13.4, 18.0), (0, -15.2, 11.0), (0, -14.2, 3.0), (0, -13.8, -6.0)])])


def coque(p):
    """Coque baixo na nuca, risca no meio, o cabelo passando por cima da orelha e duas mechas soltas."""
    mechas = []
    for q in (1, -1):               # da risca para o lado e para trás
        for y, a, z, w in ((6.2, 34, 16.0, 1.3), (5.0, 48, 15.0, 1.7), (3.4, 64, 14.6, 1.8), (1.2, 84, 14.6, 1.9), (-1.4, 106, 14.6, 1.9), (-3.8, 132, 14.4, 1.9), (-5.2, 160, 14.6, 1.8)):
            mechas.append(dict(raiz=(.10 * q, y), via=[(g(q * a), z), (g(q * (a + (180 - a) * .45)), 12.7 - max(a - 64, 0) * .02), (g(q * (180 - (180 - a) * .10)), 9.0)], solta=(-.10, .55, .55, .15), largo=w, cola=1.0,
                               n=13, fino=.60, ponta=2.2, cheio=.24, raiz_larga=.6))
    mechas.append(rolo((0, -11.0, 7.9), (0, -1, -.10), 2.35, 1.35, gira=1.2))
    mechas.append(amarra((0, -10.0, 7.9), (0, -1, -.1), 2.0, .55, fora=(0, 0, 1)))
    mechas += soltas_na_frente(z=1.8, largo=.85)
    return dict(volume=dict(lado=.60, frente=.45, tras=.75, topo=1.2), semente=51, mechas=mechas, linha=LINHA_F, solta_da_touca=.16, touca=dict(na=84))


def tranca_no_ombro(p):
    """Trança que nasce atrás da orelha esquerda e desce pela frente do ombro; franja jogada para a direita."""
    mechas = []
    # da risca até a trança: do lado esquerdo direto, e do direito dando a volta por trás
    for y, a, z, w in ((5.2, 40, 15.6, 1.5), (4.0, 54, 15.0, 1.7), (2.4, 70, 14.8, 1.9), (.2, 94, 14.6, 2.0), (3.6, 310, 14.8, 1.8), (1.6, 284, 14.4, 2.0), (-1.0, 256, 14.4, 2.0), (-3.6, 224, 14.2, 2.0), (-4.8, 188, 13.8, 2.0), (-3.4, 142, 14.0, 1.9)):
        mechas.append(dict(raiz=(1.8, y), via=[(g(a), z), (g(a + (148 - a) * .48), 12.3 if a < 90 else 10.8), (g(a + (148 - a) * .93), 6.8)], solta=(-.10, .60, .60, .2), largo=w, cola=1.0, n=14, fino=.62, ponta=2.2, cheio=.26,
                           raiz_larga=.6))
    meio = [(4.8, -6.6, 6.6), (6.7, -4.6, 2.0), (7.6, -.6, -2.6), (7.8, 4.0, -6.2), (7.4, 8.6, -10.4), (7.0, 12.4, -15.0), (6.7, 14.6, -20.0)]
    mechas += tranca(meio, 1.75, 4.5, [(.7, -.7, .2), (.9, -.4, .3), (.8, .1, .6), (.5, .6, .6), (.3, .85, .4), (.2, .95, .25), (.1, 1, 0)])
    mechas.append(amarra((6.66, 14.75, -20.6), (-.05, .28, -1), .85, .30, fora=(0, 1, 0), corrente=0))
    mechas += feixe([(6.68, 14.7, -20.2), (6.6, 15.2, -22.0), (6.5, 15.4, -24.0), (6.5, 15.2, -26.0)], (.5, .85, .8, .3), 6, .8, fora=(0, 1, 0), n=8, cheio=.45)
    mechas += forro((2.0, 4.0), ((("x", .4, 16.8), ("x", -2.4, 15.0), ("x", -4.8, 13.0)), (("x", 3.4, 16.4), ("x", 5.0, 14.6))), 1.4)
    mechas += franja((2.0, 4.2), (((.8, 17.0), (-1.2, 14.6), (-3.4, 11.6), 1.3, .60), ((-.2, 17.0), (-3.0, 14.4), (-5.4, 10.8), 1.45, .55), ((-1.4, 16.6), (-4.8, 13.8), (-6.9, 9.0), 1.4, .50),
                                  ((1.6, 16.9), (.4, 14.8), (-1.2, 12.0), 1.0, .55), ((3.0, 16.4), (4.8, 13.8), (6.2, 10.6), 1.3, .45), ((1.2, 17.0), (-.4, 14.8), (-2.2, 12.6), .50, 1.0)))
    mechas += soltas_na_frente(z=3.2, lados=(-1,))
    return dict(volume=dict(lado=.75, frente=.50, tras=.85, topo=1.5), semente=61, mechas=mechas, linha=LINHA_F, solta_da_touca=.16, touca=dict(na=84),
                correntes=[dict(pontos=[(7.6, -.6, -2.6), (7.6, 6.4, -8.2), (7.0, 12.4, -15.0), (6.6, 15.2, -23.0)])])


# ------------------------------------------------------------------ homem
def curto_penteado(p):
    """O curto de lado sem os degraus do alto: as mechas de cima vão da testa para trás, no sentido do perfil, baixas e sobrepostas."""
    _, tr = sortear(22)
    d = curto(p)
    mechas = [m | dict(cheio=min(m.get("cheio", .42), .30)) for m in d["mechas"][:32]]          # nuca, parte de trás e lados
    # da risca para o outro lado, por cima do alto: quase planas, largas e na mesma altura, que cai devagar da frente para trás
    for y, a, z, h in ((3.4, -58, 11.0, 1.32), (2.2, -72, 10.7, 1.34), (1.0, -84, 10.8, 1.30), (-.2, -96, 10.6, 1.22), (-1.4, -108, 10.5, 1.12), (-2.6, -122, 10.4, 1.0)):
        mechas.append(dict(raiz=(2.6, y), via=[(g(a + 14), 18.2), (g(a + 2), 14.6), (g(a - 12), z + tr(.4))], solta=(-.1, h, h * .92, h * .55), largo=2.1, n=13, fino=.50, ponta=2.0, cheio=.17))
    for y, a, z, h in ((4.0, 42, 13.4, .85), (2.8, 58, 12.2, .92), (1.2, 74, 11.4, .96), (-.4, 92, 11.0, .96), (-2.0, 112, 10.8, .95)):
        mechas.append(dict(raiz=(2.6, y), via=[(g(a), 17.0), (g(a + 10), 14.6), (g(a + 20), z)], solta=(-.1, h, h * .95, h * .6), largo=1.7, n=11, fino=.48, ponta=2.0, cheio=.20))
    # topete: sobe da testa e cai para a direita
    for y, a, b, c, w, h in ((4.6, (.9, 18.9), (-1.2, 17.6), ("x", -2.7, 13.8), 1.25, 1.25), (4.4, (.0, 19.1), (-3.0, 17.0), ("x", -5.0, 12.6), 1.55, 1.50), (3.9, (-1.0, 19.0), (-4.6, 16.2), ("x", -6.7, 11.4), 1.6, 1.45),
                             (2.9, (-2.0, 18.8), (-5.9, 15.4), (g(-68), 10.6), 1.6, 1.20)):
        mechas.append(dict(raiz=(2.5, y), via=[("x", *a), ("x", *b), c], solta=(-.35, h, h * .90, .30), largo=w, n=13, fino=.45, ponta=1.9, cheio=.30))
    mechas += forro((2.7, 4.2), ((("x", .6, 17.8), ("x", -2.0, 16.2), ("x", -4.6, 14.4)), (("x", -.8, 17.6), ("x", -4.0, 15.6), (g(-60), 12.4)), (("x", 1.4, 17.8), ("x", .0, 16.8), ("x", -1.8, 15.6))), 1.6)
    for via, w, o in (([("x", 1.9, 17.9), ("x", .8, 16.2), ("x", .4, 13.8)], .65, (-.1, .95, .9, .2)), ([("x", .5, 18.9), ("x", -2.0, 16.8), ("x", -3.8, 11.9)], .7, (-.1, 1.8, 1.8, .5))):
        mechas.append(dict(raiz=(2.6, 4.6), via=via, solta=o, largo=w, n=11, fino=.36, cheio=.45))
    return d | dict(mechas=mechas, semente=22)


def raspado(p):
    """Rente à cabeça, com a beira que some na pele."""
    return dict(volume=dict(lado=.30, frente=.30, tras=.40, topo=.50), semente=3, mechas=[], solta_da_touca=.12, linha=LINHA_M, touca=dict(na=96, nz=16, lisa=True))


def baguncado(p):
    """Curto e cheio, com pontas para todo lado: nasce no redemoinho e cada mecha acaba onde quer."""
    _, tr = sortear(73)
    perto = lambda a, k=1.0: (5.6 * k * np.sin(g(a)), -1.45 + 6.2 * k * np.cos(g(a)))
    mechas = []
    for a in np.linspace(112, 248, 8):                          # nuca
        q, d = _volta(a)
        mechas.append(dict(raiz=perto(a), via=[(g(a), 11.0), (g(a + q * d * .10), 7.4), (g(a + tr(7)), 4.0 + d * .035 + tr(.6))], solta=(.0, .30, .40, .55 + tr(.3)), largo=1.6, cola=1.0, n=9, fino=.45, cheio=.34))
    for a in np.linspace(80, 280, 10):                          # volta de trás e lados
        orelha = 1.8 if abs(180 - a) > 80 else 0
        mechas.append(dict(raiz=perto(a, .8), via=[(g(a + tr(4)), 14.6), (g(a + tr(6)), 11.6), (g(a + tr(14)), 8.8 + tr(1.0) + orelha)], solta=(-.1, .85, 1.10, 1.7 + tr(.5)),
                           largo=1.75 + tr(.2), cola=.6, n=11, fino=.42, cheio=.40))
    for a in np.linspace(20, 340, 11):                          # alto
        mechas.append(dict(raiz=(1.0 * np.sin(g(a)) + .4, -2.4 + 1.2 * np.cos(g(a))), via=[(g(a + tr(8)), 18.6), (g(a + 10 + tr(8)), 15.8), (g(a + 16 + tr(12)), 12.8 + tr(.9))],
                           solta=(-.2, 1.0, 1.35, 2.0 + tr(.6)), largo=1.75 + tr(.25), cola=.4, n=12, fino=.40, cheio=.36))
    for q in (1, -1):
        mechas.append(dict(raiz=(5.4 * q, 1.9), via=[(g(q * 69), 12.6), (g(q * 72), 10.0), (g(q * 74), 7.6)], solta=(.0, .25, .25, .10), largo=.95, cola=1.0, n=8, fino=.35, cheio=.30))
        mechas.append(dict(raiz=(4.6 * q, 2.2), via=[(g(q * 60), 14.6), (g(q * 72), 12.2), (g(q * (80 + tr(5))), 9.8)], solta=(-.05, .55, .75, 1.0), largo=1.35, cola=.9, n=9, fino=.42, cheio=.38))
    mechas += forro((.4, 3.2), ((("x", 1.0, 17.8), ("x", 2.2, 16.0), ("x", 3.4, 14.6)), (("x", -.4, 17.8), ("x", -1.4, 16.2), ("x", -2.4, 14.6)), (("x", 2.6, 17.4), ("x", 4.8, 15.4), (g(58), 12.6)),
                                (("x", -2.4, 17.4), ("x", -4.6, 15.4), (g(-58), 12.6)), (("x", .4, 18.0), ("x", .4, 16.0))), 1.6)
    for x, b, c, w, h in ((.6, (1.2, 16.4), (.2, 12.9), 1.05, .95), (1.8, (3.2, 16.0), (2.6, 12.4), 1.2, .85), (2.8, (5.0, 15.0), (5.2, 11.4), 1.25, .75), (3.4, (6.4, 14.0), (7.3, 10.2), 1.2, .70),
                          (-.6, (-1.4, 16.4), (-1.9, 12.5), 1.15, 1.0), (-1.8, (-3.6, 15.8), (-4.4, 12.0), 1.25, .85), (-3.0, (-5.4, 14.8), (-6.4, 10.8), 1.25, .75), (.0, (.2, 17.0), (-1.0, 14.0), .60, 1.6), (1.4, (2.4, 16.6), (4.0, 13.2), .60, 1.5)):
        mechas.append(dict(raiz=(x * .3 + .3, 2.8), via=[("x", x, 18.4), ("x", *b), ("x", *c)], solta=(-.3, h + .35, h + .15, .35), largo=w, n=12, fino=.40, ponta=1.7, cheio=.44))
    return dict(volume=dict(lado=.75, frente=.55, tras=1.0, topo=1.5), semente=73, mechas=mechas, solta_da_touca=.10, dente=.5, franjado=.20, linha=curto(p)["linha"])


def medio_repartido(p):
    """Até o queixo, repartido no meio: duas cortinas que deixam a testa aparecer e cobrem meia orelha."""
    _, tr = sortear(81)
    risca = lambda a: (.2, float(np.interp(np.cos(g(a)), [-1, .2, 1], [-3.8, .6, 5.0])))
    barra = lambda a: float(np.interp(_volta(a)[1], [0, 60, 120], [1.6, 2.0, 3.0]))
    mechas = []
    for a in np.linspace(80, 280, 10):
        mechas.append(dict(raiz=risca(a), via=[(g(a), 15.4), (g(a), 8.6), (g(a), barra(a) + 1.0)], solta=(-.3, -.1, -.1, -.5), largo=2.5, n=8, fino=.66, cheio=.22))
    for a in np.linspace(74, 286, 10):
        q, d = _volta(a)
        a += tr(4)
        mechas.append(dict(raiz=risca(a), via=[(g(a + q * 4), 16.0), (g(a + tr(4)), 10.0), (g(a - q * 2), 5.6), (g(a - q * (5 + tr(6))), barra(a) + tr(.8))], solta=(-.35, .45, .65, .50, .15 + tr(.5)),
                           largo=2.2 + tr(.4), n=13, fino=.50, ponta=2.0, cheio=.34))
    for a, z, w, o in ((92, 5.4, 1.5, 1.3), (118, 3.6, 1.8, .9), (147, 6.4, 1.7, 1.5), (176, 3.8, 1.9, .9), (206, 6.6, 1.7, 1.5), (238, 3.8, 1.8, .9), (266, 5.6, 1.5, 1.3)):
        q, d = _volta(a)
        mechas.append(dict(raiz=risca(a), via=[(g(a + q * 6), 16.8), (g(a + q * 3), 12.0), (g(a), z + 3), (g(a - q * 10), z)], solta=(-.35, .75, 1.0, 1.0, o), largo=w, n=13, fino=.42, ponta=1.8, cheio=.38))
    mechas += forro((.2, 4.2), ((("x", 2.4, 18.0), ("x", 4.8, 15.8), (g(54), 12.8), (g(62), 9.4)), (("x", -2.0, 18.0), ("x", -4.4, 15.8), (g(-54), 12.8), (g(-62), 9.4)), (("x", 1.4, 19.8), ("x", 2.8, 17.6)),
                                (("x", -1.0, 19.8), ("x", -2.4, 17.6))), 1.7)
    for q in (1, -1):
        for a, b, fim, w, h in (((1.0, 18.8), (3.4, 16.2), [("x", 6.2 * q + .1, 12.8), (g(q * 60), 8.6)], 1.45, .95), ((2.2, 18.4), (5.2, 15.4), [(g(q * 62), 11.0), (g(q * 66), 7.0), (g(q * 58), 3.6 + .6 * q)], 1.6, .75),
                                ((.7, 18.6), (2.2, 16.4), [("x", (4.4 - .4 * q) * q, 12.6)], .65, 1.15)):
            mechas.append(dict(raiz=(.2 + .1 * q, 3.9), via=[("x", a[0] * q + .1, a[1]), ("x", b[0] * q + .1, b[1]), *fim], solta=(-.3, h + .25, h + .05, *np.linspace(h, .35, len(fim))), largo=w, n=14, fino=.44, ponta=1.8,
                               cheio=.40))
    return dict(volume=dict(lado=.95, frente=.60, tras=1.25, topo=1.9), semente=81, franjado=.25, mechas=mechas, perfil=((-60, -1.0), (0, -.9), (4, -.3), (8, .4), (13.4, 0), (30, 0)),
                linha=[(0, 18.2), (.4, 17.7), (.9, 15.4), (1.2, 12.6), (1.42, 9.8), (1.7, 8.0), (2.2, 5.8), (PI, 4.0)])


def comprido_para_tras(p):
    """Comprido até as omoplatas, penteado para trás da testa e por trás da orelha."""
    _, tr = sortear(91)
    junta = lambda a, k: 180 - (180 - a) * k
    onda = lambda a, z: 4.0 * np.sin(-z * .32 + g(a) * 1.7)
    barra = lambda a: -13.5 + .040 * abs(180 - a)
    mechas = []
    for a in np.linspace(104, 256, 7):                          # por baixo, da nuca para as costas
        mechas.append(dict(raiz=(4.8 * np.sin(g(a)), -1.45 + 5.6 * np.cos(g(a))), via=[(g(a), 12.0), (g(junta(a, .92)), 5.0), (g(junta(a, .76)), -3.0), (g(junta(a, .66)), barra(a) + 2.0)], solta=(-.2, .05, .0, .1, .0),
                           largo=2.8, n=10, fino=.84, ponta=2.8, cheio=.18))
    # da testa e da têmpora para trás, passando por cima da orelha, e daí para baixo
    for a, b, z, h in ((8, 172, 19.6, .85), (24, 157, 18.1, .85), (40, 142, 16.6, .80), (54, 127, 15.1, .70), (64, 112, 13.6, .55)):
        for q in (1, -1):
            v = lambda z, k: (g(q * (junta(b, k) + q * onda(b * q, z))), z)
            mechas.append(dict(raiz=(7.0 * q * np.sin(g(a)), 6.6 * np.cos(g(a)) - .8), via=[(g(q * (a + (b - a) * .55)), z), v(10.4, 1.0), v(3.5, .88), v(-4.0, .74), v(barra(b) + tr(.9), .62)],
                               solta=(-.15, h, h * .85, .75, .95, .55 + tr(.2)), largo=2.15 + tr(.2), n=18, fino=.68, ponta=2.2, cheio=.26, raiz_larga=.6))
    for a, z, w in ((128, -7.0, 1.9), (156, -11.0, 2.2), (184, -8.0, 2.2), (212, -11.6, 2.2), (236, -6.6, 1.9)):
        v = lambda q, k: (g(junta(a, k) + 1.6 * onda(a + 16, q)), q)
        mechas.append(dict(raiz=(1.6 * np.sin(g(a)), -3.4 + 1.6 * np.cos(g(a))), via=[(g(a), 16.4), v(9.5, 1.0), v(2.0, .88), v(z, .72)], solta=(-.3, .80, 1.05, 1.25, 1.0), largo=w, n=15, fino=.55, ponta=2.0, cheio=.32))
    for q in (1, -1):                                          # uma mecha que escapa, à frente da orelha
        mechas.append(dict(raiz=(3.4 * q, 3.8), via=[(g(q * 56), 14.8), (g(q * 68), 11.0), (g(q * 68), 6.4), (g(q * 62), 2.2 + q)], solta=(-.1, .55, .70, .70, .55), largo=.80, n=13, fino=.42, ponta=1.7, cheio=.42))
    return dict(volume=dict(lado=.75, frente=.50, tras=1.15, topo=1.5), semente=91, mechas=mechas, solta_da_touca=.16, touca=dict(na=84), linha=LINHA_M,
                perfil=((-60, 1.2), (-12, 1.0), (-6, .1), (-2, -.6), (4, -.3), (8, .3), (13.4, 0), (30, 0)),
                correntes=[dict(para=a, raio=r, alturas=(1.0, -5.0, -11.0)) for a, r in ((PI, 10.2), (2.35, 10.0), (-2.35, 10.0))])


def preso_na_nuca(p):
    """Penteado para trás e amarrado na nuca, com um rabo curto e fios soltos na testa."""
    mechas = []
    for a, z, w in ((6, 19.4, 1.9), (22, 18.6, 2.0), (38, 17.3, 2.0), (52, 15.7, 2.0), (64, 14.2, 1.8)):     # da testa e da têmpora, por cima da orelha
        for q in (1, -1):
            mechas.append(dict(raiz=(7.0 * q * np.sin(g(a)), 6.7 * np.cos(g(a)) - .9), via=[(g(q * (a + (180 - a) * .50)), z), (g(q * (180 - (180 - a) * .14)), 11.2), (g(q * 176), 9.5)],
                               solta=(-.10, .60, .50, .10), largo=w, n=14, fino=.62, ponta=2.2, cheio=.24, raiz_larga=.7, cola=1.0))
    for q in (1, -1):                                          # do alto de trás, direto para o nó
        for x, y, a in ((.5, -2.0, 172), (2.2, -3.2, 152), (3.6, -2.4, 132)):
            mechas.append(dict(raiz=(x * q, y), via=[(g(q * a), 15.2), (g(q * (180 - (180 - a) * .5)), 12.0), (g(q * 178), 9.5)], solta=(-.10, .45, .45, .10), largo=1.7, n=11, fino=.60, ponta=2.2, cheio=.24, cola=1.0))
    meio = [(0, -10.4, 9.4), (0, -12.6, 9.0), (0, -13.6, 6.4), (0, -13.0, 2.0), (0, -12.0, -2.4), (0, -12.0, -6.4)]
    mechas.append(amarra((0, -11.4, 9.35), (0, -1, -.15), 1.10, fora=(0, 0, 1)))
    mechas += feixe(meio, (.7, .95, 1.45, 1.45, 1.1, .5), 8, 1.25, fora=(0, -.7, .7), onda=.3, n=13)
    mechas += feixe(meio, (.2, .3, .6, .6, .5, .2), 2, 1.2, fora=(0, -.7, .7), curtas=.05, n=9)
    mechas += franja((.6, 4.4), (((1.6, 18.2), (3.0, 16.0), (4.4, 12.4), .70, .9), ((1.0, 18.4), (1.6, 16.4), (1.9, 13.6), .50, 1.0), ((-.4, 18.2), (-2.2, 16.0), (-3.6, 13.0), .60, .9)), fino=.38, cheio=.45)
    return dict(volume=dict(lado=.45, frente=.40, tras=.60, topo=1.0), semente=101, mechas=mechas, linha=LINHA_M, solta_da_touca=.16, touca=dict(na=84),
                correntes=[dict(pontos=[(0, -12.6, 9.0), (0, -13.4, 3.6), (0, -12.0, -4.4)])])


PENTEADOS = penteados.PENTEADOS | {
    "cabelo_f103": chanel, "cabelo_f104": comprido_ondulado, "cabelo_f105": medio, "cabelo_f106": rabo_de_cavalo, "cabelo_f107": coque, "cabelo_f108": tranca_no_ombro,
    "cabelo_m102": curto_penteado, "cabelo_m103": raspado, "cabelo_m104": baguncado, "cabelo_m105": medio_repartido, "cabelo_m106": comprido_para_tras, "cabelo_m107": preso_na_nuca,
}
