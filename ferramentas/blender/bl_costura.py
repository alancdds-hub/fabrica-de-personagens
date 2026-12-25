"""A18.0 — Costura as peças feitas por nós (roda dentro do Blender).

Uso (o costura.py chama isto sozinho):
  blender -b --python bl_costura.py -- --corpo corpo_careca.vrm --sexo m --trabalhos lista.json
  lista.json: [{"nome": "vestido_m51", "tipo": "vestido", "molde": "tunica.habito", "opcoes": {}, "saida": pasta}]

Para cada peça: abre o corpo (manequim), chama a função do molde (bl_moldes_<arquivo>.py), monta a malha, a
textura e o material, tira o corpo e o rosto da cena e exporta um .vrm igual aos do separar.py: a peça
sozinha, no esqueleto da base. O .json ao lado tem os mesmos campos e "origem": "propria".
"""
from __future__ import annotations

import argparse
import importlib
import json
import os
import sys
import time
import traceback
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bl_comum as c  # noqa: E402
import bl_infantil  # noqa: E402
import bl_molde  # noqa: E402
import bl_pintura  # noqa: E402
import bl_separar  # noqa: E402
import procedencia  # noqa: E402

VERSAO = 1


def costurar(t: dict, corpo: Path, sexo: str) -> dict:
    # Roupa de criança é costurada no boneco liso infantil, nunca no corpo de adulto.
    m = (bl_infantil.ManequimInfantil if t.get("infantil") else bl_molde.Manequim)(corpo, sexo)
    arquivo, funcao = t["molde"].split(".")
    molde = getattr(importlib.import_module(f"bl_moldes_{arquivo}"), funcao)
    grades, telas, lado = molde(m, t.get("opcoes", {}))
    imagem = bl_pintura.montar_folha(telas, lado, t["nome"])
    if t.get("textura"):
        imagem.save(filepath=str(Path(t["textura"]) / f"{t['nome']}.png"))
    bl_molde.montar_malha(m, t["nome"], grades, lado, imagem)
    c.apagar_objeto(m.corpo)
    c.apagar_objeto(m.rosto)
    # As molas do corpo base já estão no corpo; a peça não as repete.
    molas = c.ext(m.arm).spring_bone1
    for i in reversed(range(len(molas.springs))):
        molas.springs.remove(i)
    c.limpar_expressoes(m.arm)
    c.ext(m.arm).vrm1.meta.vrm_name = t["nome"]
    resultado = {
        "versao": VERSAO, "nome": t["nome"], "rotulo": t.get("rotulo", ""), "tipo": t["tipo"], "sexo": sexo, "origem": "propria",
        "procedencia": procedencia.da_costura(corpo),
        "molde": t["molde"], "opcoes": t.get("opcoes", {}), "base": corpo.name, "malhas": c.resumo_cena(),
        "ossos_extras": [], "molas": 0, "salto_mm": 0.0, "pele_coberta_pct": 0.0, "avisos": [],
        "notas": ["peça feita por nós (ver docs/ORIGEM_ASSETS.md)"],
    }
    resultado.update(m.dados)
    if t.get("infantil"):
        resultado["infantil"] = True
    if t.get("folga_mascara"):
        resultado["folga_mascara"] = t["folga_mascara"]
    c.exportar_vrm(Path(t["saida"]) / f"{t['nome']}.vrm", m.arm)
    return resultado


def main() -> int:
    p = argparse.ArgumentParser()
    p.add_argument("--corpo", required=True)
    p.add_argument("--sexo", required=True)
    p.add_argument("--trabalhos", required=True)
    a = p.parse_args(c.argumentos())
    falhas = 0
    for t in json.loads(Path(a.trabalhos).read_text(encoding="utf-8")):
        inicio = time.time()
        pasta = Path(t["saida"])
        erro = pasta / f"{t['nome']}.erro.txt"
        try:
            res = costurar(t, Path(a.corpo), a.sexo)
            res["conferencia"] = bl_separar.conferir_exportado(pasta / f"{t['nome']}.vrm", res) or "ok"
            res["segundos"] = round(time.time() - inicio, 1)
            c.salvar_json(pasta / f"{t['nome']}.json", res)
            erro.unlink(missing_ok=True)
            pontos = sum(x["vertices"] for x in res["malhas"].values())
            print(f"RESULTADO_OK {t['nome']} {pontos} pontos, conferência {res['conferencia']}, "
                  f"{res['segundos']} s", flush=True)
        except Exception as e:  # noqa: BLE001
            falhas += 1
            pasta.mkdir(parents=True, exist_ok=True)
            erro.write_text(traceback.format_exc(), encoding="utf-8")
            print("RESULTADO_ERRO", t["nome"], repr(e), traceback.format_exc().replace("\n", " | "), flush=True)
    return 1 if falhas else 0


if __name__ == "__main__":
    codigo = main()
    sys.stdout.flush()
    os._exit(codigo)
