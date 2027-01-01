"""Moldes das roupas de ofício (BP2.8): sobreveste de guarda, túnica de monge, vestido de festa, manto de folhas e lenço no rosto.

São só da base própria: quem os costura é o propria/bl_recostura.py (gerar.py --so costura). As medidas em metros são de um corpo
de 1,738 m; `k` as leva para o tamanho de cada um.
"""
from __future__ import annotations

import numpy as np

import bl_pintura as t
from bl_molde import Grade, Manequim, Tronco, alisar_pesos, curva, faixa_sobre, sombra_ambiente, suave, tubo
from bl_moldes_cabeca import Cabeca, capuz
from bl_moldes_camisa import FRIA, Camisa, bolsa, cinto, pintar_extras
from bl_pintura import Tela, aco, couro, da_beira, perto_de, rgb


# ----------------------------------------------------------------------------- guarda

def malha_de_aco(x: Tela, passo: float) -> None:
    """Argolas em fileiras desencontradas, por cima de uma tela já da cor do aço."""
    fila = x.V / passo
    u = (x.U / passo + 0.5 * (np.floor(fila) % 2)) % 1 - 0.5
    v = fila % 1 - 0.5
    raio = np.hypot(u, v * 1.15)
    x.vezes(rgb("4a5064"), np.exp(-((raio - 0.52) / 0.12) ** 2) * 0.85)
    x.clarear(np.exp(-((raio - 0.34) / 0.10) ** 2) * (v > 0) * 0.20)


