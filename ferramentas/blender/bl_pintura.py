"""Tinta das roupas feitas por nós: pinta a textura por conta, em metros (roda dentro do Blender).

Não rode sozinho: é a biblioteca do bl_costura.py e dos bl_moldes_*.py. Cada grade do molde vira uma Tela.
A Tela sabe, para cada pixel, as medidas U (em volta) e V (ao longo) em metros e o lugar X, Y, Z no corpo.
Um galão de 1 cm tem 1 cm em qualquer parte da roupa.
"""
from __future__ import annotations

import math

import bpy
import numpy as np

from bl_molde import Grade, suave


def rgb(texto: str) -> np.ndarray:
    return np.array([int(texto[i:i + 2], 16) / 255 for i in (0, 2, 4)])


OURO = (rgb("5e3f1f"), rgb("a87b3a"), rgb("d9b267"), rgb("f7e6b4"))
PRATA = (rgb("3d4252"), rgb("8c93a6"), rgb("c3c9d6"), rgb("f6f8fc"))
COBRE = (rgb("4a2417"), rgb("95552f"), rgb("c98a57"), rgb("f2cfa3"))
SOMBRA_FRIA = rgb("a7a3bd")


class Tela:
    def __init__(self, g: Grade):
        self.g = g
        _, _, larg, alt = g.ret
        self.larg, self.alt = larg, alt
        fl = np.interp(np.clip((np.arange(alt) + 0.5 - 1) / (alt - 2), 0, 1), g.fl, np.arange(g.nl))
        fc = np.clip((np.arange(larg) + 0.5 - 1) / (larg - 2), 0, 1) * (g.nc - 1)
        self.linha, self.coluna = np.meshgrid(fl, fc, indexing="ij")
        self.U = g.em(g.U, self.linha, self.coluna)
        self.V = g.em(g.V, self.linha, self.coluna)
        P = g.em(g.P, self.linha, self.coluna)
        self.X, self.Y, self.Z = P[..., 0], P[..., 1], P[..., 2]
        self.ao = g.em(g.ao, self.linha, self.coluna) if g.ao is not None else np.ones((alt, larg))
        # V contado da outra ponta (gola, boca da manga...).
        self.Vf = g.em(np.broadcast_to(g.V[-1], g.V.shape), self.linha, self.coluna) - self.V
        self.px = max(float(g.V[-1].mean()) / alt, 1e-5)  # tamanho de um pixel em metros
        self.cor = np.ones((alt, larg, 3))

    # --- básicos -----------------------------------------------------------

    def encher(self, cor) -> "Tela":
        self.cor[:] = cor
        return self

    def por(self, cor, mascara) -> None:
        """Pinta a cor (fixa ou por pixel) onde a máscara (0 a 1) manda."""
        a = np.clip(mascara, 0, 1)[..., None]
        self.cor = self.cor * (1 - a) + np.asarray(cor) * a

    def vezes(self, cor, mascara=1.0) -> None:
        """Escurece multiplicando: a sombra pega a cor do pano."""
        a = np.broadcast_to(np.clip(mascara, 0, 1), self.U.shape)[..., None]
        self.cor = self.cor * (1 + (np.asarray(cor) - 1) * a)

    def clarear(self, quanto) -> None:
        a = np.clip(np.broadcast_to(quanto, self.U.shape), 0, 1)[..., None]
        self.cor = self.cor + (1 - self.cor) * a

    def dentro(self, dist, macio: float | None = None) -> np.ndarray:
        """1 onde a distância com sinal é negativa, com borda de um pixel."""
        w = macio or self.px * 1.1
        return np.clip(0.5 - dist / (2 * w), 0, 1)

    # --- pano ---------------------------------------------------------------

    def ambiente(self, tinta=SOMBRA_FRIA, forca: float = 1.0, de: float = 0.95, ate: float = 0.35) -> None:
        self.vezes(tinta, suave(de, ate, self.ao) * forca)

    def dobras(self, semente: int, quantas: int, comprimento=(0.12, 0.35), largura=(0.006, 0.02), forca: float = 0.35,
               vertical: bool = True, onde=1.0, tinta=SOMBRA_FRIA, giro: float = 0.18) -> None:
        """Pregas pintadas: riscos macios de sombra com um fio de luz do lado."""
        s = np.random.default_rng(semente)
        campo = np.zeros(self.U.shape)
        u0, u1, v0, v1 = self.U.min(), self.U.max(), self.V.min(), self.V.max()
        for _ in range(quantas):
            uc, vc = s.uniform(u0, u1), s.uniform(v0, v1)
            comp, larg = s.uniform(*comprimento), s.uniform(*largura)
            ang = s.normal(0, giro) + (0 if vertical else math.pi / 2)
            du, dv = self.U - uc, self.V - vc
            ao_longo = du * math.sin(ang) + dv * math.cos(ang)
            atraves = du * math.cos(ang) - dv * math.sin(ang) + 0.12 * ao_longo**2 / comp * s.choice([-1, 1])
            t = np.clip(1 - (ao_longo / (comp / 2)) ** 2, 0, 1)
            w = larg * (0.35 + 0.65 * t)
            risco = np.exp(-(atraves / w) ** 2) - 0.7 * np.exp(-((atraves - 1.9 * w) / w) ** 2)
            campo += risco * t * s.uniform(0.5, 1.0)
        campo *= onde
        self.vezes(tinta, np.clip(campo, 0, 1) * forca)
        self.clarear(np.clip(-campo, 0, 1) * forca * 0.35)

    def relevo(self, atributo: np.ndarray, forca: float, tinta=SOMBRA_FRIA) -> None:
        """Escurece o fundo das dobras que já existem na malha. atributo: por ponto da grade, -1 a 1."""
        a = self.g.em(atributo, self.linha, self.coluna)
        self.vezes(tinta, np.clip(-a, 0, 1) * forca)
        self.clarear(np.clip(a, 0, 1) * forca * 0.35)

    def tecido(self, forca: float = 0.02, passo: float = 0.0032) -> None:
        """Trama leve, para o pano rústico não parecer plástico."""
        trama = np.sin(self.U * 2 * np.pi / passo) * np.sin(self.V * 2 * np.pi / passo)
        s = np.random.default_rng(5)
        fio = borrar(s.normal(0, 1, self.U.shape), 0.8, 9) + borrar(s.normal(0, 1, self.U.shape), 9, 0.8)
        self.cor *= (1 + (trama * 0.6 + fio / max(fio.std(), 1e-9) * 0.6)[..., None] * forca)

    def manchas(self, semente: int, forca: float, raio_px: float = 60, tinta=SOMBRA_FRIA) -> None:
        s = np.random.default_rng(semente)
        n = borrar(s.normal(0, 1, self.U.shape), raio_px, raio_px)
        n /= max(n.std(), 1e-9)
        self.vezes(tinta, np.clip(n * 0.5, 0, 1) * forca)

    # --- acabamento -----------------------------------------------------------

    def costura(self, dist, tinta=SOMBRA_FRIA, forca: float = 0.6, largura: float = 0.0008) -> None:
        """Linha de costura: risco fino escuro com luz de um lado."""
        self.vezes(tinta * 0.8, np.exp(-(dist / largura) ** 2) * forca)
        self.clarear(np.exp(-((dist - 2.2 * largura) / largura) ** 2) * forca * 0.35)

    def pespontos(self, dist, ao_longo, cor, passo: float = 0.007, largura: float = 0.0007) -> None:
        traco = np.clip(0.5 + np.sin(ao_longo * 2 * np.pi / passo) * 3, 0, 1)
        self.por(cor, self.dentro(np.abs(dist) - largura) * traco)

    def sombra_de(self, dist, alcance: float = 0.012, forca: float = 0.45, tinta=SOMBRA_FRIA) -> None:
        """Sombra que um aplique joga no pano em volta (dist = distância com sinal até a borda dele)."""
        self.vezes(tinta, np.where(dist > 0, np.exp(-(dist / alcance) ** 2), 0) * forca)

    def metal(self, dist, meia: float, tons=OURO, sombra: float = 0.35, luz: float = -0.25) -> None:
        """Galão ou peça de metal: miolo claro, borda escura e um brilho. dist = distância ao eixo do
        galão, meia = meia largura dele."""
        n = dist / meia
        self.sombra_de(np.abs(dist) - meia, meia * 1.2, sombra)
        escuro, medio, claro, brilho = tons
        cor = (medio + (claro - medio) * suave(1.0, 0.2, np.abs(n - luz))[..., None])
        cor = cor + (brilho - cor) * np.exp(-((n - luz) / 0.22) ** 2)[..., None] * 0.85
        cor = cor + (escuro - cor) * suave(0.62, 1.0, np.abs(n))[..., None]
        self.por(cor, self.dentro(np.abs(dist) - meia))

    def joia(self, dist, raio: float, tons=OURO, contorno: float = 0.0012, sombra: float = 0.4) -> None:
        """Enfeite de forma qualquer (distância com sinal até a borda): enche com o metal em relevo."""
        self.sombra_de(dist, 0.004, sombra)
        escuro, medio, claro, brilho = tons
        fundo = np.clip(-dist / max(raio, 1e-6), 0, 1)
        gy, gx = np.gradient(dist)
        lado = (gy * 0.8 - gx * 0.6) / np.maximum(np.hypot(gx, gy), 1e-9)  # luz de cima, à esquerda
        cor = medio + (claro - medio) * np.clip(0.55 + 0.6 * lado, 0, 1)[..., None]
        cor = cor + (brilho - cor) * (np.clip(lado, 0, 1) ** 2 * suave(0, 0.5, fundo))[..., None] * 0.7
        cor = cor + (escuro - cor) * suave(contorno * 1.6, contorno * 0.4, -dist)[..., None]
        self.por(cor, self.dentro(dist))


