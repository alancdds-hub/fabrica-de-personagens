"""A17 — Máscaras da pele sob a roupa (executor).

Para cada roupa já separada (separar.py), calcula o que ela tapa da pele e salva em
personagens/<sexo>/pecas/_mascaras/<nome>.json. Os .vrm não são alterados.
O separar.py chama isto no fim; rodar à mão só é preciso para refazer.

Uso (na raiz do repositório):
  python ferramentas/blender/mascaras.py                          # as que faltam, os dois sexos
  python ferramentas/blender/mascaras.py --sexo f --so calcado_f01,baixo_f01
  python ferramentas/blender/mascaras.py --refazer                # todas de novo
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import separar

SEGUNDOS_POR_PECA = 60


def em_dia(saida: Path, fontes: list[Path]) -> bool:
    return saida.exists() and all(saida.stat().st_mtime >= f.stat().st_mtime for f in fontes)


def fazer(blender: Path, pasta: Path, letra: str, so: set[str] | None = None, refazer: bool = False) -> int:
    """Calcula as máscaras que faltam de um corpo. Devolve 0 se deu tudo certo."""
    pecas = pasta / "pecas"
    base = pecas / "corpo_careca.vrm"
    if not base.exists():
        print(f"  máscaras: falta {base} (rode separar.py)")
        return 1
    trabalhos = []
    for nome, tipo, origem in separar.listar_pecas(pasta, letra):
        if tipo == "cabelo" or (so and nome not in so) or not (pecas / tipo / f"{nome}.vrm").exists():
            continue
        saida = pecas / "_mascaras" / f"{nome}.json"
        if refazer or not em_dia(saida, [origem, base]):
            trabalhos.append({"base": str(base), "entrada": str(origem), "saida": str(saida),
                              "nome": nome, "tipo": tipo})
    # Peças feitas por nós (costura.py): o corpo é a própria base, e a roupa é a peça pronta.
    for dados in separar.listar_proprias(pecas):
        nome, tipo = dados["nome"], dados["tipo"]
        entrada, saida = pecas / tipo / f"{nome}.vrm", pecas / "_mascaras" / f"{nome}.json"
        # Roupa de criança tapa o corpo de criança.
        de_quem = pecas / "corpo_infantil.vrm" if dados.get("infantil") else base
        if (not so or nome in so) and (refazer or not em_dia(saida, [entrada, de_quem])):
            trabalhos.append({"base": str(de_quem), "entrada": str(entrada), "saida": str(saida), "nome": nome,
                              "tipo": tipo, "propria": True, "folga": dados.get("folga_mascara")})
    print(f"  máscaras: {len(trabalhos)} a fazer")
    if not trabalhos:
        return 0
    lista = pecas / "_mascaras.tmp.json"
    lista.write_text(json.dumps(trabalhos, ensure_ascii=False), encoding="utf-8")
    try:
        return separar.rodar_blender(blender, ["--trabalhos", str(lista)],
                                     SEGUNDOS_POR_PECA * len(trabalhos) + 120, "bl_mascara.py")
    finally:
        lista.unlink(missing_ok=True)


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--sexo", choices=["f", "m", "ambos"], default="ambos")
    p.add_argument("--so", help="nomes separados por vírgula (ex.: cima_f01,calcado_f04)")
    p.add_argument("--refazer", action="store_true", help="refaz as que já existem")
    p.add_argument("--personagens", default=str(separar.RAIZ / "personagens"))
    p.add_argument("--blender")
    a = p.parse_args()
    blender = separar.achar_blender(a.blender)
    falhas = 0
    for letra in (["f", "m"] if a.sexo == "ambos" else [a.sexo]):
        print(f"== {separar.SEXOS[letra]}")
        falhas += fazer(blender, Path(a.personagens) / separar.SEXOS[letra], letra,
                        set(a.so.split(",")) if a.so else None, a.refazer)
    return 1 if falhas else 0


if __name__ == "__main__":
    sys.exit(main())
