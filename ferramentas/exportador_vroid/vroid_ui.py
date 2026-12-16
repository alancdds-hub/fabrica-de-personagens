"""Ferramentas de tela para o exportador do VRoid Studio (Windows).

Tudo o que mexe no mouse, no teclado, em janelas e em prints fica aqui.
O exportador (exportador.py) só chama estas funções.

Segurança:
- ESC para tudo na hora (ouvinte global de teclado, pynput).
- Mover o mouse para um canto da tela também para tudo.
- Antes de cada clique, confere se a janela embaixo do mouse é do VRoid.
  Se outra janela (ex.: o app do Claude) pular na frente, o clique não acontece.
"""

from __future__ import annotations

import ctypes
import ctypes.wintypes as wt
import json
import time
from dataclasses import dataclass
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageGrab

# ---------------------------------------------------------------- DPI
try:
    ctypes.windll.shcore.SetProcessDpiAwareness(2)
except Exception:
    try:
        ctypes.windll.user32.SetProcessDPIAware()
    except Exception:
        pass

user32 = ctypes.windll.user32
kernel32 = ctypes.windll.kernel32

PASTA = Path(__file__).resolve().parent
PASTA_REF = PASTA / "referencias"


# ---------------------------------------------------------------- parada
class Parada(Exception):
    """Levantada quando o Alan aperta ESC ou joga o mouse no canto."""


class ErroPasso(RuntimeError):
    """Um passo falhou depois de todas as tentativas: o script para e avisa."""


_parar = False
_ouvinte = None


def ligar_tecla_parar() -> None:
    """Liga o ouvinte global: ESC para o script."""
    global _ouvinte
    from pynput import keyboard

    def ao_apertar(tecla):
        global _parar
        if tecla == keyboard.Key.esc:
            _parar = True

    _ouvinte = keyboard.Listener(on_press=ao_apertar)
    _ouvinte.daemon = True
    _ouvinte.start()


def checar_parada() -> None:
    if _parar:
        raise Parada("ESC apertado")
    x, y = posicao_mouse()
    w, h = tamanho_tela()
    if (x <= 2 or x >= w - 3) and (y <= 2 or y >= h - 3):
        raise Parada("mouse no canto da tela")


def esperar(segundos: float) -> None:
    fim = time.time() + segundos
    while True:
        checar_parada()
        falta = fim - time.time()
        if falta <= 0:
            return
        time.sleep(min(0.05, falta))


# ---------------------------------------------------------------- tela e mouse
def tamanho_tela() -> tuple[int, int]:
    return user32.GetSystemMetrics(0), user32.GetSystemMetrics(1)


def posicao_mouse() -> tuple[int, int]:
    p = wt.POINT()
    user32.GetCursorPos(ctypes.byref(p))
    return p.x, p.y


class _MOUSEINPUT(ctypes.Structure):
    _fields_ = [("dx", wt.LONG), ("dy", wt.LONG), ("mouseData", wt.DWORD),
                ("dwFlags", wt.DWORD), ("time", wt.DWORD), ("dwExtraInfo", ctypes.c_size_t)]


class _KEYBDINPUT(ctypes.Structure):
    _fields_ = [("wVk", wt.WORD), ("wScan", wt.WORD), ("dwFlags", wt.DWORD),
                ("time", wt.DWORD), ("dwExtraInfo", ctypes.c_size_t)]


class _UNION(ctypes.Union):
    _fields_ = [("mi", _MOUSEINPUT), ("ki", _KEYBDINPUT), ("pad", ctypes.c_byte * 32)]


class _INPUT(ctypes.Structure):
    _fields_ = [("type", wt.DWORD), ("u", _UNION)]


_MOVE, _ABS, _DOWN, _UP, _WHEEL = 0x0001, 0x8000, 0x0002, 0x0004, 0x0800
_KEYUP, _UNICODE = 0x0002, 0x0004


