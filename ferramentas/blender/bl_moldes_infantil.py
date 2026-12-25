"""Roupas infantis de vila: camiseta, camisa, casaco, vestido, bermuda, calça, sapato e bota (chamados pelo bl_costura.py).

São costuradas no ManequimInfantil (bl_infantil.py), folgadas e simples. A parte de cima e o vestido recebem a cor de
roupa da receita; a parte de baixo e o calçado são "fixos" (ficam como foram pintados), para a criança não sair toda
de uma cor só.
"""
from __future__ import annotations

import numpy as np

import bl_pintura as t
from bl_molde import Grade, Manequim, alisar_pesos, barra_dobrada, curva, pesos_da_saia, sombra_ambiente, suave, tubo
from bl_moldes_armadura import Calca
from bl_moldes_camisa import Camisa, trocar_lado
from bl_moldes_tunica import SEM_MAO
from bl_pintura import Tela, couro, rgb

K = 1.25 / 1.738  # a criança em relação ao manequim adulto
CURTA = [(0, 0.070, 0.076), (0.45, 0.062, 0.066), (1, 0.066, 0.070)]
LONGA = [(0, 0.070, 0.076), (0.35, 0.057, 0.060), (0.8, 0.049, 0.051), (0.93, 0.046, 0.048), (1, 0.040, 0.042)]


def _cima(m: Manequim, z_barra: float, x_fim: float, perfil, **k) -> Camisa:
    padrao = {"folga": 0.018, "abre": (0.013, 0.012), "onda": 0.007, "onda_manga": 0.05, "gola_raio": (0.055, 0.055),
              "gola_z": (0.968, 0.990), "z_axila": 0.878, "nl_manga": 12, "cava": {"rz": 0.072 * K, "ry": 0.068 * K}}
    c = Camisa(m, z_barra, x_fim=x_fim, perfil=perfil, **{**padrao, **k})
    # O forro da barra anda com o pano que está na frente dele, senão aparece quando a perna vai para a frente.
    f = c.barra
    colunas = np.arange(f.P.shape[1], dtype=float)
    linhas = np.stack([[c.corpo.linha_em_z(z, k) for z, k in zip(linha, colunas)] for linha in f.P[..., 2]])
    f.W = c.corpo.em(c.corpo.W, linhas, colunas)
    return c


def _gola(c: Camisa, cor, y: int = 852) -> None:
    """Ribana em volta do pescoço."""
    g = c.gola_em_pe(0.016, (1404, y, 640, 40), abre=0.25)
    x = c.tela(g, cor)
    x.vezes(t.SOMBRA_FRIA, (0.5 + 0.5 * np.sin(x.U * 2 * np.pi / 0.004)) * 0.35)
    x.ambiente(forca=0.6)


def _acabar(c: Camisa, ct: Tela, mt: Tela, trama: float = 0.014) -> None:
    ct.tecido(trama)
    mt.tecido(trama)
    ct.costura(ct.V - 0.010, forca=0.7)
    ct.costura(ct.V - 0.013, forca=0.4)
    mt.costura(mt.Vf - 0.010, forca=0.7)


# ----------------------------------------------------------------------------- parte de cima

