"""Desenha as camadas e marcas do plugin (tatuagem, bordado, cicatriz, sujeira...) e escreve
addons/fabrica_personagens/desenhos/basicos.desenhos.json. Arte própria, toda por conta (sem imagem de fora, sem rede).

    python ferramentas/desenhos/gerar_desenhos.py

Rodar de novo dá o mesmo arquivo, byte a byte (semente fixa por desenho). Medidas em centímetros, com 0,0 no meio do desenho;
"cor_1" e "cor_2" viram a cor da camada.

Os desenhos do rosto (barba, rugas, maquiagem, sardas, pintas) são feitos no rosto padrão: x = quanto se anda na pele a partir do
meio, para a esquerda da pessoa; v = altura acima da ponta do queixo. Onde ficam boca, nariz e olhos nele está em
bases/propria.camadas.json ("rosto", "padrao"), que também tem os lugares.
"""
import json
import math
import random
from pathlib import Path

PLUGIN = Path(__file__).resolve().parents[2] / "addons/fabrica_personagens"
DESTINO = PLUGIN / "desenhos/basicos.desenhos.json"
LUGARES = json.loads((PLUGIN / "bases/propria.camadas.json").read_text(encoding="utf8"))["lugares"]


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


# Chance de cada tipo no sorteio, e quanto a idade e o sexo a puxam (quem fica de fora vale 1). O perfil troca a primeira.
CHANCES = {
    "chances": {"tatuagem": .12, "bordado": .22, "barba": .45, "rugas": .05, "maquiagem": .28, "sardas": .10, "pintas": .10},
    "chances_por_idade": {"jovem": {"tatuagem": .6, "barba": .45, "rugas": 0, "sardas": 1.4},
                          "velho": {"tatuagem": .7, "barba": 1.4, "rugas": 18, "maquiagem": .5, "sardas": .5}},
    "chances_por_sexo": {"f": {"barba": 0}, "m": {"maquiagem": 0}},
}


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


# --- Rosto: pontos (x, v) no rosto padrão ---

ROSTO = []
RUGA = ["#a86a58", "#3f2219"]
SARDA = ["#b06f4e", "#4a2a1b"]


def lisa(pontos, fechada=False):
    """Curva que passa pelos pontos (x, v), já com o v virado para baixo, como no papel."""
    p = [(x, -v) for x, v in pontos]
    q = [p[-1], *p, p[0], p[1]] if fechada else [p[0], *p, p[-1]]
    d = f"M{n(q[1][0])} {n(q[1][1])}"
    for a, b, c, e in zip(q, q[1:], q[2:], q[3:]):
        d += f" C{n(b[0] + (c[0] - a[0]) / 6)} {n(b[1] + (c[1] - a[1]) / 6)} {n(c[0] - (e[0] - b[0]) / 6)} {n(c[1] - (e[1] - b[1]) / 6)} {n(c[0])} {n(c[1])}"
    return d + (" Z" if fechada else "")


def meio_a_meio(metade):
    """Os pontos do lado esquerdo, do meio para fora, e os mesmos do outro lado: um contorno só."""
    return metade + [(-x, v) for x, v in reversed(metade) if abs(x) > .001]


def dois_lados(svg):
    return svg + f'<g transform="scale(-1,1)">{svg}</g>'


def andar(pontos, quantos):
    """`quantos` pontos igualmente espalhados numa linha quebrada, com o rumo de cada um."""
    passos = [math.dist(a, b) for a, b in zip(pontos, pontos[1:])]
    saida = []
    for i in range(quantos):
        falta = sum(passos) * i / (quantos - 1)
        for (a, b), passo in zip(zip(pontos, pontos[1:]), passos):
            if falta <= passo + 1e-9:
                k = falta / passo
                saida.append((a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k, (b[0] - a[0]) / passo, (b[1] - a[1]) / passo))
                break
            falta -= passo
    return saida


