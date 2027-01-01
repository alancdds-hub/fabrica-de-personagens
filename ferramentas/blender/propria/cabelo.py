"""Cabelos da base própria (só contas, sem Blender).

Um cabelo é uma casca, que cobre o couro até a linha do cabelo, mais camadas de mechas. Cada mecha é uma curva que passa por
pontos escolhidos (penteados.py), da raiz à ponta, assentada na cabeça e solta dela por alguns centímetros; o corte é abaulado e a
ponta afina como folha. A luz vê uma cabeça lisa com um pouco de cada mecha, e assim a sombra não vira listra dura. O brilho é um
anel na textura, na mesma altura em todas as mechas.

Os penteados estão em penteados.py (os da primeira versão), penteados_novos.py e penteados_mais.py. Medidas em cm, no espaço da cabeça (superficie.py).
"""
from __future__ import annotations

import numpy as np

import medidas
import penteados
from penteados_mais import LISTA, PENTEADOS
from superficie import PI, casca, curva, normal_da_casca, normalizar, passar, suave

M = 2.0                                             # quanto o alto da cabeça é cheio
CASAS = 16                                          # mechas desenhadas lado a lado na textura
CORTE = ((-1.0, .0), (-.48, .80), (.48, .80), (1.0, .0), (.0, -.35))    # corte da mecha: (lado, altura)