def _enviar(*entradas: _INPUT) -> None:
    arr = (_INPUT * len(entradas))(*entradas)
    user32.SendInput(len(entradas), arr, ctypes.sizeof(_INPUT))


def _mouse(flags: int, dx: int = 0, dy: int = 0, dado: int = 0) -> _INPUT:
    i = _INPUT()
    i.type = 0
    i.u.mi = _MOUSEINPUT(dx, dy, ctypes.c_ulong(dado & 0xFFFFFFFF).value, flags, 0, 0)
    return i


def mover(x: int, y: int) -> None:
    """Move o mouse com evento real de movimento (o Unity precisa disso)."""
    w, h = tamanho_tela()
    _enviar(_mouse(_MOVE | _ABS, int(x * 65535 / (w - 1)), int(y * 65535 / (h - 1))))


def _tecla(vk: int = 0, scan: int = 0, flags: int = 0) -> _INPUT:
    i = _INPUT()
    i.type = 1
    i.u.ki = _KEYBDINPUT(vk, scan, flags, 0, 0)
    return i


VK = {"ctrl": 0x11, "shift": 0x10, "alt": 0x12, "enter": 0x0D, "tab": 0x09,
      "a": 0x41, "s": 0x53, "v": 0x56, "end": 0x23, "home": 0x24, "backspace": 0x08}


def atalho(*teclas: str) -> None:
    checar_parada()
    codigos = [VK[t] for t in teclas]
    for c in codigos:
        _enviar(_tecla(c))
        time.sleep(0.01)
    for c in reversed(codigos):
        _enviar(_tecla(c, flags=_KEYUP))
        time.sleep(0.01)
    time.sleep(0.03)


def apagar(vezes: int) -> None:
    """Backspace rápido, várias vezes (para limpar um campo de texto)."""
    for _ in range(vezes):
        checar_parada()
        _enviar(_tecla(VK["backspace"]), _tecla(VK["backspace"], flags=_KEYUP))
        time.sleep(0.008)


def digitar(texto: str) -> None:
    """Digita texto em Unicode (não depende do layout ABNT2/US)."""
    for ch in texto:
        checar_parada()
        _enviar(_tecla(scan=ord(ch), flags=_UNICODE), _tecla(scan=ord(ch), flags=_UNICODE | _KEYUP))
        time.sleep(0.01)


def capturar(regiao: tuple[int, int, int, int] | None = None) -> np.ndarray:
    """Print da tela (ou de uma região x0,y0,x1,y1) em BGR."""
    im = ImageGrab.grab(bbox=regiao) if regiao else ImageGrab.grab()
    return cv2.cvtColor(np.asarray(im.convert("RGB")), cv2.COLOR_RGB2BGR)


def salvar_png(img: np.ndarray, caminho: Path) -> None:
    caminho.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(cv2.cvtColor(img, cv2.COLOR_BGR2RGB)).save(caminho)


# ---------------------------------------------------------------- janelas
_EnumProc = ctypes.WINFUNCTYPE(wt.BOOL, wt.HWND, wt.LPARAM)


def _titulo(hwnd) -> str:
    n = user32.GetWindowTextLengthW(hwnd)
    b = ctypes.create_unicode_buffer(n + 1)
    user32.GetWindowTextW(hwnd, b, n + 1)
    return b.value


def _classe(hwnd) -> str:
    b = ctypes.create_unicode_buffer(256)
    user32.GetClassNameW(hwnd, b, 256)
    return b.value


def _pid(hwnd) -> int:
    p = wt.DWORD()
    user32.GetWindowThreadProcessId(hwnd, ctypes.byref(p))
    return p.value


def janelas_visiveis() -> list[int]:
    res: list[int] = []

    def cb(hwnd, _):
        if user32.IsWindowVisible(hwnd):
            res.append(hwnd)
        return True

    user32.EnumWindows(_EnumProc(cb), 0)
    return res


