"""Armadura de placas em duas peças, chamada pelo bl_costura.py:
  couraca  (cima):  gibão acolchoado, couraça, gorjal, ombreiras, cotoveleiras, braçais, saia de lâminas e escarcelas
  grevas   (baixo): calça grossa com coxotes, joelheiras e grevas
O metal e o couro são "fixos" (não pegam a cor de roupa da receita); quem muda de cor é o pano.
"""
from __future__ import annotations

import math

import numpy as np

import bl_pintura as t
from bl_molde import Grade, Manequim, alisar_pesos, curva, faixa_sobre, pesos_da_saia, sombra_ambiente, suave, tubo
from bl_moldes_camisa import Camisa, cinto, pintar_extras, trocar_lado
from bl_moldes_tunica import SEM_MAO
from bl_pintura import Tela, aco, da_beira, perto_de, rgb


def acolchoado(x: Tela, passo: float, tinta=t.SOMBRA_FRIA) -> None:
    """Pespontos em losango com o miolo estufado."""
    a, b = (x.U + x.V) / passo, (x.U - x.V) / passo
    da, db = np.abs((a % 1) - 0.5), np.abs((b % 1) - 0.5)
    risco = np.minimum(0.5 - da, 0.5 - db) * passo
    x.vezes(tinta * 0.85, np.exp(-(risco / (passo * 0.07)) ** 2) * 0.75)
    x.vezes(tinta, np.exp(-(risco / (passo * 0.20)) ** 2) * 0.35)
    x.clarear(np.exp(-((da ** 2 + db ** 2) / 0.045)) * 0.16)


def friso(x: Tela, dist, k: float, larg: float = 0.0055, tons=t.OURO) -> None:
    """Debrum dourado encostado numa beira (dist = distância até ela)."""
    x.metal(dist - larg * k, larg * k, tons, sombra=0.5)


def rebites(x: Tela, dist, ao_longo, k: float, passo: float, dentro: float, raio: float = 0.0032, tons=t.PRATA) -> None:
    u = ((ao_longo / (passo * k)) % 1 - 0.5) * passo * k
    x.joia(np.hypot(u, dist - dentro * k) - raio * k, 0.003, tons)


def _lamina(m: Manequim, xs, raios, abre: float, ponta: float, centro, W_de, nl: int = 7, nc: int = 21,
            grossura: float = 0.004) -> tuple[np.ndarray, np.ndarray]:
    """Lâmina curva em volta do braço esquerdo: xs = [x de cada linha], raios = [(ry, rz)], abre = meio ângulo.
    Devolve (pontos, pesos); a última linha vira para dentro e dá a grossura."""
    a = np.linspace(-abre, abre, nc)
    P = np.zeros((nl + 1, nc, 3))
    for i in range(nl):
        x, (ry, rz) = xs[i], raios[i]
        recua = ponta * (np.abs(a) / abre) ** 2.5
        P[i] = np.stack([x - recua * suave(0, nl - 1, i), centro[1] + ry * np.sin(a), centro[2] + rz * np.cos(a)], 1)
    P[nl] = P[nl - 1] + (centro - P[nl - 1]) * [0, 1, 1] * (grossura / 0.08) - [0.004, 0, 0]
    W = np.zeros((nl + 1, nc, len(m.ossos)))
    for i in range(nl + 1):
        for osso, v in W_de(min(i, nl - 1) / (nl - 1)).items():
            W[i, :, m.osso(osso)] = v
    return P, W