class Forma:
    """A cabeça vista pelo cabelo: um domo em cima, e uma queda reta (ou colada na nuca) embaixo."""

    def __init__(self, aneis, volume, perfil=((-60, 0), (30, 0))):
        self.aneis = aneis
        self.perfil = perfil                        # abaixo do domo: (altura, quanto o cabelo abre ou fecha)
        meio = casca(aneis, np.array([0.0, PI / 2, PI]), np.array([4.75, 4.75, 4.75]))
        topo = casca(aneis, 0.0, 0.0)[2]
        self.c = np.array([0, -1.45, 13.4])
        self.rx = meio[1, 0] + volume["lado"]
        self.rf, self.rt = meio[0, 1] - self.c[1] + volume["frente"], self.c[1] - meio[2, 1] + volume["tras"]
        self.rz = topo - self.c[2] + volume["topo"]
        self._cranio()

    def _cranio(self):
        a, t = np.meshgrid(np.linspace(-PI, PI, 361), np.linspace(3.5, 20, 340), indexing="ij")
        p = casca(self.aneis, a, t) - self.c
        az, z, r = np.arctan2(p[..., 0], p[..., 1]).ravel(), p[..., 2].ravel() + self.c[2], np.hypot(p[..., 0], p[..., 1]).ravel()
        self.gz = np.linspace(-9, 14.5, 95)
        tab = np.zeros((73, 95))
        np.maximum.at(tab, (np.clip(((az + PI) / (2 * PI) * 72).round().astype(int), 0, 72), np.clip(np.searchsorted(self.gz, z), 0, 94)), r)
        for i in range(73):                          # buracos da tabela: do vizinho
            bons = np.nonzero(tab[i] > 0)[0]
            tab[i] = np.interp(np.arange(95), bons, tab[i, bons])
        for _ in range(3):
            tab = (np.concatenate([tab[-2:-1], tab[:-1]]) + 2 * tab + np.concatenate([tab[1:], tab[1:2]])) / 4
        self.tab = tab

    def raio_cranio(self, az, z):
        x = (np.asarray(az) + PI) % (2 * PI) / (2 * PI) * 72
        y = np.interp(z, self.gz, np.arange(95))
        i, j = np.clip(x.astype(int), 0, 71), np.clip(y.astype(int), 0, 93)
        u, v = x - i, y - j
        g = self.tab
        return (g[i, j] * (1 - u) + g[i + 1, j] * u) * (1 - v) + (g[i, j + 1] * (1 - u) + g[i + 1, j + 1] * u) * v

    def az_de_x(self, x):
        """Ângulo em que a borda do cabelo, vista de frente, passa por x."""
        a = np.linspace(-1.35, 1.35, 541)
        return np.interp(x, self.raio(a) * np.sin(a), a)

    def lugar(self, az, z):
        """Ponto da superfície do cabelo no ângulo `az` e na altura `z`: em cima, o domo; embaixo, a queda reta."""
        k = np.clip((z - self.c[2]) / self.rz, 0, .999)
        q = self.raio(np.array(az)) * (1 - k**M) ** (1 / M)
        return np.array([self.c[0] + q * np.sin(az), self.c[1] + q * np.cos(az), z])

    def raio(self, az):
        s, c = np.abs(np.sin(az)) / self.rx, np.cos(az)
        c = np.abs(c) / np.where(c >= 0, self.rf, self.rt)
        return (s**2.2 + c**2.2) ** (-1 / 2.2)

    def _ro(self, v):
        return np.hypot(v[..., 0], v[..., 1]) / self.raio(np.arctan2(v[..., 0], v[..., 1]))

    def domo_em(self, xy):
        """Ponto do domo que, visto de cima, está em (x, y)."""
        ro = np.clip(np.hypot(xy[..., 0], xy[..., 1] - self.c[1]) / self.raio(np.arctan2(xy[..., 0], xy[..., 1] - self.c[1])), 0, 1)
        return np.concatenate([xy, (self.c[2] + self.rz * (1 - ro**M) ** (1 / M))[..., None]], -1)

    def normal(self, p):
        v = np.asarray(p) - self.c
        z = np.clip(v[..., 2], 0, None) / self.rz
        ro = np.maximum(self._ro(v), 1e-4)
        k = ro ** (M - 1)
        plano = normalizar(np.stack([v[..., 0] / self.rx**2, v[..., 1] / np.where(v[..., 1] > 0, self.rf, self.rt) ** 2], -1))
        r = self.raio(np.arctan2(v[..., 0], v[..., 1]))
        return normalizar(np.concatenate([plano * (k / r)[..., None], (z ** (M - 1) / self.rz)[..., None]], -1))

    def assentar(self, p, solta, cola):
        """Leva o ponto para a superfície do cabelo, `solta` cm acima dela. `cola` 1 = segue o crânio abaixo do domo."""
        v = np.asarray(p, float) - self.c
        solta = np.broadcast_to(solta, v.shape[:-1])
        cola = np.broadcast_to(cola, v.shape[:-1])
        ro, z = self._ro(v), np.clip(v[..., 2], 0, None) / self.rz
        f = np.maximum((ro**M + z**M) ** (1 / M), 1e-6)
        domo = v / f[..., None]
        domo = domo + self.normal(domo + self.c) * solta[..., None]
        az = np.arctan2(v[..., 0], v[..., 1])
        zz = v[..., 2] + self.c[2]
        r = self.raio(az)
        r = r + (np.minimum(self.raio_cranio(az, zz) + (r - self.raio_cranio(az, np.full_like(zz, self.c[2]))), r) - r) * cola + curva(zz, self.perfil) * (1 - cola) + solta
        queda = np.stack([r * np.sin(az), r * np.cos(az), v[..., 2]], -1)
        return np.where((v[..., 2] >= 0)[..., None], domo, queda) + self.c


def _arco(f: Forma, de, ate, n=6):
    """Pontos do caminho mais curto pela cabeça entre dois lugares (ângulo, altura): é o cabelo penteado até o nó."""
    a, b = (f.lugar(*q) - f.c for q in (de, ate))
    ra, rb = np.linalg.norm(a), np.linalg.norm(b)
    a, b = a / ra, b / rb
    w = np.arccos(np.clip(a @ b, -1, 1))
    t = np.linspace(0, 1, n)[:, None]
    return (np.sin((1 - t) * w) * a + np.sin(t * w) * b) / np.sin(w) * (ra * (1 - t) + rb * t) + f.c


