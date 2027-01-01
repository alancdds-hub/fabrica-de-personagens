"""A roupa de vila, o sapato, a faixa e a roupa de treino, por contas, em cima das grades do nosso corpo (sem Blender e sem abrir arquivo).

Cada peça nasce das linhas e colunas do corpo, levada para `folga` cm acima da pele (`Corpo.assentar`), esticada onde o pano não
acompanha a pele (entre os seios, na virilha) e com beira virada para dentro. As formas do corpo usam a mesma conta
(formas_corpo.py) e os pesos também (pesos.py): a roupa engorda e dobra junto. A peça diz que pele ela esconde.
"""
from __future__ import annotations

import numpy as np

import pesos
from corpo import N, NP, PI, Costura, normais_da_malha
from corpo import BRACO_X, FURO, UV
from superficie import curva, normalizar, suave

ANG = 2 * PI * np.arange(N) / N
COLUNA = np.minimum(np.arange(N), N - np.arange(N))          # distância da coluna à do meio da frente


def volta(x):
    """Em que volta do braço (com decimais) fica o lugar x, nas medidas da mulher."""
    return float(np.interp(x, [6.0, *BRACO_X], range(len(BRACO_X) + 1)))


VOLTAS = [*range(1, len(BRACO_X) + 1)]


class Peca(Costura):
    def __init__(self, k, nome, encaixe):
        super().__init__()
        self.k, self.nome, self.encaixe = k, nome, encaixe
        self.saia = []                                        # pontos de saia: pesam entre as duas pernas
        self.firme = {}                                       # ponto -> quanto do peso do braço vai para o peito (cava sem manga)
        self.do_corpo = {}                                    # ponto -> o da pele de onde ele veio (luva): pesa igual a ele
        self.virados = set()                                  # pedaços copiados da pele, que já olham para fora
        self.esconde = np.zeros(len(k.v), bool)
        self.nk = k.normais()
        self.menor = []                                       # folga mínima de cada ponto, para esticar sem entrar no corpo

    # ------------------------------------------------------------ pontos
    def novos(self, p, minimo=-9.0):
        minimo = np.broadcast_to(minimo, len(p))
        self.menor += list(minimo)
        return np.array([self._novo(q) for q in p])

    @staticmethod
    def entre(grade, r):
        """Linha r (com decimais) de uma grade do corpo: índices de cima, de baixo e a mistura."""
        a = int(np.floor(r + 1e-9))
        a = min(a, len(grade) - 1)
        return grade[a], grade[min(a + 1, len(grade) - 1)], r - a

    def linha(self, grade, r, folga):
        """Pontos da linha r do corpo, a `folga` cm da pele. r e folga podem mudar por coluna."""
        n = grade.shape[1]
        r, folga = np.broadcast_to(r, n).astype(float), np.broadcast_to(folga, n).astype(float)
        p = np.full((n, 3), np.nan)
        for c in range(n):
            a, b, u = self.entre(grade[:, c], r[c])
            if a >= 0 and (b >= 0 or u < 1e-6):
                p[c] = self.k.v[a] + ((self.k.v[b] - self.k.v[a]) * u if b >= 0 else 0)
        ok = ~np.isnan(p[:, 0])
        p[ok] = self.k.assentar(p[ok], 8, folga[ok])
        return p, folga

    def tronco(self, linhas, folga, gola=None, barra=None):
        """Grade do tronco. `gola` e `barra`: linha onde a peça começa e acaba, por coluna."""
        g = []
        for r in linhas:
            rc = np.full(N, float(r))
            if gola is not None:
                rc = np.maximum(rc, gola)
            if barra is not None:
                rc = np.minimum(rc, barra)
            p, f = self.linha(self.k.T, rc, folga(rc, COLUNA) if callable(folga) else folga)
            ok = ~np.isnan(p[:, 0])
            i = np.full(N, -1)
            i[ok] = self.novos(p[ok], f[ok] * .85)
            g.append(i)
        return np.array(g)

    def furo(self, linhas):
        a, b = [list(linhas).index(q) for q in FURO[:2]]
        return lambda r, c: a <= r < b and (FURO[2] <= c < FURO[3] or FURO[2] <= N - 1 - c < FURO[3])

    def beira_do_furo(self, g, linhas, s):
        """A volta do braço numa grade do tronco, na mesma ordem das voltas do braço do corpo."""
        a, b = [list(linhas).index(q) for q in FURO[:2]]
        c0, c1 = FURO[2:]
        volta = [(a, c) for c in range(c0, c1)] + [(r, c1) for r in range(a, b)] + [(b, c) for c in range(c1, c0, -1)] + [(r, c0) for r in range(b, a, -1)]
        return np.array([g[r, c if s == 1 else N - c] for r, c in volta])

    def tubo(self, grade, voltas, folga, desce=0.0):
        """Voltas de manga, de calça ou de cano. `folga` por volta."""
        g = []
        for r, f in zip(voltas, folga):
            p, f = self.linha(grade, r, f)
            p[:, 2] -= desce * f
            g.append(self.novos(p, np.maximum(f * .8, .2)))
        return np.array(g)

    def beira(self, volta, anda, folga=None):
        """Vira a beira para dentro: mais uma volta, andando `anda` (x para longe do meio, y, z)."""
        p = np.array([self.v[i] for i in volta])
        n = normalizar(self.k.rumo(p))
        q = p - n * (folga if folga is not None else .35) + np.array(anda) * np.stack([np.sign(p[:, 0]), np.ones(len(p)), np.ones(len(p))], 1)
        return self.novos(q)

    def esticar(self, quais, viz_de, vezes=10, forca=.5):
        """O pano não entra nas reentrâncias: alisa os pontos e devolve para fora quem chegou perto demais da pele."""
        viz = {int(i): set() for i in quais}
        for g, fecha in viz_de:
            n = g.shape[1]
            for r in range(len(g)):
                for c in range(n):
                    for rr, cc in ((r, (c + 1) % n if fecha or c + 1 < n else -1), (r + 1, c)):
                        if rr < len(g) and cc >= 0 and g[r, c] >= 0 and g[rr, cc] >= 0:
                            a, b = int(g[r, c]), int(g[rr, cc])
                            if a in viz:
                                viz[a].add(b)
                            if b in viz:
                                viz[b].add(a)
        ids = np.array([i for i in viz if len(viz[i]) > 2])
        lista = [sorted(viz[i]) for i in ids]
        v = np.array(self.v)
        minimo = np.array(self.menor)[ids]
        for _ in range(vezes):
            n = normalizar(self.k.rumo(v[ids]))                # só para fora: enche o vão e não achata o que é redondo
            sai = np.maximum(((np.array([v[q].mean(0) for q in lista]) - v[ids]) * n).sum(1), 0)
            v[ids] += n * np.maximum(sai * forca, minimo - self.k.campo(v[ids]))[:, None]
        self.v = list(v)

    def dentro_da_pele(self, linhas=None, braco=None, perna=None, gola=None):
        """Marca a pele que a peça cobre: linhas do tronco, voltas dos braços e das pernas (de, até)."""
        k = self.k
        if linhas:
            for r in range(len(k.T)):
                for c in range(N):
                    if linhas[0] <= r <= linhas[1] and k.T[r, c] >= 0 and (gola is None or r >= gola[c] + 1.0):
                        self.esconde[k.T[r, c]] = True
        for faixa, g in ((braco, k.B), (perna, k.P)):
            if faixa:
                for s in (1, -1):
                    self.esconde[g[s][faixa[0]:faixa[1] + 1].ravel()] = True

    # ------------------------------------------------------------ fechar a peça
    def pronta(self):
        self.v = np.array(self.v)
        self.tri, self.uvt, self.parte = np.array(self.tri), np.array(self.uvt), np.array(self.parte)
        area = np.linalg.norm(np.cross(self.v[self.tri[:, 1]] - self.v[self.tri[:, 0]], self.v[self.tri[:, 2]] - self.v[self.tri[:, 0]]), axis=1)
        bom = area > 1e-3
        self.tri, self.uvt, self.parte, remendo = self.tri[bom], self.uvt[bom], self.parte[bom], np.array(self.remendo)[bom]
        v, t = self.v, self.tri
        c = v[t].mean(1)
        n = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
        fora = self.k.rumo(c)
        baixo = c[:, 2] < self.k.m["juntas"]["tornozelo"][2]
        fora[baixo] = c[baixo] - np.stack([np.sign(c[baixo, 0]) * self.k.m["juntas"]["tornozelo"][0], np.clip(c[baixo, 1], -1, 11), 0 * c[baixo, 0] + 2.2], 1)
        voto = np.zeros(remendo.max() + 1)
        np.add.at(voto, remendo, (n * fora).sum(1))
        voto[list(self.virados)] = 1
        vira = voto[remendo] < 0
        self.tri[vira], self.uvt[vira] = self.tri[vira][:, ::-1], self.uvt[vira][:, ::-1]
        # só os pontos usados
        usados = np.unique(self.tri)
        novo = np.full(len(v), -1)
        novo[usados] = np.arange(len(usados))
        self.v, self.tri = v[usados], novo[self.tri]
        self.eh_saia = np.isin(usados, self.saia)
        self.pele = np.array([self.do_corpo.get(int(i), -1) for i in usados])
        self.parado = np.array([self.firme.get(int(i), 0.0) for i in usados])
        self.quadril = np.full(len(usados), -1)               # de cada ponto de saia, o da mesma coluna na altura do quadril
        s = np.nonzero(self.eh_saia)[0]
        if len(s):
            ang = np.arctan2(self.v[s, 0], self.v[s, 1])
            alto = s[np.abs(self.v[s, 2] - self.k.m["juntas"]["quadril"][2]) < 2.5]
            dif = np.abs((ang[:, None] - np.arctan2(self.v[alto, 0], self.v[alto, 1])[None] + PI) % (2 * PI) - PI)
            self.quadril[s] = alto[dif.argmin(1)]
        self.n = normais_da_malha(self.v, self.tri, 2)
        self.w = self.pesar()
        for m in self.mapas:                                  # para a pintura saber como o pano está virado
            m["n"] = np.where(m["g"][..., None] >= 0, self.n[np.maximum(novo[m["g"]], 0)], [0, 0, 1.0])
        return self

    def pesar(self):
        w = pesos.do_lugar(self.v, self.k.m, bota=self.encaixe == "calcado" and not self.nome.startswith("treino"))
        if self.eh_saia.any():
            s = pesos.do_lugar(self.v, self.k.m, saia=True)
            for o in set(w) | set(s):
                a, b = w.get(o, np.zeros(len(self.v))), s.get(o, np.zeros(len(self.v)))
                w[o] = np.where(self.eh_saia, b, a)
        for l in ("Left", "Right"):
            passa = w.get(l + "UpperArm", np.zeros(len(self.v))) * self.parado
            w[l + "UpperArm"] = w.get(l + "UpperArm", np.zeros(len(self.v))) - passa
            w["UpperChest"] = w.get("UpperChest", np.zeros(len(self.v))) + passa
        if self.do_corpo:
            da_pele = pesos.do_corpo(self.k)
            for o in set(w) | set(da_pele):
                w[o] = np.where(self.pele >= 0, da_pele[o][self.pele] if o in da_pele else 0.0, w.get(o, np.zeros(len(self.v))))
        return w


