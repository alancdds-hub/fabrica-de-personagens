"""A criança da base própria dentro do Blender: corpo_infantil.vrm e as roupas infantis (71 em diante) de ../pecas_proprias.json.
Quem chama é bl_exportar.tudo (gerar.py, inteiro ou com --so infantil). Os números estão em corpo_infantil.py.

O corpo traz só o que a roupa deixa ver, com o rosto dentro do mesmo arquivo. As roupas são cortadas pelos moldes de
../bl_moldes_infantil.py no boneco liso de ../bl_infantil.py, que só existe na memória. Nada daqui tem formas de corpo.
"""
from __future__ import annotations

import json
import re
from pathlib import Path

import numpy as np
from mathutils import Vector

import bl_comum as c
import bl_corpo
import bl_infantil
import bl_mascara
import bl_molde
import bl_moldes_infantil
import bl_pintura
import corpo_infantil
import rosto
from bl_exportar import ficha, limpar_vrm
from bl_recostura import LISTA, ManequimProprio, enxugar, nome_no_molde, zonas_de

INFANTIS = re.compile(r"^(vestido|cima|baixo|calcado)_([fm])7[1-9]$")
# Triângulos por peça. A calça (4.160) sai inteira: enxugada, a grade dela repetia desenhos de ligação que a conferência de
# origem conhece do VRoid, e a peça não passava.
TETO = {"vestido": 6500, "cima": 5400, "baixo": 4200, "calcado": 3200}
CORPO = "corpo_infantil"


def esqueleto(bl, p, r, k):
    """Os 54 ossos de sempre, com os mesmos eixos, nas medidas de criança. O olho é do rosto, e por isso muda um pouco de lugar."""
    na_cabeca = lambda v: (np.asarray(v, float) - [0, p["avanco"], p["altura_do_queixo"]]) / p["escala"]
    return bl.armar(p, r, {o: (pai, na_cabeca(a), na_cabeca(b)) for o, (pai, a, b) in corpo_infantil.juntas(k).items()})


def fazer_corpo(bl, p, r, k, saida: Path) -> Path:
    c.cena_vazia()
    arm = esqueleto(bl, p, r, k)
    pele = bl_corpo.objeto("Corpo", k.v, k.tri, k.uvt, np.zeros(len(k.tri), int), k.normais(), [bl_corpo.material_da_pele(bl, p)], arm)
    bl_corpo.pesar(pele, k.pesos())
    cabeca, partes = bl.montar_rosto(p, r, arm)
    bl.formas_no_rosto(cabeca, p, r, partes)
    caminho = saida / f"{CORPO}.vrm"
    c.exportar_vrm(caminho, arm)
    limpar_vrm(caminho)
    d = ficha(caminho, p, [pele, cabeca], ossos=len(arm.data.bones), encaixe="corpo", infantil=True, versao=corpo_infantil.VERSAO, base="corpo.vrm",
              cabeca=p["escala"], ossos_do_adulto=[], formas=[q.name for q in cabeca.data.shape_keys.key_blocks[1:]],
              limite_do_olhar=rosto.LIMITE_DO_OLHAR, cores=p["cores"], notas=["só cabeça, pescoço, mãos, antebraços e canelas: o resto é a roupa infantil"])
    print("RESULTADO_ARQUIVO", CORPO, d["triangulos"], len(d["formas"]), "expressões", caminho.stat().st_size, flush=True)
    return caminho


class Manequim(bl_infantil.ManequimInfantil):
    """O boneco liso de costura no nosso esqueleto."""
    grupo, material = ManequimProprio.grupo, ManequimProprio.material

    def __init__(self, bl, p, r, k):
        # Não chama o __init__ do pai: ele importa um .vrm, e aqui nada é importado.
        c.cena_vazia()
        self.bl, self.dados = bl, {}
        self.arm = esqueleto(bl, p, r, k)
        ossos = self.arm.data.bones
        self.ossos = [nome_no_molde(b.name) for b in ossos]
        self._nosso = {n: b.name for n, b in zip(self.ossos, ossos)}
        self.cab = {n.replace("J_Bip_", ""): np.array(b.head_local) for n, b in zip(self.ossos, ossos)}
        self.tubos()
        cabeca = bl.montar_rosto(p, r, None)[0]
        cabeca.data.calc_loop_triangles()
        self.PR = np.array([v.co for v in cabeca.data.vertices], dtype=float)
        faces = [tuple(t.vertices) for t in cabeca.data.loop_triangles]
        c.apagar_objeto(cabeca)
        self.medir(faces)
        self.de_crianca()