def eixo_da_mecha(f: Forma, m: dict, n: int):
    """Linha do meio da mecha, da raiz à ponta, em n + 1 pontos; e a distância andada (0 a 1).

    A mecha nasce em `raiz` (x, y vistos de cima) e passa pelos pontos de `via`: (ângulo, altura), ou ("x", x, altura) para
    marcar um ponto visto de frente. `solta` diz quanto ela se afasta do cabelo na raiz e em cada ponto.
    Com `arco` ela vai de um lugar a outro rente à cabeça. Com `pontos` (cm) ela não encosta na cabeça: é o rabo e a trança, e
    `meio` é a linha em volta da qual ela está, ponto a ponto. O terceiro valor é essa linha, ou None."""
    u = np.linspace(0, 1, 90)
    meio = None
    if "pontos" in m:
        p, no = passar(m["pontos"], u)
        meio = np.stack([np.interp(u, no, q) for q in np.asarray(m["meio"], float).T], 1)
    else:
        if "arco" in m:
            pts = _arco(f, *m["arco"])
        else:
            pts = [f.domo_em(np.array(m["raiz"], float))]
            for q in m["via"]:
                pts.append(f.lugar(float(f.az_de_x(q[1])), q[2]) if q[0] == "x" else f.lugar(*q))
        p, no = passar(pts, u)
        solta = curva(u, list(zip(np.linspace(0, 1, len(m["solta"])) if "arco" in m else no, m["solta"])))
        p = f.assentar(p, solta, m.get("cola", 0.0))
    passo = np.diff(p, axis=0)
    c = np.concatenate([[0], np.cumsum(np.linalg.norm(passo, axis=1))])
    c /= c[-1]
    d = normalizar(passo)                            # mais pontos onde a mecha dobra: o alto da cabeça e a ponta saem redondos
    dobra = np.concatenate([[0, 0], np.cumsum(np.arccos(np.clip((d[1:] * d[:-1]).sum(1), -1, 1)))])
    m_ = c * .55 + dobra / max(dobra[-1], 1e-6) * .45
    onde = np.linspace(0, 1, n + 1)
    em = lambda q: np.stack([np.interp(onde, m_, q[:, j]) for j in range(3)], 1)
    return em(p), np.interp(onde, m_, c), None if meio is None else em(meio)


def _fechar(v):
    """Faces e normais de uma fila de anéis (anéis, pontos, 3), com as duas pontas tampadas."""
    n, k = v.shape[0] - 1, v.shape[1]
    fs = []
    for i in range(n):
        for j in range(k):
            a_, b_, c_, d_ = i * k + j, i * k + (j + 1) % k, (i + 1) * k + (j + 1) % k, (i + 1) * k + j
            fs += [(a_, b_, c_), (a_, c_, d_)]
    fs += [(0, j + 1, j) for j in range(1, k - 1)] + [(n * k, n * k + j, n * k + j + 1) for j in range(1, k - 1)]
    fs = np.array(fs)
    meio = v.mean(1)
    v = v.reshape(-1, 3)
    tri = v[fs]
    fn = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
    if (fn * (tri.mean(1) - np.repeat(meio, k, 0)[fs[:, 0]])).sum() < 0:
        fs, fn = fs[:, ::-1], -fn
    nv = np.zeros_like(v)
    for q in range(3):
        np.add.at(nv, fs[:, q], fn)
    return v, fs, normalizar(nv)


def mecha(f: Forma, m: dict, sorte):
    n = m.get("n", 12)
    b, s, meio = eixo_da_mecha(f, m, n)
    t = normalizar(np.gradient(b, axis=0))
    fora = f.normal(b) if meio is None else normalizar(b - meio)
    lado = normalizar(np.cross(t, fora))
    fora = np.cross(lado, t)                         # a mecha é uma folha abaulada, em pé sobre o próprio caminho
    fino, raiz = m.get("fino", .45), m.get("raiz_larga", .40)
    w = m["largo"] * (raiz + (1 - raiz) * suave(0, .42, s)) * np.clip(1 - np.clip((s - fino) / (1.0 - fino), 0, 1) ** m.get("ponta", 1.8), .012, 1)
    alto = np.minimum(w * m.get("cheio", .42), .95)
    v = []
    for c, h in CORTE:                               # as beiradas descem até a cabeça: a mecha larga abraça a curva
        q = b + lado * (c * w)[:, None]
        r = np.maximum(np.hypot(*(b - f.c)[:, :2].T), 4.0)
        q = q + fora * (alto * h - np.minimum((c * w) ** 2 / (2 * r), .8) * m.get("abraca", 1.0))[:, None]
        v.append(q)
    v = np.stack(v, 1)                               # anel por anel
    u = s
    k = len(CORTE)
    v, fs, nv = _fechar(v)
    calma = f.normal(v) if meio is None else normalizar(v - np.repeat(meio, k, 0))
    normal = normalizar(calma * .56 + nv * .44)
    casa = sorte.integers(0, CASAS)                 # cada mecha usa uma das casas da textura, de borda a borda
    uv = np.stack([(casa + .5 + .47 * np.tile([q[0] for q in CORTE], n + 1)) / CASAS, altura_uv(f, v)], 1)
    return dict(nome="mecha", v=v, f=fs, uv=uv, mat=0, n=normal, caiu=np.repeat(u, k), anel=np.repeat(np.arange(n + 1) / n, k), dono=m)


