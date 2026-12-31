"""Mesa de costura: moldes para roupas feitas por nós (roda dentro do Blender).

Não rode sozinho: é a biblioteca do bl_costura.py e do bl_moldes_*.py. A ideia:

  - Toda roupa é um conjunto de GRADES (linhas x colunas de pontos). Tronco, manga, gola, cinto, estola e
    placa de armadura são grades. Isso dá malha limpa, UV sem conta e pintura em centímetros.
  - O corpo só serve de manequim: dele saem medidas (contorno em cada altura) e os pesos dos ossos. Nenhum
    vértice do VRoid entra na peça.
  - O manequim pode ser o do VRoid (Manequim) ou o nosso corpo (propria/bl_recostura.py): os moldes são os mesmos.
  - Eixos do Blender com VRM: z para cima, -y é a frente, +x é a esquerda do personagem.
"""
from __future__ import annotations

import math
from dataclasses import dataclass, field
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

import bl_comum as c


def suave(a, b, x):
    """0 antes de a, 1 depois de b, com curva suave no meio (a > b inverte)."""
    t = np.clip((np.asarray(x, dtype=float) - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def curva(x, pontos):
    """Curva suave que passa pelos pontos [(x, valor), ...]."""
    xs, ys = np.array(pontos, dtype=float).T
    x = np.clip(np.asarray(x, dtype=float), xs[0], xs[-1])
    # Tangentes de Fritsch-Carlson: não passa do ponto, então a roupa não ganha barriga onde não deve.
    d = np.diff(ys) / np.diff(xs)
    m = np.concatenate([[d[0]], np.where(d[:-1] * d[1:] > 0, 2 * d[:-1] * d[1:] / (d[:-1] + d[1:] + 1e-12), 0), [d[-1]]])
    i = np.clip(np.searchsorted(xs, x, side="right") - 1, 0, len(xs) - 2)
    h = xs[i + 1] - xs[i]
    t = (x - xs[i]) / h
    return ((2 * t**3 - 3 * t**2 + 1) * ys[i] + (t**3 - 2 * t**2 + t) * h * m[i]
            + (-2 * t**3 + 3 * t**2) * ys[i + 1] + (t**3 - t**2) * h * m[i + 1])


# ----------------------------------------------------------------------------- manequim

class Manequim:
    """O corpo base como referência: medidas, contornos e pesos."""

    def __init__(self, caminho: Path, sexo: str):
        c.cena_vazia()
        self.sexo = sexo
        self.dados: dict = {}  # o que o molde quer deixar escrito no .json da peça
        self.arm = c.importar_vrm(caminho)
        self.corpo = c.corpo()
        self.rosto = c.rosto()
        me = self.corpo.data
        self.P = np.array([v.co for v in me.vertices], dtype=float)
        self.N = np.array([v.normal for v in me.vertices], dtype=float)
        me.calc_loop_triangles()
        self.F = np.array([t.vertices for t in me.loop_triangles])
        self.ossos = [g.name for g in self.corpo.vertex_groups]
        self.W = np.zeros((len(self.P), len(self.ossos)))
        for v in me.vertices:
            for g in v.groups:
                self.W[v.index, g.group] = g.weight
        self.cab = {b.name.replace("J_Bip_", ""): np.array(b.head_local) for b in self.arm.data.bones}
        fr = self.rosto.data
        self.PR = np.array([v.co for v in fr.vertices], dtype=float)
        fr.calc_loop_triangles()
        self.medir([tuple(t.vertices) for t in fr.loop_triangles])

    def medir(self, faces_do_rosto) -> None:
        """Tudo o que os moldes leem, a partir de P, F, W, ossos, cab (nomes "L_UpperArm"...) e PR."""
        self.W /= np.maximum(self.W.sum(1, keepdims=True), 1e-9)
        self.bvh = BVHTree.FromPolygons(self.P.tolist(), self.F.tolist())
        braco = self._peso("UpperArm", "LowerArm", "Hand", "Index", "Middle", "Ring", "Little", "Thumb")
        self.braco = braco
        self.sem_braco = braco < 0.5
        self.bvh_rosto = BVHTree.FromPolygons(self.PR.tolist(), faces_do_rosto)
        # Alturas de referência; tudo nos moldes se apoia nelas, para servir aos dois corpos.
        self.z_tornozelo = self.cab["L_Foot"][2]
        self.z_joelho = self.cab["L_LowerLeg"][2]
        self.z_virilha = self.cab["L_UpperLeg"][2] - 0.08
        self.z_quadril = self.cab["C_Hips"][2]
        self.z_cintura = self.cab["C_Spine"][2] + 0.055
        self.z_peito = self.cab["C_UpperChest"][2]
        self.z_braco = self.cab["L_UpperArm"][2]
        self.x_ombro = self.cab["L_UpperArm"][0]
        self.y_braco = self.cab["L_UpperArm"][1]
        self.x_cotovelo = self.cab["L_LowerArm"][0]
        self.x_mao = self.cab["L_Hand"][0]
        self.z_pescoco = self.cab["C_Neck"][2]
        self.altura = self.PR[:, 2].max()

    def grupo(self, osso: str) -> str:
        """Nome do grupo de pesos na malha, a partir do nome usado aqui (o esqueleto nosso tem outros nomes)."""
        return osso

    def material(self, nome: str, parte: str, imagem) -> bpy.types.Material:
        """Material de um pedaço da peça; `parte` é "CLOTH" (pega a cor da receita) ou "FIXO"."""
        return material_mtoon(f"Fabrica_{nome}_{parte}", imagem)

    def _peso(self, *partes: str) -> np.ndarray:
        cols = [i for i, n in enumerate(self.ossos) if any(p in n for p in partes)]
        return self.W[:, cols].sum(1)

    def osso(self, curto: str) -> int:
        """Índice do osso pelo nome curto ("C_Hips", "L_UpperLeg"...)."""
        return self.ossos.index("J_Bip_" + curto)

    def contorno(self, z: float, centro_y: float, angulos: np.ndarray, faixa: float = 0.013) -> np.ndarray:
        """Raio do corpo (sem os braços) na altura z, em cada ângulo. É o contorno CONVEXO: pano não entra
        nas covas do corpo."""
        m = (np.abs(self.P[:, 2] - z) < faixa) & self.sem_braco
        q = self.P[m][:, :2] - np.array([0.0, centro_y])
        q = np.concatenate([q, q * [-1, 1]])  # o corpo é simétrico; o molde também
        dirs = np.stack([np.sin(angulos), -np.cos(angulos)], 1)
        # Raio do casco convexo pela função de apoio: menor corte entre os planos que o cercam.
        ap = np.linspace(0, 2 * np.pi, 180, endpoint=False)
        n = np.stack([np.sin(ap), -np.cos(ap)], 1)
        h = (q @ n.T).max(0)
        cos = dirs @ n.T
        with np.errstate(divide="ignore"):
            r = np.where(cos > 0.05, h / np.maximum(cos, 1e-6), np.inf)
        return r.min(1)

    def pesos_perto(self, P: np.ndarray, sem: tuple[str, ...] = (), so: tuple[str, ...] = ()) -> np.ndarray:
        """Pesos do ponto de pele mais perto de cada ponto (com mistura dentro do triângulo)."""
        forma = P.shape[:-1]
        saida = np.zeros((P.size // 3, len(self.ossos)))
        for k, p in enumerate(P.reshape(-1, 3)):
            q, _, f, _ = self.bvh.find_nearest(Vector(p))
            tri = self.F[f]
            saida[k] = baricentro(np.array(q), *self.P[tri]) @ self.W[tri]
        for i, n in enumerate(self.ossos):
            if any(s in n for s in sem) or (so and not any(s in n for s in so)):
                saida[:, i] = 0.0
        soma = saida.sum(1, keepdims=True)
        vazio = soma[:, 0] < 1e-6
        saida[vazio, self.osso("C_Hips")] = 1.0
        saida /= np.maximum(saida.sum(1, keepdims=True), 1e-9)
        return saida.reshape(*forma, -1)

    def afastar(self, P: np.ndarray, folga, voltas: int = 1) -> np.ndarray:
        """Empurra para fora o ponto que ficou a menos de `folga` da pele (ou dentro dela)."""
        q = P.reshape(-1, 3).copy()
        folga = np.broadcast_to(np.asarray(folga, dtype=float), P.shape[:-1]).ravel()
        for _ in range(voltas):
            for k, p in enumerate(q):
                perto, normal, _, _ = self.bvh.find_nearest(Vector(p))
                dist = (Vector(p) - perto).dot(normal)
                if dist < folga[k]:
                    q[k] = np.array(p) + np.array(normal) * (folga[k] - dist)
        return q.reshape(P.shape)


def baricentro(p, a, b, cc):
    v0, v1, v2 = b - a, cc - a, p - a
    d00, d01, d11, d20, d21 = v0 @ v0, v0 @ v1, v1 @ v1, v2 @ v0, v2 @ v1
    den = d00 * d11 - d01 * d01
    if abs(den) < 1e-20:
        return np.array([1.0, 0.0, 0.0])
    v, w = (d11 * d20 - d01 * d21) / den, (d00 * d21 - d01 * d20) / den
    return np.array([1 - v - w, v, w])


# ----------------------------------------------------------------------------- grades

@dataclass
class Grade:
    """Um pano: pontos em linhas (r) e colunas (c), pesos e o lugar dele na textura."""
    nome: str
    P: np.ndarray                         # (nl, nc, 3)
    W: np.ndarray | None = None           # (nl, nc, ossos)
    ret: tuple = (0, 0, 1, 1)             # retângulo na textura, em pixels: x, y (de baixo), larg, alt
    faces: np.ndarray | None = None       # (nl-1, nc-1) bool: quais existem
    inverter: bool = False                # troca o lado de fora
    pintar: bool = True                   # False: usa o UV de outra grade que já pintou este retângulo
    origem_u: float = 0.5                 # coluna (0 a 1) onde a medida U vale zero
    vinco: bool = False                   # sombreado de quina viva (placa de metal)
    fixo: bool = False                    # não recebe a cor de roupa da receita (metal, palha, couro)
    extra: dict = field(default_factory=dict)
    ao: np.ndarray | None = None

    def __post_init__(self):
        if self.faces is None:
            self.faces = np.ones((self.P.shape[0] - 1, self.P.shape[1] - 1), dtype=bool)
        self.fracoes()

    def fracoes(self) -> None:
        """Posição de cada linha na textura (proporcional ao comprimento) e medidas U e V em metros."""
        passo = np.linalg.norm(np.diff(self.P, axis=0), axis=2)
        media = passo.mean(1)
        self.fl = np.concatenate([[0], np.cumsum(media)]) / max(media.sum(), 1e-9)
        self.V = np.concatenate([np.zeros((1, self.P.shape[1])), np.cumsum(passo, axis=0)])
        lado = np.linalg.norm(np.diff(self.P, axis=1), axis=2)
        U = np.concatenate([np.zeros((self.P.shape[0], 1)), np.cumsum(lado, axis=1)], axis=1)
        col = self.origem_u * (self.P.shape[1] - 1)
        i = min(int(col), self.P.shape[1] - 2)
        self.U = U - (U[:, i] * (1 - (col - i)) + U[:, i + 1] * (col - i))[:, None]

    @property
    def nl(self) -> int:
        return self.P.shape[0]

    @property
    def nc(self) -> int:
        return self.P.shape[1]

    def em(self, valores: np.ndarray, linha, coluna) -> np.ndarray:
        """Lê um valor por ponto da grade em linha e coluna quebradas."""
        linha, coluna = np.broadcast_arrays(np.asarray(linha, float), np.asarray(coluna, float))
        l0 = np.clip(np.floor(linha).astype(int), 0, self.nl - 2)
        c0 = np.clip(np.floor(coluna).astype(int), 0, self.nc - 2)
        fl, fc = linha - l0, coluna - c0
        if valores.ndim == 3:
            fl, fc = fl[..., None], fc[..., None]
        return ((valores[l0, c0] * (1 - fc) + valores[l0, c0 + 1] * fc) * (1 - fl)
                + (valores[l0 + 1, c0] * (1 - fc) + valores[l0 + 1, c0 + 1] * fc) * fl)

    def normais(self) -> np.ndarray:
        du = np.gradient(self.P, axis=1)
        if np.allclose(self.P[:, 0], self.P[:, -1], atol=1e-5):  # tubo fechado
            du[:, 0] = du[:, -1] = (self.P[:, 1] - self.P[:, -2]) / 2
        n = np.cross(du, np.gradient(self.P, axis=0))
        n /= np.maximum(np.linalg.norm(n, axis=2, keepdims=True), 1e-9)
        return -n if self.inverter else n

    def linha_em_z(self, z: float, coluna=None) -> np.ndarray:
        """Linha (quebrada) em que a grade passa pela altura z, na coluna pedida ou em todas."""
        cols = range(self.nc) if coluna is None else [coluna]
        saida = []
        for k in cols:
            zs = self.em(self.P, np.arange(self.nl), np.full(self.nl, float(k)))[:, 2]
            saida.append(np.interp(z, np.maximum.accumulate(zs), np.arange(self.nl)))
        return np.array(saida) if coluna is None else saida[0]

    def coluna_em_x(self, linha: float, x: float, frente: bool = True) -> float:
        """Coluna em que a linha passa pelo x, na metade da frente (ou de trás) do tronco."""
        n = self.nc - 1
        cols = np.linspace(n * 0.25, n * 0.75, 60) if frente else np.linspace(-n * 0.25, n * 0.25, 60)
        xs = self.em(self.P, np.full(60, linha), cols % n)[:, 0]
        if not frente:
            xs, cols = xs[::-1], cols[::-1]
        return float(np.interp(x, np.maximum.accumulate(xs), cols))


def tubo(P: np.ndarray) -> np.ndarray:
    """Repete a primeira coluna no fim, para fechar o tubo."""
    return np.concatenate([P, P[:, :1]], axis=1)


def alisar(P: np.ndarray, livre: np.ndarray, voltas: int, forca: float = 0.5, fechado: bool = True) -> np.ndarray:
    """Suaviza os pontos marcados em `livre` pela média dos vizinhos. P sem a coluna repetida."""
    for _ in range(voltas):
        cima = np.concatenate([P[1:], P[-1:]])
        baixo = np.concatenate([P[:1], P[:-1]])
        if fechado:
            esq, dir_ = np.roll(P, 1, 1), np.roll(P, -1, 1)
        else:
            esq = np.concatenate([P[:, :1], P[:, :-1]], 1)
            dir_ = np.concatenate([P[:, 1:], P[:, -1:]], 1)
        media = (cima + baixo + esq + dir_) / 4
        P = np.where(livre[..., None], P + (media - P) * forca, P)
    return P


# ----------------------------------------------------------------------------- tronco e mangas

class Tronco:
    """Tubo da barra até o pescoço, com buraco para as mangas.

    raio(z, ang) -> folga em metros sobre o contorno convexo do corpo; ou, com `livre`, o próprio raio.
    """

    def __init__(self, m: Manequim, z_barra: float, folga, nc: int = 56, passo: float = 0.045,
                 loft: int = 12, folga_ombro: float = 0.012, z_axila: float | None = None,
                 cava: dict | None = None, gola_raio: tuple = (0.068, 0.066), gola_y: float | None = None,
                 gola_z: tuple | None = None, forma=None, mangas: bool = True, meia_cava: int = 4,
                 linhas_cava: int = 7):
        self.m = m
        cava = dict(cava or {})
        z_ax = z_axila if z_axila is not None else m.z_braco - 0.085
        n_baixo = max(int(round((z_ax - z_barra) / passo)), 2)
        zs = np.linspace(z_barra, z_ax, n_baixo + 1)
        ang = 2 * np.pi * (np.arange(nc) / nc - 0.5)
        P = np.zeros((n_baixo + 1 + loft, nc, 3))
        self.centro = lambda z: curva(z, [(0, 0.02), (m.z_virilha, 0.0), (m.z_cintura, -0.02),
                                          (m.z_peito, 0.0), (m.z_braco, m.y_braco - 0.008)])
        for i, z in enumerate(zs):
            cy = float(self.centro(z))
            r = m.contorno(max(z, m.z_tornozelo), cy, ang) + folga(z, ang)
            if forma is not None:
                r = forma(z, ang, r)
            P[i] = np.stack([r * np.sin(ang), cy - r * np.cos(ang), np.full(nc, z)], 1)
        # Da axila ao pescoço: leque de direções a partir do meio do peito, batendo no corpo sem os braços.
        pivo = np.array([0.0, self.centro(z_ax), z_ax - 0.02])
        gy = gola_y if gola_y is not None else m.cab["C_Neck"][1] - 0.004
        gz = gola_z or (m.z_pescoco - 0.022, m.z_pescoco + 0.012)  # altura na frente e atrás
        frente = (np.cos(ang) + 1) / 2
        gola = np.stack([gola_raio[0] * np.sin(ang), gy - gola_raio[1] * np.cos(ang),
                         gz[1] + (gz[0] - gz[1]) * frente], 1)
        gola = m.afastar(gola, folga_ombro * 0.5, 2)
        toco = np.abs(m.P[:, 0]) < m.x_ombro + 0.03
        f = m.F[toco[m.F].all(1)]
        bvh = BVHTree.FromPolygons(m.P.tolist(), f.tolist())
        dA, dG = P[n_baixo] - pivo, gola - pivo
        rA, rG = np.linalg.norm(dA, axis=1), np.linalg.norm(dG, axis=1)
        for j in range(1, loft + 1):
            t = j / loft
            for k in range(nc):
                a, b = dA[k] / rA[k], dG[k] / rG[k]
                w = math.acos(np.clip(a @ b, -1, 1))
                d = (math.sin((1 - t) * w) * a + math.sin(t * w) * b) / max(math.sin(w), 1e-6)
                chao = rA[k] * (1 - t) + rG[k] * t
                q = _ultimo_toque(bvh, pivo, d)
                base = chao if q is None else q + folga_ombro
                mist = suave(0.75, 1.0, t)  # perto do pescoço, vale o anel da gola
                fim = chao if q is None else max(chao, q + folga_ombro * 0.5)
                P[n_baixo + j, k] = pivo + d * (base * (1 - mist) + fim * mist)
            if j == loft:
                P[n_baixo + j] = gola
        esp = (nc - np.arange(nc)) % nc
        P = (P + P[:, esp] * [-1, 1, 1]) / 2
        self.nc, self.axila, self.loft = nc, n_baixo, loft
        furos = np.ones((P.shape[0] - 1, nc), dtype=bool)
        fixo = np.zeros(P.shape[:2], dtype=bool)
        fixo[:max(n_baixo - 2, 0)] = True
        fixo[-1] = True
        self.anel = None
        if mangas:
            c0, c1 = nc * 3 // 4 - meia_cava, nc * 3 // 4 + meia_cava
            l0, l1 = n_baixo + cava.get("desce", 0), n_baixo + cava.get("desce", 0) + linhas_cava
            volta = ([(l0, k) for k in range(nc * 3 // 4, c0, -1)] + [(l, c0) for l in range(l0, l1)]
                     + [(l1, k) for k in range(c0, c1)] + [(l, c1) for l in range(l1, l0, -1)]
                     + [(l0, k) for k in range(c1, nc * 3 // 4, -1)])
            self.volta = volta
            nm = len(volta)
            psi = 2 * np.pi * np.arange(nm) / nm
            ry, rz = cava.get("ry", 0.078), cava.get("rz", 0.082)
            xa = m.x_ombro + cava.get("x", 0.02)
            zc = m.z_braco + cava.get("dz", -0.012)
            anel = np.stack([xa + cava.get("inclina", -0.02) * np.cos(psi),
                             m.y_braco - ry * np.sin(psi) + cava.get("dy", 0.0), zc - rz * np.cos(psi)], 1)
            anel = m.afastar(anel, folga_ombro * 0.7)
            self.anel = anel
            for (l, k), p in zip(volta, anel):
                P[l, k] = p
                P[l, (nc - k) % nc] = p * [-1, 1, 1]
                fixo[l, k] = fixo[l, (nc - k) % nc] = True
            dentro = np.zeros(P.shape[:2], dtype=bool)
            dentro[l0 + 1:l1, c0 + 1:c1] = True
            furos[l0:l1, c0:c1] = False
            esp_c0 = nc - c1
            furos[l0:l1, esp_c0:esp_c0 + (c1 - c0)] = False
            meio = np.arange(P.shape[0])
            for l in meio[l0 + 1:l1]:  # pontos do buraco: só para não puxarem o alisamento
                for k in range(c0 + 1, c1):
                    t = (k - c0) / (c1 - c0)
                    P[l, k] = P[l, c0] * (1 - t) + P[l, c1] * t
                    P[l, nc - k] = P[l, k] * [-1, 1, 1]
            fixo |= dentro | dentro[:, esp]
        livre = ~fixo
        for _ in range(3):
            P = alisar(P, livre, 6, 0.5)
            sel = livre & (np.arange(P.shape[0])[:, None] >= n_baixo - 2)
            P[sel] = m.afastar(P[sel], folga_ombro * 0.8)
        P = alisar(P, livre, 2, 0.4)
        self.P, self.furos = P, furos

    def grade(self, nome: str, ret: tuple) -> Grade:
        return Grade(nome, tubo(self.P), ret=ret, faces=self.furos.copy())


def _ultimo_toque(bvh: BVHTree, origem: np.ndarray, d: np.ndarray, alcance: float = 0.5) -> float | None:
    """Distância da saída mais distante do corpo na direção d (raio de fora para dentro)."""
    fora = Vector(origem + d * alcance)
    q, _, _, dist = bvh.ray_cast(fora, Vector(-d), alcance)
    return None if q is None else alcance - dist


def manga(t: Tronco, x_fim: float, perfil: list, nl: int = 12, desce: list | None = None) -> np.ndarray:
    """Manga esquerda: anéis da cava até x_fim. perfil = [(t, raio_y, raio_z)], desce = [(t, dz)]."""
    m = t.m
    nm = len(t.anel)
    psi = 2 * np.pi * np.arange(nm) / nm
    P = np.zeros((nl + 1, nm, 3))
    P[0] = t.anel
    ts = np.linspace(0, 1, nl + 1)
    xa = t.anel[:, 0]
    ry = curva(ts, [(p[0], p[1]) for p in perfil])
    rz = curva(ts, [(p[0], p[2]) for p in perfil])
    dz = curva(ts, desce) if desce else np.zeros(nl + 1)
    for j in range(1, nl + 1):
        s = ts[j]
        x = xa * (1 - s) + x_fim * s
        oval = np.stack([x, m.y_braco - ry[j] * np.sin(psi), m.z_braco + dz[j] - rz[j] * np.cos(psi)], 1)
        mist = suave(0.0, 0.3, s)
        anel = np.stack([x, t.anel[:, 1], t.anel[:, 2]], 1)
        P[j] = anel * (1 - mist) + oval * mist
    return P


def barra_dobrada(P: np.ndarray, fim: int, dentro: float = 0.004, sobe: float = 0.03, linhas: int = 2) -> np.ndarray:
    """Linhas extras que viram para dentro na barra (fim = 0 ou -1): dá espessura e forro à borda."""
    borda, vizinha = (P[0], P[1]) if fim == 0 else (P[-1], P[-2])
    centro = borda.mean(0)
    dir_ = vizinha - borda
    dir_ /= np.maximum(np.linalg.norm(dir_, axis=1, keepdims=True), 1e-9)
    raio = centro - borda
    raio -= (raio * dir_).sum(1, keepdims=True) * dir_
    raio /= np.maximum(np.linalg.norm(raio, axis=1, keepdims=True), 1e-9)
    novas = [borda + raio * dentro + dir_ * sobe * k / linhas for k in range(0, linhas + 1)]
    return np.stack(novas)


def pesos_da_saia(m: Manequim, P: np.ndarray, W: np.ndarray, z_de: float, z_ate: float,
                  meio: float = 0.09, solta: float = 0.0, canela_max: float = 0.94) -> np.ndarray:
    """Abaixo de z_de a saia deixa de copiar a pele e passa a seguir as duas pernas, com passagem macia no
    meio (senão o pano rasga entre as pernas). z_ate = onde já vale só esta regra."""
    x, z = P[..., 0], P[..., 2]
    novo = np.zeros_like(W)
    esq = suave(-meio, meio, x)
    quadril = np.maximum(suave(m.z_virilha - 0.05, m.z_quadril + 0.03, z), solta)
    canela = suave(m.z_joelho + 0.10, m.z_joelho - 0.14, z) * canela_max
    for lado, parte in (("L", esq), ("R", 1 - esq)):
        novo[..., m.osso(f"{lado}_UpperLeg")] = (1 - quadril) * parte * (1 - canela)
        novo[..., m.osso(f"{lado}_LowerLeg")] = (1 - quadril) * parte * canela
    novo[..., m.osso("C_Hips")] = quadril
    mist = suave(z_de, z_ate, z)[..., None]
    return W * (1 - mist) + novo * mist


def alisar_pesos(W: np.ndarray, voltas: int, fechado: bool = True) -> np.ndarray:
    corpo = W[:, :-1] if fechado else W
    corpo = alisar(corpo, np.ones(corpo.shape[:2], dtype=bool), voltas, 0.5, fechado)
    return np.concatenate([corpo, corpo[:, :1]], 1) if fechado else corpo


# ----------------------------------------------------------------------------- por cima de outra grade

def faixa_sobre(base: Grade, nome: str, linhas: np.ndarray, colunas: np.ndarray, altura, ret: tuple,
                borda: float = 0.0, fechada: bool = False, **k) -> Grade:
    """Pano por cima de outro (cinto, estola, aplique): pega a superfície da base e sobe `altura`.
    Usa os pesos da base, então os dois andam juntos e um não atravessa o outro.
    altura: um número, ou uma por ponto (placa abaulada, saia de placas).
    linhas e colunas: matrizes com a posição (quebrada) de cada ponto na base."""
    linhas, colunas = np.broadcast_arrays(np.asarray(linhas, float), np.asarray(colunas, float))
    n = base.nc - 1
    cols = np.where(colunas < 0, colunas + n, np.where(colunas > n, colunas - n, colunas))
    P = base.em(base.P, linhas, cols)
    N = base.em(base.normais(), linhas, cols)
    N /= np.maximum(np.linalg.norm(N, axis=2, keepdims=True), 1e-9)
    h = np.full(P.shape[:2], altura)
    if borda:  # a borda desce até o pano de baixo: parece ter espessura
        h[0], h[-1] = borda, borda
        if not fechada:
            h[:, 0], h[:, -1] = borda, borda
    g = Grade(nome, P + N * h[..., None], ret=ret, **k)
    g.W = base.em(base.W.reshape(base.nl, base.nc, -1), linhas, cols)
    return g


# ----------------------------------------------------------------------------- luz guardada

def sombra_ambiente(m: Manequim, grades: list[Grade], alcance: float = 0.16, raios: int = 40,
                    corpo: bool = True) -> None:
    """Quanto cada ponto fica escondido da luz pelas dobras, pela gola, pelo cinto... Vai pintado na textura."""
    pts, faces, soma = [], [], 0
    for g in grades:
        pts.append(g.P.reshape(-1, 3))
        l, k = np.nonzero(g.faces)
        a = l * g.nc + k + soma
        faces += np.stack([a, a + 1, a + g.nc + 1, a + g.nc], 1).tolist()
        soma += g.P.shape[0] * g.P.shape[1]
    bvh = BVHTree.FromPolygons(np.concatenate(pts).tolist(), faces)
    i = np.arange(raios) + 0.5
    y = 1 - i / raios  # meia esfera
    r, t = np.sqrt(1 - y * y), math.pi * (1 + math.sqrt(5)) * i
    local = np.stack([r * np.cos(t), r * np.sin(t), y], 1)
    peso = y / y.sum()
    for g in grades:
        N = g.normais()
        ao = np.ones(g.P.shape[:2])
        for a in range(g.nl):
            for b in range(g.nc):
                n = N[a, b]
                lado = np.cross(n, [0.3, 0.5, 0.81])
                lado /= np.linalg.norm(lado)
                outro = np.cross(n, lado)
                o = Vector(g.P[a, b] + n * 0.003)
                tapa = 0.0
                for v, p in zip(local, peso):
                    d = Vector(lado * v[0] + outro * v[1] + n * v[2])
                    _, _, _, dist = bvh.ray_cast(o, d, alcance)
                    if dist is None and corpo:
                        _, _, _, dist = m.bvh.ray_cast(o, d, alcance)
                    if dist is not None:
                        tapa += p * (1 - dist / alcance) ** 0.5
                ao[a, b] = 1 - tapa
        g.ao = ao


# ----------------------------------------------------------------------------- malha final

def montar_malha(m: Manequim, nome: str, grades: list[Grade], lado: int, imagem) -> bpy.types.Object:
    verts, faces, uvs, lisas, pesos = [], [], [], [], []
    # O "_CLOTH" no nome é o que faz a cor de roupa da receita pegar; o "_FIXO" fica sempre como foi pintado.
    materiais = [n for n, fixo in (("CLOTH", False), ("FIXO", True)) if any(g.fixo == fixo for g in grades)]
    soma = 0
    for g in grades:
        verts.append(g.P.reshape(-1, 3))
        pesos.append(g.W.reshape(-1, g.W.shape[-1]))
        x, y, larg, alt = g.ret
        # Meio pixel de margem para a textura do vizinho não vazar.
        fu = (x + 1 + np.linspace(0, 1, g.nc) * (larg - 2)) / lado
        fv = (y + 1 + g.fl * (alt - 2)) / lado
        for l, k in zip(*np.nonzero(g.faces)):
            a = soma + l * g.nc + k
            quad = [(a, fu[k], fv[l]), (a + 1, fu[k + 1], fv[l]), (a + g.nc + 1, fu[k + 1], fv[l + 1]),
                    (a + g.nc, fu[k], fv[l + 1])]
            p = [g.P.reshape(-1, 3)[q[0] - soma] for q in quad]
            # Canto repetido (ponta de chapéu, bico de estola): vira triângulo.
            quad = [q for i, q in enumerate(quad) if np.linalg.norm(p[i] - p[i - 1]) > 1e-6]
            if len(quad) < 3:
                continue
            if g.inverter:
                quad.reverse()
            faces.append([q[0] for q in quad])
            uvs += [(q[1], q[2]) for q in quad]
            lisas.append((not g.vinco, materiais.index("FIXO" if g.fixo else "CLOTH")))
        soma += g.nl * g.nc
    verts, pesos = np.concatenate(verts), np.concatenate(pesos)
    # Costura: junta pontos no mesmo lugar (tronco com manga, fim de tubo). O UV é por canto, não se perde.
    _, primeiro, junto = np.unique(np.round(verts, 5), axis=0, return_index=True, return_inverse=True)
    junto = junto.reshape(-1)
    usados = np.unique(junto[np.concatenate([np.array(f) for f in faces])])
    novo = np.full(len(primeiro), -1)
    novo[usados] = np.arange(len(usados))
    conta = np.zeros(len(primeiro))
    soma_p = np.zeros((len(primeiro), pesos.shape[1]))
    np.add.at(soma_p, junto, pesos)
    np.add.at(conta, junto, 1)
    pesos = (soma_p / conta[:, None])[usados]
    pontos = verts[primeiro][usados]
    faces = [[int(novo[junto[i]]) for i in f] for f in faces]
    # Depois de costurar, uma face pode ter perdido um canto.
    boas, uv_boas, li = [], [], 0
    lisas_boas = []
    for f, l in zip(faces, lisas):
        u = uvs[li:li + len(f)]
        li += len(f)
        if len(set(f)) == len(f):
            for i in range(1, len(f) - 1):  # já em triângulos, como sai no .vrm
                boas.append([f[0], f[i], f[i + 1]])
                uv_boas += [u[0], u[i], u[i + 1]]
                lisas_boas.append(l)
    me = bpy.data.meshes.new(nome)
    me.from_pydata(pontos.tolist(), [], boas)
    me.validate()
    camada = me.uv_layers.new(name="UVMap")
    camada.data.foreach_set("uv", np.array(uv_boas, dtype=np.float32).ravel())
    me.polygons.foreach_set("use_smooth", [x[0] for x in lisas_boas])
    me.polygons.foreach_set("material_index", [x[1] for x in lisas_boas])
    for n in materiais:
        me.materials.append(m.material(nome, n, imagem))
    ob = bpy.data.objects.new(nome, me)
    bpy.context.scene.collection.objects.link(ob)
    pesos[pesos < 0.01] = 0.0
    ordem = np.sort(pesos, axis=1)[:, -4:-3]
    pesos[pesos < ordem] = 0.0
    pesos /= pesos.sum(1, keepdims=True)
    for i, osso in enumerate(m.ossos):
        quem = np.nonzero(pesos[:, i])[0]
        if len(quem):
            vg = ob.vertex_groups.new(name=m.grupo(osso))
            for q in quem:
                vg.add([int(q)], float(pesos[q, i]), "REPLACE")
    ob.parent = m.arm
    ob.modifiers.new("Armature", "ARMATURE").object = m.arm
    me.update()
    return ob


def material_mtoon(nome: str, imagem: bpy.types.Image) -> bpy.types.Material:
    """MToon com os mesmos números das roupas do VRoid, para a luz cair igual nas duas."""
    mat = bpy.data.materials.new(nome)
    mat.use_nodes = True
    ext = mat.vrm_addon_extension.mtoon1
    ext.enabled = True
    ext.alpha_mode = "OPAQUE"
    ext.double_sided = True
    ext.pbr_metallic_roughness.base_color_factor = (1, 1, 1, 1)
    ext.pbr_metallic_roughness.base_color_texture.index.source = imagem
    t = ext.extensions.vrmc_materials_mtoon
    t.shade_multiply_texture.index.source = imagem
    t.shade_color_factor = (0.624, 0.672, 0.930)
    t.shading_shift_factor = -0.05
    t.shading_toony_factor = 0.95
    t.gi_equalization_factor = 0.9
    t.rim_lighting_mix_factor = 1.0
    t.parametric_rim_color_factor = (0.0509, 0.0509, 0.0509)
    t.parametric_rim_fresnel_power_factor = 100.0
    t.parametric_rim_lift_factor = 0.1
    t.outline_width_mode = "worldCoordinates"
    t.outline_width_factor = 0.0008
    t.outline_color_factor = (0.0612, 0.0086, 0.0144)
    t.outline_lighting_mix_factor = 0.0
    return mat
