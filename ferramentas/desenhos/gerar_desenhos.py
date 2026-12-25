"""Desenha as camadas e marcas do plugin (tatuagem, bordado, cicatriz, sujeira...) e escreve
addons/fabrica_personagens/desenhos/basicos.desenhos.json. Arte própria, toda por conta (sem imagem de fora, sem rede).

    python ferramentas/desenhos/gerar_desenhos.py

Rodar de novo dá o mesmo arquivo, byte a byte (semente fixa por desenho). Medidas em centímetros, com 0,0 no meio do desenho;
"cor_1" e "cor_2" viram a cor da camada. Rosto (rugas, barba, sardas...) fica para a parte 2 da A20.
"""
import json
import math
import random
from pathlib import Path

DESTINO = Path(__file__).resolve().parents[2] / "addons/fabrica_personagens/desenhos/basicos.desenhos.json"


def n(v):
    return f"{v:.2f}".rstrip("0").rstrip(".").replace("-0", "0") if abs(v) < 0.005 else f"{v:.2f}".rstrip("0").rstrip(".")


def linha(d, largura, cor="cor_1", extra=""):
    return f'<path d="{d}" fill="none" stroke="{cor}" stroke-width="{n(largura)}" stroke-linecap="round" stroke-linejoin="round"{extra}/>'


def cheio(d, cor="cor_1", extra=""):
    return f'<path d="{d}" fill="{cor}"{extra}/>'


def bola(x, y, r, cor="cor_1", extra=""):
    return f'<circle cx="{n(x)}" cy="{n(y)}" r="{n(r)}" fill="{cor}"{extra}/>'


def opaco(v):
    return f' opacity="{n(v)}"'


def folha(x, y, tamanho, graus, cor="cor_1", gorda=0.32):
    """Uma folha que sai de x,y para a direção dada."""
    a = math.radians(graus)
    dx, dy = math.cos(a) * tamanho, math.sin(a) * tamanho
    px, py = -dy * gorda, dx * gorda
    return cheio(f"M{n(x)} {n(y)} Q{n(x + dx * .45 + px)} {n(y + dy * .45 + py)} {n(x + dx)} {n(y + dy)} "
                 f"Q{n(x + dx * .45 - px)} {n(y + dy * .45 - py)} {n(x)} {n(y)} Z", cor)


def estrela(x, y, r, pontas=5, dentro=0.42, cor="cor_1", giro=-90.0):
    p = []
    for i in range(pontas * 2):
        a = math.radians(giro + 180.0 * i / pontas)
        k = r if i % 2 == 0 else r * dentro
        p.append(f"{n(x + math.cos(a) * k)} {n(y + math.sin(a) * k)}")
    return cheio("M" + " L".join(p) + " Z", cor)


def flor(x, y, r, petalas=5, cor="cor_1", miolo="cor_2", giro=-90.0):
    s = ""
    for i in range(petalas):
        a = math.radians(giro + 360.0 * i / petalas)
        s += bola(x + math.cos(a) * r * .55, y + math.sin(a) * r * .55, r * .42, cor)
    return s + bola(x, y, r * .3, miolo)


def mancha(rng, x, y, r, cor="cor_1", forca=1.0, achatada=1.0):
    """Uma mancha de contorno irregular, sem ponta."""
    quantos = 9
    pontos = []
    for i in range(quantos):
        a = math.tau * i / quantos
        k = r * rng.uniform(.72, 1.18)
        pontos.append((x + math.cos(a) * k, y + math.sin(a) * k * achatada))
    d = ""
    for i in range(quantos):
        a, b = pontos[i], pontos[(i + 1) % quantos]
        meio = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
        if i == 0:
            z = pontos[-1]
            d = f"M{n((z[0] + a[0]) / 2)} {n((z[1] + a[1]) / 2)}"
        d += f" Q{n(a[0])} {n(a[1])} {n(meio[0])} {n(meio[1])}"
    return cheio(d + " Z", cor, opaco(forca))


