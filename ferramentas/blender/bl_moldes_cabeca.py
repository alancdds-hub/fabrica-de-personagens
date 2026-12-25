"""Moldes de cabeça: capuz, chapéu de mago, elmo e chapéu de palha (chamados pelo bl_costura.py).

Além das grades, cada molde devolve em m.dados["cabelo"] como o cabelo se ajeita por baixo da peça. O plugin
(nucleo/ajuste_cabelo.gd) usa isso em qualquer penteado:
  "centro", "raios": a parte de dentro do chapéu, como um ovo. O cabelo que passa dele é apertado para dentro;
  "plano": [ponto, normal]: só mexe no cabelo deste lado do plano (acima da aba, atrás da boca do capuz);
  "acima": [ponto, normal] opcional: um segundo plano, que vale junto com o primeiro (a testeira do elmo);
  "some": [ponto, normal] opcional: o cabelo deste lado (e também do lado do "plano") não aparece.
Medidas no espaço do glTF (y para cima, z para a frente), o mesmo do modelo aberto no Godot.
"""
from __future__ import annotations

import math

import numpy as np

import bl_pintura as t
from bl_molde import (Grade, Manequim, Tronco, alisar_pesos, curva, faixa_sobre, sombra_ambiente, suave, tubo)
from bl_pintura import Tela, rgb


def gltf(p) -> list[float]:
    return [round(float(p[0]), 5), round(float(p[2]), 5), round(float(-p[1]), 5)]


class Cabeca:
    """Medidas do crânio (rosto + nuca), para o chapéu servir nos dois corpos."""

    def __init__(self, m: Manequim):
        self.m = m
        z0 = m.cab["C_Head"][2]
        nuca = m.P[(m.P[:, 2] > z0 + 0.02) & (np.abs(m.P[:, 0]) < 0.14)]
        self.pontos = np.concatenate([m.PR[m.PR[:, 2] > z0 - 0.02], nuca])
        self.topo = self.pontos[:, 2].max()
        cima = self.pontos[self.pontos[:, 2] > z0 + 0.09]  # acima das orelhas
        self.rx = np.abs(cima[:, 0]).max()
        self.y0, self.y1 = cima[:, 1].min(), cima[:, 1].max()
        self.cy, self.ry = (self.y0 + self.y1) / 2, (self.y1 - self.y0) / 2
        self.cz = self.topo - (self.rx + self.ry) / 2 * 1.02
        self.rz = self.topo - self.cz
        self.centro = np.array([0.0, self.cy, self.cz])
        self.k = self.rx / 0.109
        self.olhos = z0 + (self.topo - z0) * 0.36  # altura dos olhos

    def ovo(self, folga: float) -> dict:
        return {"centro": gltf(self.centro), "raios": [round(self.rx + folga, 5), round(self.rz + folga, 5),
                                                       round(self.ry + folga, 5)]}

    def tudo_na_cabeca(self, P: np.ndarray) -> np.ndarray:
        W = np.zeros((*P.shape[:-1], len(self.m.ossos)))
        W[..., self.m.osso("C_Head")] = 1.0
        return W


def inclinar(P: np.ndarray, eixo: np.ndarray, graus: float) -> np.ndarray:
    """Gira em volta do eixo x: positivo levanta a frente."""
    a = math.radians(graus)
    q = P - eixo
    y, z = q[..., 1].copy(), q[..., 2].copy()
    q[..., 1] = y * math.cos(a) + z * math.sin(a)
    q[..., 2] = -y * math.sin(a) + z * math.cos(a)
    return q + eixo


def _plano_da_aba(c: Cabeca, z: float, graus: float) -> list:
    a = math.radians(graus)
    return [gltf((0, c.cy, z)), gltf((0, math.sin(a), math.cos(a)))]


