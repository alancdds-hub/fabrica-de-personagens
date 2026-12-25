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

Formas (o negativo faz o contrário; os limites de cada uma estão em `formas_dados.py` e no `.tres` da base):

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

No plugin aparecem 9 de corpo e 6 de rosto por base (`formas` no `.tres`, com nome e limites): `corpo_peito`
quase não se vê no feminino e `corpo_busto` não serve ao masculino. Criança não usa formas (item 6).

## 3. Copiar as formas para as peças (F2.4)

```powershell
python ferramentas\blender\formas.py copiar                      # as que faltam ou ficaram velhas
python ferramentas\blender\formas.py copiar --refazer todas      # todas de novo (~50 s por corpo)
python ferramentas\blender\formas.py copiar --so cima_f51
```

**Nenhum `.vrm` muda.** Para cada peça sai `pecas/_formas/<nome>.json`: quanto cada ponto anda em cada forma. O
plugin (`nucleo/formas.gd`) soma isso só quando a receita pede; com tudo em zero a malha é a de sempre. Apagar a
pasta `_formas` desfaz tudo. O `separar.py` e o `costura.py` já copiam as formas das peças que fazem.

- **Como copia:** cada ponto segue a pele mais perto (corpo: força cheia até 8 cm, some aos 22 cm; rosto → cabelo e
  chapéu: 0,5 a 3 cm), alisado entre vizinhos e entre camadas (forro e pano), sem gastar a folga até a pele.
- **Peça rígida:** `"rigida": true` em `pecas_proprias.json` (placa, elmo, chapéu). O metal cresce com o corpo sem
  marcar as curvas dele, e botão e fivela andam inteiros.
- **Relatório:** `pecas/_formas/relatorio.txt`. "Entra na pele" conta os pontos que passam da pele no pior caso, nos
  extremos e em cinco misturas (`COMBINACOES`, em `formas_dados.py`); acima de 1% sai AVISO. Confira por foto.
- **Forma nova:** entra em `formas_dados.py` (limites) e no `formas` do `.tres` da base; depois `copiar`.

Conferir (precisa de tela):

```powershell
godot --path . --script testes/foto_formas.gd -- C:\tmp\a.png f corpo      # mínimo, zero e máximo de cada forma
godot --path . --script testes/foto_formas.gd -- C:\tmp\a.png m roupas "cabelo_m05+cima_m51+baixo_m51"
godot --path . --script testes/foto_formas.gd -- - f custo                 # tempo e memória
```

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

## 5. Fazer uma peça nova (A18.0)

Roupa feita por nós, só com script (número de 51 a 99; origem em `docs/ORIGEM_ASSETS.md`). A peça é um conjunto
de **grades** de pontos (tronco, manga, cinto, placa) em volta do corpo, que só serve de manequim: dá as medidas e
os pesos dos ossos. A textura é pintada por conta, em metros: um galão de 1 cm tem 1 cm em qualquer parte.

1. **Lista:** uma linha em `pecas_proprias.json` por corpo (`vestido_m51`, `vestido_f51`), com `rotulo`, `molde`
   (`arquivo.funcao`) e `opcoes`. Peça igual com outras cores é só outra linha com outras `opcoes`.
2. **Molde:** uma função em `bl_moldes_*.py` que recebe `(m, op)` e devolve `(grades, telas, lado)`. Comece por um
   parecido: `tunica.habito` (peça longa), `camisa.*` (parte de cima com `Camisa`: mangas, colete, cinto, bolsa,
   gola), `armadura.*` (placas e calça), `cabeca.*` (chapéu; diz também como o cabelo se ajeita). Escreva as medidas
   em função da altura do corpo (`k = m.altura / 1.738`), para o mesmo molde servir a todos. `Grade.fixo` é para
   metal, couro e palha, que não mudam com a cor da roupa.
3. **Costurar:** `python ferramentas\blender\costura.py --so vestido_m51` faz a peça, a máscara da pele, a miniatura
   e o `catalogo.json`.