def risco(pontos, largo, cor="cor_1", forca=1.0):
    """Traço de pena: grosso no meio e fino nas pontas."""
    q = andar(pontos, 9)
    w = [largo * .5 * math.sin(math.pi * (.06 + .88 * i / 8)) for i in range(9)]
    borda = [(x - dv * k, v + dx * k) for (x, v, dx, dv), k in zip(q, w)] + [(x + dv * k, v - dx * k) for (x, v, dx, dv), k in reversed(list(zip(q, w)))]
    return cheio(lisa(borda, True), cor, opaco(forca) if forca < 1 else "")


def macia(x, v, rx, rv, forca, cor="cor_1", giro=0.0, camadas=9):
    """Uma mancha oval sem beirada: ovais cada vez menores, uma sobre a outra, até `forca` no meio."""
    cada = 1 - (1 - forca) ** (1 / camadas)
    return "".join(f'<ellipse cx="{n(x)}" cy="{n(-v)}" rx="{n(rx * k)}" ry="{n(rv * k)}" fill="{cor}" opacity="{cada:.3f}" transform="rotate({n(giro)} {n(x)} {n(-v)})"/>'
                   for k in ((camadas - i) / camadas for i in range(camadas)))


def do_rosto(id, nome, tipo, lugares, tela, svg, cor_1, cor_2="#ffffff", **mais):
    """`tela` = (x, v do alto, largura, altura). O desenho é gravado em volta do primeiro lugar dele."""
    x0, y0 = LUGARES[lugares[0]]["x"], LUGARES[lugares[0]]["y"]
    x, v, largura, altura = tela
    ROSTO.append({"id": id, "nome": nome, "tipo": tipo, "sobre": "pele", "tela": [round(x - x0, 2), round(-v - y0, 2), largura, altura], "cor_1": cor_1, "cor_2": cor_2,
                  "lugares": lugares, "svg": f'<g transform="translate({n(-x0)},{n(-y0)})">{svg}</g>', **mais})


# O contorno das barbas, só do lado esquerdo. O maxilar do rosto padrão passa por (0, 0) (3, .5) (6, 1.9) (8, 2.6) (10, 3.2).
POR_BAIXO = [(10.9, 2.9), (9.9, 2.45), (8, 1.95), (6, 1.2), (4.4, .5), (3, .05), (1.5, -.22), (0, -.3)]
BOCA = [(0, 3.98), (.55, 4.12), (1.2, 4.12), (1.85, 3.9), (1.95, 3.55), (1.6, 3.1), (1.0, 2.82), (.42, 2.8), (.34, 2.62), (0, 2.6)]
BIGODE = [(0, 5.0), (.5, 5.12), (1.1, 5.05), (1.8, 4.72), (2.45, 4.25), (2.95, 3.98), (2.5, 3.72), (1.95, 3.82), (1.4, 4.04), (.8, 4.14), (0, 4.02)]


def fios(rng, contorno, quantos, comprido, rumo, largo=.2):
    """A beira serrada: fios curtos que saem do contorno para o rumo dado (graus, 90 = para cima)."""
    s = ""
    for x, v, _, _ in andar(contorno, quantos):
        a, c = math.radians(rumo(x, v) + rng.uniform(-22, 22)), comprido * rng.uniform(.35, 1.3)
        dx, dv = math.cos(a), math.sin(a)
        s += f"M{n(x - dv * largo)} {n(-(v + dx * largo))} L{n(x + dx * c)} {n(-(v + dv * c))} L{n(x + dv * largo)} {n(-(v - dx * largo))} Z "
    return dois_lados(cheio(s.strip()))


def riscos_de_pelo(rng, pontos, comprido, forca=.5):
    """Mechas mais escuras por cima do pelo, caindo para fora e para baixo."""
    s = ""
    for x, v in pontos:
        x, v = x + rng.uniform(-.15, .15), v + rng.uniform(-.15, .15)
        cai, fora = comprido * rng.uniform(.75, 1.2), .10 * x / 3
        s += risco([(x, v), (x + fora * .7, v - cai * .5), (x + fora * .6, v - cai)], .13, "cor_2", forca)
    return dois_lados(s)


