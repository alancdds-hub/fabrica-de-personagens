"""Costura no corpo próprio as nossas peças de adulto (51 a 59) de ../pecas_proprias.json (BP2.3 e BP2.4). Roda dentro do Blender;
quem chama é bl_exportar.tudo (gerar.py, inteiro ou com --so costura).

Os moldes são os mesmos do costura.py (bl_moldes_*.py). Muda o manequim, que é o nosso corpo com o pescoço do nosso rosto
(nada do VRoid é aberto), e o acabamento: menos triângulos, formas do corpo e máscara da pele no formato da base própria.
"""
from __future__ import annotations

import importlib
import json
import re
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

import bl_comum as c
import bl_corpo
import bl_mascara
import bl_molde
import bl_pintura
import medidas_corpo
import pesos
from bl_exportar import ficha, limpar_vrm
from superficie import suave

LISTA = Path(__file__).resolve().parents[1] / "pecas_proprias.json"
DE_ADULTO = re.compile(r"^(vestido|cabeca|cima|baixo|ombros)_([fm])5[1-9]$")
# Triângulos por peça: o plano quer o NPC vestido em torno de 25 mil, no máximo 32 mil. As ombreiras cabem inteiras (1.824):
# enxugadas, a malha irregular era barrada pela conferência de origem (ligações iguais às do VRoid, de falso positivo).
TETO = {"vestido": 6500, "cima": 6000, "baixo": 4000, "cabeca": 2800, "ombros": 1900}
# Pano que recebe a cor da receita: molde -> [(alvo de cor, opção do molde, a cor padrão dele, grades)]. O resto fica como foi
# pintado. A cor padrão tem de ser a mesma do molde.
FORROS = ("forro_manga", "forro_barra")
INTEIRA = ("tronco", "manga", "gola", *FORROS)
PANOS = {
    "tunica.habito": [("roupa", "pano", "ece7de", ("tronco", "manga"))],
    "camisa.linho_com_colete": [("blusa", "linho", "e8dfca", ("tronco", "manga", *FORROS)), ("roupa", "colete", "8d6b4a", ("colete",))],
    "camisa.avental": [("roupa", "pano", "cfcabb", ("tronco", "manga", *FORROS))],
    "camisa.arqueiro": [("roupa", "pano", "7f8f5f", ("tronco", "manga", *FORROS))],
    "armadura.couraca": [("roupa", "pano", "8b8fa0", ("tronco", "manga"))],
    "armadura.grevas": [("calca", "pano", "6d7080", ("perna", "cos"))],
    "armadura.ombreiras": [],
    "cabeca.capuz": [("roupa", "pano", "8a8f6a", ("capuz", "manto"))],
    "cabeca.chapeu_de_mago": [("roupa", "pano", "57609c", ("aba", "copa", "dentro"))],
    "cabeca.chapeu_de_palha": [("roupa", "fita", "a8483a", ("fita",))],
    "cabeca.elmo": [],
    # A saia pega a cor da calça, que é a do mesmo encaixe: com a da roupa, sairia igual ao colete ou à camisa do avental.
    "povo.saia_longa": [("calca", "pano", "8b6a4c", ("saia", "cos", "forro_barra"))],
    "povo.vestido_de_vila": [("roupa", "pano", "7487ad", ("tronco", "manga", "faixa", "alca", "ponta", *FORROS)), ("blusa", "claro", "f3ead8", ("gola", "punho"))],
    "povo.casaco": [("roupa", "pano", "74343f", ("casaco", "manga", "punho", *FORROS)), ("blusa", "colete", "d9c69c", ("tronco",))],
    # De ofício (BP2.8)
    "oficios.sobreveste": [("roupa", "pano", "8a3a38", ("sobreveste",))],
    "oficios.tunica_de_monge": [("roupa", "pano", "c08a4a", ("tronco", "manga", *FORROS))],
    "oficios.vestido_de_festa": [("roupa", "pano", "7c3f63", ("tronco", "manga", *FORROS)), ("roupa", "escuro", "46263f", ("corpete",))],
    "oficios.manto_de_folhas": [],
    "oficios.lenco_no_rosto": [],
    "oficios.capuz_com_lenco": [("roupa", "pano", "8a8f6a", ("capuz", "manto"))],
    # Infantis (bl_infantil_proprio.py): a parte de cima e o vestido pegam a cor da roupa; a de baixo e o calçado ficam como pintados.
    "infantil.camiseta": [("roupa", "pano", "f6f1e6", INTEIRA)],
    "infantil.camisa": [("roupa", "pano", "f1eadb", INTEIRA)],
    "infantil.casaco": [("roupa", "pano", "e2d6c0", INTEIRA)],
    "infantil.vestido": [("roupa", "pano", "f5efe3", INTEIRA)],
    "infantil.calca": [],
    "infantil.calcado": [],
}
# Pela manga larga do hábito os raios "viam" a axila, e a pele que ficava lá furava o peito num corpo gordo: ela some à parte.
SEM_AXILA = {"tunica.habito"}
SAIAS = {"povo.saia_longa"}              # peças de `baixo` que não são calça


