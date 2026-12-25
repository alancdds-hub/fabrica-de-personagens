"""Grava os modelos da base própria: o rosto (com expressões), o rosto com os traços, e cada cabelo com os seus ossos."""
from __future__ import annotations

import json
import struct
from pathlib import Path

import bpy
import numpy as np

import bl_comum as c
import medidas
import rosto


def limpar_vrm(caminho: Path) -> dict:
    """Tira as normais das formas: expressão move ponto e não muda a luz do rosto (é o que mantém a sombra limpa).
    Refaz o arquivo sem os pedaços que sobraram."""
    cru = caminho.read_bytes()
    n = struct.unpack("<I", cru[12:16])[0]
    j = json.loads(cru[20:20 + n])
    binario = cru[20 + n + 8:]
    for m in j["meshes"]:
        for q in m["primitives"]:
            for alvo in q.get("targets", []):
                alvo.pop("NORMAL", None)
                alvo.pop("TANGENT", None)
    usados = set()

    def olhar(o):
        if isinstance(o, dict):
            for k, v in o.items():
                if k in ("attributes",) or k == "targets":
                    for d in (v if isinstance(v, list) else [v]):
                        usados.update(d.values())
                elif k in ("indices", "inverseBindMatrices", "input", "output") and isinstance(v, int):
                    usados.add(v)
                else:
                    olhar(v)
        elif isinstance(o, list):
            for v in o:
                olhar(v)

    olhar({k: v for k, v in j.items() if k != "accessors"})
    novo_a = {a: i for i, a in enumerate(sorted(usados))}
    vistas = {j["accessors"][a]["bufferView"] for a in usados if "bufferView" in j["accessors"][a]}
    for a in usados:
        s = j["accessors"][a].get("sparse")
        if s:
            vistas |= {s["indices"]["bufferView"], s["values"]["bufferView"]}
    vistas |= {im["bufferView"] for im in j.get("images", []) if "bufferView" in im}
    novo_v, saida, bvs = {}, bytearray(), []
    for v in sorted(vistas):
        bv = dict(j["bufferViews"][v])
        ini = bv.get("byteOffset", 0)
        novo_v[v] = len(bvs)
        while len(saida) % 4:
            saida.append(0)
        pedaco = binario[ini:ini + bv["byteLength"]]
        bv["byteOffset"] = len(saida)
        saida += pedaco
        bvs.append(bv)
    while len(saida) % 4:
        saida.append(0)
    acc = []
    for a in sorted(usados):
        x = dict(j["accessors"][a])
        if "bufferView" in x:
            x["bufferView"] = novo_v[x["bufferView"]]
        if "sparse" in x:
            x["sparse"] = json.loads(json.dumps(x["sparse"]))
            for k in ("indices", "values"):
                x["sparse"][k]["bufferView"] = novo_v[x["sparse"][k]["bufferView"]]
        acc.append(x)

    def trocar(o):
        if isinstance(o, dict):
            for k, v in o.items():
                if k == "attributes":
                    o[k] = {q: novo_a[w] for q, w in v.items()}
                elif k == "targets":
                    o[k] = [{q: novo_a[w] for q, w in d.items()} for d in v]
                elif k in ("indices", "inverseBindMatrices", "input", "output") and isinstance(v, int):
                    o[k] = novo_a[v]
                else:
                    trocar(v)
        elif isinstance(o, list):
            for v in o:
                trocar(v)

    trocar({k: v for k, v in j.items() if k not in ("accessors", "bufferViews")})
    for im in j.get("images", []):
        if "bufferView" in im:
            im["bufferView"] = novo_v[im["bufferView"]]
    j["accessors"], j["bufferViews"], j["buffers"] = acc, bvs, [{"byteLength": len(saida)}]
    t = json.dumps(j, ensure_ascii=False, separators=(",", ":")).encode()
    t += b" " * (-len(t) % 4)
    corpo = struct.pack("<II", len(t), 0x4E4F534A) + t + struct.pack("<II", len(saida), 0x004E4942) + bytes(saida)
    caminho.write_bytes(struct.pack("<4sII", b"glTF", 2, 12 + len(corpo)) + corpo)
    return j


def ficha(caminho: Path, p, objs, **mais):
    dados = dict(nome=caminho.stem, origem="propria", procedencia="propria_base", feito_por="ferramentas/blender/propria/gerar.py", versao=medidas.VERSAO, sexo=p["sexo"],
                 triangulos={o.name: sum(len(q.vertices) - 2 for q in o.data.polygons) for o in objs},
                 materiais=[s.material.name for o in objs for s in o.material_slots], **mais)
    c.salvar_json(caminho.with_suffix(".json"), dados)
    return dados


def tudo(bl, p, r, saida: Path, cabelos=()):
    for nome, com_tracos in (("cabeca", False), ("cabeca_formas", True)):
        c.cena_vazia()
        arm = bl.esqueleto(p, r)
        ob, partes = bl.montar_rosto(p, r, arm)
        bl.formas_no_rosto(ob, p, r, partes, com_tracos)
        objs = [ob]
        if not com_tracos:
            pb, mb = bl.busto(p, p["cores_do_busto"])
            b = bl.objeto("Busto_provisorio", pb, mb, p, arm)
            bl.pesar(b, pb, lambda q: "UpperChest")
            objs.append(b)
        c.exportar_vrm(saida / f"{nome}.vrm", arm)
        limpar_vrm(saida / f"{nome}.vrm")
        d = ficha(saida / f"{nome}.vrm", p, objs, formas=[k.name for k in ob.data.shape_keys.key_blocks[1:]], limite_do_olhar=rosto.LIMITE_DO_OLHAR,
                  tracos={k: {"menos": v["menos"], "mais": v["mais"]} for k, v in medidas.TRACOS.items()} if com_tracos else {},
                  cores=p["cores"])
        print("RESULTADO_ARQUIVO", nome, d["triangulos"], len(d["formas"]), "formas", (saida / f"{nome}.vrm").stat().st_size)
        if not com_tracos:
            bpy.ops.wm.save_as_mainfile(filepath=str(saida / "cabeca.blend"), check_existing=False)
    import cabelo
    for nome in cabelos or [k for k, v in cabelo.LISTA.items() if v["sexo"] == p["sexo"]]:
        c.cena_vazia()
        ossos = cabelo.ossos(p, r, nome)
        arm = bl.esqueleto(p, r, ossos["extras"])
        ob, partes, _ = bl.montar_cabelo(p, r, nome, arm)
        bl.pesar(ob, partes, ossos["peso"])
        cabelo.molas(c.ext(arm), ossos, p)
        c.exportar_vrm(saida / f"{nome}.vrm", arm)
        limpar_vrm(saida / f"{nome}.vrm")
        d = ficha(saida / f"{nome}.vrm", p, [ob], ossos_de_balanco=[x[0] for x in ossos["extras"]])
        print("RESULTADO_ARQUIVO", nome, d["triangulos"], len(ossos["extras"]), "ossos", (saida / f"{nome}.vrm").stat().st_size)
