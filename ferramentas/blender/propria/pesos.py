"""Pesos dos ossos: conta de lugar, igual dos dois lados e igual para a pele e para a roupa. Nada é copiado de ninguém.

`do_lugar(p, medidas)` serve a qualquer ponto do corpo ou da roupa, fora das mãos, que são pesadas pelas voltas dos dedos.
"""
from __future__ import annotations

import numpy as np

from corpo import DEDOS, LADO
from superficie import suave

OSSOS = ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head",
         *(l + o for l in ("Left", "Right") for o in ("Shoulder", "UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot", "Toes",
                                                       "ThumbMetacarpal", "ThumbProximal", "ThumbDistal",
                                                       *(d + q for d in DEDOS for q in ("Proximal", "Intermediate", "Distal"))))]


COLO = .15                      # quanto a frente da saia, no alto da coxa, segue a canela
COMPRIDA = 4.5                  # cm a mais na divisa entre as pernas, na barra de saia comprida: sem isto ela fecha num bico ao andar


def do_lugar(p, m, saia=False, bota=False, joelho=(2, 20)) -> dict[str, np.ndarray]:
    """{osso: peso} para pontos (n, 3) em cm no repouso. `saia`: o pano passa de uma perna para a outra e não segue o joelho.
    `joelho`: de quantos cm acima dele a saia começa a dobrar e onde já dobrou toda.
    `bota`: o couro é duro e dobra no tornozelo e nos dedos em faixas mais largas que as da pele."""
    p = np.asarray(p, float)
    x, y, z = p.T
    ax, j = np.abs(x), m["juntas"]
    w = {}
    # costas: uma corrente de baixo para cima
    neck = m["marcos"][1]                      # altura da emenda com o rosto: ali o peso é todo do pescoço
    n = suave(neck - 3.6, neck - .4, z - .30 * np.maximum(ax - 4.2, 0))
    faixa = [suave(j[k][2] - d, j[k][2] + d, z) for k, d in (("spine", 5), ("chest", 5.5), ("upper", 5.5))] + [n]
    resto = np.ones(len(p))
    tronco = {}
    for osso, f in zip(("Hips", "Spine", "Chest", "UpperChest"), faixa):
        tronco[osso] = resto * (1 - f)
        resto = resto * f
    tronco["Neck"] = resto
    # braço: a divisa passa pela junta, um pouco mais para dentro em cima (o ombro redondo desce com o braço)
    xo, _, zo = j["ombro"]
    esc = xo / 12.2
    braco = suave(xo - 4.4 * esc, xo + 4.0 * esc, ax + .30 * (z - zo)) * suave(zo - 11 * esc, zo - 5.2 * esc, z)
    clav = (1 - braco) * suave(2.5 * esc, xo - 1.0, ax) * suave(zo - 7 * esc, zo + 1.5, z) * .75
    for k in tronco:
        tronco[k] = tronco[k] * (1 - braco) * (1 - clav / np.maximum(1 - braco, 1e-6))
    cot, pun = suave(j["cotovelo"][0] - 2.9, j["cotovelo"][0] + 2.9, ax), suave(j["punho"][0] - 2.6, j["punho"][0] + .6, ax)
    # perna: a divisa sobe por fora e desce na virilha
    zq = j["quadril"][2]
    perna = 1 - suave(zq - 6.5, zq + 4.8, z + .34 * (j["quadril"][0] - np.minimum(ax, 15)))
    meio = 3.2 * suave(m["marcos"][8] - 2.5, m["marcos"][8] + 2.5, z) + 1e-3
    if saia:                                   # de cima do gavião para baixo, a divisa entre as pernas vai se abrindo
        meio = meio + (6.5 - meio) * (1 - suave(m["marcos"][8] - 8, m["marcos"][8] + 6, z))
        meio = meio + COMPRIDA * (1 - suave(j["tornozelo"][2], j["joelho"][2], z))
    esq = suave(-meio, meio, x)
    joe, tor = 1 - suave(j["joelho"][2] - 3.6, j["joelho"][2] + 3.6, z), 1 - suave(j["tornozelo"][2] - 2.0, j["tornozelo"][2] + 4.6, z)
    if bota:
        tor = 1 - suave(j["tornozelo"][2] - 3.5, j["tornozelo"][2] + 10.5, z)
    if saia:                                   # a barra cai pelo joelho, com a dobra bem larga
        joe, tor = 1 - suave(j["joelho"][2] + joelho[0], j["joelho"][2] + joelho[1], z), 0 * z
        # Ao sentar, a frente do pano que acaba na coxa sumia na dobra do quadril: um pouco do peso da canela a leva para o colo.
        joe = np.maximum(joe, COLO * suave(2, 7, y) * (1 - suave(zq - 12, zq + 2, z)))
    ponta = suave(j["dedos_do_pe"][1] - (5.5 if bota else 3.2), j["dedos_do_pe"][1] + (2.2 if bota else 1.4), y) * tor
    for k in tronco:
        w[k] = tronco[k] * (1 - perna)
    for s, l in LADO.items():
        lado = (x * s > 0).astype(float)
        w[l + "Shoulder"] = clav * lado
        w[l + "UpperArm"] = braco * (1 - cot) * lado
        w[l + "LowerArm"] = braco * cot * (1 - pun) * lado
        w[l + "Hand"] = braco * cot * pun * lado
        q = perna * (esq if s == 1 else 1 - esq)
        w[l + "UpperLeg"] = q * (1 - joe)
        w[l + "LowerLeg"] = q * joe * (1 - tor)
        w[l + "Foot"] = q * joe * tor * (1 - ponta)
        w[l + "Toes"] = q * joe * tor * ponta
    return limitar(w)