def nome_no_molde(osso: str) -> str:
    """"LeftUpperArm" -> "J_Bip_L_UpperArm": os moldes chamam os ossos como o VRoid."""
    osso = osso.replace("Toes", "ToeBase")
    for lado, letra in (("Left", "L"), ("Right", "R")):
        if osso.startswith(lado):
            return f"J_Bip_{letra}_{osso[len(lado):]}"
    return f"J_Bip_C_{osso}"


def adensar(P: np.ndarray, F: np.ndarray, W: np.ndarray, maximo: float):
    """Parte ao meio toda aresta maior que `maximo`, sem mudar a forma. Os moldes medem o corpo em fatias de 2,6 cm e a
    nossa pele tem anéis bem mais afastados que isso nas pernas."""
    while True:
        arestas = np.sort(F[:, [[0, 1], [1, 2], [2, 0]]], axis=2)
        unicas, de_qual = np.unique(arestas.reshape(-1, 2), axis=0, return_inverse=True)
        longas = np.linalg.norm(P[unicas[:, 0]] - P[unicas[:, 1]], axis=1) > maximo
        if not longas.any():
            return P, F, W
        meio = np.full(len(unicas), -1)
        meio[longas] = len(P) + np.arange(longas.sum())
        a, b = unicas[longas].T
        P, W = np.concatenate([P, (P[a] + P[b]) / 2]), np.concatenate([W, (W[a] + W[b]) / 2])
        faces = []
        for face, ms in zip(F.tolist(), meio[de_qual].reshape(-1, 3).tolist()):
            partidas = [i for i in range(3) if ms[i] >= 0]
            if not partidas:
                faces.append(face)
                continue
            # Gira o triângulo até a aresta partida (ou a que ficou inteira) cair num lugar conhecido.
            i = partidas[0] if len(partidas) == 1 else (next(j for j in range(3) if ms[j] < 0) + 1) % 3 if len(partidas) == 2 else 0
            x, y, z = (face[(i + j) % 3] for j in range(3))
            xy, yz, zx = (ms[(i + j) % 3] for j in range(3))
            if len(partidas) == 1:
                faces += [(x, xy, z), (xy, y, z)]
            elif len(partidas) == 2:
                faces += [(x, xy, z), (xy, yz, z), (xy, y, yz)]
            else:
                faces += [(x, xy, zx), (xy, y, yz), (zx, yz, z), (xy, yz, zx)]
        F = np.array(faces)