def _chapeu(m: Manequim, c: Cabeca, nc: int, z_aba: float, aba: float, perfil_aba, copa, graus: float):
    """Chapéu de revolução: (grade da aba, grade da copa, grade de dentro).
    perfil_aba(s, ang) -> subida da aba na fração s; copa = [(altura, fração do raio, recuo em y)]."""
    ang = 2 * np.pi * (np.arange(nc) / nc - 0.5)
    dirs = np.stack([np.sin(ang), -np.cos(ang)], 1)
    base = np.array([c.rx, c.ry]) + 0.014 * c.k
    anel = dirs * base
    eixo = np.array([0, c.cy, z_aba])

    def volta(xy, z):
        return np.concatenate([xy, np.broadcast_to(np.asarray(z, float), (nc,))[:, None]], 1) + [0, c.cy, 0]

    ss = np.linspace(0, 1, 7)
    cima = [volta(anel + dirs * (aba * s), z_aba + perfil_aba(s, ang)) for s in ss]
    baixo = [volta(anel + dirs * (aba * s), z_aba + perfil_aba(s, ang) - 0.004) for s in ss[::-1]]
    P_aba = inclinar(np.stack(baixo + cima[::-1]), eixo, graus)  # de dentro-embaixo até dentro-em cima
    linhas = [volta(anel * f + [0, dy], z_aba + h) for h, f, dy in copa]
    P_copa = inclinar(np.stack(linhas), eixo, graus)
    dentro = [volta(anel * 0.985, z_aba - 0.004), volta(anel * 0.96, z_aba + 0.02), volta(anel * 0.8, z_aba + 0.05)]
    P_dentro = inclinar(np.stack(dentro), eixo, graus)
    return P_aba, P_copa, P_dentro, ang


def chapeu_de_mago(m: Manequim, op: dict):
    c = Cabeca(m)
    k = c.k
    pano, fita = rgb(op.get("pano", "57609c")), rgb(op.get("fita", "3a2f4d"))
    z_aba = c.olhos + 0.078 * k
    graus = 9.0
    # Cone que amolece: dobra para trás e para o lado, com a ponta caída.
    alturas = np.linspace(0, 1, 15)
    copa = [(0.0, 1.0, 0.0)] + [
        (float(curva(h, [(0, 0), (0.6, 0.215), (1, 0.300)])) * k,
         float(curva(h, [(0, 1.0), (0.12, 0.93), (0.45, 0.62), (0.75, 0.36), (1, 0.05)])),
         float(curva(h, [(0, 0), (0.4, 0.004), (0.7, 0.045), (1, 0.165)])) * k) for h in alturas[1:]]

    def aba(s, ang):
        return (0.018 * s**2 * np.cos(2 * ang + 0.6) - 0.018 * s**1.5) * k

    nc = 72
    P_aba, P_copa, P_dentro, ang = _chapeu(m, c, nc, z_aba, 0.128 * k, aba, copa, graus)
    # Amassados do pano mole.
    hh = np.linspace(0, 1, P_copa.shape[0])[:, None]
    meio = P_copa.mean(1, keepdims=True)
    amasso = (0.05 * np.sin(hh * 26 + 1.3 * np.cos(ang[None])) * suave(0.25, 0.6, hh) * suave(1.0, 0.85, hh)
              + 0.03 * np.cos(5 * ang[None] + hh * 6) * suave(0.0, 0.3, hh))
    P_copa = meio + (P_copa - meio) * (1 + amasso[..., None])
    P_copa[..., 0] += (0.028 * k * suave(0.55, 1.0, hh))
    ga = Grade("aba", tubo(P_aba), ret=(0, 0, 1024, 420))
    gc = Grade("copa", tubo(P_copa), ret=(0, 424, 1024, 500), inverter=False)
    gd = Grade("dentro", tubo(P_dentro), ret=(0, 928, 512, 60), inverter=True)
    grades = [ga, gc, gd]
    for g in grades:
        g.W = c.tudo_na_cabeca(g.P)
    # Fita: faixa por cima da base da copa.
    cols = np.arange(gc.nc, dtype=float)[None]
    faixa = faixa_sobre(gc, "fita", np.linspace(0.05, 2.0, 4)[:, None], cols, 0.0035, (516, 928, 508, 90),
                        borda=0.001, fechada=True)
    grades.append(faixa)
    sombra_ambiente(m, grades, 0.10, corpo=False)
    m.dados["cabelo"] = {**c.ovo(0.010 * k), "plano": _plano_da_aba(c, z_aba, graus)}

    def base(g, cor):
        tela = Tela(g).encher(cor)
        return tela

    ta = base(ga, pano)
    s = np.abs(ta.linha - 6.5) / 6.5  # 1 junto da cabeça, 0 na beira
    ta.manchas(1, 0.25, 40)
    ta.dobras(4, 26, (0.05, 0.10), (0.004, 0.010), 0.22)
    ta.vezes(rgb("7d78a6"), suave(7.0, 6.0, ta.linha) * 0.55)  # lado de baixo
    ta.ambiente(forca=0.7)
    beira = np.where(ta.linha > 6.5, ta.linha - 7, 6 - ta.linha) / 6 * 0.128 * k
    ta.metal(beira - 0.006 * k, 0.0050 * k, t.OURO)
    ta.metal(beira - 0.016 * k + 9 * (ta.linha < 6.5), 0.0014 * k, t.OURO, sombra=0.1)

    tc = base(gc, pano)
    tc.manchas(2, 0.25, 40)
    tc.relevo(tubo(np.broadcast_to(amasso, P_copa.shape[:2]) * 14), 0.40)
    tc.dobras(7, 26, (0.06, 0.14), (0.004, 0.010), 0.25)
    tc.dobras(8, 14, (0.05, 0.10), (0.004, 0.008), 0.30, vertical=False, onde=suave(0.4, 0.7, tc.linha / gc.nl))
    tc.clarear(suave(0.6, 1.0, tc.linha / gc.nl) * 0.06)
    tc.ambiente(forca=0.7)
    s = np.random.default_rng(3)  # estrelas soltas bordadas
    larg = gc.U[2].max() * 2
    for i in range(9):
        lin = s.uniform(3.4, 9.5)
        col = (i + s.uniform(0.2, 0.8)) / 9 * (gc.nc - 1)
        u = gc.em(gc.U, lin, col)
        v = gc.em(gc.V, lin, col)
        if abs(col - (gc.nc - 1) / 2) < 2:
            continue
        tc.joia(t.estrela(tc.U - u, tc.V - v, s.uniform(0.007, 0.013) * k, 4, 0.3), 0.004, t.OURO)
    # Lua na frente, acima da fita.
    v0 = gc.em(gc.V, 4.4, (gc.nc - 1) / 2)
    lua = np.maximum(t.circulo(tc.U, tc.V - v0, 0.021 * k), -t.circulo(tc.U - 0.009 * k, tc.V - v0 - 0.004 * k, 0.0175 * k))
    tc.joia(lua, 0.006, t.OURO)

    td = base(gd, pano * 0.45)
    tf = base(faixa, fita)
    alt = faixa.V[-1].mean()
    tf.manchas(5, 0.2, 14)
    tf.ambiente(forca=0.4)
    tf.metal(np.abs(tf.V - alt / 2) - alt * 0.40, 0.0020 * k, t.OURO, sombra=0.1)
    fivela = np.abs(t.caixa(tf.U, tf.V - alt / 2, 0.017 * k, 0.014 * k, 0.003)) - 0.0032 * k
    tf.joia(fivela, 0.003, t.OURO)
    return grades, [ta, tc, td, tf], 1024