@dataclass
class VRoid:
    hwnd: int
    pid: int

    @staticmethod
    def achar() -> "VRoid":
        for h in janelas_visiveis():
            if _titulo(h).startswith("VRoid Studio"):
                return VRoid(h, _pid(h))
        raise RuntimeError("Não achei a janela do VRoid Studio. Abra o VRoid antes.")

    def titulo(self) -> str:
        return _titulo(self.hwnd)

    def retangulo(self) -> tuple[int, int, int, int]:
        """Área útil (sem a barra de título), em coordenadas de tela."""
        r = wt.RECT()
        user32.GetClientRect(self.hwnd, ctypes.byref(r))
        p = wt.POINT(0, 0)
        user32.ClientToScreen(self.hwnd, ctypes.byref(p))
        return p.x, p.y, p.x + r.right, p.y + r.bottom

    def eh_do_vroid(self, hwnd) -> bool:
        return bool(hwnd) and _pid(hwnd) == self.pid

    def trazer_para_frente(self) -> None:
        fg = user32.GetForegroundWindow()
        if self.eh_do_vroid(fg):
            return
        if user32.IsIconic(self.hwnd):
            user32.ShowWindow(self.hwnd, 9)  # SW_RESTORE
        # truque do ALT: libera o SetForegroundWindow no Windows 10
        _enviar(_tecla(VK["alt"]))
        _enviar(_tecla(VK["alt"], flags=_KEYUP))
        user32.SetForegroundWindow(self.hwnd)
        esperar(0.4)

    def janela_salvar(self) -> int | None:
        """A janela 'Salvar' do Windows aberta pelo VRoid (classe #32770), se houver."""
        for h in janelas_visiveis():
            if _classe(h) == "#32770" and _pid(h) == self.pid:
                return h
        return None


def janela_no_ponto(x: int, y: int) -> int:
    h = user32.WindowFromPoint(wt.POINT(x, y))
    return user32.GetAncestor(h, 2)  # GA_ROOT


