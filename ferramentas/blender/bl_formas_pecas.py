"""A18 — Copia as formas do corpo e do rosto para uma peça (roda dentro do Blender).

Uso (o formas.py, o separar.py e o costura.py chamam isto sozinhos):
  blender -b --python bl_formas_pecas.py -- --trabalhos lista.json
  lista.json: [{"formas": corpo_formas.vrm, "entrada": cima/x.vrm, "saida": pecas/_formas/x.json,
                "nome": "x", "tipo": "cima", "rigida": false}, ...]
  A peça "corpo" (entrada = corpo_careca.vrm) guarda as formas do corpo e do rosto.

Só lê os .vrm (direto do arquivo, sem o add-on): nenhum é alterado. Sai um .json por peça com quanto cada
ponto anda em cada forma, na mesma ordem dos pontos do .vrm. O plugin (nucleo/formas.gd) soma isso na malha
só quando a receita pede uma forma; com tudo em zero, a malha é a original.

Como copia:
  - cada ponto da peça anda como o ponto mais perto da pele (corpo: força cheia até 8 cm, some aos 22 cm;
    rosto, só para cabelo e chapéu: até 0,5 cm, some a 3 cm);
  - pano folgado é alisado entre vizinhos, e a folga sobre a pele não some em nenhum extremo;
  - placa, elmo e chapéu ("rigida" no pecas_proprias.json) seguem uma curva só por pedaço: a placa cresce
    junto com o corpo sem marcar as curvas dele; botão e fivela andam inteiros, sem esticar.
"""
from __future__ import annotations

import argparse
import base64
import json
import os
import sys
import time
import traceback
import zlib
from pathlib import Path

import numpy as np
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
from bl_mascara import Glb  # noqa: E402
from formas_dados import COMBINACOES, LIMITES, VERSAO  # noqa: E402

# Corpo e rosto: até onde a peça segue a pele com força cheia, e onde deixa de seguir (metros).
ALCANCE = {"corpo_": (0.08, 0.22), "rosto_": (0.005, 0.03)}
SEGUEM_O_ROSTO = ("cabelo", "cabeca")
# Pedaço solto até este tamanho (botão, fivela) anda inteiro.
PEDACO_PEQUENO = 0.05
# Folga que não pode sumir entre a peça e a pele.
FOLGA = 0.004
# Do que passa disso, quanto uma forma sozinha pode gastar (várias ligadas ao mesmo tempo somam).
PARTE_DA_FOLGA = 0.12
# Pedaços diferentes a menos que isto um do outro são camadas da mesma roupa.
CAMADA = 0.016
# Placa maior que isto (couraça) é só muito alisada: numa curva só ela não acompanharia a cintura.
PLACA_GRANDE = 0.25
# Movimento menor que isto não é guardado.
MOVIMENTO_MIN = 2e-5