class ManequimProprio(bl_molde.Manequim):
    """O nosso corpo, feito na memória: a pele de corpo.py mais o pescoço do rosto, que o corpo não tem."""

    def __init__(self, bl, p, r, k):
        # Não chama o __init__ do pai: ele importa um .vrm, e aqui nada é importado.
        c.cena_vazia()
        self.bl, self.sexo, self.dados = bl, p["sexo"], {}
        self.arm = bl.esqueleto(p, r)
        ossos = self.arm.data.bones
        indice = {b.name: i for i, b in enumerate(ossos)}
        self.ossos = [nome_no_molde(b.name) for b in ossos]
        self._nosso = dict(zip(self.ossos, indice))
        self.cab = {n.replace("J_Bip_", ""): np.array(b.head_local) for n, b in zip(self.ossos, ossos)}
        corpo_v = k.v * bl.FRENTE_NO_BLENDER * .01
        corpo_w = np.zeros((len(corpo_v), len(ossos)))
        for osso, w in pesos.do_corpo(k).items():
            corpo_w[:, indice[osso]] = w
        rosto = bl.montar_rosto(p, r, self.arm)[0]
        me = rosto.data
        self.PR = np.array([v.co for v in me.vertices], dtype=float)
        me.calc_loop_triangles()
        faces_do_rosto = [tuple(t.vertices) for t in me.loop_triangles]
        nomes = [g.name for g in rosto.vertex_groups]
        rosto_w = np.zeros((len(self.PR), len(ossos)))
        for v in me.vertices:
            for g in v.groups:
                rosto_w[v.index, indice[nomes[g.group]]] = g.weight
        # Do rosto só o pescoço (material 0 é a pele): o queixo na frente enganaria os raios da gola e dos ombros.
        teto = self.cab["C_Head"][2] + .015
        pescoco = np.array([t.vertices for t in me.loop_triangles
                            if t.material_index == 0 and all(self.PR[i, 2] < teto for i in t.vertices)])
        usados, novo = np.unique(pescoco, return_inverse=True)
        faces = np.concatenate([k.tri[:, ::-1], novo.reshape(-1, 3) + len(corpo_v)])    # o espelho do y vira a face
        self.P, self.F, self.W = adensar(np.concatenate([corpo_v, self.PR[usados]]), faces,
                                         np.concatenate([corpo_w, rosto_w[usados]]), .012)
        self.N = np.zeros_like(self.P)                                                   # nenhum molde lê
        c.apagar_objeto(rosto)
        self.medir(faces_do_rosto)

    def grupo(self, osso: str) -> str:
        return self._nosso[osso]

    def material(self, nome: str, parte: str, imagem):
        return self.bl.material(f"Propria_{nome}_{parte}", imagem, (1, 1, 1), (.72, .70, .80), (.20, .13, .16), dois_lados=True,
                                grosso=.0007)


def superficie(grades: list):
    """As faces que existem nestas grades, para os raios; None sem nenhuma."""
    pts, faces, soma = [], [], 0
    for o in grades:
        pts.append(o.P.reshape(-1, 3))
        l, col = np.nonzero(o.faces)
        a = l * o.nc + col + soma
        faces += np.stack([a, a + 1, a + o.nc + 1, a + o.nc], 1).tolist()
        soma += o.P.shape[0] * o.P.shape[1]
    return BVHTree.FromPolygons(np.concatenate(pts).tolist(), faces) if faces else None


def por_cima_da_manga(m, grades: list, vao: float = .007) -> None:
    """No alto do ombro, o colete, a murça e as ombreiras passam rente à manga, e depois de enxugar ela os furava. Sobem até
    ficar `vao` acima dela. Sobe a camada de cima, e não desce a manga, que assim entraria na pele."""
    manga = superficie([g for g in grades if g.nome == "manga"])
    if manga is None:
        return
    for g in [g for g in grades if g.nome not in ("tronco", "manga") and not g.extra.get("na_manga")]:      # na_manga: emenda nela
        for p in g.P.reshape(-1, 3):                              # vista da própria grade: muda g.P
            # Só o alto do ombro. Em repouso o braço está esticado na mesma altura: mais para fora, o forro das bocas de manga
            # viraria para fora, e por baixo o raio acharia a manga do lado de dentro do braço.
            if p[2] < m.z_braco or abs(p[0]) > m.x_ombro + .06:
                continue
            fora = p - np.array(m.bvh.find_nearest(Vector(p))[0])
            fora /= max(np.linalg.norm(fora), 1e-9)
            toque = manga.ray_cast(Vector(p + fora * .015), Vector(-fora), .015 + vao)[0]
            if toque is not None:
                p += fora * max((np.array(toque) - p) @ fora + vao, 0)


# O que assenta por cima do quê, dentro da própria peça.
PLACAS_DO_OMBRO = ("ombreira", "lamina")
SOB_AS_PLACAS = ("couraca", "gorjal", "tronco", "manga")
# Peça avulsa que assenta sobre outra roupa: molde -> (grades que sobem, molde que serve de manequim, grades dele, folga).
SOBRE_OUTRA = {
    "armadura.ombreiras": (PLACAS_DO_OMBRO, "cabeca.capuz", ("manto",), .005),
    "cabeca.capuz": (("manto",), "camisa.arqueiro", ("tronco", "manga", "colete"), .012),
    "oficios.capuz_com_lenco": (("manto",), "camisa.arqueiro", ("tronco", "manga", "colete"), .012),
    "oficios.manto_de_folhas": (("manto",), "camisa.arqueiro", ("tronco", "manga", "colete"), .009),
}


