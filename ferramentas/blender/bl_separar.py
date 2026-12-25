"""F2.1 — Separa UMA peça de um .vrm do VRoid (roda dentro do Blender).

Uso (o separar.py chama isto sozinho):
  blender -b --python bl_separar.py -- --base "Female Model.vrm" --entrada cima_f01.vrm
          --saida pecas/cima --nome cima_f01 --tipo cima --sexo f
  blender -b --python bl_separar.py -- --base "Female Model.vrm" --saida pecas --corpo-base --sexo f

O que faz com uma peça:
  1. Lê o corpo base (careca, sem roupa) para comparar.
  2. Abre a peça. O VRoid exporta o corpo inteiro junto com ela.
  3. Cabelo: fica a malha do cabelo + a "touca" (material *_HAIR dentro da malha do corpo).
     Roupa: ficam só as faces com material de roupa da malha do corpo.
     Sai: rosto, pele do corpo, e o que não for da peça.
  4. Molas (spring bones) que só usam ossos do corpo base (ex.: busto) saem — o corpo já as tem.
  5. Confere: esqueleto igual ao da base, pele da peça no mesmo lugar da pele da base.
  6. Exporta <nome>.vrm (VRM 1.0, mesmo esqueleto, materiais MToon e molas da peça)
     e <nome>.json (o que tem dentro, avisos e quanto da pele a peça cobre).
  7. Reabre o .vrm exportado e confere de novo.
"""
from __future__ import annotations

import argparse
import sys
import time
import traceback
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bl_comum as c  # noqa: E402

VERSAO = 2


def ler_base(caminho: Path) -> dict:
    c.cena_vazia()
    arm = c.importar_vrm(caminho)
    body = c.corpo()
    if body is None:
        raise RuntimeError("Não achei a malha do corpo na base")
    pele = c.pele_por_face(body)
    cantos = [canto for f in pele for canto in f]
    return {
        "ossos": c.ossos_repouso(arm),
        "raizes": {b.name for b in arm.data.bones if b.parent is None},
        "pele_faces_uv": [[uv for uv, _ in f] for f in pele],
        "pele_uv": c.kdtree([uv for uv, _ in cantos]),
        "pele_3d": [p3 for _, p3 in cantos],
        "pele_faces": len(pele),
    }