def laminas_do_ombro(m: Manequim, k: float):
    """Ombreira esquerda: cúpula e duas lâminas que descem com o braço. (pontos, pesos, lugar na textura, tipo)"""
    centro = np.array([m.x_ombro, m.y_braco, m.z_braco])
    x0 = m.x_ombro

    def peso_ombro(de, ate):
        def f(s):
            v = de + (ate - de) * s
            return {"L_UpperArm": v, "L_Shoulder": (1 - v) * 0.65, "C_UpperChest": (1 - v) * 0.35}
        return f

    s = np.linspace(0, 1, 9)
    ry = curva(s, [(0, 0.040), (0.12, 0.062), (0.45, 0.090), (0.8, 0.096), (1, 0.097)]) * k
    rz = curva(s, [(0, 0.044), (0.12, 0.058), (0.45, 0.080), (0.8, 0.084), (1, 0.084)]) * k
    P1, W1 = _lamina(m, x0 - 0.046 * k + s * 0.120 * k, list(zip(ry, rz)), math.radians(112), 0.030 * k,
                     centro + [0, 0, -0.002], peso_ombro(0.10, 0.62), nl=9, nc=25)
    P2, W2 = _lamina(m, x0 + (0.050 + np.linspace(0, 1, 5) * 0.066) * k, [(v * k, w * k) for v, w in
                     zip(np.linspace(0.080, 0.087, 5), np.linspace(0.070, 0.076, 5))], math.radians(108), 0.026 * k,
                     centro + [0, 0, -0.002], peso_ombro(0.62, 0.80), nl=5, nc=25)
    P3, W3 = _lamina(m, x0 + (0.092 + np.linspace(0, 1, 5) * 0.066) * k, [(v * k, w * k) for v, w in
                     zip(np.linspace(0.072, 0.077, 5), np.linspace(0.064, 0.069, 5))], math.radians(104), 0.024 * k,
                     centro + [0, 0, -0.002], peso_ombro(0.82, 0.96), nl=5, nc=25)
    return ((P1, W1, (1010, 1344, 500, 240), "ombreira"), (P2, W2, (1010, 1590, 500, 110), "lamina"),
            (P3, W3, (1010, 1706, 500, 110), "lamina"))


def pintar_ombro(x: Tela, tipo: str, k: float) -> None:
    borda = np.minimum(x.Vf - 0.004 * k, da_beira(x))
    friso(x, np.maximum(borda, 0), k, 0.0052 if tipo == "ombreira" else 0.0036)
    if tipo == "ombreira":
        rebites(x, x.Vf - 0.004 * k, x.U, k, 0.034, 0.018)
        x.vezes(rgb("717a96"), np.exp(-((x.Vf - 0.052 * k) / (0.0015 * k)) ** 2) * 0.55)
        x.clarear(np.exp(-((x.Vf - 0.0555 * k) / (0.0015 * k)) ** 2) * 0.40)


