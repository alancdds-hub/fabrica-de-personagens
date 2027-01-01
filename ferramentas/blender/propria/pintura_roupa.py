"""Pinta as peças de roupa por conta: cada pedaço costurado (`Peca.mapas`) tem o seu retângulo na textura.

Em cada pedaço, `u` vai de 0 a 1 em volta (0,5 = frente do tronco) e `d` são os centímetros a partir da beira de cima.
A luz é do material; aqui só entram a cor do pano, costuras, faixas, fivela, cadarço e uma dobra ou outra bem leve.
"""
from __future__ import annotations

import numpy as np

from superficie import suave


def cor(h):
    return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])


# As cores de cada peça. Trocar aqui (ou em variações) não mexe na malha.
CORES = {
    "cima_f101": dict(blusa="f1e7d6", gola="fbf5ea", manga="f1e7d6", punho="d9c3a0", corpete="8a5a3c", saia="2f6473", faixa="e3c98f", cordao="f3e6cc"),
    "baixo_f101": dict(calca="4a4350", costura="37313c"),
    "calcado_f101": dict(cano="7b4c32", dobra="a87650", sola="3b2820", costura="58331f", fivela="d9b566"),
    "cima_m101": dict(camisa="eee6d6", gola="f7f1e4", manga="eee6d6", punho="f7f1e4", gibao="5c6b43", saia="5c6b43", faixa="3f4b2e", cinto="6d4429", fivela="d3b063", cava="3f4b2e", cordao="d9c39a"),
    "baixo_m101": dict(calca="6f5a48", costura="54432f"),
    "calcado_m101": dict(cano="4b372c", dobra="6b5140", sola="2a1f1a", costura="32241c", fivela="c9a75a"),
    "calcado_f102": dict(sapato="6b4230", meia="e6dcc8", liga="7d3b3b", sola="33231c", costura="452a1e", fivela="d9b566"),
    "calcado_m102": dict(sapato="4a362c", meia="d8ccb4", liga="5a4630", sola="2a1f1a", costura="2f211a", fivela="c9a75a"),
    "faixa_f101": dict(faixa="a8443c", franja="e3c98f"),
    "faixa_m101": dict(faixa="93382f", franja="d9c39a"),
    "calcado_f103": dict(cano="6d4a34", dobra="8d6446", sola="33241c", costura="4a3022", fivela="c9a75a"),
    "calcado_m103": dict(cano="54402f", dobra="715844", sola="2a1f1a", costura="38291e", fivela="c9a75a"),
    "calcado_f104": dict(aco="b4bbc8", friso="c9a65e", junta="6f7788", sola="2d2a2c"),
    "calcado_m104": dict(aco="aeb5c3", friso="c29e58", junta="6a7283", sola="2a2729"),
    "calcado_f105": dict(sapato="3a2a3c", meia="f4efe4", liga="c9b27a", sola="241a24", costura="22181f", fivela="d9d5cc"),
    "calcado_m105": dict(sapato="2b2628", meia="efe9dc", liga="8a6f3e", sola="1c1819", costura="171314", fivela="d9d5cc"),
    "maos_f101": dict(luva="7a5338", costura="4f3322", cano="8f6748"),
    "maos_m101": dict(luva="6a4932", costura="432c1e", cano="7f5c40"),
    "maos_f102": dict(aco="b4bbc8", friso="c9a65e", junta="6f7788"),
    "maos_m102": dict(aco="aeb5c3", friso="c29e58", junta="6a7283"),
    "treino_cima": dict(camiseta="7f9fbe", manga="7f9fbe", faixa="5f7f9f"),
    "treino_baixo": dict(calca="4d5565", costura="3b4250"),
    "treino_calcado": dict(cano="6a4a55", sola="e9e6df", costura="4a333c"),
}


