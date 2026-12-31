"""Onde ficam a boca, o nariz e os olhos de cada feição, para as camadas do rosto (barba, rugas, sardas, maquiagem) caírem no lugar.

Escreve o bloco "rosto" de addons/fabrica_personagens/bases/propria.camadas.json, só com números tirados de medidas.py. Não abre
modelo nenhum. Rodar depois de mudar ou criar uma feição; de novo dá o mesmo arquivo:

    python ferramentas/blender/propria/medir_papel_do_rosto.py

Todo desenho de rosto é feito uma vez, no rosto padrão (a feição 101 da mulher). Cada feição tem a altura e o lado dos mesmos
pontos, na mesma ordem, e nucleo/camadas.gd leva um no outro.
"""
from __future__ import annotations

import json
import re
import subprocess
import sys
from pathlib import Path

AQUI = Path(__file__).resolve().parent
RAIZ = AQUI.parents[2]
DESTINO = RAIZ / "addons/fabrica_personagens/bases/propria.camadas.json"
RAIO = 8.0          # do cilindro em que o rosto é desenrolado (cm)
ATRAS = 1.0         # o eixo dele fica isto atrás do meio da cabeça
MEIO_ANGULO = 1.9   # até onde o papel dá a volta, para cada lado (radianos): passa da costeleta
SEM_LADO = 2.0      # queixo e testa só têm altura: para o lado, o padrão vale em todos
TOPO, ALTURA = 17.0, 20.0       # o papel vai da testa (cm acima do queixo) até o começo do pescoço


def pontos(p: dict) -> list[tuple[float, float]]:
    """(x, z) dos pontos que mudam de lugar entre as feições, de baixo para cima, em cm."""
    o, b, n, s = p["olho"], p["boca"], p["nariz"], p["sobrancelha"]
    queixo = p["aneis"][14][1] + .2         # logo acima da ponta, onde a pele ainda está de frente
    palpebra = o["z"] + o["cima"]
    sobrancelha = max(s["z"] + s["arco"] * .6 + s["sobe"] * .5 + s["grossura"], palpebra + .35) + .3
    return [(0.0, queixo), (b["l"], b["z"]), (n["largo"], n["z"] - .6), (o["x"], o["z"] - o["baixo"]), (o["x"], o["z"]), (o["x"], palpebra),
            (3.2, sobrancelha), (0.0, p["aneis"][4][1] + .6)]


def medir(p: dict) -> dict:
    import numpy as np
    from rosto import Rosto, com_tracos, juntar_expressao
    r = Rosto.__new__(Rosto)        # só a superfície: a malha não é montada
    r.base, r.ref = p, com_tracos(p, None)
    k = p.get("escala", 1.0)
    linhas = []
    for x, z in pontos(p):
        v = r.sobre(r.ref, juntar_expressao(None), [(x, z)])[0][0]
        if not np.isclose(v[2], z, atol=.05):
            raise SystemExit(f"{p['nome']} {p['feicao']}: o ponto da altura {z:.2f} saiu em {v[2]:.2f}")
        linhas.append([round((p["altura_do_queixo"] + k * float(v[2])) / 100, 4), round(float(np.arctan2(v[0], v[1] + ATRAS)) * RAIO, 3) if x else SEM_LADO])
    if any(b[0] - a[0] < .003 for a, b in zip(linhas, linhas[1:])):
        raise SystemExit(f"{p['nome']} {p['feicao']}: pontos fora de ordem: {linhas}")
    return {"eixo": round((p["avanco"] - k * ATRAS) / 100, 4), "linhas": linhas}


def dentro_do_blender() -> None:
    sys.path[:0] = [str(AQUI), str(AQUI.parent)]
    import corpo_infantil
    import medidas
    feicoes = {}
    for sexo in "fm":
        for nome in medidas.FEICOES[sexo]:
            feicoes[f"rosto_{sexo}{nome}"] = medir(medidas.pessoa(sexo, nome))
        feicoes[f"corpo_infantil_{sexo}"] = medir(corpo_infantil.pessoa(sexo))
    base = medidas.pessoa("f")["altura_do_queixo"] / 100
    padrao = [[round((alto - base) * 100, 2), lado] for alto, lado in feicoes["rosto_f101"]["linhas"]]
    bloco = {"raio": RAIO, "meio_angulo": MEIO_ANGULO, "topo": TOPO, "altura": ALTURA, "padrao": padrao}
    texto = '\t"rosto": {\n' + "".join(f'\t\t"{c}": {json.dumps(v)},\n' for c, v in bloco.items()) + '\t\t"feicoes": {\n'
    texto += ",\n".join(f'\t\t\t"{c}": {json.dumps(v)}' for c, v in feicoes.items()) + "\n\t\t}\n\t},\n"
    antes = DESTINO.read_text(encoding="utf-8")
    sem = re.sub(r'\t"rosto": \{\n.*?\n\t\},\n', "", antes, flags=re.S)
    if sem.count('\t"lugares": {') != 1:
        raise SystemExit(f"não achei onde pôr o bloco em {DESTINO}")
    novo = sem.replace('\t"lugares": {', texto + '\t"lugares": {')
    json.loads(novo)
    DESTINO.write_text(novo, encoding="utf-8", newline="\n")
    print("RESULTADO_ROSTO", len(feicoes), "rostos medidos; padrão:", padrao)


def main() -> int:
    sys.path.insert(0, str(AQUI.parent))
    import separar
    p = subprocess.run([str(separar.achar_blender(None)), "-b", "--factory-startup", "--python-exit-code", "3", "--python", __file__, "--", "medir"],
                       stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, encoding="utf-8", errors="replace")
    print("\n".join(l for l in p.stdout.splitlines() if l.startswith("RESULTADO_") or (p.returncode and l.strip())))
    return p.returncode


if __name__ == "__main__":
    if sys.argv[-1] == "medir":
        dentro_do_blender()
    else:
        sys.exit(main())
