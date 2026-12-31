"""Moldes das roupas do povo: saia longa, vestido de vila e casaco de comerciante (BP2.4).

São só da base própria: quem os costura é o propria/bl_recostura.py (gerar.py --so costura). As medidas em metros são de um corpo
de 1,738 m; `k` as leva para o tamanho de cada um.
"""
from __future__ import annotations

import numpy as np

import bl_pintura as t
from bl_molde import Grade, Manequim, alisar_pesos, barra_dobrada, curva, pesos_da_saia, sombra_ambiente, suave, tubo
from bl_moldes_camisa import FRIA, Camisa, bolsa, cinto, pintar_extras
from bl_moldes_tunica import SEM_MAO, pregas
from bl_pintura import Tela, da_beira, rgb


# ----------------------------------------------------------------------------- saia longa

def saia_longa(m: Manequim, op: dict):
    """Saia rústica até o tornozelo, franzida no cós, com duas fitas na barra. No quadril fica rente, para caber debaixo das camisas."""
    k = m.altura / 1.738
    pano, fita = rgb(op.get("pano", "8b6a4c")), rgb(op.get("fita", "e2cfa6"))
    nc = 72
    ang = 2 * np.pi * (np.arange(nc) / nc - 0.5)
    z_barra, z_q, z_topo = m.z_tornozelo + 0.045 * k, m.z_quadril, m.z_cintura + 0.012 * k
    centro = lambda z: curva(z, [(0, 0.02), (m.z_virilha, 0.0), (m.z_cintura, -0.02), (m.z_peito, 0.0)])
    quadril = m.contorno(z_q, float(centro(z_q)), ang) + 0.012 * k
    baixo = 1 / np.sqrt((np.sin(ang) / (0.238 * k)) ** 2 + (np.cos(ang) / (0.216 * k)) ** 2)
    zs = np.concatenate([np.linspace(z_barra, z_q, 15), np.linspace(z_q, z_topo, 5)[1:]])
    P = np.zeros((len(zs), nc, 3))
    for i, z in enumerate(zs):
        r = m.contorno(z, float(centro(z)), ang)
        if z >= z_q:
            r = r + curva(z, [(z_q, 0.012), (z_topo, 0.006)]) * k
        else:
            r = np.maximum(quadril + (baixo - quadril) * (z_q - z) / (z_q - z_barra), r + 0.012 * k)
        P[i] = np.stack([r * np.sin(ang), centro(z) - r * np.cos(ang), np.full(nc, z)], 1)
    onda = pregas(ang[None], P[..., 2], 31, (8, 13, 18)) * suave(z_q - 0.05 * k, z_barra + 0.10, P[..., 2])
    fora = np.stack([np.sin(ang), -np.cos(ang), np.zeros(nc)], 1)
    P += fora[None] * (onda * 0.016 * k)[..., None]
    saia = Grade("saia", tubo(P), ret=(0, 0, 1700, 1400))
    saia.W = alisar_pesos(pesos_da_saia(m, saia.P, m.pesos_perto(saia.P, sem=SEM_MAO + ("Arm",)), z_q + 0.02, z_q - 0.09), 4)
    barra = Grade("forro_barra", tubo(barra_dobrada(P, 0, 0.005 * k, 0.035 * k, 2)), ret=(0, 1404, 1700, 40), inverter=True)
    barra.W = np.repeat(saia.W[:1], 3, axis=0)
    # Cós: uma faixa lisa por cima do franzido, com a beira de cima virada para dentro.
    zc = [z_topo - 0.040 * k, z_topo - 0.038 * k, z_topo + 0.002 * k, z_topo + 0.001 * k]
    C = np.stack([np.stack([r * np.sin(ang), centro(z) - r * np.cos(ang), np.full(nc, z)], 1)
                  for z, r in ((z, m.contorno(z, float(centro(z)), ang) + f * k) for z, f in zip(zc, (0.007, 0.010, 0.010, 0.002)))])
    cos = Grade("cos", tubo(C), ret=(0, 1448, 1700, 80))
    cos.W = m.pesos_perto(cos.P, sem=SEM_MAO + ("Arm",))
    grades = [saia, barra, cos]
    sombra_ambiente(m, grades, 0.12)

    s = Tela(saia).encher(pano)
    s.manchas(3, 0.16, 80)
    s.relevo(tubo(onda), 0.45)
    s.dobras(21, 60, (0.12, 0.34), (0.004, 0.012), 0.26)
    s.dobras(22, 70, (0.05, 0.14), (0.002, 0.005), 0.42, onde=suave(0.16 * k, 0.02 * k, s.Vf), giro=0.05)     # franzido
    s.tecido(0.026)
    s.ambiente(forca=0.8)
    for v, meia in ((0.060, 0.0075), (0.086, 0.0030)):
        d = np.abs(s.V - v * k) - meia * k
        s.sombra_de(d, 0.004, 0.35)
        s.por(fita, s.dentro(d))
        s.costura(d, forca=0.5)
    volta = s.coluna / nc * 44
    s.por(pano * 0.75, s.dentro(t.losango((volta % 1 - 0.5) * 0.030 * k, s.V - 0.060 * k, 0.0060 * k, 0.0046 * k)))
    s.costura(s.V - 0.012 * k, forca=0.6)
    b = Tela(barra).encher(pano * 0.62)
    c = Tela(cos).encher(pano * 0.84)
    c.tecido(0.026)
    c.costura(c.V - c.V.max() * 0.30, forca=0.5)
    return grades, [s, b, c], 2048


