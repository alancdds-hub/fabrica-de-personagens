"""Moldes de túnica: hábito de sacerdote (roda dentro do Blender, chamado pelo bl_costura.py)."""
from __future__ import annotations

import numpy as np

import bl_pintura as t
from bl_molde import (Grade, Manequim, Tronco, alisar_pesos, barra_dobrada, curva, faixa_sobre, manga,
                      pesos_da_saia, sombra_ambiente, suave, tubo)
from bl_pintura import Tela, rgb

LADO = 2048
SEM_MAO = ("Hand", "Index", "Middle", "Ring", "Little", "Thumb")


def pregas(ang: np.ndarray, z: np.ndarray, semente: int, quantas=(7, 11, 16)) -> np.ndarray:
    """Ondas irregulares em volta do corpo, de -1 a 1. Somem para cima por conta de quem usa."""
    s = np.random.default_rng(semente)
    soma = np.zeros(np.broadcast(ang, z).shape)
    for n, peso in zip(quantas, (0.55, 0.7, 0.35)):
        fase = s.uniform(0, 2 * np.pi)
        soma = soma + peso * np.cos(n * ang + fase + 1.2 * np.sin(2 * ang + s.uniform(0, 6)) + z * s.uniform(-1, 1))
    # Vale estreito e topo largo, como pano que cai.
    soma = np.tanh(soma * 1.2)
    return soma


def chama(u, v, larg: float, alto: float):
    """Distância à chama de pé: barriga embaixo e ponta fina, um pouco torta."""
    s = np.clip(v / alto, 0, 1)
    meia = larg * np.sin(np.pi * np.clip(s, 0, 1) ** 0.55) * (1 - 0.35 * s)
    return np.maximum(np.abs(u - larg * 0.35 * np.sin(np.pi * 1.5 * s)) - meia, np.maximum(-v, v - alto))


def _pintar_murca(mu: Tela, k: float, ouro) -> None:
    mu.manchas(6, 0.18, 40)
    mu.vezes(rgb("8f8cb4"), suave(0.55, 1.0, mu.V / np.maximum(mu.V + mu.Vf, 1e-6)) * 0.55)
    mu.clarear(np.exp(-((mu.V - 0.03) / 0.02) ** 2) * 0.05)
    mu.ambiente(forca=0.5)
    mu.metal(mu.V - 0.0065 * k, 0.0042 * k, ouro)
    mu.metal(mu.V - 0.0155 * k, 0.0014 * k, ouro, sombra=0.0)
    mu.joia(t.estrela(mu.X + 9.0 * (mu.Y > 0.04), mu.V - 0.040 * k, 0.018 * k, 4, 0.30), 0.006, ouro)


def _pintar_estola(es: Tela, k: float, ouro, desenho: str) -> None:
    es.manchas(12, 0.15, 40)
    es.dobras(31, 7, (0.10, 0.25), (0.003, 0.007), 0.20)
    es.ambiente(forca=0.5)
    meia = es.g.U.max(1).mean()
    es.metal(np.abs(es.U) - (meia - 0.0048 * k), 0.0030 * k, ouro)
    es.metal(es.V - 0.030 * k, 0.0032 * k, ouro)
    franja = es.dentro(es.V - 0.026 * k)
    fio = 0.5 + 0.5 * np.sin(es.U * 2 * np.pi / (0.0042 * k))
    es.por(ouro[1] + (ouro[2] - ouro[1]) * fio[..., None], franja)
    es.vezes(rgb("9a7440"), franja * suave(0.026 * k, 0.018 * k, es.V) * 0.0 + franja * (fio < 0.2) * 0.6)
    if desenho == "chamas":
        es.joia(chama(es.U, es.V - 0.128 * k, 0.0085 * k, 0.046 * k), 0.006, ouro)
    else:
        es.joia(t.estrela(es.U, es.V - 0.150 * k, 0.026 * k, 4, 0.28), 0.008, ouro)
    es.joia(np.abs(t.circulo(es.U, es.V - 0.150 * k, 0.0165 * k)) - 0.0012 * k, 0.002, ouro)
    es.joia(t.ramo(es.U, es.V - 0.046 * k, 0.078 * k, 0.0075 * k), 0.004, ouro)
    es.joia(t.ramo(es.U, -(es.V - 0.268 * k), 0.078 * k, 0.0075 * k), 0.004, ouro)
    for i, v in enumerate(np.arange(0.36, 0.95, 0.085)):
        es.joia(t.losango(es.U, es.V - v * k, 0.0065 * k, 0.013 * k), 0.004, ouro)


