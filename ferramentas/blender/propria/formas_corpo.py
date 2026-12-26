"""As formas do corpo adulto: contas no espaço. A MESMA conta empurra a pele e a roupa, então uma não atravessa a outra.

`andar(nome, p, k)` diz quanto cada ponto `p` (cm, no repouso) anda quando a forma vale 1; no valor -1 anda o contrário, e as
formas se somam. A emenda do pescoço, as mãos e os pés não andam. Só adultos: o corpo infantil não tem forma nenhuma.
Os ids antigos do plugin continuam; `corpo_gluteo` e `corpo_panturrilhas` são novos. Altura é escala, não forma.
"""
from __future__ import annotations

import numpy as np

from superficie import curva, suave

# id: (sexos, mínimo, máximo, nome, como se diz no -1, como se diz no +1)
FORMAS = {
    "corpo_busto": ("f", -1.0, 1.0, "Busto", "pequeno", "grande"),
    "corpo_peito": ("m", -1.0, 1.0, "Peito", "reto", "cheio"),
    "corpo_gluteo": ("fm", -1.0, 1.0, "Bumbum", "pequeno", "grande"),
    "corpo_quadril": ("fm", -1.0, 1.0, "Quadril", "estreito", "largo"),
    "corpo_coxas": ("fm", -1.0, 1.0, "Coxas", "finas", "grossas"),
    "corpo_panturrilhas": ("fm", -1.0, 1.0, "Panturrilhas", "finas", "grossas"),
    "corpo_cintura": ("fm", -1.0, 1.0, "Cintura", "larga", "fina"),
    "corpo_barriga": ("fm", -0.3, 1.0, "Barriga", "para dentro", "saliente"),
    "corpo_ombros": ("fm", -1.0, 1.0, "Ombros", "estreitos", "largos"),
    "corpo_bracos": ("fm", -1.0, 1.0, "Braços", "finos", "grossos"),
    "corpo_peso": ("fm", -0.5, 1.0, "Peso", "magro", "gordo"),
    "corpo_musculo": ("fm", -0.4, 1.0, "Músculos", "fraco", "forte"),
}


def _sino(x, c, baixo, cima):
    d = np.asarray(x, float) - c
    return np.exp(-(d / np.where(d > 0, cima, baixo)) ** 2)


class Lugar:
    """O que as formas precisam saber de cada ponto: onde está em relação ao tronco, ao braço e à perna."""

    def __init__(self, p, k):
        self.p, self.k, m = p, k, k.m
        self.x, self.y, self.z = p.T
        self.ax, self.s = np.abs(self.x), np.sign(self.x)
        j = m["juntas"]
        self.xo, self.zo, self.zq, self.zj = j["ombro"][0], j["ombro"][2], j["quadril"][2], j["joelho"][2]
        self.xc, self.xp = j["cotovelo"][0], j["punho"][0]
        self.e = self.xo / 12.2                                     # tamanho em relação à mulher
        # as alturas das contas estão escritas nas medidas da mulher
        self.h = np.interp(self.z, np.array(m["marcos"])[::-1], np.array(REF["marcos"])[::-1])
        pescoco = 1 - suave(m["marcos"][1] - 2.6, m["marcos"][1] - .5, self.z)
        self.livre = pescoco                                        # some antes da emenda com o rosto
        alto = suave(self.zo - 11 * self.e, self.zo - 6 * self.e, self.z)
        self.no_braco = suave(self.xo - 1.5, self.xo + 4.5, self.ax) * alto
        self.no_tronco = (1 - self.no_braco) * pescoco
        self.na_perna = 1 - suave(self.zq - 7, self.zq + 3, self.z)
        w, ys, yf, yb, _ = k.tabela("tronco", np.maximum(self.z, m["marcos"][7]))      # embaixo do quadril a tabela se fecha
        self.w, self.ys, self.frente, self.tras = w, ys, np.maximum(yf - ys, 2), np.maximum(ys - yb, 2)
        self.mao = 1 - suave(self.xp - 7, self.xp - 1.5, self.ax)     # punho e mão não mudam

    def tronco(self, lado=0.0, frente=0.0, tras=0.0):
        """Alarga o tronco: cm para o lado, para a frente e para trás, conforme a altura."""
        t = self.no_tronco * np.where(self.h < 80, suave(48, 80, self.h), 1)
        dy = self.y - self.ys
        r = np.clip(np.hypot(self.x / self.w, dy / np.where(dy > 0, self.frente, self.tras)), .2, 1.6)
        return np.stack([lado * self.x / self.w / r ** .3, np.where(dy > 0, frente * dy / self.frente, tras * dy / self.tras) / r ** .3, 0 * self.x], 1) * t[:, None]

    def braco(self, q):
        """Engrossa o braço em volta do osso; q é a fração."""
        c, b, yf, yb = self.k.tabela("braco", self.ax)
        v = np.stack([0 * self.x, self.y - (yf + yb) / 2, self.z - (c + b) / 2], 1)
        # junto da axila cresce para cima (para fora, com o braço abaixado), e não para dentro do peito
        solto = .30 + .70 * suave(self.xo + 1, self.xo + 11 * self.e, self.ax)
        v[:, 1] *= solto
        v[:, 2] *= np.where(v[:, 2] < 0, solto, 1)
        return v * (q * self.no_braco * self.mao)[:, None]

    def perna(self, q, atras=0.0):
        """Engrossa a perna em volta do osso; por dentro cresce pouco, para uma coxa não entrar na outra."""
        a, b, yf, yb = self.k.tabela("perna", self.z)
        cx, cy = (a + b) / 2, (yf + yb) / 2
        dx, dy = self.ax - cx, self.y - cy
        dentro = suave(0, 2.5, self.ax)
        # onde as coxas se encostam, a sobra vai para fora
        perto = suave(self.zj + 6, self.zq - 4, self.z)
        dx = np.where(dx < 0, dx * (1 - .92 * perto), dx * (1 + .12 * perto))
        return np.stack([self.s * dx * dentro, dy * (1 + atras * (dy < 0)), 0 * self.x], 1) * (q * self.na_perna)[:, None]


