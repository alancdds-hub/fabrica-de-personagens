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
    "cabelo_m101": dict(sexo="m", nome="Curto repicado"),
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


def _treme(lista, sorte, ate=.5, para=.03, largo=.12, giro=.05, onda=0.0):
    """Tira a regularidade: cada mecha sai um pouco diferente (sempre igual a cada vez que o programa roda)."""
    for m in lista:
        m["ate"] += sorte.uniform(-ate, ate)
        m["para"] += sorte.uniform(-para, para)
        m["largo"] *= 1 + sorte.uniform(-largo, largo)
        m["giro"] = m.get("giro", 0.0) + sorte.uniform(-giro, giro)
        if onda:
            m["onda"], m["voltas"], m["fase"] = onda * sorte.uniform(.6, 1.3), sorte.uniform(.7, 1.1), sorte.uniform(0, 6)
    return lista


def chanel(p):
    """Curto na altura do queixo, risca à esquerda, franja penteada para a direita."""
    s = np.random.default_rng(4)
    rx, ri, rf = 1.9, -3.6, 5.8                      # risca: x, fim atrás, começo na frente
    risca = lambda a: (rx * (1 if np.cos(a) > -.6 else .5), float(np.interp(np.cos(a), [-1, .2, 1], [ri, 0.5, rf - .6])))
    mechas = []
    # por baixo: enche a nuca e os lados
    mechas += _treme(leque(1.32, 2 * PI - 1.32, 14, raiz=lambda a: (4.2 * np.sin(a), -1.45 + 4.4 * np.cos(a)), ate=lambda a: .3 - .9 * (np.cos(a) < -.4), largo=2.1,
                           solta=(.0, .15, -.15), abre=-1.3, n=8, fino=.72, cheio=.22), s, .45)
    # por cima, dos dois lados e atrás
    mechas += _treme(leque(1.45, 2 * PI - 1.45, 12, raiz=risca, ate=lambda a: 1.6, largo=2.15, solta=(-.12, .50, .40), abre=-1.3, n=10, fino=.60), s, .9, onda=.5)
    # camada de cima, mais curta: dá o volume atrás
    mechas += _treme(leque(1.80, 2 * PI - 1.80, 9, raiz=risca, ate=lambda a: 6.0, largo=1.8, solta=(-.10, .85, .75), abre=-.7, n=9, fino=.50), s, 1.5, onda=.5)
    # mechas que emolduram o rosto: a do rosto é mais comprida que as de trás
    for lado, a, z, w, g in ((1, 1.03, 1.0, 1.15, -.16), (1, 1.24, 2.6, 1.55, -.05), (-1, 1.05, .6, 1.20, -.18), (-1, 1.26, 2.2, 1.55, -.05)):
        mechas.append(dict(raiz=(rx, 3.8 if a < 1.2 else 2.0), para=lado * a, ate=z, largo=w, solta=(-.1, .60, .45), giro=lado * g, abre=-.5, n=11, fino=.52,
                           curva=.12 * lado, onda=.35 * lado, voltas=.9, fase=.5))
    # franja: da risca para a direita, cada vez mais comprida; larga e fina alternadas
    for a, z, w, c, y, px in ((.34, 12.0, .85, .02, 5.5, -.5), (.10, 11.2, 1.45, .14, 5.3, -1.3), (-.20, 12.1, .95, .20, 5.1, -1.2), (-.40, 10.7, 1.55, .24, 4.8, -1.5), (-.68, 11.0, 1.0, .26, 4.4, -1.1),
                              (-.86, 8.2, 1.45, .24, 4.0, -.8)):
        mechas.append(dict(raiz=(rx - .1, y), para=a, ate=z, largo=w, solta=(-.1, .85, .45), curva=c, giro=-.06, puxa=(px, 0, 0), n=9, fino=.44, cheio=.32))
    for a, z, w, c, y, px in ((.60, 11.0, 1.15, -.12, 5.1, .7), (.86, 8.6, 1.30, -.16, 4.4, .5)):
        mechas.append(dict(raiz=(rx + .1, y), para=a, ate=z, largo=w, solta=(-.1, .80, .45), curva=c, giro=.05, puxa=(px, 0, 0), n=9, fino=.44, cheio=.32))
    # mechas finas soltas, para o corte não ficar liso
    for a, z, w, g, h, y in ((1.42, 3.4, .55, .10, .95, 1.0), (1.95, .6, .60, -.12, .95, 0.0), (2.6, 1.2, .60, .12, 1.0, -2.0), (-1.50, 3.0, .60, -.12, .95, 1.0), (-2.05, .4, .60, .14, .95, 0.0),
                             (-2.75, 1.0, .60, -.10, 1.0, -2.0), (.02, 9.9, .40, -.05, .95, 5.2)):
        mechas.append(dict(raiz=(rx, y), para=a, ate=z, largo=w, solta=(-.1, h, .8), giro=g, abre=-.6 if abs(a) > 1 else 0, puxa=(0, 0, 0) if abs(a) > 1 else (-1.2, 0, 0), n=9, fino=.35,
                           cheio=.5, curva=.08))
    return dict(volume=dict(lado=.65, frente=.55, tras=.70, topo=1.75), semente=4, mechas=mechas, perfil=((-60, -.8), (-1, -1.0), (2, -.35), (6, .55), (10, .55), (13.4, 0), (30, 0)),
                linha=[(0, 16.6), (.5, 16.2), (.95, 14.2), (1.25, 11.5), (1.45, 9.0), (1.7, 7.2), (2.2, 5.0), (PI, 3.6)])


