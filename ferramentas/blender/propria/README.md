# Base própria: rosto, olhos e cabelo (BP1.1)

Tudo nosso, por script. Nada é baixado e **o gerador** não abre nenhum arquivo do VRoid: um vigia o para se alguém tentar. O VRoid serve de molde só em números, medidos à parte por `medir_molde.py`.

## Gerar

```powershell
python ferramentas\blender\propria\gerar.py              # mulher e homem, uns 2 minutos e meio
python ferramentas\blender\propria\gerar.py --sexo f     # só a mulher
python ferramentas\blender\propria\gerar.py --saida C:\tmp\prova   # outra pasta, para comparar
python ferramentas\blender\propria\gerar.py --previa C:\tmp\a.png --sexo f --tracos rosto_nariz:1 --expressoes boca_rindo:1
```

Sai em `personagens/propria/feminino/` e `masculino/` (fora do git):

| Arquivo | O que é |
|---|---|
| `cabeca.vrm` | rosto, olhos e as 20 formas de expressão, com um **busto provisório**, que some na BP1.2 |
| `cabeca_formas.vrm` | a mesma cabeça com os 13 traços e as correções `expressão@traço` |
| `cabelo_*.vrm` | um cabelo por arquivo; o comprido leva 12 ossos que balançam |
| `*.json` | triângulos, materiais, formas e ossos de cada arquivo |

## Mudar medidas

| Quero mudar | Onde |
|---|---|
| Olho, sobrancelha, nariz, boca, orelha, cores de fábrica | `medidas.py`, blocos `FEMININO` e `MASCULINO` (em cm; queixo em z = 0) |
| Contorno da cabeça e do pescoço | `medidas.py`, `ANEIS_F` e `ANEIS_M`: anéis do topo (0) à base do pescoço (20) |
| Força de um traço do bonito ao feio | `medidas.py`, `TRACOS` (valor da forma em 1; em -1 é o contrário) |
| Uma forma de expressão | `medidas.py`, `FORMAS_DE_EXPRESSAO` |
| As 8 expressões, montadas com as formas | `expressoes.json` |
| Rostos de exemplo da folha de variações | `rostos.json` |
| Penteado | `penteados.py`: cada mecha nasce em `raiz`, passa pelos pontos de `via` e acaba na ponta; `solta` diz quanto ela se afasta da cabeça em cada trecho. `forro` põe mechas por baixo, para não abrir vão atrás da franja |
| Quanto a íris olha para o lado da pele (olho visível de perfil) | `medidas.py`, `olho.vira`: 0 olha reto para a frente, 1 segue o rosto |
| Até onde o olhar vai | `rosto.py`, `LIMITE_DO_OLHAR`: 17° para os lados, 11° para cima e para baixo; vai também para o `cabeca.json` |

A malha é montada **uma vez**, no rosto neutro, e as formas só movem pontos; mudar uma medida refaz a malha e as formas juntas. Depois de mudar, gere e olhe a folha: olho fechado, boca aberta e os traços em 1 e em -1.

## Medir o molde

```powershell
blender -b --python ferramentas\blender\propria\medir_molde.py -- C:\tmp\medidas.json modelo1.vrm modelo2.vrm
```

Só lê, e escreve só números: perfil, nuca, corte por ângulo e fundo do olho. Serve para o VRoid e para a nossa cabeça. Dois arquivos com a mesma pasta e nome se sobrescrevem no resultado: meça em duas vezes. **Não** traga dele pontos de malha, UV, textura nem pesos. Depois de mudar `medidas.py`, rode a conferência, que tem de passar sem aviso (abaixo de 40%):

```powershell
godot --headless --path . --script testes/testar_origem.gd -- personagens/propria/feminino/cabeca.vrm personagens/propria/masculino/cabeca.vrm
```

Na prévia, uma vista com `s` no fim (`--vistas 0,38,90,90s`) sai em silhueta preta: é onde o erro do perfil aparece.

## Fotografar no Godot

```powershell
godot --path . --script testes/foto_propria.gd -- C:\tmp\a.png rostos
```

Comandos: `rostos`, `cabelos`, `folha`, `expressoes`, `variacoes`, `tracos`, `olhar`, `sombra` e `antes_depois` (este compara com a versão 1, guardada em `personagens/propria_rosto_v1`). `expressoes`, `variacoes` e `antes_depois` aceitam `f` ou `m` no fim. As medidas de referência estão em [docs/PROPORCOES_ROSTO.md](../../../docs/PROPORCOES_ROSTO.md).

## Arquivos

| Arquivo | Faz |
|---|---|
| `gerar.py` | comando único (Python normal) |
| `bl_propria.py`, `bl_exportar.py` | montagem, busto provisório e exportação (Blender) |
| `superficie.py`, `rosto.py` | a superfície da cabeça e a malha do rosto |
| `cabelo.py`, `penteados.py` | touca e mechas; os três penteados |
| `pintura.py` | texturas, pintadas por conta |
| `medir_molde.py` | mede a forma de um modelo e escreve só números; é o único que abre arquivo do VRoid, e o gerador não o usa |
