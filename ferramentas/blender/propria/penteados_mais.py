"""Os penteados da BP2.8: três de mulher (109 a 111) e três de homem (108 a 110). Só dados, no formato de penteados_novos.py; quem
faz a malha é cabelo.py. LISTA e PENTEADOS daqui já trazem os de antes."""
from __future__ import annotations

import numpy as np

import penteados_novos
from penteados import _volta, curto, forro, g
from penteados_novos import LINHA_F, LINHA_M, amarra, feixe, franja, sortear, tranca
from superficie import PI

LISTA = penteados_novos.LISTA | {
    "cabelo_f109": dict(sexo="f", nome="Duas tranças"),
    "cabelo_f110": dict(sexo="f", nome="Curtinho repicado"),
    "cabelo_f111": dict(sexo="f", nome="Cacheado volumoso"),
    "cabelo_m108": dict(sexo="m", nome="Cacheado curto"),
    "cabelo_m109": dict(sexo="m", nome="Calvo com coroa"),
    "cabelo_m110": dict(sexo="m", nome="Topete para trás"),
}


def cacho(raiz, a, z0, z1, largo, roda=9.0, passo=3.4, solta=.8, fase=0.0, **mais):
    """Mecha em saca-rolhas: desce da altura z0 à z1 no ângulo `a`, indo e vindo `roda` graus para o lado e meio tanto para fora."""
    voltas = max((z0 - z1) / passo, .75)
    t = np.linspace(0, 1, int(np.ceil(voltas * 4)) + 1)
    giro = fase + 2 * PI * voltas * t
    via = [(g(a + roda * np.sin(q)), z0 + (z1 - z0) * k) for q, k in zip(giro, t)]
    fora = [solta + .55 * np.cos(q) * min(k * 3, 1) + .25 * k for q, k in zip(giro, t)]      # no alto da cabeça ainda não enrola
    return dict(raiz=raiz, via=via, solta=(-.3, *fora), largo=largo, **(dict(n=int(5 + voltas * 5), fino=.70, ponta=2.4, cheio=.52, raiz_larga=.55) | mais))


# ------------------------------------------------------------------ mulher
def duas_trancas(p):
    """Risca no meio e uma trança de cada lado, que nasce atrás da orelha e desce pela frente do ombro; franja leve."""
    mechas, correntes = [], []
    for k, q in enumerate((1, -1)):
        for y, a, z, w in ((5.4, 34, 16.0, 1.4), (4.2, 50, 15.2, 1.7), (2.6, 68, 14.8, 1.9), (.4, 92, 14.6, 2.0), (-1.8, 118, 14.4, 2.0), (-3.8, 146, 14.2, 2.0), (-5.2, 170, 13.8, 1.8)):
            mechas.append(dict(raiz=(.10 * q, y), via=[(g(q * a), z), (g(q * (a + (146 - a) * .48)), 12.4 if a < 90 else 10.8), (g(q * (a + (146 - a) * .93)), 6.8)], solta=(-.10, .55, .55, .2), largo=w, cola=1.0,
                               n=9, fino=.62, ponta=2.2, cheio=.25, raiz_larga=.6))
        meio = [(4.9 * q, -6.4, 6.6), (6.7 * q, -4.6, 2.0), (7.7 * q, -.6, -2.6), (7.9 * q, 4.0, -6.2), (7.5 * q, 8.6, -10.2), (7.2 * q, 12.0, -14.2)]
        mechas += [m | dict(corrente=k, cantos=5) for m in tranca(meio, 1.45, 3.5, [(.7 * q, -.7, .2), (.9 * q, -.4, .3), (.8 * q, .1, .6), (.5 * q, .6, .6), (.3 * q, .85, .4), (.2 * q, .95, .25)])]
        mechas.append(amarra((7.16 * q, 12.3, -14.8), (-.05 * q, .45, -1), .72, .28, fora=(0, 1, 0), corrente=k))
        mechas += [m | dict(corrente=k) for m in feixe([(7.18 * q, 12.2, -14.4), (7.1 * q, 13.0, -16.2), (7.0 * q, 13.5, -18.0), (7.0 * q, 13.6, -19.6)], (.4, .75, .7, .25), 5, .75, fora=(0, 1, 0), n=8, cheio=.45)]
        correntes.append(dict(pontos=[(7.7 * q, -.6, -2.6), (7.6 * q, 6.2, -8.0), (7.2 * q, 12.0, -14.2), (7.0 * q, 13.5, -18.6)]))
    mechas += franja((.0, 4.0), (((.7, 17.0), (1.6, 14.7), (2.0, 12.0), 1.0, .55), ((1.7, 16.7), (3.5, 14.3), (4.4, 11.6), 1.2, .50), ((2.6, 16.3), (5.2, 13.6), (6.6, 10.2), 1.2, .45),
                                 ((-.6, 17.0), (-1.3, 14.7), (-1.5, 12.2), 1.0, .60), ((-1.7, 16.7), (-3.4, 14.3), (-4.2, 11.4), 1.2, .50), ((-2.6, 16.3), (-5.1, 13.6), (-6.6, 10.4), 1.2, .45), ((.0, 17.1), (.2, 15.0), (-.2, 12.5), .55, .85)), n=11)
    return dict(volume=dict(lado=.70, frente=.50, tras=.75, topo=1.4), semente=113, mechas=mechas, linha=LINHA_F, solta_da_touca=.16, touca=dict(na=84), correntes=correntes)


