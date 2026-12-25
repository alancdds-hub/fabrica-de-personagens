"""Cabelos da base própria (só contas, sem Blender).

Um cabelo é uma casca, que cobre o couro até a linha do cabelo, mais camadas de mechas. Cada mecha nasce na risca ou no
redemoinho, escorre pelo alto da cabeça (vista de cima, em linha reta ou curva) e, passada a parte mais larga, cai. O corte
dela é abaulado e acompanha a curva da cabeça; a ponta afina. A luz vê uma cabeça lisa com um pouco de cada mecha, e assim
a sombra não vira listra dura. O brilho é um anel na textura, na mesma altura em todas as mechas.

Os penteados estão em penteados.py. Medidas em cm, no espaço da cabeça (superficie.py).
"""
from __future__ import annotations

import numpy as np

from penteados import LISTA, PENTEADOS
from superficie import PI, casca, curva, normal_da_casca, normalizar, suave

M = 2.15                                            # quanto o alto da cabeça é cheio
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


def eixo_da_mecha(f: Forma, m: dict, n: int):
    """Linha do meio da mecha, de raiz a ponta, em n + 1 pontos igualmente espaçados; e quanto cada um já caiu (0 a 1)."""
    q0 = np.array(m["raiz"], float)
    a1, z1 = m["para"], m["ate"]
    q1 = f.c[:2] + f.raio(np.array(a1)) * np.array([np.sin(a1), np.cos(a1)])
    d = q1 - q0
    qc = (q0 + q1) / 2 + np.array([-d[1], d[0]]) * m.get("curva", 0.0)
    s = np.linspace(0, 1, 70)[:, None]
    xy = (1 - s) ** 2 * q0 + 2 * s * (1 - s) * qc + s**2 * q1
    domo = f.domo_em(xy)
    if z1 >= f.c[2] - .4:                            # mecha curta: acaba ainda em cima
        domo = domo[: max(8, int((domo[:, 2] > z1).sum()))]
        p, caiu = domo, np.zeros(len(domo))
    else:
        z = np.linspace(f.c[2], z1, 60)[1:]
        u = (f.c[2] - z) / (f.c[2] - z1)
        giro = np.clip(m.get("giro", 0.0), -.075 * (f.c[2] - z1), .075 * (f.c[2] - z1))      # mecha curta não vira gancho
        az = a1 + giro * u**1.15 + m.get("onda", 0.0) * np.sin(u * m.get("voltas", 2.0) * 2 * PI + m.get("fase", 0.0)) * suave(0, .35, u) / 9.0
        r = f.raio(az)
        p = np.concatenate([domo, np.stack([f.c[0] + r * np.sin(az), f.c[1] + r * np.cos(az), z], 1)])
        caiu = np.concatenate([np.zeros(len(domo)), u])
    passo = np.diff(p, axis=0)
    c = np.concatenate([[0], np.cumsum(np.linalg.norm(passo, axis=1))])
    c /= c[-1]
    d = normalizar(passo)                            # mais pontos onde a mecha dobra: o alto da cabeça sai redondo
    dobra = np.concatenate([[0, 0], np.cumsum(np.arccos(np.clip((d[1:] * d[:-1]).sum(1), -1, 1)))])
    m_ = c * .45 + dobra / max(dobra[-1], 1e-6) * .55
    onde = np.linspace(0, 1, n + 1)
    return np.stack([np.interp(onde, m_, p[:, k]) for k in range(3)], 1), np.interp(onde, m_, caiu), np.interp(onde, m_, c)