# ---------------------------------------------------------------- pedaços que as peças dividem
def saia(q: Peca, topo, z0, z1, meia, frente, tras, linhas=7, onda=.8, folga=1.0, forma=1.0):
    """Roda de saia, da volta `topo` até a altura z1; aberta em `meia`, `frente` e `tras` na barra, com ondas."""
    p0 = np.array([q.v[i] for i in topo])
    g = [topo]
    cy = q.k.m["juntas"]["quadril"][1] - .3
    # reparte as colunas pelo comprimento da barra, e não pelo ângulo
    barra = np.stack([meia * np.sin(ANG), cy + np.where(np.cos(ANG) > 0, frente - cy, cy - tras) * np.cos(ANG)], 1)
    antes = p0[:, :2]
    for i in range(1, linhas + 1):
        u = i / linhas
        z = p0[:, 2] + (z1 - p0[:, 2]) * u
        # da linha de cima, reto para a barra: o que o quadril empurrou para fora o pano não desfaz, e não abre dobra embaixo
        xy = antes + (barra - antes) * (1 - (1 - u) ** forma if i == 1 else 1 / (linhas - i + 1))
        o = np.stack([np.sin(ANG), np.cos(ANG)], 1) * (onda * np.cos(ANG * 8) * suave(.15, 1, u))[:, None]
        p = np.concatenate([xy + o, z[:, None]], 1)
        for _ in range(6):                                   # nunca por dentro da coxa nem do quadril
            f = q.k.campo(p)
            d = q.k.rumo(p) * [1, 1, 0]
            p += normalizar(d) * np.clip(folga - f, 0, 2)[:, None]
        antes = p[:, :2] - o
        g.append(q.novos(p, folga))
    q.saia += [int(i) for linha in g[1:] for i in linha]
    return np.array(g)


