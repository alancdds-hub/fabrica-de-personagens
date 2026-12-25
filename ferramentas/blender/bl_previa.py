"""Prévia das peças separadas: corpo careca + cada peça, de frente, numa folha só.

Roda dentro do Blender (o separar.py chama com --previa):
  blender -b --python bl_previa.py -- --corpo pecas/corpo_careca.vrm --folha pecas/previas_pecas.png
          --pecas pecas/cima/cima_f01.vrm pecas/cabelo/cabelo_f04.vrm ...

Serve para conferir a olho que cada peça encaixa no corpo base (mesmo esqueleto).
"""
from __future__ import annotations

import argparse
import math
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bl_comum as c  # noqa: E402

LARG, ALT = 400, 400
COLUNAS = 8


def configurar_cena() -> None:
    cena = bpy.context.scene
    cena.display.shading.light = "STUDIO"
    cena.display.shading.color_type = "TEXTURE"
    cena.display.shading.show_object_outline = True
    cena.render.resolution_x = LARG
    cena.render.resolution_y = ALT
    cena.render.film_transparent = False
    cena.world = bpy.data.worlds.new("fundo") if cena.world is None else cena.world
    cena.world.color = (0.85, 0.85, 0.85)


def enquadrar(objs: list[bpy.types.Object], angulo: float = 0.0, so_altura: bool = False,
              do_chao: bool = False) -> float:
    """Câmera ortográfica olhando para os objetos. angulo = giro em graus (0 = de frente,
    35 = três-quartos). so_altura: enquadra pela altura (ignora braços abertos). do_chao: conta
    desde o chão, mesmo que os objetos não cheguem nele (o corpo infantil não tem pés)."""
    cena = bpy.context.scene
    pts = [o.matrix_world @ Vector(v) for o in objs for v in o.bound_box]
    zmin = min([p.z for p in pts] + ([0.0] if do_chao else []))
    zmax = max(p.z for p in pts)
    altura = zmax - zmin
    largura = 0.0 if so_altura else max(p.x for p in pts) - min(p.x for p in pts)
    cx = (max(p.x for p in pts) + min(p.x for p in pts)) / 2
    cam = cena.camera
    if cam is None:
        cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
        cena.collection.objects.link(cam)
        cena.camera = cam
    cam.data.type = "ORTHO"
    # ortho_scale vale para o lado maior da imagem; braços abertos (pose T) precisam caber.
    cam.data.ortho_scale = max(altura * 1.15 * max(1.0, LARG / ALT), largura * 1.04)
    # VRM no Blender olha para -Y: câmera na frente, olhando para +Y.
    r = math.radians(angulo)
    cam.location = (cx + 4.0 * math.sin(r), -4.0 * math.cos(r), zmin + altura * 0.47)
    cam.rotation_euler = (math.radians(90), 0.0, r)
    return altura


def rotulo(altura: float, zmin: float) -> bpy.types.Object:
    cena = bpy.context.scene
    txt_d = bpy.data.curves.new("rotulo", "FONT")
    txt_d.size = altura * 0.05
    txt_d.align_x = "CENTER"
    txt = bpy.data.objects.new("rotulo", txt_d)
    cena.collection.objects.link(txt)
    txt.location = (0.0, -0.5, zmin - altura * 0.06)
    txt.rotation_euler = (math.radians(90), 0.0, 0.0)
    mat = bpy.data.materials.new("rotulo")
    mat.diffuse_color = (0.05, 0.05, 0.05, 1.0)
    txt_d.materials.append(mat)
    return txt


def preparar_cena(corpo: Path, do_chao: bool = False) -> tuple[bpy.types.Object, float]:
    c.cena_vazia()
    c.importar_vrm(corpo)
    configurar_cena()
    objs = c.malhas()
    altura = enquadrar(objs, do_chao=do_chao)
    zmin = min([(o.matrix_world @ Vector(v)).z for o in objs for v in o.bound_box] + ([0.0] if do_chao else []))
    return rotulo(altura, zmin), altura


def render(caminho: Path) -> None:
    # Workbench só na hora de renderizar: o importador VRM falha se a cena já estiver nele.
    cena = bpy.context.scene
    motor = cena.render.engine
    cena.render.engine = "BLENDER_WORKBENCH"
    cena.render.filepath = str(caminho)
    bpy.ops.render.render(write_still=True)
    cena.render.engine = motor


def folha(imagens: list[Path], saida: Path) -> None:
    if not imagens:
        return
    linhas = math.ceil(len(imagens) / COLUNAS)
    cols = min(COLUNAS, len(imagens))
    grade = np.ones((linhas * ALT, cols * LARG, 4), dtype=np.float32)
    for k, arq in enumerate(imagens):
        img = bpy.data.images.load(str(arq))
        px = np.array(img.pixels[:], dtype=np.float32).reshape(img.size[1], img.size[0], 4)
        bpy.data.images.remove(img)
        lin = linhas - 1 - k // COLUNAS  # pixels do Blender começam embaixo
        col = k % COLUNAS
        grade[lin * ALT:(lin + 1) * ALT, col * LARG:(col + 1) * LARG] = px[:ALT, :LARG]
    out = bpy.data.images.new("folha", cols * LARG, linhas * ALT, alpha=True)
    out.pixels = grade.ravel()
    out.filepath_raw = str(saida)
    out.file_format = "PNG"
    out.save()


def main() -> int:
    p = argparse.ArgumentParser()
    p.add_argument("--corpo", required=True)
    p.add_argument("--folha", required=True)
    p.add_argument("--pecas", nargs="*", default=[])
    p.add_argument("--so-roupa", action="store_true", help="o corpo só acerta a câmera e sai da cena (peças infantis)")
    a = p.parse_args(c.argumentos())
    folha_arq = Path(a.folha)
    pasta = folha_arq.parent / "_previas"
    pasta.mkdir(parents=True, exist_ok=True)

    txt, _ = preparar_cena(Path(a.corpo), a.so_roupa)
    imagens = []
    if a.so_roupa:
        for o in c.malhas() + [x for x in bpy.data.objects if x.type == "ARMATURE"]:
            bpy.data.objects.remove(o, do_unlink=True)
    else:
        txt.data.body = "corpo_careca"
        render(pasta / "corpo_careca.png")
        imagens.append(pasta / "corpo_careca.png")
    for peca in map(Path, a.pecas):
        antes = set(bpy.data.objects)
        try:
            c.importar_vrm_extra(peca)
        except Exception as e:  # noqa: BLE001
            print("PREVIA_ERRO", peca.name, repr(e), flush=True)
            continue
        novos = [o for o in bpy.data.objects if o not in antes]
        txt.data.body = peca.stem
        render(pasta / f"{peca.stem}.png")
        imagens.append(pasta / f"{peca.stem}.png")
        for o in novos:
            bpy.data.objects.remove(o, do_unlink=True)
        print("PREVIA_OK", peca.stem, flush=True)
    folha(imagens, folha_arq)
    print("RESULTADO_OK folha", folha_arq, flush=True)
    return 0


if __name__ == "__main__":
    codigo = main()
    sys.stdout.flush()
    import os
    os._exit(codigo)