def borrar(a: np.ndarray, sv: float, su: float) -> np.ndarray:
    """Desfoque gaussiano (sv na vertical e su na horizontal, em pixels), emendando nas pontas."""
    fv = np.fft.fftfreq(a.shape[0])[:, None]
    fu = np.fft.rfftfreq(a.shape[1])[None]
    filtro = np.exp(-2 * np.pi**2 * ((fv * sv) ** 2 + (fu * su) ** 2))
    return np.fft.irfft2(np.fft.rfft2(a) * filtro, a.shape)


def aco(tela: Tela, cor=None, semente: int = 3, forca: float = 1.0) -> Tela:
    """Metal polido de desenho: faixas de luz e sombra pela direção para onde a placa olha."""
    cor = rgb("b9c0cd") if cor is None else cor
    escuro = np.clip(cor * [0.60, 0.63, 0.72], 0, 1)
    tela.encher(cor)
    N = tela.g.em(tela.g.normais(), tela.linha, tela.coluna)
    N /= np.maximum(np.linalg.norm(N, axis=2, keepdims=True), 1e-9)
    az = np.arctan2(np.abs(N[..., 0]), -N[..., 1])  # 0 = frente, pi = costas
    luz = (np.exp(-((az - 0.55) / 0.16) ** 2) + 0.6 * np.exp(-((az - 0.95) / 0.07) ** 2)
           + 0.8 * np.exp(-((az - 2.45) / 0.20) ** 2))
    tela.vezes(escuro, (np.exp(-((az - 1.30) / 0.24) ** 2) * 0.55 + suave(0.0, -0.8, N[..., 2]) * 0.75
                        + np.exp(-(az / 0.20) ** 2) * 0.08) * forca)
    tela.clarear((luz * 0.55 * suave(-0.7, 0.0, N[..., 2]) + suave(0.25, 0.9, N[..., 2]) * 0.35) * forca)
    tela.manchas(semente, 0.14, 26, escuro)
    return tela