def sola(q: Peca, s, volta, ret, alto=1.3, sai=.45):
    """Beirada da sola e o fundo, na altura do chão."""
    p = np.array([q.v[i] for i in volta])
    meio = p.mean(0)
    n = normalizar((p - meio) * [1, 1, 0] * [1.8, .8, 0])
    a = np.concatenate([p[:, :2], np.full((NP, 1), alto)], 1)
    voltas = [volta] + [q.novos(np.concatenate([a[:, :2] + n[:, :2] * f, np.full((NP, 1), z)], 1)) for f, z in ((sai, alto), (sai, .25), (sai - .25, 0.0))]
    q._grade(np.array(voltas), q.encaixe, ret, 18, nome="sola")
    q.n_remendo += 1
    base = voltas[-1]
    canto = lambda i: q._no(ret, .5, .02)
    for k in range(10):
        t = (base[(3 + k) % NP], base[(3 + k + 1) % NP], base[(3 - k - 1) % NP], base[(3 - k) % NP])
        u = list(dict.fromkeys(t))
        if len(u) == 4:
            q._quad(t, [canto(i) for i in t], q.encaixe)
        elif len(u) == 3:
            q._por(u, [canto(i) for i in u], q.encaixe)


RET = dict(tronco=(.01, .52, .60, .99), manga_e=(.63, .52, .80, .99), manga_d=(.82, .52, .99, .99), sobre=(.01, .27, .60, .50), saia=(.01, .01, .60, .25),
           gola=(.63, .42, .99, .50), cinto=(.63, .34, .99, .40), punho_e=(.63, .24, .80, .32), punho_d=(.82, .24, .99, .32))


def calca(k, nome, folga, ate=15, cos=17.6):
    """Calça: cós no quadril, gavião inteiro e duas pernas separadas. `folga` por altura (cm); `ate` = volta da perna onde a barra
    acaba, que tem de ficar dentro do cano da bota mais baixa (calcado_103)."""
    q = Peca(k, nome, "baixo")
    linhas = [cos, *range(int(cos) + 1, len(k.T))]
    z = lambda ids: k.v[ids][:, 2]
    f = lambda alt: np.interp(alt, [a for a, _ in folga], [b for _, b in folga])
    T = q.tronco(linhas, lambda r, c: f(np.array([z(k.T[min(int(round(x)), len(k.T) - 1)][[0]])[0] for x in r])))
    topo = q.beira(T[0], (0, 0, -.4), .3)
    q._grade(np.concatenate([[topo], T]), "quadril", (.01, .70, .99, .99), 16, nome="quadril")
    pernas = {}
    meio = None
    for s, l in ((1, "e"), (-1, "d")):
        if meio is None:
            p, _ = q.linha(k.P[1], 0, float(f(k.v[k.P[1][0, 18]][2])))
            meio = q.novos(p[17:], .2)
        g = [np.concatenate([[T[-1][(s * c) % N] for c in range(17)], meio])]
        for r in range(1, ate + 1):
            p, ff = q.linha(k.P[s], r, float(f(z(k.P[s][r]).mean())))
            p[:, 0] = s * np.maximum(s * p[:, 0], .12)
            g.append(q.novos(p, ff * .8))
        pernas[s] = np.array(g)
        q._grade(pernas[s], "perna_" + l, (.01, .01, .49, .68) if s == 1 else (.51, .01, .99, .68), 18, nome="perna_" + l)
    q.esticar(np.unique(np.concatenate([T[-4:].ravel(), pernas[1][:4].ravel(), pernas[-1][:4].ravel()])), [(T, True), (pernas[1], True), (pernas[-1], True)], 5, .35)
    q.dentro_da_pele((int(np.ceil(cos)) + 1, len(k.T)), perna=(0, ate - 1))
    return q