def cordao(f: Forma, m: dict, sorte):
    """Mecha redonda sobre um caminho já pronto (trança, coque e a mecha que amarra): `caminho` e `meio` (n, 3), `grosso` (n, 2) =
    meia-largura e meia-altura em cada ponto. `fechado` emenda o fim no começo."""
    b, meio, w = (np.asarray(m[q], float) for q in ("caminho", "meio", "grosso"))
    t = normalizar((np.roll(b, -1, 0) - np.roll(b, 1, 0)) if m.get("fechado") else np.gradient(b, axis=0))
    lado = normalizar(np.cross(t, normalizar(b - meio)))
    fora = np.cross(lado, t)
    k = m.get("cantos", 7)
    a = np.linspace(0, 2 * PI, k, endpoint=False)
    v = b[:, None] + lado[:, None] * (np.cos(a) * w[:, :1])[..., None] + fora[:, None] * (np.sin(a) * w[:, 1:])[..., None]
    if m.get("fechado"):
        v = np.concatenate([v, v[:1]])
        meio = np.concatenate([meio, meio[:1]])
    n = len(v) - 1
    v, fs, nv = _fechar(v)
    if m.get("fechado"):
        fs = fs[: 2 * n * k]
        nv[:k] = nv[-k:] = normalizar(nv[:k] + nv[-k:])
    casa = sorte.integers(0, CASAS)
    uv = np.stack([(casa + .5 + .47 * np.tile(np.cos(a), n + 1)) / CASAS, altura_uv(f, v)], 1)
    return dict(nome="mecha", v=v, f=fs, uv=uv, mat=0, n=normalizar(normalizar(v - np.repeat(meio, k, 0)) * .35 + nv * .65),
                caiu=np.repeat(np.linspace(0, 1, n + 1), k), anel=np.repeat(np.arange(n + 1) / n, k), dono=m)


def altura_uv(f: Forma, v):
    """v do UV = onde o ponto está na cabeça (e não na mecha): o anel de brilho sai alinhado."""
    d = v - f.c
    ang = np.arctan2(d[..., 2], np.hypot(d[..., 0], d[..., 1])) / (PI / 2)
    return np.where(ang > 0, .60 + .39 * np.clip(ang, 0, 1), .60 * np.clip(1 + d[..., 2] / 52, 0.02, 1))