def comprido(p):
    """Comprido até o meio das costas, risca no meio, franja em cortina, uma mecha à frente de cada ombro."""
    s = np.random.default_rng(9)
    risca = lambda a: (.10 * np.sign(np.sin(a)), float(np.interp(np.cos(a), [-1, .2, 1], [-3.8, 0.2, 5.2])))
    junta = lambda a: (PI - a) * .30                 # dos lados para trás: passa por trás do ombro
    mechas = []
    mechas += _treme(leque(1.50, 2 * PI - 1.50, 11, raiz=lambda a: (4.4 * np.sin(a), -1.45 + 4.6 * np.cos(a)), ate=-26.0, largo=2.45, giro=junta,
                           solta=(.0, .1, -.3), n=13, fino=.74, cheio=.22), s, 1.6, onda=.7)
    mechas += _treme(leque(1.52, 2 * PI - 1.52, 11, raiz=risca, ate=-24.0, largo=2.3, giro=junta, solta=(-.12, .50, .35), n=14, fino=.62), s, 2.6, onda=1.0)
    mechas += _treme(leque(1.75, 2 * PI - 1.75, 8, raiz=risca, ate=-14.0, largo=1.7, giro=junta, solta=(-.10, .85, .85), n=13, fino=.52), s, 4.0, onda=1.0)
    for lado in (1, -1):
        for a, z, w, y, g in ((1.14, -15.0, 1.60, 3.0, -.30), (1.32, 1.5, 1.6, 1.6, .02)):
            mechas.append(dict(raiz=(.15 * lado, y), para=lado * a, ate=z + .9 * lado, largo=w, solta=(-.1, .65, .55), giro=g * lado, onda=.7 * lado, voltas=1.2, fase=.6,
                               n=14 if z < 0 else 10, fino=.55, curva=.10 * lado))
        # cortina: sai da risca para a frente e abre para o lado enquanto cai
        for a, g, z, w, y, h in ((.30, .20, 11.6, .85, 5.9, .75), (.46, .40, 9.0, 1.35, 5.8, .95), (.68, .40, 5.8, 1.45, 5.4, 1.0), (.90, .24, 1.8, 1.40, 4.6, .85), (.58, .40, 9.9, .50, 5.6, 1.25)):
            mechas.append(dict(raiz=(.12 * lado, y), para=lado * a, ate=z + .4 * lado, largo=w, solta=(-.1, h, .55), curva=.10 * lado, giro=g * lado, n=11, fino=.46, cheio=.32))
    return dict(volume=dict(lado=.60, frente=.55, tras=.65, topo=1.65), semente=9, perfil=((-60, 2.2), (-15, 1.9), (-9, .6), (-3, -.2), (3, .05), (8, .55), (13.4, 0), (30, 0)), mechas=mechas,
                linha=[(0, 16.8), (.5, 16.3), (.95, 14.2), (1.25, 11.5), (1.45, 9.0), (1.7, 7.2), (2.2, 5.0), (PI, 3.6)],
                correntes=[dict(para=a, raio=r, alturas=z) for a, r, z in (
                    (PI, 9.6, (2.0, -8.0, -19.0)), (2.5, 9.4, (2.0, -8.0, -19.0)), (-2.5, 9.4, (2.0, -8.0, -19.0)), (1.95, 9.2, (2.0, -8.0, -18.0)), (-1.95, 9.2, (2.0, -8.0, -18.0)),
                    (.95, 9.4, (2.0, -8.0)), (-.95, 9.4, (2.0, -8.0)))])


