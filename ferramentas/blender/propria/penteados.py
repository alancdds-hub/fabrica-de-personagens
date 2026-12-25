"""Os penteados da base própria, mecha por mecha. Só dados; quem faz a malha é cabelo.py.

Uma mecha:
    raiz   (x, y) onde nasce, vista de cima (cm; x = esquerda da pessoa, y = frente)
    para   ângulo em que chega à borda da cabeça (0 = testa, +1,57 = orelha esquerda, pi = nuca)
    ate    altura da ponta (cm; queixo = 0, olhos ~9, sobrancelha ~12)
    largo  meia-largura; solta = altura sobre a cabeça na raiz, no meio e na ponta; curva = arco visto de cima
    giro   quanto a ponta anda para o lado ao cair; abre = ponta para fora (+) ou para dentro (-); cola = 1 segue a nuca
"""
from __future__ import annotations

import numpy as np

PI = np.pi
LISTA = {
    "cabelo_f101": dict(sexo="f", nome="Chanel com franja de lado"),
    "cabelo_f102": dict(sexo="f", nome="Comprido solto"),
    "cabelo_m101": dict(sexo="m", nome="Curto de lado"),
}


def leque(de, ate, quantas, /, **m):
    """Mechas lado a lado, de um ângulo a outro. Valor (a, b) anda de a para b; função recebe o ângulo."""
    r = []
    for i, a in enumerate(np.linspace(de, ate, quantas)):
        k = i / max(1, quantas - 1)
        q = {"para": float(a)}
        for nome, v in m.items():
            q[nome] = v(a) if callable(v) else v
        q["ordem"] = k
        r.append(q)
    return r


def _treme(lista, sorte, ate=.5, para=.03, largo=.12, giro=.05, onda=0.0, vira=0.0, ginga=0.0, solta=0.0, abre=0.0):
    """Tira a regularidade: cada mecha sai um pouco diferente (sempre igual a cada vez que o programa roda)."""
    for m in lista:
        m["ate"] += sorte.uniform(-ate, ate)
        m["para"] += sorte.uniform(-para, para)
        m["largo"] *= 1 + sorte.uniform(-largo, largo)
        m["giro"] = m.get("giro", 0.0) + sorte.uniform(-giro, giro)
        if onda:
            m["onda"], m["voltas"], m["fase"] = onda * sorte.uniform(.6, 1.3), sorte.uniform(.7, 1.1), sorte.uniform(0, 6)
        if vira:
            m["vira"] = m.get("vira", 0.0) + vira * sorte.choice([-1, 1]) * sorte.uniform(.35, 1.0)
        if ginga:
            m["ginga"], m["ondas"], m["fase2"] = ginga * sorte.uniform(.5, 1.2), sorte.uniform(.7, 1.3), sorte.uniform(0, 1)
        if solta:
            h = sorte.uniform(-.4, 1.0) * solta
            m["solta"] = (m["solta"][0], m["solta"][1] + h * .7, m["solta"][2] + h)
        if abre:
            m["abre"] = m.get("abre", 0.0) + sorte.uniform(-1, 1) * abre
    return lista