def couro(tela: Tela, cor, semente: int = 4) -> Tela:
    """Couro: manchas quentes, grão fino e a face mais clara no meio."""
    tela.encher(cor)
    tela.manchas(semente, 0.35, 34, rgb("8a6a58"))
    s = np.random.default_rng(semente + 50)
    grao = borrar(s.normal(0, 1, tela.U.shape), 1.6, 1.6)
    tela.cor *= 1 + (grao / max(grao.std(), 1e-9) * 0.022)[..., None]
    return tela


def perto_de(tela: Tela, pontos: np.ndarray) -> np.ndarray:
    """Distância de cada pixel (no lugar dele no corpo) até uma linha de pontos fechada, dos dois lados do corpo."""
    P = np.stack([np.abs(tela.X), tela.Y, tela.Z], -1).reshape(-1, 3)
    melhor = np.full(len(P), np.inf)
    for a, b in zip(pontos, np.roll(pontos, -1, 0)):
        d = b - a
        t = np.clip((P - a) @ d / max(d @ d, 1e-12), 0, 1)
        melhor = np.minimum(melhor, np.linalg.norm(P - a - t[:, None] * d, axis=1))
    return melhor.reshape(tela.U.shape)


def da_beira(tela: Tela) -> np.ndarray:
    """Distância até o lado mais perto da peça (colunas da ponta)."""
    g = tela.g
    U0 = g.em(np.broadcast_to(g.U[:, :1], g.U.shape), tela.linha, tela.coluna)
    U1 = g.em(np.broadcast_to(g.U[:, -1:], g.U.shape), tela.linha, tela.coluna)
    return np.minimum(tela.U - U0, U1 - tela.U)


# ----------------------------------------------------------------------------- formas (distância com sinal)

def circulo(u, v, r):
    return np.hypot(u, v) - r


def losango(u, v, a, b):
    """a = meia largura, b = meia altura."""
    return (np.abs(u) / a + np.abs(v) / b - 1) * a * b / math.hypot(a, b)


def caixa(u, v, a, b, canto: float = 0.0):
    x, y = np.abs(u) - a + canto, np.abs(v) - b + canto
    return np.hypot(np.maximum(x, 0), np.maximum(y, 0)) + np.minimum(np.maximum(x, y), 0) - canto


