"""F2.1 — Separação automática das peças do VRoid (executor).

Para cada .vrm de peça em personagens/<sexo>/cabelos e personagens/<sexo>/roupas,
tira o corpo, o rosto e o que não é da peça, e salva a peça sozinha, no mesmo
esqueleto do corpo base, em:

  personagens/<sexo>/pecas/corpo_careca.vrm      <- corpo base sem cabelo e sem roupa
  personagens/<sexo>/pecas/<tipo>/<nome>.vrm     <- uma peça por arquivo (VRM 1.0)
  personagens/<sexo>/pecas/<tipo>/<nome>.json    <- o que tem dentro + avisos
  personagens/<sexo>/pecas/_mascaras/<nome>.json <- a pele que a roupa tapa (ver mascaras.py)
  personagens/<sexo>/pecas/catalogo.json         <- todas as peças juntas
  personagens/<sexo>/pecas/relatorio.txt         <- resumo para ler
  personagens/<sexo>/pecas/previas_pecas.png     <- corpo careca + cada peça, para conferir

Uso (na raiz do repositório):
  python ferramentas/blender/separar.py                 # tudo, os dois sexos
  python ferramentas/blender/separar.py --teste         # só 1 peça de cada tipo
  python ferramentas/blender/separar.py --sexo f --so cima_f01,cabelo_f04
  python ferramentas/blender/separar.py --refazer       # refaz mesmo o que já saiu

Retoma de onde parou: peça já separada (e mais nova que o .vrm de origem) é pulada.
Precisa do Blender 4.5 com o add-on VRM (ver instalar_blender.ps1).
"""
from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

AQUI = Path(__file__).resolve().parent
RAIZ = AQUI.parent.parent
TIPOS = ("cabelo", "cima", "baixo", "vestido", "calcado", "conjunto", "cabeca", "ombros", "sobre")
PADRAO = re.compile(r"^(cabelo|cima|baixo|vestido|calcado|conjunto)_([fm])(\d{2})\.vrm$")
SEXOS = {"f": "female", "m": "male"}
BASES = {"f": ["Female Model.vrm", "corpo.vrm"], "m": ["Male Model.vrm", "corpo.vrm"]}
SEGUNDOS_POR_PECA = 180


def achar_blender(dado: str | None) -> Path:
    candidatos = []
    if dado:
        candidatos.append(Path(dado))
    if os.environ.get("FABRICA_BLENDER"):
        candidatos.append(Path(os.environ["FABRICA_BLENDER"]))
    local = Path(os.environ.get("LOCALAPPDATA", "")) / "Programs" / "Blender"
    candidatos += sorted(local.glob("blender-*/blender.exe"), reverse=True)
    candidatos += sorted(Path("C:/Program Files/Blender Foundation").glob("Blender */blender.exe"), reverse=True)
    if shutil.which("blender"):
        candidatos.append(Path(shutil.which("blender")))
    for c in candidatos:
        if c.exists():
            return c
    sys.exit("Blender não encontrado. Rode ferramentas/blender/instalar_blender.ps1 "
             "ou passe --blender C:/caminho/blender.exe")


def rodar_blender(blender: Path, args: list[str], timeout: int, script: str = "bl_separar.py") -> int:
    # Sem --factory-startup: ele desligaria o add-on VRM.
    cmd = [str(blender), "-b", "--python", str(AQUI / script), "--", *args]
    proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                            text=True, encoding="utf-8", errors="replace")
    inicio = time.time()
    try:
        assert proc.stdout is not None
        for linha in proc.stdout:
            if linha.startswith(("RESULTADO_", "PREVIA_ERRO", "FORMA ", "Traceback", "RuntimeError", "Error")):
                print("   ", linha.rstrip(), flush=True)
            if time.time() - inicio > timeout:
                proc.kill()
                print("    tempo esgotado, Blender fechado", flush=True)
                return 124
        return proc.wait()
    except KeyboardInterrupt:
        proc.kill()
        raise