def suaviza_o_pe(q, g, de):
    """Põe uma volta entre cada duas, da canela ao bico, por curva: sem ela o peito do pé aparece quebrado, de lado."""
    p = np.array([[q.v[i] for i in volta] for volta in g])
    novo = list(g[:de])
    for r in range(de, len(g) - 1):
        a, b, c, d = p[max(r - 1, 0)], p[r], p[r + 1], p[min(r + 2, len(g) - 1)]
        novo += [g[r], q.novos((b + c) * .5625 - (a + d) * .0625)]
    return novo + [g[-1]]


def voltas_do_pe(q, s, de, pe, bico, ante):
    """O pé do calçado, da volta `de` até a sola: pela normal da pele, com folga menor no bico. `ante` = a volta logo acima."""
    k, g = q.k, []
    for r in range(de, len(k.P[s]) - 2):
        i = k.P[s][r]
        p = k.v[i] + q.nk[i] * pe
        grande = k.m["juntas"]["dedos_do_pe"][1] / 9.2
        p[:, 2] += bico * suave(3, 10, p[:, 1] / grande) * (1 - .35 * suave(11, 14, p[:, 1] / grande))      # bico redondo e com altura
        if r == len(k.P[s]) - 3:
            p[:, 2] = 1.5
            p[:, 1] += (pe - .05) * suave(8, 14, p[:, 1] / grande)
            meio = np.array([q.v[i] for i in ante]) * .45 + p * .55
            q_bico = suave(9, 14, meio[:, 1] / grande)
            meio += np.stack([0 * q_bico, 1.8 * pe * q_bico, .54 * bico * q_bico], 1)
            g.append(q.novos(meio))
        p[:, 2] = np.maximum(p[:, 2], 1.35)
        g.append(q.novos(p))
        ante = g[-1]
    return g


def encurtar_o_pe(q, s, g, encurta):
    """Chega o bico para trás e afina, a partir do tornozelo."""
    tx, ty, tz = q.k.m["juntas"]["tornozelo"]
    for i in np.unique(np.concatenate(g)):
        p = q.v[i]
        d, baixo = p[1] - ty, suave(tz + 1, tz - 5, p[2])
        p[1] = ty + d * (1 - encurta) if d > 0 else ty + d * (1 - .8 * encurta * baixo)
        p[0] = s * tx + (p[0] - s * tx) * (1 - encurta * (.55 * baixo + .55 * suave(5, 14, d)))


def bota(k, nome, cano=13.7, folga=(.75, .75), dobra=True, pe=.55, encurta=0.0, bico=1.4, solado=.45, vira=1.05):
    """Bota de cano, com dobra, bico arredondado e sola no chão. `cano` = volta da perna onde ela começa. `pe` = folga no pé;
    `encurta` = parte do comprimento que sai do peito do pé ao bico (o pé, sempre escondido, não muda); `bico` = altura a mais no
    bico; `solado` = quanto a sola sai; `vira` = quanto a dobra do cano sai."""
    q = Peca(k, nome, "calcado")
    ini = k.n_perna - 1                                      # a volta do tornozelo
    for s, l in ((1, "e"), (-1, "d")):
        u0 = 0 if s == 1 else .5
        voltas = [cano, *[r for r in range(int(cano) + 1, ini + 1)]]
        g = list(q.tubo(k.P[s], voltas, np.interp(voltas, [cano, ini], folga)))
        g += voltas_do_pe(q, s, ini + 1, pe, bico, g[-1])
        if encurta:
            encurtar_o_pe(q, s, g[ini - int(cano) + 1:], encurta)
        g = np.array(suaviza_o_pe(q, g, ini - int(cano) - 1))
        dentro = q.beira(g[0], (0, 0, -.5), .45)
        q._grade(np.concatenate([[dentro], g]), "calcado_" + l, (u0 + .01, .22, u0 + .49, .99), 18, nome="cano")
        if dobra:
            d = q.tubo(k.P[s], [cano - .12, cano - .20, cano - .05, cano + 1.0, cano + 1.05], [folga[0] + .1, folga[0] + vira * .52, folga[0] + vira * .95, folga[0] + vira, folga[0] + .2])
            q._grade(d, "calcado_" + l, (u0 + .01, .12, u0 + .49, .20), 18, nome="dobra")
        sola(q, s, g[-1], (u0 + .01, .01, u0 + .49, .10), sai=solado)
    q.dentro_da_pele(perna=(int(np.ceil(cano)) + 1, len(k.P[1])))
    return q