def curtinho(p):
    """Bem curto e repicado: nuca rente em pontas, orelha meio coberta e franja comprida jogada para a direita."""
    _, tr = sortear(119)
    perto = lambda a, k=1.0: (5.4 * k * np.sin(g(a)), -1.45 + 6.0 * k * np.cos(g(a)))
    mechas = []
    for a in np.linspace(108, 252, 9):                          # nuca, rente
        q, d = _volta(a)
        mechas.append(dict(raiz=perto(a), via=[(g(a), 11.0), (g(a + q * d * .10), 7.0), (g(a + q * (d * .16 + 3)), 3.2 + d * .022 + tr(.5))], solta=(.0, .30, .32, .35 + tr(.15)), largo=1.55, cola=1.0, n=9, fino=.42, cheio=.32))
    for i, a in enumerate(np.linspace(84, 276, 10)):            # volta de trás e lados, em dois comprimentos
        q, d = _volta(a)
        mechas.append(dict(raiz=perto(a, .75), via=[(g(a + tr(3)), 14.8), (g(a + q * 3), 11.4), (g(a + q * 7 + tr(5)), 7.6 + (1.7 if i % 2 else 0) + tr(.4))], solta=(-.1, .75, .95, .90 + tr(.3)),
                           largo=1.75 + tr(.2), cola=.7, n=11, fino=.44, cheio=.36))
    for a in np.linspace(60, 300, 9):                           # alto: do redemoinho para fora, com a ponta solta
        mechas.append(dict(raiz=(1.4 + 1.1 * np.sin(g(a)), -2.6 + 1.1 * np.cos(g(a))), via=[(g(a + tr(5)), 18.4), (g(a - 6 + tr(5)), 15.2), (g(a - 10 + tr(8)), 11.8 + tr(.8))], solta=(-.2, .95, 1.20, 1.55 + tr(.4)),
                           largo=1.8 + tr(.2), cola=.4, n=12, fino=.42, cheio=.36))
    for q in (1, -1):                                           # à frente da orelha, até a maçã
        mechas.append(dict(raiz=(3.8 * q + .5, 2.8), via=[(g(q * 58), 14.4), (g(q * 69), 10.6), (g(q * 69), 7.0), (g(q * 62), 4.6 + .4 * q)], solta=(-.1, .60, .70, .45, .10), largo=1.25, cola=.5, n=12, fino=.42, ponta=1.8, cheio=.40))
        mechas.append(dict(raiz=(3.4 * q + .5, 2.0), via=[(g(q * 66), 14.6), (g(q * 80), 11.0), (g(q * 82), 7.6 - .3 * q)], solta=(-.1, .85, 1.05, .85), largo=1.25, cola=.5, n=11, fino=.42, cheio=.40))
    mechas += forro((2.0, 3.8), ((("x", .6, 17.0), ("x", -2.0, 15.4), ("x", -4.4, 13.4)), (("x", -.8, 17.0), ("x", -4.0, 15.0), (g(-58), 11.8)), (("x", 3.2, 16.6), ("x", 5.0, 14.4), (g(56), 11.6)), ((g(44), 16.4), (g(56), 14.2), (g(64), 11.0)), ((g(-50), 16.2), (g(-62), 13.8), (g(-68), 11.0))), 1.5)
    mechas += franja((2.0, 4.2), (((1.0, 17.4), (-.2, 14.8), (-2.0, 11.8), 1.25, .75), ((.0, 17.4), (-2.4, 14.6), (-4.6, 11.2), 1.45, .80), ((-1.2, 17.0), (-4.4, 14.0), (-6.6, 9.8), 1.45, .70), ((-2.2, 16.6), (-5.6, 13.6), (-7.5, 8.4), 1.3, .60),
                                  ((2.8, 16.9), (3.8, 14.6), (4.6, 12.0), 1.2, .55), ((3.6, 16.4), (5.6, 13.8), (6.8, 10.4), 1.2, .50), ((.4, 17.4), (-1.2, 15.0), (-3.4, 12.6), .55, 1.25), ((2.0, 17.2), (1.8, 15.0), (.8, 12.9), .60, .90)), n=11)
    return dict(volume=dict(lado=.75, frente=.60, tras=1.05, topo=1.7), semente=119, mechas=mechas, solta_da_touca=.10, dente=.45, franjado=.20,
                linha=[(0, 16.8), (.4, 16.5), (.85, 14.8), (1.05, 12.6), (1.16, 10.0), (1.26, 9.0), (1.38, 10.8), (1.56, 11.6), (1.85, 11.4), (2.05, 9.0), (2.4, 6.4), (2.8, 5.0), (PI, 4.7)])