def separar_peca(a: argparse.Namespace, base: dict) -> dict:
    avisos: list[str] = []  # algo pode estar errado
    notas: list[str] = []   # esperado, mas o plugin precisa saber
    c.cena_vazia()
    arm = c.importar_vrm(Path(a.entrada))
    objs = c.malhas()
    body = c.corpo(objs)
    face = c.rosto(objs)
    if body is None:
        raise RuntimeError("Não achei a malha do corpo (material Body_00_SKIN)")

    # --- Conferências contra o corpo base, antes de cortar ---
    # Calçado com salto: o VRoid levanta o corpo inteiro (todos os ossos menos a raiz).
    # Descemos a peça pela mesma altura e guardamos o salto para o plugin levantar o personagem.
    ossos_peca = c.ossos_repouso(arm)
    faltando = [n for n in base["ossos"] if n not in ossos_peca]
    if faltando:
        avisos.append(f"faltam {len(faltando)} ossos da base: {faltando[:5]}")
    comuns = [n for n in base["ossos"] if n in ossos_peca and n not in base["raizes"]]
    deltas = {n: Vector(ossos_peca[n]) - Vector(base["ossos"][n]) for n in comuns}
    salto = Vector((0.0, 0.0, 0.0))
    if deltas:
        media = sum(deltas.values(), Vector((0.0, 0.0, 0.0))) / len(deltas)
        if media.length > c.TOL_POSICAO and all((d - media).length < 5 * c.TOL_POSICAO
                                                for d in deltas.values()):
            salto = media
            c.mover_tudo(arm, -salto)
            ossos_peca = c.ossos_repouso(arm)
    desvio = 0.0
    for n in comuns:
        desvio = max(desvio, (Vector(ossos_peca[n]) - Vector(base["ossos"][n])).length)
    if desvio > c.TOL_POSICAO:
        avisos.append(f"esqueleto diferente da base (desvio {desvio * 1000:.2f} mm, não é só salto)")
    ossos_extras = sorted(set(ossos_peca) - set(base["ossos"]))

    # Pele, comparada pelo UV de cada canto de face (ver bl_comum.pele_por_face).
    # Face da base sem nenhum canto na peça = pele escondida sob a peça (o VRoid apaga).
    # Canto que mudou de lugar = pele apertada pela roupa (ou pé arqueado pelo salto).
    TOL_UV = 1e-5
    cantos_peca = [canto for f in c.pele_por_face(body) for canto in f]
    kd_peca = c.kdtree([uv for uv, _ in cantos_peca]) if cantos_peca else None
    pele_coberta = 0
    for cantos_base in base["pele_faces_uv"]:
        if kd_peca is None or all(kd_peca.find(uv)[2] > TOL_UV for uv in cantos_base):
            pele_coberta += 1
    novos = 0
    deslocadas = 0
    desloc_max = 0.0
    for uv, p3 in cantos_peca:
        _, i, dist = base["pele_uv"].find(uv)
        if dist > TOL_UV:
            novos += 1
            continue
        d = (p3 - base["pele_3d"][i]).length
        if d > 1e-3:
            deslocadas += 1
            desloc_max = max(desloc_max, d)
    # Até ~5% de pontos novos é normal: o VRoid retriangula a pele na borda da roupa.
    if cantos_peca and novos > 0.10 * len(cantos_peca):
        avisos.append(f"{novos} pontos de pele que a base não tem (corpo foi mexido?)")
    if desloc_max > 0.005:
        notas.append(f"no VRoid a peça deforma o corpo: {deslocadas} pontos de pele mexidos, "
                     f"até {desloc_max * 1000:.0f} mm")
    if salto.length > 0:
        notas.append(f"salto de {salto.z * 1000:.1f} mm: peça descida para o esqueleto da base; "
                     "o plugin deve levantar o personagem nessa altura")

    # --- Corte ---
    tipos = [c.tipo_material(s.material.name) if s.material else "" for s in body.material_slots]
    contagem = {t: 0 for t in ("pele", "cabelo", "roupa")}
    for p in body.data.polygons:
        contagem[tipos[p.material_index]] = contagem.get(tipos[p.material_index], 0) + 1

    cabelos = [o for o in objs if o not in (body, face) and all(
        s.material and c.tipo_material(s.material.name) == "cabelo" for s in o.material_slots)]
    outras = [o for o in objs if o not in (body, face) and o not in cabelos]

    if face is not None:
        nomes_rosto = {s.material.name for s in face.material_slots if s.material}
        estranhos = [n for n in nomes_rosto if "_FACE" not in n.upper() and "_EYE" not in n.upper()
                     and "_SKIN" not in n.upper()]
        if estranhos:
            avisos.append(f"rosto tem materiais fora do padrão (ficaram de fora): {estranhos}")
        c.apagar_objeto(face)

    if a.tipo == "cabelo":
        if contagem["roupa"]:
            avisos.append(f"arquivo de cabelo tem {contagem['roupa']} faces de roupa (ficaram de fora)")
        if not cabelos:
            avisos.append("não achei a malha do cabelo")
        for o in outras:
            avisos.append(f"malha extra '{o.name}' ficou de fora")
            c.apagar_objeto(o)
        manter = {i for i, t in enumerate(tipos) if t == "cabelo"}
        if manter:
            c.manter_faces(body, manter)
            c.renomear(body, f"{a.nome}_base")
        else:
            c.apagar_objeto(body)
        for i, o in enumerate(cabelos):
            c.renomear(o, a.nome if i == 0 else f"{a.nome}_{i + 1}")
    else:
        if contagem["cabelo"] or cabelos:
            avisos.append("arquivo de roupa tem cabelo (ficou de fora)")
        for o in cabelos:
            c.apagar_objeto(o)
        for o in outras:
            avisos.append(f"malha extra '{o.name}' mantida como parte da roupa")
        manter = {i for i, t in enumerate(tipos) if t == "roupa"}
        if not manter:
            raise RuntimeError("não há faces de roupa neste arquivo")
        c.manter_faces(body, manter)
        c.renomear(body, a.nome)
        for i, o in enumerate(outras):
            c.renomear(o, f"{a.nome}_{i + 2}")

    for o in c.malhas():
        c.remover_grupos_vazios(o)

    # --- Molas: sai o que é só do corpo base ---
    sb = c.ext(arm).spring_bone1
    molas_tiradas = 0
    for i in reversed(range(len(sb.springs))):
        ossos_mola = [j.node.bone_name for j in sb.springs[i].joints]
        if all(n in base["ossos"] for n in ossos_mola):
            sb.springs.remove(i)
            molas_tiradas += 1
    c.limpar_expressoes(arm)
    c.ext(arm).vrm1.meta.vrm_name = a.nome

    resultado = {
        "versao": VERSAO,
        "nome": a.nome,
        "tipo": a.tipo,
        "sexo": a.sexo,
        "origem": Path(a.entrada).name,
        "procedencia": "vroid",
        "base": Path(a.base).name,
        "malhas": c.resumo_cena(),
        "ossos_extras": ossos_extras,
        "molas": len(sb.springs),
        "molas_tiradas_da_base": molas_tiradas,
        "desvio_esqueleto_mm": round(desvio * 1000, 4),
        "salto_mm": round(salto.z * 1000, 1),
        "pele_mexida_pontos": deslocadas,
        "pele_recortada_pontos": novos,
        "pele_mexida_max_mm": round(desloc_max * 1000, 1),
        "pele_coberta_faces": pele_coberta,
        "pele_coberta_pct": round(100 * pele_coberta / max(1, base["pele_faces"]), 1),
        "avisos": avisos,
        "notas": notas,
    }
    saida = Path(a.saida) / f"{a.nome}.vrm"
    c.exportar_vrm(saida, arm)
    return resultado