def sapato(k, nome, liga, meia, pe=.30, encurta=.19, bico=.75, solado=.24):
    """Sapato fechado, baixo, com fivela, e a meia que sobe até debaixo do joelho por cima da calça, presa por uma liga.
    `liga` = volta da perna onde a meia começa; `meia` = folga dela [(volta, cm)], maior que a da calça enquanto ela vai por baixo."""
    q = Peca(k, nome, "calcado")
    ini = k.n_perna - 1                                      # a volta do tornozelo
    f = lambda r: np.interp(r, *zip(*meia))
    for s, l in ((1, "e"), (-1, "d")):
        u0 = 0 if s == 1 else .5
        voltas = [liga, *range(int(liga) + 1, ini + 1)]
        m = list(q.tubo(k.P[s], voltas, f(voltas)))
        for r in range(ini + 1, ini + 4):                    # entra no sapato, rente ao pé
            i = k.P[s][r]
            m.append(q.novos(k.v[i] + q.nk[i] * .10))
        encurtar_o_pe(q, s, m[len(voltas):], encurta)
        q._grade(np.array([q.beira(m[0], (0, 0, -.4), f(liga) - .1), *m]), "calcado_" + l, (u0 + .01, .46, u0 + .49, .99), 18, nome="meia")
        fl = f(liga)
        q._grade(q.tubo(k.P[s], [liga + .05, liga, liga + .55, liga + .6], [fl - .1, fl + .32, fl + .32, fl - .1]), "calcado_" + l,
                 (u0 + .01, .39, u0 + .49, .44), 18, nome="liga")
        g = voltas_do_pe(q, s, ini + 2, pe, bico, m[-1])
        encurtar_o_pe(q, s, g, encurta)
        g = np.array(suaviza_o_pe(q, g, 0))
        q._grade(np.concatenate([[q.beira(g[0], (0, 0, -.5), .45)], g]), "calcado_" + l, (u0 + .01, .12, u0 + .49, .37), 18, nome="sapato")
        sola(q, s, g[-1], (u0 + .01, .01, u0 + .49, .10), sai=solado)
    q.dentro_da_pele(perna=(int(np.ceil(liga)) + 1, len(k.P[1])))
    return q


def luva(k, nome, folga, cano=55.0, abre=.45, placa=0.0):
    """Par de luvas: a pele da mão, `folga` cm para fora (menos nos dedos), e um cano curto que entra por baixo da manga, do lugar
    `cano` do braço ao punho. `placa` = altura, em cm, da chapa por cima das costas da mão (manopla)."""
    q = Peca(k, nome, "maos")
    for s, l in ((1, "e"), (-1, "d")):
        u0 = 0 if s == 1 else .5
        mao = k.tri[k.parte == "mao_" + l]
        ids = np.unique(mao)
        dedos = np.unique(np.concatenate([d[1:].ravel() for d in [*k.D[s], k.Z[s]]]))
        novos = q.novos(k.v[ids] + q.nk[ids] * np.where(np.isin(ids, dedos), folga * .6, folga)[:, None])
        de = dict(zip(ids.tolist(), novos.tolist()))
        q.do_corpo |= {n: i for i, n in de.items()}
        r0, r1 = UV["mao_" + l], (u0 + .01, .42, u0 + .49, .99)
        q.n_remendo += 1
        q.virados.add(q.n_remendo)
        for t, uv in zip(mao, k.uvt[k.parte == "mao_" + l]):
            q._por([de[int(i)] for i in t], [q._no(r1, (a - r0[0]) / (r0[2] - r0[0]), (b - r0[1]) / (r0[3] - r0[1])) for a, b in uv], "mao_" + l)
        fim = len(k.B[s]) - 1
        voltas = [volta(cano), *range(int(volta(cano)) + 1, fim)]
        g = q.tubo(k.B[s], voltas, np.linspace(folga + abre, folga, len(voltas) + 1)[:-1])
        boca = q.beira(g[0], (.4, 0, 0), .2)
        q._grade(np.concatenate([[boca], g, [[de[int(i)] for i in k.B[s][fim]]]]), "mao_" + l, (u0 + .01, .27, u0 + .49, .40), 10, nome="cano")
        if placa:                                             # da palma, só as colunas de cima (0 a 8)
            costas = k.M[s][:, :9]
            alto = placa * np.array([.2, .8, 1, 1.05, 1.1, 1.05, 1, .8, .2])
            linhas = [k.v[costas[0]] + q.nk[costas[0]] * (folga + .02)]
            linhas += [k.v[c] + q.nk[c] * (folga + alto * f)[:, None] for c, f in zip(costas, (.8, 1, 1, 1, .85))]
            linhas.append(k.v[costas[-1]] + q.nk[costas[-1]] * (folga + .02))
            P = np.array([q.novos(p) for p in linhas])
            q.do_corpo |= dict(zip(P.ravel().tolist(), np.concatenate([costas[:1], costas, costas[-1:]]).ravel().tolist()))
            q._grade(P, "mao_" + l, (u0 + .01, .03, u0 + .49, .24), 0, fecha=False, nome="placa")
        q.esconde[ids] = True
        q.esconde[k.B[s][voltas[0].__ceil__() + 1:].ravel()] = True
    return q


