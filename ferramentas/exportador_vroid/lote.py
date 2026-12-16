"""Lote de peças: várias listas do VRoid numa rodada só, com relatório, folha de prévias e aviso sonoro.

As listas e os presets escolhidos ficam em lote_inicial.json (dá para trocar à vontade).
"""

from __future__ import annotations

import json
import time
import winsound
from argparse import Namespace
from datetime import datetime
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw

import vroid_ui as ui
from exportador import (ARQ_LOTE, PASTA_CAPTURAS, PASTA_ESTADO, PERSONAGENS, SEXOS, TIPOS, Contexto, Exportador,
                        Grade, log)
from verificar_vrm import verificar


def ler_lote(arquivo: Path = ARQ_LOTE) -> dict:
    return json.loads(arquivo.read_text(encoding="utf-8"))


def bip(ok: bool) -> None:
    try:
        if ok:
            for f in (880, 1175):
                winsound.Beep(f, 180)
        else:
            winsound.Beep(330, 700)
    except Exception:  # noqa: BLE001
        pass


# ---------------------------------------------------------------- navegação entre listas
def abrir_lista(ex: Exportador, lista: dict) -> None:
    """Vai para a aba e a lista certas (ex.: Outfit → Tops) e confere pelo título."""
    ex.garantir_editor()
    x0, y0, x1, y1 = ex.vroid.retangulo()
    regiao_titulo = (x0 + 50, y0 + 55, x0 + 296, y0 + 100)

    def na_lista() -> bool:
        ex.mao.afastar()
        return ui.procurar(ex.refs, lista["titulo"], regiao=regiao_titulo, limiar=0.9) is not None

    if not na_lista():
        def aba_ativa() -> bool:
            # a aba ativa tem um traço azul embaixo do nome
            a = ui.procurar(ex.refs, lista["aba"], regiao=(x0, y0, x1 - 200, y0 + 49))
            return bool(a) and ui.eh_azul(ui.media_cor(ui.capturar(), a.cx, y0 + 46, 1))

        ex.mao.passo(f"abrir a aba de '{lista['nome']}'", lista["aba"], regiao=(x0, y0, x1 - 200, y0 + 49),
                     conferir=aba_ativa, ja_feito=aba_ativa, espera_max=5)
        icone = (x0 + 24, y0 + 76 + (lista["icone"] - 1) * 48)
        ex.mao.passo(f"abrir a lista '{lista['nome']}'", lambda: icone, conferir=na_lista, espera_max=5,
                     ja_feito=na_lista)
    if lista.get("tem_presets", True):
        try:
            ui.esperar_ref(ex.refs, "presets_ativo", 3, regiao=(x0 + 50, y0, x0 + 296, y0 + 160))
        except RuntimeError:
            raise ui.ErroPasso(f"A lista '{lista['nome']}' não está na aba 'Presets'. Clique em Presets e rode de novo.")