# ----------------------------------------------------------------------------- vestido de vila

def vestido_de_vila(m: Manequim, op: dict):
    """Vestido inteiro até o meio da canela, de gola redonda clara, botões no peito, punhos claros e laço nas costas."""
    k = m.altura / 1.738
    pano, claro = rgb(op.get("pano", "7487ad")), rgb(op.get("claro", "f3ead8"))
    c = Camisa(m, m.z_joelho - 0.200 * k, folga=0.013, abre=(0.098, 0.096), onda=0.018, onda_manga=0.085, semente=op.get("semente", 17),
               gola_raio=(0.074, 0.072), gola_z=(m.z_pescoco - 0.040 * k, m.z_pescoco + 0.004 * k), alt_tronco=1640, nl_manga=18,
               perfil=[(0, 0.070, 0.076), (0.30, 0.066, 0.070), (0.70, 0.060, 0.066), (0.90, 0.050, 0.054), (0.95, 0.041, 0.043), (1, 0.043, 0.045)],
               desce=[(0, -0.010), (0.5, -0.008), (0.85, -0.010), (1, -0.002)])
    n, meio, topo = c.n, c.n // 2, c.corpo.nl - 1.0
    # Gola deitada, partida na frente e com um biquinho de cada lado.
    longe = np.abs(c.cols - meio)
    embaixo = topo - 0.25 - 2.55 * suave(0.2, 3.2, longe) - 0.45 * np.exp(-((longe - 4.5) / 2.2) ** 2)
    ls = np.linspace(0, 1, 6)[:, None]
    gola = c.sobre("gola", embaixo * (1 - ls) + topo * ls, c.cols[None], 0.0060 * k, (0, 1644, 1400, 160), borda=0.0012, fechada=True)
    punhos = c.bracal(c.x_fim - 0.042 * k, c.x_fim - 0.001 * k, 0.0050 * k, (1404, 852, 640, 120), linhas=5, nome="punho")
    for g in punhos:
        g.fixo = False
    # Faixa do próprio pano, com laço atrás: duas alças abauladas e duas pontas.
    z_f = m.z_cintura - 0.006 * k
    l0, l1 = c.corpo.linha_em_z(z_f - 0.019 * k), c.corpo.linha_em_z(z_f + 0.019 * k)
    faixa = c.sobre("faixa", l0 * (1 - ls) + l1 * ls, c.cols[None], 0.0055 * k, (0, 1808, 1400, 60), borda=0.0010, fechada=True)
    lf = float(c.corpo.linha_em_z(z_f, 0))
    v, u = np.linspace(-1, 1, 7)[:, None], np.linspace(0, 1, 8)[None]
    alcas = []
    for lado in (1, -1):
        cheio = np.sqrt(np.clip(1 - np.abs(v) ** 2.4, 0, 1)) * np.sin(np.pi * np.clip(u * 0.92 + 0.06, 0, 1)) ** 0.7
        g = c.sobre("alca", lf + 0.10 * u + v * (0.22 + 0.50 * u) * (1.0 - 0.35 * u ** 4), (lado * (0.1 + 5.4 * u)) % n,
                    (0.0050 + 0.020 * cheio) * k, (1404, 976, 200, 160))
        g.inverter, g.pintar = lado < 0, lado > 0
        alcas.append(g)
    pontas = []
    for lado in (1, -1):
        z1 = z_f - (0.30 if lado > 0 else 0.26) * k
        caminho = [(float(c.corpo.linha_em_z(z, 0)), lado * x) for z, x in
                   ((z_f, 0.3), (z_f - 0.10 * k, 1.5), (z1 + 0.08 * k, 2.5), (z1, 3.1))]
        g = c.tira("ponta", caminho, 0.0175, 0.0085, (1610, 976, 80, 500), passos=12)
        g.pintar = lado > 0
        pontas.append(g)
    sombra_ambiente(m, c.grades, 0.14)

    ct, mt = c.pano(pano, 0.95)
    for x in (ct, mt):
        x.tecido(0.014)
    ct.vezes(rgb("d5d2e0"), suave(m.z_quadril, c.corpo.P[..., 2].min(), ct.Z) * 0.5)
    ct.por(claro, suave(topo - 2.4, topo - 2.0, ct.linha))      # o avesso da gola
    ct.dobras(51, 60, (0.05, 0.16), (0.002, 0.006), 0.38, onde=np.exp(-((ct.Z - z_f + 0.06 * k) / 0.05) ** 2), giro=0.06)
    ct.costura(ct.V - 0.013 * k, forca=0.6)
    for v0, meia in ((0.070, 0.0045), (0.088, 0.0020)):
        d = np.abs(ct.V - v0 * k) - meia * k
        ct.sombra_de(d, 0.004, 0.3)
        ct.por(claro, ct.dentro(d))
    # Vista abotoada, da gola à faixa.
    frente = 9.0 * ((ct.Y > 0) | (ct.Z < z_f + 0.012 * k))
    ct.costura(np.abs(ct.X) - 0.014 * k + frente, forca=0.6)
    passo = 0.036 * k
    q = (ct.Z - z_f) / passo
    ct.joia(t.circulo(ct.X, (q % 1 - 0.5) * passo, 0.0052 * k) + frente, 0.004, t.COBRE)
    for lado in (-1, 1):                                       # pences do busto à faixa
        ct.costura(np.abs(ct.X - lado * (0.062 + 0.10 * np.maximum(ct.Z - z_f, 0)) * k) + 9.0 * ((ct.Z < z_f) | (ct.Z > m.z_peito)), forca=0.35)
    mt.dobras(33, 40, (0.03, 0.08), (0.002, 0.005), 0.42, onde=suave(0.13 * k, 0.04 * k, mt.Vf))
    go = c.tela(gola, claro)
    go.tecido(0.012)
    go.ambiente(forca=0.5)
    beira = go.V
    go.costura(beira - 0.0065 * k, forca=0.7)
    go.vezes(FRIA, suave(0.030 * k, 0.0, go.Vf) * 0.25)
    pu = c.tela(punhos[0], claro)
    pu.tecido(0.012)
    pu.ambiente(forca=0.5)
    pu.costura(np.minimum(pu.V, pu.Vf) - 0.006 * k, forca=0.7)
    for g in (faixa, alcas[0], pontas[0]):
        x = c.tela(g, pano * 0.72)
        x.tecido(0.014)
        x.ambiente(forca=0.6)
        if g is alcas[0]:
            x.dobras(61, 14, (0.03, 0.09), (0.002, 0.005), 0.5, vertical=False)
        else:
            x.costura(np.minimum(da_beira(x) if g is pontas[0] else x.V, x.Vf if g is faixa else 9.0) - 0.0045 * k, forca=0.5)
    return c.pronto()