def estrela(u, v, r, pontas: int = 4, miolo: float = 0.32):
    """Estrela de pontas finas."""
    ang = np.arctan2(u, v)
    raio = np.hypot(u, v)
    passo = 2 * np.pi / pontas
    a = np.abs((ang + passo / 2) % passo - passo / 2)
    x, y = raio * np.cos(a), raio * np.sin(a)
    # Lado da ponta: da ponta (r, 0) ao vale (miolo*r no meio do passo).
    vx, vy = miolo * r * math.cos(passo / 2), miolo * r * math.sin(passo / 2)
    ex, ey = vx - r, vy
    n = math.hypot(ex, ey)
    return ((x - r) * -ey + y * ex) / n * -1


def traco(u, v, pontos, larg_a: float, larg_b: float | None = None, larg_meio: float | None = None):
    """Distância com sinal até um traço que passa pelos pontos, com largura mudando ao longo dele."""
    larg_b = larg_a if larg_b is None else larg_b
    p = np.array(pontos, float)
    comp = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    comp /= comp[-1]
    melhor = np.full(np.broadcast(u, v).shape, np.inf)
    for i in range(len(p) - 1):
        d = p[i + 1] - p[i]
        t = np.clip(((u - p[i, 0]) * d[0] + (v - p[i, 1]) * d[1]) / max(d @ d, 1e-12), 0, 1)
        s = comp[i] + (comp[i + 1] - comp[i]) * t
        w = larg_a + (larg_b - larg_a) * s
        if larg_meio is not None:
            w = w + (larg_meio - (larg_a + larg_b) / 2) * 4 * s * (1 - s)
        melhor = np.minimum(melhor, np.hypot(u - p[i, 0] - d[0] * t, v - p[i, 1] - d[1] * t) - w / 2)
    return melhor


def bezier(p0, p1, p2, p3, n: int = 14):
    t = np.linspace(0, 1, n)[:, None]
    p0, p1, p2, p3 = map(np.array, (p0, p1, p2, p3))
    return (1 - t)**3 * p0 + 3 * (1 - t)**2 * t * p1 + 3 * (1 - t) * t**2 * p2 + t**3 * p3


def ramo(u, v, tam: float, larg: float):
    """Flor-de-lis estilizada: folha do meio em gota, duas folhas de lado que viram para fora, cinta e pé.
    Vai de v = 0 a v = tam. larg = grossura das folhas de lado."""
    def folha(pontos, a, b, meio):
        return traco(u, v, bezier(*[(x * tam, y * tam) for x, y in pontos]), a * larg, b * larg, meio * larg)

    d = traco(u, v, [(0, tam * 0.30), (0, tam * 0.55), (0, tam)], larg * 0.7, larg * 0.05, larg * 2.1)
    for s in (-1, 1):
        d = np.minimum(d, folha([(0.05 * s, 0.30), (0.10 * s, 0.62), (0.34 * s, 0.86), (0.42 * s, 0.56)], 0.5, 0.15, 1.35))
        d = np.minimum(d, folha([(0.04 * s, 0.26), (0.10 * s, 0.10), (0.26 * s, 0.02), (0.30 * s, 0.17)], 0.5, 0.1, 1.0))
    d = np.minimum(d, traco(u, v, [(0, tam * 0.26), (0, tam * 0.12), (0, 0)], larg * 0.6, larg * 0.05, larg * 1.3))
    return np.minimum(d, caixa(u, v - tam * 0.28, tam * 0.13, larg * 0.42, larg * 0.3))


# ----------------------------------------------------------------------------- folha inteira

def montar_folha(telas: list[Tela], lado: int, nome: str) -> bpy.types.Image:
    """Junta as telas numa imagem só, com as bordas esticadas para o filtro da textura não pegar o vazio."""
    folha = np.zeros((lado, lado, 3))
    cheio = np.zeros((lado, lado), dtype=bool)
    for t in telas:
        x, y, larg, alt = t.g.ret
        if cheio[y:y + alt, x:x + larg].any() or x + larg > lado or y + alt > lado:
            raise RuntimeError(f"a tela {t.g.nome} cai fora da folha ou por cima de outra")
        folha[y:y + alt, x:x + larg] = t.cor
        cheio[y:y + alt, x:x + larg] = True
    for _ in range(8):
        for eixo, d in ((0, 1), (0, -1), (1, 1), (1, -1)):
            viz, v_cor = np.roll(cheio, d, eixo), np.roll(folha, d, eixo)
            novo = viz & ~cheio
            folha[novo] = v_cor[novo]
            cheio |= novo
    img = bpy.data.images.new(nome, lado, lado, alpha=False)
    px = np.ones((lado, lado, 4), dtype=np.float32)
    px[..., :3] = np.clip(folha, 0, 1)
    img.pixels.foreach_set(px.ravel())
    img.file_format = "PNG"
    img.pack()
    return img
