"""A forma da cabeça: contas puras (numpy), sem Blender e sem abrir arquivo nenhum.

Centímetros. Origem embaixo do queixo; x = esquerda da pessoa, y = frente, z = cima.

A pele é uma pilha de anéis fechados. Cada anel tem um ponto na frente, um de lado e um atrás, e pode ser inclinado:
do queixo à nuca, o anel sobe. É isso que faz o maxilar virar pescoço sem degrau. Um ponto da pele é (a, t):
`a` = ângulo em volta (0 = frente, pi = nuca), `t` = número do anel (com casas decimais).
"""
from __future__ import annotations

import numpy as np

PI = np.pi
# Colunas da tabela de anéis em medidas.py
YF, ZF, W, YS, ZS, YB, ZB, NF, EZ = range(9)


def curva(x, pts):
    """Curva suave que passa pelos pontos (x, y) sem passar do ponto (sem "barriga" entre eles)."""
    xs, ys = np.array(pts, float).T
    x = np.clip(np.asarray(x, float), xs[0], xs[-1])
    d = np.diff(ys) / np.diff(xs)
    m = np.concatenate([[d[0]], np.where(d[:-1] * d[1:] > 0, 2 * d[:-1] * d[1:] / (d[:-1] + d[1:] + 1e-12), 0), [d[-1]]])
    i = np.clip(np.searchsorted(xs, x, side="right") - 1, 0, len(xs) - 2)
    h = xs[i + 1] - xs[i]
    t = (x - xs[i]) / h
    return ((2 * t**3 - 3 * t**2 + 1) * ys[i] + (t**3 - 2 * t**2 + t) * h * m[i]
            + (-2 * t**3 + 3 * t**2) * ys[i + 1] + (t**3 - t**2) * h * m[i + 1])


def passar(pts, u):
    """Curva que passa pelos pontos (Catmull-Rom centrípeta: não faz laço), em `u` de 0 a 1. Devolve também onde cai cada ponto."""
    pts = np.asarray(pts, float)
    no = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1) ** .5)])
    no /= no[-1]
    ext = np.concatenate([[2 * pts[0] - pts[1]], pts, [2 * pts[-1] - pts[-2]]])
    noe = np.concatenate([[2 * no[0] - no[1]], no, [2 * no[-1] - no[-2]]])
    i = np.clip(np.searchsorted(no, u, side="right") - 1, 0, len(pts) - 2) + 1
    k = lambda j: noe[j][:, None]
    P = lambda j: ext[j]
    x = u[:, None]
    A1 = (k(i) - x) / (k(i) - k(i - 1)) * P(i - 1) + (x - k(i - 1)) / (k(i) - k(i - 1)) * P(i)
    A2 = (k(i + 1) - x) / (k(i + 1) - k(i)) * P(i) + (x - k(i)) / (k(i + 1) - k(i)) * P(i + 1)
    A3 = (k(i + 2) - x) / (k(i + 2) - k(i + 1)) * P(i + 1) + (x - k(i + 1)) / (k(i + 2) - k(i + 1)) * P(i + 2)
    B1 = (k(i + 1) - x) / (k(i + 1) - k(i - 1)) * A1 + (x - k(i - 1)) / (k(i + 1) - k(i - 1)) * A2
    B2 = (k(i + 2) - x) / (k(i + 2) - k(i)) * A2 + (x - k(i)) / (k(i + 2) - k(i)) * A3
    return (k(i + 1) - x) / (k(i + 1) - k(i)) * B1 + (x - k(i)) / (k(i + 1) - k(i)) * B2, no


def suave(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def sino(x, centro, largura):
    return np.exp(-(((np.asarray(x, float) - centro) / largura) ** 2))


def normalizar(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def linha(tabela, t):
    """Linha da tabela de anéis em t (Catmull-Rom entre os anéis)."""
    n = len(tabela)
    t = np.clip(np.asarray(t, float), 0, n - 1)
    i = np.clip(t.astype(int), 0, n - 2)
    u = (t - i)[..., None]
    p0, p1, p2, p3 = tabela[np.maximum(i - 1, 0)], tabela[i], tabela[i + 1], tabela[np.minimum(i + 2, n - 1)]
    return 0.5 * (2 * p1 + (p2 - p0) * u + (2 * p0 - 5 * p1 + 4 * p2 - p3) * u**2 + (3 * p1 - p0 - 3 * p2 + p3) * u**3)


def casca(tabela, a, t):
    """Ponto da pele sem relevo (sem nariz, lábio nem órbita)."""
    a, t = np.broadcast_arrays(np.asarray(a, float), np.asarray(t, float))
    r = linha(tabela, t)
    s, c = np.sin(a), np.cos(a)
    frente = c >= 0
    e = np.where(frente, 2 / r[..., NF], 0.95)
    ca, sa = np.abs(c) ** e, np.abs(s) ** e
    cz = np.where(frente, np.abs(c) ** r[..., EZ], np.abs(c) ** 1.2)
    y = r[..., YS] + np.where(frente, r[..., YF] - r[..., YS], r[..., YB] - r[..., YS]) * ca
    z = r[..., ZS] + np.where(frente, r[..., ZF] - r[..., ZS], r[..., ZB] - r[..., ZS]) * cz
    return np.stack([r[..., W] * np.sign(s) * sa, y, z], -1)


def normal_da_casca(tabela, a, t):
    """Normal da pele sem relevo, por diferença."""
    a, t = np.broadcast_arrays(np.asarray(a, float), np.asarray(t, float))
    h = 0.02
    t0, t1 = np.clip(t - h, 0.03, len(tabela) - 1), np.clip(t + h, 0.06, len(tabela) - 1)
    du = casca(tabela, a + h, t) - casca(tabela, a - h, t)
    dv = casca(tabela, a, t1) - casca(tabela, a, t0)
    return normalizar(np.cross(du, dv))


def achar(tabela, x, z):
    """(a, t) do ponto da frente do rosto que, visto de frente, está em (x, z)."""
    x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float))
    ax = np.abs(x)
    baixo, cima = np.full(x.shape, 0.5), np.full(x.shape, 13.4)

    def ang(t):
        r = linha(tabela, t)
        return np.arcsin(np.clip(ax / r[..., W], 0, 0.9999) ** (r[..., NF] / 2))

    for _ in range(34):
        meio = 0.5 * (baixo + cima)
        acima = casca(tabela, ang(meio), meio)[..., 2] > z
        baixo, cima = np.where(acima, meio, baixo), np.where(acima, cima, meio)
    t = 0.5 * (baixo + cima)
    return np.sign(x) * ang(t), t


def dentro(p, poligono):
    """Quais pontos (n, 2) estão dentro do polígono."""
    p, q = np.asarray(p, float), np.asarray(poligono, float)
    r = np.zeros(len(p), bool)
    j = len(q) - 1
    for i in range(len(q)):
        (xi, zi), (xj, zj) = q[i], q[j]
        cruza = (zi > p[:, 1]) != (zj > p[:, 1])
        if zi != zj:
            r ^= cruza & (p[:, 0] < (xj - xi) * (p[:, 1] - zi) / (zj - zi) + xi)
        j = i
    return r