def assentar(m, em_cima: list, embaixo: list, vao: float, alcance: float = .06) -> None:
    """Sobe as grades `em_cima` até ficarem `vao` acima das de baixo. Os vizinhos do ponto que subiu sobem um pouco também,
    para a placa não ficar com um degrau."""
    baixo = superficie(embaixo)
    if baixo is None:
        return
    for g in em_cima:
        rumo, sobe = np.zeros_like(g.P), np.zeros(g.P.shape[:2])
        for i in np.ndindex(sobe.shape):
            p = g.P[i]
            fora = p - np.array(m.bvh.find_nearest(Vector(p))[0])
            rumo[i] = fora = fora / max(np.linalg.norm(fora), 1e-9)
            toque = baixo.ray_cast(Vector(p + fora * alcance), Vector(-fora), alcance + vao)[0]
            if toque is not None:
                sobe[i] = max((np.array(toque) - p) @ fora + vao, 0)
        for _ in range(4):
            q = np.pad(sobe, 1, mode="edge")
            sobe = np.maximum(sobe, (q[:-2, 1:-1] + q[2:, 1:-1] + q[1:-1, :-2] + q[1:-1, 2:]) / 4)
        g.P += rumo * sobe[..., None]
        g.fracoes()


def seguir_as_placas(m, grades: list) -> None:
    """O que está por baixo das placas do ombro anda com elas: a alça da couraça seguia o peito e furava a ombreira quando o
    braço descia. A passagem é macia, e quase toda debaixo da placa."""
    placas = [g for g in grades if g.nome in PLACAS_DO_OMBRO]
    por_cima = superficie(placas)
    if por_cima is None:
        return
    for g in [g for g in grades if g.nome in ("couraca", "tronco")]:
        tapado = np.zeros(g.P.shape[:2])
        for i in np.ndindex(tapado.shape):
            p = g.P[i]
            fora = p - np.array(m.bvh.find_nearest(Vector(p))[0])
            fora /= max(np.linalg.norm(fora), 1e-9)
            tapado[i] = por_cima.ray_cast(Vector(p - fora * .01), Vector(fora), .05)[0] is not None
        for _ in range(2):
            q = np.pad(tapado, 1, mode="edge")
            tapado = (tapado * 2 + q[:-2, 1:-1] + q[2:, 1:-1] + q[1:-1, :-2] + q[1:-1, 2:]) / 6
        g.W = g.W * (1 - tapado[..., None]) + pesos_das_grades(g.P, placas, g.W) * tapado[..., None]


def sobre_outra_roupa(m, molde: str, grades: list) -> None:
    """O manto do capuz passa por cima da camisa com colete, e as ombreiras de aço, por cima desse manto. O manto pega ainda
    os pesos da roupa de baixo: com os da pele, a manga mordia a barra dele quando o braço descia."""
    if molde not in SOBRE_OUTRA:
        return
    nomes, outro, dele, vao = SOBRE_OUTRA[molde]
    guardados, m.dados = m.dados, {}                              # o molde de baixo não escreve na ficha desta peça
    arquivo, funcao = outro.split(".")
    embaixo = getattr(importlib.import_module(f"bl_moldes_{arquivo}"), funcao)(m, {})[0]
    m.dados = guardados
    por_cima_da_manga(m, embaixo)
    sobre_outra_roupa(m, outro, embaixo)
    embaixo = [g for g in embaixo if g.nome in dele]
    em_cima = [g for g in grades if g.nome in nomes]
    if molde == "oficios.manto_de_folhas":                       # da camada de dentro para a de fora
        for i, g in enumerate(em_cima):
            assentar(m, [g], embaixo, vao + .004 * i)
            g.W = bl_molde.alisar_pesos(pesos_das_grades(g.P, embaixo, g.W), 2)
    elif dele != ("manto",):
        dobra = next(g for g in grades if g.nome == "forro_manto")
        manto = em_cima[0]
        antes = manto.P[:3].copy()
        assentar(m, em_cima, embaixo, vao)
        dobra.P += np.concatenate([(manto.P[:3] - antes)[:1], manto.P[:3] - antes])
        dobra.fracoes()
        manto.W = bl_molde.alisar_pesos(pesos_das_grades(manto.P, embaixo, manto.W), 2)
        dobra.W = np.stack([manto.W[0], manto.W[0], manto.W[1], manto.W[2]])
    else:
        assentar(m, em_cima, embaixo, vao)