def camiseta(m: Manequim, op: dict):
    """Camiseta de manga curta. opcoes: listras (cor das listras), estrela (cor da estrela no peito)."""
    pano = rgb(op.get("pano", "f6f1e6"))
    c = _cima(m, 0.560, 0.226, CURTA)
    sombra_ambiente(m, c.grades, 0.10)
    ct, mt = c.pano(pano, 0.75)
    if "listras" in op:
        cor, passo = rgb(op["listras"]), 0.040
        zona = suave(0.985, 0.955, ct.Z)
        ct.por(cor, ct.dentro(np.abs((ct.Z - 0.60) % passo - passo / 2) - 0.0085) * zona * 0.92)
        dx = np.abs(mt.X) - 0.112
        mt.por(cor, mt.dentro(np.abs(dx % passo - passo / 2) - 0.0085) * (dx > 0) * 0.92)
    if "estrela" in op:
        d = t.estrela(ct.X, ct.Z - 0.845, 0.036, 5, 0.46) + 9.0 * (ct.Y > 0)
        ct.por(rgb(op["estrela"]), ct.dentro(d))
        ct.pespontos(d - 0.004, np.arctan2(ct.Z - 0.845, ct.X) * 0.03, rgb(op["estrela"]) * 0.8, 0.006)
    barra = rgb(op.get("barra", op.get("listras", "ddd5c6")))
    mt.por(barra, mt.dentro(mt.Vf - 0.010) * 0.9)
    _acabar(c, ct, mt)
    _gola(c, barra)
    return c.pronto()


def camisa(m: Manequim, op: dict):
    """Camisa de manga comprida, com abotoadura curta no peito e punho."""
    pano, punho = rgb(op.get("pano", "f1eadb")), rgb(op.get("punho", "d8cbb2"))
    c = _cima(m, 0.548, m.x_mao - 0.006, LONGA, nl_manga=18, onda_manga=0.06)
    sombra_ambiente(m, c.grades, 0.10)
    ct, mt = c.pano(pano, 0.85)
    if "xadrez" in op:
        cor = rgb(op["xadrez"])
        for a, b in ((ct.U, ct.Z), (mt.U, np.abs(mt.X))):
            alvo = ct if a is ct.U else mt
            for v in (a, b):
                alvo.vezes(cor, alvo.dentro(np.abs(v % 0.034 - 0.017) - 0.0055) * 0.8)
    frente = 9.0 * (ct.Y > 0)
    vista = t.caixa(ct.X, ct.Z - 0.905, 0.012, 0.062, 0.003) + frente
    ct.sombra_de(vista, 0.005, 0.4)
    ct.por(punho, ct.dentro(vista))
    ct.costura(vista + 0.003, forca=0.6)
    for z in (0.936, 0.904, 0.872):
        ct.joia(t.circulo(ct.X, ct.Z - z, 0.0046) + frente, 0.004, t.COBRE)
    mt.por(punho, mt.dentro(mt.Vf - 0.020))
    mt.costura(mt.Vf - 0.020, forca=0.8)
    mt.dobras(33, 24, (0.02, 0.05), (0.002, 0.004), 0.4, onde=suave(0.07, 0.02, mt.Vf))
    _acabar(c, ct, mt, 0.018)
    _gola(c, punho)
    return c.pronto()


def casaco(m: Manequim, op: dict):
    """Casaco fechado de lã, com botões de madeira, bolsos e gola baixa."""
    pano, viva = rgb(op.get("pano", "e2d6c0")), rgb(op.get("viva", "b9a382"))
    c = _cima(m, 0.522, m.x_mao - 0.012, [(a, b + 0.007, d + 0.007) for a, b, d in LONGA], folga=0.026, abre=(0.030, 0.026), onda=0.006,
              onda_manga=0.04, nl_manga=16, gola_raio=(0.059, 0.059))
    g = c.gola_em_pe(0.034, (1404, 852, 640, 70), abre=0.55, larg=1.05)
    sombra_ambiente(m, c.grades, 0.12)
    ct, mt = c.pano(pano, 0.7)
    frente = 9.0 * (ct.Y > 0)
    risca = np.abs(ct.X - 0.016) + frente
    ct.sombra_de(risca - 0.001, 0.006, 0.55)
    ct.costura(risca, forca=1.0, largura=0.0012)
    ct.pespontos(np.abs(ct.X + 0.012) + frente, ct.Z, viva * 0.75)
    for z in (0.925, 0.850, 0.775, 0.700, 0.625):
        ct.joia(t.circulo(ct.X - 0.002, ct.Z - z, 0.0085) + frente, 0.006, t.COBRE)
        for u in (-0.0022, 0.0022):
            ct.vezes(rgb("4a2f20"), ct.dentro(t.circulo(ct.X - 0.002 - u, ct.Z - z, 0.0012) + frente))
    for s in (-1, 1):
        b = t.caixa(ct.X - 0.066 * s, ct.Z - 0.612, 0.028, 0.030, 0.008) + frente
        ct.sombra_de(b, 0.006, 0.45)
        ct.por(pano * 0.96, ct.dentro(b) * 0.6)
        ct.costura(b, forca=0.8)
        ct.por(viva, ct.dentro(t.caixa(ct.X - 0.066 * s, ct.Z - 0.637, 0.029, 0.0065, 0.002) + frente))
    mt.por(viva, mt.dentro(mt.Vf - 0.026))
    mt.costura(mt.Vf - 0.026, forca=0.8)
    ct.por(viva, ct.dentro(ct.V - 0.012))
    _acabar(c, ct, mt, 0.035)
    x = c.tela(g, viva)
    x.tecido(0.035)
    x.ambiente(forca=0.7)
    return c.pronto()