def chapeu_de_palha(m: Manequim, op: dict):
    c = Cabeca(m)
    k = c.k
    palha = rgb(op.get("palha", "e3c27d"))
    fita = rgb(op.get("fita", "a8483a"))
    z_aba = c.olhos + 0.080 * k
    graus = 10.0
    alto = c.topo + 0.022 * k - z_aba
    # Copa arredondada, com o tampo quase plano.
    copa = [(0.0, 1.0, 0.0), (alto * 0.25, 1.0, 0), (alto * 0.5, 0.985, 0), (alto * 0.72, 0.95, 0), (alto * 0.88, 0.86, 0),
            (alto * 0.97, 0.68, 0), (alto * 1.0, 0.45, 0), (alto * 1.01, 0.22, 0), (alto * 1.01, 0.02, 0)]

    def aba(s, ang):
        return (-0.022 * s**1.6 + 0.007 * s**2 * np.cos(3 * ang + 1.0) + 0.009 * s**2 * np.cos(2 * ang)) * k

    nc = 72
    P_aba, P_copa, P_dentro, ang = _chapeu(m, c, nc, z_aba, 0.125 * k, aba, copa, graus)
    ga = Grade("aba", tubo(P_aba), ret=(0, 0, 1024, 460))
    gc = Grade("copa", tubo(P_copa), ret=(0, 464, 1024, 400))
    gd = Grade("dentro", tubo(P_dentro), ret=(0, 868, 512, 60), inverter=True)
    grades = [ga, gc, gd]
    for g in grades:
        g.fixo = True  # a palha fica cor de palha; quem muda com a roupa é a fita
    for g in grades:
        g.W = c.tudo_na_cabeca(g.P)
    cols = np.arange(gc.nc, dtype=float)[None]
    faixa = faixa_sobre(gc, "fita", np.linspace(0.05, 1.35, 4)[:, None], cols, 0.0035, (516, 868, 508, 90),
                        borda=0.001, fechada=True)
    grades.append(faixa)
    sombra_ambiente(m, grades, 0.10, corpo=False)
    m.dados["cabelo"] = {**c.ovo(0.010 * k), "plano": _plano_da_aba(c, z_aba, graus)}

    def trancado(tela, raio):
        """Tranças de palha em espiral: cada volta com gominhos inclinados que se alternam."""
        volta = raio / (0.0095 * k)
        n = np.floor(volta)
        f = volta - n
        gomo = (tela.coluna / (tela.g.nc - 1) * 90 + 0.5 * (n % 2) + (f - 0.5) * 0.9) % 1
        tela.vezes(rgb("a87d3e"), np.exp(-((np.minimum(f, 1 - f)) / 0.10) ** 2) * 0.55)
        tela.vezes(rgb("b58a48"), np.exp(-((np.minimum(gomo, 1 - gomo)) / 0.11) ** 2) * 0.40)
        tela.clarear(np.exp(-(((gomo - 0.5) / 0.22) ** 2 + ((f - 0.55) / 0.25) ** 2)) * 0.28)
        sorte = np.random.default_rng(9).uniform(0, 1, (200, 400))
        q = sorte[n.astype(int) % 200, np.floor(tela.coluna / (tela.g.nc - 1) * 90).astype(int) % 400]
        tela.vezes(rgb("c89a55"), (q > 0.72) * 0.30)
        tela.clarear((q < 0.15) * 0.12)

    ta = Tela(ga).encher(palha)
    trancado(ta, np.where(ta.linha > 6.5, ta.Vf, ta.V) + 0.05)
    ta.vezes(rgb("8d6d55"), suave(7.0, 6.0, ta.linha) * 0.45)
    ta.ambiente(rgb("9a7a6a"), forca=0.6)
    beira = np.where(ta.linha > 6.5, ta.linha - 7, 6 - ta.linha) / 6 * 0.125 * k
    ta.vezes(rgb("a8783c"), suave(0.008 * k, 0.006 * k, beira) * 0.45)
    tc = Tela(gc).encher(palha)
    trancado(tc, tc.Vf + 0.002)
    tc.ambiente(rgb("9a7a6a"), forca=0.6)
    td = Tela(gd).encher(palha * 0.5)
    tf = Tela(faixa).encher(fita)
    alt = faixa.V[-1].mean()
    tf.manchas(5, 0.25, 14)
    tf.dobras(3, 24, (0.03, 0.08), (0.002, 0.005), 0.25, vertical=False)
    tf.ambiente(forca=0.4)
    tf.costura(np.abs(tf.V - alt / 2) - alt * 0.36, forca=0.5)
    return grades, [ta, tc, td, tf], 1024


