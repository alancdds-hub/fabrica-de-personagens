"""De onde veio cada peça: o campo "procedencia" do .json ao lado dela. Os valores estão em
addons/fabrica_personagens/origens/origens.json; o que não tem o campo não sai para entrega.

Quem faz a peça já escreve o campo. Este programa põe nas que foram feitas antes disso e refaz o catalogo.json, sem abrir
o Blender nem mexer nos modelos:
  python ferramentas/blender/procedencia.py
"""
from __future__ import annotations

import json
import sys
from pathlib import Path


def da_costura(corpo: Path) -> str:
    """A roupa herda a origem do corpo em que foi costurada: dele vêm medidas, pesos e esqueleto."""
    ficha = corpo.with_suffix(".json")
    dados = json.loads(ficha.read_text(encoding="utf-8")) if ficha.exists() else {}
    return "propria_costura" if str(dados.get("procedencia", "")).startswith("propria_") else "vroid_derivada"


def main() -> int:
    import separar
    raiz = separar.RAIZ / "personagens"
    for letra, sexo in separar.SEXOS.items():
        pecas = raiz / sexo / "pecas"
        for ficha in sorted(pecas.rglob("*.json")):
            if ficha.name == "catalogo.json" or any(x.startswith("_") for x in ficha.relative_to(pecas).parts):
                continue
            dados = json.loads(ficha.read_text(encoding="utf-8"))
            if "procedencia" in dados:
                continue
            origem = dados.get("origem", "")
            if origem.endswith(".vrm"):  # Separada de um arquivo do VRoid Studio.
                dados["procedencia"] = "vroid"
            elif origem in ("propria", "ajustada"):
                dados["procedencia"] = da_costura(ficha.parents[1] / dados["base"]) if origem == "propria" else "vroid_derivada"
            else:
                print(f"SEM ORIGEM: {ficha}")
                continue
            ficha.write_text(json.dumps(dados, ensure_ascii=False, indent=1), encoding="utf-8")
        if pecas.exists():
            separar.relatorio(pecas, letra)
    for ficha in sorted((raiz / "propria").rglob("*.json")):
        dados = json.loads(ficha.read_text(encoding="utf-8"))
        if dados.get("feito_por") == "ferramentas/blender/propria/gerar.py" and "procedencia" not in dados:
            dados["procedencia"] = "propria_base"
            ficha.write_text(json.dumps(dados, ensure_ascii=False, indent=1), encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