def juntar(pos: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """Pontos repetidos na costura do UV contam como um só: (primeiro de cada, a qual pertence)."""
    _, primeiro, junto = np.unique(np.round(pos, 5), axis=0, return_index=True, return_inverse=True)
    return primeiro, junto.reshape(-1)


def normais(pos: np.ndarray, faces: np.ndarray) -> np.ndarray:
    n = np.cross(pos[faces[:, 1]] - pos[faces[:, 0]], pos[faces[:, 2]] - pos[faces[:, 0]])
    soma = np.zeros_like(pos)
    for i in range(3):
        np.add.at(soma, faces[:, i], n)
    return soma / np.maximum(np.linalg.norm(soma, axis=1), 1e-12)[:, None]


def pares_de(faces: np.ndarray) -> np.ndarray:
    p = np.concatenate([faces[:, [0, 1]], faces[:, [1, 2]], faces[:, [2, 0]]])
    p = np.unique(np.sort(p, axis=1), axis=0)
    p = p[p[:, 0] != p[:, 1]]
    return np.concatenate([p, p[:, ::-1]])


def pedacos(n: int, pares: np.ndarray) -> np.ndarray:
    """Número do pedaço solto de cada ponto."""
    r = np.arange(n)
    while len(pares):
        novo = r.copy()
        np.minimum.at(novo, pares[:, 0], r[pares[:, 1]])
        novo = novo[novo]
        if (novo == r).all():
            break
        r = novo
    return r


def encostados(p: np.ndarray, partes: np.ndarray) -> np.ndarray:
    """Liga pontos vizinhos de pedaços diferentes (forro e barra, cinto e casaco), para uma camada não passar
    pela outra: elas alisam juntas."""
    kd = KDTree(len(p))
    for i, x in enumerate(p.tolist()):
        kd.insert(x, i)
    kd.balance()
    pares = []
    for i, x in enumerate(p.tolist()):
        outros = [j for _, j, _ in sorted(kd.find_range(x, CAMADA), key=lambda a: a[2]) if partes[j] != partes[i]]
        pares += [(i, j) for j in outros[:4]] + [(j, i) for j in outros[:4]]
    return np.array(pares, dtype=np.int64).reshape(-1, 2)


def alisar(valor: np.ndarray, pares: np.ndarray, voltas: int, quanto: np.ndarray) -> np.ndarray:
    conta = np.bincount(pares[:, 0], minlength=len(valor))[:, None]
    for _ in range(voltas):
        soma = np.zeros_like(valor)
        np.add.at(soma, pares[:, 0], valor[pares[:, 1]])
        valor = np.where(conta > 0, valor + (soma / np.maximum(conta, 1) - valor) * quanto, valor)
    return valor


def suave(a: float, b: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def superficies(glb: Glb) -> list[dict]:
    saida, vistas = [], set()
    for malha in glb.json["meshes"]:
        nomes = malha.get("extras", {}).get("targetNames", [])
        for p in malha["primitives"]:
            at = p["attributes"]
            pos = glb.acessor(at["POSITION"]).astype(np.float64)
            chave = f"{glb.json['materials'][p['material']]['name']}|{len(pos)}"
            if chave in vistas:
                raise RuntimeError(f"{glb.nome}: duas superfícies iguais ({chave})")
            vistas.add(chave)
            saida.append({
                "chave": chave, "pos": pos, "faces": glb.acessor(p["indices"]).reshape(-1, 3).astype(np.int64),
                "uv": glb.acessor(at["TEXCOORD_0"]).astype(np.float64),
                "nomes": nomes or p.get("extras", {}).get("targetNames", []), "alvos": p.get("targets", []),
            })
    return saida


def acessor_esparso(glb: Glb, i: int) -> np.ndarray:
    a = glb.json["accessors"][i]
    valor = glb.acessor(i).astype(np.float64) if "bufferView" in a else np.zeros((a["count"], 3))
    if "sparse" in a:
        s = a["sparse"]
        tipo = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32}[s["indices"]["componentType"]]
        vi = glb.json["bufferViews"][s["indices"]["bufferView"]]
        vv = glb.json["bufferViews"][s["values"]["bufferView"]]
        ind = np.frombuffer(glb.bin, tipo, s["count"], vi.get("byteOffset", 0) + s["indices"].get("byteOffset", 0))
        val = np.frombuffer(glb.bin, np.float32, s["count"] * 3,
                            vv.get("byteOffset", 0) + s["values"].get("byteOffset", 0))
        valor[ind] = val.reshape(-1, 3)
    return valor


class Pele:
    """Uma malha do corpo (pele do corpo ou rosto inteiro), com as formas dela."""

    def __init__(self, sups: list[dict], glb: Glb, prefixo: str):
        self.sups, self.prefixo = sups, prefixo
        self.pos = np.concatenate([s["pos"] for s in sups])
        soma = 0
        for s in sups:
            s["inicio"] = soma
            soma += len(s["pos"])
        self.formas: dict[str, np.ndarray] = {}
        for nome in [n for n in sups[0]["nomes"] if n.startswith(prefixo)]:
            self.formas[nome] = np.concatenate(
                [acessor_esparso(glb, s["alvos"][s["nomes"].index(nome)]["POSITION"]) for s in sups])
        # Para medir folga, só a pele: olho, cílio e boca são outras superfícies.
        self.pele = np.concatenate([s["faces"] + s["inicio"] for s in sups if "_SKIN" in s["chave"].upper()])
        primeiro, junto = juntar(self.pos)
        self.normal = normais(self.pos[primeiro], junto[self.pele])[junto]
        self.arvore = BVHTree.FromPolygons(self.pos.tolist(), self.pele.tolist())

    def perto(self, pontos: np.ndarray) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
        """Para cada ponto: face da pele mais perto, pesos dentro dela e distância."""
        face, lugar, dist = np.zeros(len(pontos), np.int64), np.zeros((len(pontos), 3)), np.zeros(len(pontos))
        for i, p in enumerate(pontos.tolist()):
            lugar[i], _, face[i], dist[i] = self.arvore.find_nearest(p)
        a, b, c = (self.pos[self.pele[face][:, i]] for i in range(3))
        v0, v1, v2 = b - a, c - a, lugar - a

        def d(x: np.ndarray, y: np.ndarray) -> np.ndarray:
            return (x * y).sum(1)

        den = np.maximum(d(v0, v0) * d(v1, v1) - d(v0, v1) ** 2, 1e-20)
        v = (d(v1, v1) * d(v2, v0) - d(v0, v1) * d(v2, v1)) / den
        w = (d(v0, v0) * d(v2, v1) - d(v0, v1) * d(v2, v0)) / den
        pesos = np.clip(np.stack([1 - v - w, v, w], 1), 0, 1)
        return face, pesos / pesos.sum(1)[:, None], dist

    def no_lugar(self, valor: np.ndarray, face: np.ndarray, pesos: np.ndarray) -> np.ndarray:
        return (valor[self.pele[face]] * pesos[:, :, None]).sum(1)


def curva_do_pedaco(pontos: np.ndarray, valor: np.ndarray, peso: np.ndarray) -> np.ndarray:
    """A curva suave (segundo grau) que melhor imita o movimento dos pontos do pedaço."""
    x, y, z = ((pontos - pontos.mean(0)) / max(np.ptp(pontos, axis=0).max(), 1e-6)).T
    um = np.ones_like(x)
    colunas = [um, x, y, z] if len(pontos) < 40 else [um, x, y, z, x * x, y * y, z * z, x * y, y * z, x * z]
    a = np.stack(colunas, 1)
    # Um pouco de freio, para pedaço chato não inventar movimento fora do plano dele.
    m = a.T @ (a * peso[:, None]) + np.diag([1e-6] + [1e-3 * peso.sum()] * (len(colunas) - 1))
    return a @ np.linalg.solve(m, a.T @ (valor * peso[:, None]))


def copiar(sups: list[dict], peles: list[Pele], tipo: str, rigida: bool) -> dict[str, np.ndarray]:
    """Movimento de cada ponto da peça (todas as superfícies juntas) em cada forma."""
    pos = np.concatenate([s["pos"] for s in sups])
    soma, faces = 0, []
    for s in sups:
        faces.append(s["faces"] + soma)
        soma += len(s["pos"])
    primeiro, junto = juntar(pos)
    p = pos[primeiro]
    pares = pares_de(junto[np.concatenate(faces)])
    partes = pedacos(len(p), pares)
    if tipo != "cabelo":
        camadas = encostados(p, partes)
        pares = np.concatenate([pares, camadas])
    # Na armadura, só o metal é duro; a malha e o forro são pano.
    duro = np.zeros(len(p), bool)
    if rigida:
        tem_metal = any("_FIXO" in s["chave"].upper() for s in sups)
        duro[junto] = np.concatenate([np.full(len(s["pos"]), not tem_metal or "_FIXO" in s["chave"].upper())
                                      for s in sups])
    saida: dict[str, np.ndarray] = {}
    for pele in peles:
        if pele.prefixo == "rosto_" and tipo not in SEGUEM_O_ROSTO:
            continue
        face, pesos, dist = pele.perto(p)
        n = pele.no_lugar(pele.normal, face, pesos)
        n /= np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None]
        folga = ((p - pele.no_lugar(pele.pos, face, pesos)) * n).sum(1)
        ate, some = ALCANCE[pele.prefixo]
        forca = 1.0 - suave(ate, some, dist)
        # Colado na pele, o movimento é o dela; quanto mais folgado, mais alisado.
        solto = suave(0.004, 0.03, dist)[:, None]
        for nome, movimento in pele.formas.items():
            exato = pele.no_lugar(movimento, face, pesos)
            d = exato * forca[:, None]
            if np.abs(d).max() < MOVIMENTO_MIN:
                continue
            d = alisar(d, pares, 12, 0.15 + 0.85 * solto)
            grudar = np.ones(len(p), bool)
            if rigida:
                d = alisar(d, pares, 40, duro[:, None] * 0.9)
            for k in np.unique(partes):
                eu = partes == k
                tamanho = np.ptp(p[eu], axis=0).max()
                if tamanho <= PEDACO_PEQUENO and tipo != "cabelo":
                    # O pedaço inteiro anda como a parte dele que está mais perto da pele.
                    peso = np.exp(-(dist[eu] - dist[eu].min()) / 0.005)
                    d[eu] = (d[eu] * peso[:, None]).sum(0) / peso.sum()
                    grudar[eu] = False
                elif duro[eu].all() and tamanho <= PLACA_GRANDE and eu.sum() >= 12:
                    d[eu] = curva_do_pedaco(p[eu], d[eu], 0.05 + forca[eu])
            # A folga não some, nem em +1 nem em -1. Vale onde a pele está perto.
            sobra = np.maximum(folga - FOLGA, 0.0) * PARTE_DA_FOLGA
            fora = ((d - exato) * n).sum(1)
            ajuste = np.where((dist < ate) & grudar, np.clip(fora, -sobra, sobra) - fora, 0.0)
            if rigida:
                # Na placa o conserto também é suave, senão ela marcaria a pele de baixo.
                ajuste = alisar(ajuste[:, None], pares, 25, duro[:, None] * 0.7)[:, 0]
            d = d + n * ajuste[:, None]
            if tipo != "cabelo":
                d = alisar(d, pares, 2, np.where(dist > 0.004, 0.4, 0.0)[:, None] * grudar[:, None])
                if len(camadas):
                    # Camadas da mesma roupa terminam andando o mesmo tanto, senão o forro fura a barra.
                    d = alisar(d, camadas, 6, np.where(dist > 0.004, 0.5, 0.0)[:, None] * grudar[:, None])
            saida[nome] = d[junto]
    return saida


