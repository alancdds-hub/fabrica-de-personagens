"""Os penteados da base própria, mecha por mecha. Só dados; quem faz a malha é cabelo.py.

Uma mecha:
    raiz   (x, y) onde nasce, vista de cima (cm; x = esquerda da pessoa, y = frente)
    via    por onde passa, até a ponta: (ângulo, altura), com 0 = testa, 90 graus = orelha esquerda, 180 = nuca;
           ou ("x", x, altura), um ponto visto de frente. Altura em cm: queixo = 0, olhos ~9, sobrancelha ~12, topo ~21
    solta  quanto se afasta da cabeça na raiz e em cada ponto de `via` (+ para fora, - para dentro)
    largo  meia-largura; fino = onde começa a afinar (0 a 1); ponta = quanto a folha é cheia; cheio = altura do gomo
    cola   1 = segue o crânio e a nuca em vez de cair reto
"""
from __future__ import annotations

import numpy as np

PI = np.pi
LISTA = {
    "cabelo_f101": dict(sexo="f", nome="Curto na altura do queixo (o de antes)"),
    "cabelo_f102": dict(sexo="f", nome="Comprido solto (o de antes)"),
    "cabelo_m101": dict(sexo="m", nome="Curto de lado (o de antes)"),
}


def g(graus: float) -> float:
    return float(np.radians(graus))


def _volta(graus):
    """180 = nuca; devolve (lado, quanto falta para a nuca em graus)."""
    d = 180 - graus
    return (1 if d >= 0 else -1), abs(d)


def forro(raiz, vias, largo=1.7):
    """Mechas rentes ao couro, por baixo da franja: tapam o vão que se via de lado."""
    return [dict(raiz=raiz, via=list(v), solta=(-.45, *([-.15] * (len(v) - 1)), -.35), largo=largo, n=9, fino=.60, cheio=.25) for v in vias]


