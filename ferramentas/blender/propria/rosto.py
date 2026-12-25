"""O rosto: pele com furos de olho e boca, olhos, cílios, sobrancelhas, dentes, língua e orelhas (só contas, sem Blender).

A malha é montada UMA vez, no rosto neutro. Traço e expressão só movem os mesmos pontos: `Rosto.montar(tracos, expressao)`
devolve sempre a mesma lista de pontos e triângulos, e a forma é a diferença entre duas montagens.
O contorno do olho e da boca é uma conta; a pele em volta segue o contorno e se acalma longe dele.
"""
from __future__ import annotations

import copy

import numpy as np

import medidas
from superficie import EZ, PI, W, YF, ZF, ZS, achar, casca, curva, dentro, linha, normal_da_casca, normalizar, sino, suave

PELE, DETALHE, IRIS, SOBRANCELHA = range(4)
MATERIAIS = ("Propria_Rosto_PELE", "Propria_Rosto_DETALHE", "Propria_Olhos_IRIS", "Propria_Rosto_SOBRANCELHA")
N_OLHO, N_BOCA = 36, 9          # pontos do contorno do olho (volta inteira) e de meia boca (um lábio)
RAIO_DO_OLHO = 4.0              # o osso do olho fica a esta distância atrás da íris
# Olhar: até onde o osso pode girar sem a íris sair do branco (graus, lados e cima/baixo). Vai para a base na BP1.3.
LIMITE_DO_OLHAR = (17.0, 11.0)
# Quadradinhos de cor do desenho DETALHE (pintura.py): nome -> (u0, v0, u1, v1)
CELULAS = {n: (i % 4 / 4, i // 4 / 4, i % 4 / 4 + .25, i // 4 / 4 + .25) for i, n in enumerate(
    ("branco", "dente", "lingua", "boca", "cilio", "cilio_baixo", "vinco", "linha_boca", "brilho", "labio", "narina"))}
TOPO = [(0, .02), (.06, .30), (.18, .66), (.36, .93), (.54, 1.0), (.72, .90), (.87, .58), (.96, .24), (1, .05)]
BASE = [(0, -.02), (.08, .22), (.25, .66), (.50, .97), (.68, .98), (.86, .62), (.96, .22), (1, -.05)]
CONTORNO_ORELHA = np.array([(.00, .12), (.06, .30), (.26, .45), (.54, .50), (.82, .43), (.98, .25), (.98, .04), (.86, -.14), (.68, -.29),
                            (.52, -.43), (.30, -.50), (.12, -.44), (.03, -.28), (.00, -.08)])


def com_tracos(base: dict, valores: dict | None) -> dict:
    p = copy.deepcopy(base)
    p["aneis"] = np.array(p["aneis"], float)
    p["torto"] = 0.0
    for nome, v in (valores or {}).items():
        t = medidas.TRACOS[nome]
        for chave, col in (("w", W), ("zf", ZF), ("yf", YF), ("zs", ZS), ("ez", EZ)):
            for i, d in t.get(chave, {}).items():
                p["aneis"][i, col] += v * d
        for grupo in ("nariz", "olho", "boca", "orelha"):
            for k, d in t.get(grupo, {}).items():
                p[grupo][k] += v * d
        for k, d in t.get("sobr", {}).items():
            p["sobrancelha"][{"dz": "z"}.get(k, k)] += v * d
        p["relevo"]["maca"] += v * t.get("maca", 0.0)
        p["torto"] += v * t.get("torto", 0.0)
    return p


def juntar_expressao(pesos: dict | None) -> dict:
    """Soma as formas pedidas num só conjunto de números, por lado do rosto."""
    e = {"olho": {1: {}, -1: {}}, "sobr": {}, "boca": {}, "macas": 0.0}
    for nome, peso in (pesos or {}).items():
        d = medidas.FORMAS_DE_EXPRESSAO[nome]
        for lado in (1, -1):
            if d.get("lado", lado) == lado:
                for k, v in d.get("olho", {}).items():
                    e["olho"][lado][k] = e["olho"][lado].get(k, 0) + peso * v
        for k, v in d.get("sobr", {}).items():
            e["sobr"][k] = e["sobr"].get(k, 0) + peso * v
        for k, v in d.get("boca", {}).items():
            e["boca"][k] = e["boca"].get(k, 0) + peso * (v - 1 if k == "l" else v)
        e["macas"] += peso * d.get("macas", 0.0)
    return e