def restaurar(ex: Exportador, lista: dict, original: int | None) -> None:
    """Devolve a lista ao item da base (o que estava escolhido antes do lote), ou a 'nenhum'."""
    alvo = original if original is not None else lista.get("nenhum")
    if alvo is None:
        return
    abrir_lista(ex, lista)
    grade = Grade(ex.mao)
    grade.calibrar()
    cel = grade.ir_para(alvo)
    if cel is None:
        raise ui.ErroPasso(f"Não achei o item {alvo} da lista '{lista['nome']}' para voltar à base.")
    x, y, w, h = cel
    vp = ex.viewport()
    antes = cv2.cvtColor(ui.capturar(vp), cv2.COLOR_BGR2GRAY)

    def voltou() -> bool:
        ex.mao.afastar()
        sel = grade.selecionada()
        if original is not None:
            return bool(sel and abs(sel[1] - y) <= 8 and abs(sel[0] - x) <= 8)
        return sel is None  # 'nenhum' não ganha borda azul

    if original is not None and voltou():
        return
    ex.mao.passo(f"voltar '{lista['nome']}' ao item da base ({alvo})", lambda: (x + w // 2, y + h // 2),
                 conferir=voltou, espera_max=10)
    depois = cv2.cvtColor(ui.capturar(vp), cv2.COLOR_BGR2GRAY)
    if np.mean(cv2.absdiff(antes, depois) > 12) > 0.002:
        ui.esperar_estavel(vp, tempo_max=60, quieto=1.0, ignorar=[(0, vp[3] - vp[1] - 30, 260, vp[3] - vp[1])])
    log(f"  '{lista['nome']}' voltou ao item da base ({'nenhum' if original is None else alvo}).")


# ---------------------------------------------------------------- catálogo (folha numerada dos presets)
def catalogo(tipo: str, arquivo: Path = ARQ_LOTE) -> Path:
    cfg = ler_lote(arquivo)
    lista = cfg["listas"][tipo]
    ctx = Contexto()
    ex = Exportador(Namespace(sexo="f", tipo=tipo, grupo=lista["nome"], salvar_vroid=False), ctx)
    abrir_lista(ex, lista)
    grade = Grade(ex.mao)
    grade.calibrar()
    minis = grade.miniaturas()
    cols, lw, lh = 10, 100, 150
    folha = Image.new("RGB", (cols * lw, ((len(minis) + cols - 1) // cols) * lh), "white")
    d = ImageDraw.Draw(folha)
    for k, (i, img) in enumerate(minis):
        im = Image.fromarray(cv2.cvtColor(img, cv2.COLOR_BGR2RGB)).resize((lw - 4, lh - 22))
        px, py = (k % cols) * lw, (k // cols) * lh
        folha.paste(im, (px + 2, py + 20))
        d.text((px + 4, py + 4), f"{i}", fill="black")
    arq = PASTA_CAPTURAS / f"catalogo_{tipo}.png"
    PASTA_CAPTURAS.mkdir(parents=True, exist_ok=True)
    folha.save(arq)
    log(f"Catálogo de '{lista['nome']}': {len(minis)} presets -> {arq}")
    return arq


# ---------------------------------------------------------------- folha das prévias
def folha_previas(sexo: str, nomes: list[tuple[str, str]]) -> Path | None:
    """Junta as prévias PNG (nome, tipo) numa imagem só, com o nome embaixo de cada uma."""
    itens = []
    for nome, tipo in nomes:
        arq = PERSONAGENS / SEXOS[sexo] / TIPOS[tipo][0] / f"{nome}.png"
        if arq.exists():
            itens.append((nome, Image.open(arq).convert("RGB")))
    if not itens:
        return None
    cols, lw, lh = 6, 260, 230
    folha = Image.new("RGB", (cols * lw, ((len(itens) + cols - 1) // cols) * lh), (40, 40, 40))
    d = ImageDraw.Draw(folha)
    for k, (nome, im) in enumerate(itens):
        im.thumbnail((lw - 6, lh - 26))
        px, py = (k % cols) * lw, (k // cols) * lh
        folha.paste(im, (px + 3, py + 3))
        d.text((px + 6, py + lh - 20), nome, fill="white")
    arq = PERSONAGENS / SEXOS[sexo] / "previas_lote.png"
    folha.save(arq)
    return arq


# ---------------------------------------------------------------- o lote
def rodar_lote(args) -> int:
    cfg = ler_lote(Path(args.arquivo) if args.arquivo else ARQ_LOTE)
    sexo = args.sexo
    ctx = Contexto()
    arq_estado = PASTA_ESTADO / f"lote_{sexo}.json"
    estado = json.loads(arq_estado.read_text(encoding="utf-8")) if arq_estado.exists() else {"originais": {}}

    def gravar():
        PASTA_ESTADO.mkdir(parents=True, exist_ok=True)
        arq_estado.write_text(json.dumps(estado, ensure_ascii=False, indent=1), encoding="utf-8")

    def exportador_de(tipo: str) -> Exportador:
        lista = cfg["listas"][tipo]
        ns = Namespace(sexo=sexo, tipo=tipo, grupo=lista["nome"], salvar_vroid=args.salvar_vroid)
        return Exportador(ns, ctx)

    log(f"LOTE '{cfg.get('nome', 'lote')}' no corpo {SEXOS[sexo]} — VRoid: '{ctx.vroid.titulo()}'. ESC para parar.")
    relatorio: list[dict] = []
    t_lote = time.time()
    ok = True
    try:
        # 1) anota, uma vez por corpo, qual item de cada lista é o da base (para voltar depois)
        for etapa in cfg["lote"]:
            tipo = etapa["tipo"]
            if tipo in estado["originais"] or cfg["listas"][tipo].get("voltar_a_base", True) is False:
                continue
            ex = exportador_de(tipo)
            abrir_lista(ex, cfg["listas"][tipo])
            g = Grade(ctx.mao)
            g.calibrar()
            estado["originais"][tipo] = g.achar_selecionado()
            gravar()
            log(f"Base: '{cfg['listas'][tipo]['nome']}' = {estado['originais'][tipo] if estado['originais'][tipo] is not None else 'nenhum'}")

        # 2) exporta cada etapa e volta a lista para a base
        feitos_rodada = 0
        for etapa in cfg["lote"]:
            tipo = etapa["tipo"]
            lista = cfg["listas"][tipo]
            ex = exportador_de(tipo)
            ex.retomar_pendente()
            ex.pasta.mkdir(parents=True, exist_ok=True)
            pendentes = [p for p in etapa["presets"] if str(p) not in ex.estado["feitos"]]
            for p in etapa["presets"]:
                if str(p) in ex.estado["feitos"]:
                    relatorio.append({"tipo": tipo, "preset": p, "nome": ex.estado["feitos"][str(p)], "status": "já feito"})
            if not pendentes:
                continue
            log(f"== {lista['nome']} ({tipo}): {len(pendentes)} peça(s) a fazer: {pendentes}")
            abrir_lista(ex, lista)
            ex.guardar_ancora()
            ex.grade = Grade(ctx.mao)
            ex.grade.calibrar()
            for p in pendentes:
                if args.teste and feitos_rodada >= 1:
                    break
                cel = ex.grade.ir_para(p)
                if cel is None:
                    relatorio.append({"tipo": tipo, "preset": p, "status": "FALHOU", "erro": "preset não existe na lista"})
                    log(f"  ! preset {p} não existe em '{lista['nome']}'; pulei.")
                    continue
                t = time.time()
                nome = ex.fazer_peca(p, cel)
                relatorio.append({"tipo": tipo, "preset": p, "nome": nome, "status": "ok", "segundos": round(time.time() - t)})
                feitos_rodada += 1
                ex.conferir_ancora()
                ex.grade.ressincronizar(p)
            if lista.get("voltar_a_base", True):
                restaurar(ex, lista, estado["originais"].get(tipo))
            for outro in lista.get("restaurar_tambem", []):
                if outro in cfg["listas"] and outro in estado["originais"]:
                    restaurar(exportador_de(outro), cfg["listas"][outro], estado["originais"][outro])
            if args.teste and feitos_rodada >= 1:
                break
    except ui.Parada as e:
        ok = False
        relatorio.append({"status": "PARADO", "erro": str(e)})
        log(f"PARADO pelo Alan ({e}). Rode o mesmo comando para continuar de onde parou.")
    except Exception as e:  # noqa: BLE001
        ok = False
        arq = PASTA_CAPTURAS / f"erro_{datetime.now():%H%M%S}.png"
        ui.salvar_png(ui.capturar(), arq)
        relatorio.append({"status": "FALHOU", "erro": str(e), "print": str(arq)})
        log(f"ERRO: {e}\nPrint da tela no momento do erro: {arq}")

    # 3) relatório, folha de prévias e aviso sonoro
    feitas = [(r["nome"], r["tipo"]) for r in relatorio if r.get("nome")]
    folha = folha_previas(sexo, feitas)
    linhas = [f"Lote '{cfg.get('nome', 'lote')}' — corpo {SEXOS[sexo]} — {datetime.now():%d/%m/%Y %H:%M}",
              f"Tempo total: {(time.time() - t_lote) / 60:.1f} min", ""]
    for r in relatorio:
        if r.get("nome"):
            extra = f" ({r['segundos']} s)" if "segundos" in r else ""
            linhas.append(f"{r['status']:9} {r['tipo']:9} preset {r['preset']:>3} -> {r['nome']}{extra}")
        else:
            linhas.append(f"{r['status']:9} {r.get('tipo', '')} {r.get('preset', '')} {r.get('erro', '')}")
    n_ok = sum(1 for r in relatorio if r["status"] == "ok")
    n_ja = sum(1 for r in relatorio if r["status"] == "já feito")
    n_falha = sum(1 for r in relatorio if r["status"] in ("FALHOU", "PARADO"))
    linhas += ["", f"Novas: {n_ok}   Já feitas antes: {n_ja}   Falhas/paradas: {n_falha}"]
    if folha:
        linhas.append(f"Folha de prévias: {folha}")
    arq_rel = PASTA_CAPTURAS / f"relatorio_lote_{sexo}_{datetime.now():%Y%m%d_%H%M}.txt"
    arq_rel.write_text("\n".join(linhas), encoding="utf-8")
    print("\n".join(linhas))
    log(f"Relatório: {arq_rel}")
    bip(ok and n_falha == 0)
    return 0 if ok and n_falha == 0 else 1


# ---------------------------------------------------------------- conferir tudo o que já foi exportado
def conferir_tudo() -> int:
    ruins = 0
    total = 0
    for sexo, pasta_sexo in SEXOS.items():
        for pasta, prefixo in sorted(set(TIPOS.values())):
            base = PERSONAGENS / pasta_sexo / pasta
            if not base.exists():
                continue
            for arq in sorted(base.glob(f"{prefixo}_{sexo}[0-9]*.vrm")):
                if not arq.stem[len(prefixo) + 2:].isdigit():
                    continue  # sobras como cabelo_f02_incompleto
                total += 1
                p = verificar(arq, arq.stem)
                if p:
                    ruins += 1
                    print(f"RUIM {arq.relative_to(PERSONAGENS)}: " + "; ".join(p))
                else:
                    print(f"ok   {arq.relative_to(PERSONAGENS)}")
    print(f"\n{total} arquivo(s) conferido(s), {ruins} com problema.")
    return 1 if ruins else 0