def fora_da_pele(pos: np.ndarray, formas: dict, pele: Pele, valores: dict) -> np.ndarray:
    """Quanto cada ponto da peça está para fora da pele com estas formas (negativo = dentro)."""
    corpo, peca = pele.pos.copy(), pos.copy()
    for nome, v in valores.items():
        if nome in pele.formas:
            corpo += pele.formas[nome] * v
        if nome in formas:
            peca += formas[nome] * v
    arvore = BVHTree.FromPolygons(corpo.tolist(), pele.pele.tolist())
    fora = np.zeros(len(peca))
    for i, p in enumerate(peca.tolist()):
        a, n, _, dist = arvore.find_nearest(p)
        lado = (p[0] - a.x) * n.x + (p[1] - a.y) * n.y + (p[2] - a.z) * n.z
        fora[i] = dist if lado >= 0 else -dist
    return fora


def extremos() -> dict[str, dict[str, float]]:
    casos = {}
    for nome, (menor, maior) in LIMITES.items():
        casos[f"{nome} {menor:g}"], casos[f"{nome} {maior:g}"] = {nome: menor}, {nome: maior}
    casos.update(COMBINACOES)
    return casos


def empacotar(sups: list[dict], formas: dict[str, np.ndarray]) -> dict:
    """Uma lista por superfície do .vrm: só os pontos que andam, com o quanto a posição e a normal mudam."""
    saida, soma = {}, 0
    for s in sups:
        fim = soma + len(s["pos"])
        primeiro, junto = juntar(s["pos"])
        base, faces = s["pos"][primeiro], junto[s["faces"]]
        guardadas = {}
        for nome, d in formas.items():
            eu = d[soma:fim]
            if np.abs(eu).max() < MOVIMENTO_MIN:
                continue
            metade = eu[primeiro] * 0.5
            giro = (normais(base + metade, faces) - normais(base - metade, faces))[junto]
            quais = np.nonzero((np.abs(eu).max(1) >= MOVIMENTO_MIN) | (np.abs(giro).max(1) > 0.004))[0]
            # Arredondar em potência de dois (8 micrômetros) faz o arquivo encolher.
            cru = quais.astype("<i4").tobytes()
            cru += (np.round(eu[quais] * 2 ** 17) / 2 ** 17).astype("<f4").tobytes()
            cru += (np.round(giro[quais] * 2 ** 9) / 2 ** 9).astype("<f4").tobytes()
            guardadas[nome] = [len(quais), base64.b64encode(zlib.compress(cru, 9)).decode("ascii")]
        saida[s["chave"]] = guardadas
        soma = fim
    return saida