def suja(rng, x, y, r, forca, achatada=1.0, cor="cor_1"):
    """Mancha de beira macia: camadas cada vez menores, uma sobre a outra."""
    return "".join(mancha(rng, x + rng.uniform(-.08, .08) * r, y, r * k, cor, forca, achatada) for k in (1.0, .86, .7, .52))


# --- Tatuagens: tinta escura de um tom só, traço de mão ---

TINTA = ["#2f3a48", "#141a22"]
TATUAGENS = []


def tatuagem(id, nome, tela, svg, lugares, **mais):
    TATUAGENS.append({"id": id, "nome": nome, "tipo": "tatuagem", "sobre": "pele", "tela": tela, "cor_1": TINTA, "cor_2": TINTA,
                      "lugares": lugares, "svg": svg, **mais})


BRACOS = ["antebraco_e", "antebraco_d", "braco_e", "braco_d"]


def fazer_tatuagens():
    s = cheio("M1.1 -2.5 A2.7 2.7 0 1 0 1.1 2.5 A2.1 2.1 0 1 1 1.1 -2.5 Z")
    s += estrela(1.3, -.2, .8) + estrela(2.3, -1.9, .4) + estrela(2.2, 1.7, .4)
    tatuagem("tatuagem_lua", "Lua e estrelas", [-3, -3, 6, 6], s, ["pescoco"] + BRACOS)

    s = linha("M.3 4.6 C-.9 2.6 .9 .6 0 -1.6 C-.3 -2.7 .1 -3.6 .5 -4.5", .28)
    for i in range(7):
        y = 3.9 - i * 1.12
        x = .1 + math.sin(y * 1.2) * .25
        s += folha(x, y, 1.75 - i * .12, -52 if i % 2 == 0 else -128)
    tatuagem("tatuagem_ramo", "Ramo de folhas", [-2.2, -5, 4.4, 10], s, BRACOS + ["pescoco"])

    s = ""
    for y, k in ((-1.3, 1.0), (0, 1.0), (1.3, 1.0)):
        d = f"M-3.4 {n(y)}"
        for i in range(4):
            x = -3.4 + i * 1.7
            d += f" Q{n(x + .42)} {n(y - .8 * k)} {n(x + .85)} {n(y)} T{n(x + 1.7)} {n(y)}"
        s += linha(d, .32)
    tatuagem("tatuagem_ondas", "Ondas", [-3.6, -2, 7.2, 4], s, BRACOS)

    s = bola(0, 0, 1.15) + f'<circle cx="0" cy="0" r="1.7" fill="none" stroke="cor_1" stroke-width=".22"/>'
    for i in range(12):
        a = math.radians(i * 30)
        longe = 3.3 if i % 2 == 0 else 2.6
        c, d = math.cos(a), math.sin(a)
        s += cheio(f"M{n(c * 2 - d * .34)} {n(d * 2 + c * .34)} L{n(c * longe)} {n(d * longe)} L{n(c * 2 + d * .34)} {n(d * 2 - c * .34)} Z")
    tatuagem("tatuagem_sol", "Sol", [-3.4, -3.4, 6.8, 6.8], s, ["ombro_e", "ombro_d", "costas", "peito_e", "peito_d"])

    # Marcas de clã: traços retos, inventados (não são de alfabeto nenhum).
    sinais = ("M-.6 -.9 V.9 M-.6 -.9 L.6 -.2 M-.6 .1 L.6 .8", "M0 -.9 V.9 M-.7 -.4 L0 .3 L.7 -.4", "M-.6 -.9 L.6 .9 M.6 -.9 L-.6 .9 M-.6 0 H.6",
              "M-.6 .9 V-.9 L.6 .1 V-.9", "M0 .9 V-.9 M0 -.9 L.7 -.2 M0 -.1 L.7 .6")
    s = "".join(f'<g transform="translate(0,{n(-4.4 + i * 2.2)})">{linha(d, .3)}</g>' for i, d in enumerate(sinais))
    tatuagem("tatuagem_sinais", "Sinais do clã", [-1, -5.6, 2, 11.2], s, BRACOS, espelha=False)

    # Bracelete: dá a volta no braço inteiro (26,4 cm = a volta de um braço de raio 4,2).
    s = ""
    volta, dentes = 26.4, 12
    s += linha(f"M{n(-volta / 2 - 1)} -1.25 H{n(volta / 2 + 1)}", .3) + linha(f"M{n(-volta / 2 - 1)} 1.25 H{n(volta / 2 + 1)}", .3)
    p = volta / dentes
    for i in range(dentes + 1):
        x = -volta / 2 + i * p
        s += cheio(f"M{n(x)} -.75 L{n(x + p * .36)} 0 L{n(x)} .75 L{n(x - p * .36)} 0 Z") + bola(x + p / 2, 0, .22)
    tatuagem("tatuagem_bracelete", "Bracelete", [-13.2, -1.5, 26.4, 3], s, ["braco_e", "braco_d"])

    s = linha("M0 3.6 C-.1 1.4 .1 -.8 0 -3.4", .22)
    for i in range(9):
        y = 2.0 - i * .6
        a = 1.5 * math.sin(math.pi * (i + 1.2) / 10.4)
        s += linha(f"M0 {n(y)} Q{n(-a * .6)} {n(y - .3)} {n(-a)} {n(y - 1.05)} M0 {n(y)} Q{n(a * .6)} {n(y - .3)} {n(a)} {n(y - 1.05)}", .24)
    tatuagem("tatuagem_pena", "Pena", [-1.8, -4.6, 3.6, 8.6], s, BRACOS + ["pescoco"])