def assentar_a_calca(m, grades: list) -> None:
    """Debaixo da blusa a calça fica mais justa: depois de enxugar, o pano dela furava a barra da blusa no quadril."""
    for g in grades:
        for p in g.P.reshape(-1, 3):                              # vista da própria grade: muda g.P
            if p[2] < .54:
                continue
            perto = np.array(m.bvh.find_nearest(Vector(p))[0])
            longe, folga = np.linalg.norm(p - perto), np.interp(p[2], [.54, .58, .72], [.012, .006, .005])
            if longe > folga:
                p[:] = perto + (p - perto) * folga / longe


def fazer_roupa(bl, p, r, k, saida: Path, t: dict, bases: dict) -> None:
    nome = t["nome"]
    tipo = nome.split("_")[0]
    m = Manequim(bl, p, r, k)
    grades, telas, lado = getattr(bl_moldes_infantil, t["molde"].removeprefix("infantil."))(m, t.get("opcoes", {}))
    if tipo == "baixo":
        assentar_a_calca(m, grades)
    ob = bl_molde.montar_malha(m, nome, grades, lado, bl_pintura.montar_folha(telas, lado, nome))
    enxugar(ob, TETO[tipo])
    caminho = saida / f"{nome}.vrm"
    c.exportar_vrm(caminho, m.arm)
    limpar_vrm(caminho)
    d = ficha(caminho, p, [ob], ossos=len(m.arm.data.bones), encaixe=tipo, rotulo=t["rotulo"], procedencia="propria_costura", versao=corpo_infantil.VERSAO,
              infantil=True, base=f"{CORPO}.vrm", molde=t["molde"], opcoes=t.get("opcoes", {}), zonas=zonas_de(t, grades, lado), **m.dados)
    (saida / "_formas" / f"{nome}.json").unlink(missing_ok=True)          # roupa de criança não tem forma nenhuma
    mascara = bl_mascara.fazer(dict(base=str(saida / f"{CORPO}.vrm"), entrada=str(caminho), nome=nome, tipo=tipo, propria=True,
                                    folga=t.get("folga_mascara")), bases)
    bl_corpo._gravar(saida / "_mascaras" / f"{nome}.json", {q: mascara[q] for q in ("versao", "nome", "tapado", "movidos", "posicoes", "normais")})
    print("RESULTADO_ARQUIVO", nome, d["triangulos"], caminho.stat().st_size,
          f"esconde {100 * mascara['faces_escondidas'] / mascara['faces']:.0f}% da pele", flush=True)


def tudo(bl, sexo: str, saida: Path, pecas: str = "") -> None:
    """O corpo e as roupas; com `pecas`, só essas, sobre o corpo que já está na pasta."""
    lista = [t for t in json.loads(LISTA.read_text(encoding="utf-8"))["pecas"] if t.get("infantil")]
    for t in lista:
        if not INFANTIS.match(t["nome"]) or not t["molde"].startswith("infantil."):
            raise RuntimeError(f"peça infantil com número ou molde de adulto: {t['nome']}")
    lista = [t for t in lista if INFANTIS.match(t["nome"]).group(2) == sexo]
    p = corpo_infantil.pessoa(sexo)
    r, k = rosto.Rosto(p), corpo_infantil.Membros()
    if pecas:
        pedidas = set(pecas.split(","))
        if fora := {n for n in pedidas if not INFANTIS.match(n)}:
            raise RuntimeError(f"não são peças infantis de 71 a 79: {sorted(fora)}")
        lista = [t for t in lista if t["nome"] in pedidas]
        if not (saida / f"{CORPO}.vrm").exists():
            raise RuntimeError(f"falta {saida / CORPO}.vrm: rode --so infantil sem --pecas")
    else:
        fazer_corpo(bl, p, r, k, saida)
    bases: dict = {}
    for t in lista:
        fazer_roupa(bl, p, r, k, saida, t, bases)