def contorno_olho(p, e, lado, g=0.0, n=N_OLHO):
    """Canto de dentro, pálpebra de cima até o canto de fora, e volta pela de baixo. x sempre positivo."""
    o = p["olho"]
    m = n // 2
    t = 0.5 - 0.5 * np.cos(PI * np.linspace(0, 1, m + 1) ** 0.95)
    k = 1 - 0.13 * p["torto"] * lado
    cima, baixo = o["cima"] * k, o["baixo"] * k
    x = -o["l"] + 2 * o["l"] * t
    meio = np.sin(PI * t)
    meio[[0, -1]] = 0
    topo, base = curva(t, TOPO) * cima, -curva(t, BASE) * baixo
    topo = topo + e.get("abre", 0) * (0.30 * cima + .06) * meio ** .7
    base = base - e.get("abre", 0) * 0.16 * baixo * meio ** .8
    fechado = base * 0.62 - 0.05 * meio
    f = e.get("fecha", 0)
    topo, base = topo + (fechado + .012 - topo) * f, base + (fechado - base) * f
    s = e.get("sorri", 0)
    arco = 0.46 * cima * meio ** .85 - 0.16 * baixo
    topo, base = topo + (arco + .012 - topo) * s, base + (arco - base) * s
    m2 = e.get("semi", 0)
    topo, base = topo + (fechado * .5 - topo) * .46 * m2, base * (1 - .18 * m2)
    b, tr = e.get("bravo", 0), e.get("triste", 0)
    topo = topo - b * (.62 * (1 - t) ** 1.2 + .10) * cima * meio ** .45
    topo = topo - tr * (.58 * t ** 1.3 + .05) * cima * meio ** .45
    base = base + (b * .16 + tr * .05) * baixo * meio
    abre = g * meio ** .5
    x = x * (1 + g / o["l"])
    cz = o["z"] + 0.10 * p["torto"] * lado
    inc = o["inclina"] * x
    cima_l = np.stack([o["x"] + x, cz + np.maximum(topo, base) + abre + inc], 1)
    baixo_l = np.stack([o["x"] + x, cz + base - abre + inc], 1)
    return np.concatenate([cima_l, baixo_l[-2:0:-1]])


def contorno_boca(p, e, g=0.0, n=N_BOCA, lado=1):
    """Meia boca: do meio do lábio de cima, pelo canto, ao meio do lábio de baixo (x >= 0)."""
    b = p["boca"]
    l = b["l"] * (1 + e.get("l", 0))
    canto = b["canto"] + e.get("canto", 0) + 0.24 * p["torto"] * lado
    q = np.sin(PI / 2 * np.linspace(0, 1, n))
    q[-1] = 1.0
    x = q * (l + g)
    corda = np.sqrt(np.clip(1 - q**2, 0, 1))
    z = b["z"] + canto * q**1.7 + (.02 * sino(x, .5, .3) - .035 * sino(x, 0, .30) if g == 0 else 0)
    cima = z + e.get("cima", 0) * corda ** 1.15 + g * corda
    baixo = z - e.get("baixo", 0) * corda ** 1.15 - g * corda
    return np.concatenate([np.stack([x, cima], 1), np.stack([x, baixo], 1)[-2::-1]])