def chanel(p):
    """Curto na altura do queixo, repicado, risca à esquerda, franja penteada para a direita, pontas que viram."""
    s = np.random.default_rng(4)
    rx, ri, rf = 1.9, -3.6, 5.6                      # risca: x, fim atrás, começo na frente
    risca = lambda a: (rx * (1 if np.cos(a) > -.6 else .5), float(np.interp(np.cos(a), [-1, .2, 1], [ri, 0.5, rf - .6])))
    mechas = []
    # por baixo: enche a nuca e os lados
    mechas += _treme(leque(1.36, 2 * PI - 1.36, 11, raiz=lambda a: (4.2 * np.sin(a), -1.45 + 4.4 * np.cos(a)), ate=lambda a: .6 - 1.6 * (np.cos(a) < -.4), largo=2.5,
                           solta=(.0, .15, -.15), abre=-1.5, n=8, fino=.55, cheio=.24), s, .7, vira=1.0)
    # corpo do cabelo: grandes, médias e finas misturadas
    mechas += _treme(leque(1.50, 2 * PI - 1.50, 9, raiz=risca, ate=lambda a: 1.4, largo=2.7, solta=(-.12, .55, .45), abre=-1.2, n=11, fino=.46, cheio=.34), s, 1.1, onda=.5, vira=1.3, ginga=.35, solta=.35, abre=.6)
    mechas += _treme(leque(1.70, 2 * PI - 1.70, 7, raiz=risca, ate=lambda a: 5.4, largo=2.1, solta=(-.10, .95, 1.0), abre=-.2, n=10, fino=.40, cheio=.42), s, 1.8, para=.08, onda=.5, vira=1.6, ginga=.4, solta=.4, abre=.8)
    mechas += _treme(leque(1.42, 2 * PI - 1.42, 8, raiz=risca, ate=lambda a: .4, largo=.75, solta=(-.1, .85, .95), abre=.4, n=11, fino=.30, cheio=.5), s, 1.6, para=.12, onda=.8, vira=1.8, ginga=.5, solta=.4, abre=1.1)
    # mechas que emolduram o rosto: a do rosto é mais comprida que as de trás
    for lado, a, z, w, g, v in ((1, 1.05, .6, 1.25, -.16, -1.3), (1, 1.27, 2.4, 1.7, -.05, -.9), (-1, 1.07, .0, 1.30, -.18, 1.3), (-1, 1.29, 1.9, 1.7, -.05, .9), (1, 1.12, 3.6, .55, -.05, 1.0), (-1, 1.15, 3.0, .55, -.05, -1.0)):
        mechas.append(dict(raiz=(rx, 3.8 if a < 1.2 else 2.0), para=lado * a, ate=z, largo=w, solta=(-.1, .75, .55), giro=lado * g, abre=-.7, n=12, fino=.40,
                           curva=.12 * lado, onda=.35 * lado, voltas=.9, fase=.5, vira=v, ginga=.25, cheio=.4))
    # franja: da risca para a direita, cada vez mais comprida; larga e fina alternadas, com a ponta virando
    for a, z, w, c, y, px, v in ((.36, 12.2, .75, .02, 5.4, -.3, .5), (.12, 11.3, 1.55, .16, 5.2, -.9, .9), (-.22, 11.9, .80, .22, 5.0, -.9, .7), (-.42, 10.5, 1.75, .26, 4.7, -1.1, 1.0), (-.70, 10.6, .95, .28, 4.3, -.9, .8),
                                 (-.88, 7.6, 1.55, .26, 3.9, -.6, 1.1)):
        mechas.append(dict(raiz=(rx - .1, y), para=a, ate=z, largo=w, solta=(-.1, 1.0, .5), curva=c, giro=-.06, puxa=(px, 0, 0), n=11, fino=.36, cheio=.36, vira=v))
    for a, z, w, c, y, px, v in ((.62, 11.0, 1.25, -.12, 5.0, .6, -.8), (.88, 8.2, 1.40, -.16, 4.3, .4, -1.0)):
        mechas.append(dict(raiz=(rx + .1, y), para=a, ate=z, largo=w, solta=(-.1, .95, .5), curva=c, giro=.05, puxa=(px, 0, 0), n=11, fino=.38, cheio=.36, vira=v))
    mechas.append(dict(raiz=(rx, 5.0), para=-.05, ate=10.6, largo=.40, solta=(-.1, 1.25, .8), curva=.18, puxa=(-1.0, 0, 0), n=10, fino=.3, cheio=.5, vira=1.0))
    return dict(volume=dict(lado=.95, frente=.60, tras=.95, topo=2.0), semente=4, mechas=mechas, perfil=((-60, -.6), (-1, -.9), (2, -.2), (6, .75), (10, .65), (13.4, 0), (30, 0)),
                linha=[(0, 16.0), (.5, 15.6), (.95, 13.8), (1.25, 11.2), (1.45, 8.8), (1.7, 7.0), (2.2, 5.0), (PI, 3.4)])