def elmo(m: Manequim, op: dict):
    """Elmo aberto de guarda: calota com crista, testeira, protetor de face e de nuca."""
    c = Cabeca(m)
    k = c.k
    aco = rgb(op.get("aco", "b9c0cd"))
    nc = 72
    ang = 2 * np.pi * (np.arange(nc) / nc - 0.5)
    a = np.abs(ang)
    testa = c.olhos + 0.052 * k
    queixo = c.olhos - 0.058 * k
    nuca = c.olhos - 0.066 * k
    # Altura da borda em volta: sobe na testa, desce no lado do rosto, recua e desce na nuca.
    borda = curva(a, [(0, testa - 0.012 * k), (0.35, testa), (0.72, testa - 0.004 * k), (0.93, testa - 0.045 * k),
                      (1.08, queixo + 0.004 * k), (1.35, queixo - 0.004 * k), (1.62, queixo + 0.022 * k),
                      (1.95, nuca + 0.008 * k), (math.pi, nuca)])
    folga = 0.020 * k
    ax, ay, az = c.rx + folga, c.ry + folga, c.rz + 0.020 * k
    nl = 16
    P = np.zeros((nl + 1, nc, 3))
    for i, s in enumerate(np.linspace(0, 1, nl + 1)):
        # Do beiral ao topo, por ângulo de altura.
        zb = np.clip((borda - c.cz) / az, -0.999, 0.999)
        e = np.arcsin(zb) * (1 - s) + math.pi / 2 * 0.985 * s
        abre = np.where(e < 0, 1.0, np.cos(e))
        z = c.cz + az * np.sin(e)
        sino = 1 + 0.10 * suave(0.0, -0.5, (z - c.cz) / az) * suave(1.6, 2.4, a)  # a nuca abre como aba
        fecha = 1 - 0.05 * suave(0.0, -0.6, (z - c.cz) / az) * suave(1.7, 1.2, a)
        P[i] = np.stack([ax * abre * fecha * np.sin(ang), c.cy - ay * abre * sino * np.cos(ang), z], 1)
    # Quina no meio, da testa à nuca.
    quina = np.exp(-((np.minimum(a, math.pi - a)) / 0.10) ** 2)
    alto = suave(testa - 0.01, testa + 0.05, P[..., 2])
    P[..., 2] += 0.006 * k * quina * alto
    P[..., 1] -= 0.004 * k * quina * alto * np.sign(np.cos(ang))
    cal = Grade("calota", tubo(P), ret=(0, 0, 1024, 620))
    # Espessura: por dentro da borda.
    centro = np.array([0, c.cy, 0])
    dentro = np.stack([P[0], P[0] + (centro - P[0]) * [0.045, 0.045, 0], P[2] + (centro - P[2]) * [0.05, 0.05, 0],
                       P[5] + (centro - P[5]) * [0.05, 0.05, 0]])
    gd = Grade("dentro", tubo(dentro), ret=(0, 624, 1024, 90), inverter=True)
    grades = [cal, gd]
    for g in grades:
        g.W = c.tudo_na_cabeca(g.P)
    n = cal.nc - 1
    cols = np.arange(cal.nc, dtype=float)[None]
    # Testeira: cinta de latão por cima, em volta, na altura da testa.
    lin = np.stack([cal.linha_em_z(z) for z in (testa + 0.004 * k, testa + 0.012 * k, testa + 0.024 * k, testa + 0.032 * k)])
    cinta = faixa_sobre(cal, "cinta", lin, cols, 0.0045, (0, 718, 1024, 60), borda=0.0008, fechada=True)
    # Friso na borda inteira.
    friso = faixa_sobre(cal, "friso", np.array([0.0, 0.10, 0.42, 0.55])[:, None], cols, 0.0035, (0, 782, 1024, 44),
                        borda=0.0006, fechada=True)
    # Crista: fita grossa no meio, da testa até a nuca, passando pelo topo.
    l0 = float(cal.linha_em_z(testa + 0.026 * k, n / 2))
    sobe = np.concatenate([np.linspace(l0, nl - 0.25, 12)])
    grades += [cinta, friso]
    for meio, desce_ate in ((n / 2, l0), (0.0, float(cal.linha_em_z(testa - 0.01, 0.0)))):
        ls = np.linspace(desce_ate, nl - 0.02, 14)
        larg = 0.0105 * k
        passo = np.maximum(cal.em(cal.U, ls, np.full(14, n / 2 + 1.0)) - cal.em(cal.U, ls, np.full(14, n / 2)), 1e-4)
        off = np.minimum(larg / passo, n / 4 - 1)
        cc = meio + np.stack([off * d for d in (-1, -0.55, 0, 0.55, 1)], 1)
        cr = faixa_sobre(cal, "crista", ls[:, None], cc, 0.011 * k, (0, 830, 512, 60) if meio else (516, 830, 508, 60))
        h = np.array([0.0, 0.8, 1.0, 0.8, 0.0]) * 0.012 * k * suave(desce_ate, desce_ate + 0.8, ls)[:, None]
        P0 = cal.em(cal.P, *np.broadcast_arrays(ls[:, None], cc % n if not meio else cc))
        fora = P0 - c.centro
        fora[..., 0] = 0
        fora /= np.maximum(np.linalg.norm(fora, axis=2, keepdims=True), 1e-9)
        cr.P = P0 + fora * h[..., None]
        cr.fracoes()
        grades.append(cr)
    for g in grades:
        g.fixo = True
    sombra_ambiente(m, grades, 0.08, corpo=False)
    # Só a franja escapa pela abertura do rosto: o resto fica apertado dentro do elmo.
    a_p = math.radians(38)
    m.dados["cabelo"] = {**c.ovo(0.008 * k),
                         "plano": [gltf((0, c.y0 + 0.030 * k, testa - 0.004 * k)), gltf((0, math.cos(a_p), math.sin(a_p)))],
                         "acima": [gltf((0, 0, testa + 0.004 * k)), gltf((0, 0, 1))],
                         "some": [gltf((0, 0, c.olhos - 0.055 * k)), gltf((0, 0, -1))]}
    telas = []
    escuro = rgb("7d86a0")

    def metal_base(g):
        tela = Tela(g).encher(aco)
        # Brilho largo de metal polido: faixas claras que seguem a volta da peça.
        h = tela.coluna / (g.nc - 1)
        brilho = (np.exp(-((h - 0.37) / 0.030) ** 2) + 0.6 * np.exp(-((h - 0.44) / 0.012) ** 2)
                  + 0.8 * np.exp(-((h - 0.72) / 0.035) ** 2) + 0.7 * np.exp(-((h - 0.12) / 0.04) ** 2))
        tela.clarear(brilho * 0.55)
        tela.vezes(escuro, (np.exp(-((h - 0.29) / 0.045) ** 2) + np.exp(-((h - 0.62) / 0.05) ** 2)
                            + np.exp(-((h - 0.90) / 0.05) ** 2)) * 0.40)
        tela.manchas(3, 0.16, 26, escuro)
        telas.append(tela)
        return tela

    tc = metal_base(cal)
    tc.vezes(escuro, suave(testa, borda.min(), tc.Z) * 0.35)
    tc.ambiente(rgb("8088a8"), forca=0.9)
    # Rebites acima do friso, no lado do rosto e na nuca.
    u = (tc.coluna / n * 36) % 1 - 0.5
    d = t.circulo(u * tc.g.U[3].max() * 2 / 36, tc.V - 0.020 * k, 0.0030 * k)
    tc.joia(d + 9 * (tc.Z > testa - 0.002 * k), 0.003, t.PRATA)
    td = Tela(gd).encher(rgb("4a4654"))
    telas.append(td)
    alt = cinta.V[-1].mean()
    ci = Tela(cinta).encher(t.OURO[1])
    ci.metal(ci.V - alt / 2, alt * 0.52, t.OURO, sombra=0)
    u = (ci.coluna / n * 24) % 1 - 0.5
    ci.joia(t.circulo(u * cinta.U[1].max() * 2 / 24, ci.V - alt / 2, 0.0036 * k), 0.003, t.OURO)
    fr = Tela(friso).encher(t.OURO[1])
    fr.metal(fr.V - friso.V[-1].mean() / 2, friso.V[-1].mean() * 0.52, t.OURO, sombra=0)
    telas += [ci, fr]
    for cr in grades[-2:]:
        x = Tela(cr).encher(t.OURO[1])
        larg = cr.U.max(1)[2:-2].mean()
        x.metal(x.U, larg * 1.05, t.OURO, sombra=0, luz=0.0)
        telas.append(x)
    return grades, telas, 1024