# ----------------------------------------------------------------------------- vestido

def vestido(m: Manequim, op: dict):
    """Vestido de vila, abaixo do joelho, de manga, com faixa na cintura."""
    pano, faixa = rgb(op.get("pano", "f5efe3")), rgb(op.get("faixa", "cfc3ae"))
    longa = bool(op.get("manga_longa"))
    c = _cima(m, op.get("barra_z", 0.262), m.x_mao - 0.006 if longa else 0.238, LONGA if longa else
              [(0, 0.070, 0.076), (0.45, 0.070, 0.074), (0.85, 0.072, 0.076), (1, 0.056, 0.058)], folga=0.016, abre=(0.088, 0.084), onda=0.020,
              alt_tronco=1700, nl_manga=18 if longa else 12, onda_manga=0.07, semente=op.get("semente", 17))
    sombra_ambiente(m, c.grades, 0.12)
    ct, mt = c.pano(pano, 0.9)
    if "flores" in op:
        cor = rgb(op["flores"])
        for tela, a, b in ((ct, ct.U, ct.Z), (mt, mt.U, np.abs(mt.X))):
            passo = 0.034
            i = np.floor(b / passo)
            u, v = (a + (i % 2) * passo / 2) % passo - passo / 2, b % passo - passo / 2
            ang, raio = np.arctan2(v, u), np.hypot(u, v)
            tela.por(cor, tela.dentro(raio - 0.0046 * (1 + 0.35 * np.cos(5 * ang))) * 0.95)
            tela.por(rgb("fff6d8"), tela.dentro(raio - 0.0015))
    cinta = np.abs(ct.Z - 0.722) - 0.013
    ct.sombra_de(cinta, 0.008, 0.5)
    ct.por(faixa, ct.dentro(cinta))
    ct.costura(cinta, forca=0.7)
    ct.dobras(51, 40, (0.03, 0.10), (0.002, 0.006), 0.35, onde=np.exp(-((ct.Z - 0.685) / 0.035) ** 2))
    ct.por(faixa, ct.dentro(np.abs(ct.V - 0.030) - 0.0055))
    ct.costura(np.abs(ct.V - 0.030) - 0.0055, forca=0.5)
    mt.por(faixa, mt.dentro(mt.Vf - 0.012))
    _acabar(c, ct, mt, 0.012)
    _gola(c, faixa)
    return c.pronto()


# ----------------------------------------------------------------------------- parte de baixo