# ---------------------------------------------------------------- referências (imagens)
class Referencias:
    def __init__(self, pasta: Path = PASTA_REF):
        self.pasta = pasta
        arq = pasta / "referencias.json"
        self.meta: dict = json.loads(arq.read_text(encoding="utf-8")) if arq.exists() else {}
        self._cache: dict[str, np.ndarray] = {}

    def imagem(self, nome: str) -> np.ndarray:
        if nome not in self._cache:
            arq = self.pasta / f"{nome}.png"
            if not arq.exists():
                raise RuntimeError(f"Falta a imagem de referência '{nome}.png'. Rode: exportador.py capturar {nome}")
            self._cache[nome] = cv2.cvtColor(np.asarray(Image.open(arq).convert("RGB")), cv2.COLOR_RGB2BGR)
        return self._cache[nome]

    def clique(self, nome: str) -> tuple[int, int]:
        img = self.imagem(nome)
        c = self.meta.get(nome, {}).get("clique")
        return (c[0], c[1]) if c else (img.shape[1] // 2, img.shape[0] // 2)


@dataclass
class Achado:
    x: int  # canto superior esquerdo, em tela
    y: int
    w: int
    h: int
    nota: float
    cx: int  # ponto de clique, em tela
    cy: int


def procurar(refs: Referencias, nome: str, tela: np.ndarray | None = None,
             regiao: tuple[int, int, int, int] | None = None, limiar: float = 0.85) -> Achado | None:
    """Procura a imagem de referência na tela (em tons de cinza). Devolve None se não achar."""
    if tela is None:
        tela = capturar()
    ox, oy = 0, 0
    if regiao:
        x0, y0, x1, y1 = [int(v) for v in regiao]
        tela = tela[max(0, y0):y1, max(0, x0):x1]
        ox, oy = max(0, x0), max(0, y0)
    modelo = refs.imagem(nome)
    if tela.shape[0] < modelo.shape[0] or tela.shape[1] < modelo.shape[1]:
        return None
    r = cv2.matchTemplate(cv2.cvtColor(tela, cv2.COLOR_BGR2GRAY), cv2.cvtColor(modelo, cv2.COLOR_BGR2GRAY),
                          cv2.TM_CCOEFF_NORMED)
    _, nota, _, (mx, my) = cv2.minMaxLoc(r)
    if nota < limiar:
        return None
    dx, dy = refs.clique(nome)
    h, w = modelo.shape[:2]
    return Achado(mx + ox, my + oy, w, h, float(nota), mx + ox + dx, my + oy + dy)


def esperar_ref(refs: Referencias, nome: str, tempo: float = 15, regiao=None, limiar: float = 0.85) -> Achado:
    fim = time.time() + tempo
    while True:
        a = procurar(refs, nome, regiao=regiao, limiar=limiar)
        if a:
            return a
        if time.time() > fim:
            raise RuntimeError(f"Não achei '{nome}' na tela em {tempo:.0f} s ({refs.meta.get(nome, {}).get('descricao', '')}).")
        esperar(0.15)


# ---------------------------------------------------------------- cliques seguros
class Mao:
    """Clica e rola só dentro do VRoid."""

    def __init__(self, vroid: VRoid, refs: Referencias):
        self.vroid = vroid
        self.refs = refs

    def _garantir(self, x: int, y: int) -> None:
        for tentativa in range(4):
            checar_parada()
            self.vroid.trazer_para_frente()
            mover(x, y)
            esperar(0.05)
            if self.vroid.eh_do_vroid(janela_no_ponto(x, y)) and self.vroid.eh_do_vroid(user32.GetForegroundWindow()):
                return
            esperar(0.8)
        raise RuntimeError(f"Outra janela está na frente do VRoid no ponto ({x}, {y}). Feche ou minimize e rode de novo.")

    def clicar(self, x: int, y: int, espera: float = 0.6) -> None:
        self._garantir(x, y)
        mover(x - 4, y)
        esperar(0.04)
        mover(x, y)
        esperar(0.1)
        checar_parada()
        _enviar(_mouse(_DOWN))
        time.sleep(0.06)
        _enviar(_mouse(_UP))
        esperar(espera)

    def rolar(self, x: int, y: int, passos: int) -> None:
        """passos > 0 desce a lista; < 0 sobe."""
        self._garantir(x, y)
        for _ in range(abs(passos)):
            checar_parada()
            _enviar(_mouse(_WHEEL, dado=-120 if passos > 0 else 120))
            time.sleep(0.015)

    def inteiro(self, a: Achado, margem: int = 3) -> bool:
        """O elemento achado está inteiro dentro da janela (não cortado na borda)?"""
        x0, y0, x1, y1 = self.vroid.retangulo()
        return a.x >= x0 + margem and a.y >= y0 + margem and a.x + a.w <= x1 - margem and a.y + a.h <= y1 - margem

    def passo(self, descricao: str, alvo, conferir, tentativas: int = 3, espera_max: float = 10,
              regiao=None, limiar: float = 0.85, preparar=None, ja_feito=None) -> None:
        """Um clique conferido.

        - `alvo`: nome de referência (imagem) ou função que devolve (x, y) ou None.
        - Antes de clicar: print novo; o alvo tem que estar inteiro na tela.
        - Depois: espera `conferir()` ficar verdadeiro (a tela esperada).
        - Falhou? `preparar()` (ex.: fechar painéis, rolar) e tenta de novo, até `tentativas` vezes no total.
        - Esgotou: tira print e PARA com aviso (não sai clicando a esmo).
        """
        if ja_feito and ja_feito():
            return
        motivo = ""
        for t in range(1, tentativas + 1):
            checar_parada()
            if preparar:
                preparar()
            self.afastar()
            tela = capturar()
            if isinstance(alvo, str):
                a = procurar(self.refs, alvo, tela=tela, regiao=regiao, limiar=limiar)
                if a is None:
                    ponto, motivo = None, f"não achei '{alvo}' na tela"
                elif not self.inteiro(a):
                    ponto, motivo = None, f"'{alvo}' está cortado na borda da janela"
                else:
                    ponto = (a.cx, a.cy)
            else:
                ponto = alvo()
                motivo = "alvo não encontrado na tela" if ponto is None else ""
            if ponto is not None:
                self.clicar(ponto[0], ponto[1], espera=0.05)
                fim = time.time() + espera_max
                while time.time() < fim:
                    if conferir():
                        return
                    esperar(0.1)
                motivo = "cliquei, mas a tela esperada não apareceu"
            print(f"  ! '{descricao}': {motivo} (tentativa {t}/{tentativas})", flush=True)
            esperar(1.0)
        raise ErroPasso(f"Parei no passo '{descricao}': {motivo}, depois de {tentativas} tentativas.")

    def afastar(self) -> None:
        """Tira o mouse de cima dos botões (para o destaque de 'hover' não atrapalhar os prints)."""
        x0, y0, x1, y1 = self.vroid.retangulo()
        mover((x0 + x1) // 2, y1 - 40)
        esperar(0.12)


# ---------------------------------------------------------------- estados visuais
def media_cor(tela: np.ndarray, x: int, y: int, raio: int = 3) -> tuple[float, float, float]:
    """Cor média (B, G, R) em volta de um ponto."""
    p = tela[y - raio:y + raio + 1, x - raio:x + raio + 1].reshape(-1, 3).astype(float)
    b, g, r = p.mean(axis=0)
    return b, g, r


def eh_azul(cor: tuple[float, float, float]) -> bool:
    b, g, r = cor
    return b > 170 and r < 110 and b - r > 90


def esperar_estavel(regiao: tuple[int, int, int, int], tempo_max: float = 60, quieto: float = 1.2,
                    ignorar: list[tuple[int, int, int, int]] | None = None) -> bool:
    """Espera a região da tela parar de mudar por `quieto` segundos. True se estabilizou."""
    fim = time.time() + tempo_max
    anterior = None
    desde = time.time()
    while time.time() < fim:
        img = cv2.cvtColor(capturar(regiao), cv2.COLOR_BGR2GRAY)
        for (a, b, c, d) in ignorar or []:
            img[b:d, a:c] = 0
        pequena = cv2.resize(img, (img.shape[1] // 4, img.shape[0] // 4)).astype(np.int16)
        if anterior is not None and np.mean(np.abs(pequena - anterior) > 10) < 0.002:
            if time.time() - desde >= quieto:
                return True
        else:
            desde = time.time()
        anterior = pequena
        esperar(0.15)
    return False


# ---------------------------------------------------------------- janela "Salvar" do Windows
WM_SETTEXT, BM_CLICK = 0x000C, 0x00F5


def _filhos(hwnd) -> list[int]:
    res: list[int] = []

    def cb(h, _):
        res.append(h)
        return True

    user32.EnumChildWindows(hwnd, _EnumProc(cb), 0)
    return res


def preencher_janela_salvar(dialogo: int, caminho: str) -> None:
    """Escreve o caminho completo no campo 'Nome' e aperta 'Salvar' (sem depender de imagens)."""
    campo = None
    for h in _filhos(dialogo):
        if _classe(h) == "Edit" and _classe(user32.GetParent(h)) == "ComboBox":
            campo = h
            break
    if campo is None:
        raise RuntimeError("Não achei o campo 'Nome' na janela Salvar do Windows.")
    user32.SendMessageW(campo, WM_SETTEXT, 0, ctypes.c_wchar_p(caminho))
    time.sleep(0.3)
    ok = user32.GetDlgItem(dialogo, 1)  # IDOK = botão 'Salvar'
    if not ok:
        raise RuntimeError("Não achei o botão 'Salvar' na janela do Windows.")
    user32.PostMessageW(ok, BM_CLICK, 0, 0)
