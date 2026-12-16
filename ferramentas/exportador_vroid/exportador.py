"""Exportador automático de peças do VRoid Studio 2.17 (Windows).

Clica sozinho no VRoid: escolhe cada preset da lista aberta (cabelo ou roupa),
exporta em VRM 1.0 com as regras de docs/F1_REGRAS_EXPORTACAO.md, confere o arquivo
e passa para o próximo. Para na hora com ESC ou jogando o mouse num canto da tela.

Uso rápido (ver README.md):
    python exportador.py exportar --sexo f --tipo cabelo --teste
    python exportador.py exportar --sexo m --tipo roupa --grupo tops
    python exportador.py capturar export_fechar     (refazer uma imagem de referência)
    python exportador.py print                      (só tira um print da tela)
"""

from __future__ import annotations

import argparse
import json
import re
import sys
import time
from datetime import datetime
from pathlib import Path

import cv2
import numpy as np

import vroid_ui as ui
from verificar_vrm import resumo, verificar

PASTA = Path(__file__).resolve().parent
RAIZ = PASTA.parent.parent
PERSONAGENS = RAIZ / "personagens"
PASTA_ESTADO = PASTA / "estado"
PASTA_CAPTURAS = PASTA / "capturas"

SEXOS = {"f": "female", "m": "male"}
# tipo de peça -> (pasta dentro de personagens/<sexo>/, prefixo do nome do arquivo)
TIPOS = {
    "cabelo": ("cabelos", "cabelo"),
    "roupa": ("roupas", "roupa"),
    "cima": ("roupas", "cima"),         # Tops
    "baixo": ("roupas", "baixo"),       # Bottoms
    "vestido": ("roupas", "vestido"),   # Dresses
    "calcado": ("roupas", "calcado"),   # Shoes
    "conjunto": ("roupas", "conjunto"), # Whole Sets
    "acessorio": ("acessorios", "acessorio"),
}
GRUPO_PADRAO = {"cabelo": "Hairstyle Sets"}
ANTIGOS = {"cabelo": ("cabelos", "cabelo{s}"), "roupa": ("comum", "conjunto{s}")}  # nomes de antes do padrão
ARQ_LOTE = PASTA / "lote_inicial.json"


def log(msg: str) -> None:
    linha = f"[{datetime.now():%H:%M:%S}] {msg}"
    print(linha, flush=True)
    PASTA_CAPTURAS.mkdir(parents=True, exist_ok=True)
    with open(PASTA_CAPTURAS / "log.txt", "a", encoding="utf-8") as f:
        f.write(linha + "\n")


def slug(txt: str) -> str:
    return re.sub(r"[^a-z0-9]+", "_", txt.lower()).strip("_") or "lista"


# =============================================================== lista de presets (grade)
class ListaPerdida(RuntimeError):
    """A medida da rolagem falhou (tela atrapalhada): volta ao topo e recomeça."""


