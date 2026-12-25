"""A16, parte 2 — Faz o corpo de criança (executor de bl_infantil.py).

Lê personagens/<sexo>/pecas/corpo_careca.vrm (sem alterar) e escreve, ao lado, corpo_infantil.vrm: o corpo de uma
criança de uns 9 anos, só com a pele que a roupa infantil deixa ver. As roupas são do costura.py, que chama isto
sozinho quando o corpo falta ou ficou velho.

  python ferramentas/blender/infantil.py             # os que faltam
  python ferramentas/blender/infantil.py --refazer   # refaz; depois rode costura.py --infantis --refazer
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

import separar

ARQUIVO = "corpo_infantil.vrm"


def em_dia(pecas: Path) -> bool:
    saida, base = pecas / ARQUIVO, pecas / "corpo_careca.vrm"
    return saida.exists() and saida.with_suffix(".json").exists() and saida.stat().st_mtime >= base.stat().st_mtime


def fazer(blender: Path, pecas: Path, letra: str, refazer: bool = False) -> int:
    """Devolve 0 se o corpo de criança está pronto."""
    base = pecas / "corpo_careca.vrm"
    if not base.exists():
        print(f"  falta {base} (rode separar.py)")
        return 1
    if em_dia(pecas) and not refazer:
        return 0
    print("  corpo_infantil")
    return separar.rodar_blender(blender, ["--corpo", str(base), "--sexo", letra, "--saida", str(pecas / ARQUIVO)], 300, "bl_infantil.py")


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--sexo", choices=["f", "m", "ambos"], default="ambos")
    p.add_argument("--refazer", action="store_true")
    p.add_argument("--personagens", default=str(separar.RAIZ / "personagens"))
    p.add_argument("--blender")
    a = p.parse_args()
    blender = separar.achar_blender(a.blender)
    falhas = 0
    for letra in (["f", "m"] if a.sexo == "ambos" else [a.sexo]):
        print(f"== {separar.SEXOS[letra]}")
        falhas += fazer(blender, Path(a.personagens) / separar.SEXOS[letra] / "pecas", letra, a.refazer) != 0
    return 1 if falhas else 0


if __name__ == "__main__":
    sys.exit(main())