def _altura(l, *pts):
    """Um número por altura, escrito nas alturas da mulher."""
    return curva(l.h, sorted(pts))


def andar(nome: str, p, k) -> np.ndarray:
    l = Lugar(np.asarray(p, float), k)
    f = k.m is not REF_M
    e = l.e
    if nome == "corpo_busto":
        cx, cz = 5.9, 118.7
        q = ((l.ax - cx) / 6.9) ** 2 + ((l.z - cz) / np.where(l.z > cz, 8.2, 6.6)) ** 2
        g = np.clip(1 - q, 0, 1) ** 1.35 * suave(1.0, 7.5, l.y)
        sai = np.clip((l.y - 7.0) / 6.5, .35, 1.25)
        return np.stack([l.s * (l.ax - cx) * .24 * g + l.s * .35 * g, 4.4 * g * sai, (l.z - cz) * .20 * g - .55 * g], 1)
    if nome == "corpo_peito":
        cx, cz = 7.2, k.m["volumes"]["peito"][0][2] - .4
        q = ((l.ax - cx) / 9.2) ** 2 + ((l.z - cz) / np.where(l.z > cz, 9.5, 7.0)) ** 2
        g = np.clip(1 - q, 0, 1) ** 1.2 * suave(1.0, 7.5, l.y) * (1 - .8 * l.no_braco)
        return np.stack([l.s * .5 * g, 2.5 * g, -.3 * g], 1)
    if nome == "corpo_gluteo":
        c = k.m["volumes"]["gluteo"][0]
        q = ((l.ax - c[0]) / (8.8 * e ** .5)) ** 2 + ((l.z - c[2] + .4) / np.where(l.z > c[2], 9.5, 10.5)) ** 2
        g = np.clip(1 - q, 0, 1) ** 1.15 * suave(.5, -5.5, l.y)
        return np.stack([l.s * .55 * g, -3.4 * g, (.9 - .10 * (l.z - c[2])) * g], 1)
    if nome == "corpo_quadril":
        lado = 2.7 * e ** .5 * _sino(l.h, 86.0, 13, 8.5)
        d = l.tronco(1.0, .10, .12) * lado[:, None]
        return d
    if nome == "corpo_coxas":
        return l.perna(.25 * _altura(l, (50, 0), (56, .30), (64, .88), (70, 1), (78, .9), (86, .45), (94, 0)))
    if nome == "corpo_panturrilhas":
        return l.perna(.34 * _altura(l, (12, 0), (20, .25), (29, .85), (35, 1), (40, .85), (47, .15), (50, 0)), .35)
    if nome == "corpo_cintura":
        q = _sino(l.h, 106.5, 6.5, 7.0)
        return l.tronco(-2.2 * e * q, -.8 * q, -.5 * q)
    if nome == "corpo_barriga":
        q = _sino(l.h, 99.5, 7.5, 10.0)
        return l.tronco(1.3 * q, 5.6 * q, .2 * q)
    if nome == "corpo_ombros":
        # com o braço abaixado, a largura do ombro é a parte de cima do braço em T: é ela que cresce, e a junta fica onde está
        e = l.xo / 12.2
        topo = np.clip((l.z - l.zo + 2.6 * e) / (5.2 * e), 0, 1.2) * _sino(l.ax, l.xo + 5.0 * e, 6.0 * e, 10 * e) * l.livre
        lado = suave(2.5, l.xo - 1, l.ax) * (1 - l.no_braco) * suave(l.zo - 26 * e, l.zo - 7 * e, l.z) * l.livre
        meio = (l.y - l.ys) * .10 * l.no_braco * _sino(l.ax, l.xo + 2.5 * e, 6 * e, 9 * e)
        return np.stack([l.s * (1.4 if f else 1.6) * lado, meio, (2.0 if f else 2.4) * topo], 1)
    if nome == "corpo_bracos":
        return l.braco(.34 * suave(l.xo - 3, l.xo + 9, l.ax))
    if nome == "corpo_peso":
        lado = _altura(l, (80, 2.1), (88, 2.6), (97, 3.6), (106, 3.7), (117, 2.2), (124, 1.5), (130, .8), (133, .3))
        frente = _altura(l, (80, .8), (90, 2.6), (99, 4.8), (106, 4.5), (117, 2.4), (124, .9), (131, .3))
        tras = _altura(l, (80, 1.3), (88, 2.0), (97, 1.8), (106, 1.8), (117, 1.7), (124, 1.2), (131, .7))
        d = l.tronco(1.2 * lado * e ** .5, 1.15 * frente, 1.1 * tras)
        d += l.braco(.25 * suave(l.xo - 2, l.xo + 4, l.ax))
        return d + l.perna(_altura(l, (6, 0), (14, .10), (35, .16), (48, .12), (66, .20), (78, .15), (88, .05), (94, 0)), .15)
    if nome == "corpo_musculo":
        q = 1.0 if not f else .85
        u = l.ax
        delt = _sino(u, l.xo + 6.0 * e, 5 * e, 5 * e) * .27 + _sino(u, l.xo + 12 * e, 6 * e, 6 * e) * .26 + _sino(u, l.xc + 7 * e, 5 * e, 8 * e) * .22
        d = l.braco(delt * q)
        lado = _altura(l, (100, 0), (108, .2), (117, 1.5), (124, 2.2), (129, 1.9), (133, .4))
        d += l.tronco(lado * q * e, _altura(l, (105, 0), (113, .6), (120, 1.5 if not f else .7), (126, 1.1), (132, .3)) * q, _altura(l, (100, 0), (113, .7), (123, 1.4), (130, 1.5), (133.4, .5)) * q)
        abre = suave(5, l.xo, u) * (1 - suave(l.xo + 5, l.xc - 2, u)) * suave(l.zo - 20 * e, l.zo - 5 * e, l.z) * l.livre
        d[:, 0] += l.s * .9 * q * e * abre * (1 - l.no_braco)
        d[:, 2] += (.6 * q * _sino(u, 7.5 * e, 4 * e, 5 * e) * suave(l.zo - 1, l.zo + 2.5, l.z)) * l.livre
        return d + l.perna(q * _altura(l, (12, 0), (24, .08), (35, .19), (45, .05), (56, .09), (70, .17), (80, .14), (90, 0)), .3)
    raise KeyError(nome)