def fazer_barbas():
    def barba(id, nome, tela, svg, lugares=("queixo",), forca=.94, **mais):
        do_rosto(id, nome, "barba", list(lugares), tela, f"<g{opaco(forca)}>{svg}</g>", "cabelo_medio", "cabelo_escuro", **mais)

    furo = lisa(meio_a_meio(BOCA), True)

    def cheia(alto, por_baixo):
        return f'<path d="{lisa(meio_a_meio([(0, 5.0), (.5, 5.08), *alto, *por_baixo[:-1], (0, por_baixo[-1][1])]), True)} {furo}" fill="cor_1" fill-rule="evenodd"/>'

    rng = random.Random("barba_curta")
    alto = [(1.2, 4.95), (2.0, 4.5), (2.75, 3.85), (3.9, 3.75), (5.4, 4.25), (7.2, 5.1), (8.9, 6.4), (9.9, 8.0), (10.3, 9.4), (11.3, 9.4), (11.3, 6.4), (11.2, 4.2)]
    s = cheia(alto, POR_BAIXO) + fios(rng, alto[3:8], 34, .34, lambda x, v: 150)
    s += riscos_de_pelo(rng, [(.7, 1.9), (1.9, 2.2), (3.1, 2.6), (4.3, 2.9), (5.6, 3.3), (7.0, 3.9), (8.4, 4.6), (9.6, 5.6), (2.6, 1.3), (4.9, 1.9), (6.6, 2.5)], .85)
    barba("barba_curta", "Barba curta", (-11.7, 9.6, 23.4, 10.1), s)

    rng = random.Random("barba_cheia")
    alto = [(1.2, 5.0), (2.0, 4.8), (3.0, 4.75), (4.4, 5.0), (6.0, 5.6), (7.6, 6.5), (9.0, 7.7), (9.8, 9.0), (10.1, 10.2), (11.4, 10.2), (11.4, 6.4), (11.2, 4.2)]
    baixo = [(x, v - .35) for x, v in POR_BAIXO]
    s = cheia(alto, baixo) + fios(rng, alto[2:8], 40, .4, lambda x, v: 150)
    s += riscos_de_pelo(rng, [(.8, 2.0), (1.9, 2.3), (3.0, 3.6), (4.2, 3.9), (5.4, 4.3), (6.8, 5.1), (8.2, 5.9), (9.4, 7.0), (3.0, 1.8), (4.6, 2.4), (6.2, 3.0), (7.8, 3.8), (9.6, 4.8), (1.2, .9), (10.4, 8.4)], 1.05)
    s += dois_lados(risco([(.15, 4.85), (1.1, 4.75), (2.2, 4.1), (2.75, 3.3)], .16, "cor_2", .5))
    barba("barba_cheia", "Barba cheia", (-11.8, 10.4, 23.6, 11.3), s)

    rng = random.Random("bigode")
    pelo = cheio(lisa(meio_a_meio(BIGODE), True))
    riscos = dois_lados(risco([(.2, 4.75), (1.0, 4.68), (1.8, 4.32), (2.6, 3.98)], .12, "cor_2", .5) + risco([(.15, 4.4), (.9, 4.35), (1.6, 4.05)], .10, "cor_2", .45))
    barba("barba_bigode", "Bigode", (-3.1, 5.3, 6.2, 1.8), pelo + riscos, ("boca",))

    queixo = [(0, 2.62), (.4, 2.68), (.62, 2.2), (1.3, 1.95), (1.75, 1.3), (1.7, .55), (1.1, -.05), (0, -.3)]
    s = pelo + riscos + cheio(lisa(meio_a_meio(queixo), True)) + fios(rng, queixo[3:6], 7, .3, lambda x, v: -35, .12)
    s += riscos_de_pelo(rng, [(.35, 2.0), (.95, 1.6), (1.35, 1.2)], .8)
    barba("barba_cavanhaque", "Cavanhaque", (-3.1, 5.3, 6.2, 5.8), s, ("queixo",))

    rng = random.Random("costeletas")
    lado = [(10.0, 9.6), (11.3, 9.6), (11.5, 6.4), (11.3, 3.3), (9.6, 2.7), (7.8, 2.3), (6.6, 2.4), (6.9, 3.4), (8.3, 4.6), (9.4, 6.2), (9.8, 8.0)]
    s = dois_lados(cheio(lisa(lado, True))) + fios(rng, [(6.6, 2.6), (6.9, 3.4), (8.3, 4.6), (9.4, 6.2)], 18, .34, lambda x, v: 175)
    s += riscos_de_pelo(rng, [(10.4, 8.4), (10.6, 6.8), (10.2, 5.4), (9.3, 4.6), (8.2, 3.7)], .95)
    barba("barba_costeletas", "Costeletas", (-11.7, 9.8, 23.4, 7.7), s)

    # Por fazer: a sombra do pelo na pele, de beira macia, e pontinhos.
    rng = random.Random("por_fazer")
    s = ""
    for i in range(6):
        k = i * .13
        alto = [(1.2, 4.95 - k * .4), (2.2, 4.75 - k), (3.6, 4.5 - k), (5.4, 4.8 - k), (7.2, 5.6 - k), (8.9 + k, 6.9 - k), (9.9 + k, 8.6 - k), (11.3, 8.8 - k), (11.4, 6.0)]
        por_baixo = [(x, v + k * .6) for x, v in POR_BAIXO]
        s += f"<g{opaco(.07)}>{cheia(alto, por_baixo)}</g>".replace("cor_1", "cor_2")
    pontos = ""
    while pontos.count("<circle") < 230:
        x, v = rng.uniform(0, 9.5), rng.uniform(.1, 5.0)
        maxilar = sum(k * v_ for k, v_ in ((max(0, 1 - abs(x - x_) / 1.6), v_) for x_, v_ in ((0, 0), (1.6, 0), (3.2, .4), (4.8, 1.0), (6.4, 1.7), (8, 2.3), (9.6, 2.8))))
        na_boca = x < 2.0 and 2.75 < v < 4.15
        if maxilar < v < 4.4 + max(0, x - 5.4) * .35 and not na_boca:
            pontos += bola(x if rng.random() < .5 else -x, -v, rng.uniform(.035, .06), "cor_2", opaco(rng.uniform(.25, .5)))
    barba("barba_por_fazer", "Barba por fazer", (-11.7, 9.0, 23.4, 9.5), s + pontos, forca=1.0)