# ----------------------------------------------------------------------------- casaco de comerciante

def casaco(m: Manequim, op: dict):
    """Casaco comprido de pano grosso, aberto no peito sobre o colete, com gola de pele, punhos largos, galão, cinto e bolsa de moedas."""
    k = m.altura / 1.738
    fem = m.sexo == "f"
    pano, colete = rgb(op.get("pano", "74343f")), rgb(op.get("colete", "d9c69c"))
    pele, galao = rgb(op.get("pele", "5a4130")), rgb(op.get("galao", "d3b26a"))
    z_barra = m.z_joelho + (0.150 if fem else 0.085) * k
    c = Camisa(m, z_barra, folga=0.016, abre=(0.075, 0.072) if fem else (0.060, 0.058), onda=0.009, onda_manga=0.045, semente=29,
               gola_raio=(0.070, 0.068), gola_z=(m.z_pescoco - 0.034 * k, m.z_pescoco + 0.008 * k), nl_manga=16,
               perfil=[(0, 0.072, 0.078), (0.4, 0.062, 0.066), (0.8, 0.056, 0.060), (1, 0.053, 0.056)])
    n, meio, topo = c.n, c.n // 2, c.corpo.nl - 1.0

    def abertura(z):
        return k * curva(z, [(z_barra, 0.050), (m.z_quadril, 0.016), (m.z_cintura - 0.03, 0.009), (m.z_cintura + 0.05, 0.016), (m.z_peito, 0.046),
                             (m.z_braco + 0.02, 0.074)])

    cas = c.colete("casaco", z_barra, 0.0095, (0, 1004, 1400, 1040), ate=1, abertura=abertura, na_cava=0.0)
    cas.extra["na_manga"] = True
    # O pano de dentro é só o colete: acaba no quadril, e o casaco aberto deixa ver a calça.
    l_barra = int(round(float(c.linha(m.z_virilha + 0.020 * k))))
    c.corpo.faces[:l_barra] = False
    c.barra.P = tubo(barra_dobrada(c.tr.P[l_barra:], 0, 0.004 * k, 0.030 * k, 2))
    c.barra.W = np.repeat(c.corpo.W[l_barra:l_barra + 1], 3, axis=0)
    c.barra.fracoes()
    # Nas costas e nos lados o colete não aparece, e furaria o casaco na cava e ao sentar.
    c.tirar_do_tronco(lambda l, z: c.corpo.coluna_em_x(l, float(abertura(z))) - meio + 5.0, float(c.corpo.P[-3, :, 2].min()), dentro=False)
    punhos = c.bracal(c.x_fim - 0.088 * k, c.x_fim - 0.002 * k, 0.0085 * k, (1404, 1180, 640, 200), linhas=6, nome="punho")
    for g in punhos:
        g.fixo = False
    # Gola de pele: desce pelas duas beiras da frente e passa por trás do pescoço.
    lado = []
    for z in (m.z_cintura + 0.055 * k, m.z_cintura + 0.120 * k, m.z_peito, m.z_peito + 0.060 * k):
        l = float(c.linha(z))
        lado.append((l, c.corpo.coluna_em_x(l, float(abertura(z)) + 0.010 * k) - meio))
    atras = [(topo - 2.0, 10.0), (topo - 1.45, 17.0), (topo - 1.25, 28.0), (topo - 1.2, 40.0)]
    ida = lado + atras
    volta = [(l, meio + x) for l, x in ida] + [(l, meio + n - x) for l, x in reversed(ida[:-1])]
    gola = c.tira("gola", volta, 0.0250, 0.0175, (1404, 1384, 120, 660), passos=56)
    gola.fixo = True
    cinto(c, m.z_cintura - 0.030 * k, 0.019, 0.0190 * k, (1404, 852, 640, 60), rgb("4a3226"))
    bolsa(c, meio + 14.0, m.z_cintura - 0.045 * k, 0.040, 0.090, 0.028, (1404, 916, 240, 260), rgb("8a6238"))
    sombra_ambiente(m, c.grades, 0.14)

    ct, mt = c.pano(pano, 0.75)
    ct.cor = np.clip(ct.cor.mean(-1, keepdims=True) / pano.mean() * colete, 0, 1)      # mesmas dobras e sombras, na cor do colete
    camisa = rgb("f4ecdc")
    v_camisa = ct.Z - (m.z_peito + 0.030 * k + 0.95 * np.abs(ct.X))
    ct.por(camisa, ct.dentro(-v_camisa) * (ct.Y < 0.02))
    ct.costura(np.where(ct.Y < 0.02, v_camisa, 9.0), forca=0.8)
    frente = 9.0 * ((ct.Y > 0) | (v_camisa > -0.012 * k))
    ct.costura(np.abs(ct.X - 0.010 * k) + frente, forca=0.8)
    passo = 0.034 * k
    ct.joia(t.circulo(ct.X, ((ct.Z / passo) % 1 - 0.5) * passo, 0.0046 * k) + frente, 0.004, t.OURO)
    fio = np.abs((ct.X / (0.020 * k)) % 1 - 0.5) * 0.020 * k
    ct.vezes(rgb("b89a6a"), ct.dentro(fio - 0.0008 * k) * (v_camisa < 0) * 0.45)      # riscado fino do colete
    mt.tecido(0.030)

    x = c.tela(cas, pano)
    x.manchas(7, 0.20, 80)
    x.dobras(13, 34, (0.10, 0.30), (0.005, 0.013), 0.24)
    x.tecido(0.030)
    x.ambiente(forca=0.85)
    beira = np.minimum(da_beira(x), x.V)
    for d, meia in ((0.0150, 0.0036), (0.0245, 0.0013)):
        x.metal(beira - d * k, meia * k, (galao * 0.55, galao * 0.85, galao, np.clip(galao * 1.2, 0, 1)), sombra=0.25)
    x.costura(np.where(x.Y > 0, x.X, 9.0), forca=0.6)
    # Abertura do meio das costas, para o casaco andar.
    x.vezes(rgb("6a5a70"), np.where((x.Y > 0) & (x.Z < m.z_quadril - 0.05 * k), np.exp(-(x.X / (0.0022 * k)) ** 2), 0) * 0.7)
    for s in (-1, 1):                                          # bolsos com aba
        b = t.caixa(x.X - 0.098 * k * s, x.Z - (m.z_quadril - 0.045 * k), 0.036 * k, 0.014 * k, 0.004 * k) + 9.0 * (x.Y > 0)
        x.sombra_de(b, 0.007, 0.5)
        x.por(pano * 0.88, x.dentro(b))
        x.costura(b, forca=0.8)
        x.joia(np.hypot(x.X - 0.098 * k * s, x.Z - (m.z_quadril - 0.052 * k)) - 0.0050 * k + 9.0 * (x.Y > 0), 0.004, t.OURO)
    p = c.tela(punhos[0], pano * 0.80)
    p.tecido(0.030)
    p.ambiente(forca=0.6)
    p.metal(p.V - 0.012 * k, 0.0034 * k, (galao * 0.55, galao * 0.85, galao, np.clip(galao * 1.2, 0, 1)), sombra=0.25)
    pg = c.tela(gola, pele)
    pg.manchas(8, 0.45, 14, rgb("6b4a3a"))
    pg.dobras(71, 420, (0.012, 0.030), (0.0010, 0.0024), 0.55, tinta=rgb("5a3f33"), giro=0.7)      # pelo
    pg.clarear(np.exp(-(pg.U / (0.010 * k)) ** 2) * 0.14)
    pintar_extras(c)
    return c.pronto()
