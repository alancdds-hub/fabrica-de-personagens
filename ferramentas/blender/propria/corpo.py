"""O corpo: manequim liso de adulto, só por contas (numpy), sem Blender e sem abrir arquivo nenhum.

Duas metades do trabalho:
  1. a FORMA é uma conta: tronco, pernas e braços são tubos de tabela (medidas_corpo.py) que se fundem com suavidade;
     `Corpo.campo(p)` diz a que distância da pele o ponto está;
  2. a MALHA é uma só, montada com linhas e colunas fixas (as mesmas na mulher e no homem) e assentada na forma.
A roupa sai das mesmas grades (roupa.py), e as formas (formas_corpo.py) empurram as duas com a mesma conta.

Centímetros, a partir do chão; x = esquerda da pessoa, y = frente, z = cima.
"""
from __future__ import annotations

import numpy as np

from medidas_corpo import FEMININO as REF  # as linhas da malha estão escritas nas medidas da mulher
from superficie import curva, normalizar, suave

PI = np.pi
N = 32                       # colunas do tronco: 0 = frente, 8 = lado esquerdo, 16 = costas, 24 = lado direito
NB, NP = 16, 20              # voltas do braço e da perna
FURO = (5, 9, 6, 10)         # linhas e colunas do tronco onde nasce o braço
# Linhas do tronco: z na frente | no lado | atrás
LINHAS = [(134.1, 134.2, 134.1), (133.6, 133.7, 133.7), (131.8, 133.4, 133.2), (129.4, 133.1, 131.7), (127.0, 132.7, 130.0), (124.7, 131.0, 128.0),
          (123.2, 128.8, 126.0), (121.6, 126.7, 124.0), (120.1, 124.7, 121.9), (118.8, 122.8, 120.1), (117.4, 120.8, 118.3), (116.0, 118.8, 116.5),
          (114.4, 116.6, 114.7), (112.6, 114.3, 112.7), (110.4, 111.8, 110.6), (107.7, 109.1, 108.4), (105.1, 106.2, 105.9), (102.1, 103.3, 103.3),
          (99.3, 100.3, 100.5), (96.6, 97.6, 97.9), (94.0, 94.9, 95.2),
          (91.5, 92.3, 92.5), (89.0, 89.7, 89.8), (86.3, 87.0, 86.9), (83.6, 84.3, 83.8)]
X_OMBRO = {3: 5.9, 4: 8.1, 5: 10.4}          # em cima do ombro, o lugar da linha é dito pelo x
BRACO_X = [12.4, 13.5, 14.9, 16.6, 18.8, 21.6, 25.0, 28.4, 31.2, 33.7, 35.7, 37.7, 40.4, 44.2, 48.4, 52.0, 55.4, 58.2]
PERNA_Z = [(81.4, 78.4), (77.8, 75.6), (73.8, 72.6), (69.4, 69.0), (64.9, 64.9), (60.4, 60.4), (56.2, 56.2), (52.8, 52.8), (50.4, 50.4), (48.2, 48.2), (45.8, 45.8),
           (42.6, 42.6), (39.0, 39.0), (35.0, 35.0), (30.6, 30.6), (26.0, 26.0), (21.4, 21.4), (16.8, 16.8), (12.8, 12.8), (10.2, 10.2)]
# Lugar de cada região na textura (u0, v0, u1, v1): uma perna e um braço de cada lado, cada um com o seu
UV = dict(tronco=(.01, .56, .55, .99), perna_e=(.01, .01, .27, .54), perna_d=(.29, .01, .55, .54), braco_e=(.57, .56, .77, .99), braco_d=(.79, .56, .99, .99),
          mao_e=(.57, .29, .77, .54), mao_d=(.79, .29, .99, .54))
DEDOS = ("Index", "Middle", "Ring", "Little")
LADO = {1: "Left", -1: "Right"}


def tubo(d1, d2, a1, a0, b1, b0, n=2.0):
    """Distância (radial) à pele de um tubo de meias-larguras a1/a0 (d1 positivo/negativo) e b1/b0."""
    r = np.maximum(np.hypot(d1, d2), 1e-6)
    a, b = np.where(d1 > 0, a1, a0), np.where(d2 > 0, b1, b0)
    return r - 1 / np.maximum((np.abs(d1) / r / a) ** n + (np.abs(d2) / r / b) ** n, 1e-9) ** (1 / n)