def fazer_rugas():
    testa = "".join(risco(p, .13, forca=k) for p, k in (([(-2.6, 13.75), (-1.2, 13.95), (0, 13.85), (1.2, 13.95), (2.6, 13.7)], .8),
                                                      ([(-3.1, 14.5), (-1.5, 14.75), (0, 14.62), (1.6, 14.75), (3.0, 14.45)], .7), ([(-2.1, 15.3), (0, 15.4), (2.2, 15.25)], .5)))
    cenho = dois_lados(risco([(.42, 12.3), (.5, 11.8), (.4, 11.2)], .11, forca=.6))
    canto = dois_lados(risco([(6.55, 10.0), (7.2, 10.35), (7.9, 10.8)], .12, forca=.8) + risco([(6.65, 9.55), (7.4, 9.6), (8.2, 9.75)], .12, forca=.8)
                       + risco([(6.5, 9.1), (7.1, 8.8), (7.8, 8.55)], .11, forca=.7))
    sulco = dois_lados(risco([(1.35, 5.75), (2.05, 5.1), (2.6, 4.3), (2.75, 3.5)], .16, forca=.85))
    bolsa = dois_lados(risco([(1.7, 7.95), (2.7, 7.35), (3.9, 7.15), (5.1, 7.45)], .13, forca=.7))
    marionete = dois_lados(risco([(2.05, 3.0), (2.25, 2.4), (2.15, 1.75)], .12, forca=.6))
    sombra = dois_lados(macia(3.5, 7.65, 2.2, .55, .22))

    def ruga(id, nome, lugares, tela, svg, **mais):
        do_rosto(id, nome, "rugas", lugares, tela, svg, RUGA, **mais)

    ruga("rugas_leves", "Marcas leves", ["rosto_todo"], (-8.4, 11, 16.8, 8.2), f"<g{opaco(.7)}>{canto}{sulco}</g>", idades=["adulto"])
    ruga("rugas_de_idade", "Rugas de idade", ["rosto_todo"], (-8.4, 15.7, 16.8, 14.2), testa + cenho + canto + sulco + bolsa + marionete + sombra, idades=["velho"])
    ruga("rugas_da_testa", "Linhas da testa", ["testa"], (-3.3, 15.7, 6.6, 4.7), testa + cenho, idades=["adulto"])
    ruga("rugas_olheiras", "Olheiras", ["olhos"], (-6, 8.6, 12, 1.9), dois_lados(macia(3.4, 7.6, 2.3, .6, .42)) + f"<g{opaco(.7)}>{bolsa}</g>", idades=["adulto"])