def chanel(p):
    """Chanel de bico: mais curto na nuca, mais comprido na frente; risca à esquerda, franja penteada para a direita."""
    s = np.random.default_rng(4)
    tr = lambda q: s.uniform(-q, q)
    risca = lambda a: (1.9 - .7 * (np.cos(g(a)) < -.3), float(np.interp(np.cos(g(a)), [-1, .2, 1], [-3.4, 1.0, 4.6])))
    mechas = []
    fim = lambda a: float(np.interp(_volta(a)[1], [0, 60, 120], [2.9, 1.7, -.1]))
    # por baixo: enche, com a ponta para dentro
    for a in np.linspace(76, 284, 11):
        mechas.append(dict(raiz=risca(a), via=[(g(a), 15.0), (g(a), 8.0), (g(a), fim(a) + .4)], solta=(-.3, -.1, -.1, -1.3), largo=2.5, n=8, fino=.62, cheio=.22))
    # corpo: folhas largas que caem e viram para dentro e para a frente
    for a in np.linspace(66, 294, 11):
        q, d = _volta(a)
        a += tr(4)
        z = fim(a) + tr(.7)
        mechas.append(dict(raiz=risca(a), via=[(g(a + q * 5), 15.6), (g(a + q * 3), 9.0), (g(a - q * 1), 4.2), (g(a - q * (9 + tr(4))), z)],
                           solta=(-.35, .40 + tr(.15), .55 + tr(.25), .35, -.9 + tr(.6)), largo=2.25 + tr(.45), n=13, fino=.50, ponta=2.0, cheio=.36))
    # por cima: médias, em alturas diferentes, com a ponta um pouco solta; é o que quebra o contorno
    for a, z, w, o in ((80, 3.4, 1.35, .9), (101, 6.0, 1.7, 1.9), (128, 3.0, 1.9, .6), (150, 7.0, 1.5, 2.1), (174, 4.4, 2.0, .7), (199, 7.6, 1.5, 2.0), (222, 3.4, 1.9, .6), (246, 6.2, 1.7, 1.9), (270, 3.2, 1.4, .9)):
        q, d = _volta(a)
        mechas.append(dict(raiz=risca(a), via=[(g(a + q * 8), 16.4), (g(a + q * 6), 11.4), (g(a), z + 3.0), (g(a - q * 13), z)],
                           solta=(-.35, .75, 1.05, .95, o), largo=w, n=13, fino=.42, ponta=1.7, cheio=.42))
    # finas, uma aqui e outra ali
    for a, z, w, o, v in ((91, 1.4, .6, 1.5, -8), (139, 1.6, .55, 1.9, -9), (187, 3.0, .55, 1.4, 9), (234, 1.8, .55, 1.9, 9), (264, .9, .6, 1.4, 8)):
        mechas.append(dict(raiz=risca(a), via=[(g(a), 16.0), (g(a + v * .4), 9.6), (g(a), z + 3), (g(a - v), z)], solta=(-.1, 1.0, 1.25, .8, o), largo=w, n=12, fino=.35, cheio=.55))
    # emolduram o rosto: descem da risca, abrem na maçã e fecham no queixo
    for via, w, o in (([(g(44), 15.4), (g(58), 10.6), (g(60), 5.6), (g(50), .6)], 1.55, (-.1, .75, .80, .45, -.35)),
                      ([(g(-44), 15.6), (g(-60), 10.8), (g(-61), 5.4), (g(-49), -.2)], 1.65, (-.1, .75, .85, .45, -.35)),
                      ([(g(52), 14.8), (g(66), 9.6), (g(68), 5.4), (g(60), 2.6)], 1.1, (-.1, 1.05, 1.1, .8, .5)),
                      ([(g(-54), 14.8), (g(-68), 9.6), (g(-70), 5.6), (g(-61), 3.0)], 1.1, (-.1, 1.05, 1.1, .8, .5))):
        mechas.append(dict(raiz=(1.9, 3.6), via=via, solta=o, largo=w, n=14, fino=.46, ponta=1.8, cheio=.42))
    mechas += forro((1.9, 3.8), ((("x", -.8, 16.8), ("x", -3.4, 14.8), ("x", -5.6, 12.6), (g(-58), 9.0)), (("x", .4, 16.8), ("x", -1.6, 15.2), ("x", -3.6, 13.4)), (("x", 3.6, 16.4), ("x", 5.4, 14.2), (g(56), 10.0))))
    # franja: sai da risca, sobe um pouco e varre a testa para a direita dela, cada folha mais comprida que a outra
    for a, b, c, w, h in (((1.1, 16.9), (.5, 14.2), (-.6, 11.1), 1.0, .45), ((.2, 16.8), (-1.3, 14.0), (-2.9, 11.6), 1.4, .55), ((-.8, 16.6), (-3.0, 13.8), (-4.9, 10.9), 1.5, .5),
                          ((-1.8, 16.2), (-4.7, 13.4), (-6.7, 9.2), 1.55, .45), ((2.8, 16.6), (4.2, 14.0), (5.4, 11.3), 1.35, .40), ((3.6, 16.2), (6.0, 13.2), (7.2, 8.6), 1.5, .40),
                          ((.7, 17.0), (-.5, 13.9), (-2.1, 12.0), .50, 1.05), ((2.2, 16.9), (2.8, 14.3), (2.4, 12.0), .60, .75), ((-1.4, 16.8), (-4.0, 13.9), (-5.9, 11.7), .55, 1.1)):
        mechas.append(dict(raiz=(1.9, 4.6), via=[("x", *a), ("x", *b), ("x", *c)], solta=(-.4, h + .15, h, .15), largo=w, n=12, fino=.40, ponta=1.8, cheio=.44))
    return dict(volume=dict(lado=1.30, frente=.70, tras=1.60, topo=2.3), semente=4, mechas=mechas, perfil=((-60, -1.4), (-1, -1.3), (2, -.7), (6, .35), (10, .45), (13.4, 0), (30, 0)),
                linha=[(0, 16.0), (.5, 15.6), (.95, 13.8), (1.25, 11.2), (1.45, 8.8), (1.7, 7.0), (2.2, 5.0), (PI, 3.4)])