class Tela:
    def __init__(self, q, lado):
        self.q, self.lado = q, lado
        self.px = np.ones((lado, lado, 3)) * .5

    def pedacos(self, nome):
        """Para cada pedaço com esse nome: os pontos da textura, u, d e o comprimento total."""
        n = self.lado
        for m in self.q.mapas:
            if m["nome"] != nome:
                continue
            u0, v0, u1, v1 = m["ret"]
            folga = .0095                                       # sangra para fora, para a beira não puxar a cor do vizinho
            a, b = max(int((u0 - folga) * n), 0), min(int(np.ceil((u1 + folga) * n)), n)
            c, d = max(int((v0 - folga) * n), 0), min(int(np.ceil((v1 + folga) * n)), n)
            v, u = np.mgrid[c:d, a:b]
            u, v = ((u + .5) / n - u0) / (u1 - u0), ((v + .5) / n - v0) / (v1 - v0)
            yield (slice(c, d), slice(a, b)), u, (1 - v) * m["d"][-1], m["d"][-1]

    def pano(self, nome, h, dobra=0.0, ondas=0):
        for onde, u, d, t in self.pedacos(nome):
            base = np.broadcast_to(cor(h), (*u.shape, 3)).copy()
            if dobra:
                f = suave(.25, 1, np.cos(u * 2 * np.pi * ondas + 1.1 * np.sin(d * .16))) * suave(.08, .9, d / t)
                base *= (1 - dobra * f)[..., None]
            self.px[onde] = base

    def chapa(self, ret, h):
        """Um retângulo da textura de uma cor só (a mão da luva, que não é feita de voltas)."""
        n = self.lado
        a, b, c, d = [int(round(x * n)) for x in ret]
        self.px[b:d, a:c] = cor(h)

    def risco(self, nome, h, conta, forca=1.0):
        """`conta(u, d, total)` devolve 0 a 1: quanto da cor entra."""
        for onde, u, d, t in self.pedacos(nome):
            q = np.clip(conta(u, d, t), 0, 1)[..., None] * forca
            self.px[onde] = self.px[onde] * (1 - q) + cor(h) * q

    def dobras_do_corpo(self, forca=.26):
        """Uma sombra chapada, de desenho, onde o pano olha para baixo: debaixo do busto, da barriga e do gavião."""
        for m in self.q.mapas:
            for onde, u, d, t in self.pedacos(m["nome"]):
                nz, linhas = m["n"][..., 2], m["d"]
                r = np.interp(np.clip(d, 0, t), linhas, np.arange(len(linhas)))
                c = u * m["m"] + m["corte"]
                r0 = np.clip(r.astype(int), 0, len(linhas) - 2)
                c0 = np.floor(c).astype(int)
                a, b = r - r0, c - c0
                q = sum(nz[r0 + i, (c0 + j) % m["n_col"]] * (a if i else 1 - a) * (b if j else 1 - b) for i in (0, 1) for j in (0, 1))
                s = (suave(-.40, -.50, q) * (suave(len(linhas) - 2.2, len(linhas) - 3.6, r) if m["nome"] == "camiseta" else 1))[..., None] * forca
                self.px[onde] *= 1 - s * np.array([.62, .70, .50])

    def imagem(self):
        return np.concatenate([np.clip(self.px, 0, 1), np.ones((self.lado, self.lado, 1))], 2)


def faixa(a, b, m=.12):
    """De a até b cm; negativo conta a partir do fim."""
    return lambda u, d, t: suave((a if a >= 0 else t + a) - m, (a if a >= 0 else t + a) + m, d) * suave((b if b > 0 else t + b) + m, (b if b > 0 else t + b) - m, d)


def traco(em, largo=.004):
    return lambda u, d, t: suave(largo * 1.5, largo * .7, np.abs(u - em))


def e(*c):
    return lambda u, d, t: np.prod([q(u, d, t) for q in c], 0)


def ponto(u0, d0, ru, rd):
    return lambda u, d, t: suave(1.12, .92, np.hypot((u - u0) / ru, (d - d0) / rd))