def comprido(p):
    """Comprido até o meio das costas, em ondas largas, risca quase no meio, franja em cortina, mechas à frente dos ombros."""
    s = np.random.default_rng(9)
    risca = lambda a: (.5 + .10 * np.sign(np.sin(a)), float(np.interp(np.cos(a), [-1, .2, 1], [-3.8, 0.2, 5.2])))
    junta = lambda a: (PI - a) * .30
    fim = lambda atras, lado_: lambda a: float(np.interp(abs(PI - a), [0, .75, 1.15, 1.50], [atras, atras + 2.0, lado_ - 4.0, lado_]))   # em U: dos lados acaba antes do ombro                 # dos lados para trás: passa por trás do ombro
    mechas = []
    mechas += _treme(leque(1.55, 2 * PI - 1.55, 8, raiz=lambda a: (4.4 * np.sin(a), -1.45 + 4.6 * np.cos(a)), ate=fim(-24.0, -5.5), largo=2.9, giro=junta,
                           solta=(.0, .1, -.4), n=13, fino=.66, cheio=.24), s, 1.0, onda=1.2, vira=1.5)
    mechas += _treme(leque(1.60, 2 * PI - 1.60, 8, raiz=risca, ate=fim(-22.5, -4.5), largo=2.8, giro=junta, solta=(-.12, .55, .4), n=15, fino=.50, cheio=.36), s, 1.6, para=.07, onda=1.5, vira=1.7,
                     ginga=.6, solta=.45, abre=.6)
    mechas += _treme(leque(1.75, 2 * PI - 1.75, 6, raiz=risca, ate=fim(-14.0, -1.5), largo=2.2, giro=junta, solta=(-.10, .95, .9), n=14, fino=.36, cheio=.40), s, 4.0, para=.10, onda=1.6, vira=1.8, ginga=.7, solta=.4, abre=.6)
    mechas += _treme(leque(1.55, 2 * PI - 1.55, 4, raiz=risca, ate=fim(-16.0, -4.0), largo=.80, giro=junta, solta=(-.1, 1.0, 1.0), n=14, fino=.30, cheio=.5), s, 5.0, para=.15, onda=1.8, vira=2.0, ginga=.8, solta=.3, abre=.7)
    for lado in (1, -1):
        # à frente do ombro
        for a, z, w, y, g, v, h, f in ((1.16, -15.5, 1.85, 3.0, -.34, -1.2, .70, .0), (1.34, -10.0, 1.7, 1.8, -.30, -.9, .55, .4), (1.05, -8.0, .65, 3.4, -.26, 1.4, 1.1, .7)):
            mechas.append(dict(raiz=(.5 + .15 * lado, y), para=lado * a, ate=z + 1.4 * lado, largo=w, solta=(-.1, h, h * .9), giro=g * lado, onda=1.5 * lado, voltas=1.15, fase=.6 + f,
                               n=15, fino=.38, curva=.10 * lado, vira=v * lado, ginga=.6 * lado, abre=.8, cheio=.4))
        # cortina: sai da risca para a frente e abre para o lado enquanto cai
        for a, g, z, w, y, h, v in ((.36, .24, 11.0, .95, 5.6, .85, .7), (.52, .36, 8.8, 1.45, 5.5, 1.05, 1.0), (.74, .34, 5.0, 1.60, 5.2, 1.1, 1.2), (.95, .18, .0, 1.50, 4.5, .95, -1.0), (.60, .36, 7.4, .45, 5.4, 1.4, 1.3)):
            mechas.append(dict(raiz=(.5 + .12 * lado, y), para=lado * a, ate=z + .5 * lado, largo=w, solta=(-.1, h, .6), curva=.12 * lado, giro=g * lado, n=12, fino=.40, cheio=.36, vira=v * lado, ginga=.25))
    return dict(volume=dict(lado=.95, frente=.65, tras=.90, topo=2.0), semente=9, franjado=.35, perfil=((-60, 2.6), (-15, 2.2), (-8, 1.0), (-3, .2), (3, .25), (8, .75), (13.4, 0), (30, 0)), mechas=mechas,
                linha=[(0, 17.4), (.4, 16.9), (.95, 14.0), (1.25, 11.2), (1.45, 8.8), (1.7, 7.0), (2.2, 5.0), (PI, 3.4)],
                correntes=[dict(para=a, raio=r, alturas=z) for a, r, z in (
                    (PI, 9.6, (2.0, -7.0, -16.0)), (2.45, 9.4, (2.0, -7.0, -16.0)), (-2.45, 9.4, (2.0, -7.0, -16.0)), (1.85, 9.2, (2.0, -7.0, -16.0)), (-1.85, 9.2, (2.0, -7.0, -16.0)),
                    (.90, 9.2, (2.0, -8.0)), (-.90, 9.2, (2.0, -8.0)))])