def calca(m: Manequim, op: dict):
    """Calça comprida ou, com {"bermuda": true}, bermuda até o joelho. Cós de elástico, folgada."""
    pano = rgb(op.get("pano", "6f7f9c"))
    curta = bool(op.get("bermuda"))
    z_barra = 0.338 if curta else 0.076
    folga = (lambda z: curva(z, [(z_barra, 0.030), (0.45, 0.020), (0.56, 0.012), (0.64, 0.009), (0.72, 0.007)])) if curta else \
        (lambda z: curva(z, [(z_barra, 0.026), (0.20, 0.017), (0.356, 0.016), (0.50, 0.015), (0.56, 0.012), (0.64, 0.009), (0.72, 0.007)]))
    c = Calca(m, z_barra, folga)
    dobra = tubo(barra_dobrada(c.perna.P[:, :-1], 0, 0.004, 0.022, 2))
    for lado, ref in ((1, c.perna), (-1, c.dir)):
        f = Grade("forro_barra", dobra * [lado, 1, 1], ret=(904, 0, 640, 40), inverter=lado > 0, pintar=lado > 0)
        f.W = np.repeat(ref.W[:1], 3, axis=0)
        c.grades.append(f)
    # O forro precisa olhar para dentro da perna.
    for f, ref in zip(c.grades[-2:], (c.perna, c.dir)):
        f.inverter = not ref.inverter
    for g in c.grades:
        g.fixo = True
    sombra_ambiente(m, c.grades, 0.08)
    p = Tela(c.perna).encher(pano)
    p.manchas(3, 0.12, 60)
    p.dobras(5, 26, (0.05, 0.13), (0.003, 0.008), 0.24)
    p.dobras(6, 14, (0.04, 0.08), (0.003, 0.007), 0.30, vertical=False, onde=np.exp(-((p.Z - m.z_virilha) / 0.04) ** 2)
             + (0 if curta else np.exp(-((p.Z - m.z_joelho) / 0.05) ** 2)))
    p.tecido(0.022)
    p.ambiente(forca=0.8)
    p.costura(p.coluna - c.nc / 4, forca=0.45, largura=0.06)
    p.costura(p.V - 0.014, forca=0.8)
    if "remendo" in op:
        d = t.caixa(p.X - 0.062, p.Z - (m.z_joelho + 0.012), 0.024, 0.024, 0.006) + 9.0 * (p.Y > 0.0)
        p.sombra_de(d, 0.004, 0.4)
        p.por(rgb(op["remendo"]), p.dentro(d))
        p.pespontos(d + 0.004, p.X + p.Z, rgb("f2e6cc"), 0.006)
    if "barra" in op:
        p.por(rgb(op["barra"]), p.dentro(p.V - 0.014))
    q = Tela(c.cos).encher(pano)
    q.ambiente(forca=0.8)
    q.vezes(t.SOMBRA_FRIA, suave(0.024, 0.018, q.Vf) * (0.5 + 0.5 * np.sin(q.U * 2 * np.pi / 0.006)) * 0.5)
    q.costura(q.Vf - 0.024, forca=0.7)
    forro = Tela(c.grades[-2]).encher(pano * 0.6)
    return c.grades, [p, q, forro], 2048


# ----------------------------------------------------------------------------- calçado

