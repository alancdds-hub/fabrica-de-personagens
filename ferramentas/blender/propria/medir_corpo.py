"""Mede corpos (o do VRoid em personagens/ e o nosso) e escreve SÓ números: larguras, perfis e lugar das juntas.

    blender -b --python medir_corpo.py -- <saida.json> <modelo.vrm> [mais modelos...]

Irmão do medir_molde.py e com a mesma regra: abre o modelo só para ler proporção, não grava malha, UV, textura nem peso, e o
gerador (gerar.py) não lê o que sai daqui. Os números de medidas_corpo.py são escolhidos à mão, olhando esta tabela, e mudados
de propósito. Centímetros, a partir do chão; y = para a frente; x = metade esquerda.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import bl_comum as c  # noqa: E402

FORA = ("hair", "eye", "iris", "brow", "lash", "line", "mouth", "highlight", "detalhe", "sobrancelha", "face_00", "rosto_")


def pontos(objs, so=None):
    """Triângulos da pele do corpo (x esquerda, y frente, z cima), em cm."""
    t = []
    for o in objs:
        nomes = [s.material.name.lower() for s in o.material_slots]
        v = np.array([o.matrix_world @ x.co for x in o.data.vertices]) * [100, -100, 100]
        o.data.calc_loop_triangles()
        for q in o.data.loop_triangles:
            n = nomes[q.material_index]
            if any(k in n for k in FORA) or (so and not any(k in n for k in so)):
                continue
            t.append(v[list(q.vertices)])
    return np.array(t)


def corte(tri, eixo, valor):
    """Pontos onde os triângulos cruzam o plano `eixo` = valor."""
    d = tri[:, :, eixo] - valor
    saida = []
    for i, j in ((0, 1), (1, 2), (2, 0)):
        m = (d[:, i] > 0) != (d[:, j] > 0)
        a, b = tri[m, i], tri[m, j]
        k = d[m, i] / (d[m, i] - d[m, j])
        saida.append(a + (b - a) * k[:, None])
    return np.concatenate(saida) if saida else np.empty((0, 3))


def medir(arquivo: Path) -> dict:
    c.cena_vazia()
    arm = c.importar_vrm(arquivo)
    tri = pontos(c.malhas(), ("body_00_skin", "corpo_pele"))
    e = c.ext(arm) if hasattr(c, "ext") else arm.data.vrm_addon_extension
    hb = (e.vrm1 if str(e.spec_version).startswith("1") else e.vrm0).humanoid
    ossos = {}
    try:
        lista = [(str(getattr(k, "value", k)), p.node.bone_name) for k, p in hb.human_bones.human_bone_name_to_human_bone().items()]
    except AttributeError:
        lista = [(b.bone, b.node.bone_name) for b in hb.human_bones]
    for nome, osso in lista:
        if osso in arm.data.bones:
            h = arm.matrix_world @ arm.data.bones[osso].head_local
            ossos[nome] = [round(h.x * 100, 1), round(-h.y * 100, 1), round(h.z * 100, 1)]
    r = lambda q: round(float(q), 1)
    ombro = abs(ossos["leftUpperArm"][0])
    d = dict(ossos=ossos, topo=r(tri[..., 2].max()), tronco={}, perna={}, braco={})
    virilha = None
    for z in np.arange(tri[..., 2].max(), 1, -2):
        p = corte(tri, 2, z)
        p = p[(p[:, 0] >= -.01) & (p[:, 0] < ombro + 2.5)]
        if not len(p):
            continue
        meio = p[p[:, 0] < .8]
        linha = dict(larg=r(p[:, 0].max()), y_larg=r(p[p[:, 0].argmax(), 1]))
        for x in (0, 3, 6, 9, 12):
            q = p[np.abs(p[:, 0] - x) < 1.0]
            if len(q) > 1:
                linha[f"x{x}"] = [r(q[:, 1].max()), r(q[:, 1].min())]
        if len(meio) > 1 and z > 60:
            d["tronco"][r(z)] = linha
        else:
            virilha = virilha or r(z)
            d["perna"][r(z)] = dict(dentro=r(p[:, 0].min()), fora=r(p[:, 0].max()), frente=r(p[:, 1].max()), tras=r(p[:, 1].min()))
    d["virilha"] = virilha
    for x in np.arange(ombro - 6, tri[..., 0].max(), 2.0):
        p = corte(tri, 0, x)
        p = p[p[:, 2] > ossos["leftUpperArm"][2] - (14 if x > ombro + 3 else 9)]
        if len(p):
            d["braco"][r(x)] = dict(cima=r(p[:, 2].max()), baixo=r(p[:, 2].min()), frente=r(p[:, 1].max()), tras=r(p[:, 1].min()))
    return d


def main():
    a = c.argumentos()
    saida = {"/".join(Path(q).parts[-3:]): medir(Path(q)) for q in a[1:]}
    Path(a[0]).write_text(json.dumps(saida, indent=1), encoding="utf-8")
    print("MEDIDO", len(saida))


main()