def touca(f: Forma, linha, solta=.12, dente=0.0, franjado=0.0, na=60, nz=12, lisa=False, calva=None):
    """Casca que cobre o couro até a linha do cabelo: lista (ângulo, altura) de 0 (testa) a pi (nuca). `calva`, no mesmo formato, é
    a altura acima da qual não há cabelo; onde ela fica abaixo da linha, não há casca nenhuma."""
    a = np.linspace(-PI, PI, na + 1)
    zl = curva(np.abs(a), linha)
    zl = zl + dente * suave(2.0, 2.3, np.abs(a)) * np.where(np.arange(na + 1) % 2, 1.0, -.6 - .5 * np.sin(np.arange(na + 1) * 1.7))   # nuca em pontas
    zl = zl + franjado * suave(1.12, .95, np.abs(a)) * np.where(np.arange(na + 1) % 2, .5, -.6 - .5 * np.sin(np.arange(na + 1) * 2.3))   # testa sem linha reta
    ts = np.linspace(0, 16, 500)
    fim, comeco = np.empty(na + 1), np.zeros(na + 1)
    zc = None if calva is None else curva(np.abs(a), calva)
    for i, (ai, zi) in enumerate(zip(a, zl)):
        z = casca(f.aneis, ai, ts)[:, 2]
        fim[i] = np.interp(-zi, -np.minimum.accumulate(z), ts)
        if zc is not None:
            comeco[i] = min(np.interp(-zc[i], -np.minimum.accumulate(z), ts), fim[i])
    vs, sol = [], []
    for k in np.linspace(0, 1, nz + 1):
        t = comeco + (fim - comeco) * k
        p = casca(f.aneis, a, t)
        if k == 0 and calva is None:
            p = np.broadcast_to(p.mean(0), p.shape)
        no_alto = f.assentar(p, solta, 1.0)
        rente = p + normal_da_casca(f.aneis, a, t) * .10
        q = suave(.62, .99, k) if calva is None else max(suave(.62, .99, k), suave(.30, .0, k))      # na calva, some também em cima
        if lisa:                                     # raspado: uma casca da grossura do fio, que afina até a beira
            no_alto, rente = p + normal_da_casca(f.aneis, a, t) * .36, p + normal_da_casca(f.aneis, a, t) * .09
        vs.append(no_alto * (1 - q) + rente * q)
    v = np.concatenate(vs)
    fs = []
    for k in range(nz):
        for i in range(na):
            p, q, r, s = k * (na + 1) + i, k * (na + 1) + i + 1, (k + 1) * (na + 1) + i + 1, (k + 1) * (na + 1) + i
            fs += [(p, q, r), (p, r, s)]
    fs = np.array(fs)
    if calva is not None:                            # onde não há cabelo os anéis se juntam: sem triângulo
        largo = np.tile(fim - comeco, nz + 1)
        fs = fs[(largo[fs] > .05).all(1)]
    tri = v[fs]
    fn = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
    if (fn * (tri.mean(1) - f.c)).sum() < 0:
        fs = fs[:, ::-1]
    n = f.normal(v)
    uv = np.stack([.5 + np.tile(a, nz + 1) / PI * .46, altura_uv(f, v)], 1)
    if lisa:                                         # cabelo raspado: sem desenho de mecha e sem o anel de brilho
        uv = np.stack([(4.5 + np.tile(a, nz + 1) / PI * .30) / CASAS, np.clip(uv[:, 1] * .5 + .15, .3, .66)], 1)
    return dict(nome="touca", v=v, f=fs, uv=uv, mat=0, n=n, caiu=np.zeros(len(v)), anel=np.zeros(len(v)), dono={})


def montar(p, r, nome):
    d = PENTEADOS[nome](p)
    f = Forma(r.ref["aneis"], d["volume"], d.get("perfil", ((-60, 0), (30, 0))))
    sorte = np.random.default_rng(d.get("semente", 7))
    partes = [touca(f, d["linha"], d.get("solta_da_touca", .12), d.get("dente", 0.0), d.get("franjado", 0.0), **d.get("touca", {}))]
    partes += [(cordao if "caminho" in m else mecha)(f, m, sorte) for m in d["mechas"]]
    return partes, d["mechas"]