def sobreveste(m: Manequim, op: dict):
    """Uniforme de guarda: sobreveste de pano com o escudo no peito, por cima de cota de malha, com cinto de couro."""
    k = m.altura / 1.738
    fem = m.sexo == "f"
    pano, claro, cor = rgb(op.get("pano", "8a3a38")), rgb(op.get("claro", "e6d9b8")), rgb(op.get("aco", "a9b0be"))
    z_barra = m.z_joelho + (0.150 if fem else 0.110) * k
    c = Camisa(m, z_barra, folga=0.014, abre=(0.070, 0.066) if fem else (0.050, 0.048), onda=0.010, onda_manga=0.020, semente=37,
               gola_raio=(0.068, 0.066), nl_manga=16,
               perfil=[(0, 0.070, 0.076), (0.35, 0.058, 0.062), (0.75, 0.050, 0.053), (1, 0.041, 0.043)])
    veste = c.colete("sobreveste", z_barra, 0.0095, (0, 1004, 1400, 1040), ate=1)
    # Da cintura para baixo a cota não aparece: sai, e com ela a barra dobrada, que furaria o pano ao sentar.
    fim = int(round(float(c.linha(m.z_quadril + 0.02 * k))))
    c.corpo.faces[:fim] = False
    c.barra.faces[:] = False
    gola = c.gola_em_pe(0.040, (1404, 1300, 640, 110), abre=0.35)
    gola.fixo = c.corpo.fixo = True
    for g in c.pares["manga"] + c.pares["forro_manga"]:
        g.fixo = True
    cinto(c, m.z_cintura - 0.020 * k, 0.020, 0.0190 * k, (1404, 852, 640, 64), rgb("4f3626"))
    bolsa(c, c.n // 2 + 14.0, m.z_cintura - 0.036 * k, 0.034, 0.076, 0.022, (1404, 920, 240, 260), rgb("6b4a34"))
    sombra_ambiente(m, c.grades, 0.14)

    for x in c.pano(cor, 0.5):
        malha_de_aco(x, 0.0125 * k)
    g = aco(c.tela(gola, cor), cor, 7)
    malha_de_aco(g, 0.0125 * k)

    x = c.tela(veste, pano)
    x.manchas(7, 0.18, 80)
    x.relevo(c.corpo.extra["onda"][:veste.nl], 0.40)
    x.dobras(13, 40, (0.10, 0.28), (0.004, 0.012), 0.24)
    x.tecido(0.022)
    x.ambiente(forca=0.85)
    # Metade de cada cor, partida no meio, como libré de guarda; galão claro na barra e na cava.
    x.vezes(rgb("a8a2b4"), (x.X > 0) * 0.55)
    d_cava = perto_de(x, c.tr.anel) - 0.010 * k
    for d in (np.abs(x.V - 0.030 * k) - 0.0075 * k, np.abs(d_cava) - 0.0045 * k):
        x.sombra_de(d, 0.005, 0.35)
        x.por(claro, x.dentro(d))
        x.costura(d, forca=0.6)
    x.costura(np.where(x.Y > 0, x.X, 9.0), forca=0.5)
    # Escudo claro com estrela, no peito.
    zc = m.z_peito - 0.005 * k
    u, v = x.X, x.Z - zc
    escudo = np.maximum(np.abs(u) - 0.046 * k * np.sqrt(np.clip(1 - np.clip((-v - 0.006 * k) / (0.056 * k), 0, 1) ** 1.8, 0, 1)),
                        np.abs(v + 0.006 * k) - 0.050 * k) + 9.0 * (x.Y > 0)
    x.sombra_de(escudo, 0.008, 0.5)
    x.por(claro, x.dentro(escudo))
    x.metal(np.abs(escudo + 0.0035 * k), 0.0024 * k, t.OURO, sombra=0.1)
    x.joia(t.estrela(u, v, 0.028 * k, 8, 0.42) + 9.0 * (x.Y > 0), 0.005, t.OURO)
    pintar_extras(c)
    return c.pronto()


# ----------------------------------------------------------------------------- monge

def tunica_de_monge(m: Manequim, op: dict):
    """Túnica curta cruzada no peito, de mangas largas até o antebraço, com faixa larga amarrada na cintura."""
    k = m.altura / 1.738
    fem = m.sexo == "f"
    pano, claro, cor = rgb(op.get("pano", "c08a4a")), rgb(op.get("claro", "efe4cc")), rgb(op.get("faixa", "7a3428"))
    c = Camisa(m, m.z_joelho + (0.130 if fem else 0.090) * k, folga=0.016, abre=(0.062, 0.060), onda=0.013, onda_manga=0.060, semente=41,
               gola_raio=(0.074, 0.072), gola_z=(m.z_pescoco - 0.040 * k, m.z_pescoco + 0.004 * k), x_fim=m.x_cotovelo + 0.095 * k, nl_manga=14,
               perfil=[(0, 0.072, 0.078), (0.4, 0.066, 0.072), (0.8, 0.070, 0.082), (1, 0.076, 0.092)],
               desce=[(0, -0.010), (0.5, -0.008), (1, -0.016)])
    n, meio, topo = c.n, c.n // 2, c.corpo.nl - 1.0
    lin = lambda z, co: float(c.corpo.linha_em_z(z, co % n))
    z_f = m.z_cintura - 0.014 * k
    # Gola: uma tira só, que sai da cintura de um lado, passa atrás do pescoço e cruza por cima do peito.
    por_baixo = [(lin(m.z_peito - 0.020 * k, meio), meio + 0.5), (lin(m.z_peito + 0.055 * k, meio - 5), meio - 5.0), (topo - 1.9, meio - 9.5)]
    atras = [(topo - 1.35, meio - 17.0), (topo - 1.15, meio - 28.0), (topo - 1.10, meio - 40.0), (topo - 1.15, meio - 52.0), (topo - 1.35, meio - 63.0)]
    por_cima = [(topo - 1.9, meio - 70.5), (lin(m.z_peito + 0.055 * k, meio + 5), meio - 75.0), (lin(m.z_peito - 0.020 * k, meio), meio - 80.5),
                (lin(z_f + 0.045 * k, meio - 9), meio - 88.5)]
    gola = c.tira("gola", por_baixo + atras + por_cima, 0.0170, 0.0075, (1404, 1300, 90, 740), passos=56)
    gola.fixo = True
    ls = np.linspace(0, 1, 6)[:, None]
    l0, l1 = c.corpo.linha_em_z(z_f - 0.042 * k), c.corpo.linha_em_z(z_f + 0.042 * k)
    faixa = c.sobre("faixa", l0 * (1 - ls) + l1 * ls, c.cols[None], (0.0125 + 0.003 * np.sin(np.pi * ls)) * k, (0, 1004, 1400, 160), borda=0.002, fechada=True)
    faixa.fixo = True
    pontas = []
    for i, (x0, comp) in enumerate(((12.0, 0.30), (14.6, 0.25))):
        z1 = z_f - comp * k
        caminho = [(lin(z, meio + x0), meio + x0 + a) for z, a in ((z_f - 0.02 * k, 0.0), (z_f - 0.10 * k, 0.3 * (2 * i - 1)), (z1, 0.8 * (2 * i - 1)))]
        g = c.tira("ponta", caminho, 0.0190, 0.0135 + 0.002 * i, (1500, 1300, 120, 600), passos=12)
        g.fixo, g.pintar = True, i == 0
        pontas.append(g)
    sombra_ambiente(m, c.grades, 0.14)

    ct, mt = c.pano(pano, 1.05)
    for x in (ct, mt):
        x.tecido(0.026)
    # Dentro do V aparece a camisa clara; abaixo dele, a beira do pano que cruza.
    longe = np.abs(ct.X)
    vv = ct.Z - (m.z_peito - 0.020 * k + 1.25 * longe + 3.0 * np.clip(longe - 0.055 * k, 0, None))      # acompanha a tira da gola
    ct.por(claro, ct.dentro(-vv) * (ct.Y < 0.02))
    ct.costura(np.where((ct.Y < 0) & (ct.Z < z_f), ct.X + 0.085 * k, 9.0), forca=0.8)
    ct.costura(ct.V - 0.016 * k, forca=0.6)
    ct.por(cor, ct.dentro(np.abs(ct.V - 0.030 * k) - 0.0040 * k))
    mt.costura(mt.Vf - 0.016 * k, forca=0.6)
    mt.por(cor, mt.dentro(np.abs(mt.Vf - 0.028 * k) - 0.0036 * k))
    go = c.tela(gola, cor)
    go.tecido(0.014)
    go.ambiente(forca=0.4)
    go.costura(np.abs(go.U) - 0.0125 * k, claro * 0.8, 0.7)
    for g in (faixa, pontas[0]):
        x = c.tela(g, cor)
        x.tecido(0.014)
        x.dobras(61, 26, (0.10, 0.40), (0.002, 0.006), 0.42, vertical=g is not faixa)
        x.ambiente(forca=0.5)
    return c.pronto()


# ----------------------------------------------------------------------------- nobre

def vestido_de_festa(m: Manequim, op: dict):
    """Vestido longo de festa: corpete escuro com galões, painel claro bordado na frente da saia, gola de renda e mangas que se abrem."""
    k = m.altura / 1.738
    pano, escuro, claro = rgb(op.get("pano", "7c3f63")), rgb(op.get("escuro", "46263f")), rgb(op.get("claro", "f1e6cf"))
    c = Camisa(m, m.z_tornozelo + 0.010 * k, folga=0.012, abre=(0.165, 0.150), onda=0.026, onda_manga=0.060, semente=43, alt_tronco=1500,
               gola_raio=(0.078, 0.076), gola_z=(m.z_pescoco - 0.042 * k, m.z_pescoco + 0.002 * k), nl_manga=18, x_fim=m.x_mao - 0.030 * k,
               perfil=[(0, 0.074, 0.082), (0.16, 0.080, 0.090), (0.36, 0.058, 0.062), (0.62, 0.050, 0.054), (0.82, 0.064, 0.080), (1, 0.082, 0.112)],
               desce=[(0, -0.006), (0.16, 0.002), (0.5, -0.004), (0.8, -0.012), (1, -0.030)])
    n, meio, topo = c.n, c.n // 2, c.corpo.nl - 1.0
    # Corpete: do busto ao quadril, em bico na frente, colado no vestido.
    longe = np.minimum(np.abs(c.cols - meio), 40)
    z_baixo = m.z_cintura - 0.050 * k - 0.060 * k * np.exp(-(longe / 5.0) ** 2)
    baixo = np.array([c.linha(z, co) for z, co in zip(z_baixo, c.cols)])
    cima = np.array([c.linha(m.z_peito - 0.075 * k, co) for co in c.cols])
    ls = np.linspace(0, 1, 9)[:, None]
    corpete = c.sobre("corpete", baixo * (1 - ls) + cima * ls, c.cols[None], 0.0060 * k, (0, 1504, 1400, 240), borda=0.0012, fechada=True)
    embaixo = topo - 0.20 - 2.7 * suave(0.0, 6.0, np.abs(c.cols - meio)) - 0.35 * np.abs(np.sin(c.cols * np.pi / 4))
    ls = np.linspace(0, 1, 6)[:, None]
    gola = c.sobre("gola", embaixo * (1 - ls) + topo * ls, c.cols[None], 0.0060 * k, (0, 1748, 1400, 180), borda=0.0010, fechada=True)
    gola.fixo = True
    sombra_ambiente(m, c.grades, 0.14)

    ct, mt = c.pano(pano, 0.9)
    ct.vezes(rgb("c9c2d8"), suave(m.z_quadril, c.corpo.P[..., 2].min(), ct.Z) * 0.45)
    # Painel da frente: abre do bico do corpete até a barra.
    abre = np.interp(ct.Z, [c.corpo.P[..., 2].min(), m.z_quadril], [0.150 * k, 0.018 * k])
    painel = np.abs(ct.X) - abre + 9.0 * ((ct.Y > 0) | (ct.Z > m.z_cintura))
    ct.sombra_de(painel, 0.010, 0.4)
    dentro = ct.dentro(painel)[..., None]                         # as mesmas dobras e sombras, na cor do painel
    ct.cor = ct.cor * (1 - dentro) + np.clip(ct.cor.mean(-1, keepdims=True) / pano.mean() * claro, 0, 1) * dentro
    ct.metal(np.abs(painel), 0.0040 * k, t.OURO)
    for v, tam in ((0.055, 0.12), (0.200, 0.10), (0.330, 0.08), (0.445, 0.06)):
        ct.joia(t.ramo(ct.X + 9.0 * (painel > -0.004), ct.V - v * k, tam * k, tam * 0.10 * k), 0.004, t.OURO)
    fora = 9.0 * (painel < 0.004)
    ct.metal(ct.V - 0.020 * k, 0.0036 * k, t.OURO)
    ct.por(escuro, ct.dentro(np.abs(ct.V - 0.045 * k) - 0.017 * k + fora))
    ct.metal(np.abs(ct.V - 0.045 * k) - 0.017 * k + fora, 0.0022 * k, t.OURO)
    volta = (ct.coluna / n * 40) % 1 - 0.5
    ct.joia(t.losango(volta * 0.050 * k, ct.V - 0.045 * k, 0.0080 * k, 0.0105 * k) + fora, 0.004, t.OURO)
    punho = mt.Vf
    mt.por(escuro, mt.dentro(punho - 0.028 * k))
    mt.metal(np.abs(punho - 0.029 * k), 0.0028 * k, t.OURO)
    mt.metal(punho - 0.005 * k, 0.0026 * k, t.OURO)
    mt.metal(np.abs(mt.V - 0.150 * k), 0.0028 * k, t.OURO)

    x = c.tela(corpete, escuro)
    x.dobras(23, 12, (0.05, 0.12), (0.003, 0.006), 0.2)
    x.ambiente(forca=0.6)
    for d in (x.V, x.Vf):
        x.metal(d - 0.0050 * k, 0.0030 * k, t.OURO)
    for lado in (-1, 1):
        for u in (0.030, 0.066, 0.104):
            x.costura(np.abs(x.X - lado * u * k) + 9.0 * (x.Y > 0), rgb("8f8cb4"), 0.45)
    for i in range(5):
        x.joia(t.losango(x.X, x.Vf - (0.022 + 0.026 * i) * k, 0.0070 * k, 0.0090 * k) + 9.0 * (x.Y > 0), 0.004, t.OURO)
    go = c.tela(gola, claro)
    go.ambiente(forca=0.5)
    renda = (go.coluna / n * 40) % 1 - 0.5                      # um furinho em cada bico da renda
    go.vezes(FRIA, go.dentro(np.hypot(renda * 0.022 * k, go.V - 0.012 * k) - 0.0034 * k) * 0.8)
    go.costura(go.V - 0.0045 * k, forca=0.7)
    go.costura(go.V - 0.0210 * k, forca=0.5)
    return c.pronto()


# ----------------------------------------------------------------------------- druida

FOLHAS = ("5f7a3a", "4d6a34", "708a44", "3f5a30")


def manto_de_folhas(m: Manequim, op: dict):
    """Manto curto nos ombros, de quatro camadas de folhas, preso por um cordão com semente de madeira."""
    q = m.altura / 1.738
    folga, nc = 0.036 * q, 64
    tr = Tronco(m, m.z_braco - 0.20 * q, lambda z, a: folga, nc=nc, loft=14, folga_ombro=folga, mangas=False,
                gola_raio=(0.086 * q, 0.082 * q), gola_y=m.cab["C_Neck"][1], gola_z=(m.z_pescoco - 0.012 * q, m.z_pescoco + 0.022 * q))
    corpo = Grade("molde", tubo(tr.P), ret=(0, 0, 8, 8))
    corpo.W = m.pesos_perto(corpo.P, sem=("Hand", "LowerArm", "Bust"))
    cols = np.arange(corpo.nc, dtype=float)
    topo = corpo.nl - 1.0
    a2 = np.abs((cols / nc - 0.5) * 2)                            # 0 na frente, 1 atrás
    fundo = 11.2 + 1.6 * np.exp(-(a2 / 0.22) ** 2) + 1.8 * np.exp(-((1 - a2) / 0.25) ** 2) - 2.2 * np.exp(-((a2 - 0.48) / 0.20) ** 2)
    grades = []
    for i, (de, ate) in enumerate(((0.52, 1.00), (0.30, 0.74), (0.10, 0.50), (0.0, 0.26))):
        # Cada folha tem quatro colunas: a ponta desce no meio dela, e a camada de cima cai no vão da de baixo.
        ponta = 1 - np.abs(((cols + 2 * (i % 2)) % 4) - 2) / 2
        descida = fundo * (ate - 0.20 * (1 - ponta) * (ate - de + 0.10))
        ls = np.linspace(0, 1, 5)[:, None]
        lin = (topo - descida) * (1 - ls) + (topo - fundo * de) * ls
        alto = (0.0035 * (3 - i) + 0.0085 * (1 - ls) ** 1.5 + 0.0045 * ponta * (1 - ls)) * q
        g = faixa_sobre(corpo, "manto", lin, cols[None], 0.004 * q + 0.004 * i * q + alto, (0, 256 * i, 1024, 252), fechada=True)
        g.W = alisar_pesos(corpo.em(corpo.W, lin, cols[None]), 3)
        g.fixo = True
        g.extra["ponta"] = i
        grades.append(g)
    sombra_ambiente(m, grades, 0.12)
    telas = []
    for i, g in enumerate(grades):
        cor = rgb(op.get("folhas", FOLHAS)[i])
        x = Tela(g).encher(cor)
        x.manchas(31 + i, 0.35, 26, rgb("8a8a50"))
        u = ((x.coluna + 2 * (i % 2)) / 4) % 1 - 0.5              # de -0,5 a 0,5 dentro de cada folha
        larg = 4 * np.linalg.norm(np.diff(g.P, axis=1), axis=2).mean()
        x.vezes(rgb("4c5a3c"), suave(0.34, 0.5, np.abs(u)) * 0.85)
        x.clarear(np.exp(-(u * larg / (0.0018 * q)) ** 2) * 0.22)     # nervura do meio e as dos lados
        lado = ((x.V + np.abs(u) * larg * -0.9) / (0.013 * q)) % 1 - 0.5
        x.clarear(np.exp(-(lado / 0.10) ** 2) * (np.abs(u) < 0.40) * 0.10)
        x.vezes(rgb("5a6a4a"), suave(0.6, 1.0, x.V / np.maximum(x.V + x.Vf, 1e-6)) * 0.6)
        x.ambiente(forca=0.6)
        if i == 3:
            meio = 9.0 * (x.Y > 0)
            x.joia(t.circulo(x.X, x.Vf - 0.016 * q, 0.0120 * q) + meio, 0.006, t.COBRE)
            x.por(rgb("7a5a38"), x.dentro(np.abs(x.Vf - 0.006 * q) - 0.0032 * q))
        telas.append(x)
    return grades, telas, 1024


# ----------------------------------------------------------------------------- assassino e ladrão

def _lenco(m: Manequim, ret: tuple, folga: float = 0.0105) -> Grade:
    """Lenço dobrado em triângulo que cobre do nariz para baixo e se amarra na nuca, por baixo das orelhas."""
    c = Cabeca(m)
    k, z0 = c.k, m.cab["C_Head"][2]
    queixo = m.PR[(np.abs(m.PR[:, 0]) < 0.01) & (m.PR[:, 1] < c.cy - 0.6 * c.ry)][:, 2].min()
    nc, nl = 40, 11
    ang = 2 * np.pi * (np.arange(nc) / nc - 0.5)                  # 0 = frente
    a = np.abs(ang) / np.pi
    z_cima = curva(a, [(0, c.olhos - 0.034 * k), (0.14, c.olhos - 0.036 * k), (0.32, c.olhos - 0.062 * k), (0.52, queixo + 0.012 * k),
                       (0.75, z0 + 0.012 * k), (1, z0 + 0.014 * k)])
    z_baixo = curva(a, [(0, m.z_pescoco - 0.012 * k), (0.12, m.z_pescoco + 0.004 * k), (0.30, z0 - 0.034 * k), (0.52, z0 - 0.036 * k), (1, z0 - 0.024 * k)])
    pontos = np.concatenate([m.PR, m.P[m.sem_braco]])
    pontos = pontos[(np.abs(pontos[:, 0]) < 0.14) & (pontos[:, 2] > m.z_pescoco - 0.06)]
    # Acima do queixo as orelhas não contam: o lenço passa na frente e por baixo delas.
    pontos = pontos[~((pontos[:, 2] > queixo + 0.004) & (pontos[:, 1] > c.cy - 0.10 * c.ry) & (np.abs(pontos[:, 0]) > 0.80 * c.rx))]
    pontos = np.concatenate([pontos, pontos * [-1, 1, 1]])
    dirs = np.stack([np.sin(ang), -np.cos(ang)], 1)
    ap = np.linspace(0, 2 * np.pi, 120, endpoint=False)
    nn = np.stack([np.sin(ap), -np.cos(ap)], 1)
    centro = lambda z: float(np.interp(z, [m.z_pescoco, z0, c.olhos], [m.cab["C_Neck"][1], m.cab["C_Neck"][1] - 0.006, c.cy]))
    alturas = np.linspace(z_cima.max() + 0.002, z_baixo.min() - 0.002, 40)
    raios = []
    for z in alturas:
        q = pontos[np.abs(pontos[:, 2] - z) < 0.008][:, :2] - [0, centro(z)]
        h = (q @ nn.T).max(0)
        cos = dirs @ nn.T
        r = np.where(cos > 0.05, h / np.maximum(cos, 1e-6), np.inf).min(1) + folga
        if raios:                                                 # abaixo do queixo o pano cai, sem seguir o vão do pescoço
            r = np.maximum(r, raios[-1] - 0.75 * abs(alturas[1] - alturas[0]) * (1 + 2.5 * a))
        raios.append(r)
    raios = np.array(raios)
    P = np.zeros((nl, nc, 3))
    for i, s in enumerate(np.linspace(1, 0, nl)):                 # a linha 0 é a barra
        z = z_cima * (1 - s) + z_baixo * s
        r = np.array([np.interp(-z[j], -alturas, raios[:, j]) for j in range(nc)])
        r = r + 0.0022 * k * np.sin(5 * ang + 9 * s) * np.sin(np.pi * s)
        P[i] = np.stack([r * np.sin(ang), [centro(q) for q in z] - r * np.cos(ang), z], 1)
    P[-1, :, :2] -= dirs * 0.003                                  # a beira de cima encosta no rosto
    g = Grade("lenco", tubo(P), ret=ret, fixo=True)
    cab = suave(z0 - 0.075 * k, z0 - 0.015 * k, g.P[..., 2] + 0.060 * k * (g.P[..., 1] < centro(z0)))
    g.W = np.zeros((*g.P.shape[:2], len(m.ossos)))
    g.W[..., m.osso("C_Head")] = cab
    g.W[..., m.osso("C_Neck")] = 1 - cab
    return g


def _pintar_lenco(g: Grade, cor, k: float) -> Tela:
    x = Tela(g).encher(cor)
    x.manchas(17, 0.20, 40)
    x.dobras(81, 18, (0.03, 0.10), (0.002, 0.006), 0.34, vertical=False, giro=0.35)
    x.tecido(0.016)
    x.ambiente(forca=0.6)
    x.costura(x.Vf - 0.0075 * k, forca=0.7)
    x.costura(x.V - 0.0075 * k, forca=0.6)
    return x


def lenco_no_rosto(m: Manequim, op: dict):
    g = _lenco(m, (0, 0, 1020, 480))
    sombra_ambiente(m, [g], 0.08, corpo=False)
    return [g], [_pintar_lenco(g, rgb(op.get("lenco", "3b3640")), m.altura / 1.738)], 1024


def capuz_com_lenco(m: Manequim, op: dict):
    """O capuz com manto, mais o lenço no rosto. O lenço usa o canto da textura que o capuz deixa vazio."""
    grades, telas, lado = capuz(m, op)
    g = _lenco(m, (1028, 660, 1020, 480))
    sombra_ambiente(m, [g], 0.08, corpo=False)
    return [*grades, g], [*telas, _pintar_lenco(g, rgb(op.get("lenco", "2f2b34")), m.altura / 1.738)], lado