def fazer_maquiagem():
    labio = [(0, 3.9), (.32, 4.0), (.9, 3.98), (1.6, 3.93), (1.25, 3.5), (.7, 3.2), (0, 3.12)]
    boca = f"<g{opaco(.78)}>{cheio(lisa(meio_a_meio(labio), True))}</g>" + f'<ellipse cx="-.25" cy="-3.38" rx=".32" ry=".07" fill="#ffffff" opacity=".4"/>'
    blush = dois_lados(macia(5.3, 6.35, 2.3, 1.15, .42, giro=-14))
    # A sombra fica entre a pálpebra e um pouco acima dela, mais forte para o canto de fora.
    palpebra = [(1.35, 9.6), (1.75, 10.2), (2.35, 10.8), (3.0, 11.15), (3.8, 11.25), (4.6, 11.05), (5.4, 10.5), (6.15, 9.75)]
    sombra = ""
    for i in range(6):
        k = 1 - i / 6
        alto = [(x + .55 * k * max(0, (x - 3.4) / 2.7), v + k * (.45 + .55 * (x - 1.35) / 4.8)) for x, v in reversed(palpebra)]
        sombra += cheio(lisa([(x, v - .12) for x, v in palpebra] + alto, True), "cor_2", opaco(.15))
    sombra = dois_lados(sombra)
    traco = dois_lados(cheio(lisa([(3.8, 11.2), (4.7, 11.0), (5.5, 10.45), (6.1, 9.85), (6.6, 10.15), (7.35, 10.95), (6.5, 10.65), (5.7, 10.85), (4.7, 11.22)], True), "cor_2"))
    rosa, olho = ["#c4515c", "#93323c"], ["#8a5a78", "#c08a5a"]

    def maquiagem(id, nome, lugar, tela, svg, cor_1, cor_2="#ffffff"):
        do_rosto(id, nome, "maquiagem", [lugar], tela, svg, cor_1, cor_2)

    maquiagem("maquiagem_leve", "Batom e blush", "rosto_todo", (-7.7, 7.7, 15.4, 4.8), blush + boca, rosa)
    maquiagem("maquiagem_de_festa", "De festa", "rosto_todo", (-7.7, 12.4, 15.4, 9.5), blush + boca + sombra + traco, rosa, ["#4b2f4a", "#2c1a24"])
    maquiagem("maquiagem_batom", "Batom", "boca", (-1.7, 4.1, 3.4, 1.1), boca, rosa)
    maquiagem("maquiagem_blush", "Blush", "rosto_todo", (-7.7, 7.7, 15.4, 2.7), blush, ["#d9685f", "#a8433c"])
    maquiagem("maquiagem_sombra", "Sombra nos olhos", "olhos", (-7, 12.4, 14, 3.1), sombra, olho, olho)
    maquiagem("maquiagem_delineado", "Delineado", "olhos", (-7.5, 11.4, 15, 1.7), traco, "#1d1518", "#1d1518")