def limitar(w: dict, quantos=4) -> dict:
    """No máximo quatro ossos por ponto, somando 1."""
    nomes = list(w)
    m = np.stack([w[k] for k in nomes], 1)
    m[m < .004] = 0
    if m.shape[1] > quantos:
        corte = np.sort(m, 1)[:, -quantos][:, None]
        m = np.where(m >= corte, m, 0)
        cheio = (m > 0).sum(1) > quantos          # empate: fica com os primeiros
        for i in np.nonzero(cheio)[0]:
            m[i, np.nonzero(m[i])[0][quantos:]] = 0
    m = m / np.maximum(m.sum(1, keepdims=True), 1e-9)
    return {k: m[:, i] for i, k in enumerate(nomes) if m[:, i].max() > 0}


def do_corpo(k) -> dict[str, np.ndarray]:
    """Pesos da pele inteira: a conta do lugar, e nas mãos as voltas da malha."""
    w = {o: np.zeros(len(k.v)) for o in OSSOS}
    for o, q in do_lugar(k.v, k.m).items():
        w[o] = q.copy()
    das_maos(k, w)
    for i in k.i_anel:
        for o in OSSOS:
            w[o][i] = float(o == "Neck")
    return limitar(w)


def das_maos(k, w) -> None:
    """Troca em `w` os pesos das mãos pelos das voltas da malha."""
    def por(i, partes):
        for o in OSSOS:
            w[o][i] = 0
        for o, q in partes.items():
            w[o][i] = q

    for s, l in LADO.items():
        for linha in k.M[s]:
            for i in linha:
                por(i, {l + "Hand": 1.0})
        for i in k.M[s][0]:
            por(i, {l + "Hand": .85, l + "LowerArm": .15})
        K = k.M[s][-1]
        for d, nome in enumerate(DEDOS):
            pr, me, di = [l + nome + q for q in ("Proximal", "Intermediate", "Distal")]
            tabela = [None, (.12, .88, 0, 0), (0, .85, .15, 0), (0, .5, .5, 0), (0, .15, .85, 0), (0, 0, .85, .15), (0, 0, .5, .5), (0, 0, .15, .85)]
            for r, linha in enumerate(k.D[s][d]):
                if r == 0:
                    for i in linha:
                        if i in K:
                            por(i, {l + "Hand": .62, pr: .38})
                    continue
                a, b, c_, e = tabela[r] if r < len(tabela) else (0, 0, 0, 1)
                for i in linha:
                    por(i, {l + "Hand": a, pr: b, me: c_, di: e})
        for v in range(3):
            i = k.D[s][v][0][3]
            por(i, {l + "Hand": .5, l + DEDOS[v] + "Proximal": .25, l + DEDOS[v + 1] + "Proximal": .25})
        mt, pr, di = [l + "Thumb" + q for q in ("Metacarpal", "Proximal", "Distal")]
        for r, linha in enumerate(k.Z[s]):
            a, b, c_, e = [(.65, .35, 0, 0), (.32, .68, 0, 0), (.06, .94, 0, 0), (0, .8, .2, 0), (0, .5, .5, 0), (0, .18, .82, 0), (0, 0, 1, 0), (0, 0, .8, .2), (0, 0, .5, .5), (0, 0, .15, .85)][r] if r < 10 else (0, 0, 0, 1)
            for i in linha:
                por(i, {l + "Hand": a, mt: b, pr: c_, di: e})
        for r, c, q in ((1, 1, .15), (2, 1, .2), (3, 1, .1), (1, 17, .2), (2, 17, .25), (3, 17, .12)):
            por(k.M[s][r][c], {l + "Hand": 1 - q, mt: q})