def cacheado(p):
    """Cachos largos até o ombro, com muito volume: enchimento por baixo, duas camadas de cachos e uma franja de cachos curtos."""
    _, tr = sortear(127)
    risca = lambda a: (-.8, float(np.interp(np.cos(g(a)), [-1, .2, 1], [-3.6, .6, 4.6])))
    mechas = []
    for a in np.linspace(88, 272, 8):
        mechas.append(dict(raiz=risca(a), via=[(g(a), 15.0), (g(a), 7.0), (g(a), .5), (g(a), -2.2)], solta=(-.3, .0, .2, .1, -.8), largo=3.0, n=9, fino=.78, ponta=2.6, cheio=.20))
    for i, a in enumerate(np.linspace(68, 292, 10)):            # os compridos
        mechas.append(cacho(risca(a), a, 14.6, -4.4 + tr(.8) + (1.6 if i % 2 else 0), 1.95, roda=7.0, passo=8.0, solta=1.0, fase=i * 2.1, n=20))
    for i, a in enumerate(np.linspace(80, 280, 9)):             # por cima, mais curtos
        mechas.append(cacho(risca(a), a, 15.8, 3.0 + tr(1.0) + (2.0 if i % 2 else 0), 1.65, roda=8.0, passo=7.0, solta=1.55, fase=i * 1.7 + 1, n=15))
    for q in (1, -1):                                           # ao lado do rosto
        mechas.append(cacho((-.8, 3.8), 57 * q, 14.6, -1.4 + .8 * q, 1.45, roda=6.0, passo=7.0, solta=.75, fase=1.2 * q, n=19))
        mechas.append(cacho((-.8, 3.4), 67 * q, 14.8, 3.4 - .8 * q, 1.45, roda=6.5, passo=6.5, solta=1.15, fase=2.4 * q, n=15))
    mechas += forro((-.8, 4.0), ((("x", 1.6, 17.0), ("x", 4.0, 15.0), ("x", 5.8, 12.6), (g(58), 9.0)), (("x", -2.6, 16.8), ("x", -4.8, 14.6), (g(-56), 10.4)), (("x", .0, 17.0), ("x", 1.0, 15.4)), ((g(46), 16.2), (g(58), 13.6), (g(66), 9.6), (g(68), 5.0)), ((g(-46), 16.2), (g(-58), 13.6), (g(-66), 9.6), (g(-68), 5.0))), 1.7)
    mechas += franja((-.8, 4.4), (((.2, 17.4), (2.2, 15.4), (2.4, 12.4), 1.2, .95), ((1.2, 17.2), (4.4, 15.0), (4.8, 11.8), 1.35, .85), ((2.0, 16.8), (6.2, 14.0), (6.8, 10.0), 1.35, .75), ((-1.6, 17.4), (-3.4, 15.4), (-3.2, 12.4), 1.2, .95),
                                  ((-2.4, 17.0), (-5.6, 14.4), (-6.0, 10.8), 1.35, .80), ((-.6, 17.5), (.6, 15.8), (-.4, 13.2), .85, 1.25)), n=12, cheio=.50)
    return dict(volume=dict(lado=1.75, frente=.85, tras=2.0, topo=2.6), semente=127, mechas=mechas, perfil=((-60, 1.2), (-6, 1.2), (-1, .9), (4, 1.0), (9, .7), (13.4, 0), (30, 0)),
                linha=[(0, 16.6), (.5, 16.0), (.95, 13.8), (1.25, 11.2), (1.45, 8.8), (1.7, 7.0), (2.2, 5.0), (PI, 3.4)],
                correntes=[dict(para=a, raio=10.4, alturas=(3.0, -4.0)) for a in (PI, 2.1, -2.1)])