def curto(p):
    """Curto penteado de lado: risca à esquerda dele, topete para a direita com a testa à mostra, lados rentes, nuca em pontas."""
    s = np.random.default_rng(21)
    cx, cy = 1.0, -4.6                                # redemoinho
    raiz = lambda a: (cx * .5 + 1.4 * np.sin(a), cy + 1.4 * np.cos(a))
    perto = lambda a: (5.6 * np.sin(a), -1.45 + 6.0 * np.cos(a))
    mechas = []
    # nuca e lados, rentes, em andares; os lados vão para trás
    mechas += _treme(leque(2.12, 2 * PI - 2.12, 8, raiz=perto, ate=lambda a: 3.6 + 3.2 * abs(np.sin(a)), largo=1.75, solta=(0, .10, .06), cola=1.0, n=7, fino=.40, cheio=.26), s, .5, giro=.08, vira=.5)
    mechas += _treme(leque(1.98, 2 * PI - 1.98, 8, raiz=perto, ate=lambda a: 7.0 + 1.4 * abs(np.sin(a)), largo=1.85, solta=(0, .32, .30), cola=1.0, n=7, fino=.38, cheio=.32), s, .9, giro=.12, vira=.8, solta=.15)
    mechas += _treme(leque(1.75, 2 * PI - 1.75, 8, raiz=raiz, ate=10.2, largo=2.0, solta=(-.1, .60, .70), cola=.8, n=9, fino=.36, cheio=.38), s, 1.1, giro=.10, vira=.6, solta=.3)
    for lado in (1, -1):
        for a, z, w, h, g in ((1.18, 10.4, 1.10, .20, .12), (1.42, 11.0, 1.35, .28, .14), (1.70, 10.6, 1.35, .34, .10)):
            mechas.append(dict(raiz=(5.0 * lado, 2.0 - 2.4 * (a - 1.1)), para=lado * a, ate=z, largo=w, solta=(-.05, h, h * .7), cola=1.0, giro=g * lado, n=7, fino=.42, cheio=.28))
        mechas.append(dict(raiz=(5.6 * lado, 1.2), para=lado * 1.27, ate=7.6, largo=.80, solta=(0, .12, .04), cola=1.0, giro=.05 * lado, n=7, fino=.35, cheio=.22))      # costeleta
    # do lado da risca (esquerdo dele): curto, penteado para trás
    for a, z, w, h, y, v in ((.86, 13.0, 1.15, .75, 3.8, .2), (1.08, 11.6, 1.35, .80, 2.6, .25), (1.40, 10.8, 1.60, .85, .8, .3), (1.80, 10.4, 1.60, .85, -1.6, .3)):
        mechas.append(dict(raiz=(3.0, y), para=a, ate=z, largo=w, solta=(-.1, h, h * .9), giro=.18, n=9, fino=.38, cheio=.36, vira=v))
    # topete: nasce na risca, sobe e cruza a testa por cima, caindo na têmpora direita
    for a, g, z, w, y, h, c, v in ((.10, -.10, 14.7, 1.05, 5.2, 1.35, .22, -.5), (-.28, -.15, 13.9, 1.55, 5.0, 1.75, .30, -.8), (-.62, -.12, 12.6, 1.75, 4.4, 1.85, .32, -.9), (-.90, .05, 11.3, 1.70, 3.4, 1.65, .28, .4),
                                   (-1.16, .12, 10.4, 1.60, 2.0, 1.35, .22, .4), (-1.50, .14, 10.6, 1.60, .2, 1.15, .14, .4), (-1.86, .10, 10.4, 1.60, -1.8, 1.0, .08, .4)):
        mechas.append(dict(raiz=(3.0, y), para=a, ate=z, largo=w, solta=(-.1, h, h * .62), curva=c, giro=g, n=12, fino=.36, cheio=.40, vira=v))
    # soltas: finas, por cima e uma na testa
    for a, z, w, y, h, c, v in ((-.12, 12.2, .42, 4.8, 1.55, .26, -1.1), (-.46, 13.0, .60, 4.0, 2.35, .34, -.9), (-1.02, 11.6, .60, 2.4, 2.05, .26, .6), (-1.68, 10.6, .60, -.6, 1.55, .12, .6), (1.25, 11.6, .55, 1.6, 1.25, 0, .5)):
        mechas.append(dict(raiz=(2.8, y), para=a, ate=z, largo=w, solta=(-.1, h, h * .75), curva=c, giro=-.05, n=11, fino=.32, cheio=.5, vira=v))
    # alto de trás, com as pontas soltas da cabeça
    mechas += _treme(leque(2.15, 2 * PI - 2.15, 6, raiz=raiz, ate=10.8, largo=1.8, solta=(-.1, .95, 1.15), n=9, fino=.36, cheio=.42), s, .9, giro=.10, vira=.5, solta=.3)
    return dict(volume=dict(lado=.40, frente=.45, tras=.50, topo=1.55), semente=21, mechas=mechas, solta_da_touca=.10, dente=.7, franjado=.55,
                linha=[(0, 17.6), (.3, 17.7), (.6, 17.0), (.86, 15.4), (1.04, 13.2), (1.14, 10.8), (1.25, 8.2), (1.36, 9.0), (1.47, 11.2), (1.56, 11.6), (1.85, 11.7), (2.02, 9.2), (2.3, 7.0), (PI, 4.9)])


PENTEADOS = {"cabelo_f101": chanel, "cabelo_f102": comprido, "cabelo_m101": curto}