def ja_feito(origem: Path, saida_dir: Path, nome: str) -> bool:
    j = saida_dir / f"{nome}.json"
    v = saida_dir / f"{nome}.vrm"
    return j.exists() and v.exists() and j.stat().st_mtime >= origem.stat().st_mtime


def listar_pecas(pasta_sexo: Path, letra: str) -> list[tuple[str, str, Path]]:
    pecas = []
    for sub in ("cabelos", "roupas"):
        for arq in sorted((pasta_sexo / sub).glob("*.vrm")):
            m = PADRAO.match(arq.name)
            if m and m.group(2) == letra:
                pecas.append((arq.stem, m.group(1), arq))
    return pecas


def listar_proprias(pecas_dir: Path) -> list[dict]:
    """As peças feitas por nós (costura.py) que já estão prontas: os dados do .json de cada uma."""
    achadas = []
    for tipo in TIPOS:
        for j in sorted((pecas_dir / tipo).glob("*.json")):
            dados = json.loads(j.read_text(encoding="utf-8"))
            if dados.get("origem") == "propria" and j.with_suffix(".vrm").exists():
                achadas.append(dados)
    return achadas


def folha_de_previas(blender: Path, saida: Path, so: list[str] | None = None) -> None:
    """Miniaturas em _previas/ e a folha com todas. Com `so`, só as miniaturas destas peças."""
    feitas = [j.with_suffix(".vrm") for tipo in TIPOS for j in sorted((saida / tipo).glob("*.json"))
              if j.with_suffix(".vrm").exists() and (so is None or j.stem in so)]
    folha = saida / ("previas_pecas.png" if so is None else "previas_proprias.png")
    infantis = {d["nome"] for d in listar_proprias(saida) if d.get("infantil")}
    print(f"  folha de prévias ({len(feitas)} peças)")
    de_adulto = [v for v in feitas if v.stem not in infantis]
    if de_adulto:
        rodar_blender(blender, ["--corpo", str(saida / "corpo_careca.vrm"), "--folha", str(folha), "--pecas",
                                *map(str, de_adulto)], 30 * len(de_adulto) + 120, "bl_previa.py")
    de_crianca = [v for v in feitas if v.stem in infantis]
    if de_crianca:  # só a roupa, sem corpo nenhum
        rodar_blender(blender, ["--corpo", str(saida / "corpo_infantil.vrm"), "--so-roupa", "--folha", str(saida / "previas_infantis.png"),
                                "--pecas", *map(str, de_crianca)], 30 * len(de_crianca) + 120, "bl_previa.py")