def pesos_das_grades(P: np.ndarray, grades: list, reserva: np.ndarray, longe: float = .06) -> np.ndarray:
    """Os pesos do ponto mais perto destas grades; além de `longe`, ficam os de `reserva`."""
    pts = np.concatenate([g.P.reshape(-1, 3) for g in grades])
    W = np.concatenate([g.W.reshape(len(g.P) * g.P.shape[1], -1) for g in grades])
    perto = KDTree(len(pts))
    for i, q in enumerate(pts):
        perto.insert(q, i)
    perto.balance()
    saida = reserva.reshape(-1, reserva.shape[-1]).copy()
    for i, p in enumerate(P.reshape(-1, 3)):
        achados = [(j, d) for _, j, d in perto.find_n(p, 4) if d < longe]
        if achados:
            peso = np.array([1 / (d + .002) for _, d in achados])
            saida[i] = (peso[:, None] * W[[j for j, _ in achados]]).sum(0) / peso.sum()
    return saida.reshape(reserva.shape)


def costurar_a_cava(grades: list) -> None:
    """O primeiro anel da manga anda com o tronco, onde está costurado, e os dois seguintes fazem a passagem."""
    tronco = [g for g in grades if g.nome == "tronco"]
    for g in [g for g in grades if g.nome == "manga"] if tronco else []:
        do_tronco = pesos_das_grades(g.P[:3], tronco, g.W[:3])
        for i, quanto in enumerate((1, .5, .2)):
            g.W[i] = g.W[i] * (1 - quanto) + do_tronco[i] * quanto


def no_pano_de_baixo(p: np.ndarray, tronco) -> np.ndarray:
    """O lugar de cada ponto (em metros) no tronco da peça, para a camada colada nele dobrar igual a ele; a que se afasta
    (avental, abas) vai ficando com o próprio lugar."""
    if tronco is None:
        return p
    saida = p.copy()
    for i, q in enumerate(p):
        perto, _, _, d = tronco.find_nearest(Vector(q))
        quanto = 1 - float(suave(.03, .06, d))
        saida[i] = q + (np.array(perto) - q) * quanto
    return saida


def afundar_sob_as_faixas(m, grades: list, mais: float = .005) -> None:
    """Na saia, o pano debaixo da estola, do cinto e das pontas dele recua um pouco: as pregas furavam as faixas ao sentar."""
    faixas = superficie([g for g in grades if g.nome in ("estola", "cinto", "ponta")])
    if faixas is None:
        return
    for g in [g for g in grades if g.nome == "tronco"]:
        for p in g.P.reshape(-1, 3):                              # vista da própria grade: muda g.P
            if p[2] > m.z_cintura + .03:
                continue
            fora = (p - np.array(m.bvh.find_nearest(Vector(p))[0])) * [1, 1, 0]
            longe = np.linalg.norm(fora)
            fora /= max(longe, 1e-9)
            _, _, _, d = faixas.find_nearest(Vector(p))
            p -= fora * min(mais * float(suave(.03, .012, d)), max(longe - .006, 0))


def pesar_a_saia(m, k, grades: list, frente, curta: bool) -> None:
    """Do quadril para baixo todo pano usa a mesma conta de pesos (pesos.do_lugar, a da roupa de vila), no lugar da de cada
    molde: com contas diferentes, a coxa atravessava a barra da camisa e do casaco ao andar e ao sentar. `curta`: peça que acaba
    perto do joelho (casaco, avental) dobra mais embaixo, senão a barra se quebra no colo."""
    zq, colunas = k.m["juntas"]["quadril"][2], {b.name: i for i, b in enumerate(m.arm.data.bones)}
    tronco = superficie([g for g in grades if g.nome == "tronco"])
    for g in grades:
        p = g.P.reshape(-1, 3)
        p = (p if g.nome in ("tronco", "manga") else no_pano_de_baixo(p, tronco)) * frente * 100    # cm, nos eixos do corpo.py
        w = g.W.reshape(len(p), -1)
        dura = np.ptp(w, axis=0).max() < 1e-6                     # fivela, bolsa: um peso só, para não entortar
        if dura:
            p = np.repeat(p.mean(0, keepdims=True), len(p), 0)
        novo = np.zeros_like(w)
        for osso, q in pesos.do_lugar(p, k.m, saia=True, joelho=(-6, 12) if curta else (2, 20)).items():
            novo[:, colunas[osso]] = q
        mist = (1 - suave(zq + 7.5, zq + 14, p[:, 2]))[:, None]
        g.W = (w * (1 - mist) + novo * mist).reshape(g.W.shape)