def pintar(q, cores=None, lado=1024):
    k = {**CORES[q.nome], **(cores or {})}
    t = Tela(q, lado)
    esc = lambda h, f=.72: "".join(f"{int(max(0, min(1, x * f)) * 255):02x}" for x in cor(h))
    n = q.nome
    if n == "cima_f101":
        t.pano("blusa", k["blusa"])
        t.pano("gola", k["gola"], .10, 14)
        t.pano("manga", k["manga"], .07, 5)
        t.pano("punho", k["punho"])
        t.risco("punho", esc(k["punho"]), faixa(-1.1, -.9, .05))
        t.pano("corpete", k["corpete"])
        t.risco("corpete", esc(k["corpete"], .70), faixa(1.6, 1.85, .06))
        for u in (.5, .37, .63, .20, .80):
            t.risco("corpete", esc(k["corpete"], .66), traco(u, .0022))
        # cadarço em X na frente, no meio do corpete
        def cadarco(u, d, tt):
            x, y = (u - .5) / .040, (d - 2.6) / 2.6
            i = np.floor(y)
            w = y - i
            ok = (i >= 0) & (i < 4) & (np.abs(x) < 1)
            return ok * np.maximum(suave(.20, .10, np.abs(x - (2 * w - 1))), suave(.20, .10, np.abs(x + (2 * w - 1))))
        t.risco("corpete", k["cordao"], cadarco)
        for i in range(5):
            for s in (-1, 1):
                t.risco("corpete", k["cordao"], ponto(.5 + s * .040, 2.6 + 2.6 * i, .0062, .38))
        t.pano("saia", k["saia"], .13, 8)
        t.risco("saia", k["faixa"], faixa(-5.4, -3.4))
        t.risco("saia", esc(k["faixa"], .80), e(faixa(-5.0, -3.8, .1), lambda u, d, tt: suave(.55, .75, np.abs(((u * 44) % 1) * 2 - 1) + np.abs(d - (tt - 4.4)) / 1.3) * 0 + suave(.95, .80, np.abs(((u * 44) % 1) * 2 - 1) + np.abs(d - (tt - 4.4)) / .7)))
        t.risco("saia", esc(k["saia"], .75), faixa(-1.0, -.8, .06))
    elif n == "cima_m101":
        t.pano("camisa", k["camisa"])
        t.pano("gola", k["gola"])
        t.risco("gola", esc(k["gola"], .84), faixa(-1.0, -.85, .05))
        t.pano("manga", k["manga"], .07, 5)
        t.pano("punho", k["punho"])
        t.risco("punho", esc(k["punho"], .84), faixa(2.0, 2.15, .05))
        t.pano("gibao", k["gibao"])
        t.risco("gibao", k["faixa"], faixa(-99, 1.35))
        t.risco("gibao", k["cordao"], faixa(1.45, 1.62, .05))
        t.risco("gibao", esc(k["gibao"], .72), traco(.5, .0022))
        for i in range(3):
            t.risco("gibao", k["fivela"], ponto(.5 + .018, 23 + i * 6.0, .0085, .62))
        for u in (.25, .75):
            t.risco("gibao", esc(k["gibao"], .80), traco(u, .0020))
        t.pano("cava", k["cava"])
        t.pano("saia", k["saia"], .08, 8)
        t.risco("saia", k["faixa"], faixa(-2.4, -.0))
        t.risco("saia", k["cordao"], faixa(-2.75, -2.55, .05))
        t.pano("cinto", k["cinto"])
        t.risco("cinto", esc(k["cinto"], .74), lambda u, d, tt: np.maximum(faixa(.75, .9, .05)(u, d, tt), faixa(-.9, -.75, .05)(u, d, tt)))
        t.risco("cinto", k["fivela"], lambda u, d, tt: (np.maximum(np.abs(u - .5) / .030, np.abs(d - tt / 2) / 1.25) < 1) * (np.maximum(np.abs(u - .5) / .020, np.abs(d - tt / 2) / .72) > 1))
        t.risco("cinto", k["fivela"], lambda u, d, tt: (np.abs(u - .505) < .012) * (np.abs(d - tt / 2) < .16))
    elif n in ("calcado_f102", "calcado_m102", "calcado_f105", "calcado_m105"):
        t.pano("meia", k["meia"], .05, 4)
        t.risco("meia", esc(k["meia"], .86), lambda u, d, tt: suave(.55, .95, np.cos(u * 2 * np.pi * 26)) * .35)      # canelado
        t.pano("liga", k["liga"])
        t.pano("sapato", k["sapato"])
        t.risco("sapato", k["costura"], faixa(-99, .32, .06), .8)
        bico = lambda u, d, tt: suave(.30, .22, np.abs(u - .25) - .10 * np.clip((d / tt - .55) / .45, 0, 1))
        t.risco("sapato", k["costura"], e(faixa(.62 * 9.0, .62 * 9.0 + .22, .06), bico), .8)
        # tira com fivela no peito do pé (u = .25 é o bico)
        t.risco("sapato", esc(k["sapato"], .72), e(faixa(.9, 2.7, .08), lambda u, d, tt: suave(.21, .19, np.abs(u - .25))))
        t.risco("sapato", k["fivela"], lambda u, d, tt: (np.maximum(np.abs(u - .25) / .050, np.abs(d - 1.8) / 1.25) < 1) * (np.maximum(np.abs(u - .25) / .030, np.abs(d - 1.8) / .72) > 1))
        t.pano("sola", k["sola"])
    elif n.endswith("104"):                       # bota de aço: chapas de través, com junta escura, brilho em cima e debrum no cano
        t.pano("cano", k["aco"])
        chapas = lambda a, b: lambda u, d, tt: suave(b, a, np.abs((d / 2.4) % 1 - .0)) * suave(3.0, 3.6, d)
        t.risco("cano", k["junta"], chapas(.02, .16))
        t.risco("cano", esc(k["aco"], 1.18), lambda u, d, tt: suave(.20, .26, (d / 2.4) % 1) * suave(.42, .34, (d / 2.4) % 1) * suave(3.0, 3.6, d) * .8)
        t.risco("cano", k["friso"], faixa(-99, .9, .06))
        t.risco("cano", k["junta"], faixa(1.0, 1.25, .06))
        for i in range(12):
            t.risco("cano", k["friso"], ponto(i / 12 + .04, 2.1, .010, .30))
        t.pano("sola", k["sola"])
    elif "maos" in n:
        base, borda = (k["aco"], k["friso"]) if "aco" in k else (k["luva"], k["costura"])
        for u0 in (0, .5):
            t.chapa((u0, .41, u0 + .5, 1), base if "luva" in k else esc(k["junta"], .92))
        t.pano("cano", k.get("cano", base))
        t.risco("cano", borda, faixa(-99, .55, .06))
        if "aco" in k:
            t.pano("placa", base)
            t.risco("placa", k["junta"], lambda u, d, tt: suave(.16, .02, (d / 2.1) % 1))
            t.risco("placa", esc(base, 1.18), lambda u, d, tt: suave(.20, .26, (d / 2.1) % 1) * suave(.46, .36, (d / 2.1) % 1) * .8)
            t.risco("placa", borda, lambda u, d, tt: suave(.075, .045, np.minimum(u, 1 - u)))
            for i in range(4):
                t.risco("placa", borda, ponto(.18 + i * .213, 6.2, .028, .30))
    elif "faixa" in n:
        t.pano("faixa", k["faixa"])
        # pregas enviesadas, como pano torcido em volta da cintura
        t.risco("faixa", esc(k["faixa"], .74), lambda u, d, tt: suave(.80, .98, np.cos(2 * np.pi * (d / 1.9 + 1.5 * np.sin(2 * np.pi * u)))) * .8)
        t.pano("no", k["faixa"])
        t.risco("no", esc(k["faixa"], .70), lambda u, d, tt: suave(.75, .97, np.cos(2 * np.pi * (u * 3 + .10 * np.sin(d)))) * .8)
        t.pano("ponta", k["faixa"])
        t.risco("ponta", esc(k["faixa"], .74), lambda u, d, tt: suave(.80, .98, np.cos(2 * np.pi * u * 2.5)) * suave(.9, .2, d / tt) * .8)
        t.risco("ponta", k["franja"], faixa(-3.6, -3.1, .06))
        t.risco("ponta", k["franja"], lambda u, d, tt: faixa(-2.1, 0, .06)(u, d, tt) * suave(-.5, .1, np.cos(2 * np.pi * u * 9)))
    elif "baixo" in n:
        t.pano("quadril", k["calca"])
        t.risco("quadril", k["costura"], traco(.5, .0018))
        for s in "ed":
            t.pano("perna_" + s, k["calca"], .06, 3)
            for u in (.27, .77):
                t.risco("perna_" + s, k["costura"], traco(u, .0028), .7)
    elif "calcado" in n:
        t.pano("cano", k["cano"])
        t.risco("cano", k["costura"], traco(.5, .0), 0)
        if "dobra" in k:
            t.risco("cano", k["costura"], traco(.27, .0025))
            t.risco("cano", k["costura"], traco(.77, .0025))
            t.risco("cano", k["costura"], lambda u, d, tt: faixa(-9.6, -9.3, .07)(u, d, tt))
            correia = 14.8 if n.endswith("103") else 20.6          # altura do meio dela, da sola para cima; na bota baixa, a dobra a tapava
            t.risco("cano", k["dobra"], lambda u, d, tt: faixa(-correia - .8, -correia + .8, .08)(u, d, tt))
            t.risco("cano", k["fivela"], lambda u, d, tt: (np.maximum(np.abs(u - .30) / .030, np.abs(d - tt + correia) / 1.15) < 1) * (np.maximum(np.abs(u - .30) / .016, np.abs(d - tt + correia) / .60) > 1))
            t.pano("dobra", k["dobra"])
            t.risco("dobra", k["costura"], faixa(-1.2, -1.05, .05), .7)
        t.pano("sola", k["sola"])
    elif n == "treino_cima":
        t.pano("camiseta", k["camiseta"])
        t.pano("manga", k["manga"])
        t.risco("camiseta", k["faixa"], faixa(-99, 1.5))
        t.risco("manga", k["faixa"], faixa(-1.6, -.9))
    t.dobras_do_corpo()
    return t.imagem()