# --- Bordados: linha de cor clara sobre pano escuro e o contrário ---

LINHA = ["#7a3b2e", "#e3c98b"]
LINHA_2 = ["#c08a3e", "#f3ead2"]
BORDADOS = []


def bordado(id, nome, tela, svg, lugares, tipo="bordado", **mais):
    BORDADOS.append({"id": id, "nome": nome, "tipo": tipo, "sobre": "roupa", "tela": tela, "cor_1": LINHA, "cor_2": LINHA_2,
                     "lugares": lugares, "svg": svg, **mais})


def fazer_bordados():
    s = linha("M-3 .4 Q-1.5 -1 0 .4 T3 .4", .22)
    s += flor(0, -.4, 1.15) + folha(-1.6, -.2, 1.1, 60) + folha(1.6, .9, 1.1, -60)
    bordado("bordado_flores", "Barrado de flores", [-3, -1.6, 6, 3.2], s, ["barra"], passo=6, folga=3)

    s = linha("M-2 0 H2", .2) + folha(-1.6, 0, 1.5, -48) + folha(-1.6, 0, 1.5, 48) + folha(.4, 0, 1.5, -48) + folha(.4, 0, 1.5, 48)
    bordado("bordado_folhas", "Barrado de folhas", [-2, -1.2, 4, 2.4], s, ["barra", "punhos"], passo=4, folga=2.4)

    s = linha("M-1.5 1 H-1 V-.9 H.9 V.5 H-.2 V-.1 M-1 1 H1.5", .26)
    s += linha("M-1.5 -1.5 H1.5 M-1.5 1.6 H1.5", .2, "cor_2")
    bordado("bordado_grega", "Barrado de voltas", [-1.5, -1.8, 3, 3.6], s, ["barra", "punhos"], passo=3, folga=2.8, espelha=False)

    s = cheio("M0 -1 L.8 0 L0 1 L-.8 0 Z") + bola(-1.25, 0, .24, "cor_2") + bola(1.25, 0, .24, "cor_2") + linha("M-1.25 -1.4 H1.25 M-1.25 1.4 H1.25", .18, "cor_2")
    bordado("bordado_losangos", "Losangos", [-1.25, -1.6, 2.5, 3.2], s, ["punhos", "barra", "frente"], passo=2.5, folga=2.4)

    s = linha("M-.2 3.4 C.2 1.8 -.6 .8 0 -.4 M0 1.6 C.8 1.2 1.2 .6 1.4 -.4", .24, "cor_2")
    s += folha(0, 2.4, 1.6, 200, "cor_2") + folha(0, 1.9, 1.5, -20, "cor_2") + flor(0, -1.6, 1.7) + flor(1.7, -.9, .85)
    bordado("bordado_ramalhete", "Ramalhete no peito", [-2.6, -3.4, 5.2, 7], s, ["peito_e", "peito_d"])

    s = estrela(0, 0, 2.2, 8, .5) + estrela(0, 0, 1.1, 8, .5, "cor_2", -67.5)
    s += "".join(bola(math.cos(math.radians(a)) * 2.9, math.sin(math.radians(a)) * 2.9, .2, "cor_2") for a in range(0, 360, 45))
    bordado("bordado_estrela", "Estrela no peito", [-3.2, -3.2, 6.4, 6.4], s, ["peito_e", "peito_d", "costas"])

    # Só das marcas: a faixa de luto no braço e a guirlanda da festa.
    s = f'<rect x="-32" y="-2.4" width="64" height="4.8" fill="cor_1"/>' + linha("M-32 -2.1 H32 M-32 2.1 H32", .22, "cor_2", opaco(.6))
    bordado("faixa_de_luto", "Faixa de luto", [-32, -2.5, 64, 5], s, ["braco_e"], "marca", crianca=True)
    BORDADOS[-1].update(cor_1="#17151a", cor_2="#3a3640")
    s = linha("M-4 -1.6 Q0 1.9 4 -1.6", .28, "cor_2") + flor(0, .5, 1.25) + flor(-4, -1.4, .8, cor="cor_2", miolo="cor_1") + flor(4, -1.4, .8, cor="cor_2", miolo="cor_1")
    s += folha(-1.4, .1, 1.3, 150, "cor_2") + folha(1.4, .1, 1.3, 30, "cor_2")
    bordado("guirlanda_de_festa", "Guirlanda de festa", [-4, -2.4, 8, 4.6], s, ["barra"], "marca", passo=8, folga=3.4, crianca=True)
    BORDADOS[-1].update(cor_1="#fff3d6", cor_2="#f0b43c")
    s = folha(-.4, .6, 2.4, 140, "cor_2") + folha(.5, .7, 2.2, 50, "cor_2") + folha(0, .6, 2.5, 95, "cor_2") + flor(0, -.3, 1.9, 6)
    bordado("flor_de_festa", "Flor de festa", [-2.4, -2.4, 4.8, 5.6], s, ["peito_e"], "marca", crianca=True)
    BORDADOS[-1].update(cor_1="#fff3d6", cor_2="#f0b43c")