def calcado(m: Manequim, op: dict):
    """Sapato fechado com meia ou, com {"cano": altura em metros}, bota de cano. O pé assenta em z = 0."""
    cor, sola, meia = rgb(op.get("couro", "8a5a3a")), rgb(op.get("sola", "4c3a30")), rgb(op.get("meia", "f3efe6"))
    cano = float(op.get("cano", 0.0))
    xf, yf = m.cab["L_Foot"][0], m.cab["L_Foot"][1]
    yt = m.cab["L_ToeBase"][1]
    atras, comp = yf + 0.038, 0.176
    nc = 48
    a = 2 * np.pi * np.arange(nc) / nc  # 0 = bico, pi/2 = fora
    y = atras - comp / 2 - np.cos(a) * comp / 2
    s = (atras - y) / comp  # 0 = calcanhar, 1 = bico
    larg = curva(s, [(0, 0.0275), (0.18, 0.0285), (0.42, 0.0290), (0.68, 0.0365), (0.86, 0.0345), (1, 0.0270)])
    lado = np.sign(np.sin(a)) * np.abs(np.sin(a)) ** 0.62
    contorno = np.stack([xf + larg * lado - 0.004 * suave(0.5, 1.0, s), y], 1)
    z_sola, z_boca = 0.015, 0.082
    boca = np.stack([xf + 0.0350 * np.sin(a), yf - 0.003 - 0.0385 * np.cos(a)], 1)
    frente = (1 + np.cos(a)) / 2
    alto = 0.050 + 0.012 * (1 - frente)
    ts = np.linspace(0, 1, 15)
    P = np.zeros((len(ts), nc, 3))
    for i, v in enumerate(ts):
        P[i, :, :2] = ((1 - v) ** 2 + 2 * v * (1 - v) * 0.97)[..., None] * contorno + (1 - (1 - v) ** 2 - 2 * v * (1 - v) * 0.97) * boca
        P[i, :, 2] = (1 - v) ** 2 * z_sola + 2 * v * (1 - v) * alto + v ** 2 * z_boca
    if cano:
        zs = np.linspace(z_boca, cano, 7)[1:]
        cy = curva(zs, [(z_boca, yf - 0.003), (m.z_joelho, m.cab["L_LowerLeg"][1])])
        r = curva(zs, [(z_boca, 0.0365), (0.12, 0.0385), (max(cano, 0.121), 0.0455)])
        P = np.concatenate([P, np.stack([np.stack([xf + rr * np.sin(a), yy - rr * np.cos(a), np.full(nc, zz)], 1)
                                         for zz, yy, rr in zip(zs, cy, r)])])

    def peso(Q):
        w = np.zeros((*Q.shape[:2], len(m.ossos)))
        perna = suave(0.066, 0.100, Q[..., 2])
        dedo = suave(yt + 0.014, yt - 0.020, Q[..., 1]) * (1 - perna)
        w[..., m.osso("L_LowerLeg")] = perna
        w[..., m.osso("L_ToeBase")] = dedo
        w[..., m.osso("L_Foot")] = 1 - perna - dedo
        return w

    fora = np.stack([contorno[:, 0] - xf, contorno[:, 1] - (atras - comp / 2)], 1)
    fora /= np.maximum(np.linalg.norm(fora, axis=1, keepdims=True), 1e-9)
    beira = contorno + fora * 0.0032
    S = np.stack([np.concatenate([q, np.full((nc, 1), z)], 1) for q, z in ((contorno * 1.0, 0.0), (beira, 0.0015), (beira, z_sola - 0.001),
                                                                         (contorno, z_sola + 0.0015))])
    centro = np.array([xf, atras - comp / 2, 0.0])
    B = np.stack([np.concatenate([contorno, np.zeros((nc, 1))], 1) * (1 - v) + centro * v for v in (0.0, 0.5, 0.98)])
    altura_meia = (cano or z_boca) + (0.022 if cano else 0.050)
    zm = np.linspace(z_boca - 0.012 if not cano else cano - 0.03, altura_meia, 7)
    cy = curva(zm, [(m.z_tornozelo, yf), (m.z_joelho, m.cab["L_LowerLeg"][1])])
    rm = curva(zm, [(0.05, 0.0315), (0.075, 0.0312), (0.14, 0.0365), (0.24, 0.0455)])
    M = np.stack([np.stack([xf + r * np.sin(a), yy - r * np.cos(a), np.full(nc, zz)], 1) for zz, yy, r in zip(zm, cy, rm)])
    M[-1, :, :2] += (np.array([xf, cy[-1]]) - M[-1, :, :2]) * 0.10  # a borda da meia encosta na pele
    grades = []
    pares = {}
    for nome, Q, ret, vira in (("couro", P, (0, 0, 1100, 900), False), ("sola", S, (0, 904, 1100, 100), False),
                               ("base", B, (1104, 0, 400, 200), True), ("meia", M, (0, 1008, 1100, 300), False),
                               ("forro", barra_dobrada(P, -1, 0.0035, 0.020, 2), (1104, 204, 400, 60), True)):
        Q = tubo(Q)
        w = peso(Q)
        for lado_ in (1, -1):
            g = Grade(nome, Q * [lado_, 1, 1], ret=ret, fixo=True, pintar=lado_ > 0)
            g.W = w if lado_ > 0 else trocar_lado(m, w)
            # O lado de fora: a normal da grade tem de apontar para longe do meio (ou para dentro, no forro).
            n = g.normais()
            meio = g.P.mean((0, 1))
            sinal = (n * (g.P - meio)).sum() if nome != "base" else -n[..., 2].sum()
            g.inverter = bool(sinal < 0) != (nome == "forro")
            grades.append(g)
            pares.setdefault(nome, []).append(g)
    sombra_ambiente(m, grades, 0.06)
    x = couro(Tela(pares["couro"][0]), cor, 7)
    x.ambiente(rgb("7a6078"), forca=0.5)
    x.clarear(np.exp(-((x.Z - 0.050) / 0.012) ** 2) * suave(yt + 0.02, yt - 0.03, x.Y) * 0.16)
    claro = np.clip(cor * 1.7, 0, 1)
    bico = x.Y - (yt + 0.006 + 0.25 * np.abs(x.X - xf) - 0.004)
    x.costura(np.where(x.Z < 0.075, bico, 9.0), rgb("5a3a2c"), 0.8)
    x.pespontos(np.where(x.Z < 0.075, bico - 0.003, 9.0), x.X * 1.0, claro, 0.005)
    dx = x.X - xf
    if not cano:  # tira com botão sobre o peito do pé
        tira = np.abs(x.Y - (yt + 0.045)) - 0.0075 + 9.0 * (x.Z < 0.024)
        x.sombra_de(tira, 0.005, 0.5, rgb("5a3a2c"))
        x.por(cor * 0.82, x.dentro(tira))
        x.costura(tira, rgb("4a2f22"), 0.7)
        x.joia(np.hypot(dx - 0.022, x.Y - (yt + 0.045)) - 0.0048 + 9.0 * (x.Z < 0.024), 0.004, t.OURO)
    else:  # cadarço na frente e dobra no alto do cano
        fr = 9.0 * (x.Y > yf - 0.012)
        lingua = np.abs(dx) - 0.010 + fr
        zona = (x.Z > 0.058) & (x.Z < cano - 0.022)
        x.vezes(rgb("5a3a2c"), x.dentro(lingua) * zona * 0.55)
        q = (x.Z / 0.013) % 1
        for sg in (-1, 1):
            d = np.abs(dx * sg - (q - 0.5) * 0.022) - 0.0016 + fr
            x.por(rgb(op.get("cadarco", "e9d9b4")), x.dentro(d) * zona)
        x.por(np.clip(cor * 1.25, 0, 1), x.dentro(x.Vf - 0.018))
        x.costura(x.Vf - 0.018, rgb("4a2f22"), 0.9)
    x.costura(x.Vf - 0.004, rgb("5a3a2c"), 0.6)
    so = Tela(pares["sola"][0]).encher(sola)
    so.costura(so.V - so.V.max() * 0.5, forca=0.5)
    ba = Tela(pares["base"][0]).encher(sola * 0.8)
    me = Tela(pares["meia"][0]).encher(meia)
    me.vezes(t.SOMBRA_FRIA, (0.5 + 0.5 * np.sin(me.U * 2 * np.pi / 0.005)) * 0.30)
    me.ambiente(forca=0.7)
    me.costura(me.Vf - 0.010, forca=0.6)
    if "faixa" in op:
        me.por(rgb(op["faixa"]), me.dentro(np.abs(me.Vf - 0.016) - 0.003))
    fo = Tela(pares["forro"][0]).encher(cor * 0.55)
    return grades, [x, so, ba, me, fo], 2048
