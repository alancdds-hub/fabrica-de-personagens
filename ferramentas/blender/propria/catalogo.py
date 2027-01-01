"""Fecha a base própria para o plugin, sem Blender: escreve o `catalogo.json` de cada sexo e `_formas/rosto_*.json`.

    python ferramentas/blender/propria/catalogo.py [pasta]          (o gerar.py já chama no fim)

O catálogo sai das fichas das peças (o .json ao lado de cada .vrm); as `treino_*` só conferem formas e ficam de fora. Entram as
peças de número 101 em diante e as costuradas (51 a 99), que trazem na ficha os retângulos de cor e como o cabelo se ajeita. Os traços do
rosto saem dos movimentos gravados em cabeca_formas.vrm, que tem os mesmos pontos de cabeca.vrm, no formato de nucleo/formas.gd,
com o bloco `correcoes`: quanto uma expressão anda a mais quando um traço está ligado (olho grande que pisca, por exemplo).
Cada feição é uma peça de rosto. O tipo de olho é uma peça sem malha: a `forma` dele está em todos os rostos, e a `textura` é a íris.
"""
from __future__ import annotations

import base64
import json
import struct
import sys
import zlib
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[3]
PASTAS = {"f": "feminino", "m": "masculino"}
ROTULOS = {             # rosto, olhos e cabelo trazem o nome na ficha (medidas.FEICOES, medidas.OLHOS e as LISTA dos penteados)
    "cima_f101": "Blusa, corpete e saia de vila", "baixo_f101": "Calça justa", "calcado_f101": "Bota de cano com dobra",
    "cima_m101": "Camisa e gibão de vila", "baixo_m101": "Calça de vila", "calcado_m101": "Bota de cano com dobra",
    "calcado_f102": "Sapato de fivela com meia", "calcado_m102": "Sapato de fivela com meia",
    "faixa_f101": "Faixa de pano na cintura", "faixa_m101": "Faixa de pano na cintura",
    "calcado_f103": "Bota baixa", "calcado_m103": "Bota baixa", "calcado_f104": "Bota de aço", "calcado_m104": "Bota de aço",
    "calcado_f105": "Sapato fino com meia clara", "calcado_m105": "Sapato fino com meia clara",
    "maos_f101": "Luvas de couro", "maos_m101": "Luvas de couro", "maos_f102": "Manoplas de aço", "maos_m102": "Manoplas de aço",
}
# Pedaço costurado da peça -> (alvo de cor da base, a cor de pintura_roupa.CORES que vira a pedida). O que não está aqui fica como foi
# pintado. Pedaço de tom mais claro ou mais escuro que essa cor (a dobra da bota, a beira da cava) continua mais claro ou mais escuro.
ZONAS = {
    "cima_f101": {"blusa": ("blusa", "blusa"), "manga": ("blusa", "manga"), "gola": ("blusa", "gola"), "corpete": ("couro", "corpete"), "saia": ("roupa", "saia")},
    "baixo_f101": {"quadril": ("calca", "calca"), "perna_e": ("calca", "calca"), "perna_d": ("calca", "calca")},
    "calcado_f101": {"cano": ("couro", "cano"), "dobra": ("couro", "cano")},
    "cima_m101": {"camisa": ("blusa", "camisa"), "manga": ("blusa", "manga"), "gola": ("blusa", "gola"), "punho": ("blusa", "punho"),
                  "gibao": ("roupa", "gibao"), "saia": ("roupa", "saia"), "cava": ("roupa", "gibao"), "cinto": ("couro", "cinto")},
    "baixo_m101": {"quadril": ("calca", "calca"), "perna_e": ("calca", "calca"), "perna_d": ("calca", "calca")},
    "calcado_m101": {"cano": ("couro", "cano"), "dobra": ("couro", "cano")},
    "calcado_f102": {"sapato": ("couro", "sapato")},
    "calcado_m102": {"sapato": ("couro", "sapato")},
    "calcado_f103": {"cano": ("couro", "cano"), "dobra": ("couro", "cano")},
    "calcado_m103": {"cano": ("couro", "cano"), "dobra": ("couro", "cano")},
    # a cor da calça: a da roupa sumiria em cima dela
    "faixa_f101": {"faixa": ("calca", "faixa"), "no": ("calca", "faixa"), "ponta": ("calca", "faixa")},
    "faixa_m101": {"faixa": ("calca", "faixa"), "no": ("calca", "faixa"), "ponta": ("calca", "faixa")},
}
FOLGA_DA_ZONA = .009            # o pano sangra um pouco para fora do retângulo; a zona vai junto


def ler_vrm(caminho: Path):
    cru = caminho.read_bytes()
    n = struct.unpack("<I", cru[12:16])[0]
    return json.loads(cru[20:20 + n]), cru[20 + n + 8:]