def mecha(f: Forma, m: dict, sorte):
    n = m.get("n", 9)
    b, u, s = eixo_da_mecha(f, m, n)
    cola = m.get("cola", 0.0)
    t = normalizar(np.gradient(b, axis=0))
    fora = f.normal(b)
    lado = normalizar(np.cross(t, fora))
    # a mecha não é reta: um S leve no comprimento e a ponta que vira para um lado
    desvio = m.get("vira", 0.0) * s**2.6 + m.get("ginga", 0.0) * np.sin(2 * PI * (s * m.get("ondas", 1.0) + m.get("fase2", 0.0))) * suave(.25, .8, s)
    if np.abs(desvio).max() > 1e-6:
        b = f.assentar(b + lado * desvio[:, None], 0.0, cola)
        t = normalizar(np.gradient(b, axis=0))
        fora = f.normal(b)
        lado = normalizar(np.cross(t, fora))
    fino = m.get("fino", .52)
    w = m["largo"] * (m.get("raiz_larga", .45) + (1 - m.get("raiz_larga", .45)) * suave(0, .38, s)) * np.clip(1 - np.clip((s - fino) / (1.0 - fino), 0, 1) ** 1.7, .015, 1)
    alto = np.minimum(w * m.get("cheio", .36), .75)
    solta = curva(s, [(0, m.get("solta", (0, .3, .2))[0]), (.45, m.get("solta", (0, .3, .2))[1]), (1, m.get("solta", (0, .3, .2))[2])])
    v = []
    for c, h in CORTE:
        q = f.assentar(b + lado * (c * w)[:, None], solta + alto * h, cola)
        v.append(q)
    v = np.stack(v, 1)                               # anel por anel
    # depois de assentada: a ponta abre, entra ou vai para o lado
    e = u if u[-1] > 0 else suave(.5, 1, s)
    radial = normalizar((v.mean(1) - f.c) * [1, 1, 0])
    v += (radial * (m.get("abre", 0.0) * e**2)[:, None] + np.array(m.get("puxa", (0, 0, 0)), float) * (suave(.35, 1, s) ** 1.3)[:, None])[:, None]
    k = len(CORTE)
    fs = []
    for i in range(n):
        for j in range(k):
            a_, b_, c_, d_ = i * k + j, i * k + (j + 1) % k, (i + 1) * k + (j + 1) % k, (i + 1) * k + j
            fs += [(a_, b_, c_), (a_, c_, d_)]
    fs += [(0, j + 1, j) for j in range(1, k - 1)] + [(n * k, n * k + j, n * k + j + 1) for j in range(1, k - 1)]
    fs = np.array(fs)
    v = v.reshape(-1, 3)
    tri = v[fs]
    fn = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
    if (fn * (tri.mean(1) - np.repeat(v.reshape(n + 1, k, 3).mean(1), k, 0)[fs[:, 0]])).sum() < 0:
        fs, fn = fs[:, ::-1], -fn
    nv = np.zeros_like(v)
    for q in range(3):
        np.add.at(nv, fs[:, q], fn)
    nv = normalizar(nv)
    calma = f.normal(v)
    normal = normalizar(calma * .64 + nv * .36)
    casa = sorte.integers(0, CASAS)                 # cada mecha usa uma das casas da textura, de borda a borda
    uv = np.stack([(casa + .5 + .47 * np.tile([q[0] for q in CORTE], n + 1)) / CASAS, altura_uv(f, v)], 1)
    return dict(nome="mecha", v=v, f=fs, uv=uv, mat=0, n=normal, caiu=np.repeat(u, k), para=m["para"], anel=np.repeat(np.arange(n + 1) / n, k), dono=m)


def altura_uv(f: Forma, v):
    """v do UV = onde o ponto está na cabeça (e não na mecha): o anel de brilho sai alinhado."""
    d = v - f.c
    ang = np.arctan2(d[..., 2], np.hypot(d[..., 0], d[..., 1])) / (PI / 2)
    return np.where(ang > 0, .60 + .39 * np.clip(ang, 0, 1), .60 * np.clip(1 + d[..., 2] / 52, 0.02, 1))


