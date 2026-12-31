"""Gera a base própria do zero, com um comando. Nada é baixado e nenhum arquivo do VRoid é aberto (há um vigia).

    python ferramentas/blender/propria/gerar.py                  tudo, mulher e homem
    python ferramentas/blender/propria/gerar.py --sexo f         só a mulher
    python ferramentas/blender/propria/gerar.py --so rosto       só as feições e os tipos de olho, sem cabelo, corpo nem roupa
    python ferramentas/blender/propria/gerar.py --so cabelo     só os cabelos (numa pasta que já tem o resto)
    python ferramentas/blender/propria/gerar.py --so roupa      só a roupa de roupa.py (101 em diante), numa pasta que já tem o corpo
    python ferramentas/blender/propria/gerar.py --so costura    só a roupa de ../pecas_proprias.json (51 a 59), costurada no corpo
    python ferramentas/blender/propria/gerar.py --so costura --sexo f --pecas cima_f51,cabeca_f52   só estas
    python ferramentas/blender/propria/gerar.py --so infantil   só o corpo de criança e as roupas infantis (71 em diante)
    python ferramentas/blender/propria/gerar.py --previa a.png --sexo f --tracos rosto_nariz:1 --expressoes boca_rindo:1
                                                                 só uma foto rápida, sem gravar modelo

Sai em personagens/propria/feminino/ e masculino/ (fora do git). Os números estão em medidas.py e medidas_corpo.py.
"""
from __future__ import annotations

import argparse
import subprocess
import sys
from pathlib import Path

AQUI = Path(__file__).resolve().parent
sys.path.insert(0, str(AQUI.parent))
import separar  # noqa: E402  (só para achar o Blender)

RAIZ = AQUI.parents[2]
PASTAS = {"f": "feminino", "m": "masculino"}


def main() -> int:
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    a.add_argument("--sexo", choices=["f", "m"])
    a.add_argument("--saida", default=str(RAIZ / "personagens" / "propria"), help="outra pasta, para provar que sai igual")
    a.add_argument("--previa", help="só uma foto: o que vier depois (--vistas, --luzes, --feicoes, --olhos, --tracos, --expressoes, --cabelo) vai para o Blender")
    a.add_argument("--so", choices=["rosto", "cabelo", "roupa", "costura", "infantil"], help="só uma parte; o resto da pasta fica como está")
    a.add_argument("--pecas", help="com --so costura ou infantil: só estas peças, separadas por vírgula")
    a.add_argument("--blender")
    a, resto = a.parse_known_args()
    if a.pecas and a.so not in ("costura", "infantil"):
        sys.exit("--pecas só vale junto com --so costura ou --so infantil")
    blender = separar.achar_blender(a.blender)
    falhas = 0
    for s in [a.sexo] if a.sexo else ["f", "m"]:
        cmd = [str(blender), "-b", "--python-exit-code", "3", "--python", str(AQUI / "bl_propria.py"), "--", "--sexo", s, "--saida", str(Path(a.saida) / PASTAS[s])]
        if a.previa:
            foto = Path(a.previa).resolve()
            cmd += ["--previa", str(foto if a.sexo else foto.with_stem(f"{foto.stem}_{s}")), *resto]
        else:
            cmd += ["--exportar", *(["--so", a.so] if a.so else []), *(["--pecas", a.pecas] if a.pecas else [])]
        p = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, encoding="utf-8", errors="replace")
        for linha in p.stdout.splitlines():
            if linha.startswith(("RESULTADO_", "Traceback", "  File", "RuntimeError", "Error")) or (p.returncode and "Error" in linha):
                print("   ", linha.rstrip())
        falhas += p.returncode != 0
    if not a.previa:                # as poses de conferência, para as fotos do Godot usarem as mesmas
        import json
        sys.path.insert(0, str(AQUI))
        import poses
        (Path(a.saida) / "poses.json").write_text(json.dumps({n: poses.ossos(n) for n in poses.POSES}), encoding="utf-8")
        if not falhas:
            import catalogo                 # o catálogo do plugin e os traços do rosto
            catalogo.tudo(Path(a.saida), [a.sexo] if a.sexo else ["f", "m"])
    return 1 if falhas else 0


if __name__ == "__main__":
    sys.exit(main())