def pontos(j, binario, qual) -> list[tuple[float, float, float]]:
    """Um acessor VEC3 de float, inteiro ou esparso."""
    a = j["accessors"][qual]
    n = a["count"]
    saida = [(0.0, 0.0, 0.0)] * n

    def ler(vista, formato, quantos, desloca=0):
        bv = j["bufferViews"][vista]
        ini = bv.get("byteOffset", 0) + desloca
        return struct.unpack_from(f"<{quantos}{formato}", binario, ini)

    if "bufferView" in a:
        f = ler(a["bufferView"], "f", n * 3, a.get("byteOffset", 0))
        saida = [f[i:i + 3] for i in range(0, n * 3, 3)]
    if "sparse" in a:
        s = a["sparse"]
        tipo = {5121: "B", 5123: "H", 5125: "I"}[s["indices"]["componentType"]]
        quais = ler(s["indices"]["bufferView"], tipo, s["count"], s["indices"].get("byteOffset", 0))
        f = ler(s["values"]["bufferView"], "f", s["count"] * 3, s["values"].get("byteOffset", 0))
        saida = list(saida)
        for k, i in enumerate(quais):
            saida[i] = f[k * 3:k * 3 + 3]
    return saida


def empacotar(d) -> list:
    """Como em bl_corpo._empacotar: quais pontos andam, quanto (metros) e a normal, que aqui não muda."""
    quais = [i for i, p in enumerate(d) if max(map(abs, p)) >= 2e-5]
    cru = struct.pack(f"<{len(quais)}i", *quais)
    cru += struct.pack(f"<{len(quais) * 3}f", *(round(c * 2 ** 17) / 2 ** 17 for i in quais for c in d[i]))
    cru += bytes(len(quais) * 12)
    return [len(quais), base64.b64encode(zlib.compress(cru, 9)).decode("ascii")]


def formas_do_rosto(pasta: Path, nome: str, arquivo: str):
    j, binario = ler_vrm(pasta / f"{arquivo}_formas.vrm")
    liso, _ = ler_vrm(pasta / f"{arquivo}.vrm")
    malha = j["meshes"][0]
    nomes = malha["extras"]["targetNames"]
    contagem = [(q["material"], liso["accessors"][q["attributes"]["POSITION"]]["count"]) for q in liso["meshes"][0]["primitives"]]
    superficies, correcoes = {}, {}
    for q, igual in zip(malha["primitives"], contagem):
        n = j["accessors"][q["attributes"]["POSITION"]]["count"]
        if (q["material"], n) != igual:
            raise SystemExit(f"{pasta.name}: {arquivo}.vrm e {arquivo}_formas.vrm têm pontos diferentes")
        chave = f"{j['materials'][q['material']]['name']}|{n}"
        superficies[chave], correcoes[chave] = {}, {}
        for alvo, forma in zip(q["targets"], nomes):
            if not forma.startswith(("rosto_", "olhos_")) and "@" not in forma:
                continue
            pacote = empacotar(pontos(j, binario, alvo["POSITION"]))
            if not pacote[0]:
                continue
            if "@" in forma:
                expressao, traco = forma.split("@")
                correcoes[chave].setdefault(expressao, {})[traco] = pacote
            else:
                superficies[chave][forma] = pacote
    gravar(pasta / "_formas" / f"{nome}.json", dict(versao=1, nome=nome, superficies=superficies, correcoes=correcoes), True)


def gravar(caminho: Path, dados, curto=False):
    caminho.parent.mkdir(parents=True, exist_ok=True)
    texto = json.dumps(dados, ensure_ascii=False, separators=(",", ":") if curto else None, indent=None if curto else 1)
    caminho.write_text(texto, encoding="utf-8", newline="\n")