CAI = {"corpo_barriga": 12.0, "corpo_peso": 24.0, "corpo_musculo": 26.0, "corpo_cintura": 12.0, "corpo_gluteo": 34.0, "corpo_quadril": 60.0}      # cm em que o empurrão cai a um terço


def andar_a_saia(nome, v, k, quadril):
    """O pano solto cai reto: de cada ponto para baixo, a saia anda pelo menos o que a coluna já andou em cima, senão ela vira
    balão em cima da coxa ou faz prateleira embaixo do bumbum.
    Barriga e peso perdem força na descida (CAI): a barra de quem murcha a barriga não entra na perna.
    `quadril`: de cada ponto da peça, o ponto dela que fica na altura do quadril, na mesma coluna (-1 = não é saia)."""
    d = andar(nome, v, k)
    for q in np.unique(quadril[quadril >= 0]):
        i = np.nonzero(quadril == q)[0]
        leva, antes = np.zeros(2), v[i, 2].max()
        for j in i[np.argsort(-v[i, 2], kind="stable")]:
            leva, antes = leva * np.exp(-(antes - v[j, 2]) / CAI.get(nome, 1e9)), v[j, 2]
            a, b = np.linalg.norm(d[j, :2]), np.linalg.norm(leva)
            if a >= b:
                leva = d[j, :2].copy()
            else:
                d[j, :2] = leva
    return d


def aplicar(valores: dict, p, k, quadril=None):
    """Pontos já com as formas."""
    p = np.asarray(p, float)
    quadril = np.full(len(p), -1) if quadril is None else quadril
    return p + sum((andar_a_saia(n, p, k, quadril) * v for n, v in valores.items() if abs(v) > 1e-6), np.zeros_like(p))


def virar(nome: str, v, tri, k, quadril=None):
    """Quanto a normal de cada ponto muda com a forma em 1: a malha empurrada menos a malha parada, com a mesma alisada."""
    chave = (nome, len(v), len(tri))
    if chave not in k.__dict__.setdefault("viradas", {}):
        k.viradas[chave] = normais_da_malha(v + andar_a_saia(nome, v, k, np.full(len(v), -1) if quadril is None else quadril), tri, 5) - normais_da_malha(v, tri, 5)
    return k.viradas[chave]


from corpo import normais_da_malha  # noqa: E402
from medidas_corpo import FEMININO as REF, MASCULINO as REF_M  # noqa: E402
