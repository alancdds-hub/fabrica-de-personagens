"""Grava os modelos da base própria: o rosto (com expressões), o rosto com os traços, e cada cabelo com os seus ossos."""
from __future__ import annotations

import json
import struct
from pathlib import Path

import bpy
import numpy as np

import bl_comum as c
import cabelo
import medidas
import medidas_corpo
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
    dados = dict(nome=caminho.stem, origem="propria", procedencia="propria_base", feito_por="ferramentas/blender/propria/gerar.py", versao=medidas.VERSAO if caminho.stem.startswith(("cabeca", "cabelo", "rosto")) else medidas_corpo.VERSAO, sexo=p["sexo"],
                 triangulos={o.name: sum(len(q.vertices) - 2 for q in o.data.polygons) for o in objs},
                 materiais=[s.material.name for o in objs for s in o.material_slots])
    dados.update(mais)
    c.salvar_json(caminho.with_suffix(".json"), dados)
    return dados


def rostos(bl, base, r_base, saida: Path, feicao: str):
    """Os dois arquivos de uma feição: o que o plugin abre e o que traz os traços e os tipos de olho (só para catalogo.py).
    O esqueleto é sempre o da feição 101, que é o do corpo: osso do olho em outro lugar deslocaria a íris."""
    p = medidas.pessoa(base["sexo"], feicao)
    r = r_base if feicao == base["feicao"] else rosto.Rosto(p)
    liso = "cabeca" if feicao == "101" else f"rosto_{base['sexo']}{feicao}"
    for nome, com_tracos in ((liso, False), (f"{liso}_formas", True)):
        c.cena_vazia()
        arm = bl.esqueleto(base, r_base)
        ob, partes = bl.montar_rosto(p, r, arm)
        bl.formas_no_rosto(ob, p, r, partes, com_tracos)
        objs = [ob]
        c.exportar_vrm(saida / f"{nome}.vrm", arm)
        limpar_vrm(saida / f"{nome}.vrm")
        largura = cabelo.largura_da_feicao(p["sexo"], feicao)
        d = ficha(saida / f"{nome}.vrm", p, objs, formas=[k.name for k in ob.data.shape_keys.key_blocks[1:]], limite_do_olhar=rosto.LIMITE_DO_OLHAR,
                  tracos={k: {"menos": v["menos"], "mais": v["mais"]} for k, v in medidas.TRACOS.items()} if com_tracos else {},
                  cores=p["cores"], encaixe="rosto", rotulo=medidas.FEICOES[p["sexo"]][feicao]["rotulo"], **({"largura": largura} if largura else {}))
        print("RESULTADO_ARQUIVO", nome, d["triangulos"], len(d["formas"]), "formas", (saida / f"{nome}.vrm").stat().st_size)
        if not com_tracos and feicao == "101":
            bpy.ops.wm.save_as_mainfile(filepath=str(saida / "cabeca.blend"), check_existing=False)


def olhos(bl, p, saida: Path):
    """Cada tipo de olho é uma forma (já nos rostos) e um desenho de íris, sem malha própria."""
    for tipo, d in medidas.OLHOS[p["sexo"]].items():
        nome = f"olhos_{p['sexo']}{tipo}"
        c.cena_vazia()
        im = bl.imagem(nome, bl.pintura.iris(d["iris"]))
        im.filepath_raw = str(saida / f"{nome}.png")
        im.file_format = "PNG"
        im.save()
        c.salvar_json(saida / f"{nome}.json", dict(nome=nome, encaixe="olhos", origem="propria", procedencia="propria_base", versao=medidas.VERSAO,
                      feito_por="ferramentas/blender/propria/gerar.py", sexo=p["sexo"], rotulo=d["rotulo"], forma=nome, textura=f"{nome}.png", material=rosto.MATERIAIS[rosto.IRIS]))
        print("RESULTADO_ARQUIVO", nome, (saida / f"{nome}.png").stat().st_size)


def cabelos(bl, p, r, saida: Path):
    for nome in [k for k, v in cabelo.LISTA.items() if v["sexo"] == p["sexo"]]:
        c.cena_vazia()
        ossos = cabelo.ossos(p, r, nome)
        arm = bl.esqueleto(p, r, ossos["extras"])
        ob, partes, _ = bl.montar_cabelo(p, r, nome, arm)
        bl.pesar(ob, partes, ossos["peso"])
        cabelo.molas(c.ext(arm), ossos, p)
        c.exportar_vrm(saida / f"{nome}.vrm", arm)
        limpar_vrm(saida / f"{nome}.vrm")
        d = ficha(saida / f"{nome}.vrm", p, [ob], ossos_de_balanco=[x[0] for x in ossos["extras"]], rotulo=cabelo.LISTA[nome]["nome"])
        print("RESULTADO_ARQUIVO", nome, d["triangulos"], len(ossos["extras"]), "ossos", (saida / f"{nome}.vrm").stat().st_size)


def tudo(bl, p, r, saida: Path, so="", pecas=""):
    if so == "roupa":
        import bl_corpo
        import bl_sob
        bl_corpo.exportar(bl, p, r, saida, so_roupa=True)
        return bl_sob.tudo(p["sexo"], saida)
    if so == "costura":
        import bl_recostura
        import bl_sob
        bl_recostura.tudo(bl, p, r, saida, pecas)
        return bl_sob.tudo(p["sexo"], saida)
    if so == "infantil":
        import bl_infantil_proprio
        return bl_infantil_proprio.tudo(bl, p["sexo"], saida, pecas)
    if so != "cabelo":
        for feicao in medidas.FEICOES[p["sexo"]]:
            rostos(bl, p, r, saida, feicao)
        olhos(bl, p, saida)
    if so == "rosto":
        return
    cabelos(bl, p, r, saida)
    import bl_corpo
    bl_corpo.formas_dos_cabelos(p, r, saida)
    if not so:
        bl_corpo.exportar(bl, p, r, saida)
        import bl_recostura
        bl_recostura.tudo(bl, p, r, saida)
        import bl_sob
        bl_sob.tudo(p["sexo"], saida)
        import bl_infantil_proprio
        bl_infantil_proprio.tudo(bl, p["sexo"], saida)