def capuz(m: Manequim, op: dict):
    """Capuz com manto curto nos ombros."""
    c = Cabeca(m)
    k = c.k
    q = m.altura / 1.738
    pano, forro = rgb(op.get("pano", "8a8f6a")), rgb(op.get("forro", "5d5a4c"))
    galao = rgb(op.get("galao", "c9b27a"))
    pivo = np.array([0.0, m.cab["C_Neck"][1] - 0.012, m.z_pescoco - 0.012 * q])
    nphi, na = 40, 15
    phi = np.linspace(0, np.pi, nphi + 1)
    # Leque de arcos em volta do pescoço, como capota de carrinho: 0 = boca do capuz, 1 = nuca.
    graus = np.linspace(106, -24, na + 1)
    alcance = []
    for g in graus:
        d = np.array([0, math.cos(math.radians(g)), math.sin(math.radians(g))])
        alcance.append(((c.pontos - pivo) @ d).max())
    s = np.linspace(0, 1, na + 1)
    alcance = np.array(alcance) + curva(s, [(0, 0.034), (0.3, 0.032), (0.62, 0.050), (0.8, 0.036), (1, 0.016)]) * k
    alcance = np.maximum(alcance, 0.085 * q)
    for _ in range(3):
        alcance[1:-1] = (alcance[:-2] + 2 * alcance[1:-1] + alcance[2:]) / 4
    meia = curva(s, [(0, c.rx + 0.022 * k), (0.5, c.rx + 0.026 * k), (0.8, c.rx * 0.92), (1, 0.082 * q)])
    pesc = curva(s, [(0, 0.070), (0.5, 0.078), (1, 0.080)]) * q
    P = np.zeros((na + 1, nphi + 1, 3))
    for i, g in enumerate(graus):
        rad = math.radians(g)
        frente = np.array([0, math.cos(rad), math.sin(rad)])
        # Do pescoço sobe quase reto, abre na altura das orelhas e fecha redondo no alto.
        h = np.sin(phi) ** 0.72
        larg = np.sign(np.cos(phi)) * (pesc[i] + (meia[i] - pesc[i]) * suave(0.0, 0.55, h)) * np.sqrt(
            np.clip(1 - suave(0.45, 1.0, h) * (h ** 3.2), 0, 1))
        larg = np.where(np.abs(np.cos(phi)) < 1e-6, 0, larg)
        P[i] = pivo + np.outer(h * alcance[i], frente) + np.outer(larg, [1, 0, 0])
    # A boca avança um pouco no alto, fazendo sombra na testa.
    P[0, :, 1] -= 0.016 * k * np.sin(phi) ** 2
    ondas = 0.0045 * k * np.sin(s[:, None] * 17 + 1.5 * np.cos(phi)[None]) * suave(0.1, 0.35, s)[:, None]
    fora = P - (pivo + np.array([0, 0.02, 0.09 * k]))
    fora /= np.maximum(np.linalg.norm(fora, axis=2, keepdims=True), 1e-9)
    P = P + fora * ondas[..., None]
    # As orelhas não furam o pano: na altura delas ele abre para o lado, com passagem macia.
    orelha = c.pontos[(c.pontos[:, 2] > c.olhos - 0.07 * k) & (c.pontos[:, 2] < c.olhos + 0.03 * k)]
    x_or = np.abs(orelha[:, 0]).max()
    y_or = orelha[np.abs(orelha[:, 0]) > x_or - 0.012 * k][:, 1].mean()
    perto = np.exp(-((P[..., 2] - c.olhos + 0.02 * k) / (0.055 * k)) ** 2 - ((P[..., 1] - y_or) / (0.045 * k)) ** 2)
    falta = np.maximum(x_or + 0.014 * k - np.abs(P[..., 0]), 0) * suave(0.03, 0.06, np.abs(P[..., 0]))
    P[..., 0] += np.sign(P[..., 0]) * falta * np.minimum(perto * 1.3, 1)
    ghood = Grade("capuz", P, ret=(0, 0, 1024, 900), inverter=False)
    # Lado de dentro, a partir da boca.
    P_d = np.stack([P[0], P[0] - fora[0] * 0.006 + [0, 0.004, 0], P[1] - fora[1] * 0.008, P[3] - fora[3] * 0.009,
                    P[6] - fora[6] * 0.010])
    gd = Grade("forro", P_d, ret=(0, 904, 1024, 240), inverter=True)
    for g in (ghood, gd):
        W = np.zeros((*g.P.shape[:-1], len(m.ossos)))
        z = g.P[..., 2]
        cab = suave(m.z_pescoco + 0.01, m.z_pescoco + 0.10 * k, z)
        W[..., m.osso("C_Head")] = cab
        W[..., m.osso("C_Neck")] = (1 - cab) * 0.6
        W[..., m.osso("C_UpperChest")] = (1 - cab) * 0.4
        g.W = W
    # Manto: do pescoço aos ombros, por cima da roupa.
    folga = op.get("folga", 0.036) * q
    tr = Tronco(m, m.z_braco - 0.16 * q, lambda z, a: folga, nc=64, loft=14, folga_ombro=folga, mangas=False,
                gola_raio=(0.084 * q, 0.080 * q), gola_y=pivo[1] + 0.012,
                gola_z=(m.z_pescoco - 0.008 * q, m.z_pescoco + 0.030 * q))
    ang = 2 * np.pi * (np.arange(64) / 64 - 0.5)
    corpo = Grade("molde", tubo(tr.P), ret=(0, 0, 8, 8))
    corpo.W = m.pesos_perto(corpo.P, sem=("Hand", "LowerArm", "Bust"))
    n = corpo.nc - 1
    cols = np.arange(corpo.nc, dtype=float)
    topo = corpo.nl - 1.0
    a2 = np.abs((cols / n - 0.5) * 2)  # 0 na frente, 1 atrás
    desce = 9.4 + 1.6 * np.exp(-(a2 / 0.22) ** 2) + 1.2 * np.exp(-((1 - a2) / 0.22) ** 2) - 2.4 * np.exp(-((a2 - 0.48) / 0.20) ** 2)
    ls = np.linspace(0, 1, 11)[:, None]
    lin = (topo - desce) * (1 - ls) + topo * ls
    P_m = corpo.em(corpo.P, lin, cols[None])
    N = corpo.em(corpo.normais(), lin, cols[None])
    on = np.tanh(1.5 * (np.cos(9 * (cols / n) * 2 * np.pi + 0.7) + 0.5 * np.cos(14 * (cols / n) * 2 * np.pi)))
    P_m = P_m + N * (on[None] * 0.0065 * q * (1 - ls) ** 1.2 + 0.010 * q * (1 - ls) ** 2)[..., None]
    # No ombro a manga da roupa sobe quando o braço desce: o manto passa mais alto ali.
    P_m = P_m + N * (0.016 * q * np.exp(-((a2 - 0.5) / 0.20) ** 2)[None] * (1 - ls) ** 0.7)[..., None]
    P_m[:, -1] = P_m[:, 0]
    manto = Grade("manto", P_m, ret=(1028, 0, 1020, 560))
    manto.W = alisar_pesos(corpo.em(corpo.W, lin, cols[None]), 4)
    dobra = np.stack([P_m[0], P_m[0] - N[0] * 0.006, P_m[1] - N[1] * 0.008, P_m[2] - N[2] * 0.009])
    gdm = Grade("forro_manto", dobra, ret=(1028, 564, 1020, 90), inverter=True)
    gdm.W = np.stack([manto.W[0], manto.W[0], manto.W[1], manto.W[2]])
    grades = [ghood, gd, manto, gdm]
    sombra_ambiente(m, grades, 0.12)
    m.dados["cabelo"] = {**c.ovo(0.014 * k),
                         "plano": [gltf((0, c.y0 + 0.018 * k, c.cz)), gltf((0, 1, 0.12))],
                         "some": [gltf((0, 0, m.z_pescoco + 0.055 * k)), gltf((0, 0, -1))]}
    telas = []

    def base(g, cor):
        x = Tela(g).encher(cor)
        telas.append(x)
        return x

    tc = base(ghood, pano)
    tc.manchas(2, 0.22, 60)
    tc.relevo(ondas / (0.0045 * k), 0.30)
    tc.dobras(5, 30, (0.06, 0.18), (0.004, 0.010), 0.26, vertical=False, giro=0.3)
    tc.tecido(0.014)
    tc.costura(tc.U, forca=0.45)
    tc.ambiente(forca=0.75)
    tc.por(galao, tc.dentro(np.abs(tc.V - 0.011 * k) - 0.0065 * k))
    tc.costura(np.abs(tc.V - 0.011 * k) - 0.0065 * k, forca=0.8)
    zig = np.abs(((tc.U / (0.016 * k)) % 1) - 0.5) * 2
    tc.por(pano * 0.55, tc.dentro(np.abs(tc.V - 0.011 * k - (zig - 0.5) * 0.007 * k) - 0.0011 * k))
    tf = base(gd, forro)
    tf.vezes(rgb("57506a"), suave(0.0, 0.10 * k, tf.V) * 0.75)
    tm = base(manto, pano)
    tm.manchas(4, 0.22, 60)
    tm.relevo(on[None] * (1 - ls), 0.40)
    tm.dobras(6, 34, (0.05, 0.14), (0.004, 0.010), 0.24)
    tm.tecido(0.014)
    tm.ambiente(forca=0.8)
    tm.por(galao, tm.dentro(np.abs(tm.V - 0.014 * q) - 0.0075 * q))
    tm.costura(np.abs(tm.V - 0.014 * q) - 0.0075 * q, forca=0.8)
    nz = round(manto.U[0].max() * 2 / 0.020)
    zig = np.abs(((tm.coluna / n * nz) % 1) - 0.5) * 2
    tm.por(pano * 0.55, tm.dentro(np.abs(tm.V - 0.014 * q - (zig - 0.5) * 0.008 * q) - 0.0012 * q))
    # Broche que fecha o manto.
    vb = manto.V[-1, n // 2] - 0.022 * q
    tm.joia(t.circulo(tm.U, tm.V - vb, 0.013 * q), 0.007, t.OURO)
    tm.joia(t.estrela(tm.U, tm.V - vb, 0.0095 * q, 6, 0.55), 0.003, t.PRATA)
    tfm = base(gdm, forro)
    tfm.vezes(rgb("57506a"), 0.4)
    return grades, telas, 2048