def faixa(k, nome, meio=16.6, alta=1.05, folga=2.5, lado=.62, cai=15.0):
    """Faixa de pano amarrada na cintura, por cima da roupa de vila ou do vestido, com o nó e as duas pontas do lado esquerdo.
    `meio` e `alta`: linha do tronco e meia altura; `lado`: ângulo do nó a partir da frente; `cai`: comprimento das pontas em cm."""
    q = Peca(k, nome, "faixa")
    r0 = meio + .30 * np.cos(ANG - lado)                     # desce um pouco para o lado do nó
    aneis = []
    for u, f in ((-1, -1.3), (-1, -.1), (-.55, .25), (0, .05), (.5, .3), (1, 0), (1, -1.3)):
        aneis.append(q.novos(q.linha(k.T, r0 + alta * u, folga + f)[0]))
    q._grade(np.array(aneis), "tronco", (.01, .70, .99, .99), 16, nome="faixa")

    def fora(ang, z, f):
        """O ponto a `f` cm da pele, na altura z, para o lado `ang`."""
        d = np.stack([np.sin(ang), np.cos(ang), 0 * ang], -1)
        p = d * 1.0 + [0, .5, 0]
        p[..., 2] = z
        for _ in range(40):
            p = p + d * np.clip(f - k.campo(p), -1.5, 1.5)[..., None] * .8
        return p

    zn = float(q.linha(k.T, meio, 0)[0][int(round(lado / (2 * PI) * N)), 2]) - .6
    # nó: meia almofada, com a beira afundada na faixa
    v, u = np.meshgrid(np.linspace(-1, 1, 7), np.linspace(-1, 1, 7), indexing="ij")
    alto = np.sqrt(np.clip(1 - np.maximum(np.abs(u), np.abs(v)) ** 2.6, 0, 1))
    p = fora(lado + u * .19 * (1 - .22 * v ** 2), zn - v * 3.0, folga - .5 + 2.0 * alto)
    q._grade(np.array([q.novos(x) for x in p]), "tronco", (.01, .52, .24, .67), 0, fecha=False, nome="no")
    zq = k.m["juntas"]["quadril"][2]
    for i, (abre, comp) in enumerate(((-.11, cai), (.12, cai * .84))):
        t = np.linspace(0, 1, 9)
        zs = zn - 1.5 - t * comp
        zs[np.abs(zs - zq).argmin()] = zq                    # as formas pedem um ponto na altura do quadril
        larg = 1.5 + 1.1 * t
        linhas = []
        for z, w, x in zip(zs, larg, t):
            r = np.hypot(*fora(np.array([lado]), z, folga)[0, :2])
            a = lado + abre * (.35 + x) + np.array([-1, -.4, .4, 1]) * w / r
            linhas.append(q.novos(fora(a, z, folga + .5 + 1.5 * suave(0, .5, x) + 1.2 * x + .35 * np.array([0, 1, -.4, .5]) + .3 * i)))
        g = np.array(linhas)
        q._grade(g, "tronco", ((.27, .02, .47, .67), (.50, .02, .70, .67))[i], 0, fecha=False, nome="ponta")
        q.saia += [int(j) for j in g.ravel()]
    return q


def mangas(q, S, linhas, voltas, folga, punho, desce=0.0):
    """Mangas presas na cava da grade S. `punho`: voltas do punho [(volta, folga)], a última já virada para dentro."""
    for s, l in ((1, "e"), (-1, "d")):
        g = np.concatenate([[q.beira_do_furo(S, linhas, s)], q.tubo(q.k.B[s], voltas, folga, desce)])
        q._grade(g, "manga_" + l, RET["manga_" + l], 10, nome="manga")
        if punho:
            p = q.tubo(q.k.B[s], [a for a, _ in punho], [b for _, b in punho])
            q._grade(p, "manga_" + l, RET["punho_" + l], 10, nome="punho")
        yield s, g


def cinto(q, r, meia_altura, folga, cols=N):
    g = q.tronco([r - meia_altura, r - meia_altura, r + meia_altura, r + meia_altura], .5)
    g2 = []
    for i, (rr, f) in enumerate(((r - meia_altura, folga - .5), (r - meia_altura, folga), (r + meia_altura, folga), (r + meia_altura, folga - .5))):
        p, _ = q.linha(q.k.T, rr, f)
        g2.append(q.novos(p))
    q._grade(np.array(g2), "tronco", RET["cinto"], 16, nome="cinto")
    return np.array(g2)