def touca(f: Forma, linha, solta=.12, dente=0.0, franjado=0.0, na=60, nz=12):
    """Casca que cobre o couro até a linha do cabelo: lista (ângulo, altura) de 0 (testa) a pi (nuca)."""
    a = np.linspace(-PI, PI, na + 1)
    zl = curva(np.abs(a), linha)
    zl = zl + dente * suave(2.0, 2.3, np.abs(a)) * np.where(np.arange(na + 1) % 2, 1.0, -.6 - .5 * np.sin(np.arange(na + 1) * 1.7))   # nuca em pontas
    zl = zl + franjado * suave(1.12, .95, np.abs(a)) * np.where(np.arange(na + 1) % 2, .5, -.6 - .5 * np.sin(np.arange(na + 1) * 2.3))   # testa sem linha reta
    ts = np.linspace(0, 16, 500)
    fim = np.empty(na + 1)
    for i, (ai, zi) in enumerate(zip(a, zl)):
        z = casca(f.aneis, ai, ts)[:, 2]
        fim[i] = np.interp(-zi, -np.minimum.accumulate(z), ts)
    vs, sol = [], []
    for k in np.linspace(0, 1, nz + 1):
        t = fim * k
        p = casca(f.aneis, a, t)
        if k == 0:
            p = np.broadcast_to(p.mean(0), p.shape)
        no_alto = f.assentar(p, solta, 1.0)
        rente = p + normal_da_casca(f.aneis, a, t) * .10
        q = suave(.62, .99, k)
        vs.append(no_alto * (1 - q) + rente * q)
    v = np.concatenate(vs)
    fs = []
    for k in range(nz):
        for i in range(na):
            p, q, r, s = k * (na + 1) + i, k * (na + 1) + i + 1, (k + 1) * (na + 1) + i + 1, (k + 1) * (na + 1) + i
            fs += [(p, q, r), (p, r, s)]
    fs = np.array(fs)
    tri = v[fs]
    fn = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
    if (fn * (tri.mean(1) - f.c)).sum() < 0:
        fs = fs[:, ::-1]
    n = f.normal(v)
    uv = np.stack([.5 + np.tile(a, nz + 1) / PI * .46, altura_uv(f, v)], 1)
    return dict(nome="touca", v=v, f=fs, uv=uv, mat=0, n=n, caiu=np.zeros(len(v)), para=0, anel=np.zeros(len(v)), dono={})


def montar(p, r, nome):
    d = PENTEADOS[nome](p)
    f = Forma(r.ref["aneis"], d["volume"], d.get("perfil", ((-60, 0), (30, 0))))
    sorte = np.random.default_rng(d.get("semente", 7))
    partes = [touca(f, d["linha"], d.get("solta_da_touca", .12), d.get("dente", 0.0), d.get("franjado", 0.0))] + [mecha(f, m, sorte) for m in d["mechas"]]
    return partes, d["mechas"]


def ossos(p, r, nome):
    """Ossos de balanço (vazio nos cabelos curtos) e o peso de cada mecha."""
    d = PENTEADOS[nome](p)
    f = Forma(r.ref["aneis"], d["volume"], d.get("perfil", ((-60, 0), (30, 0))))
    correntes = d.get("correntes", [])
    extras, guias = [], []
    for i, c in enumerate(correntes):
        pai = "Head"
        pts = [np.append(f.c[:2] + c["raio"] * np.array([np.sin(c["para"]), np.cos(c["para"])]), z) for z in c["alturas"]]
        nomes = []
        for k in range(len(pts) - 1):
            n = f"Cabelo_{i + 1}_{k + 1}"
            extras.append((n, pai, tuple(pts[k]), tuple(pts[k + 1])))
            nomes.append(n)
            pai = n
        fim = pts[-1] + (pts[-1] - pts[-2]) * .4
        extras.append((f"Cabelo_{i + 1}_ponta", pai, tuple(pts[-1]), tuple(fim)))     # só marca o fim da corrente: sem peso
        guias.append((c["para"], c["alturas"], nomes))

    def peso(q):
        n = len(q["v"])
        if not guias or q["nome"] == "touca":
            return "Head"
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
    tom = .800 + por_casa(-.025, .025) + .014 * fino + .022 * medio
    tom = tom - .10 * suave(.93, 1.0, v) - .075 * suave(.42, .10, v)
    tom = tom - .10 * suave(.55, 1.0, np.abs(c)) - .05 * suave(.45, .95, medio) - .045 * suave(.55, .9, fino)
    meio = .752 + por_casa(-.012, .012) - .030 * c**2 + .006 * medio + .004 * fino
    alt = por_casa(.020, .032) * (1 - .55 * c**2)
    brilho = suave(1.12, .80, np.abs(v - meio) / alt) * suave(.98, .82, np.abs(c)) * suave(-.95, -.55, medio)
    meio2 = meio - .052
    brilho2 = suave(1.2, .7, np.abs(v - meio2) / .007) * suave(.85, .60, np.abs(c)) * suave(-.1, .4, medio) * .6
    b = np.clip(brilho + brilho2, 0, 1)[..., None]
    cor = np.repeat(np.broadcast_to(tom, (altura, largura))[..., None], 3, 2)
    cor = cor + (np.array([1.0, .99, .965]) - cor) * b * .92
    return np.concatenate([np.clip(cor, 0, 1), np.ones((altura, largura, 1))], 2)