def soltar_as_camadas(m, grades: list, cota: bool, mais: float = .007) -> None:
    """Do quadril para baixo, colete, couraça e estola ficam um pouco mais longe da camisa, e o dobro atrás: ao sentar, ela os
    furava. `cota`: a cota de malha também se afasta, a metade, porque as grevas são mais grossas que a calça. A camisa comum se
    afasta só atrás: ao sentar, a saia longa a furava."""
    for g in [g for g in grades if g.nome not in ("manga", "saia", "cos", "forro_manga")]:
        do_tronco = g.nome in ("tronco", "forro_barra")
        anda = mais / 2 if do_tronco else mais
        for q in g.P.reshape(-1, 3):                              # vista da própria grade: muda g.P
            if q[2] > m.z_quadril + .06:
                continue
            fora = (q - np.array(m.bvh.find_nearest(Vector(q))[0])) * [1, 1, 0]
            quanto = suave(m.z_quadril + .06, m.z_quadril - .02, q[2]) * (suave(0, .05, q[1]) + (cota or not do_tronco))
            q += fora / max(np.linalg.norm(fora), 1e-9) * anda * float(quanto)


def afundar_o_forro(grades: list, mais: float = .005) -> None:
    """O forro da barra fica mais para dentro: depois de enxugar, ele furava o pano em manchas."""
    for g in [g for g in grades if g.nome == "forro_barra"]:
        d = (g.P[1] - g.P[0]) * [1, 1, 0]
        g.P[1:] += d / np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-9) * mais


def tirar_o_coberto(m, grades: list) -> int:
    """Apaga o pedaço do tronco que outra camada (colete, couraça, avental, murça) tapa por todos os lados: são triângulos
    que ninguém vê e que atravessariam a camada de cima depois de enxugar. Na frente, só do quadril para cima: ao sentar, o
    pano dobra no colo e o buraco apareceria."""
    tiradas = 0
    dourada = (1 + 5 ** .5) / 2
    i = np.arange(48) + .5
    y = 1 - i / 48 * (1 - np.cos(np.radians(75)))                    # direções até 75° do "para fora"
    raio = np.sqrt(1 - y * y)
    cone = np.stack([raio * np.cos(2 * np.pi * i / dourada), raio * np.sin(2 * np.pi * i / dourada), y], 1)
    for g in [g for g in grades if g.nome == "tronco"]:
        bvh = superficie([o for o in grades if o is not g])
        if bvh is None:
            continue
        # Cantos, meios dos lados e centro de cada face: só pelos cantos, a face na beira da camada de cima ficava furada.
        finos = g.em(g.P, np.arange(2 * g.nl - 1)[:, None] / 2, np.arange(2 * g.nc - 1)[None] / 2)
        coberto = np.zeros(finos.shape[:2], dtype=bool)
        for a in range(coberto.shape[0]):
            for b in range(coberto.shape[1]):
                p = Vector(finos[a, b])
                if p.z < m.z_quadril + .02 and p.y < .03:
                    continue
                pele = m.bvh.find_nearest(p)[0]
                fora = np.array(p - pele)
                fora /= max(np.linalg.norm(fora), 1e-9)
                lado = np.cross(fora, [.3, .5, .81])
                lado /= max(np.linalg.norm(lado), 1e-9)
                eixos = np.stack([lado, np.cross(fora, lado), fora])
                coberto[a, b] = all(bvh.ray_cast(p, Vector(d), .10)[0] is not None for d in cone @ eixos)
        some = np.lib.stride_tricks.sliding_window_view(coberto, (3, 3))[::2, ::2].all((2, 3)) & g.faces
        g.faces = g.faces & ~some
        tiradas += int(some.sum())
    return tiradas


def assentar_o_cos(m, grades: list, folga: float = .004) -> None:
    """As grevas folgam mais no quadril que a calça da vila, e a saia e o gibão da vila passam rente a ela: o pano delas
    furava atrás. Do quadril para cima fica a folga da calça."""
    for g in [g for g in grades if g.nome in ("perna", "cos")]:
        for p in g.P.reshape(-1, 3):                              # vista da própria grade: muda g.P
            if p[2] < m.z_quadril - .06:
                continue
            perto = np.array(m.bvh.find_nearest(Vector(p))[0])
            longe = np.linalg.norm(p - perto)
            if longe > folga:
                p[:] = perto + (p - perto) * folga / longe