# --- Marcas de estado ---

MARCAS = []


def de_marca(id, nome, sobre, tela, svg, lugares, cor_1, cor_2="#ffffff", **mais):
    MARCAS.append({"id": id, "nome": nome, "tipo": "marca", "sobre": sobre, "tela": tela, "cor_1": cor_1, "cor_2": cor_2,
                   "lugares": lugares, "svg": svg, **mais})


CICATRIZ = ["#c48a7a", "#c79a86"]
BARRO = ["#6e5137", "#80674a"]
PANO = ["#f1ead9", "#e6dbc3"]


def fazer_marcas():
    # Cicatriz antiga: um risco claro com a beira mais escura. Sem sangue.
    s = linha("M-.7 -3.6 C.5 -1.6 -.6 .8 .6 3.6", .85, "cor_2", opaco(.45)) + linha("M-.7 -3.6 C.5 -1.6 -.6 .8 .6 3.6", .4)
    de_marca("cicatriz_risco", "Risco", "pele", [-1.6, -4.2, 3.2, 8.4], s, BRACOS, CICATRIZ, ["#8f5145", "#4f3027"])
    s = linha("M-.5 -3.2 C.3 -1.2 -.3 1 .5 3.2", .75, "cor_2", opaco(.45)) + linha("M-.5 -3.2 C.3 -1.2 -.3 1 .5 3.2", .34)
    s += "".join(linha(f"M{n(-.85 + y * .1)} {n(y - .12)} L{n(.85 + y * .1)} {n(y + .12)}", .24) for y in (-2.3, -1.1, .1, 1.3, 2.5))
    de_marca("cicatriz_pontos", "Com pontos", "pele", [-1.6, -3.8, 3.2, 7.6], s, BRACOS, CICATRIZ, ["#8f5145", "#4f3027"])

    for qual, quantas in (("a", 5), ("b", 6)):
        rng = random.Random(f"sujeira_{qual}")
        s = "".join(suja(rng, rng.uniform(-3.2, 3.2), rng.uniform(-3.2, 3.2), rng.uniform(1.2, 2.6), .17) for _ in range(quantas))
        s += "".join(bola(rng.uniform(-4.5, 4.5), rng.uniform(-4.5, 4.5), rng.uniform(.1, .28), "cor_1", opaco(.4)) for _ in range(12))
        de_marca(f"sujeira_{qual}", f"Mancha de barro {qual.upper()}", "roupa", [-6, -6, 12, 12], s, ["barriga"], BARRO, crianca=True)

    # Poeira e barro que sobem do chão: sapato e barra da roupa. Quatro pedaços lado a lado fecham sem emenda aparente.
    rng = random.Random("barro_do_chao")
    s = ""
    for i in range(11):
        x = -11 + i * 2.2
        s += suja(rng, x, rng.uniform(1.5, 4.5), rng.uniform(2.4, 4.2), .15, 1.25)
    s += "".join(bola(rng.uniform(-11, 11), rng.uniform(-7, 2), rng.uniform(.12, .34), "cor_1", opaco(.5)) for _ in range(20))
    de_marca("barro_do_chao", "Barro do chão", "roupa", [-12, -8, 24, 17], s, ["perto_do_chao", "barra"], BARRO, passo=22, folga=3, alterna=True, crianca=True)

    # Desgaste: remendo costurado, pano puído e barra desfiada.
    s = '<rect x="-2.6" y="-2.4" width="5.2" height="4.8" rx=".4" fill="cor_1" transform="rotate(-6)"/>'
    pontos = ""
    for i in range(6):
        v = -2.2 + i * .88
        pontos += f"M{n(v)} -2.8 V-1.9 M{n(v)} 1.9 V2.8 "
        if i < 5:
            pontos += f"M-3 {n(v + .3)} H-2.1 M2.1 {n(v + .3)} H3 "
    s += f'<g transform="rotate(-6)">{linha(pontos.strip(), .2, "cor_2")}</g>'
    de_marca("remendo", "Remendo", "roupa", [-3.4, -3.2, 6.8, 6.4], s, ["barriga"], ["#8a6a4a", "#8d7a62"], ["#3d2c1e", "#d8c9a8"], espelha=False)
    rng = random.Random("puido")
    s = "".join(linha(f"M{n(x)} {n(y)} l{n(rng.uniform(-.3, .3))} {n(rng.uniform(1.0, 3.2))}", rng.uniform(.1, .2), "cor_1", opaco(rng.uniform(.35, .8)))
                for x, y in ((rng.uniform(-3.4, 3.4), rng.uniform(-3.4, 1.6)) for _ in range(26)))
    s = suja(rng, 0, 0, 3.6, .1) + s
    de_marca("puido", "Pano puído", "roupa", [-4.4, -4.6, 8.8, 9.6], s, ["barriga"], ["#e2d8c6", "#a59c8e"])
    rng = random.Random("desfiado")
    s = ""
    for i in range(16):
        x = -5.8 + i * .77
        alto = rng.uniform(1.2, 4.6)
        s += linha(f"M{n(x)} 2.2 q{n(rng.uniform(-.4, .4))} {n(-alto / 2)} {n(rng.uniform(-.3, .3))} {n(-alto)}", rng.uniform(.14, .3), "cor_1", opaco(rng.uniform(.4, .85)))
    de_marca("barra_gasta", "Barra gasta", "roupa", [-6, -3, 12, 5.4], s, ["barra"], ["#4d3d2d", "#a89a84"], passo=12, folga=1.6, alterna=True)

    # Ferido: já cuidado (curativo, faixa) ou só arranhado. Nada de sangue.
    s = '<rect x="-2.3" y="-.85" width="4.6" height="1.7" rx=".8" fill="cor_1" stroke="cor_2" stroke-width=".22"/><rect x="-.85" y="-.85" width="1.7" height="1.7" fill="cor_2"/>'
    s = f'<g transform="rotate(45)">{s}</g><g transform="rotate(-45)">{s}</g>'
    de_marca("curativo", "Curativo", "pele", [-2.4, -2.4, 4.8, 4.8], s, ["antebraco_e"], ["#dcc190", "#e6d2ac"], ["#b99a68", "#c0a271"], crianca=True)
    for id_, nome, meia, alto in (("faixa_no_braco", "Faixa no braço", 14, 3.6), ("faixa_na_perna", "Faixa na perna", 21, 4.6)):
        s = f'<rect x="{-meia}" y="{n(-alto)}" width="{2 * meia}" height="{n(2 * alto)}" fill="cor_1"/>'
        passo = 3.4
        for i in range(int(2 * meia / passo) + 1):
            x = -meia + i * passo
            s += linha(f"M{n(x)} {n(-alto)} L{n(x + 2.4)} {n(alto)}", .22, "cor_2")
        s += linha(f"M{-meia} {n(-alto)} H{meia} M{-meia} {n(alto)} H{meia}", .3, "cor_2")
        de_marca(id_, nome, "pele", [-meia, n_(alto), 2 * meia, 2 * alto], s, ["antebraco_e" if meia == 14 else "coxa_e"], PANO, ["#8f7c5a", "#94835f"], espelha=False)
    rng = random.Random("arranhao")
    s = ""
    for i, x in enumerate((-1.0, -.1, .8)):
        a = rng.uniform(1.9, 2.8)
        s += linha(f"M{n(x)} {n(-a)} Q{n(x + .35)} 0 {n(x - .1)} {n(a)}", .22, "cor_1", opaco(.85 - i * .12))
    de_marca("arranhao", "Arranhão", "pele", [-1.6, -3, 3.2, 6], s, ["antebraco_d"], ["#b0574c", "#7c3b33"])


def n_(alto):
    return round(-alto, 2)


def main():
    fazer_tatuagens()
    fazer_bordados()
    fazer_marcas()
    texto = ('{\n\t"formato": "fabrica_desenhos",\n\t"formato_versao": 1,\n\t"feito_por": "ferramentas/desenhos/gerar_desenhos.py (não edite à mão)",\n'
             '\t"chances": {"tatuagem": 0.12, "bordado": 0.22},\n'
             '\t"chances_por_idade": {"jovem": {"tatuagem": 0.6}, "velho": {"tatuagem": 0.7}},\n\t"desenhos": [\n')
    texto += ",\n".join("\t\t" + json.dumps(d, ensure_ascii=False) for d in TATUAGENS + BORDADOS + MARCAS)
    DESTINO.write_text(texto + "\n\t]\n}\n", encoding="utf8", newline="\n")
    print(len(TATUAGENS), "tatuagens,", len(BORDADOS), "bordados,", len(MARCAS), "de marca:", DESTINO, DESTINO.stat().st_size, "bytes")


if __name__ == "__main__":
    main()