def medidas(caminho: Path) -> tuple[dict, int]:
    """O que o registro de versões guarda: pontos e materiais por malha, e quantas molas."""
    j, _ = ler_vrm(caminho)
    malhas = {}
    for m in j["meshes"]:
        malhas[m["name"]] = dict(
            vertices=sum(j["accessors"][q["attributes"]["POSITION"]]["count"] for q in m["primitives"]),
            faces=sum(j["accessors"][q["indices"]]["count"] // 3 for q in m["primitives"]),
            materiais=[j["materials"][q["material"]]["name"] for q in m["primitives"]])
    molas = j.get("extensions", {}).get("VRMC_springBone", {}).get("springs", [])
    return malhas, len(molas)


def pele_coberta(pasta: Path, nome: str) -> float:
    m = pasta / "_mascaras" / f"{nome}.json"
    if not m.exists():
        return 0.0
    cru = base64.b64decode(json.loads(m.read_text(encoding="utf-8"))["tapado"])
    v = struct.unpack(f"<{len(cru) // 8}q", cru)
    return round(100 * sum(x == -1 for x in v) / len(v), 1)        # coberto de todos os lados (os 64 bits)


def zonas(ficha: dict) -> list[dict]:
    """Pedaços da textura que recebem cor, com o retângulo contado de cima para baixo, como o Godot lê."""
    if "zonas" in ficha:                    # roupa costurada: bl_recostura.py já sabe onde pintou cada pano
        return juntar(ficha["zonas"])
    saida = []
    for r in ficha.get("retangulos", []):
        alvo = ZONAS.get(ficha["nome"], {}).get(r["nome"])
        if not alvo:
            continue
        u0, v0, u1, v1 = r["uv"]
        f = FOLGA_DA_ZONA
        saida.append(dict(alvo=alvo[0], de=ficha["cores"][alvo[1]], uv=[round(x, 4) for x in (u0 - f, 1 - v1 - f, u1 + f, 1 - v0 + f)]))
    return juntar(saida)


def juntar(lista):
    """Dois retângulos lado a lado, da mesma cor, viram um: o shader confere menos."""
    mudou = True
    while mudou:
        mudou = False
        for a in lista:
            for b in lista:
                if a is b or a["alvo"] != b["alvo"] or a["de"] != b["de"]:
                    continue
                (x0, y0, x1, y1), (p0, q0, p1, q1) = a["uv"], b["uv"]
                if y0 == q0 and y1 == q1 and 0 <= p0 - x1 < .03 or y0 == q0 and y1 == q1 and x0 < p0 <= x1:
                    a["uv"] = [x0, y0, p1, y1]
                elif x0 == p0 and x1 == p1 and (0 <= q0 - y1 < .03 or y0 < q0 <= y1):
                    a["uv"] = [x0, y0, x1, q1]
                else:
                    continue
                lista.remove(b)
                mudou = True
                break
            if mudou:
                break
    return lista


def catalogo(pasta: Path, sexo: str):
    rosto = f"rosto_{sexo}101"
    itens = []
    crianca = ["corpo_infantil"] if (pasta / "corpo_infantil.vrm").exists() else []
    ordem = ["corpo", "cabeca", *crianca, *sorted(p.stem for p in pasta.glob("*_[fm]1[0-9][0-9].vrm")), *sorted(p.stem for p in pasta.glob("*_[fm][5-9][0-9].vrm"))]
    for arquivo in ordem:
        ficha = json.loads((pasta / f"{arquivo}.json").read_text(encoding="utf-8"))
        nome = rosto if arquivo == "cabeca" else arquivo
        tipo = {"corpo": "corpo", "corpo_infantil": "corpo", "cabeca": "rosto"}.get(arquivo, ficha.get("encaixe", arquivo.split("_")[0]))
        if tipo == "rosto":
            formas_do_rosto(pasta, nome, arquivo)
        malhas, molas = medidas(pasta / f"{arquivo}.vrm")
        item = dict(versao=1, nome=nome, tipo=tipo, sexo=sexo, origem="propria", procedencia=ficha["procedencia"], feito_por=ficha["feito_por"],
                    malhas=malhas, molas=molas, salto_mm=0.0, pele_coberta_pct=pele_coberta(pasta, arquivo), avisos=[])
        if ficha.get("rotulo") or nome in ROTULOS:
            item["rotulo"] = ficha.get("rotulo") or ROTULOS[nome]
        # O quanto a feição alarga o rosto; como o cabelo se ajeita sob a peça; e, na roupa de criança, o corpo em que foi feita.
        for campo in ("largura", "cabelo", "infantil", "base"):
            if ficha.get(campo):
                item[campo] = ficha[campo]
        if arquivo != nome:
            item["arquivo"] = f"{arquivo}.vrm"
        z = zonas(ficha)
        if z:
            item["zonas"] = z
        itens.append(item)
        if not (pasta / "_formas" / f"{nome}.json").exists():      # cabelo que nenhuma forma do corpo empurra
            gravar(pasta / "_formas" / f"{nome}.json", dict(versao=1, nome=nome, superficies={}), True)
    for caminho in sorted(pasta.glob("olhos_[fm]1[0-9][0-9].json")):
        ficha = json.loads(caminho.read_text(encoding="utf-8"))
        itens.append(dict(versao=1, nome=ficha["nome"], tipo="olhos", sexo=sexo, origem="propria", procedencia=ficha["procedencia"],
                          feito_por=ficha["feito_por"], malhas={}, molas=0, salto_mm=0.0, pele_coberta_pct=0.0, avisos=[], rotulo=ficha["rotulo"],
                          forma=ficha["forma"], textura=ficha["textura"], material=ficha["material"]))
    gravar(pasta / "catalogo.json", dict(sexo=sexo, pecas=itens))
    print("RESULTADO_CATALOGO", sexo, len(itens), "peças;", "zonas de cor:", {i["nome"]: len(i["zonas"]) for i in itens if "zonas" in i})


def tudo(saida: Path, sexos=("f", "m")):
    for sexo in sexos:
        catalogo(saida / PASTAS[sexo], sexo)


if __name__ == "__main__":
    tudo(Path(sys.argv[1]) if len(sys.argv) > 1 else RAIZ / "personagens" / "propria")