def consertar_o_uv(ob) -> None:
    """Ao juntar arestas na costura da manga, um triângulo pode ficar com um canto noutro pedaço da textura e virar um risco
    de outra cor. Esse canto passa para o meio dos outros dois."""
    me = ob.data
    uv, v = me.uv_layers.active.data, me.vertices
    cantos = [(p, [np.array(uv[i].uv) for i in p.loop_indices]) for p in me.polygons if len(p.loop_indices) == 3]
    lados = np.array([[np.linalg.norm(u[a] - u[a - 1]) for a in range(3)] for _, u in cantos])
    reais = np.array([[(v[p.vertices[a]].co - v[p.vertices[a - 1]].co).length for a in range(3)] for p, _ in cantos])
    estica = lados / np.maximum(reais, .002)
    ruins = np.nonzero(estica.max(1) > 6 * np.median(estica))[0]
    for n in ruins:
        p, u = cantos[n]
        fora = (int(lados[n].argmin()) + 1) % 3                   # o canto que não está no lado mais curto
        uv[p.loop_indices[fora]].uv = (u[fora - 1] + u[fora - 2]) / 2
    print("RESULTADO_UV", ob.name, len(ruins), "cantos fora do lugar", flush=True)


def enxugar(ob, teto: int) -> None:
    """Junta arestas até caber no teto de triângulos e volta a ficar com quatro ossos por ponto. Sem a opção de simetria do
    Decimate: com ela a malha saía furada nas costas."""
    n = sum(len(q.vertices) - 2 for q in ob.data.polygons)
    if n <= teto:
        return
    mod = ob.modifiers.new("enxugar", "DECIMATE")
    mod.ratio = teto / n
    mod.use_collapse_triangulate = True
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.modifier_move_to_index(modifier=mod.name, index=0)
    bpy.ops.object.modifier_apply(modifier=mod.name)
    ob.data.validate()
    consertar_o_uv(ob)
    for v in ob.data.vertices:
        donos = sorted(((g.group, g.weight) for g in v.groups), key=lambda x: -x[1])
        total = sum(w for _, w in donos[:4]) or 1.0
        for i, (grupo, w) in enumerate(donos):
            if i < 4 and w / total > .004:
                ob.vertex_groups[grupo].add([v.index], w / total, "REPLACE")
            else:
                ob.vertex_groups[grupo].remove([v.index])


def saia_de(v, k, tem_saia: bool):
    """Como Peca.quadril em roupa.py: de cada ponto de saia, o ponto da mesma coluna na altura do quadril (-1 = não é saia)."""
    quadril = np.full(len(v), -1)
    if not tem_saia:
        return quadril
    zq = k.m["juntas"]["quadril"][2]
    s = np.nonzero(v[:, 2] < zq + 3)[0]
    alto = s[v[s, 2] > zq - 4]
    if len(alto):
        ang = np.arctan2(v[:, 0], v[:, 1])
        dif = np.abs((ang[s][:, None] - ang[alto][None] + np.pi) % (2 * np.pi) - np.pi)
        quadril[s] = alto[dif.argmin(1)]
    return quadril


def zonas_de(t: dict, grades: list, lado: int) -> list[dict]:
    """Os retângulos da textura que recebem cor, contados de cima para baixo, como o Godot lê."""
    saida = []
    for alvo, opcao, padrao, nomes in PANOS[t["molde"]]:
        for g in grades:
            if g.nome in nomes and g.pintar:
                x, y, larg, alt = g.ret
                uv = [x / lado, 1 - (y + alt) / lado, (x + larg) / lado, 1 - y / lado]
                saida.append(dict(alvo=alvo, de=t.get("opcoes", {}).get(opcao, padrao), uv=[round(q, 4) for q in uv]))
    return saida