class Rosto:
    def __init__(self, pessoa: dict):
        self.base = pessoa
        self.ref = com_tracos(pessoa, None)
        self._malha_da_pele()

    # ------------------------------------------------------------ superfície com relevo
    def relevo(self, p, e, x, z):
        """Quanto a frente do rosto avança (cm)."""
        ax, r, n, b, o = np.abs(x), p["relevo"], p["nariz"], p["boca"], p["olho"]
        s = -r["orbita"] * np.exp(-(((ax - o["x"]) / (o["l"] * 1.08)) ** 2) - ((z - o["z"] - .1) / (.55 + (o["cima"] + o["baixo"]) * .40)) ** 2)
        s += r["supercilio"] * np.exp(-(((ax - 2.6) / 2.6) ** 2) - ((z - o["z"] - o["cima"] - .9) / .9) ** 2)
        s += r["maca"] * np.exp(-(((ax - 4.4) / 1.7) ** 2) - ((z - o["z"] * .70) / 1.6) ** 2)
        s -= r["covinha"] * np.exp(-(((ax - 4.9) / 1.3) ** 2) - ((z - b["z"] - .55) / 1.5) ** 2)
        s += e["macas"] * .22 * np.exp(-(((ax - 3.5) / 1.4) ** 2) - ((z - o["z"] * .645) / 1.1) ** 2)
        # nariz: uma crista estreita, que nasce rasa entre os olhos, desce curva (ou reta, com `ponte`) e acaba numa ponta curta
        nz, topo = n["z"], o["z"] + 1.6
        meio = n["torto"] * np.sin(PI * np.clip((topo - z) / (topo - nz + 1.2), 0, 1)) + n["torto"] * .45 * suave(nz + 1.5, nz, z)
        k, raiz = n["ponte"], o["z"] - .1
        reto = lambda h: k * (1 - (h - nz) / (raiz + .9 - nz))
        perfil = curva(z, [(0, 0), (nz - 1.0, 0), (nz - .58, .26), (nz - .20, .80), (nz + .06 + n["arrebita"], 1.0), (nz + .55, max(.80, .80 * reto(nz + .55) / max(k, .3))),
                           (nz + 1.35, .46 + .30 * k * (1 - (1.35) / (raiz + .9 - nz))), (raiz - .9, .17 + .26 * k), (raiz, .05 + .17 * k), (topo, 0), (26, 0)])
        largo = curva(z, [(0, .8), (nz - .5, n["largo"] * 1.15), (nz, n["largo"]), (nz + 1.0, n["largo"] * .78), (nz + 2.2, n["largo"] * .80), (topo, n["largo"] * 1.2), (26, 1)])
        s += n["sai"] * perfil * np.exp(-(((x - meio) / largo) ** 2))
        s += n["sai"] * .16 * sino(z, nz - .12, .42) * sino(np.abs(x - meio), n["largo"] * .98, .34)     # asas
        # boca: o volume já está nos anéis; aqui só dois lábios discretos, a quebra da boca e o apoio do queixo
        bz, bl = b["z"], b["l"]
        s += r["labio"] * np.exp(-((x / (bl * .80)) ** 2) - ((z - bz - .34) / .40) ** 2)
        s += r["labio"] * .9 * np.exp(-((x / (bl * .68)) ** 2) - ((z - bz + .42) / .40) ** 2)
        s -= r["vinco_queixo"] * np.exp(-((x / 1.7) ** 2) - ((z - bz + 1.35) / .62) ** 2)
        s += r["queixo"] * np.exp(-((x / 1.7) ** 2) - ((z - 1.05) / .85) ** 2)
        s += e["boca"].get("bico", 0) * np.exp(-((x / 1.1) ** 2) - ((z - bz) / .9) ** 2)
        return s

    def _aneis(self, p, e):
        """A boca que abre desce o queixo: os anéis de baixo da frente andam."""
        d = e["boca"].get("desce", 0)
        if not d:
            return p["aneis"]
        q = p["aneis"].copy()
        for i, k in {10: .10, 11: .45, 12: .85, 13: 1.0, 14: 1.0, 15: .75, 16: .15}.items():
            q[i, ZF] -= d * k
            q[i, YF] -= d * k * .28
        return q

    def ponto(self, p, e, a, t):
        pos = casca(self._aneis(p, e), a, t)
        ref = casca(self.ref["aneis"], a, t)
        frente = suave(.12, .55, np.cos(a)) * (np.asarray(t) < 15.5)
        pos[..., 1] += self.relevo(p, e, ref[..., 0], ref[..., 2]) * frente * suave(-.2, .5, ref[..., 2])
        return self.entortar(p, pos)

    @staticmethod
    def entortar(p, pos):
        """A assimetria leva o queixo para um lado: a pele e tudo o que mora atrás dela andam juntos."""
        if p["torto"]:
            pos[..., 0] += p["torto"] * .34 * suave(9.5, .0, pos[..., 2]) * suave(-9.0, -1.0, pos[..., 2])
        return pos

    def sobre(self, p, e, xz, solta=0.0):
        """Pontos vistos de frente em (x, z), assentados na pele e soltos dela por `solta` cm."""
        xz = np.asarray(xz, float)
        a, t = achar(self.ref["aneis"], xz[:, 0], xz[:, 1])
        return self.ponto(p, e, a, t) + normal_da_casca(p["aneis"], a, t) * np.asarray(solta, float).reshape(-1, 1), a, t

    # ------------------------------------------------------------ a malha da pele, montada uma vez
    def _malha_da_pele(self):
        from mathutils import Vector
        from mathutils.geometry import delaunay_2d_cdt
        tab = self.ref["aneis"]
        e_boca = {"cima": .42, "baixo": .55}
        # t -> cm (média da frente e de trás), para os triângulos não saírem esticados
        ts = np.linspace(0, len(tab) - 1, 400)
        q = [np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(casca(tab, a, ts), axis=0), axis=1))]) for a in (0.0, 1.0, 2.2)]
        comp = q[0] * .4 + q[1] * .4 + q[2] * .2
        esc = 6.4
        olhos = [contorno_olho(self.ref, {}, 1, g) for g in (0, .20, .50, .95)]
        bocas = [contorno_boca(self.ref, e_boca, g) for g in (0, .22, .55, 1.0)]
        borda_olho = olhos[-1]
        borda_boca = np.concatenate([bocas[-1], bocas[-1][::-1] * [-1, 1]])
        at, tipo = [], []           # (a, t) e a que contorno pertence

        def por(a, t, k=(-1, 0)):
            at.append((float(a), float(t)))
            tipo.append(k)

        nz, oz = self.ref["nariz"]["z"], self.ref["olho"]["z"]
        for t in np.concatenate([[0, 1.0, 2.0, 3.0, 3.8, 4.4], np.arange(4.94, 14.01, .36), [14.4, 14.8, 15.2, 15.6, 16, 16.5, 17, 17.5, 18, 19, 20]]):
            aa = np.linspace(0, PI, 200)
            arco = casca(tab, aa, t)
            c = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(arco, axis=0), axis=1))])
            if 4.9 <= t <= 14.1:       # apertado na frente, folgado atrás
                corte = c[-1] * .46
                meta = np.concatenate([np.linspace(0, corte, max(4, int(round(corte / .72))) + 1),
                                       np.linspace(corte, c[-1], max(3, int(round((c[-1] - corte) / 1.9))) + 1)[1:]])
            else:
                meta = np.linspace(0, c[-1], max(4, int(round(c[-1] / (.95 if 14 < t < 17.2 else 1.55 if t > 14 else 2.1)))) + 1)
            for a in np.interp(meta, c, aa):
                xz = casca(tab, a, t)[[0, 2]][None]
                if a < 1.5 and t < 14 and (dentro(xz, borda_olho)[0] or dentro(xz, borda_boca)[0]):
                    continue
                if t < 14 and a < .5 and nz - 1.3 < xz[0, 1] < oz + 1 and abs(xz[0, 0]) < 1.25:
                    continue        # o nariz tem a sua própria grade, mais fina
                por(a, t)
        for z in np.concatenate([np.arange(nz - 1.15, nz + .9, .24), np.arange(nz + 1.0, oz + 1.0, .5)]):
            for x in (0, .22, .46, .74, 1.08):
                if not dentro(np.array([[x, z]]), borda_olho)[0] and not dentro(np.array([[x, z]]), borda_boca)[0]:
                    por(*achar(tab, x, z))
        arestas = []
        for k, c in enumerate(olhos):
            i0 = len(at)
            for i, (x, z) in enumerate(c):
                por(*achar(tab, x, z), k=(0 if k == 0 else -1, i))
            if k == 0:
                arestas += [(i0 + i, i0 + (i + 1) % len(c)) for i in range(len(c))]
        for k, c in enumerate(bocas):
            i0 = len(at)
            for i, (x, z) in enumerate(c):
                a, t = achar(tab, x, z)
                por(0.0 if x < 1e-6 else a, t, k=(1 if k == 0 else -1, i))
            if k == 0:
                arestas += [(i0 + i, i0 + i + 1) for i in range(len(c) - 1)]
        at = np.array(at)
        plano = np.stack([at[:, 0] * esc, np.interp(at[:, 1], ts, comp)], 1)
        v, _, f, orig, *_ = delaunay_2d_cdt([Vector(x) for x in plano], arestas, [], 0, 1e-6)
        at2 = np.array([at[o[0]] if o else (q_.x / esc, np.interp(q_.y, comp, ts)) for q_, o in zip(v, orig)])
        tipo2 = [max((tipo[i] for i in o), default=(-1, 0)) for o in orig]
        xz = casca(tab, at2[:, 0], at2[:, 1])[:, [0, 2]]
        furo_boca = np.concatenate([bocas[0], bocas[0][::-1] * [-1, 1]])
        faces = []
        for tri in f:
            m = xz[list(tri)].mean(0)[None]
            g = at2[list(tri)].mean(0)
            if g[0] < 1.5 and g[1] < 14 and (dentro(m, olhos[0])[0] or dentro(m, furo_boca)[0]):
                continue
            faces.append(tuple(tri))
        faces = np.array(faces)
        # espelha a metade: rosto simétrico até na ordem dos triângulos
        n = len(at2)
        meio = at2[:, 0] < 1e-6
        espelho = np.where(meio, np.arange(n), 0)
        espelho[~meio] = n + np.arange((~meio).sum())
        self.at = np.concatenate([at2, at2[~meio] * [-1, 1]])
        self.faces = np.concatenate([faces, espelho[faces][:, ::-1]])
        pos = casca(tab, *self.at.T)
        tri = pos[self.faces]
        nf = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
        nv = normal_da_casca(tab, *self.at.T)[self.faces].mean(1)
        vira = (nf * nv).sum(1) < 0                 # cada triângulo olha para fora, também os fininhos
        self.faces[vira] = self.faces[vira][:, ::-1]
        achar_i = lambda k: np.array([next(j for j, q_ in enumerate(tipo2) if q_ == (k, i)) for i in range(N_OLHO if k == 0 else 2 * N_BOCA - 1)])
        self.olho_i = {1: achar_i(0)}
        self.boca_i = {1: achar_i(1)}
        self.olho_i[-1], self.boca_i[-1] = espelho[self.olho_i[1]], espelho[self.boca_i[1]]
        self.xz0 = pos[:, [0, 2]]
        self.contorno0 = {("olho", l): contorno_olho(self.ref, {}, l) for l in (1, -1)}
        self.contorno0["boca", 1] = self.contorno0["boca", -1] = contorno_boca(self.ref, e_boca)
        self._preparar_arrasto(pos)

    def _preparar_arrasto(self, pos):
        """Matriz que leva o movimento do contorno para a pele em volta (membrana presa, que se acalma com a distância)."""
        a, t = self.at.T
        livre = (np.abs(a) < 1.45) & (t > 4.8) & (t < 13.9)
        self.presos = np.unique(np.concatenate([self.olho_i[1], self.olho_i[-1], self.boca_i[1], self.boca_i[-1]]))
        livre[self.presos] = False
        self.livres = np.nonzero(livre)[0]
        m = np.concatenate([self.livres, self.presos])
        self.at0 = achar(self.ref["aneis"], self.xz0[m, 0], self.xz0[m, 1])
        n = len(self.at)
        L = np.zeros((n, n))
        e = np.concatenate([self.faces[:, [0, 1]], self.faces[:, [1, 2]], self.faces[:, [2, 0]]])
        w = 1 / np.maximum(np.linalg.norm(pos[e[:, 0]] - pos[e[:, 1]], axis=1), .08) ** 2
        L[e[:, 0], e[:, 1]] = L[e[:, 1], e[:, 0]] = w
        A = np.diag(L.sum(1) + 1 / 1.7**2 * 3) - L
        self.arrasto = np.linalg.solve(A[np.ix_(self.livres, self.livres)], L[np.ix_(self.livres, self.presos)])

    # ------------------------------------------------------------ montar
    def montar(self, tracos: dict | None = None, expressao: dict | None = None) -> list[dict]:
        p, e = com_tracos(self.base, tracos), juntar_expressao(expressao)
        return [self._pele(p, e)] + self._olhos(p, e) + self._boca(p, e) + self._sobrancelhas(p, e) + self._orelhas(p, e)

    def _pele(self, p, e):
        anda = np.zeros((len(self.at), 2))
        for lado in (1, -1):
            anda[self.olho_i[lado]] = (contorno_olho(p, e["olho"][lado], lado) - self.contorno0["olho", lado]) * [lado, 1]
            anda[self.boca_i[lado]] = (contorno_boca(p, e["boca"], lado=lado) - self.contorno0["boca", lado]) * [lado, 1]
        anda[self.livres] = self.arrasto @ anda[self.presos]
        a, t = self.at[:, 0].copy(), self.at[:, 1].copy()
        m = np.concatenate([self.livres, self.presos])
        # anda só a diferença, e nada perto da beira do maxilar: ali (x, z) não diz sozinho onde o ponto está
        a1, t1 = achar(self.ref["aneis"], self.xz0[m, 0] + anda[m, 0], self.xz0[m, 1] + anda[m, 1])
        k = suave(13.3, 11.4, t[m]) * suave(1.45, 1.2, np.abs(a[m]))
        a[m], t[m] = a[m] + (a1 - self.at0[0]) * k, t[m] + (t1 - self.at0[1]) * k
        return dict(nome="pele", v=self.ponto(p, e, a, t), f=self.faces, uv=uv_da_pele(*self.at.T), mat=PELE, n=self._normais(p))

    def _normais(self, p):
        """Normais calmas: a pele recebe luz como a casca lisa, sem nariz nem lábio, meio caminho para um ovo."""
        a, t = self.at.T
        lisa = normal_da_casca(p["aneis"], a, t)
        pos = casca(p["aneis"], a, t)
        ovo = normalizar((pos - [0, -1.6, 9.0]) / np.array([7.2, 8.9, 14.0]) ** 2)
        q = .55 * suave(-.1, .5, np.cos(a)) * suave(.4, 3.5, pos[:, 2])
        n = normalizar(lisa * (1 - q[:, None]) + ovo * q[:, None])
        # por baixo do queixo a sombra é a pintada, de borda limpa: a luz não desenha outra por cima
        baixo = suave(12.6, 13.6, t) * suave(18.5, 16.5, t) * suave(-.5, -.1, np.cos(a))
        n[:, 2] += (np.maximum(n[:, 2], -.08) - n[:, 2]) * baixo
        return normalizar(n)

    def _tira(self, p, e, nome, linha_, dentro_, fora_, solta_dentro, solta_fora, celula, mat=DETALHE, lado=1):
        """Fita sobre a pele: `fora_` para a esquerda de quem anda na linha, `dentro_` para a direita."""
        l = np.asarray(linha_, float)
        n = len(l)
        d = normalizar(np.gradient(l, axis=0))
        m = np.stack([-d[:, 1], d[:, 0]], 1)
        cima, baixo = l + m * np.broadcast_to(fora_, n)[:, None], l - m * np.broadcast_to(dentro_, n)[:, None]
        xz = np.concatenate([cima, baixo])
        xz[:, 0] *= lado
        v, a, t = self.sobre(p, e, xz, np.concatenate([np.broadcast_to(solta_fora, n), np.broadcast_to(solta_dentro, n)]))
        f = np.concatenate([np.array([(i, n + i, i + 1), (n + i, n + i + 1, i + 1)]) for i in range(n - 1)])
        u = np.concatenate([np.stack([np.linspace(0, 1, n), np.ones(n)], 1), np.stack([np.linspace(0, 1, n), np.zeros(n)], 1)])
        return self._parte(p, nome, v, f if lado > 0 else f[:, ::-1], u, celula, a, t, mat)

    def _parte(self, p, nome, v, f, u, celula, a, t, mat=DETALHE):
        if celula:
            c = CELULAS[celula]
            if celula not in ("branco", "dente"):       # cor lisa: um ponto só. Fita fina lia o quadradinho vizinho na beirada
                u = np.full_like(np.asarray(u, float), .5)
            u = np.stack([c[0] + (c[2] - c[0]) * (.08 + .84 * u[:, 0]), c[1] + (c[3] - c[1]) * (.08 + .84 * u[:, 1])], 1)
        return dict(nome=nome, v=v, f=np.asarray(f), uv=u, mat=mat, n=normal_da_casca(p["aneis"], a, t))

    # ------------------------------------------------------------ olhos
    def centro_da_iris(self, p, lado):
        o = p["olho"]
        x, z = (o["x"] + o["iris_x"]) * lado, o["z"] + o["iris_z"] + .10 * p["torto"] * lado
        a, t = achar(self.ref["aneis"], x, z)
        n = normalizar(normalizar(normal_da_casca(p["aneis"], a, t) * [1, 1, .35]) * o["vira"] + np.array([0, 1 - o["vira"], 0]))
        c = casca(p["aneis"], a, t) + [0, float(self.relevo(p, juntar_expressao(None), np.array(x), np.array(z))), 0]
        return c - n * .15, n

    def _disco(self, p, nome, lado, centro, nor, cx, cz, rx, rz, aneis, frente, celula, mat, g, giro=0.0):
        dir_ = normalizar(np.cross(nor, [0, 0, 1.0]))       # para a direita de quem é a pessoa
        cima = np.cross(dir_, nor)
        ang = np.arange(g) * 2 * PI / g
        vs, us = [], []
        for q in aneis:
            dx, dz = q * np.cos(ang), q * np.sin(ang)
            x, z = cx + rx * (dx * np.cos(giro) - dz * np.sin(giro)), cz + rz * (dx * np.sin(giro) + dz * np.cos(giro))
            vs.append(centro + x[:, None] * dir_ + z[:, None] * cima + (frente - (x**2 + z**2) / 26.0)[:, None] * nor)
            us.append(np.stack([.5 + .5 * dx, .5 + .5 * dz], 1))
        f = []
        for k in range(len(aneis) - 1):
            for i in range(g):
                j = (i + 1) % g
                f += [(k * g + i, (k + 1) * g + i, (k + 1) * g + j), (k * g + i, (k + 1) * g + j, k * g + j)]
        n = len(aneis) * g
        f += [(i, (i + 1) % g, n) for i in range(g)]
        v = np.concatenate(vs + [(centro + cx * dir_ + cz * cima + nor * (frente - (cx**2 + cz**2) / 26.0))[None]])
        a, t = achar(self.ref["aneis"], np.array(p["olho"]["x"] * lado), np.array(p["olho"]["z"]))
        tri = v[np.array(f)]
        if (np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]) @ nor).sum() < 0:
            f = [k[::-1] for k in f]
        return self._parte(p, nome, v, np.array(f), np.concatenate(us + [np.array([[.5, .5]])]), celula, np.full(len(v), a), np.full(len(v), t), mat)

    def _olhos(self, p, e):
        partes = []
        o, c = p["olho"], p["cilio"]
        nada = juntar_expressao(None)
        m = N_OLHO // 2
        for lado in (1, -1):
            s = "_e" if lado > 0 else "_d"
            el = e["olho"][lado]
            fecha = min(1.0, el.get("fecha", 0) + el.get("sorri", 0))
            cont0 = contorno_olho(p, {}, lado)
            cont = contorno_olho(p, el, lado)
            # branco: tigela atrás do furo
            meio = np.array([o["x"], cont0[:, 1].mean()])
            vs, us = [], []
            aneis = [(1.20, .14), (.96, .36), (.74, .62), (.40, .74)]
            for k, fundo in aneis:
                v, a, t = self.sobre(p, nada, (meio + (cont0 - meio) * k) * [lado, 1], -fundo)
                vs.append(v)
                us.append(.5 + .5 * (cont0 - meio) / [o["l"], o["cima"]] * k / 1.2)
            v, a, t = self.sobre(p, nada, [meio * [lado, 1]], -.76)
            v = np.concatenate(vs + [v])
            us.append(np.array([[.5, .5]]))
            f = []
            for k in range(len(aneis) - 1):
                for i in range(N_OLHO):
                    j = (i + 1) % N_OLHO
                    f += [(k * N_OLHO + i, k * N_OLHO + j, (k + 1) * N_OLHO + i), (k * N_OLHO + j, (k + 1) * N_OLHO + j, (k + 1) * N_OLHO + i)]
            k = len(aneis) - 1
            f = np.array(f + [(k * N_OLHO + i, k * N_OLHO + (i + 1) % N_OLHO, (k + 1) * N_OLHO) for i in range(N_OLHO)])
            partes.append(self._parte(p, "branco" + s, v, f if lado < 0 else f[:, ::-1], np.clip(np.concatenate(us), 0, 1), "branco",
                                      np.full(len(v), a[0]), np.full(len(v), t[0])))
            # beirada da pálpebra: da pele para dentro
            v0, a, t = self.sobre(p, e, cont * [lado, 1], 0.0)
            v1 = v0 + np.array([-.10 * lado, -.50, 0]) * np.where(cont[:, :1] > o["x"], 1.0, .45)
            f = np.array([k for i in range(N_OLHO) for k in ((i, N_OLHO + i, (i + 1) % N_OLHO), (N_OLHO + i, N_OLHO + (i + 1) % N_OLHO, (i + 1) % N_OLHO))])
            partes.append(self._parte(p, "beirada" + s, np.concatenate([v0, v1]), f if lado < 0 else f[:, ::-1], np.tile([.5, .92], (2 * N_OLHO, 1)), "branco",
                                      np.concatenate([a, a]), np.concatenate([t, t])))
            # íris e brilhos; ao fechar, tudo recua
            centro, nor = self.centro_da_iris(p, lado)
            centro = centro - nor * .55 * fecha
            r = o["iris"]
            partes.append(self._disco(p, "iris" + s, lado, centro, nor, 0, 0, r, r * o["iris_alto"], (.45, 1.0), 0.0, None, IRIS, 28))
            partes.append(self._disco(p, "brilho1" + s, lado, centro, nor, -.34 * r, .46 * r * o["iris_alto"], r * .24, r * .31, (1.0,), .07, "brilho", DETALHE, 12, -.5))
            partes.append(self._disco(p, "brilho2" + s, lado, centro, nor, .40 * r, -.42 * r * o["iris_alto"], r * .12, r * .14, (1.0,), .07, "brilho", DETALHE, 10))
            # cílio de cima, com rabo para fora
            tt = np.linspace(0, 1, m + 1)
            rabo = cont[m] + np.array([[.45, .42], [.8, .8], [1.0, 1.0]]) * c["rabo"] * [1, 1 - .75 * fecha]
            l = np.concatenate([cont[: m + 1], rabo])
            grosso = c["fino"] + (c["grosso"] - c["fino"]) * suave(.05, .72, tt)
            fora = np.concatenate([grosso * suave(-.03, .10, tt), grosso[-1] * np.array([.62, .28, .02])])
            den = np.concatenate([np.full(m + 1, .045), [.03, .015, .004]])
            solta = np.concatenate([.10 + .16 * tt, [.30, .36, .42]])
            partes.append(self._tira(p, e, "cilio" + s, l, den, fora, .05 + .3 * (solta - .1), solta, "cilio", lado=lado))
            for k in range(c["fios"]):
                q = np.linspace(0, 1, 5)[:, None]
                l = cont[m - 2 - 3 * k] + [.0, .04] + (q * [.42 - .10 * k, .62] + q**2 * [.22, -.10]) * [1, 1 - 1.3 * fecha]
                w = .085 * (1 - q[:, 0]) ** .8 + .004
                partes.append(self._tira(p, e, f"fio{k}" + s, l, w, w, .16 + .2 * q[:, 0], .16 + .2 * q[:, 0], "cilio", lado=lado))
            baixo = cont[m:][: m - 5]
            w = c["baixo"] * suave(1.0, .35, np.linspace(0, 1, len(baixo))) + .006
            partes.append(self._tira(p, e, "cilio_baixo" + s, baixo, .015, w, .035, .035, "cilio_baixo", lado=lado))
            dobra = cont0[2: m - 1] + (cont[2: m - 1] - cont0[2: m - 1]) * .34 + [.05, c["vinco"]]
            w = .035 * np.clip(np.sin(PI * np.linspace(0, 1, len(dobra))), 0, 1) ** .6 + .003
            partes.append(self._tira(p, e, "vinco" + s, dobra, w, w, .03, .03, "vinco", lado=lado))
        return partes

    # ------------------------------------------------------------ boca
    def _boca(self, p, e):
        partes = []
        b, eb = p["boca"], e["boca"]
        nada = juntar_expressao(None)
        # caverna parada atrás do lábio
        g = 20
        ang = np.arange(g) * 2 * PI / g
        vs = []
        for k, fundo in ((1.0, .22), (.82, .75), (.4, 1.7)):
            a, t = achar(self.ref["aneis"], k * 2.25 * np.cos(ang), b["z"] - .80 + k * 1.70 * np.sin(ang))
            vs.append(self.entortar(p, casca(p["aneis"], a, t) + normal_da_casca(p["aneis"], a, t) * -fundo))
        vs = np.concatenate(vs + [vs[-1].mean(0, keepdims=True)])
        f = []
        for k in range(2):
            for i in range(g):
                j = (i + 1) % g
                f += [(k * g + i, k * g + j, (k + 1) * g + i), (k * g + j, (k + 1) * g + j, (k + 1) * g + i)]
        f = np.array(f + [(2 * g + i, 2 * g + (i + 1) % g, 3 * g) for i in range(g)])
        tri = vs[f]
        if np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])[:, 1].sum() < 0:
            f = f[:, ::-1]
        partes.append(self._parte(p, "caverna", vs, f, np.full((len(vs), 2), .5), "boca", np.zeros(len(vs)), np.full(len(vs), 10.0)))
        # dentes de cima seguem o lábio de cima; a língua segue o de baixo
        meia = {l: contorno_boca(p, eb, lado=l) for l in (1, -1)}
        cima = np.concatenate([meia[-1][: N_BOCA][::-1] * [-1, 1], meia[1][1: N_BOCA]])
        baixo = np.concatenate([meia[-1][N_BOCA - 1:] * [-1, 1], meia[1][N_BOCA - 1: -1][::-1]])
        q = np.linspace(-1, 1, len(cima))
        alto = .30 + .14 * np.sqrt(np.clip(1 - (q * .95) ** 2, 0, 1))
        sobe = .5 * (1 - min(1.0, (eb.get("cima", 0) + eb.get("baixo", 0)) / .42))      # boca fechada: os dentes somem atrás do lábio de cima
        partes.append(self._tira(p, nada, "dentes", cima * [.90, 1] + [0, .10 + sobe], alto + .06, 0.0, -.42, -.42, "dente"))
        fundo_z, abre = baixo[len(baixo) // 2, 1], max(.02, eb.get("baixo", 0) + .4 * eb.get("cima", 0))
        g = 14
        ang = np.arange(g) * 2 * PI / g
        xz = np.stack([.66 * cima[-1, 0] * np.cos(ang), fundo_z + abre * (.12 + .30 * np.sin(ang) * (1 - .22 * np.cos(ang * 2)))], 1)
        v, a, t = self.sobre(p, e, np.concatenate([xz, [[0, fundo_z + abre * .12]]]), np.append(np.full(g, -.85), -.62))
        partes.append(self._parte(p, "lingua", v, np.array([(i, g, (i + 1) % g) for i in range(g)]), np.full((g + 1, 2), .5), "lingua", a, t))
        # beirada do lábio para dentro
        volta = np.concatenate([cima, baixo[::-1][1:-1]])
        n = len(volta)
        v0, a, t = self.sobre(p, e, volta, 0.0)
        v1, _, _ = self.sobre(p, e, volta, -.34)
        f = np.array([k for i in range(n) for k in ((i, n + i, (i + 1) % n), (n + i, n + (i + 1) % n, (i + 1) % n))])
        partes.append(self._parte(p, "beirada_boca", np.concatenate([v0, v1]), f[:, ::-1], np.full((2 * n, 2), .5), "labio",
                                  np.concatenate([a, a]), np.concatenate([t, t])))
        # linhas do lábio: juntas quando a boca fecha
        w = .055 * (1 - np.abs(q) ** 6 * .92) * (1 + .45 * sino(np.abs(q), .86, .10))
        partes.append(self._tira(p, e, "linha_cima", cima, w * .55, w * .75, .035, .035, "linha_boca"))
        partes.append(self._tira(p, e, "linha_baixo", baixo, w * .60, w * .35, .032, .032, "linha_boca"))
        return partes

    # ------------------------------------------------------------ sobrancelhas
    def _sobrancelhas(self, p, e):
        s, d = p["sobrancelha"], e["sobr"]
        partes = []
        t = np.linspace(0, 1, 13)
        for lado in (1, -1):
            x = s["x0"] - d.get("junta", 0) + s["comp"] * t
            z = (s["z"] + d.get("dz", 0) + .26 * p["torto"] * lado + (s["arco"] + d.get("arco", 0)) * np.sin(PI * (t * .80 + .06)) + s["sobe"] * t
                 + d.get("dentro", 0) * (1 - t) ** 1.6 + d.get("fora", 0) * t**1.4)
            w = s["grossura"] * suave(-.22, .16, t) * (1 - suave(s["ponta"] - .25, 1.0, t) * .93)
            partes.append(self._tira(p, e, "sobrancelha" + ("_e" if lado > 0 else "_d"), np.stack([x, z], 1), w, w, .15, .16, None, SOBRANCELHA, lado))
        return partes

    # ------------------------------------------------------------ orelhas
    def _orelhas(self, p, e):
        o = p["orelha"]
        n = 22
        c = np.concatenate([CONTORNO_ORELHA, CONTORNO_ORELHA[:1]])
        d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(c * [.6, 1], axis=0), axis=1))])
        volta = np.stack([np.interp(np.linspace(0, d[-1], n, endpoint=False), d, c[:, k]) for k in (0, 1)], 1)
        volta = (np.roll(volta, 1, 0) + 2 * volta + np.roll(volta, -1, 0)) / 4
        eixo = np.array([.46, .06])
        preso = suave(.30, .0, volta[:, 0])                     # a parte da frente some dentro da cabeça
        lobo = suave(-.22, -.42, volta[:, 1])
        aneis = [(.55, -.62), (.95, -.34), (1.0, -.02), (.955, .20), (.86, .17), (.77, -.06), (.62, .05), (.46, -.12), (.28, -.34)]
        vs, us = [], []
        for k, h in aneis:
            pq = eixo + (volta - eixo) * k
            alt = np.full(n, h) * (1 - .7 * preso) * (1 - .65 * lobo * (.7 < k < .9)) + (.10 * lobo if .4 < k < .9 else 0)
            vs.append(np.stack([pq[:, 0] * o["largo"], pq[:, 1] * o["alto"], alt], 1))
            us.append(pq)
        q = np.concatenate(vs + [np.array([[eixo[0] * o["largo"], eixo[1] * o["alto"], -.40]])])
        us = np.concatenate(us + [eixo[None]])
        f = []
        for k in range(len(aneis) - 1):
            for i in range(n):
                j = (i + 1) % n
                f += [(k * n + i, k * n + j, (k + 1) * n + i), (k * n + j, (k + 1) * n + j, (k + 1) * n + i)]
        k = len(aneis) - 1
        f = np.array(f + [(k * n + i, k * n + (i + 1) % n, (k + 1) * n) for i in range(n)])
        partes = []
        for lado in (1, -1):
            ab = o["abre"]
            x0 = float(np.interp(o["z"], [4, 7, 10], [linha(p["aneis"], t)[W] for t in (12, 9.4, 7.0)])) - .04
            tras, fora = np.array([np.sin(ab), -np.cos(ab), 0]), np.array([np.cos(ab), np.sin(ab), 0])
            v = np.array([x0, o["y"], o["z"]]) + q[:, :1] * tras + q[:, 2:] * fora + q[:, 1:2] * np.array([.05, -.16, 1.0])
            tri = v[f]
            fn = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
            sinal = 1.0 if (fn @ fora)[len(f) // 2:].sum() > 0 else -1.0
            nv = np.zeros_like(v)
            for k in range(3):
                np.add.at(nv, f[:, k], fn * sinal)
            nv = normalizar(nv)
            nn = normalizar(nv * .42 + np.array([.85, .25, .10]) * .58)
            nn[: 2 * n] = nv[: 2 * n]
            ff = f if sinal > 0 else f[:, ::-1]
            if lado < 0:
                v, nn, ff = v * [-1, 1, 1], nn * [-1, 1, 1], ff[:, ::-1]
            partes.append(dict(nome="orelha" + ("_e" if lado > 0 else "_d"), v=v, f=ff, uv=uv_da_orelha(us), mat=PELE, n=nn))
        return partes


# ---------------------------------------------------------------- UV da pele (quem pinta é pintura.py)
V_DE_T = [(0, .86), (4, .765), (5.2, .735), (14, .175), (16, .115), (20, 0)]
U_DE_A = [(0, 0), (1.35, .345), (PI, .5)]


def uv_da_pele(a, t):
    return np.stack([.5 + np.sign(a) * np.interp(np.abs(a), *zip(*U_DE_A)), np.interp(t, *zip(*V_DE_T))], 1)


def uv_da_orelha(pq):
    return np.stack([.01 + .13 * pq[:, 0], .93 + .115 * pq[:, 1]], 1)