_peles: dict[Path, list[Pele]] = {}


def peles_de(caminho: Path) -> list[Pele]:
    if caminho not in _peles:
        glb = Glb(caminho)
        sups = superficies(glb)
        corpo = [s for s in sups if "BODY_00_SKIN" in s["chave"].upper()]
        rosto = [s for s in sups if "BODY_00_SKIN" not in s["chave"].upper()]
        _peles[caminho] = [Pele(corpo, glb, "corpo_"), Pele(rosto, glb, "rosto_")]
        if not all(p.formas for p in _peles[caminho]):
            raise RuntimeError("corpo_formas.vrm não tem formas (rode 'formas.py criar' antes)")
    return _peles[caminho]


def do_corpo(sups: list[dict], peles: list[Pele]) -> dict[str, np.ndarray]:
    """O corpo tem os mesmos pontos, na mesma ordem: é só copiar."""
    formas: dict[str, np.ndarray] = {}
    total, soma = sum(len(s["pos"]) for s in sups), 0
    achar = {o["chave"]: (o, pele) for pele in peles for o in pele.sups}
    for s in sups:
        o, pele = achar[s["chave"]]
        if np.abs(o["uv"] - s["uv"]).max() > 1e-4 or np.abs(o["pos"] - s["pos"]).max() > 1e-3:
            raise RuntimeError(f"corpo_formas.vrm não é este corpo ({s['chave']}): pontos em outra ordem")
        for nome, d in pele.formas.items():
            destino = formas.setdefault(nome, np.zeros((total, 3)))
            destino[soma:soma + len(s["pos"])] = d[o["inicio"]:o["inicio"] + len(s["pos"])]
        soma += len(s["pos"])
    return formas