class Grade:
    """A grade de miniaturas do painel esquerdo do VRoid, com rolagem medida por imagem."""

    def __init__(self, mao: ui.Mao):
        self.mao = mao
        self.vroid = mao.vroid
        x0, y0, x1, y1 = self.vroid.retangulo()
        baixo = y1 - 85
        a = ui.procurar(mao.refs, "buscar_mais", regiao=(x0, y1 - 160, x0 + 320, y1))
        if a:
            baixo = a.y - 4
        self.painel = (x0 + 50, y0 + 49, x0 + 296, baixo)
        self.colunas: list[int] = []
        self.y0 = 0          # topo da 1ª linha (em tela) com a lista no topo
        self.passo = 0       # distância entre linhas
        self.larg = self.alt = 0
        self.topo_visivel = 0
        self.deslocamento = 0  # quanto a lista já rolou para baixo, em pixels
        self.px_clique = 50    # quanto um clique da rodinha rola (medido na calibração)

    # ---------------------------------------------------------- detecção
    def celulas(self) -> list[tuple[int, int, int, int]]:
        """Miniaturas visíveis: (x, y, w, h) em tela. Miniaturas são claras sobre fundo escuro."""
        px, py, qx, qy = self.painel
        img = ui.capturar(self.painel)
        cinza = cv2.cvtColor(img, cv2.COLOR_BGR2GRAY)
        masc = (cinza > 120).astype(np.uint8)
        masc = cv2.morphologyEx(masc, cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8))
        n, _, st, _ = cv2.connectedComponentsWithStats(masc)
        res = []
        for x, y, w, h, area in st[1:]:
            if 60 <= w <= 160 and 30 <= h <= 200 and area > 0.3 * w * h:
                res.append((int(x + px), int(y + py), int(w), int(h)))
        return sorted(res, key=lambda c: (c[1], c[0]))

    def _ocupada(self, tela: np.ndarray, x: int, y: int) -> bool:
        """A vaga da grade tem miniatura? (miniaturas têm fundo claro; o painel é escuro)"""
        cinza = cv2.cvtColor(tela[y:y + self.alt, x:x + self.larg], cv2.COLOR_BGR2GRAY)
        return cinza.size > 0 and float(np.mean(cinza > 120)) > 0.12

    def vagas_visiveis(self, tela: np.ndarray | None = None) -> list[tuple[int, tuple[int, int, int, int]]]:
        """(índice, retângulo) das miniaturas inteiras na tela, pela geometria calibrada da grade."""
        if tela is None:
            tela = ui.capturar()
        res = []
        lin0 = max(0, (self.topo_visivel - self.y0 + self.deslocamento) // self.passo - 1)
        for lin in range(lin0, lin0 + 8):
            for col, x in enumerate(self.colunas):
                i = lin * len(self.colunas) + col
                _, y = self._pos(i)
                if y >= self.topo_visivel and y + self.alt <= self.painel[3] and self._ocupada(tela, x, y):
                    res.append((i, (x, y, self.larg, self.alt)))
        return res

    def selecionada(self) -> tuple[int, int, int, int] | None:
        """A miniatura com borda azul (item escolhido), se estiver visível."""
        tela = ui.capturar()
        def tem_linha_azul(faixa: np.ndarray) -> bool:
            return any(np.mean((l[:, 0] > 170) & (l[:, 2] < 110)) > 0.6 for l in faixa.astype(int))

        for _, (x, y, w, h) in self.vagas_visiveis(tela):
            # a borda azul contorna a miniatura pelos 4 lados (uma peça azul encostada numa borda não engana)
            lados = (tela[max(0, y - 6):y + 1, x + 15:x + w - 15],                         # em cima
                     tela[y + h - 1:y + h + 6, x + 15:x + w - 15],                         # embaixo
                     tela[y + 15:y + h - 15, max(0, x - 6):x + 1].transpose(1, 0, 2),      # esquerda
                     tela[y + 15:y + h - 15, x + w - 1:x + w + 6].transpose(1, 0, 2))      # direita
            if all(tem_linha_azul(f) for f in lados):
                return (x, y, w, h)
        return None

    # ---------------------------------------------------------- rolagem
    def _ponto_rolagem(self) -> tuple[int, int]:
        px, py, qx, qy = self.painel
        if len(self.colunas) >= 2:
            x = (self.colunas[0] + self.larg + self.colunas[1]) // 2
        else:
            x = qx - 8
        return x, (py + qy) // 2

    def _esperar_livre(self) -> None:
        """VRoid na frente e nenhuma outra janela (Godot, notificação) por cima da lista."""
        ui.garantir_vroid(self.painel)

    def _rolar_medindo(self, passos: int) -> int:
        """Rola e mede quantos pixels a lista andou (comparando prints). Positivo = desceu."""
        px, py, qx, qy = self.painel
        regiao = (px, self.topo_visivel, qx - 12, qy)
        self._esperar_livre()
        antes = cv2.cvtColor(ui.capturar(regiao), cv2.COLOR_BGR2GRAY)
        marca = ui.voltas()
        x, y = self._ponto_rolagem()
        self.mao.rolar(x, y, passos)
        ui.esperar_estavel(regiao, tempo_max=4, quieto=0.25)
        self._esperar_livre()
        depois = cv2.cvtColor(ui.capturar(regiao), cv2.COLOR_BGR2GRAY)
        if ui.voltas() != marca:
            ui.esperar_estavel(regiao, tempo_max=4, quieto=0.25)  # o VRoid voltou: espera a lista assentar
            depois = cv2.cvtColor(ui.capturar(regiao), cv2.COLOR_BGR2GRAY)
        H = antes.shape[0]
        alt_faixa = min(240, H // 2)
        y_faixa = H - alt_faixa - 4 if passos > 0 else 4
        faixa = antes[y_faixa:y_faixa + alt_faixa]
        r = cv2.matchTemplate(depois, faixa, cv2.TM_CCOEFF_NORMED)
        _, nota, _, (_, y_novo) = cv2.minMaxLoc(r)
        if nota < 0.8:
            raise ListaPerdida(f"Não consegui medir a rolagem da lista (nota {nota:.2f}).")
        return y_faixa - y_novo

    def ao_topo(self) -> None:
        px, py, qx, qy = self.painel
        x, y = self._ponto_rolagem()
        cliques = -(self.deslocamento // max(1, self.px_clique) + 10) if self.deslocamento > 0 else -200
        for tentativa in range(3):
            self.mao.rolar(x, y, cliques)  # sobe tudo de uma vez...
            ui.esperar_estavel((px, py, qx, qy), tempo_max=5, quieto=0.4)
            try:
                if self._rolar_medindo(-2) == 0:  # ...e confere que não sobe mais
                    break
            except ListaPerdida:
                pass
        self.deslocamento = 0

    # ---------------------------------------------------------- calibração
    def calibrar(self) -> None:
        """Rola até o topo e mede colunas, tamanho e espaçamento das miniaturas."""
        self.mao.afastar()
        # primeira medida grosseira (antes de saber as colunas)
        px, py, qx, qy = self.painel
        self.topo_visivel = py
        self.ao_topo()
        cel = self.celulas()
        if len(cel) < 3:
            raise ui.ErroPasso("Não achei as miniaturas de presets no painel esquerdo. A lista está aberta?")
        self.alt = max(c[3] for c in cel)
        self.larg = int(np.median([c[2] for c in cel]))
        cheias = [c for c in cel if c[3] >= self.alt - 4]
        linhas: list[int] = []
        for c in cheias:
            if not linhas or c[1] - linhas[-1] > 10:
                linhas.append(c[1])
        if len(linhas) < 2:
            raise RuntimeError("Preciso ver pelo menos 2 linhas inteiras de miniaturas para calibrar.")
        self.y0, self.passo = linhas[0], linhas[1] - linhas[0]
        xs = sorted(c[0] for c in cheias if abs(c[1] - linhas[0]) <= 10)
        self.colunas = []
        for x in xs:
            if not self.colunas or x - self.colunas[-1] > 20:
                self.colunas.append(x)
        self.topo_visivel = self.y0 - 6
        # quanto rola um clique da rodinha (no VRoid 2.17 é sempre igual: 50 px)
        try:
            k = self._rolar_medindo(1)
            if k > 0:
                self.px_clique = k
                self._rolar_medindo(-1)
        except ListaPerdida:
            self.ao_topo()
        log(f"Lista calibrada: {len(self.colunas)} colunas, miniatura {self.larg}x{self.alt}, linhas a cada {self.passo}px.")

    # ---------------------------------------------------------- ir até um item
    def _pos(self, i: int) -> tuple[int, int]:
        lin, col = divmod(i, len(self.colunas))
        return self.colunas[col], self.y0 + lin * self.passo - self.deslocamento

    def ir_para(self, i: int) -> tuple[int, int, int, int] | None:
        """Rola até o item i ficar inteiro na tela. Devolve a miniatura ou None (fim da lista)."""
        baixo = self.painel[3]
        # salto direto: põe a linha do item perto do fim da área visível com um único movimento
        lin = i // len(self.colunas)
        alvo = self.y0 + lin * self.passo + self.alt - (baixo - 25)
        if alvo <= 0 < self.deslocamento:
            self.ao_topo()
        elif alvo > 0 and abs(alvo - self.deslocamento) > 300:
            n = round((alvo - self.deslocamento) / self.px_clique)
            x, y = self._ponto_rolagem()
            self.mao.rolar(x, y, n)
            ui.esperar_estavel(self.painel, tempo_max=4, quieto=0.25)
            self.deslocamento += n * self.px_clique
            if n > 0:
                # se bateu no fim da lista, a conta não vale: confere rolando mais um clique
                try:
                    extra = self._rolar_medindo(1)
                except ListaPerdida:
                    extra = 0
                if extra == 0:
                    self.ao_topo()
                else:
                    self.deslocamento += extra
            self._ajustar()
        for _ in range(80):
            x, y = self._pos(i)
            if y < self.topo_visivel + 2:
                passos = -max(1, min(4, (self.topo_visivel - y) // 60 + 1))
            elif y + self.alt > baixo - 2:
                passos = max(1, min(4, (y + self.alt - baixo) // 60 + 1))
            else:
                break
            try:
                andou = self._rolar_medindo(passos)
            except ListaPerdida:
                log("  (perdi a posição da lista; voltando ao topo)")
                self.ao_topo()
                continue
            if andou == 0 and passos > 0:
                return None  # chegou ao fim e o item não existe
            self.deslocamento += andou
        ui.esperar_estavel(self.painel, tempo_max=3, quieto=0.3)
        self._ajustar()
        x, y = self._pos(i)
        if y < self.topo_visivel or y + self.alt > baixo or not self._ocupada(ui.capturar(), x, y):
            return None
        return (x, y, self.larg, self.alt)

    def _ajustar(self) -> None:
        """Corrige pequenos erros da rolagem medida usando as miniaturas claras visíveis."""
        difs = []
        for c in self.celulas():
            if c[3] < self.alt - 6:
                continue
            lin = round((c[1] - self.y0 + self.deslocamento) / self.passo)
            esperado = self.y0 + lin * self.passo - self.deslocamento
            if abs(esperado - c[1]) <= 70:  # menos de meia linha: dá para saber qual linha é
                difs.append(esperado - c[1])
        if difs:
            self.deslocamento += int(np.median(difs))

    def indice_de(self, cel) -> int:
        """Número do preset de uma miniatura visível."""
        x, y = cel[0], cel[1]
        lin = round((y - self.y0 + self.deslocamento) / self.passo)
        col = min(range(len(self.colunas)), key=lambda k: abs(self.colunas[k] - x))
        return lin * len(self.colunas) + col

    def achar_selecionado(self) -> int | None:
        """Percorre a lista do topo ao fim procurando o item escolhido (borda azul)."""
        self.ao_topo()
        self.mao.afastar()
        for _ in range(60):
            sel = self.selecionada()
            if sel:
                return self.indice_de(sel)
            try:
                andou = self._rolar_medindo(4)  # 4 cliques = 200 px: ainda dá para medir
            except ListaPerdida:
                self.ao_topo()  # recomeça a busca do topo
                continue
            if andou == 0:
                break
            self.deslocamento += andou
            self._ajustar()
        self.ao_topo()
        return None

    def miniaturas(self, limite: int = 150) -> list[tuple[int, np.ndarray]]:
        """Recorta a miniatura de cada preset da lista (para o catálogo)."""
        res = []
        i = 0
        while i < limite:
            cel = self.ir_para(i)
            if cel is None:
                break
            x, y, w, h = cel
            res.append((i, ui.capturar((x, y, x + w, y + h))))
            i += 1
        self.ao_topo()
        return res

    def ressincronizar(self, i: int) -> None:
        """Depois de voltar da exportação: acha o item escolhido (borda azul) e acerta a rolagem."""
        self.mao.afastar()
        sel = self.selecionada()
        x, y = self._pos(i)
        if sel and abs(sel[0] - x) <= 12 and abs(sel[1] - y) <= 30:
            self.deslocamento += y - sel[1]
        else:
            try:
                no_topo = self._rolar_medindo(-2) == 0
            except ListaPerdida:
                no_topo = False
            if no_topo:
                self.deslocamento = 0  # o VRoid voltou a lista para o topo
            else:
                self.ao_topo()


# =============================================================== o exportador
class Contexto:
    """O que é comum a todas as listas de uma rodada: a janela do VRoid, as imagens e a 'mão'."""

    def __init__(self):
        self.vroid = ui.VRoid.achar()
        self.refs = ui.Referencias()
        self.mao = ui.Mao(self.vroid, self.refs)
        self.reducoes_conferidas = False  # o VRoid guarda as opções Reduce: confere só na 1ª peça


class Exportador:
    def __init__(self, args, ctx: Contexto | None = None):
        self.args = args
        self.ctx = ctx or Contexto()
        self.vroid = self.ctx.vroid
        self.refs = self.ctx.refs
        self.mao = self.ctx.mao
        self.sexo = args.sexo
        self.tipo = args.tipo
        self.grupo = args.grupo or GRUPO_PADRAO.get(args.tipo) or args.tipo
        pasta, prefixo = TIPOS[self.tipo]
        self.pasta = PERSONAGENS / SEXOS[self.sexo] / pasta
        self.prefixo = f"{prefixo}_{self.sexo}"
        self.arq_estado = PASTA_ESTADO / f"{self.sexo}_{self.tipo}_{slug(self.grupo)}.json"
        self.estado = self._ler_estado()
        self.grade: Grade | None = None
        self.ancora: np.ndarray | None = None

    # ---------------------------------------------------------- estado / nomes
    def _ler_estado(self) -> dict:
        if self.arq_estado.exists():
            return json.loads(self.arq_estado.read_text(encoding="utf-8"))
        return {"grupo": self.grupo, "feitos": {}, "em_andamento": None}

    def _gravar_estado(self) -> None:
        PASTA_ESTADO.mkdir(parents=True, exist_ok=True)
        self.arq_estado.write_text(json.dumps(self.estado, ensure_ascii=False, indent=1), encoding="utf-8")

    def numeros_usados(self) -> set[int]:
        usados = set()
        if self.pasta.exists():
            for f in self.pasta.iterdir():
                m = re.match(rf"{self.prefixo}(\d+)\.", f.name)
                if m:
                    usados.add(int(m.group(1)))
        # arquivos com o nome antigo (cabelof2.vrm, conjuntom1.vrm...) reservam o número deles
        sub, antigo = ANTIGOS.get(self.tipo, ("", ""))
        pasta_antiga = PERSONAGENS / SEXOS[self.sexo] / sub
        if antigo and pasta_antiga.exists():
            for f in pasta_antiga.iterdir():
                m = re.fullmatch(antigo.format(s=self.sexo) + r"(\d+)\.vrm", f.name)
                if m:
                    usados.add(int(m.group(1)))
        for nome in self.estado["feitos"].values():
            usados.add(int(nome[len(self.prefixo):]))
        return usados

    def proximo_nome(self) -> str:
        usados = self.numeros_usados()
        n = 1
        while n in usados:
            n += 1
        return f"{self.prefixo}{n:02d}"

    # ---------------------------------------------------------- telas
    def _regiao_editor_esq(self):
        x0, y0, x1, y1 = self.vroid.retangulo()
        # só o título da lista: abaixo de y0+92 entram a barra de rolagem e a ponta das miniaturas roladas
        return (x0 + 50, y0 + 60, x0 + 280, y0 + 90)

    def guardar_ancora(self) -> None:
        """Guarda o título da lista (ex.: 'Hairstyle Sets') para conferir que ela não mudou."""
        self.ancora = ui.capturar(self._regiao_editor_esq())

    def conferir_ancora(self) -> None:
        # logo depois da exportação o VRoid ainda está redesenhando a tela: confere por até 8 s antes de desistir
        fim = time.time() + 8
        while True:
            img = ui.capturar(self._regiao_editor_esq())
            nota = cv2.matchTemplate(img, self.ancora, cv2.TM_CCOEFF_NORMED).max()
            if nota >= 0.9:
                return
            if time.time() > fim:
                raise RuntimeError(f"A lista aberta no VRoid mudou (aba ou categoria diferente; nota {nota:.2f}). "
                                   "Volte para a lista certa.")
            ui.esperar(0.3)

    def viewport(self) -> tuple[int, int, int, int]:
        x0, y0, x1, y1 = self.vroid.retangulo()
        return (x0 + 300, y0 + 52, x1 - 300, y1 - 40)

    def no_editor(self) -> bool:
        return ui.procurar(self.refs, "editor_exportar") is not None

    def ve(self, nome: str, regiao=None, limiar: float = 0.85) -> bool:
        """A referência está na tela agora? (print novo)"""
        return ui.procurar(self.refs, nome, regiao=regiao, limiar=limiar) is not None

    def garantir_editor(self) -> None:
        self.vroid.trazer_para_frente()
        self.mao.afastar()
        if self.no_editor():
            return
        if self.ve("export_titulo"):
            self.mao.passo("fechar a tela Export as VRM", "export_fechar", conferir=self.no_editor, espera_max=15)
            return
        raise ui.ErroPasso("Não estou no editor do VRoid nem na tela Export as VRM. Volte o VRoid para a lista de presets.")

    # ---------------------------------------------------------- passos de uma peça
    def escolher(self, i: int, cel) -> None:
        vp = self.viewport()
        antes = ui.capturar(vp)
        x, y, w, h = cel

        def marcado() -> bool:
            self.mao.afastar()
            sel = self.grade.selecionada()
            return bool(sel) and self.grade.indice_de(sel) == i

        if marcado():
            return  # já era o item escolhido: o modelo não vai mudar
        self.mao.passo(f"escolher o preset {i}", lambda: (x + w // 2, y + h // 2), conferir=marcado, espera_max=10)
        # espera o modelo mudar (pode baixar o item) e depois parar de mudar
        fps = (0, vp[3] - vp[1] - 30, 260, vp[3] - vp[1])
        fim = time.time() + 15
        while time.time() < fim:
            d = cv2.absdiff(cv2.cvtColor(ui.capturar(vp), cv2.COLOR_BGR2GRAY), cv2.cvtColor(antes, cv2.COLOR_BGR2GRAY))
            d[fps[1]:, :fps[2]] = 0
            if np.mean(d > 12) > 0.002:
                break
            ui.esperar(0.15)
        if not ui.esperar_estavel(vp, tempo_max=120, quieto=1.0, ignorar=[fps]):
            raise ui.ErroPasso("O modelo não parou de mudar depois de escolher o preset.")

    def salvar_previa(self, nome: str) -> Path:
        """Print da área 3D. Antes confere que nenhuma janela (ex.: notificação) está por cima."""
        arq = self.pasta / f"{nome}.png"
        vp = self.viewport()
        if ui.garantir_vroid(vp):
            ui.esperar_estavel(vp, tempo_max=10, quieto=0.5)
        ui.salvar_png(ui.capturar(vp), arq)  # capturar() confere de novo que nada cobre a área 3D
        return arq

    def salvar_vroid(self, nome: str) -> bool:
        """Menu ≡ → Save As → caminho. Só roda se existir a referência 'menu_salvar_como'."""
        if not (self.refs.pasta / "menu_salvar_como.png").exists():
            log("Aviso: sem a referência 'menu_salvar_como'; o .vroid desta peça não foi salvo.")
            return False
        arq = self.pasta / f"{nome}.vroid"
        self.mao.passo("abrir o menu ≡", "editor_menu", conferir=lambda: self.ve("menu_salvar_como"), espera_max=5)
        self.mao.passo("Save As", "menu_salvar_como", conferir=lambda: self.vroid.janela_salvar() is not None,
                       espera_max=20)
        ui.esperar(0.3)
        ui.preencher_janela_salvar(self.vroid.janela_salvar(), str(arq))
        fim = time.time() + 120
        while time.time() < fim and not (arq.exists() and nome in self.vroid.titulo()):
            ui.esperar(0.2)
        if not arq.exists():
            raise ui.ErroPasso(f"O VRoid não salvou {arq.name}.")
        ui.esperar(0.3)
        return True

    def _esperar_janela_salvar(self, tempo: float) -> int:
        fim = time.time() + tempo
        while time.time() < fim:
            d = self.vroid.janela_salvar()
            if d:
                ui.esperar(0.4)
                return d
            ui.esperar(0.2)
        raise ui.ErroPasso("A janela 'Salvar' do Windows não abriu.")

    def abrir_exportacao(self) -> None:
        def fechar_menu_solto():
            # se o menu de exportar ficou aberto de uma tentativa anterior, o próximo passo cuida dele
            if not self.no_editor() and not self.ve("menu_exportar_vrm"):
                self.garantir_editor()

        self.mao.passo("abrir o menu de exportar", "editor_exportar",
                       conferir=lambda: self.ve("menu_exportar_vrm"), espera_max=4,
                       ja_feito=lambda: self.ve("menu_exportar_vrm"), preparar=fechar_menu_solto)
        self.mao.passo("Export as VRM", "menu_exportar_vrm", conferir=lambda: self.ve("export_titulo"), espera_max=20)

    # ---- painel direito da tela Export as VRM
    def _painel(self):
        x0, y0, x1, y1 = self.vroid.retangulo()
        return (x1 - 300, y0, x1, y1)

    def _setas_abertas(self):
        """Seções Reduce abertas (setinha ˅), de cima para baixo."""
        px, py, qx, qy = self._painel()
        tela = ui.capturar()
        achadas = []
        regiao = (px, py, px + 50, qy)
        img = tela[regiao[1]:regiao[3], regiao[0]:regiao[2]]
        mod = cv2.cvtColor(self.refs.imagem("chevron_aberto"), cv2.COLOR_BGR2GRAY)
        r = cv2.matchTemplate(cv2.cvtColor(img, cv2.COLOR_BGR2GRAY), mod, cv2.TM_CCOEFF_NORMED)
        ys, xs = np.where(r >= 0.85)
        for y, x in sorted(zip(ys, xs)):
            if not achadas or y - achadas[-1][1] > 10:
                achadas.append((int(x + regiao[0]), int(y + regiao[1])))
        return achadas

    def fechar_paineis(self) -> None:
        """Fecha toda seção Reduce aberta (senão o botão Export desce e fica cortado)."""
        for _ in range(4):
            self.mao.afastar()
            abertas = self._setas_abertas()
            if not abertas:
                return
            sx, sy = abertas[0]
            dx, dy = self.refs.clique("chevron_aberto")

            def fechou(sx=sx, sy=sy) -> bool:
                self.mao.afastar()
                return all(abs(y - sy) > 10 for _, y in self._setas_abertas())

            self.mao.passo("fechar painel Reduce aberto", lambda: (sx + dx, sy + dy), conferir=fechou, espera_max=3)
        if self._setas_abertas():
            raise ui.ErroPasso("Não consegui fechar os painéis Reduce.")

    def _caixa(self, nome: str, marcada: bool) -> None:
        """Deixa uma caixinha (checkbox) marcada ou desmarcada."""
        def certo() -> bool:
            self.mao.afastar()
            a = ui.procurar(self.refs, nome)
            return bool(a) and ui.eh_azul(ui.media_cor(ui.capturar(), a.cx, a.cy, 4)) == marcada

        self.mao.passo(f"{'marcar' if marcada else 'desmarcar'} '{nome}'", nome, conferir=certo, espera_max=3,
                       ja_feito=certo)

    def _radio(self, nome: str, regiao=None) -> None:
        """Marca a bolinha (radio) ligada à referência."""
        def certo() -> bool:
            self.mao.afastar()
            a = ui.procurar(self.refs, nome, regiao=regiao, limiar=0.9)
            return bool(a) and ui.eh_azul(ui.media_cor(ui.capturar(), a.cx, a.cy, 2))

        self.mao.passo(f"marcar a opção de '{nome}'", nome, conferir=certo, espera_max=3, ja_feito=certo,
                       regiao=regiao, limiar=0.9)

    def _abrir_secao(self, secao: str) -> None:
        """Abre uma seção (Reduce ...): confere pela setinha ˅ na mesma linha do título."""
        def aberta() -> bool:
            self.mao.afastar()
            a = ui.procurar(self.refs, secao, regiao=self._painel())
            return bool(a) and any(abs(y + 8 - a.cy) <= 10 for _, y in self._setas_abertas())

        self.mao.passo(f"abrir '{secao}'", secao, conferir=aberta, espera_max=4, ja_feito=aberta,
                       regiao=self._painel())

    def _exigir(self, nome: str, msg: str) -> None:
        self.mao.afastar()
        if not ui.procurar(self.refs, nome, regiao=self._painel(), limiar=0.93):
            raise ui.ErroPasso(msg)

    def conferir_reducoes(self) -> None:
        """Tudo de reduzir/juntar/apagar desligado (regras da F1, seção 3)."""
        self.fechar_paineis()
        # Reduce Polygons
        self._abrir_secao("sec_polygons")
        self._caixa("chk_edit_hair", False)
        self._caixa("chk_delete_transparent", False)
        self._exigir("sliders_zerados", "Os sliders de 'Reduce Polygons' não estão todos em 0. Zere e rode de novo.")
        self.fechar_paineis()
        # Reduce Materials
        self._abrir_secao("sec_materials")
        self._caixa("chk_combine_hair", False)
        self._exigir("materials_default", "Em 'Reduce Materials', 'Materials' não está em 'Default'. Acerte e rode de novo.")
        self._exigir("textura_original", "Em 'Reduce Materials', 'Texture Quality' não está em 'Original'. Acerte e rode de novo.")
        self.fechar_paineis()
        # Reduce Bones
        self._abrir_secao("sec_bones")
        self._exigir("bones_zerado", "Em 'Reduce Bones', o slider não está em 0. Zere e rode de novo.")
        self.fechar_paineis()

    def _rolar_painel_ate_export(self) -> None:
        """Preparo do clique no Export: fecha painéis e, se ainda estiver cortado, rola o painel."""
        self.fechar_paineis()
        px, py, qx, qy = self._painel()
        for _ in range(6):
            self.mao.afastar()
            a = ui.procurar(self.refs, "export_botao_painel", regiao=self._painel())
            if a and self.mao.inteiro(a, 5):
                return
            self.mao.rolar((px + qx) // 2, (py + qy) // 2, 3)
            ui.esperar(0.5)

    def preencher_vrm_settings(self, titulo: str) -> None:
        self.mao.passo("Export (painel direito)", "export_botao_painel", regiao=self._painel(),
                       conferir=lambda: self.ve("vrm_settings_titulo"), espera_max=15,
                       preparar=self._rolar_painel_ate_export)
        t = ui.esperar_ref(self.refs, "vrm_settings_titulo", 5)
        x0, y0, x1, y1 = self.vroid.retangulo()
        dlg = (t.cx - 300, t.y, t.cx + 300, y1)
        centro = (t.cx, (t.y + y1) // 2)
        self._radio("radio_vrm10", dlg)
        # título = nome do arquivo (o .vrm é conferido no fim: se o título sair errado, o script para)
        for tentativa in range(1, 4):
            a = ui.esperar_ref(self.refs, "campo_avatar_name", 5, regiao=dlg)
            if not self.mao.inteiro(a, 40):
                raise ui.ErroPasso("O campo 'Avatar Name' não está visível na janela VRM Settings.")
            self.mao.clicar(a.cx, a.cy, 0.4)
            if not self.ve("vrm_settings_titulo"):
                raise ui.ErroPasso("A janela VRM Settings sumiu depois de clicar no campo do título.")
            try:
                ui.atalho("end")
                ui.apagar(40)
                ui.digitar(titulo)
                break
            except ui.FocoVoltou:
                # outra janela pulou na frente no meio da digitação: clica no campo e digita tudo de novo
                print(f"  ! o VRoid saiu da frente enquanto eu digitava o título (tentativa {tentativa}/3).", flush=True)
        else:
            raise ui.ErroPasso("Não consegui digitar o título: outra janela ficou pulando na frente do VRoid.")
        ui.esperar(0.1)
        # descer até as permissões de uma vez só (elas ficam no fim da janela)
        for _ in range(4):
            self.mao.rolar(*centro, 25)
            self.mao.afastar()
            ui.esperar_estavel(dlg, tempo_max=3, quieto=0.25)
            b = ui.procurar(self.refs, "lbl_alterations", regiao=dlg, limiar=0.9)
            if b and b.cy < y1 - 80:
                break
        else:
            raise ui.ErroPasso("Não achei 'Redistribution / Alterations' na janela VRM Settings.")
        self._radio("lbl_redistribution", dlg)
        self._radio("lbl_alterations", dlg)

        def ate_export():
            for _ in range(4):
                self.mao.afastar()
                e = ui.procurar(self.refs, "dialog_export", regiao=dlg, limiar=0.8)
                if e and self.mao.inteiro(e, 5):
                    return
                self.mao.rolar(*centro, 25)
                ui.esperar_estavel(dlg, tempo_max=3, quieto=0.25)

        ate_export()
        # confere as duas permissões de novo, logo antes de exportar
        tela = ui.capturar()
        for nome in ("lbl_redistribution", "lbl_alterations"):
            r = ui.procurar(self.refs, nome, tela=tela, regiao=dlg, limiar=0.9)
            if not r or not ui.eh_azul(ui.media_cor(tela, r.cx, r.cy, 2)):
                raise ui.ErroPasso(f"Permissão '{nome}' não ficou marcada.")
        self.mao.passo("Export (janela VRM Settings)", "dialog_export", regiao=dlg, limiar=0.8,
                       conferir=lambda: not self.ve("vrm_settings_titulo") or self.vroid.janela_salvar() is not None,
                       espera_max=10, preparar=ate_export)

    def exportar_vrm(self, nome: str) -> Path:
        arq = self.pasta / f"{nome}.vrm"
        t = time.time()
        self.abrir_exportacao()
        if not self.ctx.reducoes_conferidas:
            self.conferir_reducoes()  # o VRoid guarda essas opções: confere só na 1ª peça da rodada
            self.ctx.reducoes_conferidas = True
        else:
            self.fechar_paineis()
        self.preencher_vrm_settings(nome)
        t2 = time.time()
        dlg = self._esperar_janela_salvar(300)  # o 'Processing...' vem antes da janela
        ui.preencher_janela_salvar(dlg, str(arq))
        fim = time.time() + 180
        tam = -1
        while time.time() < fim:
            ui.esperar(0.4)
            if arq.exists() and not self.vroid.janela_salvar():
                novo = arq.stat().st_size
                if novo == tam and novo > 0:
                    break
                tam = novo
        else:
            raise ui.ErroPasso(f"O arquivo {arq.name} não apareceu (ou não parou de crescer).")
        ui.esperar(0.3)
        log(f"  tempos: cliques da exportação {t2 - t:.0f}s, VRoid processando e salvando {time.time() - t2:.0f}s")
        return arq

    # ---------------------------------------------------------- uma peça inteira
    def fazer_peca(self, i: int, cel) -> str:
        nome = self.proximo_nome()
        for ext in (".vrm", ".vroid", ".png"):
            if (self.pasta / f"{nome}{ext}").exists():
                raise RuntimeError(f"{nome}{ext} já existe; não vou sobrescrever.")
        log(f"Preset {i} -> {nome}")
        self.estado["em_andamento"] = {"indice": i, "nome": nome}
        self._gravar_estado()

        t0 = time.time()
        self.escolher(i, cel)
        self.salvar_previa(nome)
        t1 = time.time()
        if self.args.salvar_vroid:
            self.salvar_vroid(nome)
        t2 = time.time()
        log(f"  tempos: escolher e prévia {t1 - t0:.0f}s, salvar .vroid {t2 - t1:.0f}s")
        arq = self.exportar_vrm(nome)
        ui.salvar_png(ui.capturar(), PASTA_CAPTURAS / f"{nome}_exportado.png")
        self.garantir_editor()

        problemas = verificar(arq, nome)
        if problemas:
            raise RuntimeError(f"{arq.name} saiu errado:\n- " + "\n- ".join(problemas))
        log("Conferido: " + resumo(arq))
        with open(self.pasta.parent / "lista.txt", "a", encoding="utf-8") as f:
            f.write(f"{nome}: preset nº {i} de '{self.grupo}' (exportado automaticamente; descrever)\n")
        self.estado["feitos"][str(i)] = nome
        self.estado["em_andamento"] = None
        self._gravar_estado()
        log(f"  {nome} pronto em {time.time() - t0:.0f}s")
        return nome

    def retomar_pendente(self) -> None:
        """Se a última execução parou no meio de uma peça, vê se o .vrm dela ficou bom."""
        p = self.estado.get("em_andamento")
        if not p:
            return
        arq = self.pasta / f"{p['nome']}.vrm"
        if arq.exists() and not verificar(arq, p["nome"]):
            log(f"A peça {p['nome']} (preset {p['indice']}) tinha ficado pronta antes da parada; marcada como feita.")
            self.estado["feitos"][str(p["indice"])] = p["nome"]
            with open(self.pasta.parent / "lista.txt", "a", encoding="utf-8") as f:
                f.write(f"{p['nome']}: preset nº {p['indice']} de '{self.grupo}' (exportado automaticamente; descrever)\n")
        else:
            for ext in (".vrm", ".png", ".vroid"):
                sobra = self.pasta / f"{p['nome']}{ext}"
                if sobra.exists():
                    destino = sobra.with_name(sobra.stem + "_incompleto" + ext)
                    if destino.exists():
                        destino = sobra.with_name(f"{sobra.stem}_incompleto_{datetime.now():%H%M%S}{ext}")
                    sobra.rename(destino)
                    log(f"Sobra de exportação interrompida renomeada: {destino.name}")
        self.estado["em_andamento"] = None
        self._gravar_estado()

    # ---------------------------------------------------------- laço principal
    def rodar(self) -> None:
        self.pasta.mkdir(parents=True, exist_ok=True)
        self.retomar_pendente()
        limite = 1 if self.args.teste else self.args.max
        pular = {int(x) for x in self.args.pular.split(",") if x.strip()} if self.args.pular else set()
        log(f"VRoid: '{self.vroid.titulo()}'. Lista: '{self.grupo}'. Saída: {self.pasta}")
        log(f"Já feitos nesta lista: {len(self.estado['feitos'])}. Pulando presets: {sorted(pular)}. "
            f"Limite: {limite or 'sem limite'}. ESC ou mouse no canto para parar.")
        self.garantir_editor()
        self.guardar_ancora()
        self.grade = Grade(self.mao)
        self.grade.calibrar()
        feitos_agora = 0
        i = self.args.desde
        while not limite or feitos_agora < limite:
            if i in pular or str(i) in self.estado["feitos"]:
                i += 1
                continue
            cel = self.grade.ir_para(i)
            if cel is None:
                log(f"Fim da lista (não há preset {i}).")
                break
            self.fazer_peca(i, cel)
            feitos_agora += 1
            self.conferir_ancora()
            self.grade.ressincronizar(i)
            i += 1
        log(f"Terminado: {feitos_agora} peça(s) exportada(s) nesta rodada.")


# =============================================================== captura de referências
def capturar_referencia(nome: str) -> None:
    """Guia o Alan a recortar uma imagem de referência com F8."""
    from pynput import keyboard

    refs = ui.Referencias()
    desc = refs.meta.get(nome, {}).get("descricao", "(nova referência)")
    print(f"Referência '{nome}': {desc}")
    pontos: list[tuple[int, int]] = []
    pedidos = ["canto SUPERIOR ESQUERDO do elemento", "canto INFERIOR DIREITO do elemento",
               "ponto onde o clique deve acontecer (ou o centro, se for só para achar)"]
    print(f"Ponha o mouse no {pedidos[0]} e aperte F8.  (ESC cancela)")

    def ao_apertar(t):
        if t == keyboard.Key.esc:
            return False
        if t == keyboard.Key.f8:
            pontos.append(ui.posicao_mouse())
            if len(pontos) < 3:
                print(f"Ok. Agora o {pedidos[len(pontos)]} e F8.")
            else:
                return False

    with keyboard.Listener(on_press=ao_apertar) as l:
        l.join()
    if len(pontos) < 3:
        print("Cancelado.")
        return
    print("Tire o mouse de cima do elemento. O print sai em 3 segundos...")
    time.sleep(3)
    (ax, ay), (bx, by), (cx, cy) = pontos
    img = ui.capturar((ax, ay, bx, by))
    ui.salvar_png(img, refs.pasta / f"{nome}.png")
    refs.meta.setdefault(nome, {"descricao": desc})["clique"] = [cx - ax, cy - ay]
    (refs.pasta / "referencias.json").write_text(json.dumps(refs.meta, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"Salvo: referencias/{nome}.png ({bx - ax}x{by - ay}), clique em ({cx - ax}, {cy - ay}).")


# =============================================================== linha de comando
def main() -> int:
    p = argparse.ArgumentParser(description="Exportador automático de peças do VRoid Studio.")
    sub = p.add_subparsers(dest="cmd", required=True)

    e = sub.add_parser("exportar", help="exporta os presets da lista aberta no VRoid")
    e.add_argument("--sexo", choices=["f", "m"], required=True, help="f = female, m = male")
    e.add_argument("--tipo", choices=list(TIPOS), required=True)
    e.add_argument("--grupo", help="nome da lista no VRoid (ex.: tops, bottoms). Cabelo: 'Hairstyle Sets'")
    e.add_argument("--teste", action="store_true", help="faz só 1 item")
    e.add_argument("--max", type=int, default=0, help="máximo de itens nesta rodada (0 = todos)")
    e.add_argument("--desde", type=int, default=0, help="começa neste preset (0 = primeiro da lista)")
    e.add_argument("--pular", default="0", help="presets a pular, separados por vírgula (padrão: 0, o 'nenhum')")
    e.add_argument("--sem-vroid", dest="salvar_vroid", action="store_false", help="não salva o .vroid de cada peça")

    lt = sub.add_parser("lote", help="exporta o lote de lote_inicial.json no corpo aberto no VRoid")
    lt.add_argument("--sexo", choices=["f", "m"], required=True, help="corpo aberto no VRoid: f = female, m = male")
    lt.add_argument("--arquivo", help="outro arquivo de lote (padrão: lote_inicial.json)")
    lt.add_argument("--teste", action="store_true", help="faz só 1 peça do lote")
    lt.add_argument("--sem-vroid", dest="salvar_vroid", action="store_false", help="não salva o .vroid de cada peça")

    cg = sub.add_parser("catalogo", help="folha numerada com todos os presets de uma lista")
    cg.add_argument("tipo", help="cabelo, cima, baixo, vestido, calcado, conjunto, acessorio")

    sub.add_parser("conferir", help="confere todos os .vrm já exportados contra as regras")

    c = sub.add_parser("capturar", help="recorta de novo uma imagem de referência (F8)")
    c.add_argument("nome")

    sub.add_parser("print", help="salva um print da tela em capturas/")
    k = sub.add_parser("clicar", help="clica num ponto do VRoid (teste)")
    k.add_argument("x", type=int)
    k.add_argument("y", type=int)

    a = p.parse_args()
    if a.cmd == "conferir":
        import lote
        return lote.conferir_tudo()
    if a.cmd == "capturar":
        capturar_referencia(a.nome)
        return 0
    if a.cmd == "print":
        arq = PASTA_CAPTURAS / f"tela_{datetime.now():%H%M%S}.png"
        ui.salvar_png(ui.capturar(), arq)
        print(arq)
        return 0
    ui.ligar_tecla_parar()
    if a.cmd == "clicar":
        v = ui.VRoid.achar()
        ui.Mao(v, ui.Referencias()).clicar(a.x, a.y, 1.0)
        return 0
    if a.cmd == "lote":
        import lote
        return lote.rodar_lote(a)
    if a.cmd == "catalogo":
        import lote
        try:
            lote.catalogo(a.tipo)
        except ui.Parada as ex:
            log(f"PARADO ({ex}).")
            return 130
        return 0
    try:
        Exportador(a).rodar()
    except ui.Parada as ex:
        log(f"PARADO pelo Alan ({ex}). Rode o mesmo comando para continuar de onde parou.")
        return 130
    except Exception as ex:  # noqa: BLE001
        arq = PASTA_CAPTURAS / f"erro_{datetime.now():%H%M%S}.png"
        ui.salvar_png(ui.capturar(), arq)
        log(f"ERRO: {ex}\nPrint da tela no momento do erro: {arq}")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