def comprido(p):
    """Comprido até o meio das costas: massa cheia que desce atrás do ombro, franja em cortina e uma mecha larga à frente de cada lado."""
    s = np.random.default_rng(9)
    tr = lambda q: s.uniform(-q, q)
    risca = lambda a: (.5, float(np.interp(np.cos(g(a)), [-1, .2, 1], [-3.8, 0.4, 4.8])))
    junta = lambda a, k: 180 - (180 - a) * k            # vai fechando para as costas, por trás do ombro
    mechas = []
    for a in np.linspace(78, 282, 9):
        mechas.append(dict(raiz=risca(a), via=[(g(a), 15.0), (g(a), 7.0), (g(junta(a, .74)), -3.0), (g(junta(a, .56)), -10.0), (g(junta(a, .52)), -17.0)],
                           solta=(-.3, -.1, -.1, .1, .2, -.4), largo=2.9, n=11, fino=.78, ponta=2.6, cheio=.20))
    # a massa: folhas largas com um S comprido; a ponta afina devagar e cada uma acaba numa altura
    for i, a in enumerate(np.linspace(72, 288, 9)):
        q, d = _volta(a)
        a += tr(3)
        v = (7 if i % 2 else -6) + tr(2)
        z = -23.6 + d * .045 + (2.4 if i % 2 else 0) + (.8 if i == 4 else 0) + tr(.6)
        mechas.append(dict(raiz=risca(a), via=[(g(a), 15.4), (g(a), 7.5), (g(junta(a, .76)), -2.0), (g(junta(a, .60) + v * .5), -9.0), (g(junta(a, .54) - v * .5), -16.0), (g(junta(a, .54) + v * .6), z)],
                           solta=(-.35, .40, .55, .65, 1.0 + tr(.2), .9, 1.1 + tr(.5)), largo=3.3 + tr(.3), n=18, fino=.52, ponta=1.55, cheio=.38))
    # por cima, mais curtas: camadas na altura do ombro e das costas
    for a, z, w, v in ((88, -6.0, 2.0, 5), (113, -15.5, 2.3, -6), (146, -21.0, 2.4, 7), (172, -13.0, 2.1, -7), (201, -21.8, 2.4, 7), (228, -13.5, 2.2, -6), (251, -18.5, 2.3, 5), (272, -6.5, 2.0, -5)):
        meio = (7.0 + z) / 2
        k = float(np.interp(-meio, [-1, 6], [.88, .66]))
        mechas.append(dict(raiz=risca(a), via=[(g(a), 16.2), (g(a), 9.5), (g(junta(a, k) + v * .5), meio), (g(junta(a, k * .86) - v), z)],
                           solta=(-.35, .8, 1.05, 1.35, 1.5), largo=w, n=15, fino=.40, ponta=1.5, cheio=.44))
    mechas += forro((.5, 4.2), ((("x", 2.4, 17.0), ("x", 4.6, 14.8), (g(52), 11.6), (g(60), 8.0)), (("x", -1.4, 17.0), ("x", -4.2, 14.8), (g(-52), 11.6), (g(-60), 8.0)), (("x", .5, 19.4), ("x", .9, 17.6)), (("x", 1.8, 19.0), ("x", 3.4, 16.6)), (("x", -.8, 19.0), ("x", -2.4, 16.6))), 1.9)
    for q in (1, -1):
        # à frente do ombro: uma larga e uma menor por cima
        mechas.append(dict(raiz=(.5, 2.6), via=[(g(q * 58), 15.0), (g(q * 74), 8.4), (g(q * 72), 2.0), (g(q * 54), -4.5), (g(q * 53), -10.5), (g(q * 40), -17.0 + q)],
                           solta=(-.3, .60, .85, .85, 1.0, 1.9, 1.7), largo=2.15, n=18, fino=.42, ponta=1.5, cheio=.44))
        mechas.append(dict(raiz=(.5, 3.2), via=[(g(q * 50), 15.4), (g(q * 66), 9.0), (g(q * 67), 3.5), (g(q * 58), -1.0), (g(q * 66), -6.5 - q)],
                           solta=(-.3, .95, 1.2, 1.2, 1.3, 2.2), largo=1.25, n=15, fino=.40, ponta=1.6, cheio=.48))
        # cortina: sobe da risca, abre na sobrancelha e acaba na maçã do rosto e no queixo
        for a, b, fim, w, h in (((1.2, 17.4), (3.1, 14.5), [("x", 6.0 * q + .1, 11.8), (g(q * 63), 8.2)], 1.35, .60), ((2.3, 17.0), (5.0, 13.8), [(g(q * 60), 9.6), (g(q * 65), 5.6), (g(q * 55), 1.8)], 1.65, .50),
                                ((.8, 17.6), (1.9, 15.0), [("x", (3.3 - .5 * q) * q, 12.2)], .65, .85)):
            via = [("x", a[0] * q + .3, a[1]), ("x", b[0] * q + .2, b[1]), *fim]
            mechas.append(dict(raiz=(.5 + .1 * q, 3.7), via=via, solta=(-.3, h + .30, h + .05, *np.linspace(h, .35, len(fim))), largo=w, n=14, fino=.42, ponta=1.8, cheio=.42))
    return dict(volume=dict(lado=1.25, frente=.70, tras=1.50, topo=2.4), semente=9, franjado=.35, perfil=((-60, 2.6), (-15, 2.2), (-8, 1.2), (-3, .7), (3, .8), (8, .75), (13.4, 0), (30, 0)), mechas=mechas,
                linha=[(0, 17.4), (.4, 16.9), (.95, 14.0), (1.25, 11.2), (1.45, 8.8), (1.7, 7.0), (2.2, 5.0), (PI, 3.4)],
                correntes=[dict(para=a, raio=r, alturas=z) for a, r, z in (
                    (PI, 10.4, (2.0, -7.0, -16.0)), (2.45, 10.2, (2.0, -7.0, -16.0)), (-2.45, 10.2, (2.0, -7.0, -16.0)), (1.85, 9.8, (2.0, -7.0, -16.0)), (-1.85, 9.8, (2.0, -7.0, -16.0)),
                    (.90, 9.6, (2.0, -8.0)), (-.90, 9.6, (2.0, -8.0)))])


