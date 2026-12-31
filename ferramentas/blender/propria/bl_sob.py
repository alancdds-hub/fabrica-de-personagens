"""Que pedaço da calça ou da saia cada peça de cima esconde (A21). Roda dentro do Blender; quem chama é bl_exportar.tudo.

É a máscara da pele (../bl_mascara.py) com a peça de baixo no lugar da pele: a calça não fura a camisa nem o casaco porque,
debaixo deles, ela não é desenhada. Sai em _mascaras/<de baixo>__sob__<de cima>.json, que o montador lê. Só adulto: por baixo da
roupa da criança não há corpo, e ali não se tira pano nenhum.
"""
from __future__ import annotations

import re
from pathlib import Path

import bl_corpo
import bl_mascara

DE_ADULTO = re.compile(r"^(cima|baixo)_[fm](5[1-9]|1\d\d)$")


def tudo(sexo: str, saida: Path) -> None:
    pecas = [a.stem for a in sorted(saida.glob(f"*_{sexo}*.vrm")) if DE_ADULTO.match(a.stem)]
    # Uma malha só: as grevas, de metal e pano, ficam inteiras.
    baixos = [n for n in pecas if n.startswith("baixo") and len(list(bl_mascara.Glb(saida / f"{n}.vrm").primitivas())) == 1]
    for velho in (saida / "_mascaras").glob("*__sob__*.json"):
        velho.unlink()
    bases: dict = {}
    for baixo in baixos:
        for cima in [n for n in pecas if n.startswith("cima")]:
            nome = f"{baixo}__sob__{cima}"
            m = bl_mascara.fazer(dict(base=str(saida / f"{baixo}.vrm"), entrada=str(saida / f"{cima}.vrm"), nome=nome, tipo="baixo",
                                      propria=True, base_e_pano=True, angulo=60), bases)
            bl_corpo._gravar(saida / "_mascaras" / f"{nome}.json",
                             {q: m[q] for q in ("versao", "nome", "tapado", "movidos", "posicoes", "normais")})
            print("RESULTADO_SOB", nome, f"esconde {100 * m['faces_escondidas'] / m['faces']:.0f}%", flush=True)