# ---------------------------------------------------------------- mulher
def vila_mulher(k):
    q = Peca(k, "cima_f101", "cima")
    linhas = [1.75, 2.3, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15]
    S = q.tronco(linhas, lambda r, c: np.interp(r, [1.7, 3, 5, 8, 13, 15], [.35, .35, .35, .55, .6, .6]))
    gola = [q.beira(S[0], (0, 0, -.3), .3)]
    q._grade(np.concatenate([gola, S]), "tronco", RET["tronco"], 16, lambda r, c: r > 0 and q.furo(linhas)(r - 1, c), nome="blusa")
    # gola franzida: um rolinho em volta do decote
    rolo = np.array([q.novos(q.linha(k.T, r, f)[0]) for r, f in ((1.85, .40), (1.45, .55), (1.35, 1.0), (1.75, 1.25), (2.25, 1.05), (2.3, .5))])
    q._grade(rolo, "tronco", RET["gola"], 16, nome="gola")
    x = [*BRACO_X[:-2], 54.8]
    voltas = [volta(q) for q in x]
    folga = np.interp(x, [12, 15, 19, 26, 36, 44, 50, 52.5, 54.8], [.35, .5, .85, 1.05, 1.15, 1.75, 2.2, 2.0, .6])
    m = dict(mangas(q, S, linhas, voltas, folga, [(volta(54.5), .3), (volta(54.7), .75), (volta(57.5), .70), (volta(57.6), .15)], .22))
    q.esticar(np.unique(S[2:13, [*range(0, 8), *range(25, 32)]][S[2:13, [*range(0, 8), *range(25, 32)]] >= 0]), [(S, True)], 9, .5)
    q.esticar(np.unique(np.concatenate([g[:4].ravel() for g in m.values()])), [(S, True), *[(g, True) for g in m.values()]], 3, .4)
    # corpete: do fim do busto ao quadril, em bico na frente
    barra = 19.2 + 1.5 * np.clip(1 - COLUNA / 5, 0, 1) ** 1.2
    cor = [12.15, 13, 14, 15, 16, 17, 18, 19.2, 20.8]
    fc = lambda r, c: np.interp(r, [12, 15, 17.5, 19.2, 20.8], [1.05, 1.0, 1.3, 2.4, 3.3])
    C = q.tronco(cor, fc, barra=barra)
    q._grade(np.concatenate([[q.beira(C[0], (0, 0, -.3), .55)], C, [q.beira(C[-1], (0, 0, .4), .6)]]), "tronco", RET["sobre"], 16, nome="corpete")
    q.esticar(np.unique(C[:-1]), [(C, True)], 4, .4)
    topo = q.novos(q.linha(k.T, 17.6, .65)[0], .6)
    A = saia(q, topo, None, 45.0, 20.0, 13.8, -17.0, 11, .95, 1.7, .92)
    q._grade(np.concatenate([A, [q.beira(A[-1], (-.35, 0, .5), 0)]]), "saia", RET["saia"], 16, nome="saia")
    q.saia += [len(q.v) - N + i for i in range(N)]
    q.dentro_da_pele((3, 23), braco=(0, len(BRACO_X) - 2), gola=np.full(N, 1.8))
    return [q, calca(k, "baixo_f101", [(110, .4), (90, .4), (60, .4), (40, .35), (25, .3)], 17, 18.2), bota(k, "calcado_f101", 13.6, (.50, .45), pe=.28, encurta=.19, bico=.75, solado=.22, vira=.45)]


# ---------------------------------------------------------------- homem
def vila_homem(k):
    q = Peca(k, "cima_m101", "cima")
    linhas = [1.4, 2.2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13]
    V = 1.4 + 4.2 * np.clip(1 - COLUNA / 4.2, 0, 1) ** 1.25
    # perto da cava a camisa encosta na pele: o gibão passa por cima dela mesmo num corpo muito forte
    perto = lambda r, c: suave(3, 5, c) * suave(13, 11, c) * suave(2.4, 3.6, r) * suave(12, 10, r)
    S = q.tronco(linhas, lambda r, c: np.interp(r, [1.4, 3, 9, 13], [.40, .5, .55, .55]) - .45 * perto(r, c), gola=V)
    q._grade(np.concatenate([[q.beira(S[0], (0, 0, -.3), .3)], S]), "tronco", RET["tronco"], 16, lambda r, c: r > 0 and q.furo(linhas)(r - 1, c), nome="camisa")
    x = BRACO_X[:-4]
    voltas = [volta(q) for q in x]
    folga = np.interp(x, [12, 15, 19, 30, 38, 44.6], [.12, .35, .75, 1.05, 1.15, 1.05])
    m = dict(mangas(q, S, linhas, voltas, folga, [(volta(43.0), .8), (volta(42.8), 1.55), (volta(44.6), 1.75), (volta(46.3), 1.6), (volta(46.7), 1.1), (volta(46.5), .25)], .15))
    q.esticar(np.unique(np.concatenate([g[:4].ravel() for g in m.values()])), [(S, True), *[(g, True) for g in m.values()]], 3, .4)
    xo, yo, zo = k.m["juntas"]["ombro"]
    for g in m.values():                                     # a axila da manga é funda: com o braço abaixado, ela não sai na frente do gibão
        for i in g[1:7].ravel():
            p = q.v[i]
            p[1] = yo + (p[1] - yo) * (1 - .50 * suave(1.0, -2.5, p[2] - zo) * (1 - suave(xo + 3, xo + 10, abs(p[0]))))
    # gola deitada, aberta na frente
    p0, desce = q.linha(k.T, V, 0.0)[0], q.linha(k.T, V + .5, 0.0)[0]
    desce = normalizar(desce - p0)
    largo = 2.2 + .9 * suave(6, 1, COLUNA)
    G = []
    for d, f in ((.1, .45), (-.35, .8), (-.25, 1.35), (.45, 1.7), (1.0, 1.8), (1.0, 1.35)):
        d = d if d < .5 else largo * d
        G.append(q.novos(k.assentar(p0 + desce * np.broadcast_to(d, N)[:, None], 8, np.full(N, f))))
    q._grade(np.array(G), "tronco", RET["gola"], 16, nome="gola")
    # gibão sem manga, em V, com cinto e aba
    Vg = np.maximum(2.35, 9.4 - COLUNA * 1.75)
    lg = [2.35, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19]
    C = q.tronco(lg, lambda r, c: np.interp(r, [2, 5, 6.5, 9, 16, 19], [.95, .85, 1.10, 1.15, 1.10, 1.5]) + (.55 * suave(5, 6.6, r)) * perto(r, c)
                 - .45 * suave(4.2, 6, c) * suave(11.5, 10, c) * suave(6.6, 5, r), gola=Vg)
    q.esticar(np.unique(C[6:14][C[6:14] >= 0]), [(C, True)], 4, .4)
    q._grade(np.concatenate([[q.beira(C[0], (0, 0, -.3), .55)], C]), "tronco", RET["sobre"], 16, lambda r, c: r > 0 and q.furo(lg)(r - 1, c), nome="gibao")
    # a cava desce com o ombro: em cima do braço a beira encosta na camisa, e só embaixo abre para o braço mexer
    CAVA = np.array([.62, .42, .36, .42, .50, .62, .85, 1.20, 1.60, 1.85, 1.85, 1.85, 1.85, 1.70, 1.45, 1.05])
    for s in (1, -1):                                        # a cava, com a beira sobre o ombro
        b = q.beira_do_furo(C, lg, s)
        p, _ = q.linha(k.B[s], .38, CAVA)
        p2, _ = q.linha(k.B[s], .36, np.minimum(CAVA - .25, .45))
        cava = np.array([b, q.novos(p), q.novos(p2)])
        # embaixo a cava fica com o peito, e não com o braço: senão ela dobra para dentro e a camisa sai em pontas
        zo = k.m["juntas"]["ombro"][2]
        for i in np.concatenate([cava.ravel(), C[4:12, [*range(4, 13), *range(N - 12, N - 3)]].ravel()]):
            if i >= 0:
                q.firme[int(i)] = float(.85 * suave(zo + 4, zo - 1, q.v[i][2]))
        q._grade(cava, "tronco", (.63, .14, .80, .22) if s == 1 else (.82, .14, .99, .22), 10, nome="cava")
    A = saia(q, C[-1], None, 84.0, 18.3, 12.6, -12.6, 8, .35, 1.4, 1.0)
    q._grade(np.concatenate([A, [q.beira(A[-1], (-.35, 0, .5), 0)]]), "saia", RET["saia"], 16, nome="saia")
    q.saia += [len(q.v) - N + i for i in range(N)]
    cinto(q, 17.0, .85, 1.75)
    q.dentro_da_pele((3, 23), braco=(0, len(BRACO_X) - 5), gola=V)
    return [q, calca(k, "baixo_m101", [(120, .5), (98, .6), (80, .95), (60, 1.05), (45, .9), (32, .55), (24, .35)], 17, 18.2), bota(k, "calcado_m101", 13.9, (.72, .55), pe=.30, encurta=.19, bico=.75, solado=.22, vira=.45)]