def couraca(m: Manequim, op: dict):
    k = m.altura / 1.738
    fem = m.sexo == "f"
    pano, cor = rgb(op.get("pano", "8b8fa0")), rgb(op.get("aco", "bcc3d0"))
    c = Camisa(m, m.z_virilha - 0.050 * k, folga=0.014, abre=(0.036, 0.034), onda=0.006, onda_manga=0.03,
               gola_raio=(0.068, 0.066), nl_manga=16,
               perfil=[(0, 0.070, 0.076), (0.35, 0.058, 0.062), (0.6, 0.053, 0.056), (0.8, 0.046, 0.048), (1, 0.038, 0.040)])
    n, meio = c.n, c.n // 2
    corpo = c.corpo
    metais: list[tuple[Grade, str]] = []

    def placa(g: Grade, tipo: str) -> Grade:
        g.fixo = True
        metais.append((g, tipo))
        return g

    # Couraça: frente e costas numa casca só, com vinco no meio do peito e barriga que recolhe na cintura.
    z_c = m.z_cintura - 0.012 * k
    casca = c.colete("couraca", z_c, 0.0150, (0, 1004, 1000, 640), ate=1)
    N = casca.normais()
    N /= np.maximum(np.linalg.norm(N, axis=2, keepdims=True), 1e-9)
    ang = np.append(c.ang, np.pi)
    z = casca.P[..., 2]
    peito = np.exp(-((z - (m.z_peito + 0.010 * k)) / (0.085 * k)) ** 2)
    # No corpo feminino o vinco é largo e cheio: a placa fica lisa na frente, sem desenhar o busto.
    vinco = np.exp(-(ang / (0.10 if not fem else 0.42)) ** 2)[None]
    frente = suave(1.5, 0.6, np.abs(ang))[None]
    casca.P += N * (((0.007 if not fem else 0.018) * vinco * suave(m.z_braco + 0.02, m.z_peito + 0.03, z) + (0.012 if not fem else 0.004) * peito * frente) * k)[..., None]
    casca.P[0] += (casca.P[0] - [0, float(c.centro(z_c)), z_c]) * [0.05, 0.05, 0]  # beira de baixo levanta um pouco
    # Rigidez: a placa segue o tórax, não a pele.
    rij = m.pesos_perto(casca.P, sem=SEM_MAO + ("Arm", "Shoulder", "Bust", "Leg"))
    casca.W = alisar_pesos(rij * 0.75 + casca.W * 0.25, 6)
    casca.fracoes()
    placa(casca, "couraca")

    # Gorjal: anel que assenta nos ombros e sobe no pescoço.
    topo = corpo.nl - 1.0
    ls = np.linspace(0, 1, 6)[:, None]
    baixo = topo - 3.3 - 1.0 * np.exp(-((c.cols - meio) / 7.0) ** 2) - 0.5 * np.exp(-(np.minimum(c.cols, n - c.cols) / 8.0) ** 2)
    gorjal = c.sobre("gorjal", baixo[None] * (1 - ls) + topo * ls, c.cols[None], (0.021 - 0.006 * ls) * k, (0, 1660, 1000, 130),
                     borda=0.013 * k, fechada=True)
    placa(gorjal, "gorjal")
    gola = c.gola_em_pe(0.044, (0, 1796, 1000, 120), abre=0.25, larg=1.06)
    placa(gola, "gola")

    # Saia de lâminas: três voltas, cada uma por cima da de baixo.
    voltas = []
    z0 = m.z_cintura - 0.006 * k
    alto = 0.042 * k
    for i in range(3):
        zt, zb = z0 - i * alto, z0 - (i + 1) * alto - 0.012 * k
        lb, lt = corpo.linha_em_z(zb), corpo.linha_em_z(zt)
        s = np.linspace(0, 1, 5)[:, None]
        h = (0.0205 - 0.0085 * s - 0.0012 * i) * k
        v = c.sobre("lamina_saia", lb[None] * (1 - s) + lt[None] * s, c.cols[None], h, (0, 1922, 1000, 60), borda=0.004 * k, fechada=True)
        v.pintar = i == 0
        voltas.append(v)
        placa(v, "saia")
    # Escarcelas: quatro placas penduradas que andam com as coxas.
    z_e0, z_e1 = z0 - 3 * alto + 0.008 * k, m.z_virilha - (0.035 if not fem else 0.030) * k
    for lado in (1, -1):
        for j, (co, w) in enumerate(((10.0, 6.4), (24.5, 5.2))):
            la, lb = c.linha(z_e0, meio + co), c.linha(z_e1, meio + co)
            s = np.linspace(0, 1, 9)[:, None]
            d = np.linspace(-1, 1, 11)[None]
            larg = w * (1 - 0.10 * s) * np.where(s > 0.6, np.sqrt(np.clip(1 - ((s - 0.6) / 0.42) ** 2 * 0.55, 0, 1)), 1)
            h = (0.0125 + 0.0055 * s + 0.004 * (1 - d ** 2)) * k
            lin = la + (lb - la) * s
            e = c.sobre("escarcela", lin[::-1], meio + lado * (co + d * larg[::-1]) * 1.0, h[::-1],
                        (1010 if j == 0 else 1210, 1004, 190, 330), borda=0.003 * k, inverter=lado < 0)
            W = pesos_da_saia(m, e.P, e.W, m.z_quadril + 0.02, m.z_quadril - 0.05)
            e.W = np.broadcast_to(W[:, 5:6], W.shape).copy()
            e.pintar = lado > 0
            placa(e, "escarcela")

    # Braço: ombreira em três lâminas, cotoveleira e braçal.
    for P_, W_, ret, tipo in laminas_do_ombro(m, k):
        for g in c.por_par(tipo, P_, ret, inverter=True, W=W_):
            placa(g, tipo)
    cot = m.x_cotovelo
    s = np.linspace(-1, 1, 9)
    for g in c.bracal(cot - 0.050 * k, cot + 0.050 * k, (0.006 + 0.012 * np.sqrt(np.clip(1 - s ** 2, 0, 1)))[:, None] * k,
                      (1404, 852, 640, 130), linhas=9, nome="cotoveleira"):
        # Bico da cotoveleira para trás.
        a = np.linspace(0, 2 * np.pi, g.nc)
        g.P[:, :, 1] += 0.014 * k * np.exp(-((a - 1.5 * np.pi) / 0.5) ** 2)[None] * np.clip(1 - s ** 2, 0, 1)[:, None]
        g.fracoes()
        placa(g, "cotoveleira")
    for g in c.bracal(cot + 0.052 * k, m.x_mao - 0.016 * k, np.linspace(0.0075, 0.0070, 9)[:, None] * k, (1404, 986, 640, 330),
                      linhas=9):
        for lado, osso in (("L", 1), ("R", -1)):
            if g.P[0, 0, 0] * osso > 0:
                g.W[:] = 0
                g.W[..., m.osso(f"{lado}_LowerArm")] = 1
        placa(g, "bracal")
    if not fem:
        cinto(c, m.z_cintura + 0.002 * k, 0.012, 0.0230 * k, (1520, 1344, 520, 44), rgb("54382a"))

    sombra_ambiente(m, c.grades, 0.12)

    ct, mt = c.pano(pano, 0.8)
    acolchoado(ct, 0.042 * k)
    acolchoado(mt, 0.034 * k)
    ct.costura(ct.V - 0.014 * k, forca=0.6)
    vistos = set()
    for g, tipo in metais:
        if not g.pintar or g.ret in vistos:
            continue
        vistos.add(g.ret)
        x = aco(c.tela(g, cor), cor, 3 + len(vistos))
        x.ambiente(rgb("8088a8"), forca=0.9)
        fim = np.minimum(x.V, x.Vf)
        if tipo == "couraca":
            d_cava = perto_de(x, c.tr.anel) - 0.012 * k
            friso(x, d_cava, k)
            friso(x, x.V, k, 0.0062)
            rebites(x, x.V, x.U, k, 0.030, 0.018)
            x.vezes(rgb("8088a8"), np.exp(-((x.X) / (0.004 * k)) ** 2) * 0.25)
            fr = 9.0 * (x.Y > 0)
            # Dois arcos gravados que acompanham o peito, e um losango no meio.
            for q in (0.0, 0.012):
                arco = (x.Z - (m.z_peito + 0.075 * k - q * k)) + 4.2 * np.minimum(np.abs(x.X), 0.13 * k) ** 2 / k - 0.55 * np.abs(x.X)
                x.vezes(rgb("717a96"), np.exp(-(arco / (0.0014 * k)) ** 2) * 0.55 * (x.Y < 0) * (np.abs(x.X) < 0.125 * k))
            x.joia(t.losango(x.X, x.Z - (m.z_peito + 0.062 * k), 0.013 * k, 0.021 * k) + fr, 0.007, t.OURO)
            # Correias que juntam a frente e as costas.
            for zz in (m.z_cintura + 0.045 * k, m.z_cintura + 0.095 * k):
                azim = np.abs(np.arctan2(np.abs(x.X), -(x.Y - float(c.centro(zz)))) - np.pi / 2) * 0.13 * k
                d = t.caixa(azim, x.Z - zz, 0.032 * k, 0.0085 * k, 0.002)
                x.sombra_de(d, 0.005, 0.5)
                x.por(rgb("5a3d2c"), x.dentro(d))
                x.joia(np.abs(t.caixa(azim - 0.018 * k, x.Z - zz, 0.007 * k, 0.0105 * k, 0.002)) - 0.0022 * k, 0.002, t.OURO)
        elif tipo == "gorjal":
            friso(x, x.V, k, 0.0050)
            rebites(x, x.V, x.U, k, 0.034, 0.017)
        elif tipo == "gola":
            alto_g = g.em(g.extra["alt"], x.linha, x.coluna)
            x.metal((alto_g - 0.90) * 0.044 * k, 0.0046 * k, t.OURO)
            x.vezes(rgb("4a4654"), (x.linha > 3.4) * 0.8)
        elif tipo == "saia":
            friso(x, x.V, k, 0.0036)
            x.vezes(rgb("717a96"), suave(0.6, 1.0, x.V / np.maximum(x.V + x.Vf, 1e-6)) * 0.6)
            rebites(x, x.V, x.U, k, 0.060, 0.016)
        elif tipo == "escarcela":
            beira = np.minimum(da_beira(x), np.minimum(x.V, x.Vf + 0.02))
            friso(x, beira, k, 0.0046)
            meio_u = x.U
            x.vezes(rgb("717a96"), np.exp(-(meio_u / (0.0016 * k)) ** 2) * 0.35)
            x.clarear(np.exp(-((meio_u + 0.004 * k) / (0.0016 * k)) ** 2) * 0.35)
            for u in (-1, 1):
                x.joia(np.hypot(meio_u - u * 0.022 * k, x.Vf - 0.014 * k) - 0.0035 * k, 0.003, t.OURO)
        elif tipo in ("ombreira", "lamina"):
            pintar_ombro(x, tipo, k)
        elif tipo == "cotoveleira":
            friso(x, fim, k, 0.0040)
            volta = (x.coluna / (g.nc - 1) - 0.75) * 0.40 * k
            x.joia(t.estrela(volta, x.V - x.g.V[-1].mean() / 2, 0.020 * k, 6, 0.55), 0.007, t.OURO)
        elif tipo == "bracal":
            friso(x, fim, k, 0.0042)
            rebites(x, fim, x.U, k, 0.036, 0.015)
            volta = np.abs(((x.coluna / (g.nc - 1)) + 0.5) % 1 - 0.5) * 0.30 * k
            x.vezes(rgb("717a96"), np.exp(-((volta - 0.030 * k * (1 - x.V / 0.5)) / (0.0015 * k)) ** 2) * 0.5)
    pintar_extras(c)
    return c.pronto()


