"""F2.3 / F2.4 — Formas de corpo e rosto (executor).

  python ferramentas/blender/formas.py criar              # formas iniciais no corpo careca
  python ferramentas/blender/formas.py criar --refazer corpo_cintura,rosto_nariz
  python ferramentas/blender/formas.py copiar             # as peças que faltam, os dois sexos
  python ferramentas/blender/formas.py copiar --refazer todas
  python ferramentas/blender/formas.py copiar --so cima_f01,vestido_f01

"criar" faz personagens/<sexo>/pecas/corpo_formas.blend (para esculpir),
corpo_formas.vrm (corpo careca com as formas) e previas_formas.png.
Forma já existente no .blend não é refeita (o que o Alan esculpiu fica).

"copiar" grava pecas/_formas/<nome>.json para o corpo e para cada peça: quanto cada ponto anda em cada
forma. Nenhum .vrm é alterado; apagar a pasta _formas desfaz tudo. Retoma de onde parou, e refaz sozinho o
que ficou velho (peça nova, ou forma mudada no corpo). O separar.py e o costura.py chamam a cópia para as
peças deles. Resumo e avisos: pecas/_formas/relatorio.txt. Detalhes em bl_formas_pecas.py.
"""
from __future__ import annotations

import argparse
import json
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import separar  # noqa: E402
from formas_dados import VERSAO  # noqa: E402

PASTA = "_formas"
SEGUNDOS_POR_PECA = 90


def rigidas() -> set[str]:
    """Placa, elmo e chapéu: crescem com o corpo sem marcar as curvas dele."""
    lista = json.loads((separar.AQUI / "pecas_proprias.json").read_text(encoding="utf-8"))["pecas"]
    return {p["nome"] for p in lista if p.get("rigida")}


def em_dia(saida: Path, fontes: list[Path], rigida: bool) -> bool:
    if not saida.exists() or any(saida.stat().st_mtime < f.stat().st_mtime for f in fontes):
        return False
    dados = json.loads(saida.read_text(encoding="utf-8"))
    return dados.get("versao") == VERSAO and bool(dados.get("rigida")) == rigida


def copiar(blender: Path, pecas: Path, so: set[str] | None = None, refazer: bool = False) -> int:
    """Copia as formas do corpo para as peças que faltam. Devolve 0 se deu tudo certo."""
    base, formas = pecas / "corpo_careca.vrm", pecas / "corpo_formas.vrm"
    if not formas.exists():
        print("  formas: falta corpo_formas.vrm (rode 'formas.py criar')")
        return 1
    duras = rigidas()
    todas = [("corpo", "corpo", base)]
    # Criança não tem formas: as peças infantis ficam de fora.
    infantis = {d["nome"] for d in separar.listar_proprias(pecas) if d.get("infantil")}
    todas += [(v.stem, t, v) for t in separar.TIPOS for v in sorted((pecas / t).glob("*.vrm")) if v.stem not in infantis]
    trabalhos = []
    for nome, tipo, vrm in todas:
        saida = pecas / PASTA / f"{nome}.json"
        if so and nome not in so:
            continue
        if refazer or not em_dia(saida, [vrm, base, formas], nome in duras):
            trabalhos.append({"formas": str(formas), "entrada": str(vrm), "saida": str(saida),
                              "nome": nome, "tipo": tipo, "rigida": nome in duras})
    print(f"  formas: {len(trabalhos)} a copiar")
    codigo = 0
    if trabalhos:
        lista = pecas / "_formas.tmp.json"
        lista.write_text(json.dumps(trabalhos, ensure_ascii=False), encoding="utf-8")
        try:
            codigo = separar.rodar_blender(blender, ["--trabalhos", str(lista)],
                                           SEGUNDOS_POR_PECA * len(trabalhos) + 120, "bl_formas_pecas.py")
        finally:
            lista.unlink(missing_ok=True)
    relatorio(pecas, [nome for nome, _, _ in todas])
    return codigo


def relatorio(pecas: Path, nomes: list[str]) -> None:
    linhas, faltam, com_aviso = [], [], 0
    for nome in nomes:
        arq = pecas / PASTA / f"{nome}.json"
        if not arq.exists():
            faltam.append(nome)
            continue
        d = json.loads(arq.read_text(encoding="utf-8"))
        maior = max(d["movimento_max_mm"].items(), key=lambda x: x[1], default=("nenhuma", 0))
        entra = f" | entra na pele {d['entra_pct']:4.2f}% ({d['entra_em'] or '-'})" if "entra_pct" in d else ""
        linhas.append(f"{nome:<13} {len(d['movimento_max_mm']):>2} formas | maior: {maior[0]} {maior[1]} mm{entra}"
                      f" | {arq.stat().st_size / 1e6:.2f} MB{' | rígida' if d.get('rigida') else ''}")
        linhas += [f"    AVISO {a}" for a in d["avisos"]]
        com_aviso += bool(d["avisos"])
    cabeca = f"Formas copiadas: {len(nomes) - len(faltam)} de {len(nomes)}; com aviso: {com_aviso}"
    if faltam:
        cabeca += f"; faltam: {', '.join(faltam)}"
    if (pecas / PASTA).exists():
        (pecas / PASTA / "relatorio.txt").write_text("\n".join([cabeca, "", *linhas]) + "\n", encoding="utf-8")
    print("  " + cabeca)


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("modo", choices=["criar", "copiar"])
    p.add_argument("--sexo", choices=["f", "m", "ambos"], default="ambos")
    p.add_argument("--refazer", default="", help="criar: NOME,NOME ou 'todas'; copiar: 'todas'")
    p.add_argument("--sem-previa", action="store_true")
    p.add_argument("--so", help="copiar: só estas peças (nomes separados por vírgula)")
    p.add_argument("--personagens", default=str(separar.RAIZ / "personagens"))
    p.add_argument("--blender")
    a = p.parse_args()
    blender = separar.achar_blender(a.blender)
    falhas = 0
    for letra in (["f", "m"] if a.sexo == "ambos" else [a.sexo]):
        pecas = Path(a.personagens) / separar.SEXOS[letra] / "pecas"
        print(f"\n== {separar.SEXOS[letra]}")
        if not (pecas / "corpo_careca.vrm").exists():
            print("  falta corpo_careca.vrm: rode separar.py antes")
            falhas += 1
            continue
        inicio = time.time()
        if a.modo == "criar":
            args = ["criar", "--pecas", str(pecas)]
            if a.refazer:
                args += ["--refazer", a.refazer]
            if a.sem_previa:
                args.append("--sem-previa")
            falhas += separar.rodar_blender(blender, args, 900, "bl_formas.py") != 0
            print(f"  {pecas / 'corpo_formas.blend'}\n  {pecas / 'previas_formas.png'}")
        else:
            falhas += copiar(blender, pecas, set(a.so.split(",")) if a.so else None, a.refazer == "todas") != 0
        print(f"  tempo: {time.time() - inicio:.0f} s")
    return 1 if falhas else 0


if __name__ == "__main__":
    sys.exit(main())
