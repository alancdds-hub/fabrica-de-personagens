"""A17 — Máscara da pele sob cada peça de roupa (roda dentro do Blender).

Uso (o mascaras.py e o separar.py chamam isto sozinhos):
  blender -b --python bl_mascara.py -- --trabalhos lista.json
  lista.json: [{"base": corpo_careca.vrm, "entrada": roupas/x.vrm, "saida": pecas/_mascaras/x.json,
                "nome": "x", "tipo": "calcado"}, ...]
  Peça feita por nós: "entrada" é a peça pronta e vai mais "propria": true ("folga" muda FOLGA_MAX).

Só lê os .vrm (direto do arquivo, sem o add-on) e escreve o .json da máscara.

A roupa é a do .vrm ORIGINAL, porque lá o corpo já vem no jeito daquela peça: pé arqueado no salto,
busto apertado, pele apagada debaixo da blusa. Cada ponto de pele é achado na base pelo UV.

Para cada ponto de pele da base, a máscara guarda em quais de 64 direções a peça o tapa (um bit por
direção; as que não saem da pele contam como tapadas). O plugin junta com OU as peças vestidas e
esconde a face em que os três pontos ficaram tapados por todos os lados. Assim:
  - perto da barra, da gola e do punho sobra pele, porque dali se vê o lado de fora;
  - uma peça completa a outra (blusa + saia), sem calcular cada combinação;
  - furo e pedaço transparente da textura (alfa) contam como abertos.
"""
from __future__ import annotations

import argparse
import base64
import json
import math
import os
import struct
import sys
import time
import traceback
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

VERSAO = 1
DIRECOES = 64
TOL_UV = 1e-5
# Só contam direções até este ângulo da normal: mais deitado que isso não se enxerga a pele.
ANGULO_MAX = math.radians(75)
# O raio sai de dentro do corpo, para pele que atravessa a roupa até aqui também contar como tapada.
RECUO = 0.006
# Pele com o tecido mais perto além disto (perna em saia rodada) não some: ela aparece ao andar.
FOLGA_MAX = 0.06
# Até onde um raio procura tecido. Maior que a folga, porque raio deitado anda muito dentro da calça.
ALCANCE = 0.40
# Quanto entra no corpo o ponto apagado vizinho de pele visível, para a face da borda mergulhar sob o pano.
MERGULHO = 0.008
# Pele que o VRoid moveu menos que isto fica onde está (a reexportação da base mexe as mãos 0,4 mm).
DESLOCAMENTO_MIN = 0.001

TIPO = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
PARTES = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


class Glb:
    def __init__(self, caminho: Path):
        dados = caminho.read_bytes()
        tam = struct.unpack_from("<I", dados, 12)[0]
        self.nome = caminho.name
        self.json = json.loads(dados[20:20 + tam])
        self.bin = dados[20 + tam + 8:]

    def _trecho(self, i: int) -> tuple[int, int, int | None]:
        v = self.json["bufferViews"][i]
        return v.get("byteOffset", 0), v["byteLength"], v.get("byteStride")

    def acessor(self, i: int) -> np.ndarray:
        a = self.json["accessors"][i]
        inicio, _, passo = self._trecho(a["bufferView"])
        tipo, partes = np.dtype(TIPO[a["componentType"]]), PARTES[a["type"]]
        passo = passo or tipo.itemsize * partes
        cru = np.ndarray((a["count"], partes), tipo, self.bin, inicio + a.get("byteOffset", 0),
                         (passo, tipo.itemsize))
        return cru[:, 0].copy() if partes == 1 else cru.copy()

    def primitivas(self):
        """(nome do material, material, primitiva) de cada pedaço que não é do rosto nem do cabelo."""
        for malha in self.json["meshes"]:
            for p in malha["primitives"]:
                material = self.json["materials"][p["material"]]
                yield material["name"].upper(), material, p

    def alfa(self, material: dict) -> np.ndarray | None:
        """Alfa da textura (linha 0 em cima, como no UV do glTF), ou None se o material é opaco."""
        info = material.get("pbrMetallicRoughness", {}).get("baseColorTexture")
        if info is None or material.get("alphaMode", "OPAQUE") == "OPAQUE":
            return None
        imagem = self.json["images"][self.json["textures"][info["index"]]["source"]]
        inicio, tam, _ = self._trecho(imagem["bufferView"])
        img = bpy.data.images.new("mascara", 1, 1, alpha=True)
        img.pack(data=bytes(self.bin[inicio:inicio + tam]), data_len=tam)
        img.source = "FILE"
        larg, alt = img.size
        px = np.empty(larg * alt * 4, dtype=np.float32)
        img.pixels.foreach_get(px)
        bpy.data.images.remove(img)
        return px.reshape(alt, larg, 4)[::-1, :, 3].copy()

    @staticmethod
    def ajustar_uv(uv: np.ndarray, material: dict) -> np.ndarray:
        info = material.get("pbrMetallicRoughness", {}).get("baseColorTexture", {})
        t = info.get("extensions", {}).get("KHR_texture_transform", {})
        return uv * np.array(t.get("scale", [1, 1])) + np.array(t.get("offset", [0, 0]))