# ----------------------------------------------------------------------------- pernas

class Calca:
    """Calça: uma grade por perna (com a costura do meio) e um cós. nc colunas por perna; a coluna 0 é a frente
    no meio do corpo, a volta vai por fora até as costas e retorna pelo lado de dentro."""

    def __init__(self, m: Manequim, z_barra: float, folga, nc: int = 40, z_cos: float | None = None):
        self.m, self.k = m, m.altura / 1.738
        k, fora = self.k, nc // 2
        z_g = m.z_virilha + (0.010 if m.sexo == "m" else 0.022) * k  # gancho
        z_cos = z_cos or m.z_cintura - 0.035 * k
        zs = np.concatenate([np.linspace(z_barra, z_g - 0.10 * k, 18), np.linspace(z_g - 0.075 * k, z_g, 5)])
        a_fora = np.linspace(0, np.pi, fora + 1)
        P = np.zeros((len(zs), nc, 3))
        cy_q = 0.0
        perna = m.sem_braco & (m.P[:, 0] > 0.0)
        for i, z in enumerate(zs):
            q = m.P[perna & (np.abs(m.P[:, 2] - z) < 0.016)][:, :2]
            cx, cy = (q[:, 0].min() + q[:, 0].max()) / 2, (q[:, 1].min() + q[:, 1].max()) / 2
            ang = 2 * np.pi * np.arange(nc) / nc  # 0 = frente, +pi/2 = lado de fora
            dirs = np.stack([np.sin(ang), -np.cos(ang)], 1)
            ap = np.linspace(0, 2 * np.pi, 120, endpoint=False)
            nn = np.stack([np.sin(ap), -np.cos(ap)], 1)
            h = ((q - [cx, cy]) @ nn.T).max(0)
            cos = dirs @ nn.T
            r = np.where(cos > 0.05, h / np.maximum(cos, 1e-6), np.inf).min(1) + folga(z) * k
            anel = np.stack([cx + r * np.sin(ang), cy - r * np.cos(ang)], 1)
            anel[:, 0] = np.maximum(anel[:, 0], 0.0025 * k)
            w = float(suave(z_g - 0.09 * k, z_g, z))
            if w > 0:  # perto do gancho vira metade do contorno do quadril + a costura do meio
                rq = m.contorno(z, cy_q, a_fora) + folga(z) * k
                meia = np.stack([rq * np.sin(a_fora), cy_q - rq * np.cos(a_fora)], 1)
                t_in = np.linspace(1, 0, nc - fora + 1)[1:-1]
                dentro = np.stack([np.zeros(len(t_in)), meia[0, 1] + (meia[-1, 1] - meia[0, 1]) * t_in], 1)
                alvo = np.concatenate([meia, dentro])
                anel = anel * (1 - w) + alvo * w
            P[i] = np.concatenate([anel, np.full((nc, 1), z)], 1)
        P[-1, fora + 1:, 2] -= 0.022 * k * np.sin(np.linspace(0, np.pi, nc - fora + 1)[1:-1])
        self.fora, self.nc = fora, nc
        self.perna = Grade("perna", tubo(P), ret=(0, 0, 900, 1300), origem_u=0.25)
        self.dir = Grade("perna", self.perna.P * [-1, 1, 1], ret=self.perna.ret, origem_u=0.25, inverter=True, pintar=False)
        # Cós: do gancho à cintura, as duas metades numa volta só.
        zc = np.linspace(z_g, z_cos, 5)
        volta = np.concatenate([a_fora, 2 * np.pi - a_fora[1:-1][::-1]])
        C = np.zeros((5, len(volta), 3))
        for i, z in enumerate(zc):
            r = m.contorno(z, cy_q, np.where(volta > np.pi, 2 * np.pi - volta, volta)) + folga(z) * k
            C[i] = np.stack([r * np.sin(volta), cy_q - r * np.cos(volta), np.full(len(volta), z)], 1)
        C[0, :fora + 1] = P[-1, :fora + 1]
        C[0, fora + 1:] = P[-1, 1:fora][::-1] * [-1, 1, 1]
        self.cos = Grade("cos", tubo(C), ret=(0, 1304, 1100, 220))
        for g in (self.perna, self.cos):
            g.W = alisar_pesos(m.pesos_perto(g.P, sem=SEM_MAO + ("Arm", "Bust")), 3)
        # Na perna esquerda não pode sobrar peso da direita, senão a calça estica ao andar.
        for i, nome in enumerate(m.ossos):
            if "_R_" in nome:
                corte = suave(-0.02, 0.03, self.perna.P[..., 0])
                self.perna.W[..., i] *= 1 - corte
        self.perna.W /= self.perna.W.sum(-1, keepdims=True)
        meio = self.perna.P[..., 0] < 1e-6  # a costura do meio é das duas pernas
        self.perna.W[meio] = (self.perna.W[meio] + trocar_lado(m, self.perna.W[meio])) / 2
        self.dir.W = trocar_lado(m, self.perna.W)
        self.grades = [self.perna, self.dir, self.cos]

    def linha(self, z: float) -> float:
        return float(self.perna.linha_em_z(z, self.nc / 4))

    def par(self, nome, linhas, colunas, altura, ret, **k) -> list[Grade]:
        """Placa ou pano por cima das duas pernas."""
        g = faixa_sobre(self.perna, nome, linhas, colunas, altura, ret, **k)
        e = Grade(nome, g.P * [-1, 1, 1], ret=ret, inverter=not g.inverter, pintar=False)
        e.W = trocar_lado(self.m, g.W)
        self.grades += [g, e]
        return [g, e]


