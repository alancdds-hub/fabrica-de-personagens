"""Moldes de camisa e túnica curta: linho com colete, avental de couro, arqueiro (chamados pelo bl_costura.py).

camisa_base() faz o que toda parte de cima tem em comum (tronco, mangas, dobra de dentro e gola); cada molde
põe o que é dele por cima com faixa_sobre() e pinta. A armadura (bl_moldes_armadura.py) usa a mesma base.
"""
from __future__ import annotations

import numpy as np

import bl_pintura as t
from bl_molde import (Grade, Manequim, Tronco, alisar_pesos, barra_dobrada, curva, faixa_sobre, manga,
                      pesos_da_saia, sombra_ambiente, suave, tubo)
from bl_moldes_tunica import SEM_MAO, pregas
from bl_pintura import Tela, couro, da_beira, perto_de, rgb

FRIA = rgb("8a86a8")


class Camisa:
    """Tronco + mangas + dobras. Guarda as grades e as medidas que os moldes usam."""

    def __init__(self, m: Manequim, z_barra: float, *, folga=0.014, abre=(0.030, 0.030), x_fim: float | None = None,
                 perfil=None, cava=None, gola_raio=(0.066, 0.064), gola_z=None, onda=0.010, onda_manga=0.05,
                 semente=11, bico=None, alt_tronco=1000, desce=None, nl_manga=12, meia_cava=5,
                 z_axila: float | None = None):
        self.m, self.k = m, m.altura / 1.738
        k = self.k
        self.nc = nc = 80
        ang = self.ang = 2 * np.pi * (np.arange(nc) / nc - 0.5)
        self.centro = lambda z: curva(z, [(0, 0.02), (m.z_virilha, 0.0), (m.z_cintura, -0.02), (m.z_peito, 0.0),
                                          (m.z_braco, m.y_braco - 0.008)])
        z_q = m.z_quadril
        sobra = 0.006 if m.sexo == "m" else 0.016  # no quadril tem de caber a calça por baixo
        quadril = m.contorno(z_q, float(self.centro(z_q)), ang) + (folga + sobra) * k

        def saia(z, a, r):
            if z >= z_q:
                return r
            s = (z_q - z) / max(z_q - z_barra, 1e-3)
            mais = np.sqrt((abre[0] * np.sin(a)) ** 2 + (abre[1] * np.cos(a)) ** 2) * k
            return np.maximum(quadril + mais * s, r)

        fem = m.sexo == "f"
        self.gola_raio = tuple(v * k * (0.90 if fem else 1.0) for v in gola_raio)
        tr = Tronco(m, z_barra, lambda z, a: (folga + sobra * suave(m.z_cintura, z_q, z)) * k, nc=nc, passo=0.045 * k, folga_ombro=min(folga, 0.012) * k,
                    z_axila=z_axila, forma=saia, meia_cava=meia_cava, gola_raio=self.gola_raio, gola_z=gola_z,
                    cava={"ry": 0.070 * k, "rz": 0.076 * k, "x": 0.012, "inclina": -0.018, "dz": -0.010 * k,
                          **(cava or {})})
        self.tr = tr
        P = tr.P
        ond = pregas(ang[None], P[..., 2], semente)
        amp = onda * k * suave(m.z_cintura, z_barra, P[..., 2])
        fora = np.stack([P[..., 0], P[..., 1] - self.centro(P[..., 2]), np.zeros(P.shape[:2])], -1)
        fora /= np.maximum(np.linalg.norm(fora, axis=2, keepdims=True), 1e-9)
        P = P + fora * (ond * amp)[..., None]
        if bico is not None:  # barra em pontas: desce ou sobe por ângulo
            P[..., 2] += bico(ang)[None] * k * suave(z_q, z_barra, P[..., 2])
        tr.P = P
        self.corpo = tr.grade("tronco", (0, 0, 1400, alt_tronco))
        self.corpo.extra["onda"] = tubo(ond * suave(m.z_cintura + 0.02, z_barra + 0.05, P[..., 2]))
        W = pesos_da_saia(m, self.corpo.P, m.pesos_perto(self.corpo.P, sem=SEM_MAO), z_q + 0.02, z_q - 0.09)
        self.corpo.W = alisar_pesos(W, 4)
        self.grades = [self.corpo]
        self.pares = {}
        self.x_fim = x_fim or m.x_mao - 0.012 * k
        perfil = perfil or [(0, 0.070, 0.076), (0.4, 0.056, 0.060), (0.8, 0.048, 0.050), (1, 0.040, 0.042)]
        self.mg = mg = manga(tr, self.x_fim, [(a, b * k, c * k) for a, b, c in perfil], nl=nl_manga,
                             desce=[(a, d * k) for a, d in (desce or [(0, -0.010), (0.5, -0.004), (1, -0.002)])])
        psi = np.linspace(0, 2 * np.pi, mg.shape[1], endpoint=False)
        s = np.linspace(0, 1, mg.shape[0])[:, None]
        ond_m = pregas(psi[None], s * 3, semente + 3, (3, 5, 7)) * suave(0.1, 0.4, s) * suave(1.0, 0.92, s)
        raio = mg - np.stack([mg[..., 0], np.full(mg.shape[:2], m.y_braco), np.full(mg.shape[:2], m.z_braco)], -1)
        self.mg = mg = mg + raio * (ond_m * onda_manga)[..., None]
        self.por_par("manga", tubo(mg), (1404, 0, 640, 760), perto=True, inverter=True)
        self.pares["manga"][0].extra["onda"] = tubo(ond_m)
        dobra = barra_dobrada(mg, -1, 0.005 * k, 0.030 * k, 2)
        self.por_par("forro_manga", tubo(dobra), (1404, 764, 640, 40), inverter=True)
        for g, f in zip(self.pares["manga"], self.pares["forro_manga"]):
            f.W[:] = g.W[-1]
        self.barra = Grade("forro_barra", tubo(barra_dobrada(tr.P, 0, 0.005 * k, 0.035 * k, 2)),
                           ret=(1404, 808, 640, 40), inverter=True)
        self.barra.W = np.repeat(self.corpo.W[:1], 3, axis=0)
        self.grades.append(self.barra)
        self.n = nc
        self.cols = np.arange(nc + 1, dtype=float)
        self.telas: list[Tela] = []

    def por_par(self, nome: str, P: np.ndarray, ret: tuple, inverter: bool, W=None, perto: bool = False, **k) -> list[Grade]:
        """A mesma peça nos dois lados (P é a do lado esquerdo), com uma pintura só."""
        par = []
        for lado in (1, -1):
            g = Grade(nome, P * [lado, 1, 1], ret=ret, inverter=inverter if lado > 0 else not inverter, **k)
            if W is not None:
                g.W = W if lado > 0 else trocar_lado(self.m, W)
            elif perto:
                g.W = alisar_pesos(self.m.pesos_perto(g.P, sem=SEM_MAO), 4)
            else:
                g.W = np.zeros((*P.shape[:2], len(self.m.ossos)))
            g.pintar = lado > 0
            par.append(g)
        self.pares[nome] = par
        self.grades += par
        return par

    def linha(self, z: float, coluna: float | None = None):
        return self.corpo.linha_em_z(z, self.n / 2 if coluna is None else coluna)

    def sobre(self, nome, linhas, colunas, altura, ret, **k) -> Grade:
        g = faixa_sobre(self.corpo, nome, linhas, colunas, altura, ret, **k)
        self.grades.append(g)
        return g

    def altura_na_cava(self, linhas, colunas, altura: float, minimo: float = 0.0025) -> np.ndarray:
        """A veste sem manga assenta na camisa perto da cava, senão levanta quando o braço desce."""
        P = self.corpo.em(self.corpo.P, linhas, np.asarray(colunas, float) % self.n) * [1, 1, 1]
        P = np.where((P[..., :1] < 0), P * [-1, 1, 1], P)
        d = np.linalg.norm(P[..., None, :] - self.tr.anel, axis=-1).min(-1)
        return (minimo + (altura - minimo) * suave(0.0, 0.05, d)) * self.k

    def tirar_do_tronco(self, meia, z_ate: float, dentro: bool) -> None:
        """Apaga o pano que outra camada tapa, da barra até z_ate: `dentro` da faixa da frente, ou fora dela.
        meia(linha, z) = meia largura dessa faixa, em colunas a contar do meio da frente."""
        c, colunas = self.corpo, np.arange(self.n) + 0.5
        primeira = int(np.argmax(c.faces.any(1)))
        for l in range(primeira, c.nl - 1):
            z = float(c.em(c.P, l + 0.5, float(self.n // 2))[2])
            if z > z_ate:
                break
            some = (np.abs(colunas - self.n // 2) < meia(l + 0.5, z)) == dentro
            c.faces[l, some] = False
            if l == primeira:
                self.barra.faces[:, some] = False

    def colete(self, nome: str, z_de: float, altura: float, ret, abertura=None, ate: int = 0, na_cava: float = 0.0025, **k) -> Grade:
        """Veste sem manga na malha do tronco: de z_de até `ate` linhas abaixo da gola, com a cava no lugar.
        abertura(z) = meia largura aberta na frente, em metros. Sem ela, a veste é fechada (coluna 0 = costas).
        Com ela, a coluna 0 é a beira esquerda da frente e a volta termina na beira direita.
        na_cava = quanto a beira da cava sobe da camisa; com 0 ela encosta na manga (casaco)."""
        c, n, meio = self.corpo, self.n, self.n // 2
        l0 = int(round(float(np.min(c.linha_em_z(z_de)))))
        l1 = c.nl - 1 - ate
        linhas = np.arange(l0, l1 + 1, dtype=float)
        faces = c.faces[l0:l1]
        if abertura is None:
            colunas = np.broadcast_to(self.cols, (len(linhas), n + 1))
        else:
            faces = np.concatenate([faces[:, meio:], faces[:, :meio]], 1)
            colunas = np.zeros((len(linhas), n + 1))
            for i, l in enumerate(linhas):
                x = float(abertura(c.em(c.P, l, float(meio))[2]))
                beira = c.coluna_em_x(l, x) - meio
                volta = np.arange(n + 1, dtype=float)
                volta[:14] = np.linspace(beira, 13, 14)
                volta[-14:] = n - volta[:14][::-1]
                colunas[i] = volta + meio
        h = self.altura_na_cava(linhas[:, None], colunas, altura, na_cava)
        if abertura is not None:
            h = h.copy()
            h[:, 0] = h[:, -1] = 0.0035 * self.k
        g = faixa_sobre(c, nome, linhas[:, None], colunas, h, ret, **k)
        g.faces = faces.copy()
        self.grades.append(g)
        return g

    def tira(self, nome: str, caminho, meia: float, altura: float, ret: tuple, base: Grade | None = None,
             passos: int = 24, **k) -> Grade:
        """Tira (alça, bandoleira) que passa pelos pontos [(linha, coluna), ...] por cima da roupa."""
        base = base or self.corpo
        cam = np.array(caminho, float)
        s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(
            base.em(base.P, cam[:, 0], cam[:, 1] % self.n), axis=0), axis=1))])
        q = np.linspace(0, s[-1], passos)
        l, co = curva(q, list(zip(s, cam[:, 0]))), curva(q, list(zip(s, cam[:, 1]))) % self.n
        P = base.em(base.P, l, co)
        N = base.em(base.normais(), l, co)
        N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
        T = np.gradient(P, axis=0)
        lado = np.cross(N, T)
        lado /= np.maximum(np.linalg.norm(lado, axis=1, keepdims=True), 1e-9)
        d = np.array([-1, -0.8, 0, 0.8, 1])
        h = np.array([0.3, 1, 1.1, 1, 0.3]) * altura * self.k
        g = Grade(nome, P[:, None] + lado[:, None] * (d * meia * self.k)[None, :, None] + N[:, None] * h[None, :, None],
                  ret=ret, **k)
        g.W = np.repeat(base.em(base.W, l, co)[:, None], 5, 1)
        g.inverter = bool((g.normais()[:, 2] * N).sum() < 0)
        self.grades.append(g)
        return g

    def bracal(self, x_de: float, x_ate: float, altura, ret: tuple, linhas: int = 8, nome: str = "bracal") -> list[Grade]:
        """Tubo por cima das duas mangas, do x_de ao x_ate."""
        par = []
        for i, mg in enumerate(self.pares["manga"]):
            xs = np.abs(mg.P[:, 0, 0])
            l0, l1 = (np.interp(x, xs, np.arange(mg.nl)) for x in (x_de, x_ate))
            ls = np.linspace(l0, l1, linhas)
            g = faixa_sobre(mg, nome, ls[:, None], np.arange(mg.nc, dtype=float)[None], altura, ret,
                            borda=0.001, fechada=True, inverter=mg.inverter)
            g.pintar, g.fixo = i == 0, True
            par.append(g)
        self.pares[nome] = par
        self.grades += par
        return par

    def gola_em_pe(self, alto: float, ret: tuple, abre=0.55, larg=1.0) -> Grade:
        anel, k = self.tr.P[-1], self.k
        eixo = anel.mean(0)
        linhas = [(1.0, 0.0), (0.985 * larg, 0.35), (0.975 * larg, 0.7), (0.985 * larg, 1.0), (0.94 * larg, 1.0),
                  (0.93, 0.5), (0.90, -0.2)]
        P = np.stack([eixo + (anel - eixo) * [f, f, 1] + [0, 0, alto * k * h] for f, h in linhas])
        frente = np.exp(-(self.ang / 0.22) ** 2)
        P[1:, :, 2] -= (np.array([h for _, h in linhas])[1:, None].clip(0) * alto * k * abre) * frente
        P[:3] = self.m.afastar(P[:3], 0.005 * k)
        g = Grade("gola", tubo(P), ret=ret)
        g.W = alisar_pesos(self.m.pesos_perto(g.P, sem=SEM_MAO), 4)
        g.W[0] = self.corpo.W[-1]
        g.extra["alt"] = np.repeat(np.array([h for _, h in linhas])[:, None], g.nc, 1)
        self.grades.append(g)
        return g

    def tela(self, g: Grade, cor) -> Tela:
        x = Tela(g).encher(cor)
        self.telas.append(x)
        return x

    def pano(self, cor, forca=1.0) -> tuple[Tela, Tela]:
        """Pinta tronco, mangas e os lados de dentro com um pano simples. Devolve as telas de tronco e manga."""
        m, k = self.m, self.k
        c = self.tela(self.corpo, cor)
        c.manchas(3, 0.12 * forca, 80)
        c.relevo(self.corpo.extra["onda"], 0.45 * forca)
        c.dobras(21, 46, (0.08, 0.22), (0.004, 0.011), 0.24 * forca)
        c.dobras(22, 20, (0.05, 0.12), (0.004, 0.009), 0.26 * forca, vertical=False,
                 onde=np.exp(-((c.Z - m.z_cintura) / 0.07) ** 2))
        c.ambiente(forca=0.85)
        g = self.pares["manga"][0]
        s = self.tela(g, cor)
        s.manchas(4, 0.12 * forca, 60)
        s.relevo(g.extra["onda"], 0.40 * forca)
        s.dobras(8, 26, (0.06, 0.18), (0.004, 0.011), 0.26 * forca)
        s.dobras(9, 12, (0.04, 0.10), (0.004, 0.008), 0.32 * forca, vertical=False,
                 onde=np.exp(-((s.X - m.x_cotovelo) / 0.045) ** 2))
        s.ambiente(forca=0.7)
        s.costura(s.V - 0.004 * k, forca=0.5)
        for nome in ("forro_manga",):
            self.tela(self.pares[nome][0], cor * 0.62)
        self.tela(self.barra, cor * 0.62)
        return c, s

    def pronto(self, lado: int = 2048):
        # As telas têm de sair na ordem que for; só as grades que pintam ganham uma.
        return self.grades, self.telas, lado


def trocar_lado(m: Manequim, W: np.ndarray) -> np.ndarray:
    """Pesos do lado esquerdo passados para o direito."""
    ordem = [m.ossos.index(n.replace("_L_", "_#_").replace("_R_", "_L_").replace("_#_", "_R_"))
             if n.replace("_L_", "_#_").replace("_R_", "_L_").replace("_#_", "_R_") in m.ossos else i
             for i, n in enumerate(m.ossos)]
    return W[..., ordem]


def cinto(c: Camisa, z: float, meia: float, altura: float, ret: tuple, cor, fivela=t.OURO, x_fivela: float = 0.0,
          fixo: bool = True) -> Grade:
    """Cinto de couro em volta do tronco, com fivela pintada e furos."""
    k = c.k
    l0, l1 = c.corpo.linha_em_z(z - meia * k), c.corpo.linha_em_z(z + meia * k)
    ls = np.linspace(0, 1, 5)[:, None]
    g = c.sobre("cinto", l0 * (1 - ls) + l1 * ls, c.cols[None], altura, ret, borda=altura * 0.35, fechada=True)
    g.fixo = fixo

    def pintar() -> Tela:
        x = couro(Tela(g), cor)
        alt = g.V[-1].mean()
        x.clarear(np.exp(-((x.V / alt - 0.62) / 0.14) ** 2) * 0.10)
        x.ambiente(rgb("7a6078"), forca=0.5)
        x.vezes(rgb("6a4a3a"), suave(0.10, 0.0, np.minimum(x.V, alt - x.V) / alt) * 0.7)
        x.pespontos(np.abs(x.V - alt / 2) - alt * 0.36, x.U, np.clip(np.asarray(cor) * 1.7, 0, 1))
        frente = 9.0 * (x.Y > -0.01)
        u = x.X - x_fivela * k
        for i in range(1, 5):
            x.joia(t.circulo(u - (0.024 + 0.016 * i) * k, x.V - alt / 2, 0.0022 * k) + frente, 0.002, t.COBRE)
        x.joia(np.abs(t.caixa(u, x.V - alt / 2, 0.021 * k, alt * 0.46, 0.004 * k)) - 0.0042 * k + frente, 0.004, fivela)
        x.joia(t.caixa(u - 0.004 * k, x.V - alt / 2, 0.019 * k, 0.0022 * k, 0.001) + frente, 0.003, fivela)
        return x
    g.extra["pintar"] = pintar
    return g


def bolsa(c: Camisa, col: float, z: float, meia_u: float, alto: float, fundo: float, ret: tuple, cor) -> Grade:
    """Bolsinha de couro presa no cinto: almofada com tampa pintada."""
    k = c.k
    l1, l0 = c.corpo.linha_em_z(z, col % c.n), c.corpo.linha_em_z(z - alto * k, col % c.n)
    passo = np.linalg.norm(c.corpo.em(c.corpo.P, l1, (col + 1) % c.n) - c.corpo.em(c.corpo.P, l1, col % c.n))
    v, u = np.linspace(0, 1, 9)[:, None], np.linspace(-1, 1, 9)[None]
    h = 0.012 * k + fundo * k * (1 - np.abs(u) ** 4) ** 0.5 * (np.clip(1 - np.abs(2 * v - 1) ** 5, 0, 1)) ** 0.5
    larg = meia_u * k / passo * (1.0 + 0.10 * np.sin(np.pi * v))
    g = c.sobre("bolsa", l0 + (l1 - l0) * v, col + u * larg, h, ret, borda=0.002)
    # Pendurada: anda com o quadril e a coxa, sem se deformar.
    meio = g.W[5, 4].copy()
    g.W[:] = meio
    g.fixo = True

    def pintar() -> Tela:
        x = couro(Tela(g), cor, 9)
        uu, vv = x.coluna / 4 - 1, x.linha / 8
        x.ambiente(rgb("7a6078"), forca=0.6)
        x.vezes(rgb("5a3a2c"), suave(0.80, 1.0, np.maximum(np.abs(uu), np.abs(2 * vv - 1))) * 0.8)
        beira = vv - (0.46 + 0.13 * uu ** 2)
        x.costura(beira, rgb("5a3a2c"), 0.9, 0.022)
        x.vezes(rgb("5a3a2c"), np.where(beira < 0, np.exp(-(beira / 0.09) ** 2), 0) * 0.6)
        x.pespontos(beira - 0.07, uu, np.clip(np.asarray(cor) * 1.8, 0, 1), 0.14, 0.010)
        x.joia(t.circulo(uu * 0.7, vv - 0.50, 0.075), 0.05, t.OURO, contorno=0.012)
        return x
    g.extra["pintar"] = pintar
    return g


def pintar_extras(c: Camisa) -> None:
    """Cinto, bolsa e o mais que se pinta sozinho, depois da sombra_ambiente()."""
    c.telas += [g.extra["pintar"]() for g in c.grades if "pintar" in g.extra and g.pintar]


# ----------------------------------------------------------------------------- camponês

def linho_com_colete(m: Manequim, op: dict):
    """Camisa de linho de camponês com colete de lã aberto, cinto e bolsinha."""
    linho, la = rgb(op.get("linho", "e8dfca")), rgb(op.get("colete", "8d6b4a"))
    k = m.altura / 1.738
    fem = m.sexo == "f"
    c = Camisa(m, m.z_virilha - (0.055 if not fem else -0.02) * k, folga=0.016, abre=(0.030, 0.034), onda=0.010, onda_manga=0.075,
               gola_raio=(0.076, 0.074), gola_z=(m.z_pescoco - 0.050 * k, m.z_pescoco + 0.004 * k),
               perfil=[(0, 0.070, 0.076), (0.35, 0.062, 0.066), (0.75, 0.062, 0.070), (0.92, 0.050, 0.054), (0.955, 0.040, 0.042),
                       (1, 0.046, 0.047)], x_fim=m.x_mao - 0.010 * k,
               desce=[(0, -0.010), (0.5, -0.006), (0.8, -0.012), (1, -0.002)], nl_manga=18)
    n = c.n
    # Colete aberto em V, com a barra em bico na frente.
    z_col = m.z_quadril - 0.035 * k
    colete = c.colete("colete", z_col, 0.0090, (0, 1004, 1400, 700), ate=1, abertura=lambda z: k * curva(
        z, [(m.z_cintura - 0.06, 0.012), (m.z_cintura + 0.03, 0.016), (m.z_peito, 0.034), (m.z_braco + 0.02, 0.078)]))
    meio = n // 2
    ang = np.linspace(0, 2 * np.pi, colete.nc)  # bico dos dois lados da frente
    perto = np.minimum(ang, 2 * np.pi - ang)
    bico = -0.045 * k * np.exp(-((perto - 0.16) / 0.20) ** 2) + 0.012 * k * np.exp(-((perto - 0.8) / 0.4) ** 2)
    colete.P[..., 2] += bico[None] * suave(m.z_cintura, z_col, colete.P[..., 2])
    colete.fracoes()
    cor_cinto = rgb(op.get("cinto", "5f4230"))
    cinto(c, m.z_cintura - 0.030 * k, 0.017, 0.0165 * k, (1404, 852, 640, 60), cor_cinto, x_fivela=0.0)
    bolsa(c, meio + 13.0, m.z_cintura - 0.040 * k, 0.040, 0.085, 0.024, (1404, 916, 240, 260), rgb("7d5a3c"))
    sombra_ambiente(m, c.grades, 0.14)

    ct, mt = c.pano(linho, 0.9)
    ct.tecido(0.022)
    mt.tecido(0.022)
    ct.vezes(rgb("d8cfc0"), suave(m.z_quadril, c.corpo.P[..., 2].min(), ct.Z) * 0.6)
    # Abertura da frente com cordão trançado.
    fenda = curva(ct.Z, [(m.z_peito + 0.005, 0.0), (m.z_peito + 0.02, 0.004), (m.z_braco + 0.02, 0.022)]) * k * (ct.Z > m.z_peito + 0.005)
    frente = 9.0 * (ct.Y > 0)
    alto = m.z_braco + 0.03 - m.z_peito
    q = (ct.Z - m.z_peito - 0.005) / (0.026 * k)
    ct.vezes(rgb("8f7a6e"), ct.dentro(np.abs(ct.X) - fenda + frente) * (fenda > 0) * 0.75)
    ct.costura(np.abs(ct.X) - fenda - 0.006 * k + frente, rgb("9a8c78"), 0.5)
    for s in (-1, 1):
        zig = np.abs(ct.X * s - ((q % 1) - 0.5) * 2 * (fenda + 0.004 * k)) + frente + 9.0 * (ct.Z < m.z_peito + 0.008) + 9.0 * (q > alto / (0.026 * k))
        ct.sombra_de(zig - 0.0014 * k, 0.003, 0.35)
        ct.por(rgb("a5825a"), ct.dentro(zig - 0.0015 * k))
    ct.costura(ct.Vf - 0.010 * k, forca=0.6)
    ct.costura(ct.V - 0.014 * k, forca=0.5)
    mt.costura(mt.Vf - 0.020 * k, forca=0.5)
    mt.vezes(FRIA, np.exp(-((mt.Vf - 0.022 * k) / 0.006) ** 2) * 0.5)
    mt.dobras(33, 40, (0.03, 0.07), (0.002, 0.005), 0.45, onde=suave(0.10 * k, 0.03 * k, mt.Vf))

    cl = c.tela(colete, la)
    cl.manchas(7, 0.30, 70, rgb("8d7a80"))
    cl.tecido(0.040, 0.0045)
    cl.dobras(13, 20, (0.08, 0.20), (0.004, 0.010), 0.22, tinta=rgb("7f6a72"))
    cl.ambiente(rgb("7f6a80"), forca=0.9)
    viva = rgb(op.get("viva", "5e4531"))
    d_cava = perto_de(cl, c.tr.anel)
    for d in (cl.V, cl.Vf, da_beira(cl), d_cava - 0.004 * k):
        cl.por(viva, cl.dentro(d - 0.0085 * k))
        cl.costura(d - 0.0085 * k, rgb("6d5a60"), 0.6)
        cl.pespontos(d - 0.0125 * k, cl.U + cl.V, rgb("c9a877"))
    costas = cl.Y > 0.0
    cl.costura(np.where(costas, cl.X, 9.0), rgb("6d5a60"), 0.7)
    cl.costura(np.where(costas, 9.0, np.abs(cl.X) - 0.085 * k), rgb("6d5a60"), 0.5)
    # Ilhoses e cordão que fecha embaixo.
    u = np.abs(cl.X)
    for i in range(4):
        z = m.z_cintura + (0.030 + 0.036 * i) * k
        d = np.hypot(da_beira(cl) - 0.014 * k, cl.Z - z) - 0.0034 * k + 9.0 * costas
        cl.joia(d, 0.003, t.COBRE)
    # Bolso com vista.
    bx, bz = u - 0.088 * k, cl.Z - (m.z_peito - 0.030 * k)
    d = t.caixa(bx, bz, 0.026 * k, 0.0075 * k, 0.002) + 9.0 * costas
    cl.sombra_de(d, 0.006, 0.5, rgb("6d5a60"))
    cl.por(la * 0.86, cl.dentro(d))
    cl.costura(d, rgb("6d5a60"), 0.7)
    pintar_extras(c)
    return c.pronto()


# ----------------------------------------------------------------------------- artesão

def avental(m: Manequim, op: dict):
    """Camisa de mangas arregaçadas com avental de couro até o joelho (ferreiro, artesão, taverneiro). `abre` = quanto o avental
    se afasta das pernas embaixo; com mais, cabe uma saia longa por baixo. `manchas` = cores de respingo (alquimista)."""
    k = m.altura / 1.738
    pano, cor = rgb(op.get("pano", "cfcabb")), rgb(op.get("couro", "8a5f3f"))
    c = Camisa(m, m.z_virilha - 0.020 * k, folga=0.014, abre=(0.020, 0.018), onda=0.006, onda_manga=0.06,
               gola_raio=(0.068, 0.066), x_fim=m.x_cotovelo + 0.045 * k, nl_manga=14,
               perfil=[(0, 0.070, 0.076), (0.4, 0.060, 0.064), (0.76, 0.055, 0.058), (0.80, 0.062, 0.066), (0.9, 0.064, 0.068),
                       (1, 0.060, 0.062)])
    n, meio = c.n, c.n // 2
    # O avental pende de um molde próprio, mais largo e mais comprido que a camisa.
    z_av = m.z_joelho + 0.035 * k
    ang = c.ang
    z_q = m.z_quadril
    quadril = m.contorno(z_q, float(c.centro(z_q)), ang) + 0.036 * k
    molde = Tronco(m, z_av, lambda z, a: 0.026 * k, nc=n, passo=0.05 * k, folga_ombro=0.020 * k, mangas=False,
                   forma=lambda z, a, r: r if z >= z_q else np.maximum(quadril + op.get("abre", 0.02) * k * (z_q - z) / (z_q - z_av), r - 0.01))
    g0 = Grade("molde", tubo(molde.P), ret=(0, 0, 8, 8))
    g0.W = alisar_pesos(pesos_da_saia(m, g0.P, m.pesos_perto(g0.P, sem=SEM_MAO + ("Arm",)), z_q + 0.02, z_q - 0.09), 4)
    l0, l1 = 0.0, float(g0.linha_em_z(m.z_peito + 0.045 * k, meio))
    ls = np.linspace(l0, l1, 22)
    zs = g0.em(g0.P, ls, np.full(22, float(meio)))[:, 2]
    largura = [(z_av, 15.5), (z_q, 18.5), (m.z_cintura, 18.0), (m.z_cintura + 0.07 * k, 11.5), (m.z_peito, 9.0), (m.z_peito + 0.05 * k, 8.0)]
    larg = curva(zs, largura)
    d = np.linspace(-1, 1, 21)[None]
    canto = 0.55 * suave(1.6, 0.0, ls)[:, None] * np.abs(d) ** 4  # cantos de baixo arredondados
    av = faixa_sobre(g0, "avental", ls[:, None] + canto, meio + d * larg[:, None], 0.003 * k, (0, 1004, 1000, 1040), borda=0.0006)
    av.fixo = True
    c.grades.append(av)
    costas = None
    if "abre" in op:
        # Afastado das pernas, o avental deixa a camisa passar, e o forro o fura no corpo largo: sai o pano que ele tapa, e o forro.
        c.tirar_do_tronco(lambda l, z: float(curva(z, largura)) - 2.5, m.z_cintura + 0.02 * k, dentro=True)
    else:
        costas = Grade("avental_dentro", av.P - av.normais() * 0.004 * k, ret=(1100, 1300, 200, 200), inverter=True)
        costas.W, costas.fixo = av.W.copy(), True
        c.grades.append(costas)
    # Alça do pescoço: sai de um canto do peito, passa atrás da nuca e volta.
    lt = float(c.linha(float(av.P[-1, 1, 2])))
    topo = c.corpo.nl - 1.0
    lado = float(larg[-1]) - 0.8
    ponta = lt - (1.6 if "abre" in op else 0.35)                  # no busto a camisa some antes: a alça entra atrás do peito
    volta = [(ponta, meio + lado), (lt + 1.2, meio + lado * 1.03), (topo - 1.6, meio + 9.5), (topo - 1.15, meio + 17), (topo - 1.0, meio + 28),
             (topo - 0.95, meio + 40), (topo - 1.0, meio + 52), (topo - 1.15, meio + 63), (topo - 1.6, meio + 70.5),
             (lt + 1.2, meio + 80 - lado * 1.03), (ponta, meio + 80 - lado)]
    alca = c.tira("alca", volta, 0.0105, 0.010, (1404, 852, 80, 1100), passos=48)
    alca.fixo = True
    cinto(c, m.z_cintura - 0.012 * k, 0.013, 0.024 * k, (1490, 852, 550, 50), rgb("6a4630"))
    sombra_ambiente(m, c.grades, 0.14)

    ct, mt = c.pano(pano, 1.0)
    ct.tecido(0.012)
    mt.tecido(0.012)
    ct.costura(np.abs(ct.X) - 0.013 * k + 9.0 * (ct.Y > 0), forca=0.5)
    ct.costura(ct.V - 0.012 * k, forca=0.5)
    mt.vezes(FRIA, np.exp(-((mt.Vf - 0.046 * k) / 0.006) ** 2) * 0.8)  # dobra da manga arregaçada
    mt.costura(mt.Vf - 0.018 * k, forca=0.5)
    ct.costura(ct.Vf - 0.012 * k, forca=0.7)
    ct.clarear(ct.dentro(ct.Vf - 0.012 * k) * 0.10)

    x = couro(c.tela(av, cor), cor, 5)
    x.dobras(41, 16, (0.10, 0.30), (0.005, 0.012), 0.26, tinta=rgb("7d5c4c"))
    x.dobras(42, 7, (0.10, 0.18), (0.004, 0.008), 0.30, vertical=False, tinta=rgb("7d5c4c"),
             onde=np.exp(-((x.Z - m.z_cintura) / 0.05) ** 2))
    x.ambiente(rgb("7a5a5a"), forca=0.6)
    beira = np.minimum(np.minimum(da_beira(x), x.V), x.Vf)
    x.vezes(rgb("6b4636"), suave(0.012 * k, 0.0, beira) * 0.75)
    x.costura(beira - 0.0125 * k, rgb("5f3f30"), 0.8)
    claro = np.clip(cor * 1.75, 0, 1)
    x.pespontos(beira - 0.0125 * k, x.U + x.V, claro)
    x.vezes(rgb("4f3a33"), suave(m.z_quadril, z_av, x.Z) * 0.25)  # fuligem
    s = np.random.default_rng(19)
    for i in range(5 * len(op.get("manchas", ()))):  # respingos do ofício, com a beira mais escura
        u, v, r = s.uniform(-0.15, 0.15) * k, z_av + s.uniform(0.04, 0.62) * k, s.uniform(0.006, 0.022) * k
        volta_r = np.arctan2(x.Z - v, x.X - u)
        d = np.hypot(x.X - u, x.Z - v) - r * (1 + 0.22 * np.sin(3 * volta_r + i) + 0.12 * np.sin(5 * volta_r + 2 * i))
        tinta = rgb(op["manchas"][i % len(op["manchas"])])
        x.vezes(tinta, x.dentro(d) * 0.55)
        x.vezes(tinta, np.exp(-(d / (0.0016 * k)) ** 2) * 0.55)
    # Bolso largo, com divisória e um cabo de ferramenta de cada lado.
    v0 = z_q - 0.075 * k
    dz = x.Z - v0
    for u0, cabo in ((-0.045, 0.030), (0.052, 0.022)):
        d = t.caixa(x.X - u0 * k, dz - 0.075 * k, 0.0070 * k, cabo * k, 0.004 * k)
        x.sombra_de(d, 0.007, 0.6, rgb("5f3f30"))
        x.joia(d, 0.005, t.COBRE if u0 < 0 else t.PRATA, sombra=0)
    b = t.caixa(x.X, dz, 0.088 * k, 0.062 * k, 0.014 * k)
    x.sombra_de(b, 0.010, 0.55, rgb("5f3f30"))
    x.por(x.cor * 0 + cor * 0.93, x.dentro(b) * 0.75)
    x.costura(b, rgb("5f3f30"), 0.9, 0.0011)
    x.pespontos(b + 0.006 * k, x.X + x.Z, claro)
    x.pespontos(np.where(b < 0, np.abs(x.X), 9.0) - 0.002 * k, x.Z, claro)
    x.vezes(rgb("6b4636"), np.where(b < 0, np.exp(-((dz - 0.062 * k) / 0.010) ** 2), 0) * 0.5)
    for u in (-1, 1):  # rebites
        x.joia(t.circulo(x.X - u * 0.080 * k, dz - 0.053 * k, 0.0045 * k), 0.003, t.COBRE)
        x.joia(np.hypot(da_beira(x) - 0.020 * k, x.Vf - 0.020 * k) - 0.0060 * k, 0.004, t.COBRE)
    if costas is not None:
        couro(c.tela(costas, cor * 0.55), cor * 0.55)
    al = couro(c.tela(alca, cor * 0.80), cor * 0.80, 6)
    meia = alca.U.max(1).mean()
    al.vezes(rgb("5f3f30"), suave(0.6, 1.0, np.abs(al.U) / meia) * 0.7)
    al.pespontos(np.abs(al.U) - meia * 0.62, al.V, claro)
    pintar_extras(c)
    return c.pronto()


# ----------------------------------------------------------------------------- arqueiro

def arqueiro(m: Manequim, op: dict):
    """Túnica verde de barra em pontas, colete de couro cruzado, bandoleira e braçais."""
    k = m.altura / 1.738
    pano, cor = rgb(op.get("pano", "7f8f5f")), rgb(op.get("couro", "7a5238"))
    pontas = 10

    def bico(a):
        return 0.028 * (np.abs(((a / (2 * np.pi)) * pontas) % 1 - 0.5) * 2) ** 1.0 * 2 - 0.028

    c = Camisa(m, m.z_virilha - 0.075 * k, folga=0.014, abre=(0.040, 0.044), onda=0.012, onda_manga=0.055, bico=bico,
               gola_raio=(0.066, 0.064), nl_manga=16,
               perfil=[(0, 0.070, 0.076), (0.4, 0.058, 0.062), (0.62, 0.054, 0.058), (0.72, 0.045, 0.048), (1, 0.038, 0.040)])
    n, meio = c.n, c.n // 2
    z_col = m.z_quadril - 0.050 * k
    col = c.colete("colete", z_col, 0.0085, (0, 1004, 1400, 640), ate=1, abertura=lambda z: k * curva(
        z, [(m.z_cintura - 0.06, 0.007), (m.z_peito - 0.02, 0.007), (m.z_peito + 0.05, 0.030), (m.z_braco + 0.03, 0.062)]))
    col.fixo = True
    ang = np.linspace(0, 2 * np.pi, col.nc)
    col.P[..., 2] += (0.020 * k * np.cos(ang * 6))[None] * suave(m.z_cintura, z_col, col.P[..., 2])
    col.fracoes()
    brac = c.bracal(m.x_cotovelo + 0.055 * k, m.x_mao - 0.022 * k, 0.0055 * k, (1404, 1180, 640, 300))
    # Bandoleira: do ombro direito ao quadril esquerdo, dando a volta pelas costas.
    lin = lambda z, co: float(c.corpo.linha_em_z(z, co % n))
    topo = c.corpo.nl - 1.0
    volta = [(topo - 2.2, meio - 13.5), (lin(m.z_peito + 0.03, meio - 9), meio - 9.5), (lin(m.z_peito - 0.07 * k, meio), meio),
             (lin(m.z_cintura + 0.02, meio + 12), meio + 12), (lin(m.z_cintura - 0.015 * k, meio + 21), meio + 21),
             (lin(m.z_cintura + 0.03, meio + 30), meio + 30), (lin(m.z_peito - 0.05 * k, meio + 40), meio + 40),
             (lin(m.z_peito + 0.05, meio + 51), meio + 51), (topo - 2.6, meio + 60), (topo - 1.9, meio + 64), (topo - 2.2, meio + 66.5)]
    ban = c.tira("bandoleira", volta, 0.017, 0.0135, (1650, 852, 60, 320), passos=64)
    ban.fixo = True
    cinto(c, m.z_cintura - 0.030 * k, 0.020, 0.0175 * k, (1720, 852, 324, 60), rgb("54382a"))
    bolsa(c, meio - 13.5, m.z_cintura - 0.045 * k, 0.036, 0.080, 0.024, (1404, 852, 240, 260), rgb("6d4a34"))
    gola = c.gola_em_pe(0.030, (0, 1660, 1400, 90), abre=0.9)
    sombra_ambiente(m, c.grades, 0.14)

    ct, mt = c.pano(pano, 1.0)
    ct.tecido(0.016)
    mt.tecido(0.016)
    galao = rgb(op.get("galao", "d3b878"))
    # A barra em pontas ganha um galão que acompanha o recorte.
    ct.por(galao, ct.dentro(np.abs(ct.V - 0.011 * k) - 0.0042 * k))
    ct.costura(np.abs(ct.V - 0.011 * k) - 0.0042 * k, forca=0.6)
    ct.costura(np.abs(ct.X) - 0.002 * k + 9.0 * (ct.Y > 0), forca=0.5)
    go = c.tela(gola, pano * 0.92)
    alto = gola.em(gola.extra["alt"], go.linha, go.coluna)
    go.ambiente(forca=0.6)
    go.vezes(FRIA, (go.linha > 3.2) * 0.6)
    go.por(galao, go.dentro(np.abs(alto - 0.86) * 0.030 * k - 0.0030 * k))

    x = couro(c.tela(col, cor), cor, 5)
    x.dobras(51, 14, (0.06, 0.16), (0.004, 0.009), 0.25, tinta=rgb("7d5c4c"))
    x.ambiente(rgb("7a5a62"), forca=0.75)
    escuro, claro = rgb("5f4033"), np.clip(cor * 1.8, 0, 1)
    cava = perto_de(x, c.tr.anel)
    for d in (x.V, x.Vf, da_beira(x), cava - 0.003 * k):
        x.vezes(escuro, suave(0.012 * k, 0.0, d) * 0.7)
        x.costura(d - 0.012 * k, escuro, 0.7)
        x.pespontos(d - 0.0145 * k, x.U + x.V, claro)
    frente = 9.0 * (x.Y > 0.0)
    for u in (0.052, 0.098):  # recortes do couro
        x.costura(np.abs(x.X) - (u + 0.10 * np.maximum(x.Z - m.z_cintura, 0)) * k, escuro, 0.5)
    # Cordão em X na frente.
    beira = da_beira(x)
    for i in range(7):
        z = m.z_cintura + (0.012 + 0.030 * i) * k
        x.joia(np.hypot(beira - 0.013 * k, x.Z - z) - 0.0036 * k + frente, 0.003, t.COBRE)
        if i < 6:
            for s in (0, 1):
                xx = np.abs(x.X)
                u = np.clip(xx / (0.020 * k), 0, 1)
                alvo = z + 0.030 * k * (0.5 + (0.5 * u if s else -0.5 * u))
                d = np.abs(x.Z - alvo) - 0.0017 * k + 9.0 * (xx > 0.021 * k) + frente
                x.por(rgb("d2b98f"), x.dentro(d))
    # Estampa em relevo: folha no peito esquerdo.
    folha = t.ramo((x.X - 0.074 * k), x.Z - (m.z_peito + 0.004 * k), 0.052 * k, 0.0060 * k) + frente
    x.joia(folha, 0.003, t.COBRE, sombra=0.5)

    b = couro(c.tela(brac[0], cor * 0.92), cor * 0.92, 8)
    b.ambiente(rgb("7a5a62"), forca=0.5)
    fim = np.minimum(b.V, b.Vf)
    b.vezes(escuro, suave(0.010 * k, 0.0, fim) * 0.8)
    b.pespontos(fim - 0.010 * k, b.U, claro)
    volta_b = b.coluna / (brac[0].nc - 1)
    for v in (0.030, 0.070, 0.110):
        x_f = np.abs(b.V - v * k) - 0.0060 * k
        b.sombra_de(x_f, 0.004, 0.5, escuro)
        b.por(cor * 0.62, b.dentro(x_f))
        fiv = np.abs(t.caixa((volta_b - 0.80) * 0.28 * k, b.V - v * k, 0.008 * k, 0.0085 * k, 0.002)) - 0.0020 * k
        b.joia(fiv, 0.002, t.OURO)
    w = couro(c.tela(ban, rgb("5a3d2c")), rgb("5a3d2c"), 10)
    meia = ban.U.max(1).mean()
    w.vezes(rgb("4a3024"), suave(0.6, 1.0, np.abs(w.U) / meia) * 0.7)
    w.pespontos(np.abs(w.U) - meia * 0.66, w.V, claro)
    w.joia(np.abs(t.caixa(w.U, w.V - 0.215 * k, meia * 0.92, 0.014 * k, 0.003)) - 0.0034 * k, 0.003, t.OURO)
    pintar_extras(c)
    return c.pronto()