def pele_de(glb: Glb, pano: bool = False) -> dict:
    # A pele do VRoid, ou a do nosso corpo (propria/bl_recostura.py). `pano`: a calça ou a saia (propria/bl_sob.py).
    achadas = [p for nome, _, p in glb.primitivas() if pano or "BODY_00_SKIN" in nome or "PROPRIA_CORPO_PELE" in nome]
    if len(achadas) != 1:
        raise RuntimeError(f"{glb.nome}: esperava 1 malha de {'pano' if pano else 'pele do corpo'}, achei {len(achadas)}")
    p = achadas[0]
    at = p["attributes"]
    return {
        "pos": glb.acessor(at["POSITION"]).astype(np.float64),
        "normal": glb.acessor(at["NORMAL"]).astype(np.float64),
        "uv": glb.acessor(at["TEXCOORD_0"]).astype(np.float64),
        "faces": glb.acessor(p["indices"]).reshape(-1, 3).astype(np.int64),
    }


class Roupa:
    """Os panos da peça, para tiro de raio que respeita o alfa da textura."""

    def __init__(self, glb: Glb, mover: np.ndarray):
        self.uv, self.alfa, self.corte = [], [], []
        pontos, faces, soma = [], [], 0
        for nome, material, p in glb.primitivas():
            if "_CLOTH" not in nome and "_FIXO" not in nome:
                continue
            at = p["attributes"]
            ind = glb.acessor(p["indices"]).reshape(-1, 3).astype(np.int64)
            usados, novo = np.unique(ind, return_inverse=True)
            novo = novo.reshape(-1, 3)
            pontos.append(glb.acessor(at["POSITION"])[usados] + mover)
            uv = Glb.ajustar_uv(glb.acessor(at["TEXCOORD_0"])[usados], material)
            faces.append(novo + soma)
            soma += len(usados)
            alfa = glb.alfa(material)
            for f in novo:
                self.uv.append(uv[f])
                self.alfa.append(alfa)
                self.corte.append(material.get("alphaCutoff", 0.5))
        if not pontos:
            raise RuntimeError(f"{glb.nome}: não achei roupa")
        self.pontos = np.concatenate(pontos)
        self.faces = np.concatenate(faces)
        self.bvh = BVHTree.FromPolygons(self.pontos.tolist(), self.faces.tolist(), epsilon=0.0)

    def opaca(self, face: int, ponto: Vector) -> bool:
        alfa = self.alfa[face]
        if alfa is None:
            return True
        pesos = baricentro(np.array(ponto), *self.pontos[self.faces[face]])
        if pesos is None:
            return False
        u = pesos @ self.uv[face]
        alt, larg = alfa.shape
        return alfa[int(u[1] * alt) % alt, int(u[0] * larg) % larg] >= self.corte[face]

    def tapa(self, origem: Vector, direcao: Vector, alcance: float) -> bool:
        while alcance > 0.0:
            ponto, _, face, dist = self.bvh.ray_cast(origem, direcao, alcance)
            if ponto is None:
                return False
            if self.opaca(face, ponto):
                return True
            origem = ponto + direcao * 1e-5
            alcance -= dist + 1e-5
        return False


def direcoes() -> np.ndarray:
    """Direções espalhadas por igual na esfera (espiral de Fibonacci). São as mesmas para toda peça."""
    i = np.arange(DIRECOES) + 0.5
    y = 1 - 2 * i / DIRECOES
    r, t = np.sqrt(1 - y * y), math.pi * (1 + math.sqrt(5)) * i
    return np.stack([r * np.cos(t), y, r * np.sin(t)], axis=1)