def habito(m: Manequim, op: dict) -> tuple[list[Grade], list[Tela], int]:
    """Hábito comprido. Opções além das cores: `metal` (ouro, prata ou cobre), `estola` e `murca` (False tira), `desenho` da barra
    ("losangos", "chamas" ou "ondas") e `rasgada` (quantos cm os rasgos da barra sobem)."""
    k = m.altura / 1.738  # as medidas em centímetros são do corpo masculino
    fem = m.sexo == "f"
    pano, escuro = rgb(op.get("pano", "ece7de")), rgb(op.get("escuro", "2f3d63"))
    forro = rgb(op.get("forro", "8f94ad"))
    nc = 80
    z_barra = m.z_tornozelo - 0.035 * k
    ax, ay = op.get("barra", (0.248, 0.222))
    ax, ay = ax * k, ay * k
    quadril = {}

    def folga(z, ang):
        return curva(z, [(0, 0.03), (m.z_quadril, 0.022), (m.z_cintura, 0.012), (m.z_peito, 0.016),
                         (m.z_braco, 0.018)]) * k

    def saia(z, ang, r):
        if z >= m.z_quadril:
            return r
        cima = quadril.setdefault("r", m.contorno(m.z_quadril, float(tr_centro(m.z_quadril)), ang) + 0.022 * k)
        s = (m.z_quadril - z) / (m.z_quadril - z_barra)
        baixo = 1 / np.sqrt((np.sin(ang) / ax) ** 2 + (np.cos(ang) / ay) ** 2)
        return np.maximum(cima + (baixo - cima) * s ** 0.9, r - 0.012)

    def tr_centro(z):
        return curva(z, [(0, 0.02), (m.z_virilha, 0.0), (m.z_cintura, -0.02), (m.z_peito, 0.0),
                         (m.z_braco, m.y_braco - 0.008)])

    tr = Tronco(m, z_barra, folga, nc=nc, passo=0.05 * k, folga_ombro=0.012 * k, forma=saia, meia_cava=5,
                gola_raio=(0.066 * k, 0.064 * k) if not fem else (0.055 * k, 0.055 * k),
                cava={"ry": 0.074 * k, "rz": 0.082 * k, "x": 0.012, "inclina": -0.018, "dz": -0.012 * k})
    # Pregas de verdade na saia.
    P = tr.P
    ang = 2 * np.pi * (np.arange(nc) / nc - 0.5)
    rasgo = op.get("rasgada", 0) * 0.01 * k
    if rasgo:  # tiras de tamanhos diferentes: a barra sobe em pontas, e mais num lugar que noutro
        s = np.random.default_rng(op.get("semente", 11))
        sobe = np.repeat(s.uniform(0.15, 0.75, nc // 4), 4) + np.tile([0.0, 0.18, 0.25, 0.10], nc // 4)
        P[..., 2] += rasgo * sobe[None] * suave(z_barra + 2.2 * rasgo, z_barra, P[..., 2])
    onda = pregas(ang[None], P[..., 2], op.get("semente", 11))
    amp = (0.017 * k) * suave(m.z_cintura - 0.02, z_barra + 0.1, P[..., 2])
    cy = tr_centro(P[..., 2])
    fora = np.stack([P[..., 0], P[..., 1] - cy, np.zeros_like(cy)], -1)
    fora /= np.maximum(np.linalg.norm(fora, axis=2, keepdims=True), 1e-9)
    tr.P = P + fora * (onda * amp)[..., None]
    corpo = tr.grade("tronco", (0, 0, 1400, 1700))
    corpo.extra["onda"] = tubo(onda * suave(m.z_cintura, z_barra + 0.3, P[..., 2]))
    corpo.W = pesos_da_saia(m, corpo.P, m.pesos_perto(corpo.P, sem=SEM_MAO), m.z_quadril + 0.04, m.z_quadril - 0.06)
    corpo.W = alisar_pesos(corpo.W, 5)

    x_fim = m.x_mao - 0.045 * k
    mg = manga(tr, x_fim, [(0, 0.074 * k, 0.082 * k), (0.4, 0.066 * k, 0.076 * k), (0.75, 0.080 * k, 0.100 * k),
                           (1, 0.098 * k, 0.128 * k)], nl=12, desce=[(0, -0.012 * k), (0.5, -0.012 * k), (1, -0.034 * k)])
    psi = np.linspace(0, 2 * np.pi, mg.shape[1], endpoint=False)
    s_m = np.linspace(0, 1, mg.shape[0])[:, None]
    ond_m = pregas(psi[None], s_m * 2, 5, (3, 5, 8)) * suave(0.35, 1.0, s_m)
    raio = mg - np.stack([mg[..., 0], np.full(mg.shape[:2], m.y_braco), np.full(mg.shape[:2], m.z_braco)], -1)
    mg = mg + raio * (ond_m * 0.07)[..., None]
    grades = [corpo]
    dobra = barra_dobrada(mg, -1, 0.006, 0.14 * k, 4)
    for lado in (1, -1):
        g = Grade("manga", tubo(mg * [lado, 1, 1]), ret=(1404, 0, 640, 760), inverter=lado > 0)
        f = Grade("forro_manga", tubo(dobra * [lado, 1, 1]), ret=(1404, 764, 640, 200), inverter=lado > 0)
        for x in (g, f):
            x.W = alisar_pesos(m.pesos_perto(x.P, sem=SEM_MAO), 4)
        f.W[0] = g.W[-1]
        g.extra["onda"] = tubo(ond_m)
        g.pintar = f.pintar = lado > 0
        grades += [g, f]

    barra = Grade("forro_barra", tubo(barra_dobrada(tr.P, 0, 0.006, 0.05, 2)), ret=(0, 1704, 1400, 60), inverter=True)
    barra.W = np.repeat(corpo.W[:1], 3, axis=0)
    grades.append(barra)

    # Gola em pé, com o lado de dentro.
    anel = tr.P[-1]
    eixo = anel.mean(0)
    alto = 0.036 * k
    linhas = [(1.0, 0.0), (0.985, 0.35), (0.975, 0.7), (0.985, 1.0), (0.94, 1.0), (0.93, 0.5), (0.90, -0.2)]
    gola = np.stack([eixo + (anel - eixo) * [f, f, 1] + [0, 0, alto * h] for f, h in linhas])
    frente = np.exp(-(ang / 0.22) ** 2)  # abre um pouco na frente
    gola[1:, :, 2] -= (np.array([h for _, h in linhas])[1:, None].clip(0) * alto * 0.55) * frente
    gola[:3] = m.afastar(gola[:3], 0.005 * k)
    gg = Grade("gola", tubo(gola), ret=(0, 1768, 1400, 120))
    gg.W = alisar_pesos(m.pesos_perto(gg.P, sem=SEM_MAO), 4)
    gg.W[0] = corpo.W[-1]
    grades.append(gg)

    # Murça: a peça azul que cobre os ombros, com bico na frente e atrás.
    n = corpo.nc - 1
    cols = np.arange(corpo.nc, dtype=float)
    bico = np.exp(-(((cols / n) - 0.5) / 0.085) ** 2) + 0.8 * np.exp(-((((cols / n) + 0.5) % 1 - 0.5) / 0.10) ** 2)
    topo = corpo.nl - 1.0
    embaixo = topo - 4.2 - 2.6 * bico
    ls = np.linspace(0, 1, 7)[:, None]
    murca = faixa_sobre(corpo, "murca", embaixo * (1 - ls) + topo * ls, cols[None], 0.0075, (0, 1892, 1400, 152),
                        borda=0.0015, fechada=True)
    com_murca, com_estola = op.get("murca", True), op.get("estola", True)
    if com_murca:
        grades.append(murca)

    # Estola: duas faixas que saem da murça e descem até o joelho.
    z_est = m.z_joelho + 0.02
    lin0 = corpo.linha_em_z(z_est, n * 0.5)
    lin1 = embaixo[n // 2] + 1.6
    # Linhas junto das linhas do tronco: assim a faixa dobra igual a ele quando a perna anda.
    ls = np.concatenate([[lin0], np.arange(np.ceil(lin0 + 0.2), lin1 - 0.2), [lin1]])
    for i, lado in enumerate((1, -1) if com_estola else ()):
        centro = np.full(len(ls), 0.060 * k)
        meia = np.full(len(ls), 0.031 * k)
        cc = np.array([[corpo.coluna_em_x(l, lado * (x + d * w)) for d in (np.linspace(-1, 1, 5) * lado)]
                       for l, x, w in zip(ls, centro, meia)])
        est = faixa_sobre(corpo, "estola", ls[:, None], cc, 0.0085, (1404, 968, 150, 1076), borda=0.0012)
        est.extra["lado"] = lado
        est.pintar = i == 0
        if lado < 0:  # espelha as colunas para as duas usarem a mesma pintura
            est.P, est.W, est.inverter = est.P[:, ::-1], est.W[:, ::-1], True
            est.fracoes()
        grades.append(est)

    # Cinto de pano por cima da estola.
    l0, l1 = corpo.linha_em_z(m.z_cintura - 0.030 * k), corpo.linha_em_z(m.z_cintura + 0.022 * k)
    ls = np.linspace(0, 1, 5)[:, None]
    cinto = faixa_sobre(corpo, "cinto", l0 * (1 - ls) + l1 * ls, cols[None], 0.0140, (1560, 968, 484, 60),
                        borda=0.004, fechada=True)
    grades.append(cinto)
    # Pontas do cinto, caídas do lado esquerdo.
    lt, lb = corpo.linha_em_z(m.z_cintura - 0.02 * k, n * 0.62), corpo.linha_em_z(m.z_cintura - 0.36 * k, n * 0.62)
    ls = np.concatenate([[lb], np.arange(np.ceil(lb + 0.2), lt - 0.2), [lt]])
    ult = len(ls) - 1
    for i, (x, w) in enumerate(((0.118 * k, 0.014 * k), (0.146 * k, 0.014 * k))):
        cc = np.array([[corpo.coluna_em_x(l, x + d * w * (1.15 - 0.3 * j / ult) + (ult - j) * 0.0015 * (2 * i - 1))
                        for d in np.linspace(-1, 1, 3)] for j, l in enumerate(ls)])
        ponta = faixa_sobre(corpo, "ponta", ls[:, None], cc, 0.0100 + 0.003 * i,
                            (1560, 1032, 90, 700), borda=0.003)
        ponta.pintar = i == 0
        grades.append(ponta)

    sombra_ambiente(m, grades)

    # ------------------------------------------------------------------ pintura
    telas = []
    ouro = {"ouro": t.OURO, "prata": t.PRATA, "cobre": t.COBRE}[op.get("metal", "ouro")]
    desenho = op.get("desenho", "losangos")

    def base(g, cor):
        tela = Tela(g).encher(cor)
        telas.append(tela)
        return tela

    c1 = base(corpo, pano)
    c1.vezes(rgb("d9d5de"), suave(m.z_quadril, z_barra, c1.Z) * 0.75)
    c1.manchas(3, 0.10, 90)
    c1.relevo(corpo.extra["onda"], 0.42)
    c1.dobras(21, 60, (0.10, 0.30), (0.004, 0.012), 0.22, onde=suave(m.z_braco, m.z_peito, c1.Z))
    c1.tecido(0.010)
    c1.ambiente(forca=0.85)
    c1.costura(c1.U, forca=0.35)
    for lado in (-1, 1):  # costura do lado do corpo
        c1.costura(c1.coluna - n * (0.5 + 0.25 * lado), forca=0.3, largura=0.05)
    c1.por(escuro, c1.dentro(c1.Vf - 0.035 * k) * com_murca)  # encoberto pela murça; só aparece numa fresta
    # Vista abotoada no meio do peito.
    peito = suave(m.z_cintura, m.z_cintura + 0.01, c1.Z) * (c1.Y < 0)
    c1.costura((np.abs(c1.X) - 0.015 * k) + 9.0 * (peito < 0.5), forca=0.45)
    bz = (c1.Z - m.z_cintura) / (0.044 * k)
    c1.joia(t.circulo(c1.X, (bz % 1 - 0.5) * 0.044 * k, 0.0052 * k) + 9.0 * (peito < 0.5), 0.004, ouro)
    # Barrado: faixa escura entre dois galões, com losangos.
    fv = c1.V
    if rasgo:
        c1.vezes(rgb("6a6478"), suave(0.16 * k, 0.0, fv) * 0.7)
        c1.dobras(77, 90, (0.05, 0.16), (0.002, 0.005), 0.55, onde=suave(0.22 * k, 0.03 * k, fv), giro=0.05)
        fv = fv + 9.0                                                 # a barra em farrapos não leva bordado
    c1.por(escuro, c1.dentro(np.abs(fv - 0.052 * k) - 0.030 * k))
    c1.vezes(t.SOMBRA_FRIA, np.clip(-corpo.em(corpo.extra["onda"], c1.linha, c1.coluna), 0, 1) * 0.35 * (fv < 0.085 * k))
    passo = c1.g.U[0].max() * 2 / 28
    uu = (c1.coluna / n * 28) % 1 - 0.5
    if desenho == "chamas":
        c1.joia(chama(uu * passo, fv - 0.026 * k, 0.0135 * k, 0.054 * k), 0.006, ouro)
        c1.joia(chama((np.abs(uu) - 0.5) * passo, fv - 0.026 * k, 0.0060 * k, 0.030 * k), 0.004, ouro)
    elif desenho == "ondas":
        for alto, fase in ((0.040, 0.0), (0.063, 0.5)):
            c1.metal(np.abs(fv - alto * k - 0.0080 * k * np.sin(2 * np.pi * (uu + fase))) * 0.8, 0.0026 * k, ouro, sombra=0.15)
        c1.joia(t.circulo(uu * passo, fv - 0.0515 * k, 0.0036 * k), 0.004, ouro)
    else:
        c1.joia(t.losango(uu * passo, fv - 0.052 * k, 0.010 * k, 0.017 * k), 0.006, ouro)
        c1.joia(t.circulo((np.abs(uu) - 0.5) * passo, fv - 0.052 * k, 0.0042 * k), 0.004, ouro)
    c1.metal(fv - 0.084 * k, 0.0040 * k, ouro)
    c1.metal(fv - 0.020 * k, 0.0032 * k, ouro)
    # Ramo bordado no meio da barra, entre as pontas da estola.
    frente = c1.X * (c1.Y < 0.0) + 9.0 * (c1.Y >= 0)
    if desenho == "chamas":
        for u0, tam in ((0.0, 0.17), (-0.034, 0.10), (0.034, 0.10)):
            c1.joia(chama(frente - u0 * k, fv - 0.098 * k, tam * 0.17 * k, tam * k), 0.006, ouro)
    elif desenho == "ondas":
        for alto, larg in ((0.120, 0.075), (0.142, 0.055), (0.164, 0.035)):
            c1.metal(np.maximum(np.abs(fv - alto * k - 0.0075 * k * np.sin(frente / (0.0125 * k))) * 0.8, (np.abs(frente) - larg * k) * 0.8),
                     0.0030 * k, ouro, sombra=0.2)
        c1.joia(t.circulo(frente, fv - 0.200 * k, 0.0105 * k), 0.006, t.PRATA)
    else:
        c1.joia(t.ramo(frente, fv - 0.100 * k, 0.13 * k, 0.013 * k), 0.005, ouro)

    mg_t = base(grades[1], pano)
    mg_t.manchas(4, 0.10, 60)
    mg_t.relevo(grades[1].extra["onda"], 0.30)
    mg_t.dobras(8, 34, (0.08, 0.22), (0.005, 0.014), 0.26)
    mg_t.dobras(9, 9, (0.05, 0.12), (0.004, 0.009), 0.28, vertical=False,
                onde=np.exp(-((mg_t.X - m.x_cotovelo) / 0.05) ** 2))
    mg_t.tecido(0.010)
    mg_t.ambiente(forca=0.7)
    punho = mg_t.Vf
    mg_t.sombra_de(punho - 0.074 * k, 0.012, 0.4)
    mg_t.por(escuro, mg_t.dentro(punho - 0.072 * k))
    mg_t.vezes(t.SOMBRA_FRIA, np.clip(-grades[1].em(grades[1].extra["onda"], mg_t.linha, mg_t.coluna), 0, 1) * 0.3
               * (punho < 0.07 * k))
    mg_t.metal(punho - 0.072 * k, 0.0042 * k, ouro)
    mg_t.metal(punho - 0.006 * k, 0.0040 * k, ouro)
    q = 12
    uu = (mg_t.coluna / (grades[1].nc - 1) * q + 0.5) % 1 - 0.5
    larg_u = 2 * grades[1].U[-1].max() / q
    mg_t.joia(t.losango(uu * larg_u, punho - 0.038 * k, 0.008 * k, 0.014 * k), 0.005, ouro)

    f_t = base(grades[2], escuro * 0.72 + forro * 0.1)
    f_t.vezes(rgb("8a86a8"), suave(0.0, 0.10 * k, f_t.V) * 0.8)
    f_t.dobras(2, 14, (0.05, 0.12), (0.004, 0.010), 0.3)

    b_t = base(barra, forro * 0.8)
    b_t.vezes(rgb("8a86a8"), 0.5)

    go = base(gg, escuro)
    go.ambiente(forca=0.6)
    alto_g = gg.em(np.repeat(np.array([h for _, h in linhas])[:, None], gg.nc, 1), go.linha, go.coluna)
    fora_g = go.linha < 3.2
    go.vezes(rgb("8a86a8"), (~fora_g) * 0.6)
    go.metal((alto_g - 0.88) * alto, 0.0034 * k, ouro)
    go.metal((alto_g - 0.04) * alto + (~fora_g) * 9, 0.0030 * k, ouro)

    if com_murca:
        _pintar_murca(base(murca, escuro), k, ouro)
    if com_estola:
        _pintar_estola(base(next(g for g in grades if g.nome == "estola"), escuro), k, ouro, desenho)

    ci = base(cinto, rgb("6b4a35"))
    ci.manchas(14, 0.15, 20, rgb("8a6a58"))
    alt_c = cinto.V[-1].mean()
    ci.clarear(np.exp(-((ci.V / alt_c - 0.62) / 0.12) ** 2) * 0.10)
    ci.ambiente(rgb("7a6078"), forca=0.5)
    ci.metal(np.abs(ci.V - alt_c / 2) - alt_c * 0.36, 0.0022 * k, ouro, sombra=0.2)
    ci.joia(np.abs(t.circulo(ci.X + 9.0 * (ci.Y > -0.02), ci.V - alt_c / 2, 0.0175 * k)) - 0.0042 * k, 0.004, ouro)

    p_g = next(g for g in grades if g.nome == "ponta")
    po = base(p_g, rgb("6b4a35"))
    po.manchas(15, 0.15, 20, rgb("8a6a58"))
    meia = p_g.U.max(1).mean()
    po.metal(np.abs(po.U) - (meia - 0.0030 * k), 0.0016 * k, ouro, sombra=0.2)
    po.metal(po.V - 0.012 * k, 0.012 * k, ouro)
    po.joia(t.losango(po.U, po.V - 0.045 * k, 0.0055 * k, 0.011 * k), 0.004, ouro)
    return grades, telas, LADO