4. **Ver em pose**, com o NPC inteiro, e corrigir até ficar boa ao lado das do VRoid:
   `godot --path . --script testes/foto_roupa.gd -- C:\tmp\a.png m "cabelo_m05+vestido_m51+calcado_m03:roupa=8fa6cc"`
5. **Registrar** tudo de uma vez: `godot --headless --path . --script ferramentas/godot/registrar_catalogo.gd`.
   A peça entra no `versoes.json`; no perfil, ponha-a num traje com `desde_catalogo`, para as sementes antigas não
   mudarem. Confira com `testes/testar_roupas.gd`.

O que costuma dar errado: pele aparecendo na gola (afaste o pano: `m.afastar`), saia que não abre no passo
(`pesos_da_saia`), pano que estica na axila (`alisar_pesos`) e remendo que pisca no pano (`faixa_sobre` mais alta).

## 6. Corpo e roupa de criança (A16)

```powershell
python ferramentas\blender\costura.py --infantis            # corpo infantil + as roupas que faltam ou ficaram velhas
python ferramentas\blender\costura.py --infantis --refazer  # tudo de novo (~14 min os dois corpos)
python ferramentas\blender\infantil.py --refazer --sexo f   # só o corpo
```

- **Corpo** (`pecas/corpo_infantil.vrm` e `.json`): sai do `corpo_careca.vrm`, no mesmo esqueleto, com as medidas de
  `MEDIDAS` (1,25 m, iguais para menino e menina). Só fica a pele que a roupa mostra; tronco, ombros, coxas e pés
  **não existem**, e canela, antebraço e pescoço são tubos lisos. O `cabeca` do `.json` diz quanto encolher o cabelo.
- **Roupas:** linhas com `"infantil": true` no `pecas_proprias.json` (números de 71 em diante), moldes em
  `bl_moldes_infantil.py`, costuradas no `ManequimInfantil` (tubos lisos, só na memória). O catálogo sai com
  `"infantil": true`, sem o qual a trava não deixa vestir. A prévia mostra só a roupa.
- **Regra do dono:** roupa comum de vila, folgada e discreta. Nenhuma foto sai sem a roupa completa: o montador devolve
  null. Ver em pose: `foto_roupa.gd -- C:\tmp\a.png f "cabelo_f06+cima_f71+baixo_f71+calcado_f71:idade=crianca"`.
- Depois de acrescentar peça, `registrar_catalogo.gd`, como no item 5.

## Arquivos

| Arquivo | Roda em | Faz |
|---|---|---|
| `separar.py` | Python normal | acha o Blender, lista as peças, retoma, relatório |
| `formas.py` | Python normal | executor de `criar` e `copiar` |
| `mascaras.py` | Python normal | executor das máscaras de pele |
| `bl_mascara.py` | Blender | calcula as máscaras (não usa o add-on VRM) |
| `bl_separar.py` | Blender | separa uma lista de peças |
| `bl_formas.py` | Blender | cria as formas no corpo careca |
| `bl_formas_pecas.py` | Blender | copia as formas para as peças (não usa o add-on VRM) |
| `infantil.py` | Python normal | executor do corpo de criança (o `costura.py --infantis` chama) |
| `bl_infantil.py` | Blender | corpo de criança e o manequim liso das roupas infantis |
| `bl_moldes_infantil.py` | Blender | moldes das roupas infantis |
| `formas_dados.py` | os dois | limites e misturas de conferência |
| `costura.py` + `pecas_proprias.json` | Python normal | faz as peças nossas da lista |
| `bl_costura.py` | Blender | chama o molde, monta malha, textura e material, exporta |
| `bl_molde.py`, `bl_pintura.py` | Blender | biblioteca: grades e pesos; tinta |
| `bl_moldes_*.py` | Blender | os moldes: túnica, camisa, armadura, cabeça |
| `bl_previa.py` | Blender | renderiza as folhas de prévia |
| `bl_comum.py` | Blender | funções comuns |
| `instalar_blender.ps1` | PowerShell | instala Blender + add-on VRM |