def fundir(a, b, k):
    """Junta duas formas com uma emenda redonda de `k` cm."""
    h = np.clip(.5 + .5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


class Costura:
    """Junta voltas de pontos em triângulos, com UV por canto e o nome da região."""

    def __init__(self):
        self.v, self.solto = [], []             # pontos, e quanto cada um pode andar ao espalhar a malha
        self.tri, self.uvt, self.parte = [], [], []        # triângulo, UV por canto, região
        self.remendo, self.n_remendo = [], 0               # de que pedaço costurado é cada triângulo
        self.mapas = []                                    # onde cada grade foi parar na textura (a pintura usa)

    def _novo(self, p, solto=0.0):
        self.v.append(np.array(p, float))
        self.solto.append(solto)
        return len(self.v) - 1

    def _por(self, tri, uv, parte):
        self.remendo.append(self.n_remendo)
        self.tri.append(tri)
        self.uvt.append(uv)
        self.parte.append(parte)

    def _quad(self, q, uv, parte):
        a, b, c, d = q
        v = self.v
        if len({*q}) < 4:
            return
        if np.linalg.norm(v[a] - v[c]) <= np.linalg.norm(v[b] - v[d]) + 1e-6:
            cortes = ((0, 1, 2), (0, 2, 3))
        else:
            cortes = ((0, 1, 3), (1, 2, 3))
        for t in cortes:
            self._por([q[i] for i in t], [uv[i] for i in t], parte)

    @staticmethod
    def _no(ret, u, w):
        return (ret[0] + (ret[2] - ret[0]) * u, ret[1] + (ret[3] - ret[1]) * w)

    def _grade(self, g, parte, ret, corte, furo=None, fecha=True, nome=""):
        """Costura as linhas de uma grade; `corte` = coluna onde a textura abre. `fecha`: a última coluna encontra a primeira."""
        self.n_remendo += 1
        v, n = self.v, g.shape[1]
        d = [0.0]
        for r in range(1, len(g)):
            d.append(d[-1] + np.mean([np.linalg.norm(v[g[r, c]] - v[g[r - 1, c]]) for c in range(n) if g[r, c] >= 0 and g[r - 1, c] >= 0]))
        m = n if fecha else n - 1
        self.mapas.append(dict(nome=nome or parte, ret=ret, corte=corte, n_col=n, m=m, d=np.array(d), g=np.array(g)))
        d = np.array(d) / d[-1]
        for r in range(len(g) - 1):
            for c in range(m):
                q = (g[r, c], g[r, (c + 1) % n], g[r + 1, (c + 1) % n], g[r + 1, c])
                if min(q) < 0 or (furo and furo(r, c)):
                    continue
                u = ((c - corte) % m) / m
                self._quad(q, [self._no(ret, u, 1 - d[r]), self._no(ret, u + 1 / m, 1 - d[r]), self._no(ret, u + 1 / m, 1 - d[r + 1]), self._no(ret, u, 1 - d[r + 1])], parte)

    def _ziper(self, a, b, ta, tb, w0, w1, parte, ret):
        """Costura duas voltas com números diferentes de pontos, pelo ângulo (0 a 1)."""
        self.n_remendo += 1
        ta, tb = [*ta, ta[0] + 1], [*tb, tb[0] + 1]
        a, b = [*a, a[0]], [*b, b[0]]
        i = j = 0
        while i < len(a) - 1 or j < len(b) - 1:
            if j == len(b) - 1 or (i < len(a) - 1 and ta[i + 1] <= tb[j + 1]):
                tri, ts, ws, i = (a[i], a[i + 1], b[j]), (ta[i], ta[i + 1], tb[j]), (w0, w0, w1), i + 1
            else:
                tri, ts, ws, j = (a[i], b[j + 1], b[j]), (ta[i], tb[j + 1], tb[j]), (w0, w1, w1), j + 1
            if any(np.linalg.norm(self.v[tri[x]] - self.v[tri[y]]) < 1e-4 for x, y in ((0, 1), (1, 2), (0, 2))):
                continue                                   # a volta do rosto repete um ponto na abertura da textura
            us = [(t + .5) % 1.0 for t in ts]
            if max(us) - min(us) > .5:
                us = [q + 1 if q < .5 else q for q in us]
            self._por(tri, [self._no(ret, min(q, 1.0), w) for q, w in zip(us, ws)], parte)


class Corpo(Costura):
    def __init__(self, medidas: dict, anel: dict):
        """`anel`: a beira do pescoço do rosto, {"v": pontos em volta (cm, no corpo), "n": normais}, a partir da frente."""
        super().__init__()
        self.m, self.anel = medidas, anel
        self.t = {k: np.array(sorted(medidas[k]), float) for k in ("tronco", "perna", "braco")}
        self._grades()

    def leva_z(self, z):
        return np.interp(z, REF["marcos"][::-1], self.m["marcos"][::-1])

    def leva_x(self, x):
        return np.interp(x, REF["marcos_x"], self.m["marcos_x"])

    # ------------------------------------------------------------ a forma
    def tabela(self, nome, u):
        t = self.t[nome]
        return [curva(u, np.stack([t[:, 0], t[:, i]], 1)) for i in range(1, t.shape[1])]

    def f_tronco(self, p):
        z = p[..., 2]
        w, ys, yf, yb, n = self.tabela("tronco", z)
        return tubo(p[..., 1] - ys, p[..., 0], yf - ys, ys - yb, w, w, n) + np.maximum(self.t["tronco"][0, 0] - z, 0) * 1.5

    def f_perna(self, p):
        """As duas pernas; por dentro, elas se encostam e não se fundem."""
        z = p[..., 2]
        a, b, yf, yb = self.tabela("perna", z)
        cx, cy = (a + b) / 2, (yf + yb) / 2
        f = np.minimum(*[tubo(p[..., 1] - cy, s * p[..., 0] - cx, yf - cy, cy - yb, b - cx, cx - a, 2.15) for s in (1, -1)])
        return f + np.maximum(z - self.t["perna"][-1, 0], 0) * 1.2

    def f_braco(self, p):
        x = np.abs(p[..., 0])
        c, b, yf, yb = self.tabela("braco", x)
        cz, cy = (c + b) / 2, (yf + yb) / 2
        return tubo(p[..., 1] - cy, p[..., 2] - cz, yf - cy, cy - yb, c - cz, cz - b) + np.maximum(self.t["braco"][0, 0] - x, 0) * 1.2

    def f_volume(self, p, nome):
        c, r = self.m["volumes"][nome]
        q = np.stack([np.abs(p[..., 0]), p[..., 1], p[..., 2]], -1) - np.array(c)
        d = np.maximum(np.linalg.norm(q, axis=-1), 1e-6)
        return d * (1 - 1 / np.maximum(np.linalg.norm(q / np.array(r), axis=-1), 1e-6))

    def campo(self, p):
        f = self.f_tronco(p)
        for nome, k in (("busto", 2.2), ("peito", 2.6), ("gluteo", 2.6)):
            if nome in self.m["volumes"]:
                f = fundir(f, self.f_volume(p, nome), k)
        return fundir(fundir(f, self.f_perna(p), 2.4), self.f_braco(p), 3.2)

    def rumo(self, p, h=.05):
        return np.stack([self.campo(p + e) - self.campo(p - e) for e in np.eye(3) * h], -1) / (2 * h)

    def assentar(self, p, vezes=8, folga=0.0):
        """Leva os pontos para a pele, ou para `folga` cm acima dela (é assim que a roupa nasce)."""
        for _ in range(vezes):
            g = self.rumo(p)
            p = p - (np.clip(self.campo(p) - folga, -2, 2) / np.maximum((g ** 2).sum(-1), .3))[..., None] * g
        return p

    # ------------------------------------------------------------ as grades, montadas uma vez
    def _grades(self):
        self.i_anel = np.array([self._novo(p) for p in self.anel["v"]])
        ang = 2 * PI * np.arange(N) / N
        T = -np.ones((len(LINHAS), N), int)
        for r, linha in enumerate(LINHAS):
            zf, zs, zb = self.leva_z(np.array(linha))
            for c in range(N):
                if FURO[0] < r < FURO[1] and (FURO[2] < c < FURO[3] or FURO[2] < N - c < FURO[3]):
                    continue
                co, si = np.cos(ang[c]), np.sin(ang[c])
                z = zs + ((zf if co > 0 else zb) - zs) * abs(co) ** 1.35
                w, ys, yf, yb, _ = self.tabela("tronco", z)
                if r in X_OMBRO:
                    w = max(w, self.leva_x(X_OMBRO[r]))
                # os pontos descem de fora para a pele: partindo de dentro, eles se abririam em leque no busto
                longe = 7.0 * co * abs(co) if 5 <= r <= 22 else 0.0
                T[r, c] = self._novo([w * si, ys + (yf - ys if co > 0 else ys - yb) * co + longe, z], .5 if r > 0 else .2)
        self.T = T
        # braços: a volta 0 é a beira do furo, do canto de cima da frente, por cima, para trás
        r0, r1, c0, c1 = FURO
        volta = [(r0, c) for c in range(c0, c1)] + [(r, c1) for r in range(r0, r1)] + [(r1, c) for c in range(c1, c0, -1)] + [(r, c0) for r in range(r1, r0, -1)]
        self.B = {}
        for s in (1, -1):
            linhas = [[T[r, c if s == 1 else N - c] for r, c in volta]]
            for i, x in enumerate(BRACO_X):
                x = float(self.leva_x(x))
                ci, ba, yf, yb = self.tabela("braco", x)
                linhas.append([self._novo([s * x, (yf + yb) / 2 - np.sin(t) * (yf - yb) / 2, (ci + ba) / 2 + np.cos(t) * (ci - ba) / 2], (.5, .45, .4, .3, .15)[i] if i < 5 else 0)
                               for t in -PI / 4 + 2 * PI * np.arange(NB) / NB])
            self.B[s] = np.array(linhas)
        # virilha (três pontos divididos pelas duas pernas) e pernas
        u = len(LINHAS) - 1
        meio = [self._novo([0, y, float(self.leva_z(z))], .4) for y, z in ((-3.6, 81.0), (0.0, 80.0), (3.6, 81.0))]
        a = PI / 2 + (np.arange(NP) - 8) * 2 * PI / NP
        self.P = {}
        for s in (1, -1):
            linhas = [[T[u, (s * c) % N] for c in range(17)] + meio]
            for i, (zo, zi) in enumerate(PERNA_Z):
                zo, zi = float(self.leva_z(zo)), float(self.leva_z(zi))
                z = zi + (zo - zi) * (.5 + .5 * np.sin(a))
                den, fo, yf, yb = self.tabela("perna", z)
                x, y = (den + fo) / 2 + np.sin(a) * (fo - den) / 2, (yf + yb) / 2 + np.cos(a) * (yf - yb) / 2
                linhas.append([self._novo([s * x[k], y[k], z[k]], (.5, .4, .2)[i] if i < 3 else 0) for k in range(NP)])
            self.P[s] = np.array(linhas)
        self._assentar_malha()
        self._pes()
        self._maos()
        self.v = np.array(self.v)
        self._faces()

    def _assentar_malha(self):
        """Põe as linhas na forma e espalha os pontos por igual perto do ombro e da virilha."""
        v = np.array(self.v)
        solto = np.array(self.solto)
        viz = [set() for _ in v]
        for g in [self.T, *self.B.values(), *self.P.values()]:
            for r in range(g.shape[0]):
                for c in range(g.shape[1]):
                    for rr, cc in ((r, (c + 1) % g.shape[1]), (r + 1, c)):
                        if g[r, c] >= 0 and rr < g.shape[0] and g[rr, cc] >= 0:
                            viz[g[r, c]].add(g[rr, cc])
                            viz[g[rr, cc]].add(g[r, c])
        viz = [sorted(k) for k in viz]
        f = np.arange(len(self.i_anel), len(v))
        v[f] = self.assentar(v[f], 12)
        anda = np.array([i for i in f if solto[i] > 0 and len(viz[i]) >= 3])
        for _ in range(40):
            media = np.array([v[viz[i]].mean(0) for i in anda])
            v[anda] += (media - v[anda]) * solto[anda][:, None] * .5
            v[f] = self.assentar(v[f], 2)
        self.v, self.solto = list(v), list(solto)

    def _pes(self):
        """O pé continua a perna: a volta do tornozelo se alonga para a frente até virar sola."""
        t = np.array(self.m["pe"], float)
        a = PI / 2 + (np.arange(NP) - 8) * 2 * PI / NP
        co, si = np.cos(a), np.sin(a)
        self.n_perna = len(PERNA_Z) + 1             # desta volta para baixo é pé
        for s in (1, -1):
            linhas = [self.P[s]]
            for zf, yf, zb, yb, den, fo in t:
                cx, cy = (den + fo) / 2, yb + (yf - yb) * .55
                y = cy + np.where(co > 0, yf - cy, cy - yb) * np.sign(co) * np.abs(co) ** .92
                q = (y - t[-2, 3]) / (t[-2, 1] - t[-2, 3])            # 0 no calcanhar, 1 na ponta
                larg = curva(q, [(0, .80), (.25, .74), (.45, .82), (.68, 1.0), (.85, .95), (1.0, .80)])
                k = suave(t[0, 0], t[4, 0], (zf + zb) / 2)
                x = cx + np.sign(si) * np.abs(si) ** .9 * (fo - den) / 2 * (1 + (larg - 1) * k) - .55 * suave(.72, 1.0, q) * k
                z = zb + (zf - zb) * suave(yb, yf, y)
                linhas.append([[self._novo([s * x[i], y[i], z[i]]) for i in range(NP)]])
            self.P[s] = np.concatenate([np.array(q) for q in linhas])

    def _maos(self):
        h = self.m["mao"]
        x0 = self.m["juntas"]["punho"][0]
        cy, cz = self.m["meio_da_mao"]
        self.M, self.D, self.Z, self.juntas_da_mao = {}, {}, {}, {}
        W, H = h["largo"] / 2, h["grosso"] / 2
        # volta de 20: 9 em cima (do indicador ao mínimo), lado do mínimo, 9 embaixo, lado do indicador
        lat = np.concatenate([np.linspace(1, -1, 9), [-1.0], np.linspace(-1, 1, 9), [1.0]])
        alt = np.concatenate([np.ones(9), [0], -np.ones(9), [0]])
        # palma: onde | largura | grossura | quanto anda para o polegar
        palma = [(.05, .61, 1.17, .02), (.27, .84, 1.09, .10), (.50, .97, 1.06, .08), (.74, 1.0, .98, .02), (1.0, 1.0, .86, 0)]
        for s in (1, -1):
            linhas = []
            for u, w, g, desl in palma:
                arco = 1 - np.abs(lat) ** 3.2 * .42 * (1.35 - .55 * u)
                y = lat * W * w * np.where(alt == 0, 1.045, .985 - .05 * (1 - u))
                fim = np.interp(lat * W, [d[0] for d in h["dedos"]][::-1], [d[1] for d in h["dedos"]][::-1]) / h["palma"]
                x = h["palma"] * u * (1 + (fim - 1) * float(suave(.6, 1, u)))
                z = alt * H * g * arco + .10 * H * (1 - lat ** 2) * (alt < 0) * float(suave(.2, .6, u))
                linhas.append([self._novo([s * (x0 + x[i]), cy + y[i] + desl * W, cz + z[i]]) for i in range(20)])
            self.M[s] = np.array(linhas)
            # dedos: a volta 0 é um pedaço da beira da palma mais o ponto do vão, dividido com o vizinho
            K = self.M[s][-1]
            vao = [self._novo((self.v[K[2 * k + 2]] + self.v[K[16 - 2 * k]]) / 2 + [-s * .10, 0, 0]) for k in range(3)]
            lados = [K[19]] + vao + [K[9]]
            self.D[s], juntas = [], {}
            for k, (yd, xd, comp, abre) in enumerate(h["dedos"]):
                anel0 = [K[2 * k], K[2 * k + 1], K[2 * k + 2], lados[k + 1], K[16 - 2 * k], K[17 - 2 * k], K[18 - 2 * k], lados[k]]
                g = np.radians(abre)
                rumo, lado = np.array([np.cos(g) * s, np.sin(g), 0]), np.array([-np.sin(g) * s, np.cos(g), 0])
                o = np.array([s * (x0 + xd), cy + yd, cz])
                f, fp = [h[q] * (1.0, 1.03, 1.0, .88)[k] for q in ("raio", "ponta")]
                j1, j2 = .47, .755
                aneis = [anel0]
                for u, e in ((.09, 1.02), (j1 - .055, .99), (j1, 1.03), (j1 + .055, .97), (j2 - .045, .95), (j2, .98), (j2 + .045, .93), (.89, .90), (.965, .68), (1.0, .30)):
                    r = (f + (fp - f) * u) * e
                    c = o + rumo * comp * u
                    aneis.append([self._novo(c + lado * np.cos(q) * r * 1.02 + np.array([0, 0, 1]) * np.sin(q) * r * (.96 if np.sin(q) > 0 else 1.0))
                                  for q in np.radians([45, 90, 135, 180, 225, 270, 315, 0])])      # 0 = lado do indicador, 90 = cima
                self.D[s].append(np.array(aneis))
                juntas[DEDOS[k]] = [o + rumo * comp * u for u in (0, j1, j2, 1)]
            # polegar: nasce do furo do lado do indicador
            t = h["polegar"]
            R = self.M[s]
            rumo, lado = normalizar(np.array([.816 * s, .577, 0.0])), np.array([-.577 * s, .816, 0])
            o = np.array([s * x0, cy, cz]) + np.array(t["base"]) * [s, 1, 1]
            L = np.cumsum((0,) + t["ossos"])
            juntas["Thumb"] = [o + rumo * d for d in L]
            ra, rb, rc = t["raio"]
            volta = lambda d, r: [o + rumo * d - lado * np.cos(q) * r + np.array([0, 0, 1]) * np.sin(q) * r * .94 for q in np.radians([135, 90, 45, 0, 315, 270, 225, 180])]
            aneis = [[R[1][0], R[2][0], R[3][0], R[3][19], R[3][18], R[2][18], R[1][18], R[1][19]]]
            # entre a palma e o polegar, uma volta de passagem: sem ela a dobra da base fica funda e a linha do contorno a tapa
            aneis.append([self._novo(self.v[i] * .5 + q * .5) for i, q in zip(aneis[0], volta(L[1] * .50, ra * 1.12))])
            for d, r in ((L[1] * .72, ra * 1.02), (L[1] - .30, ra * .95), (L[1], rb * 1.10), (L[1] + .35, rb * 1.02), (L[1] + t["ossos"][1] * .55, rb * .93), (L[2] - .30, rb * .95),
                         (L[2], rb * .97), (L[2] + .32, rb * .90), (L[2] + t["ossos"][2] * .55, rb * .90), (L[3] - .22, rc * .98), (L[3], rc * .45)):
                aneis.append([self._novo(q) for q in volta(d, r)])           # 0 = lado dos dedos, 90 = cima
            self.Z[s] = np.array(aneis)
            self.juntas_da_mao[s] = juntas

    # ------------------------------------------------------------ triângulos
    def _faces(self):
        v, T = self.v, self.T
        x0, y0, x1, y1 = UV["tronco"]
        self._grade(T, "tronco", (x0, y0, x1, y0 + (y1 - y0) * .985), 16,
                    lambda r, c: FURO[0] <= r < FURO[1] and (FURO[2] <= c < FURO[3] or FURO[2] <= N - 1 - c < FURO[3]))
        volta = lambda i: (np.arctan2(v[i][:, 0], v[i][:, 1] + .6) / (2 * PI)) % 1.0
        ta, tb = volta(self.i_anel), volta(T[0])
        ta[0] = tb[0] = 0.0
        self._ziper(self.i_anel, T[0], ta, tb, 1.0, .985, "tronco", UV["tronco"])
        for s, l in ((1, "e"), (-1, "d")):
            self._grade(self.B[s], "braco_" + l, UV["braco_" + l], 10)
            self._grade(self.P[s], "perna_" + l, UV["perna_" + l], 18)
            # sola: pares espelhados em volta da ponta (coluna 3) e do calcanhar (13)
            base, ret = self.P[s][-1], UV["perna_" + l]
            self.n_remendo += 1
            plano = lambda i: self._no(ret, .5 + (v[i][0] * s - self.m["juntas"]["tornozelo"][0]) * .02, .012 + .0004 * v[i][1])
            for k in range(10):
                q = (base[(3 + k) % NP], base[(3 + k + 1) % NP], base[(3 - k - 1) % NP], base[(3 - k) % NP])
                unicos = list(dict.fromkeys(q))
                if len(unicos) == 4:
                    self._quad(q, [plano(i) for i in q], "perna_" + l)
                elif len(unicos) == 3:
                    self._por(unicos, [plano(i) for i in unicos], "perna_" + l)
            self._faces_da_mao(s, "mao_" + l)
        self.tri, self.uvt, self.parte = np.array(self.tri), np.array(self.uvt), np.array(self.parte)
        self._virar_para_fora()

    def _faces_da_mao(self, s, parte):
        r, v = UV[parte], self.v
        sub = lambda a, b, c, d: (*self._no(r, a, b), *self._no(r, c, d))
        cy, cz = self.m["meio_da_mao"]
        ang = lambda i: (np.arctan2(cy - v[i][:, 1], v[i][:, 2] - cz) / (2 * PI)) % 1.0
        # punho: 16 pontos do braço com 20 da palma
        a, b = self.B[s][-1], self.M[s][0]
        ta, tb = ang(a), ang(b)
        ia, ib = -np.argmin(ta), -np.argmin(tb)
        palma = sub(0, 0, .60, .46)
        self._ziper(np.roll(a, ia), np.roll(b, ib), np.roll(ta, ia), np.roll(tb, ib), 1.0, .90, parte, palma)
        self._grade(self.M[s], parte, (palma[0], palma[1], palma[2], palma[1] + (palma[3] - palma[1]) * .90), 14, lambda q, c: q in (1, 2) and c in (18, 19))
        for g, ret in [*[(d, sub(.02 + k * .20, .50, .18 + k * .20, .99)) for k, d in enumerate(self.D[s])], (self.Z[s], sub(.82, .50, .99, .99))]:
            self._grade(g, parte, ret, 5)
            self.n_remendo += 1
            e, q = g[-1], lambda u: self._no(ret, u, 0)       # a ponta fecha com três quadrados
            for i, u in (((0, 1, 2, 3), (.3, .4, .5, .6)), ((0, 3, 4, 7), (.3, .6, .6, .3)), ((7, 4, 5, 6), (.3, .6, .5, .4))):
                self._quad([e[k] for k in i], [q(k) for k in u], parte)

    def _virar_para_fora(self):
        """Cada pedaço costurado olha para fora, decidido pelo conjunto: pela forma, e na mão e no pé pelo eixo do osso."""
        v, t = self.v, self.tri
        c = v[t].mean(1)
        n = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
        fora = self.rumo(c)
        eixo = {}
        for s in (1, -1):
            for g in (self.M[s], *self.D[s], self.Z[s]):
                for r in range(len(g) - 1, 0, -1):               # a ponta do dedo olha a partir da volta anterior
                    eixo.update({int(i): v[g[max(r - (r == len(g) - 1) * 2, 0)]].mean(0) for i in g[r]})
                eixo.update({int(i): v[g[0]].mean(0) for i in g[0] if int(i) not in eixo})
        remendo = np.array(self.remendo)
        for i, p in enumerate(self.parte):
            s = 1 if p.endswith("e") else -1
            if p.startswith("mao"):
                fora[i] = c[i] - np.mean([eixo[int(j)] for j in t[i] if int(j) in eixo], 0)
            elif c[i][2] < self.m["juntas"]["tornozelo"][2]:
                fora[i] = c[i] - np.array([s * (self.m["juntas"]["tornozelo"][0]), np.clip(c[i][1], -1, 11), 2.2])
        voto = np.zeros(remendo.max() + 1)
        np.add.at(voto, remendo, (n * fora).sum(1))
        vira = voto[remendo] < 0
        self.tri[vira] = self.tri[vira][:, ::-1]
        self.uvt[vira] = self.uvt[vira][:, ::-1]

    def normais(self, v=None, calma=1):
        n = normais_da_malha(self.v if v is None else v, self.tri, calma, {"i": self.i_anel, "n": self.anel["n"]})
        return n


def normais_da_malha(v, t, calma=1, presas=None):
    """Normais pela área, um pouco alisadas. `presas`: na beira do pescoço valem as do rosto, para não haver degrau de luz."""
    fn = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    n = np.zeros_like(v)
    for q in range(3):
        np.add.at(n, t[:, q], fn)
    n = normalizar(n)
    for _ in range(calma + 1):
        if presas:
            n[presas["i"]] = presas["n"]
        if _ == calma:
            break
        m = np.zeros_like(n)
        for a, b in ((0, 1), (1, 2), (2, 0)):
            np.add.at(m, t[:, a], n[t[:, b]])
            np.add.at(m, t[:, b], n[t[:, a]])
        n = normalizar(n + normalizar(m) * .6)
    return n