def relatorio(pecas_dir: Path, letra: str) -> tuple[int, int, int]:
    itens = []
    for j in sorted(pecas_dir.rglob("*.json")):
        # Pastas e arquivos com "_" (como _mascaras/) não são peças.
        if j.name == "catalogo.json" or any(x.startswith("_") for x in j.relative_to(pecas_dir).parts):
            continue
        itens.append(json.loads(j.read_text(encoding="utf-8")))
    erros = sorted(pecas_dir.rglob("*.erro.txt"))
    (pecas_dir / "catalogo.json").write_text(
        json.dumps({"sexo": letra, "pecas": itens}, ensure_ascii=False, indent=1), encoding="utf-8")
    linhas = [f"Separação F2.1 — {SEXOS[letra]} — {time.strftime('%Y-%m-%d %H:%M')}", ""]
    com_aviso = 0
    for t in ("corpo",) + TIPOS:
        grupo = [i for i in itens if i["tipo"] == t]
        if not grupo:
            continue
        linhas.append(f"[{t}] {len(grupo)}")
        for i in grupo:
            faces = sum(m["faces"] for m in i["malhas"].values())
            extra = ""
            if t != "corpo":
                extra = f" | cobre {i['pele_coberta_pct']:4.1f}% da pele | molas {i['molas']}"
                if i.get("salto_mm"):
                    extra += f" | salto {i['salto_mm']} mm"
            conf = i.get("conferencia", "?")
            linhas.append(f"  {i['nome']:<14} {faces:>6} faces{extra} | conferência: "
                          f"{conf if conf == 'ok' else '; '.join(conf)}")
            for a in i["avisos"]:
                linhas.append(f"      AVISO: {a}")
            for n in i.get("notas", []):
                linhas.append(f"      nota: {n}")
            if i["avisos"] or conf != "ok":
                com_aviso += 1
        linhas.append("")
    if erros:
        linhas.append(f"ERROS ({len(erros)}): veja os arquivos .erro.txt")
        for e in erros:
            linhas.append(f"  {e.relative_to(pecas_dir)}")
    (pecas_dir / "relatorio.txt").write_text("\n".join(linhas) + "\n", encoding="utf-8")
    return len(itens), com_aviso, len(erros)


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--sexo", choices=["f", "m", "ambos"], default="ambos")
    p.add_argument("--so", help="nomes separados por vírgula (ex.: cima_f01,cabelo_f04)")
    p.add_argument("--teste", action="store_true", help="só a primeira peça de cada tipo")
    p.add_argument("--refazer", action="store_true", help="refaz o que já foi separado")
    p.add_argument("--sem-previa", action="store_true", help="não renderiza a folha de prévias")
    p.add_argument("--personagens", default=str(RAIZ / "personagens"))
    p.add_argument("--blender")
    a = p.parse_args()

    # Aqui dentro porque estes também importam este arquivo.
    import formas
    import mascaras

    blender = achar_blender(a.blender)
    print(f"Blender: {blender}")
    so = set(a.so.split(",")) if a.so else None
    total_falhas = 0
    for letra in (["f", "m"] if a.sexo == "ambos" else [a.sexo]):
        pasta = Path(a.personagens) / SEXOS[letra]
        base = next((pasta / b for b in BASES[letra] if (pasta / b).exists()), None)
        if base is None:
            print(f"[{letra}] corpo base não encontrado em {pasta} ({BASES[letra]})")
            total_falhas += 1
            continue
        saida = pasta / "pecas"
        print(f"\n== {SEXOS[letra]} | base: {base.name}")

        if a.refazer or not ja_feito(base, saida, "corpo_careca"):
            print("  corpo_careca")
            rodar_blender(blender, ["--base", str(base), "--sexo", letra, "--saida", str(saida),
                                    "--corpo-base"], SEGUNDOS_POR_PECA)

        pecas = listar_pecas(pasta, letra)
        if so:
            pecas = [x for x in pecas if x[0] in so]
        if a.teste:
            vistos: set[str] = set()
            pecas = [x for x in pecas if not (x[1] in vistos or vistos.add(x[1]))]
        pendentes = [x for x in pecas if a.refazer or not ja_feito(x[2], saida / x[1], x[0])]
        print(f"  {len(pecas)} peças, {len(pecas) - len(pendentes)} já separadas, "
              f"{len(pendentes)} a fazer")
        if pendentes:
            trabalhos = [{"entrada": str(arq), "saida": str(saida / tipo), "nome": nome, "tipo": tipo}
                         for nome, tipo, arq in pendentes]
            lista = saida / "_trabalhos.json"
            saida.mkdir(parents=True, exist_ok=True)
            lista.write_text(json.dumps(trabalhos, ensure_ascii=False), encoding="utf-8")
            inicio = time.time()
            rodar_blender(blender, ["--base", str(base), "--sexo", letra, "--trabalhos", str(lista)],
                          SEGUNDOS_POR_PECA * len(trabalhos) + 120)
            lista.unlink(missing_ok=True)
            print(f"  tempo: {time.time() - inicio:.0f} s")
        if mascaras.fazer(blender, pasta, letra, so):
            total_falhas += 1
        if (saida / "corpo_formas.vrm").exists() and formas.copiar(blender, saida, so):
            total_falhas += 1
        if not a.sem_previa and (pendentes or not (saida / "previas_pecas.png").exists()):
            folha_de_previas(blender, saida)
        n, avisos, erros = relatorio(saida, letra)
        total_falhas += erros
        print(f"  {n} arquivos no catálogo, {avisos} com aviso, {erros} com erro")
        print(f"  relatório: {saida / 'relatorio.txt'}")
    return 1 if total_falhas else 0


if __name__ == "__main__":
    sys.exit(main())