def conferir(pos: np.ndarray, formas: dict, pele: Pele, dados: dict) -> None:
    """Procura, nos extremos e nas combinações, ponto da peça que entrou na pele e antes estava fora."""
    antes = fora_da_pele(pos, formas, pele, {})
    pior, conta = "", 0
    for caso, valores in extremos().items():
        if not any(n in formas for n in valores):
            continue
        depois = fora_da_pele(pos, formas, pele, valores)
        novos = int(((depois < -0.001) & (depois < antes - 0.001) & (antes > -0.004)).sum())
        if novos > conta:
            pior, conta = caso, novos
    dados["entra_pct"], dados["entra_em"] = round(100 * conta / len(pos), 2), pior
    if conta > 0.01 * len(pos):
        dados["avisos"].append(f"{100 * conta / len(pos):.1f}% dos pontos entram na pele em {pior}")


def fazer(t: dict) -> dict:
    peles = peles_de(Path(t["formas"]))
    sups = superficies(Glb(Path(t["entrada"])))
    pos = np.concatenate([s["pos"] for s in sups])
    dados: dict = {"versao": VERSAO, "nome": t["nome"], "tipo": t["tipo"], "rigida": bool(t.get("rigida")), "avisos": []}
    if t["tipo"] == "corpo":
        formas = do_corpo(sups, peles)
        faltam = set(LIMITES) - set(formas)
        if faltam:
            dados["avisos"].append(f"formas sem movimento neste corpo: {', '.join(sorted(faltam))}")
        dados["limites"] = LIMITES
    else:
        formas = copiar(sups, peles, t["tipo"], dados["rigida"])
        if t["tipo"] != "cabelo":
            conferir(pos, formas, peles[0], dados)
    dados["movimento_max_mm"] = {n: round(float(np.linalg.norm(d, axis=1).max()) * 1000, 1)
                                 for n, d in sorted(formas.items())}
    dados["superficies"] = empacotar(sups, formas)
    return dados


def main() -> int:
    p = argparse.ArgumentParser()
    p.add_argument("--trabalhos", required=True)
    a = p.parse_args(sys.argv[sys.argv.index("--") + 1:])
    falhas = 0
    for t in json.loads(Path(a.trabalhos).read_text(encoding="utf-8")):
        inicio, saida = time.time(), Path(t["saida"])
        try:
            res = fazer(t)
            saida.parent.mkdir(parents=True, exist_ok=True)
            tmp = saida.with_suffix(".tmp")
            tmp.write_text(json.dumps(res, ensure_ascii=False, indent=1), encoding="utf-8")
            tmp.replace(saida)
            print(f"RESULTADO_OK {t['nome']:<13} {len(res['movimento_max_mm']):>2} formas | "
                  f"{saida.stat().st_size / 1e6:.2f} MB | {time.time() - inicio:.1f} s"
                  + "".join(f" | AVISO {x}" for x in res["avisos"]), flush=True)
        except Exception as e:  # noqa: BLE001
            falhas += 1
            traceback.print_exc()
            print("RESULTADO_ERRO", t["nome"], repr(e), flush=True)
    return 1 if falhas else 0


if __name__ == "__main__":
    codigo = main()
    sys.stdout.flush()
    os._exit(codigo)