def fazer(bl, p, r, k, saida: Path, t: dict, bases: dict) -> None:
    nome = t["nome"]
    tipo = nome.split("_")[0]
    m = ManequimProprio(bl, p, r, k)
    arquivo, funcao = t["molde"].split(".")
    grades, telas, lado = getattr(importlib.import_module(f"bl_moldes_{arquivo}"), funcao)(m, t.get("opcoes", {}))
    # O material daqui já aparece dos dois lados: o avesso à parte só furava a frente do avental em manchas.
    grades = [g for g in grades if g.nome != "avental_dentro"]
    if tipo == "baixo" and t["molde"] not in SAIAS:
        assentar_o_cos(m, grades)
    elif t["molde"] in SOBRE_OUTRA:
        sobre_outra_roupa(m, t["molde"], grades)
    else:
        costurar_a_cava(grades)
        afundar_sob_as_faixas(m, grades)
        pesar_a_saia(m, k, grades, bl.FRENTE_NO_BLENDER, tipo == "cima")
        soltar_as_camadas(m, grades, t["molde"] == "armadura.couraca")
    afundar_o_forro(grades)
    por_cima_da_manga(m, grades)
    if tipo != "ombros":
        assentar(m, [g for g in grades if g.nome in PLACAS_DO_OMBRO], [g for g in grades if g.nome in SOB_AS_PLACAS], .006)
        seguir_as_placas(m, grades)
    tirar_o_coberto(m, grades)
    imagem = bl_pintura.montar_folha(telas, lado, nome)
    ob = bl_molde.montar_malha(m, nome, grades, lado, imagem)
    enxugar(ob, TETO[tipo])
    caminho = saida / f"{nome}.vrm"
    c.exportar_vrm(caminho, m.arm)
    limpar_vrm(caminho)
    d = ficha(caminho, p, [ob], ossos=len(m.arm.data.bones), encaixe=tipo, rotulo=t["rotulo"], procedencia="propria_costura",
              versao=medidas_corpo.VERSAO, molde=t["molde"], opcoes=t.get("opcoes", {}), zonas=zonas_de(t, grades, lado), **m.dados)
    ob.data.calc_loop_triangles()
    v = np.array([q.co for q in ob.data.vertices], dtype=float) * bl.FRENTE_NO_BLENDER * 100    # cm, nos eixos do corpo.py
    tri = np.array([q.vertices for q in ob.data.loop_triangles])[:, ::-1]
    # formas_corpo guarda as normais por número de pontos e de faces, e duas peças enxugadas podem empatar.
    k.__dict__.pop("viradas", None)
    # O que é preso à cabeça não anda com as formas do corpo: o corpo não tem cabeça, e a aba do chapéu pegava a dos ombros.
    cabeca = ob.vertex_groups.find(m.grupo("J_Bip_C_Head"))
    solto = np.array([1 - sum(g.weight for g in q.groups if g.group == cabeca) for q in ob.data.vertices]).clip(0, 1)
    (saida / "_formas" / f"{nome}.json").unlink(missing_ok=True)     # sem forma nenhuma, não sobra o de antes
    bl_corpo.formas_da_peca(caminho, p["sexo"], k, v, tri, saia_de(v, k, tipo in ("cima", "vestido") or t["molde"] in SAIAS), solto=solto)
    axila = ([.09, m.z_braco - .13], [m.x_ombro + .07, m.z_braco + .02]) if t["molde"] in SEM_AXILA else None
    mascara = bl_mascara.fazer(dict(base=str(saida / "corpo.vrm"), entrada=str(caminho), nome=nome, tipo=tipo, propria=True,
                                    folga=t.get("folga_mascara"), some=axila), bases)
    bl_corpo._gravar(saida / "_mascaras" / f"{nome}.json",
                     {q: mascara[q] for q in ("versao", "nome", "tapado", "movidos", "posicoes", "normais")})
    print("RESULTADO_ARQUIVO", nome, d["triangulos"], caminho.stat().st_size,
          f"esconde {100 * mascara['faces_escondidas'] / mascara['faces']:.0f}% da pele", flush=True)


def tudo(bl, p, r, saida: Path, pecas: str = "") -> None:
    lista = [t for t in json.loads(LISTA.read_text(encoding="utf-8"))["pecas"]
             if (q := DE_ADULTO.match(t["nome"])) and q.group(2) == p["sexo"] and not t.get("infantil")]
    if pecas:
        pedidas = set(pecas.split(","))
        fora = {n for n in pedidas if not DE_ADULTO.match(n)}
        lista = [t for t in lista if t["nome"] in pedidas]
        if fora:
            raise RuntimeError(f"não são peças de adulto de 51 a 59: {sorted(fora)}")
    if not (saida / "corpo.vrm").exists():
        raise RuntimeError(f"falta {saida / 'corpo.vrm'}: gere o corpo antes (gerar.py sem --so)")
    k = bl_corpo.novo_corpo(p, r)
    bases: dict = {}
    for t in lista:
        fazer(bl, p, r, k, saida, t, bases)