def ossos(p, r, nome):
    """Ossos de balanço (vazio nos cabelos curtos) e o peso de cada mecha."""
    d = PENTEADOS[nome](p)
    f = Forma(r.ref["aneis"], d["volume"], d.get("perfil", ((-60, 0), (30, 0))))
    correntes = d.get("correntes", [])
    extras, guias = [], []
    for i, c in enumerate(correntes):
        pai = "Head"
        livre = "pontos" in c                       # rabo e trança: a corrente segue a linha deles
        pts = np.array(c["pontos"], float) if livre else [np.append(f.c[:2] + c["raio"] * np.array([np.sin(c["para"]), np.cos(c["para"])]), z) for z in c["alturas"]]
        nomes = []
        for k in range(len(pts) - 1):
            n = f"Cabelo_{i + 1}_{k + 1}"
            extras.append((n, pai, tuple(pts[k]), tuple(pts[k + 1])))
            nomes.append(n)
            pai = n
        fim = pts[-1] + (pts[-1] - pts[-2]) * .4
        extras.append((f"Cabelo_{i + 1}_ponta", pai, tuple(pts[-1]), tuple(fim)))     # só marca o fim da corrente: sem peso
        guias.append((pts, None, nomes) if livre else (c["para"], c["alturas"], nomes))

    def peso(q):
        n = len(q["v"])
        if not guias or q["nome"] == "touca":
            return "Head"
        if guias[0][1] is None:                     # só o que é do rabo balança, cada um com a sua corrente
            i = q["dono"].get("corrente")
            return "Head" if i is None else _peso_na_linha(q["v"], guias[i][0], guias[i][2])
        z = q["v"][:, 2]
        az = np.arctan2(q["v"][:, 0] - f.c[0], q["v"][:, 1] - f.c[1])
        perto = [np.exp(-((((az - g[0] + PI) % (2 * PI) - PI) / .42) ** 2)) + 1e-6 for g in guias]
        soma = sum(perto)
        w = {"Head": np.zeros(n)}
        for (_, alt, nomes), k in zip(guias, perto):
            k = k / soma
            resto = np.ones(n)
            for j, nome_ in enumerate(nomes):       # cada osso assume de sua cabeça para baixo, com 5 cm de passagem
                daqui = suave(alt[j] + 2.0, alt[j] - 3.0, z)
                if j == 0:
                    w["Head"] += k * (1 - daqui)
                    resto = daqui
                    w[nome_] = k * resto
                else:
                    w[nomes[j - 1]] = w[nomes[j - 1]] - k * resto * daqui
                    w[nome_] = k * resto * daqui
                    resto = resto * daqui
        tudo = np.stack(list(w.values()))
        corte = np.sort(tudo, 0)[-4] if len(tudo) > 4 else 0
        tudo = np.where(tudo >= corte, tudo, 0)
        tudo /= tudo.sum(0)
        return dict(zip(w, tudo))

    return dict(extras=extras, peso=peso, correntes=guias)


def _peso_na_linha(v, pts, nomes):
    """Cada osso assume do seu começo para a frente ao longo da linha `pts`, com passagem macia. Antes do primeiro, a cabeça."""
    passo = np.diff(pts, axis=0)
    comp = np.linalg.norm(passo, axis=1)
    comeco = np.concatenate([[0], np.cumsum(comp)])
    t = np.clip(np.einsum("nkj,kj->nk", v[:, None] - pts[None, :-1], passo) / comp**2, 0, 1)
    longe = np.linalg.norm(v[:, None] - (pts[None, :-1] + t[..., None] * passo), axis=2)
    qual = longe.argmin(1)
    onde = comeco[qual] + t[np.arange(len(v)), qual] * comp[qual]
    resto, w = np.ones(len(v)), {}
    for j, nome in reversed(list(enumerate(nomes))):
        meia = .30 * min(comp[max(j - 1, 0)], comp[j])
        daqui = suave(comeco[j] - meia, comeco[j] + meia, onde) if j else suave(0, meia * 2, onde)
        w[nome] = resto * daqui
        resto = resto * (1 - daqui)
    w["Head"] = resto
    return w


# Os traços que mudam a largura do rosto levam o cabelo junto (medidas.TRACOS). A feição é feita desses mesmos traços: o quanto de cada
# um vai na ficha do rosto (largura_da_feicao) e o plugin soma ao que a receita pede (montador.gd).
LEVAM_O_CABELO = ("rosto_macas", "rosto_fino", "rosto_mandibula")


def largura_da_feicao(sexo, feicao):
    tracos = medidas.FEICOES[sexo][feicao].get("tracos", {})
    return {t: tracos[t] for t in LEVAM_O_CABELO if t in tracos}


def acompanha(nome):
    """Os três primeiros penteados não seguem o rosto: há receitas com eles, e receita antiga não muda."""
    return nome not in penteados.LISTA