def curto(p):
    """Curto penteado de lado: topete que sobe da risca e varre para a direita dele, lados baixos, nuca que afina no meio."""
    s = np.random.default_rng(21)
    tr = lambda q: s.uniform(-q, q)
    mechas = []
    alto = lambda a: (.9 + 1.2 * np.sin(g(a)), -3.4 + 1.2 * np.cos(g(a)))        # redemoinho
    perto = lambda a, k=1.0: (5.6 * k * np.sin(g(a)), -1.45 + 6.2 * k * np.cos(g(a)))
    # nuca, em três andares: as pontas descem para o meio
    for a in np.linspace(116, 244, 8):
        q, d = _volta(a)
        mechas.append(dict(raiz=perto(a), via=[(g(a), 11.0), (g(a + q * d * .12), 7.0), (g(a + q * d * .22), 3.9 + d * .034 + tr(.6))], solta=(.0, .25, .25, .08), largo=1.55, cola=1.0, n=9, fino=.45, cheio=.30))
    for a in np.linspace(104, 256, 8):
        q, d = _volta(a)
        mechas.append(dict(raiz=perto(a, .9), via=[(g(a - q * 3), 13.0), (g(a), 9.6), (g(a + q * (4 + d * .16)), 6.0 + d * .030 + tr(.7))], solta=(.0, .55, .60, .40 + tr(.2)), largo=1.65 + tr(.2), cola=1.0, n=10, fino=.42, cheio=.36))
    # alto de trás: saem do redemoinho e acabam soltas
    for i, a in enumerate(np.linspace(96, 264, 8)):
        q, d = _volta(a)
        mechas.append(dict(raiz=alto(a), via=[(g(a - 8), 17.6), (g(a - 4), 13.6), (g(a + 7 + tr(4)), 9.0 + tr(.9) + (1.6 if i % 2 else 0))], solta=(-.2, .80, 1.1, 1.5 + tr(.5)), largo=1.75 + tr(.25), cola=.5, n=11, fino=.40, cheio=.36))
    for q in (1, -1):
        # lados: baixos, penteados para trás, e a costeleta
        for a, b, z, w, o in ((58, 74, 11.4, 1.15, .40), (70, 90, 10.6, 1.30, .50), (86, 106, 10.4, 1.35, .55)):
            mechas.append(dict(raiz=(4.4 * q, 2.6 - (a - 58) * .10), via=[(g(q * a), 14.8), (g(q * (a + b) / 2), 12.6), (g(q * b), z)], solta=(-.05, o, o + .05, o * .7), largo=w, cola=.9, n=9, fino=.42, cheio=.36))
        mechas.append(dict(raiz=(5.4 * q, 1.9), via=[(g(q * 69), 12.6), (g(q * 72), 10.0), (g(q * 74), 7.3)], solta=(.0, .20, .16, .05), largo=.85, cola=1.0, n=8, fino=.35, cheio=.26))
    # do lado da risca: curtas, para trás
    for y, a, b, z, w, h in ((4.4, 40, 58, 13.2, 1.15, .95), (3.2, 52, 74, 12.0, 1.35, 1.0), (1.4, 70, 92, 11.2, 1.5, 1.0), (-.8, 92, 112, 10.8, 1.55, 1.0)):
        mechas.append(dict(raiz=(2.7, y), via=[(g(a), 17.0), (g((a + b) / 2), 14.8), (g(b), z)], solta=(-.1, h, h, h * .75), largo=w, n=10, fino=.40, cheio=.42))
    mechas += forro((2.7, 4.2), ((("x", .6, 17.8), ("x", -2.0, 16.2), ("x", -4.6, 14.4)), (("x", -.8, 17.6), ("x", -4.0, 15.6), (g(-60), 12.4)), (("x", 1.4, 17.8), ("x", .0, 16.8), ("x", -1.8, 15.6)), (("x", 1.0, 20.2), ("x", -1.4, 18.0)), (("x", -.6, 19.8), ("x", -3.6, 17.0))), 1.6)
    # topete: levanta na risca, passa por cima da testa e cai na têmpora
    for y, a, b, c, w, h in ((4.9, (1.3, 18.6), (-.4, 17.4), ("x", -1.9, 13.3), 1.15, 1.2), (4.8, (.4, 19.0), (-2.4, 17.0), ("x", -4.6, 12.5), 1.6, 1.65), (4.3, (-.5, 19.0), (-4.0, 16.4), ("x", -6.5, 11.3), 1.75, 1.75),
                             (3.4, (-1.5, 18.8), (-5.5, 15.6), (g(-66), 10.2), 1.75, 1.5)):
        mechas.append(dict(raiz=(2.7, y), via=[("x", *a), ("x", *b), c], solta=(-.35, h, h * .95, .35), largo=w, n=13, fino=.40, ponta=1.8, cheio=.50))
    for y, a, b, z, w, h in ((2.0, -62, -82, 10.8, 1.6, 1.45), (.4, -80, -100, 10.6, 1.6, 1.25), (-1.4, -98, -118, 10.4, 1.6, 1.1)):
        mechas.append(dict(raiz=(2.6, y), via=[(g(a + 8), 17.8), (g((a + b) / 2), 14.4), (g(b), z)], solta=(-.1, h, h * .9, h * .6), largo=w, n=12, fino=.40, cheio=.42))
    # soltas: duas na testa e três no contorno
    for y, via, w, o in ((4.7, [("x", 1.9, 17.8), ("x", .9, 16.0), ("x", .7, 13.4)], .60, (-.1, .9, .9, .2)), (4.8, [("x", .9, 18.8), ("x", -1.5, 16.8), ("x", -3.1, 11.8)], .7, (-.1, 2.2, 2.2, .5)),
                         (3.0, [("x", -1.0, 18.2), ("x", -4.8, 16.0), (g(-60), 11.8)], .60, (-.1, 2.1, 2.1, 1.5)), (1.0, [(g(-75), 17.4), (g(-88), 14.4), (g(-100), 11.6)], .60, (-.1, 1.8, 1.8, 1.5)),
                         (2.2, [(g(56), 17.0), (g(72), 14.6), (g(88), 12.2)], .60, (-.1, 1.3, 1.4, 1.3))):
        mechas.append(dict(raiz=(2.7, y), via=via, solta=o, largo=w, n=11, fino=.34, cheio=.55))
    return dict(volume=dict(lado=.60, frente=.50, tras=.90, topo=1.7), semente=21, mechas=mechas, solta_da_touca=.10, dente=.5, franjado=.20,
                linha=[(0, 17.6), (.3, 17.7), (.6, 17.0), (.86, 15.4), (1.04, 13.2), (1.14, 10.8), (1.25, 8.2), (1.36, 9.0), (1.47, 11.2), (1.56, 11.9), (1.85, 11.9), (2.02, 9.4), (2.3, 7.0), (PI, 4.9)])


PENTEADOS = {"cabelo_f101": chanel, "cabelo_f102": comprido, "cabelo_m101": curto}
