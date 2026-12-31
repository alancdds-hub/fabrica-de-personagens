"""A18.0 — Costura as peças feitas por nós (executor).

Lê a lista em pecas_proprias.json, faz cada peça no Blender (moldes em bl_moldes_*.py), calcula a máscara da
pele, renderiza a miniatura e refaz o catalogo.json. As peças ficam em personagens/<sexo>/pecas/<tipo>/, ao
lado das do VRoid. Nada do VRoid é alterado: se já houver uma peça do VRoid com o mesmo nome, ele para.

Uso (na raiz do repositório):
  python ferramentas/blender/costura.py                          # as que faltam
  python ferramentas/blender/costura.py --so vestido_m51         # só esta (refaz)
  python ferramentas/blender/costura.py --refazer
  python ferramentas/blender/costura.py --infantis               # só as de criança ("infantil": true na lista)
  python ferramentas/blender/costura.py --so vestido_m51 --textura C:/tmp   # salva também a textura
Peça de criança é costurada no corpo de criança (infantil.py) e sai com "infantil": true, que é o que a trava do
plugin exige; não ganha formas de adulto, e a miniatura mostra só a roupa.
Depois: ferramentas/godot/registrar_catalogo.gd, senão a peça nova não sai no sorteio.
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

import formas
import infantil
import mascaras
import separar

LISTA = separar.AQUI / "pecas_proprias.json"
# De 51 em diante, para nunca bater com uma peça nova exportada do VRoid.
PADRAO = re.compile(r"^(" + "|".join(separar.TIPOS) + r")_([fm])(5[1-9]|[6-9]\d)$")


def ler_lista() -> list[dict]:
    # "so_propria": peça que só a base própria tem (quem costura é o propria/bl_recostura.py).
    pecas = [p for p in json.loads(LISTA.read_text(encoding="utf-8"))["pecas"] if not p.get("so_propria")]
    for p in pecas:
        m = PADRAO.match(p["nome"])
        if not m:
            sys.exit(f"nome fora do padrão (tipo_sexo + 51 a 99): {p['nome']}")
        p["tipo"], p["sexo"] = m.group(1), m.group(2)
    return pecas


def em_dia(p: dict, pasta: Path) -> bool:
    vrm, dados = pasta / f"{p['nome']}.vrm", pasta / f"{p['nome']}.json"
    molde = separar.AQUI / f"bl_moldes_{p['molde'].split('.')[0]}.py"
    fontes = [molde, separar.AQUI / "bl_molde.py", separar.AQUI / "bl_pintura.py"]
    if not (vrm.exists() and dados.exists()):
        return False
    feito = json.loads(dados.read_text(encoding="utf-8"))
    if p.get("infantil"):
        fontes += [separar.AQUI / "bl_infantil.py"]
    return (feito.get("molde") == p["molde"] and feito.get("opcoes") == p.get("opcoes", {})
            and all(dados.stat().st_mtime >= f.stat().st_mtime for f in fontes))


def main() -> int:
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    a.add_argument("--so", help="nomes separados por vírgula")
    a.add_argument("--refazer", action="store_true")
    a.add_argument("--infantis", action="store_true", help="só as peças de criança")
    a.add_argument("--sem-previa", action="store_true")
    a.add_argument("--textura", help="pasta onde salvar também as texturas em .png, para conferir")
    a.add_argument("--personagens", default=str(separar.RAIZ / "personagens"))
    a.add_argument("--blender")
    a = a.parse_args()
    blender = separar.achar_blender(a.blender)
    so = set(a.so.split(",")) if a.so else None
    lista = ler_lista()
    if so and so - {p["nome"] for p in lista}:
        sys.exit(f"não está em {LISTA.name}: {sorted(so - {p['nome'] for p in lista})}")
    falhas = 0
    for letra in ("m", "f"):
        pasta = Path(a.personagens) / separar.SEXOS[letra]
        saida = pasta / "pecas"
        trabalhos = []
        for p in lista:
            if p["sexo"] != letra or (so and p["nome"] not in so) or (a.infantis and not p.get("infantil")):
                continue
            destino = saida / p["tipo"]
            dados = destino / f"{p['nome']}.json"
            if dados.exists() and json.loads(dados.read_text(encoding="utf-8")).get("origem") != "propria":
                sys.exit(f"{dados} é uma peça do VRoid: escolha outro número")
            if so or a.refazer or not em_dia(p, destino):
                trabalhos.append({**p, "saida": str(destino), "textura": a.textura})
        if not trabalhos:
            continue
        print(f"== {separar.SEXOS[letra]}: {', '.join(t['nome'] for t in trabalhos)}")
        arq = saida / "_costura.tmp.json"
        de_crianca = [t for t in trabalhos if t.get("infantil")]
        if de_crianca and infantil.fazer(blender, saida, letra):
            sys.exit("não consegui fazer o corpo de criança")
        for grupo, corpo in (([t for t in trabalhos if not t.get("infantil")], "corpo_careca.vrm"), (de_crianca, infantil.ARQUIVO)):
            if not grupo:
                continue
            arq.write_text(json.dumps(grupo, ensure_ascii=False), encoding="utf-8")
            falhas += separar.rodar_blender(blender, ["--corpo", str(saida / corpo), "--sexo", letra, "--trabalhos", str(arq)],
                                            240 * len(grupo) + 60, "bl_costura.py")
            arq.unlink(missing_ok=True)
        nomes = {t["nome"] for t in trabalhos}
        falhas += mascaras.fazer(blender, pasta, letra, nomes, refazer=True)
        de_adulto = nomes - {t["nome"] for t in de_crianca}
        if de_adulto and (saida / "corpo_formas.vrm").exists():
            falhas += formas.copiar(blender, saida, de_adulto) != 0
        if not a.sem_previa:
            separar.folha_de_previas(blender, saida, sorted(nomes))
        separar.relatorio(saida, letra)
    return 1 if falhas else 0


if __name__ == "__main__":
    sys.exit(main())
