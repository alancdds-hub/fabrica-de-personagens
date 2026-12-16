"""Funções comuns aos scripts que rodam DENTRO do Blender (com o add-on VRM).

Não rode este arquivo sozinho. Ele é importado por bl_separar.py, bl_formas_criar.py
e bl_formas_copiar.py.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector
from mathutils.kdtree import KDTree

# Tolerância para dizer que dois vértices estão "no mesmo lugar" (metros).
TOL_POSICAO = 1e-4


def argumentos() -> list[str]:
    """Argumentos depois de '--' na linha de comando do Blender."""
    return sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def cena_vazia() -> None:
    # read_homefile mantém o add-on VRM ligado (read_factory_settings desligaria).
    bpy.ops.wm.read_homefile(use_empty=True)


def importar_vrm(caminho: Path) -> bpy.types.Object:
    """Importa um .vrm e devolve o objeto Armature."""
    if "vrm" not in dir(bpy.ops.import_scene):
        raise RuntimeError("Add-on VRM não está ligado no Blender (rode instalar_blender.ps1).")
    r = bpy.ops.import_scene.vrm(filepath=str(caminho))
    if r != {"FINISHED"}:
        raise RuntimeError(f"Falha ao importar {caminho}: {r}")
    return armature()


def importar_vrm_extra(caminho: Path) -> None:
    """Importa um .vrm numa cena que já tem outro (para prévias). Não devolve nada."""
    r = bpy.ops.import_scene.vrm(filepath=str(caminho))
    if r != {"FINISHED"}:
        raise RuntimeError(f"Falha ao importar {caminho}: {r}")


def armature() -> bpy.types.Object:
    arms = [o for o in bpy.data.objects if o.type == "ARMATURE"]
    if len(arms) != 1:
        raise RuntimeError(f"Esperava 1 armature, achei {len(arms)}")
    return arms[0]


def exportar_vrm(caminho: Path, arm: bpy.types.Object) -> None:
    caminho.parent.mkdir(parents=True, exist_ok=True)
    tmp = caminho.with_suffix(".tmp.vrm")
    r = bpy.ops.export_scene.vrm(
        filepath=str(tmp), armature_object_name=arm.name, ignore_warning=True
    )
    if r != {"FINISHED"} or not tmp.exists():
        raise RuntimeError(f"Falha ao exportar {caminho}: {r}")
    tmp.replace(caminho)


def malhas() -> list[bpy.types.Object]:
    return [o for o in bpy.data.objects if o.type == "MESH"]


def tipo_material(nome: str) -> str:
    """'pele', 'cabelo' ou 'roupa', pelo nome do material do VRoid."""
    n = nome.upper()
    if "_SKIN" in n:
        return "pele"
    if "_HAIR" in n:
        return "cabelo"
    return "roupa"


def corpo(objs: list[bpy.types.Object] | None = None) -> bpy.types.Object | None:
    """A malha do corpo ('Body'): a que tem o material de pele do corpo."""
    for o in objs or malhas():
        if any(s.material and "BODY_00_SKIN" in s.material.name.upper() for s in o.material_slots):
            return o
    return None


def rosto(objs: list[bpy.types.Object] | None = None) -> bpy.types.Object | None:
    for o in objs or malhas():
        if any(s.material and "FACE_00_SKIN" in s.material.name.upper() for s in o.material_slots):
            return o
    return None


def manter_faces(obj: bpy.types.Object, manter: set[int]) -> int:
    """Apaga as faces cujo índice de material não está em `manter`. Devolve quantas ficaram."""
    me = obj.data
    bm = bmesh.new()
    bm.from_mesh(me)
    apagar = [f for f in bm.faces if f.material_index not in manter]
    if apagar:
        bmesh.ops.delete(bm, geom=apagar, context="FACES")
    restantes = len(bm.faces)
    bm.to_mesh(me)
    bm.free()
    me.update()
    remover_materiais_sem_uso(obj)
    return restantes


def remover_materiais_sem_uso(obj: bpy.types.Object) -> None:
    me = obj.data
    usados = {p.material_index for p in me.polygons}
    # materials.pop() também corrige o índice de material das faces.
    for i in reversed(range(len(me.materials))):
        if i not in usados:
            me.materials.pop(index=i)
    # Modificadores de contorno (Geometry Nodes do add-on VRM) de materiais que saíram.
    restantes = {m for m in me.materials if m}
    for mod in list(obj.modifiers):
        if mod.type != "NODES":
            continue
        mats = [v for _, v in mod.items() if isinstance(v, bpy.types.Material)]
        if mats and not any(m in restantes for m in mats):
            obj.modifiers.remove(mod)


def remover_grupos_vazios(obj: bpy.types.Object) -> None:
    """Tira grupos de vértices (pesos de osso) que não pesam em nenhum vértice."""
    usados: set[int] = set()
    for v in obj.data.vertices:
        for g in v.groups:
            if g.weight > 0.0:
                usados.add(g.group)
    for vg in reversed(list(obj.vertex_groups)):
        if vg.index not in usados:
            obj.vertex_groups.remove(vg)


def apagar_objeto(obj: bpy.types.Object) -> None:
    dados = obj.data
    bpy.data.objects.remove(obj, do_unlink=True)
    if isinstance(dados, bpy.types.Mesh) and dados.users == 0:
        bpy.data.meshes.remove(dados)


def renomear(obj: bpy.types.Object, nome: str) -> None:
    obj.name = nome
    if obj.data is not None:
        obj.data.name = nome


def posicoes_faces_material(obj: bpy.types.Object, tipo: str) -> list[Vector]:
    """Centros das faces de um tipo de material (no espaço do objeto)."""
    tipos = [tipo_material(s.material.name) if s.material else "" for s in obj.material_slots]
    return [p.center.copy() for p in obj.data.polygons if tipos[p.material_index] == tipo]


def pele_por_face(obj: bpy.types.Object) -> list[list[tuple[Vector, Vector]]]:
    """Para cada face de pele: lista de (UV do canto, posição 3D do vértice).
    O UV identifica o ponto da pele mesmo que o corpo tenha se movido (salto),
    sido apertado pela roupa ou retriangulado pelo VRoid na borda da roupa."""
    tipos = [tipo_material(s.material.name) if s.material else "" for s in obj.material_slots]
    me = obj.data
    uv = me.uv_layers.active or (me.uv_layers[0] if me.uv_layers else None)
    if uv is None:
        raise RuntimeError(f"{obj.name} não tem UV")
    saida = []
    for p in me.polygons:
        if tipos[p.material_index] != "pele":
            continue
        cantos = []
        for li in p.loop_indices:
            u = uv.data[li].uv
            cantos.append((Vector((u.x, u.y, 0.0)), me.vertices[me.loops[li].vertex_index].co.copy()))
        saida.append(cantos)
    return saida


def mover_tudo(arm: bpy.types.Object, delta: Vector) -> None:
    """Move todos os ossos (menos a raiz) e todas as malhas por `delta` (espaço da armature)."""
    for o in malhas():
        if o.matrix_world != arm.matrix_world:
            raise RuntimeError(f"{o.name} não está alinhada com a armature")
        for v in o.data.vertices:
            v.co += delta
        if o.data.shape_keys:
            for k in o.data.shape_keys.key_blocks:
                for d in k.data:
                    d.co += delta
        o.data.update()
    bpy.context.view_layer.objects.active = arm
    with bpy.context.temp_override(active_object=arm, object=arm):
        bpy.ops.object.mode_set(mode="EDIT")
        # Guarda tudo antes: em osso "conectado", mexer na cabeça arrasta a ponta do pai.
        orig = {eb.name: (eb.head.copy(), eb.tail.copy()) for eb in arm.data.edit_bones}
        for eb in arm.data.edit_bones:
            if eb.parent is not None:
                eb.head = orig[eb.name][0] + delta
                eb.tail = orig[eb.name][1] + delta
        bpy.ops.object.mode_set(mode="OBJECT")


def kdtree(pontos: list[Vector]) -> KDTree:
    kd = KDTree(len(pontos))
    for i, p in enumerate(pontos):
        kd.insert(p, i)
    kd.balance()
    return kd


def ossos_repouso(arm: bpy.types.Object) -> dict[str, tuple[float, float, float]]:
    return {b.name: tuple(b.head_local) for b in arm.data.bones}


def ext(arm: bpy.types.Object):
    return arm.data.vrm_addon_extension


def ossos_humanoides(arm: bpy.types.Object) -> dict[str, str]:
    """{nome_vrm (ex.: 'hips'): nome_do_osso_no_blender}."""
    hb = ext(arm).vrm1.humanoid.human_bones
    saida = {}
    for nome, prop in hb.human_bone_name_to_human_bone().items():
        if prop.node.bone_name:
            saida[str(nome.value) if hasattr(nome, "value") else str(nome)] = prop.node.bone_name
    return saida


def limpar_expressoes(arm: bpy.types.Object) -> int:
    """Tira das expressões (piscar, boca...) os vínculos com malhas ou materiais que não existem mais."""
    nomes_malhas = {o.name for o in malhas()}
    materiais = {m for o in malhas() for s in o.material_slots if (m := s.material)}
    e1 = ext(arm).vrm1.expressions
    tiradas = 0
    todas = list(e1.preset.name_to_expression_dict().values()) + list(e1.custom)
    for e in todas:
        for i in reversed(range(len(e.morph_target_binds))):
            if e.morph_target_binds[i].node.mesh_object_name not in nomes_malhas:
                e.morph_target_binds.remove(i)
                tiradas += 1
        for colecao in (e.material_color_binds, e.texture_transform_binds):
            for i in reversed(range(len(colecao))):
                if colecao[i].material not in materiais:
                    colecao.remove(i)
                    tiradas += 1
    fp = ext(arm).vrm1.first_person.mesh_annotations
    for i in reversed(range(len(fp))):
        if fp[i].node.mesh_object_name not in nomes_malhas:
            fp.remove(i)
    return tiradas


def salvar_json(caminho: Path, dados: dict) -> None:
    caminho.parent.mkdir(parents=True, exist_ok=True)
    caminho.write_text(json.dumps(dados, ensure_ascii=False, indent=1), encoding="utf-8")


def resumo_cena() -> dict:
    """Malhas, faces e materiais da cena (para conferência)."""
    return {
        o.name: {
            "vertices": len(o.data.vertices),
            "faces": len(o.data.polygons),
            "materiais": [s.material.name if s.material else None for s in o.material_slots],
            "formas": [k.name for k in o.data.shape_keys.key_blocks[1:]] if o.data.shape_keys else [],
        }
        for o in malhas()
    }