def acompanhar(r, v, traco):
    """Quanto cada ponto do cabelo (cm, espaço da cabeça) anda por unidade do traço: o mesmo que a pele que está atrás dele.
    Abaixo do queixo e longe da cabeça o movimento morre aos poucos."""
    centro = np.array([0, -1.45])
    pele = r.montar()[0]["v"]
    anda = (r.montar({traco: 1.0})[0]["v"] - r.montar({traco: -1.0})[0]["v"]) / 2
    perto = pele[:, 2] > .5
    lugar = lambda q, z: np.stack([np.arctan2(q[:, 0], q[:, 1] - centro[1]) * 7.5, z], 1)      # em cm: volta e altura
    a, b = lugar(v, np.maximum(v[:, 2], 2.0)), lugar(pele[perto], pele[perto, 2])
    d2 = ((a[:, None] - b[None]) ** 2).sum(2)
    k = np.exp(-(d2 - d2.min(1, keepdims=True)) / .7**2)
    d = (k @ anda[perto]) / k.sum(1, keepdims=True)
    fora = np.hypot(v[:, 0], v[:, 1] - centro[1])
    d *= (suave(-9.0, 1.5, v[:, 2]) * suave(17.0, 11.0, fora))[:, None]
    d[:, 2] = 0.0                                   # o cabelo abre e fecha; não sobe nem desce
    return d


def molas(ext, dados, p):
    """Balanço do VRM 1.0: cada corrente é uma mola, com a cabeça, o pescoço e as costas como obstáculo."""
    if not dados["extras"]:
        return
    sb = ext.spring_bone1
    bolas = [("Head", (0, .115, .012), .098), ("Neck", (0, .03, 0), .055), ("UpperChest", (0, .03, .0), .115)]
    grupo = sb.collider_groups.add()
    grupo.vrm_name = "corpo"
    for osso, onde, raio in bolas:
        q = sb.colliders.add()
        q.node.bone_name = osso
        q.shape_type = "Sphere"
        q.shape.sphere.offset = onde
        q.shape.sphere.radius = raio
        grupo.colliders.add().collider_name = q.name
    for i, (_, _, nomes) in enumerate(dados["correntes"]):
        m = sb.springs.add()
        m.vrm_name = f"Cabelo_{i + 1}"
        m.collider_groups.add().collider_group_name = grupo.name
        for n in [*nomes, f"Cabelo_{i + 1}_ponta"]:
            j = m.joints.add()
            j.node.bone_name = n
            j.hit_radius, j.stiffness, j.gravity_power, j.drag_force = .018, 1.1, .10, .45


def textura(largura: int = 1024, altura: int = 1024) -> np.ndarray:
    """Quase cinza: 16 mechas lado a lado, com fios finos, borda e raiz mais escuras e o anel de brilho recortado."""
    r = np.random.default_rng(11)
    x = np.arange(largura)
    ruido = lambda passo: np.interp(x, np.arange(0, largura + passo, passo), r.uniform(-1, 1, len(np.arange(0, largura + passo, passo))))[None]
    fino, medio = ruido(4), ruido(11)
    casa = (x * CASAS // largura)
    c = ((x + .5) * CASAS / largura % 1 * 2 - 1)[None]                   # -1 a 1 dentro da mecha
    por_casa = lambda a, b: r.uniform(a, b, CASAS)[casa][None]
    v = ((np.arange(altura) + .5) / altura)[:, None]
    tom = .805 + por_casa(-.055, .055) + .014 * fino + .022 * medio
    tom = tom - .10 * suave(.93, 1.0, v) - .075 * suave(.42, .10, v)
    tom = tom - .17 * suave(.50, 1.0, np.abs(c)) - .05 * suave(.45, .95, medio) - .045 * suave(.55, .9, fino)
    meio = .752 + por_casa(-.012, .012) - .030 * c**2 + .006 * medio + .004 * fino
    alt = por_casa(.020, .032) * (1 - .55 * c**2)
    brilho = suave(1.12, .80, np.abs(v - meio) / alt) * suave(.98, .82, np.abs(c)) * suave(-.95, -.55, medio)
    meio2 = meio - .052
    brilho2 = suave(1.2, .7, np.abs(v - meio2) / .007) * suave(.85, .60, np.abs(c)) * suave(-.1, .4, medio) * .6
    b = np.clip(brilho + brilho2, 0, 1)[..., None]
    cor = np.repeat(np.broadcast_to(tom, (altura, largura))[..., None], 3, 2)
    cor = cor + (np.array([1.0, .99, .965]) - cor) * b * .92
    return np.concatenate([np.clip(cor, 0, 1), np.ones((altura, largura, 1))], 2)
