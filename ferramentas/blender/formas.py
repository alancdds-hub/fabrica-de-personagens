"""F2.3 / F2.4 — Formas de corpo e rosto (executor).

  python ferramentas/blender/formas.py criar              # formas iniciais no corpo careca
  python ferramentas/blender/formas.py criar --refazer corpo_cintura,rosto_nariz
  python ferramentas/blender/formas.py copiar             # copia as formas para todas as peças
  python ferramentas/blender/formas.py copiar --teste --saida C:/tmp/teste_formas
  python ferramentas/blender/formas.py copiar --so cima_f01,vestido_f01

"criar" faz personagens/<sexo>/pecas/corpo_formas.blend (para esculpir),
corpo_formas.vrm (corpo careca com as formas) e previas_formas.png.
Forma já existente no .blend não é refeita (o que o Alan esculpiu fica).

"copiar" regrava cada peça em pecas/<tipo>/<nome>.vrm com as mesmas formas do corpo
(ou grava em --saida, para testar sem mexer nas peças). Rode de novo sempre que mudar
as formas do corpo ou separar peças novas. Detalhes em bl_formas.py.
"""
from __future__ import annotations

import argparse
import json
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from separar import RAIZ, SEXOS, TIPOS, achar_blender, rodar_blender  # noqa: E402


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("modo", choices=["criar", "copiar"])
    p.add_argument("--sexo", choices=["f", "m", "ambos"], default="ambos")
    p.add_argument("--refazer", default="", help="criar: NOME,NOME ou 'todas'")
    p.add_argument("--sem-previa", action="store_true")
    p.add_argument("--so", help="copiar: só estas peças (nomes separados por vírgula)")
    p.add_argument("--teste", action="store_true", help="copiar: só a primeira peça de cada tipo")
    p.add_argument("--saida", help="copiar: grava aqui em vez de regravar as peças")
    p.add_argument("--personagens", default=str(RAIZ / "personagens"))
    p.add_argument("--blender")
    a = p.parse_args()
    blender = achar_blender(a.blender)
    falhas = 0
    for letra in (["f", "m"] if a.sexo == "ambos" else [a.sexo]):
        pecas = Path(a.personagens) / SEXOS[letra] / "pecas"
        print(f"\n== {SEXOS[letra]}")
        if not (pecas / "corpo_careca.vrm").exists():
            print("  falta corpo_careca.vrm: rode separar.py antes")
            falhas += 1
            continue
        if a.modo == "criar":
            args = ["criar", "--pecas", str(pecas)]
            if a.refazer:
                args += ["--refazer", a.refazer]
            if a.sem_previa:
                args.append("--sem-previa")
            falhas += rodar_blender(blender, args, 900, "bl_formas.py") != 0
            print(f"  {pecas / 'corpo_formas.blend'}\n  {pecas / 'previas_formas.png'}")
            continue
        if not (pecas / "corpo_formas.vrm").exists():
            print("  falta corpo_formas.vrm: rode 'formas.py criar' antes")
            falhas += 1
            continue
        vrms = sorted((v for t in TIPOS for v in (pecas / t).glob("*.vrm")),
                      key=lambda v: (TIPOS.index(v.parent.name), v.stem))
        if a.so:
            vrms = [v for v in vrms if v.stem in a.so.split(",")]
        if a.teste:
            vistos: set[str] = set()
            vrms = [v for v in vrms if not (v.parent.name in vistos or vistos.add(v.parent.name))]
        destino = (lambda v: Path(a.saida) / SEXOS[letra] / v.parent.name / v.name) if a.saida else (lambda v: v)
        trabalhos = [{"entrada": str(v), "saida": str(destino(v))} for v in vrms]
        lista = pecas / "_trabalhos_formas.json"
        lista.write_text(json.dumps(trabalhos, ensure_ascii=False), encoding="utf-8")
        print(f"  copiando formas para {len(trabalhos)} peças")
        inicio = time.time()
        falhas += rodar_blender(blender, ["copiar", "--pecas", str(pecas), "--trabalhos", str(lista)],
                                120 * len(trabalhos) + 120, "bl_formas.py") != 0
        lista.unlink(missing_ok=True)
        print(f"  tempo: {time.time() - inicio:.0f} s")
    return 1 if falhas else 0


if __name__ == "__main__":
    sys.exit(main())