# ---------------------------------------------------------------- treino: camiseta, calça e tênis, para ver as formas
def treino(k):
    x = k.m["juntas"]
    q = Peca(k, "treino_cima", "cima")
    linhas = [1.9, 2.4, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20.4]
    S = q.tronco(linhas, lambda r, c: np.interp(r, [1.9, 3, 5, 9, 14, 20.4], [.35, .35, .35, .55, .7, .8]))
    q._grade(np.concatenate([[q.beira(S[0], (0, 0, -.3), .3)], S, [q.beira(S[-1], (0, 0, .4), .4)]]), "tronco", RET["tronco"], 16, lambda r, c: 0 < r < len(S) and q.furo(linhas)(r - 1, c), nome="camiseta")
    m = dict(mangas(q, S, linhas, [*VOLTAS[:8], 8.05], [.35, .40, .45, .6, .75, .85, .95, 1.05, .4], None))
    q.esticar(np.unique(S[2:14][S[2:14] >= 0]), [(S, True)], 6, .5)
    q.dentro_da_pele((4, 19), braco=(0, 7), gola=np.full(N, 2.0))
    return [q, calca(k, "treino_baixo", [(120, .45), (90, .5), (60, .55), (40, .5), (14, .5)], 19, 18.6), bota(k, "treino_calcado", 18.6, (.6, .6), False)]


def povo_mulher(k):
    return [sapato(k, "calcado_f102", 10.6, [(10.6, .85), (15, .62), (17, .40), (20, .30)]), faixa(k, "faixa_f101")]


def povo_homem(k):
    return [sapato(k, "calcado_m102", 12.5, [(12.5, 1.25), (14, 1.05), (15, .80), (17, .50), (20, .35)]),
            faixa(k, "faixa_m101", meio=16.9, alta=1.0, folga=2.6)]


def oficio(k, sexo):
    """Calçados e luvas dos ofícios (BP2.8). A calça do homem é mais larga na canela, e o cano da bota baixa a acompanha."""
    f = sexo == "f"
    pe = dict(encurta=.19, bico=.75, solado=.22)
    return [bota(k, f"calcado_{sexo}103", 16.4, (.62, .48) if f else (1.10, .60), pe=.28 if f else .30, vira=.40, **pe),
            bota(k, f"calcado_{sexo}104", 15.4, (.66, .52) if f else (1.05, .62), dobra=False, pe=.34 if f else .36, **pe),
            sapato(k, f"calcado_{sexo}105", 10.6 if f else 12.5, [(10.6, .85), (15, .62), (17, .40), (20, .30)] if f else [(12.5, 1.25), (14, 1.05), (15, .80), (17, .50), (20, .35)],
                   pe=.24, encurta=.17, bico=.45, solado=.12),
            luva(k, f"maos_{sexo}101", .17), luva(k, f"maos_{sexo}102", .20, abre=.60, placa=.42)]


VILA = {"f": vila_mulher, "m": vila_homem}
POVO = {"f": povo_mulher, "m": povo_homem}
CONJUNTOS = {"vila": lambda k, sexo: VILA[sexo](k), "treino": lambda k, sexo: treino(k), "povo": lambda k, sexo: POVO[sexo](k), "oficio": oficio}
