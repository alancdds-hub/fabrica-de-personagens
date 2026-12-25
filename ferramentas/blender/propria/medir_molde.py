"""Mede cabeças (as do VRoid em personagens/ e a nossa) e escreve SÓ números: curvas de perfil, larguras e posições.

    blender -b --python medir_molde.py -- <saida.json> <modelo.vrm> [mais modelos...]

É o único programa da base própria que abre um modelo do VRoid, e só para ler forma e proporção (decisão do dono em 25/12,
17:52). Não grava malha, UV, textura nem peso, e o gerador (gerar.py) não lê o que sai daqui: os números de medidas.py são
escolhidos à mão, olhando esta tabela, e mudados de propósito. Centímetros; ponta do queixo em z = 0; y = para a frente, com
0 no meio da cabeça (entre a testa e a nuca).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import bl_comum as c  # noqa: E402

FORA = ("eye", "iris", "brow", "lash", "line", "mouth", "highlight", "hair", "detalhe", "sobrancelha")      # o que não é pele


def pele(objs) -> tuple[BVHTree, BVHTree, np.ndarray]:
    """Árvore da pele, árvore do olho (branco e íris) e os pontos da cabeça."""
    v, f, olho = [], [], []
    for o in objs:
        if o.name.startswith(("Hair", "Busto")):
            continue
        soma = len(v)
        v += [o.matrix_world @ x.co for x in o.data.vertices]
        nomes = [s.material.name.lower() for s in o.material_slots]
        for q in o.data.polygons:
            n = nomes[q.material_index]
            tri = [soma + i for i in q.vertices]
            if any(k in n for k in ("eyewhite", "iris")):
                olho.append(tri)
            elif not any(k in n for k in FORA) and "cloth" not in n and "tops" not in n:
                f.append(tri)
    return BVHTree.FromPolygons(v, f), BVHTree.FromPolygons(v, olho) if olho else None


def medir(arquivo: Path) -> dict:
    c.cena_vazia()
    c.importar_vrm(arquivo)
    p, olho = pele(c.malhas())
    lanca = lambda o, d, arv=p: arv.ray_cast(Vector(o) + Vector((.0004, 0, 0)), Vector(d))[0]      # fora da emenda do meio
    frente = lambda x, z, arv=p: (lambda h: -h.y * 100 if h else None)(lanca((x, -2, z), (0, 1, 0), arv))
    tras = lambda x, z: (lambda h: -h.y * 100 if h else None)(lanca((x, 2, z), (0, -1, 0)))
    # queixo: subindo pela linha do meio, onde a pele salta do pescoço para a frente
    topo = max(h.z for h in (lanca((0, y, 9), (0, 0, -1)) for y in np.linspace(-.02, .04, 7)) if h)
    zs = np.arange(topo - .29, topo - .15, .0005)
    ys = [frente(0, z) or -99 for z in zs]
    queixo = next(zs[i] for i in range(1, len(zs)) if ys[i - 1] > -50 and ys[i] - ys[i - 1] > 2.0)
    z = lambda cm: queixo + cm / 100
    y0 = np.mean([max(frente(0, z(q)) for q in np.arange(11, 17, .5)), min(tras(0, z(q)) for q in np.arange(9, 17, .5))])
    r = lambda q: None if q is None else round(float(q - y0), 2)
    alturas = [round(float(q), 2) for q in np.arange(-6, 24, .5)]
    d = {"topo": round((topo - queixo) * 100, 2), "perfil": {}, "nuca": {}, "largura": {}, "corte": {}, "olho_y": {}}
    for q in alturas:
        d["perfil"][q], d["nuca"][q] = r(frente(0, z(q))), r(tras(0, z(q)))
        # meia-largura da cabeça, sem a orelha: de frente, por fora; e a fatia inteira em ângulos
        fatia = []
        for g in range(0, 181, 15):
            a = np.radians(g)
            dir_ = Vector((np.sin(a), -np.cos(a), 0))
            h = lanca(Vector((0, -y0 / 100, z(q))) + dir_ * .4, -dir_)
            fatia.append(None if h is None else round(((h.x) ** 2 + (h.y + y0 / 100) ** 2) ** .5 * 100, 2))
        d["corte"][q] = fatia
    for q in np.arange(5, 13, .5):
        d["olho_y"][round(float(q), 2)] = {str(x): [r(frente(x / 100, z(q))), r(frente(x / 100, z(q), olho)) if olho else None] for x in (1, 2, 3, 4, 5, 6, 7)}
    return d


def main():
    a = c.argumentos()
    saida = {}
    for arq in a[1:]:
        saida["/".join(Path(arq).parts[-2:])] = medir(Path(arq))
    Path(a[0]).write_text(json.dumps(saida, indent=1), encoding="utf-8")
    print("MEDIDO", len(saida))


main()
