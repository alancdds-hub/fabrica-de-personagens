"""Que parte da pele de um corpo cai em cima da de outro: a prova de que o nosso não é o do VRoid refeito por cima.

    blender -b --python medir_distancia.py -- <saida.json> <nosso.vrm> <outro.vrm>

A mesma ideia da conta do rosto em testes/testar_origem.gd: cada parte (tronco, braços, mãos, pernas, pés) do nosso é igualada em
tamanho e lugar à do outro, do jeito que MAIS as aproxima, e conta-se quantos pontos da nossa pele ficam a menos de 0,5 mm da
superfície dele. No rosto, abaixo de 40% passa. Só lê os modelos e escreve só números.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from mathutils.bvhtree import BVHTree

AQUI = Path(__file__).resolve().parent
sys.path[:0] = [str(AQUI), str(AQUI.parent)]
import bl_comum as c  # noqa: E402

PERTO = .05           # cm


def pele(arquivo: Path):
    """Triângulos da pele do corpo e as juntas que separam as partes (cm; x esquerda, y frente, z cima)."""
    c.cena_vazia()
    arm = c.importar_vrm(arquivo)
    t = []
    for o in c.malhas():
        nomes = [s.material.name.lower() for s in o.material_slots]
        v = np.array([o.matrix_world @ x.co for x in o.data.vertices]) * [100, -100, 100]
        o.data.calc_loop_triangles()
        t += [v[list(q.vertices)] for q in o.data.loop_triangles if any(k in nomes[q.material_index] for k in ("body_00_skin", "corpo_pele"))]
    e = c.ext(arm)
    hb = (e.vrm1 if str(e.spec_version).startswith("1") else e.vrm0).humanoid
    try:
        nomes = {str(getattr(k, "value", k)): p.node.bone_name for k, p in hb.human_bones.human_bone_name_to_human_bone().items()}
    except AttributeError:
        nomes = {b.bone: b.node.bone_name for b in hb.human_bones}
    j = {k: np.array(arm.matrix_world @ arm.data.bones[nomes[k]].head_local) * [100, -100, 100] for k in ("leftUpperArm", "leftHand", "leftUpperLeg", "leftFoot", "neck")}
    return np.array(t), j


def partes(t, j):
    m = t.mean(1)
    ax = np.abs(m[:, 0])
    xo, xp, zq, zt = j["leftUpperArm"][0], j["leftHand"][0], j["leftUpperLeg"][2] - 6, j["leftFoot"][2]
    pescoco = j["neck"][2]
    return {"tronco": (ax < xo) & (m[:, 2] > zq) & (m[:, 2] < pescoco), "bracos": (m[:, 0] >= xo) & (m[:, 0] < xp), "maos": m[:, 0] >= xp,
            "pernas": (m[:, 0] > 0) & (m[:, 2] <= zq) & (m[:, 2] > zt), "pes": (m[:, 0] > 0) & (m[:, 2] <= zt)}


def pontos(t, quantos=6000):
    """Pontos espalhados por igual pela superfície (sempre os mesmos)."""
    a = np.linalg.norm(np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]), axis=1)
    r = np.random.default_rng(7)
    i = r.choice(len(t), quantos, p=a / a.sum())
    u, v = r.random(quantos), r.random(quantos)
    fora = u + v > 1
    u[fora], v[fora] = 1 - u[fora], 1 - v[fora]
    return t[i, 0] + (t[i, 1] - t[i, 0]) * u[:, None] + (t[i, 2] - t[i, 0]) * v[:, None]


def distancia(p, arvore):
    achado = [arvore.find_nearest(q) for q in p]
    return np.array([a[0] for a in achado]), np.array([a[3] for a in achado])


def comparar(ta, tb):
    p = pontos(ta)
    arvore = BVHTree.FromPolygons(tb.reshape(-1, 3).tolist(), np.arange(len(tb) * 3).reshape(-1, 3).tolist())
    a0, a1, b0, b1 = ta.min((0, 1)), ta.max((0, 1)), tb.min((0, 1)), tb.max((0, 1))
    p = (p - (a0 + a1) / 2) * float(np.mean((b1 - b0) / (a1 - a0))) + (b0 + b1) / 2
    for _ in range(25):                                   # tamanho e lugar que mais aproximam
        alvo, _d = distancia(p, arvore)
        cp, ca = p.mean(0), alvo.mean(0)
        k = float(((p - cp) * (alvo - ca)).sum() / ((p - cp) ** 2).sum())
        p = (p - cp) * k + ca
    _, d = distancia(p, arvore)
    return dict(perto=round(float((d < PERTO).mean()), 3), media_mm=round(float(d.mean() * 10), 2), mediana_mm=round(float(np.median(d) * 10), 2), maior_mm=round(float(d.max() * 10), 1))


def main():
    saida, nosso, outro = c.argumentos()
    (ta, ja), (tb, jb) = pele(Path(nosso)), pele(Path(outro))
    pa, pb = partes(ta, ja), partes(tb, jb)
    area = lambda t: float(np.linalg.norm(np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]), axis=1).sum())
    r = {k: comparar(ta[pa[k]], tb[pb[k]]) for k in pa}
    r["corpo_inteiro"] = comparar(ta[np.any(list(pa.values()), 0)], tb[np.any(list(pb.values()), 0)])
    pesos = {k: area(ta[pa[k]]) for k in pa}
    r["media_das_partes"] = round(sum(r[k]["perto"] * pesos[k] for k in pesos) / sum(pesos.values()), 3)
    r["triangulos"] = [len(ta), len(tb)]
    Path(saida).write_text(json.dumps(r, indent=1), encoding="utf-8")
    print("DISTANCIA", json.dumps(r))


main()