# ------------------------------------------------------------------ homem
def cacheado_curto(p):
    """Curto, de cachos miúdos: lados e nuca rentes, e o alto cheio de anéis que caem um pouco na testa."""
    _, tr = sortear(131)
    perto = lambda a, k=1.0: (5.6 * k * np.sin(g(a)), -1.45 + 6.2 * k * np.cos(g(a)))
    mechas = []
    for a in np.linspace(112, 248, 8):
        q, d = _volta(a)
        mechas.append(dict(raiz=perto(a), via=[(g(a), 11.0), (g(a + 5), 7.6), (g(a - 4), 4.6 + d * .036 + tr(.4))], solta=(.0, .35, .50, .25), largo=1.55, cola=1.0, n=9, fino=.62, ponta=2.4, cheio=.42))
    for i, a in enumerate(np.linspace(76, 284, 11)):            # volta: dois andares de anéis
        orelha = 1.6 if abs(180 - a) > 78 else 0
        mechas.append(cacho(perto(a, .85), a, 14.4, 9.2 + orelha + tr(.5), 1.45, roda=7.0, passo=4.6, solta=.70, fase=i * 2.3, cola=.7, n=11))
    for i, a in enumerate(np.linspace(12, 348, 11)):
        mechas.append(cacho((2.2 * np.sin(g(a)), -1.8 + 2.2 * np.cos(g(a))), a, 18.4, 14.2 + tr(.6), 1.55, roda=10.0, passo=4.4, solta=1.15, fase=i * 1.9, n=12))
    for x, z, w in ((-4.6, 12.8, 1.15), (-2.8, 13.4, 1.25), (-.8, 13.2, 1.2), (1.2, 13.8, 1.25), (3.2, 13.3, 1.2), (4.9, 12.9, 1.15)):     # na testa: descem e enrolam
        vai = .9 if x < 0 else -.9
        mechas.append(dict(raiz=(x * .5, 3.2), via=[("x", x * .9 - vai, 18.2), ("x", x + vai, 16.0), ("x", x + vai * .4, z)], solta=(-.3, 1.25, 1.35, .45), largo=w, n=12, fino=.60, ponta=2.2, cheio=.55))
    for q in (1, -1):
        mechas.append(dict(raiz=(5.4 * q, 1.9), via=[(g(q * 69), 12.6), (g(q * 72), 10.0), (g(q * 74), 7.6)], solta=(.0, .25, .25, .08), largo=.95, cola=1.0, n=8, fino=.40, cheio=.32))
        mechas.append(cacho((4.4 * q, 2.4), 62 * q, 15.4, 11.0, 1.25, roda=5.0, passo=4.4, solta=.55, fase=q, cola=.8, n=10))
    mechas += forro((.0, 3.2), ((("x", 1.4, 18.2), ("x", 2.6, 16.6)), (("x", -1.4, 18.2), ("x", -2.6, 16.6)), (("x", 3.0, 17.6), ("x", 5.2, 15.2)), (("x", -3.0, 17.6), ("x", -5.2, 15.2)), (("x", .0, 18.4), ("x", .0, 16.8))), 1.6)
    return dict(volume=dict(lado=.70, frente=.55, tras=.95, topo=1.7), semente=131, mechas=mechas, solta_da_touca=.12, franjado=.20, linha=curto(p)["linha"])