def fazer_sardas_e_pintas():
    for id_, nome, quantas, maior, longe in (("sardas_leves", "Sardas leves", 34, .085, 1.7), ("sardas_fortes", "Sardas fortes", 78, .11, 2.2)):
        rng = random.Random(id_)
        s, postas = "", []
        while len(postas) < quantas:
            # Mais juntas na maçã do rosto e em cima do nariz.
            x, v = (rng.gauss(0, .9), rng.gauss(6.7, .5)) if rng.random() < .22 else (rng.choice((-1, 1)) * rng.gauss(3.9, longe * .75), rng.gauss(6.6, .62))
            if abs(x) > 7.2 or not 5.0 < v < 7.75 + (.7 if abs(x) < .8 else 0) or any(math.dist((x, v), p) < .3 for p in postas):
                continue
            postas.append((x, v))
            s += bola(x, -v, rng.uniform(.55, 1) * maior, "cor_1", opaco(rng.uniform(.45, .85)))
        do_rosto(id_, nome, "sardas", ["rosto_todo"], (-7.3, 8.6, 14.6, 3.7), s, SARDA, crianca=True)
    pinta = '<circle cx="0" cy="0" r=".13" fill="cor_1"/>'
    PINTA = ["#5b3527", "#24130d"]
    ROSTO.append({"id": "pinta", "nome": "Pinta", "tipo": "pintas", "sobre": "pele", "tela": [-.2, -.2, .4, .4], "cor_1": PINTA, "cor_2": PINTA,
                  "lugares": ["canto_do_olho_e", "canto_do_olho_d", "canto_da_boca_e", "canto_da_boca_d", "bochecha_e", "bochecha_d", "queixo"], "svg": pinta, "crianca": True})
    s = bola(-.9, -.5, .12) + bola(.5, .35, .09) + bola(1.3, -.75, .08)
    ROSTO.append({"id": "pintas_tres", "nome": "Três pintas", "tipo": "pintas", "sobre": "pele", "tela": [-1.1, -.9, 2.6, 1.4], "cor_1": PINTA, "cor_2": PINTA,
                  "lugares": ["bochecha_e", "bochecha_d"], "svg": s, "crianca": True})


def fazer_marcas_do_rosto():
    # Quem chorou: o rastro que secou na bochecha e a pele avermelhada em volta do olho e na ponta do nariz.
    rastro = [(3.0, 7.9), (3.25, 6.8), (3.15, 5.4), (2.95, 3.9), (3.0, 2.6)]
    s = dois_lados(macia(3.6, 7.5, 2.5, .8, .38)) + macia(0, 5.95, .85, .6, .38)
    s += dois_lados(risco(rastro, .46, "cor_2", .38) + risco(rastro, .2, "#ffffff", .55))
    do_rosto("rastro_de_lagrima", "Rastro de lágrima", "marca", ["rosto_todo"], (-6.2, 8.4, 12.4, 6), s, ["#d8655c", "#a2443b"], ["#b9d4e6", "#a8c4d8"])


def n_(alto):
    return round(-alto, 2)


def main():
    fazer_tatuagens()
    fazer_bordados()
    fazer_marcas()
    fazer_barbas()
    fazer_rugas()
    fazer_maquiagem()
    fazer_sardas_e_pintas()
    fazer_marcas_do_rosto()
    # O que é do corpo encolhe quando vai para o rosto (uma cicatriz de braço tem 7 cm).
    for d in TATUAGENS + MARCAS:
        if d["sobre"] == "pele":
            d["no_rosto"] = .4
    texto = ('{\n\t"formato": "fabrica_desenhos",\n\t"formato_versao": 1,\n\t"feito_por": "ferramentas/desenhos/gerar_desenhos.py (não edite à mão)",\n'
             + "".join(f'\t"{nome}": {json.dumps(v)},\n' for nome, v in CHANCES.items()) + '\t"desenhos": [\n')
    texto += ",\n".join("\t\t" + json.dumps(d, ensure_ascii=False) for d in TATUAGENS + BORDADOS + MARCAS + ROSTO)
    DESTINO.write_text(texto + "\n\t]\n}\n", encoding="utf8", newline="\n")
    print(len(TATUAGENS), "tatuagens,", len(BORDADOS), "bordados,", len(MARCAS), "de marca,", len(ROSTO), "do rosto:", DESTINO, DESTINO.stat().st_size, "bytes")


if __name__ == "__main__":
    main()
