# Scripts do Blender (etapa F2)

Separam as peças exportadas pelo VRoid e criam as formas de corpo e rosto.
Rodam o Blender por linha de comando (sem abrir janela). Nada daqui mexe nos `.vrm`
de origem; tudo sai em `personagens/<sexo>/pecas/` (fora do git).

## Instalar (uma vez)

```powershell
powershell -ExecutionPolicy Bypass -File ferramentas\blender\instalar_blender.ps1
```

Blender 4.5 LTS portátil em `%LOCALAPPDATA%\Programs\Blender\` + add-on **VRM format**
(saturday06, pelo repositório de extensões do Blender). Outro Blender: `--blender C:\...\blender.exe`
ou a variável `FABRICA_BLENDER`.

## 1. Separar as peças (F2.1)

```powershell
python ferramentas\blender\separar.py            # tudo, feminino e masculino (~12 min cada)
python ferramentas\blender\separar.py --teste    # só 1 peça de cada tipo
python ferramentas\blender\separar.py --sexo f --so cima_f01,cabelo_f04
python ferramentas\blender\separar.py --refazer  # refaz o que já saiu
```

Lê `personagens/<sexo>/cabelos/*.vrm` e `roupas/*.vrm` com nome no padrão
(`cabelo_f04.vrm`, `cima_m01.vrm`...; `_incompleto` e nomes antigos ficam de fora).
O corpo base é `Female Model.vrm` / `Male Model.vrm` (careca, sem roupa).
Retoma de onde parou: peça já separada e mais nova que a origem é pulada.

Saída em `personagens/<sexo>/pecas/`:

| Arquivo | O que é |
|---|---|
| `corpo_careca.vrm` | corpo base só com pele e rosto (e as molas do busto) |
| `<tipo>/<nome>.vrm` | a peça sozinha, VRM 1.0, no **mesmo esqueleto** da base, com materiais MToon e as molas (spring bones) dela |
| `<tipo>/<nome>.json` | malhas, materiais, ossos extras, molas, salto, quanto da pele cobre, avisos e notas |
| `_mascaras/<nome>.json` | a pele que a roupa tapa (item 4) |
| `catalogo.json` | todos os `.json` juntos (para o catálogo do plugin) |
| `relatorio.txt` | resumo para ler |
| `previas_pecas.png` | corpo careca + cada peça, de frente, para conferir o encaixe |
| `<tipo>/<nome>.erro.txt` | só se a peça falhar |

Como separa:
- **Cabelo**: a malha do cabelo + a "touca" (`HairBack`, material `*_HAIR` que vem dentro da malha do corpo). Saem duas malhas: `<nome>` e `<nome>_base`.
- **Roupa** (cima, baixo, vestido, calçado, conjunto): as faces da malha do corpo com material que não é pele.
- Sai o rosto e a pele. Saem as molas que só usam ossos da base (busto), porque o corpo já tem.
- **Salto**: calçado de salto faz o VRoid levantar o corpo inteiro (todos os ossos sobem igual).
  A peça é descida para o esqueleto da base e o `.json` guarda `salto_mm`: **o plugin precisa
  levantar o personagem nessa altura** quando usar essa peça.
- Cada peça é reaberta depois de exportada e conferida (VRM 1.0, ossos humanoides, faces).

Campos úteis do `.json` para as próximas etapas:
- `pele_coberta_pct`: quanto da pele o VRoid apagou debaixo da peça (é o que ela esconde; F2.2/A17).
  Calças e calçados do VRoid **não** apagam pele (0%); quem resolve é a máscara (item 4).
- `pele_mexida_max_mm`: quanto o VRoid deformou o corpo para a peça (vestido aperta o busto ~6 mm;
  salto arqueia o pé ~25 mm). A máscara guarda essas posições e o plugin deforma a pele igual.

## 2. Formas de corpo e rosto (F2.3)

```powershell
python ferramentas\blender\formas.py criar           # os dois corpos
python ferramentas\blender\formas.py criar --sexo f --refazer corpo_cintura
```

Cria `pecas/corpo_formas.blend` (para esculpir), `pecas/corpo_formas.vrm` (corpo careca com
as formas) e `pecas/previas_formas.png` (cada forma em 0 e em +1).

Formas (todas de -1 a 1; o negativo faz o contrário):

| Corpo | | Rosto | |
|---|---|---|---|
| `corpo_busto` | busto maior | `rosto_queixo` | queixo mais comprido |
| `corpo_cintura` | cintura mais fina | `rosto_mandibula` | mandíbula mais larga |
| `corpo_quadril` | quadril mais largo | `rosto_fino` | rosto mais fino |
| `corpo_coxas` | coxas mais grossas | `rosto_macas` | maçãs do rosto mais cheias |
| `corpo_ombros` | ombros mais largos | `rosto_nariz` | nariz maior |
| `corpo_bracos` | braços mais grossos | `rosto_olhos` | olhos maiores |
| `corpo_peito` | peitoral maior | | |
| `corpo_barriga` | barriga | | |
| `corpo_peso` | corpo todo mais cheio | | |
| `corpo_musculo` | braços + ombros + peito + coxas | | |

São feitas por conta (regiões dos ossos e medidas do rosto) e servem de **ponto de partida**.
O Alan refina esculpindo no `.blend` (roteiro: [docs/F2_ROTEIRO_FORMAS.md](../../docs/F2_ROTEIRO_FORMAS.md)).
Rodar `criar` de novo **não apaga** o que foi esculpido: só cria as formas que faltam
(a não ser com `--refazer`).

## 3. Copiar as formas para as peças (F2.4)

```powershell
python ferramentas\blender\formas.py copiar                      # regrava todas as peças
python ferramentas\blender\formas.py copiar --teste --saida C:\tmp\formas   # testar sem mexer
```

Cada ponto da peça pega o movimento do ponto mais perto da pele (corpo: força cheia até 4 cm,
some aos 15 cm; rosto → cabelo: até 0,5 cm, some a 3 cm). A peça ganha as mesmas formas com os
mesmos nomes, e o `.json` dela ganha a lista `formas`. Rode depois de esculpir e sempre que
separar peças novas (`separar.py --refazer` apaga as formas das peças refeitas).

## 4. Máscaras da pele sob a roupa (A17)

```powershell
python ferramentas\blender\mascaras.py                  # as que faltam (o separar.py já chama no fim)
python ferramentas\blender\mascaras.py --refazer        # todas de novo (~1 min 20 s as 58)
python ferramentas\blender\mascaras.py --so calcado_f01
```

Para cada roupa, sai `pecas/_mascaras/<nome>.json`. Só lê os `.vrm`; nenhum é alterado. Usa a roupa
do `.vrm` **original**, em que o corpo já vem no jeito da peça, e acha cada ponto de pele pelo UV.

- **O que guarda:** para cada ponto de pele, em quais de 64 direções a peça o tapa. O plugin
  (`nucleo/mascara_pele.gd`) junta as peças vestidas e esconde a face tapada por todos os lados. Por
  isso as combinações não precisam de cálculo próprio, e a pele perto de barra, gola e punho fica.
- **Transparência** da textura conta como furo. **Perna em saia rodada** (tecido a mais de 6 cm) fica.
- **Pele deslocada:** com calçado de salto o pé arqueia como no VRoid.
- Refazer o `corpo_careca.vrm` refaz todas as máscaras; máscara de outro corpo é ignorada com aviso.
- Ajustes no começo do `bl_mascara.py`: `ANGULO_MAX`, `FOLGA_MAX`, `ALCANCE`, `MERGULHO`.

Conferir (precisa de tela; pele em magenta, parado e em pose, de frente, lado e costas):

```powershell
godot --path . --script testes/foto_pele.gd -- C:\tmp\pele f calcado_f01,cima_f01+baixo_f02 marcar original
godot --path . --script testes/foto_pele.gd -- C:\tmp\pele fm combinacoes marcar juntar
godot --path . --script testes/foto_pele.gd -- C:\tmp\pele fm pecas medir   # pixels a mais e a menos que no VRoid
```

## Arquivos

| Arquivo | Roda em | Faz |
|---|---|---|
| `separar.py` | Python normal | acha o Blender, lista as peças, retoma, relatório |
| `formas.py` | Python normal | executor de `criar` e `copiar` |
| `mascaras.py` | Python normal | executor das máscaras de pele |
| `bl_mascara.py` | Blender | calcula as máscaras (não usa o add-on VRM) |
| `bl_separar.py` | Blender | separa uma lista de peças |
| `bl_formas.py` | Blender | cria e copia formas |
| `bl_previa.py` | Blender | renderiza as folhas de prévia |
| `bl_comum.py` | Blender | funções comuns |
| `instalar_blender.ps1` | PowerShell | instala Blender + add-on VRM |