def calvo(p):
    """Calvo no alto, com a coroa de cabelo curto de uma têmpora à outra, por trás."""
    _, tr = sortear(137)
    mechas = []
    for a in np.linspace(114, 246, 9):                          # nuca, por baixo
        q, d = _volta(a)
        mechas.append(dict(arco=((g(a), 11.0), (g(a + q * d * .14), 5.0 + d * .036 + tr(.5))), solta=(.05, .22, .24, .05), largo=1.65, cola=1.0, n=8, fino=.50, cheio=.22, raiz_larga=.5))
    for i, a in enumerate(np.linspace(100, 260, 13)):           # volta de trás: nascem enterradas na beira de cima, e assim ela não é um corte reto
        q, d = _volta(a)
        mechas.append(dict(arco=((g(a - q * 5), 15.0 - d * .012 + tr(.35)), (g(a + q * 4 + tr(3)), 8.4 + (1.2 if i % 2 else 0) + d * .012 + tr(.4))), solta=(-.12, .30, .38, .22), largo=1.75 + tr(.15), cola=1.0, n=9, fino=.48,
                           cheio=.22, raiz_larga=.45))
    for q in (1, -1):                                           # lados: penteados para trás, por cima da orelha
        for a, z, b, y, w in ((60, 11.0, 80, 10.4, .95), (62, 12.4, 94, 11.8, 1.15), (68, 13.6, 108, 12.0, 1.30), (80, 14.2, 118, 11.2, 1.45)):
            mechas.append(dict(arco=((g(q * a), z), (g(q * b), y)), solta=(-.10, .26, .32, .16), largo=w, cola=1.0, n=9, fino=.48, cheio=.24, raiz_larga=.40))
        mechas.append(dict(arco=((g(q * 66), 12.0), (g(q * 72), 7.4)), solta=(-.08, .20, .20, .05), largo=.90, cola=1.0, n=8, fino=.42, cheio=.24, raiz_larga=.45))
    return dict(volume=dict(lado=.35, frente=.30, tras=.45, topo=.50), semente=137, mechas=mechas, solta_da_touca=.12, linha=LINHA_M,
                touca=dict(na=84, nz=8, lisa=True, calva=[(0, 0), (.98, 0), (1.06, 10.4), (1.16, 12.6), (1.40, 13.9), (1.8, 14.4), (2.4, 14.8), (PI, 15.0)]))


def topete(p):
    """Lados e nuca aparados bem rentes; o alto comprido sobe da testa e cai para trás."""
    _, tr = sortear(139)
    mechas = []
    def para_tras(x, y, h, w, **mais):
        a, b = float(np.degrees(np.arctan2(x, 6.6))), float(np.sign(x) * (180 - abs(x) * 11))
        return dict(raiz=(x, y - abs(x) * .20), via=[(g(a * 1.10), 18.9 - abs(x) * .20), (g(a * 1.35), 20.2 - abs(x) * .22), (g(b), 19.4 - abs(x) * .3), (g(b), 16.2 + tr(.6))], solta=(-.25, h * .75, h, h * .55, .50), largo=w,
                    **(dict(n=15, fino=.60, ponta=2.2, cheio=.30, raiz_larga=.85) | mais))
    mechas += [para_tras(x, 6.7, h, w) for x, h, w in ((-5.0, 1.0, 1.6), (-3.3, 1.6, 1.8), (-1.5, 2.0, 1.9), (.4, 2.1, 1.9), (2.2, 1.8, 1.9), (3.9, 1.3, 1.7), (5.2, .9, 1.4))]         # a frente: levanta e dobra para trás
    mechas += [para_tras(x, 6.5, h, w, n=13, fino=.42, cheio=.42, raiz_larga=.5) for x, h, w in ((-2.5, 2.1, .85), (-.5, 2.5, .95), (1.4, 2.4, .85), (3.0, 1.9, .80))]                 # por cima, mais finas
    for a in np.linspace(118, 242, 7):                          # fim do alto, por cima da parte aparada
        mechas.append(dict(raiz=(1.6 * np.sin(g(a)), -3.0 + 1.6 * np.cos(g(a))), via=[(g(a), 18.2), (g(a + tr(5)), 15.4), (g(a + tr(6)), 12.8 + tr(.5))], solta=(-.2, .70, .75, .45), largo=1.8, cola=.8, n=10, fino=.46, cheio=.32))
    for q in (1, -1):                                           # lados do alto, penteados para trás
        for y, a, b, z in ((4.4, 46, 78, 15.4), (2.8, 60, 96, 14.8), (.8, 80, 116, 14.4)):
            mechas.append(dict(raiz=(3.7 * q, y), via=[(g(q * a), 17.4), (g(q * (a + b) / 2), 16.2), (g(q * b), z)], solta=(-.1, .75, .75, .35), largo=1.35, cola=.8, n=10, fino=.46, cheio=.34))
    mechas += forro((.0, 5.4), ((("x", 1.6, 18.8), ("x", 1.8, 18.0)), (("x", -1.6, 18.8), ("x", -1.8, 18.0)), (("x", .0, 18.9), ("x", .0, 18.0))), 1.4)
    return dict(volume=dict(lado=.35, frente=.45, tras=.55, topo=1.2), semente=139, mechas=mechas, solta_da_touca=.12, linha=LINHA_M, touca=dict(na=96, nz=16, lisa=True))


PENTEADOS = penteados_novos.PENTEADOS | {
    "cabelo_f109": duas_trancas, "cabelo_f110": curtinho, "cabelo_f111": cacheado,
    "cabelo_m108": cacheado_curto, "cabelo_m109": calvo, "cabelo_m110": topete,
}