def separar_base(a: argparse.Namespace) -> dict:
    """Corpo careca e sem roupa, só com pele, rosto e as molas do corpo."""
    avisos: list[str] = []
    c.cena_vazia()
    arm = c.importar_vrm(Path(a.base))
    body = c.corpo()
    tipos = [c.tipo_material(s.material.name) if s.material else "" for s in body.material_slots]
    if any(t != "pele" for t in tipos):
        avisos.append("a base tinha cabelo ou roupa na malha do corpo (tirado)")
        c.manter_faces(body, {i for i, t in enumerate(tipos) if t == "pele"})
    for o in c.malhas():
        if o is not body and o is not c.rosto():
            avisos.append(f"malha '{o.name}' tirada da base")
            c.apagar_objeto(o)
    c.limpar_expressoes(arm)
    c.ext(arm).vrm1.meta.vrm_name = "corpo_careca"
    resultado = {
        "versao": VERSAO,
        "nome": "corpo_careca",
        "tipo": "corpo",
        "sexo": a.sexo,
        "origem": Path(a.base).name,
        "procedencia": "vroid",
        "malhas": c.resumo_cena(),
        "ossos": len(arm.data.bones),
        "ossos_humanoides": c.ossos_humanoides(arm),
        "molas": len(c.ext(arm).spring_bone1.springs),
        "avisos": avisos,
    }
    c.exportar_vrm(Path(a.saida) / "corpo_careca.vrm", arm)
    return resultado


def conferir_exportado(caminho: Path, esperado: dict) -> list[str]:
    """Reabre o .vrm exportado e compara com o que devia ter saído."""
    problemas = []
    c.cena_vazia()
    arm = c.importar_vrm(caminho)
    if c.ext(arm).spec_version != "1.0":
        problemas.append(f"não saiu VRM 1.0 ({c.ext(arm).spec_version})")
    if len(c.ossos_humanoides(arm)) < 15:
        problemas.append("ossos humanoides não vieram")
    lido = c.resumo_cena()
    faces_esperadas = sum(m["faces"] for m in esperado["malhas"].values())
    faces_lidas = sum(m["faces"] for m in lido.values())
    if faces_lidas != faces_esperadas:
        problemas.append(f"faces: esperava {faces_esperadas}, li {faces_lidas}")
    if len(lido) != len(esperado["malhas"]):
        problemas.append(f"malhas: esperava {list(esperado['malhas'])}, li {list(lido)}")
    if c.corpo(c.malhas()) is not None and esperado["tipo"] != "corpo":
        problemas.append("a pele do corpo voltou junto com a peça")
    return problemas


def um_trabalho(a: argparse.Namespace, base: dict | None) -> bool:
    inicio = time.time()
    nome = "corpo_careca" if a.corpo_base else a.nome
    json_saida = Path(a.saida) / f"{nome}.json"
    erro_json = Path(a.saida) / f"{nome}.erro.txt"
    json_saida.unlink(missing_ok=True)  # resultado antigo não pode sobrar se este falhar
    try:
        if a.corpo_base:
            res = separar_base(a)
        else:
            res = separar_peca(a, base)
        res["conferencia"] = conferir_exportado(Path(a.saida) / f"{nome}.vrm", res) or "ok"
        res["segundos"] = round(time.time() - inicio, 1)
        c.salvar_json(json_saida, res)
        erro_json.unlink(missing_ok=True)
        print("RESULTADO_OK", nome, res["segundos"], "s", flush=True)
        return True
    except Exception as e:  # noqa: BLE001
        erro_json.parent.mkdir(parents=True, exist_ok=True)
        erro_json.write_text(traceback.format_exc(), encoding="utf-8")
        traceback.print_exc()
        print("RESULTADO_ERRO", nome, repr(e), flush=True)
        return False


def main() -> int:
    p = argparse.ArgumentParser()
    p.add_argument("--base", required=True)
    p.add_argument("--sexo", required=True)
    p.add_argument("--saida", help="pasta de saída (um trabalho só)")
    p.add_argument("--entrada")
    p.add_argument("--nome")
    p.add_argument("--tipo")
    p.add_argument("--corpo-base", action="store_true")
    p.add_argument("--trabalhos", help="JSON com lista de {entrada, saida, nome, tipo}")
    a = p.parse_args(c.argumentos())

    if a.corpo_base:
        return 0 if um_trabalho(a, None) else 1

    base = ler_base(Path(a.base))
    if a.trabalhos:
        import json
        lista = json.loads(Path(a.trabalhos).read_text(encoding="utf-8"))
    else:
        lista = [{"entrada": a.entrada, "saida": a.saida, "nome": a.nome, "tipo": a.tipo}]
    falhas = 0
    for t in lista:
        ns = argparse.Namespace(base=a.base, sexo=a.sexo, corpo_base=False, **t)
        if not um_trabalho(ns, base):
            falhas += 1
    return 1 if falhas else 0


if __name__ == "__main__":
    codigo = main()
    sys.stdout.flush()
    # Sai do Blender com o código certo (o executor lê isso).
    import os
    os._exit(codigo)