def curto(p):
    """Curto repicado: alto com volume jogado para a direita dele, lados rentes penteados para trás, nuca em pontas."""
    s = np.random.default_rng(21)
    rx, ry = 1.6, -4.4                                # redemoinho
    raiz = lambda a: (rx * .5 + 1.4 * np.sin(a), ry + 1.4 * np.cos(a))
    perto = lambda a: (5.6 * np.sin(a), -1.45 + 6.0 * np.cos(a))
    para_tras = lambda a: .22 * np.sign(np.sin(a)) * max(0, 1 - abs(np.sin(a)) * .2) * (abs((a + PI) % (2 * PI) - PI) < 2.0)
    mechas = []
    # nuca e lados, rentes, em andares; os lados vão para trás
    mechas += _treme(leque(2.12, 2 * PI - 2.12, 9, raiz=perto, ate=lambda a: 2.9 + 3.4 * abs(np.sin(a)), largo=1.55, solta=(0, .10, .06), cola=1.0, n=7, fino=.42, cheio=.26), s, .5, giro=.08)
    mechas += _treme(leque(1.98, 2 * PI - 1.98, 9, raiz=perto, ate=lambda a: 6.4 + 1.4 * abs(np.sin(a)), largo=1.65, solta=(0, .28, .25), cola=1.0, n=7, fino=.42, cheio=.30), s, .9, giro=.12)
    mechas += _treme(leque(1.75, 2 * PI - 1.75, 9, raiz=raiz, ate=9.8, largo=1.75, solta=(-.1, .45, .50), cola=1.0, n=8, fino=.42), s, 1.0, giro=.12)
    for lado in (1, -1):
        for a, z, w, h, g in ((1.16, 10.2, 1.15, .20, .10), (1.40, 10.9, 1.35, .28, .12), (1.68, 10.4, 1.35, .34, .10)):
            mechas.append(dict(raiz=(5.0 * lado, 2.0 - 2.4 * (a - 1.1)), para=lado * a, ate=z, largo=w, solta=(-.05, h, h * .7), cola=1.0, giro=g * lado, n=7, fino=.42, cheio=.28))
        mechas.append(dict(raiz=(5.6 * lado, 1.2), para=lado * 1.26, ate=7.4, largo=.85, solta=(0, .12, .04), cola=1.0, giro=.05 * lado, n=7, fino=.35, cheio=.22))      # costeleta
        # passagem do alto para o lado
        for a, z, w, h in ((1.18, 12.3, 1.55, .70), (1.55, 11.9, 1.65, .75), (1.95, 11.6, 1.60, .75)):
            mechas.append(dict(raiz=(rx * .4 + 1.6 * lado, 1.4 - 2.8 * (a - 1.0)), para=lado * a, ate=z - (.6 if lado < 0 else 0), largo=w, solta=(-.1, h, h * .8), giro=.14 * lado, n=9, fino=.40, cheio=.34))
    # franja: risca do lado esquerdo dele; para a direita as mechas sobem e descem na diagonal, para a esquerda vão para trás
    for a, g, z, w, y, h, c in ((.30, -.2, 12.4, 1.20, 2.8, 1.45, .10), (.02, -.3, 11.5, 1.50, 2.6, 1.70, .20), (-.32, -.3, 10.6, 1.35, 2.2, 1.65, .26), (-.62, -.3, 9.4, 1.60, 1.6, 1.45, .28), (-.92, -.2, 9.0, 1.40, .9, 1.10, .22),
                                (.14, -.3, 12.7, .55, 2.0, 2.05, .24), (-.48, -.3, 10.9, .60, 1.6, 2.0, .32)):
        mechas.append(dict(raiz=(rx + .7, y - 1.4), para=a, ate=z, largo=w, solta=(-.1, h, h * .45), curva=c, giro=g, n=11, fino=.34, cheio=.36))
    for a, g, z, w, y, h, c in ((.62, .2, 12.2, 1.15, 2.8, 1.20, -.10), (.88, .25, 10.9, 1.30, 1.8, 1.0, -.12)):
        mechas.append(dict(raiz=(rx + .9, y - 1.4), para=a, ate=z, largo=w, solta=(-.1, h, h * .5), curva=c, giro=g, n=10, fino=.36, cheio=.36))
    # alto de trás
    mechas += _treme(leque(2.2, 2 * PI - 2.2, 6, raiz=raiz, ate=12.2, largo=1.7, solta=(-.1, .80, .80), n=8, fino=.42), s, .9, giro=.12)
    return dict(volume=dict(lado=.25, frente=.40, tras=.40, topo=1.55), semente=21, mechas=mechas, solta_da_touca=.10, dente=.8,
                linha=[(0, 17.2), (.5, 16.9), (.86, 15.4), (1.04, 13.0), (1.14, 10.6), (1.25, 8.0), (1.36, 8.8), (1.47, 11.2), (1.56, 11.6), (1.85, 11.7), (2.02, 9.0), (2.3, 6.8), (PI, 4.4)])


PENTEADOS = {"cabelo_f101": chanel, "cabelo_f102": comprido, "cabelo_m101": curto}