def achar_na_peca(base: dict, peca: dict) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Acha cada ponto de pele da base na peça, pelo UV: (achou, posição, normal).
    O VRoid às vezes refaz os triângulos com outros pontos; aí vale o lugar dentro do triângulo."""
    usados = np.unique(peca["faces"])
    kd = KDTree(len(usados))
    for i in usados:
        kd.insert((*peca["uv"][i], 0.0), int(i))
    kd.balance()
    plano = np.column_stack([peca["uv"], np.zeros(len(peca["uv"]))])
    chapa = BVHTree.FromPolygons(plano.tolist(), peca["faces"].tolist(), epsilon=0.0)
    achou = np.zeros(len(base["uv"]), dtype=bool)
    pos, normal = base["pos"].copy(), base["normal"].copy()
    for v, uv in enumerate(base["uv"]):
        perto = kd.find_range((*uv, 0.0), TOL_UV)
        if perto:
            # Na costura da malha o mesmo UV pode ter dois pontos, com normais diferentes.
            i = max(perto, key=lambda x: peca["normal"][x[1]] @ base["normal"][v])[1]
            achou[v], pos[v], normal[v] = True, peca["pos"][i], peca["normal"][i]
            continue
        ponto, _, face, dist = chapa.find_nearest((*uv, 0.0))
        if ponto is None or dist > TOL_UV:
            continue
        cantos = peca["faces"][face]
        pesos = baricentro(np.array(ponto), *plano[cantos])
        if pesos is None:
            continue
        achou[v] = True
        pos[v] = pesos @ peca["pos"][cantos]
        n = pesos @ peca["normal"][cantos]
        normal[v] = n / max(np.linalg.norm(n), 1e-9)
    return achou, pos, normal


def baricentro(ponto: np.ndarray, a: np.ndarray, b: np.ndarray, c: np.ndarray) -> np.ndarray | None:
    v0, v1, v2 = b - a, c - a, ponto - a
    d00, d01, d11, d20, d21 = v0 @ v0, v0 @ v1, v1 @ v1, v2 @ v0, v2 @ v1
    den = d00 * d11 - d01 * d01
    if abs(den) < 1e-20:
        return None
    v, w = (d11 * d20 - d01 * d21) / den, (d00 * d21 - d01 * d20) / den
    return np.array([1 - v - w, v, w])


def acompanhar_vizinhos(base: dict, tem: np.ndarray, delta: np.ndarray, voltas: int = 4) -> np.ndarray:
    """A pele que o VRoid apagou não diz para onde foi. Perto da borda ela acompanha os vizinhos; senão a
    face da borda, que continua visível, esticaria até o lugar antigo (pé reto com calçado de salto)."""
    # Pontos repetidos na costura do UV contam como um só.
    _, junto = np.unique(np.round(base["pos"], 5), axis=0, return_inverse=True)
    junto = junto.reshape(-1)
    n = junto.max() + 1
    f = junto[base["faces"]]
    pares = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]])
    pares = np.concatenate([pares, pares[:, ::-1]])
    soma, conta = np.zeros((n, 3)), np.zeros(n)
    np.add.at(soma, junto[tem], delta[tem])
    np.add.at(conta, junto[tem], 1)
    sabe = conta > 0
    valor = soma / np.maximum(conta, 1)[:, None]
    for _ in range(voltas):
        util = pares[sabe[pares[:, 0]] & ~sabe[pares[:, 1]]]
        soma, conta = np.zeros((n, 3)), np.zeros(n)
        np.add.at(soma, util[:, 1], valor[util[:, 0]])
        np.add.at(conta, util[:, 1], 1)
        novos = conta > 0
        valor[novos] = soma[novos] / conta[novos][:, None]
        sabe |= novos
    saida = delta.copy()
    saida[~tem] = valor[junto[~tem]]
    return saida


def fazer(trabalho: dict, bases: dict) -> dict:
    caminho_base = Path(trabalho["base"])
    if caminho_base not in bases:
        bases[caminho_base] = pele_de(Glb(caminho_base), bool(trabalho.get("base_e_pano")))
    base = bases[caminho_base]
    glb = Glb(Path(trabalho["entrada"]))
    if trabalho.get("propria"):
        # Peça feita por nós: não traz corpo nenhum e não deforma o da base.
        tem, pos, normal = np.ones(len(base["pos"]), dtype=bool), base["pos"].copy(), base["normal"].copy()
    else:
        tem, pos, normal = achar_na_peca(base, pele_de(glb))
    if tem.sum() < 0.05 * len(tem):
        raise RuntimeError("a pele deste arquivo não bate com a da base")

    # Calçado de salto levanta o corpo inteiro; desconta, para tudo ficar no lugar da base.
    salto = np.median(pos[tem] - base["pos"][tem], axis=0)
    delta = np.where(tem[:, None], pos - salto - base["pos"], 0.0)
    pos = base["pos"] + acompanhar_vizinhos(base, tem, delta)
    roupa = Roupa(glb, -salto)

    # Saia comprida e fechada pode pedir folga maior: a perna longe do pano também não se vê.
    folga = trabalho.get("folga") or FOLGA_MAX
    dirs = direcoes()
    vetores = [Vector(d) for d in dirs]
    olhar = base["normal"] @ dirs.T >= math.cos(math.radians(trabalho["angulo"]) if "angulo" in trabalho else ANGULO_MAX)
    bits = np.zeros(len(pos), dtype=np.uint64)
    tudo = np.uint64(0xFFFFFFFFFFFFFFFF)
    for v in range(len(pos)):
        if not tem[v]:
            bits[v] = tudo  # O próprio VRoid apagou esta pele.
            continue
        origem = Vector(pos[v] - normal[v] * RECUO)
        valor = 0
        perto = roupa.bvh.find_nearest(origem, folga + RECUO)[0] is not None
        for d in range(DIRECOES):
            if not olhar[v, d] or (perto and roupa.tapa(origem, vetores[d], ALCANCE)):
                valor |= 1 << d
        bits[v] = np.uint64(valor)
    if trabalho.get("some"):
        # Caixa (|x|, altura) de pele que a peça fecha, mesmo com um raio escapando pela boca da manga.
        lugar = np.column_stack([np.abs(base["pos"][:, 0]), base["pos"][:, 1]])
        bits[((lugar > trabalho["some"][0]) & (lugar < trabalho["some"][1])).all(axis=1)] = tudo

    # Só quem o VRoid apagou e está numa face que continua aparecendo.
    aparece = ~(bits[base["faces"]] == tudo).all(axis=1)
    borda = np.zeros(len(pos), dtype=bool)
    borda[base["faces"][aparece].ravel()] = True
    borda &= ~tem
    pos[borda] -= normal[borda] * MERGULHO

    movido = np.linalg.norm(pos - base["pos"], axis=1)
    mexidos = np.nonzero(movido > DESLOCAMENTO_MIN)[0]
    escondidas = int((bits[base["faces"]] == tudo).all(axis=1).sum())
    b64 = lambda a, t: base64.b64encode(a.astype(t).tobytes()).decode("ascii")  # noqa: E731
    return {
        "versao": VERSAO,
        "nome": trabalho["nome"],
        "tipo": trabalho["tipo"],
        "origem": glb.nome,
        "pontos": len(pos),
        "faces": len(base["faces"]),
        "faces_escondidas": escondidas,
        "pontos_apagados_no_vroid": int((~tem).sum()),
        "pontos_na_borda": int(borda.sum()),
        "pontos_movidos": len(mexidos),
        "movido_max_mm": round(float(movido.max()) * 1000, 1),
        "tapado": b64(bits, "<u8"),
        "movidos": b64(mexidos, "<i4"),
        "posicoes": b64(pos[mexidos], "<f4"),
        "normais": b64(normal[mexidos], "<f4"),
    }


def main() -> int:
    p = argparse.ArgumentParser()
    p.add_argument("--trabalhos", required=True)
    a = p.parse_args(sys.argv[sys.argv.index("--") + 1:])
    bases: dict = {}
    falhas = 0
    for t in json.loads(Path(a.trabalhos).read_text(encoding="utf-8")):
        inicio = time.time()
        saida = Path(t["saida"])
        try:
            res = fazer(t, bases)
            saida.parent.mkdir(parents=True, exist_ok=True)
            tmp = saida.with_suffix(".tmp")
            tmp.write_text(json.dumps(res, ensure_ascii=False, indent=1), encoding="utf-8")
            tmp.replace(saida)
            print(f"RESULTADO_OK {t['nome']:<13} esconde {100 * res['faces_escondidas'] / res['faces']:5.1f}% da pele | "
                  f"move {res['pontos_movidos']:>4} pontos, até {res['movido_max_mm']:4.1f} mm | "
                  f"{time.time() - inicio:.1f} s", flush=True)
        except Exception as e:  # noqa: BLE001
            falhas += 1
            traceback.print_exc()
            print("RESULTADO_ERRO", t["nome"], repr(e), flush=True)
    return 1 if falhas else 0


if __name__ == "__main__":
    codigo = main()
    sys.stdout.flush()
    os._exit(codigo)