def grevas(m: Manequim, op: dict):
    k = m.altura / 1.738
    pano, cor = rgb(op.get("pano", "6d7080")), rgb(op.get("aco", "bcc3d0"))
    c = Calca(m, m.z_tornozelo + 0.015 * k, lambda z: curva(z, [(m.z_tornozelo, 0.010), (m.z_joelho, 0.010), (m.z_virilha, 0.010),
                                                                  (m.z_quadril, 0.008), (m.z_cintura, 0.006)]))
    nc = c.nc  # coluna 0 = frente
    todas = np.arange(nc + 1, dtype=float)
    a = todas / nc * 2 * np.pi  # 0 = frente, pi/2 = fora
    a = np.where(a > np.pi, a - 2 * np.pi, a)
    placas = []
    # Greva: canela inteira, vinco na frente, boca aberta embaixo para a bota.
    l0, l1 = c.linha(m.z_tornozelo + 0.030 * k), c.linha(m.z_joelho - 0.062 * k)
    s = np.linspace(0, 1, 12)[:, None]
    bico = 1.0 * np.exp(-(a / 0.55) ** 2)
    h = (0.010 + 0.010 * suave(0.35, 0.0, s) + 0.006 * np.exp(-(a / 0.22) ** 2)[None] * np.ones_like(s)) * k
    lin = l0 + (l1 + bico[None] - l0) * s
    placas.append((c.par("greva", lin, todas[None], h, (904, 0, 640, 640), borda=0.004 * k, fechada=True), "greva"))
    # Joelheira: cúpula na frente com asa do lado de fora.
    zj = m.z_joelho + 0.004 * k
    lj, alt = c.linha(zj), 0.066 * k
    la, lb = c.linha(zj - alt), c.linha(zj + alt)
    v, u = np.linspace(-1, 1, 11)[:, None], np.linspace(-1, 1, 15)[None]
    lin = np.where(v < 0, lj + (lj - la) * v, lj + (lb - lj) * v)
    larg = 8.8 * np.sqrt(np.clip(1 - (np.abs(v) * 0.80) ** 2.6, 0, 1))
    h = (0.0125 + 0.026 * np.clip(1 - v ** 2, 0, 1) ** 0.8 * np.clip(1 - u ** 2, 0, 1) ** 0.8) * k
    jo = c.par("joelheira", lin, (u * larg + 0.8), h, (904, 644, 420, 400), borda=0.006 * k)
    for g in jo:  # rígida: anda metade com a coxa, metade com a canela
        g.W[:] = g.W[5, 7]
    placas.append((jo, "joelheira"))
    # Lâmina entre a joelheira e o coxote, e o coxote.
    for nome, z0, z1, h0, ret, w in (("lamina_coxa", zj + 0.045 * k, zj + 0.092 * k, 0.0165, (904, 1048, 420, 110), 9.4),
                                     ("coxote", zj + 0.078 * k, m.z_virilha - 0.075 * k, 0.0115, (1328, 644, 520, 560), 10.6)):
        l0, l1 = c.linha(z0), c.linha(z1)
        s = np.linspace(0, 1, 9)[:, None]
        u = np.linspace(-1, 1, 17)[None]
        topo = 0.8 * np.where(s > 0.5, (s - 0.5) * 2, 0) * (1 - u ** 2) if nome == "coxote" else 0
        h = (h0 + (0.004 * (1 - u ** 2)) + 0 * s) * k
        placas.append((c.par(nome, l0 + (l1 - l0) * s + topo, u * w + 1.6, h, ret, borda=0.004 * k), nome))
    for par, _ in placas:
        for g in par:
            g.fixo = True
    sombra_ambiente(m, c.grades, 0.10)

    telas = []
    p = Tela(c.perna).encher(pano)
    p.manchas(3, 0.12, 60)
    p.dobras(5, 40, (0.06, 0.16), (0.004, 0.010), 0.26)
    p.dobras(6, 18, (0.05, 0.10), (0.004, 0.008), 0.34, vertical=False, onde=np.exp(-((p.Z - m.z_joelho) / 0.06) ** 2)
             + np.exp(-((p.Z - m.z_virilha) / 0.05) ** 2))
    p.ambiente(forca=0.8)
    p.costura(p.coluna - nc / 4, forca=0.4, largura=0.05)
    q = Tela(c.cos).encher(pano)
    q.manchas(4, 0.12, 60)
    q.ambiente(forca=0.8)
    q.costura(q.Vf - 0.030 * k, forca=0.6)
    telas += [p, q]
    for i, (par, tipo) in enumerate(placas):
        g = par[0]
        x = aco(Tela(g), cor, 11 + i)
        x.ambiente(rgb("8088a8"), forca=0.8)
        fim = np.minimum(x.V, x.Vf)
        if tipo == "greva":
            friso(x, fim, k, 0.0046)
            rebites(x, fim, x.U, k, 0.034, 0.017)
            quina = np.abs(np.where(x.coluna > nc / 2, x.coluna - nc, x.coluna)) / nc * 0.36 * k
            x.vezes(rgb("717a96"), np.exp(-(quina / (0.0022 * k)) ** 2) * 0.35)
            for j in (0.10, 0.20):  # correias atrás
                atras = np.abs(x.coluna - nc / 2) / nc * 0.36 * k
                d = t.caixa(atras, x.V - j * k, 0.040 * k, 0.0085 * k, 0.002)
                x.por(rgb("5a3d2c"), x.dentro(d))
                x.joia(np.abs(t.caixa(atras - 0.030 * k, x.V - j * k, 0.006 * k, 0.010 * k, 0.002)) - 0.002 * k, 0.002, t.OURO)
        else:
            beira = np.minimum(da_beira(x), fim)
            friso(x, beira, k, 0.0044 if tipo != "lamina_coxa" else 0.0032)
            if tipo == "joelheira":
                cu, cv = (x.coluna / (g.nc - 1) * 2 - 1), (x.linha / (g.nl - 1) * 2 - 1)
                x.joia(t.estrela(cu * 0.075 * k, cv * 0.066 * k, 0.030 * k, 4, 0.34), 0.008, t.OURO)
            if tipo == "coxote":
                rebites(x, x.V, x.U, k, 0.034, 0.016)
                d = np.abs(beira - 0.020 * k)
                x.vezes(rgb("717a96"), np.exp(-(d / (0.0013 * k)) ** 2) * 0.5)
        telas.append(x)
    return c.grades, telas, 2048


# ----------------------------------------------------------------------------- ombreiras avulsas

def ombreiras(m: Manequim, op: dict):
    """Par de ombreiras para usar por cima de qualquer roupa (encaixe "ombros")."""
    k = m.altura / 1.738 * op.get("tamanho", 1.10)
    cor = rgb(op.get("aco", "bcc3d0"))
    grades, telas = [], []
    for P, W, (x, y, larg, alto), tipo in laminas_do_ombro(m, k):
        for lado in (1, -1):
            g = Grade(tipo, P * [lado, 1, 1], ret=(x - 1010, y - 1344, larg, alto), inverter=lado > 0, fixo=True, pintar=lado > 0)
            g.W = W if lado > 0 else trocar_lado(m, W)
            grades.append(g)
    sombra_ambiente(m, grades, 0.10)
    for i, g in enumerate(g for g in grades if g.pintar):
        x = aco(Tela(g), cor, 21 + i)
        x.ambiente(rgb("8088a8"), forca=0.8)
        pintar_ombro(x, g.nome, k)
        telas.append(x)
    return grades, telas, 512
