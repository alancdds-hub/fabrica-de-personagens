# Base própria: rosto, olhos, cabelo, corpo e roupa (BP1.1, BP1.2, BP2.1 a BP2.4, BP2.6, A21 e BP2.8)

Tudo nosso, por script. Nada é baixado e **o gerador** não abre nenhum arquivo do VRoid: um vigia o para se alguém tentar. O VRoid serve de molde só em números, medidos à parte por `medir_molde.py` (rosto) e `medir_corpo.py` (corpo).

## Gerar

```powershell
python ferramentas\blender\propria\gerar.py              # mulher, homem e criança, uns 40 minutos (16 são dos rostos e 16, da criança)
python ferramentas\blender\propria\gerar.py --sexo f     # só a mulher
python ferramentas\blender\propria\gerar.py --so rosto   # só as feições e os tipos de olho; o resto da pasta fica como está
python ferramentas\blender\propria\gerar.py --so cabelo # só os cabelos, uns 4 minutos, numa pasta que já tem o resto
python ferramentas\blender\propria\gerar.py --so roupa  # só a roupa de roupa.py (de 101 em diante), numa pasta que já tem o corpo
python ferramentas\blender\propria\gerar.py --so costura # só as 51 peças costuradas (51 a 59), uma por minuto, idem
python ferramentas\blender\propria\gerar.py --so costura --sexo f --pecas cima_f51,cabeca_f53   # só estas
python ferramentas\blender\propria\gerar.py --so infantil # só o corpo de criança e as 23 roupas (71 a 74), 8 min por sexo, idem
python ferramentas\blender\propria\gerar.py --saida C:\tmp\prova   # outra pasta, para comparar
python ferramentas\blender\propria\gerar.py --previa C:\tmp\a.png --sexo f --tracos rosto_nariz:1 --expressoes boca_rindo:1
python ferramentas\blender\propria\gerar.py --previa C:\tmp\a.png --sexo m --feicoes 102,103 --olhos 101,104 --vistas 0,38,90
```

Depois de gerar com peça nova ou mudada: `ferramentas/godot/registrar_catalogo.gd` (só peça nova) e `ferramentas/godot/previas.gd` (miniaturas da aba, com janela). O gerador não precisa da pasta do VRoid.

Sai em `personagens/propria/feminino/` e `masculino/` (fora do git):

| Arquivo | O que é |
|---|---|
| `cabeca.vrm` | rosto, olhos e as 20 formas de expressão, no esqueleto definitivo de 54 ossos |
| `cabeca_formas.vrm` | a mesma cabeça com os 13 traços e as correções `expressão@traço` |
| `rosto_f102.vrm` a `rosto_f107.vrm`, `rosto_m102.vrm` a `rosto_m108.vrm` | as outras feições, cada uma com o seu `_formas.vrm`. A 101 é a `cabeca.vrm` |
| `olhos_f101.png` a `olhos_f104.png` (e `m`) | a íris de cada tipo de olho. A forma do olho está em `_formas/rosto_*.json`, com o nome `olhos_f101` etc. |
| `cabelo_*.vrm` | um cabelo por arquivo; os compridos, o rabo e a trança levam ossos que balançam |
| `corpo.vrm` | corpo liso com mãos e pés; começa na beira do pescoço do rosto. **Só aparece vestido** |
| `cima_*`, `baixo_*`, `calcado_*` | a roupa de vila: blusa, corpete e saia, ou camisa e gibão; calça; bota |
| `calcado_*102`, `faixa_*101` | sapato de fivela com meia e faixa de pano com nó (BP2.4) |
| `calcado_*103` a `105`, `maos_*101` e `102` | bota baixa, bota de aço e sapato fino; luvas e manoplas (BP2.8). A luva é a pele da mão para fora, e pesa igual a ela |
| `baixo_f56`, `vestido_f56`, `cima_*56`, `cima_f53` | costuradas também: saia longa, vestido de vila, casaco de comerciante e avental da mulher (BP2.4) |
| `cima_*51` a `ombros_*51` e os outros de 51 a 55 | as 24 peças costuradas: armadura, hábito e túnica, camisas, capuzes, chapéus e ombreiras (BP2.3) |
| as outras de 51 a 59 | as 22 dos ofícios (BP2.8): maga, necromante, Chama, Maré, festa, agiota, guarda, monge, alquimista, lenço no rosto, capuz com lenço e manto de folhas |
| `corpo_infantil.vrm`, `*_*71` a `*_*74` | a criança: cabeça com as 20 expressões, mãos, antebraços e canelas, sem mais nada por baixo da roupa; e as 23 roupas infantis (BP2.6). **Só aparece com a roupa completa** |
| `treino_*` | camiseta, calça e tênis simples, só para conferir as formas; não é para o jogo |
| `catalogo.json` | as peças com nome, encaixe, origem e os pedaços de cor da roupa (`zonas`), no formato que o plugin lê; o rosto é uma peça (`rosto_f101`, `rosto_m101`) |
| `_formas/*.json` | as formas de cada peça, no formato que `nucleo/formas.gd` já lê |
| `_mascaras/*.json` | a pele que cada peça esconde, no formato de `nucleo/mascara_pele.gd` |
| `_mascaras/*__sob__*.json` | o pedaço da calça ou da saia que cada peça de cima esconde (`bl_sob.py`, só adulto). São refeitas sozinhas com `--so roupa` e `--so costura` |
| `*.json` | triângulos, materiais, formas e ossos de cada arquivo; no `corpo.json`, as regiões por perna e por braço |

Na raiz sai `poses.json`, com as poses de conferência usadas nas fotos.

## Mudar medidas

| Quero mudar | Onde |
|---|---|
| Olho, sobrancelha, nariz, boca, orelha, cores de fábrica | `medidas.py`, blocos `FEMININO` e `MASCULINO` (em cm; queixo em z = 0) |
| Uma feição (contorno, sobrancelha, nariz, boca e pintura) | `medidas.py`, `FEICOES`: parte do rosto 101 e diz só o que muda. A 101 é o rosto aprovado e não se mexe. Depois, rodar `python ferramentas/blender/propria/medir_papel_do_rosto.py`: escreve em `bases/propria.camadas.json` onde ficam boca, nariz e olhos, para a barba e as rugas caírem no lugar. Vale também para o rosto da criança |
| Um tipo de olho | `medidas.py`, `OLHOS`: contorno, inclinação, tamanho, íris, `vira` e `plano`. Vale para todas as feições |
| O olho do lado de lá, visto em 3/4 | `medidas.py`, `OLHOS`, `plano`: quantos cm o canto de fora vem para a frente. 0 segue a curva do rosto; perto de 0,8 o olho continua aberto de longe |
| Sombra pintada do rosto (lado do nariz, órbita, maçã, queixo) | `medidas.py`, `desenho` de cada feição; quem pinta é `pintura.py`, `_desenho_do_rosto`. Sem `desenho`, a pintura é a de antes |
| Contorno da cabeça e do pescoço | `medidas.py`, `ANEIS_F` e `ANEIS_M`: anéis do topo (0) à base do pescoço (20) |
| Força de um traço do bonito ao feio | `medidas.py`, `TRACOS` (valor da forma em 1; em -1 é o contrário) |
| Uma forma de expressão | `medidas.py`, `FORMAS_DE_EXPRESSAO` |
| As 8 expressões, montadas com as formas | `expressoes.json` |
| Rostos de exemplo da folha de variações | `rostos.json` |
| Penteado | `penteados_novos.py` (os 12 da BP2.2), `penteados_mais.py` (os 6 da BP2.8; `calva` em `cabelo.py`, `touca`, diz de que altura para cima não há cabelo) e `penteados.py` (os três primeiros, que não se mexem: há receitas com eles). Cada mecha nasce em `raiz`, passa pelos pontos de `via` e acaba na ponta; `solta` diz quanto ela se afasta da cabeça em cada trecho. `forro` põe mechas por baixo, para não abrir vão atrás da franja. Cabelo preso usa `arco` (rente à cabeça até o nó), `pontos` (o rabo) e `caminho` (trança e coque) |
| Quanto o cabelo segue a largura do rosto | `cabelo.py`, `LEVAM_O_CABELO` (os traços) e `acompanhar` (a conta). Vale para todo penteado de `penteados_novos.py` |
| Quanto a íris olha para o lado da pele (olho visível de perfil) | `medidas.py`, `olho.vira`: 0 olha reto para a frente, 1 segue o rosto |
| Até onde o olhar vai | `rosto.py`, `LIMITE_DO_OLHAR`: 17° para os lados, 11° para cima e para baixo; vai também para o `cabeca.json` |

| Corpo: tronco, pernas, braços, mãos, pés, busto, bumbum e juntas | `medidas_corpo.py`: contornos por altura, em cm a partir do chão |
| O que cada forma do corpo faz, e os limites | `formas_corpo.py`, `FORMAS` e `andar` |
| Corte da roupa, folga, comprimento da saia, cano da bota | `roupa.py`: `vila_mulher`, `vila_homem`, `povo_mulher`, `povo_homem`, `calca`, `bota`, `sapato`, `faixa` |
| Cor e pintura da roupa | `pintura_roupa.py`, `CORES` |
| Quais peças costuradas existem, com que molde e cores | `../pecas_proprias.json` (as de adulto, de 51 a 59). `"so_propria": true` = só existe nesta base, e o `costura.py` não a faz |
| Corte e pintura de uma peça costurada | `../bl_moldes_*.py`, os mesmos do `costura.py`: mudar ali muda também a peça do boneco do VRoid. As de `bl_moldes_povo.py` e `bl_moldes_oficios.py` são só daqui |
| Triângulos de cada peça costurada e o que recebe a cor da receita | `bl_recostura.py`, `TETO` e `PANOS` |
| Criança: rosto, tamanho, mãos e canelas | `corpo_infantil.py`; o corte das roupas, em `../bl_moldes_infantil.py` (serve também ao boneco do VRoid); triângulos, em `bl_infantil_proprio.py`, `TETO` |
| Onde cada osso manda | `pesos.py`, `do_lugar`: contas por lugar, iguais na pele e na roupa. `COLO`: quanto a frente da saia curta segue a canela ao sentar; `COMPRIDA`: quanto a saia comprida se divide entre as pernas |
| Folga entre as camadas de uma peça costurada, do quadril para baixo | `bl_recostura.py`, `soltar_as_camadas` e `afundar_o_forro` |
| Uma peça que fura outra: ombreira, couraça, capuz, cava da manga, estola na saia | `bl_recostura.py`: `assentar`, `seguir_as_placas`, `sobre_outra_roupa`, `costurar_a_cava` e `afundar_sob_as_faixas` |

A malha é montada **uma vez**, no rosto neutro, e as formas só movem pontos; mudar uma medida refaz a malha e as formas juntas. Depois de mudar, gere e olhe a folha: olho fechado, boca aberta e os traços em 1 e em -1.

## Corpo e roupa

A malha do corpo e a da roupa saem das **mesmas linhas e colunas**: a roupa é a superfície do corpo com uma folga. As formas são contas no espaço, aplicadas igual nas duas. Por isso a pele não atravessa o pano, e peça nova feita por este caminho já nasce com formas, pesos e máscara.

As **peças costuradas** (`bl_recostura.py`) vão por outro caminho: os moldes do `costura.py` vestem o nosso corpo, a malha é enxugada até o teto de triângulos, as formas vêm do ponto de pele mais perto e a máscara é calculada como nas outras. Por não serem as linhas do corpo, olhe a folha depois de mexer: `testes/foto_base_propria.gd` com `costura`, `costura_perto`, `povo`, `povo_perto`, `oficios` ou `oficios_perto` (trajes combinados, andando e sentado), e `f` ou `m` no fim.

**Toda barra usa os pesos de `pesos.do_lugar`** (`pesar_a_saia`), e não os do molde: com contas diferentes a perna atravessa o pano ao andar e ao sentar (A21). Para ver se uma roupa atravessa outra: `encaixe` e `encaixe_perto` no mesmo script, com `f` ou `m` e, se quiser, a página (dez roupas por página).

Prévia rápida, sem exportar:

```powershell
python ferramentas\blender\propria\gerar.py --previa C:\tmp\a.png --sexo f --corpo --roupa vila --poses natural,sentado --formas "busto:1+quadril:-1" --vistas 0,38,90,180
```

`--roupa` é `vila` ou `treino`; `--poses` são os nomes de `poses.py`. Foto para mostrar a alguém é sempre com roupa.

Conferir de novo depois de mudar medida, peso ou roupa:

```powershell
godot --headless --path . --script testes/testar_origem.gd -- personagens/propria/feminino/corpo.vrm personagens/propria/feminino/cima_f101.vrm
blender -b --python ferramentas\blender\propria\medir_distancia.py -- C:\tmp\d.json personagens\propria\feminino\corpo.vrm personagens\female\pecas\corpo_careca.vrm
```

A segunda mede quanto da nossa pele cai em cima da de outro corpo ([números de hoje](../../../docs/PROPORCOES_CORPO.md#prova-de-que-não-é-cópia)).

Fotos no Godot, com as formas e as máscaras lidas pelo código do plugin:

```powershell
godot --path . --script testes/foto_corpo.gd -- C:\tmp\a.png corpo
```

Comandos: `corpo`, `molde`, `formas_vila`, `formas_treino`, `pessoas`, `posicoes`, `maos`, `pescoco` e `rosto` (antes e depois, com a contagem de pontos diferentes). `formas_*` e `posicoes` aceitam `f` ou `m` no fim. `molde` precisa da pasta do VRoid.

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

Feições e tipos de olho, montados pelo plugin: `testes/foto_base_propria.gd` com `antes_depois`, `feicoes`, `olhos`, `pares` (todas as feições com todos os olhos) ou `expressoes_dos_olhos`, e `f` ou `m` no fim.

Comandos do `foto_propria.gd`: `rostos`, `cabelos`, `folha`, `expressoes`, `variacoes`, `tracos`, `olhar`, `sombra` e `antes_depois` (este compara com a versão 1, guardada em `personagens/propria_rosto_v1`). `expressoes`, `variacoes` e `antes_depois` aceitam `f` ou `m` no fim. As medidas de referência estão em [docs/PROPORCOES_ROSTO.md](../../../docs/PROPORCOES_ROSTO.md).

## Arquivos

| Arquivo | Faz |
|---|---|
| `gerar.py` | comando único (Python normal) |
| `bl_propria.py`, `bl_corpo.py`, `bl_exportar.py` | montagem do rosto, do corpo e da roupa, e exportação (Blender) |
| `superficie.py`, `rosto.py` | a superfície da cabeça e a malha do rosto |
| `cabelo.py`, `penteados.py`, `penteados_novos.py`, `penteados_mais.py` | touca, mechas, tranças e como o cabelo segue o rosto; os três primeiros penteados; os 12 da BP2.2; os 6 da BP2.8 |
| `corpo.py`, `medidas_corpo.py`, `pesos.py` | a superfície e a malha do corpo, os números e os pesos |
| `formas_corpo.py` | as 11 formas de adulto de cada sexo |
| `roupa.py`, `pintura_roupa.py` | corte e pintura das peças |
| `bl_recostura.py` | costura no nosso corpo as peças dos moldes `../bl_moldes_*.py` (BP2.3, BP2.4 e BP2.8) |
| `bl_sob.py` | quais pedaços da calça e da saia cada peça de cima esconde (A21) |
| `corpo_infantil.py`, `bl_infantil_proprio.py` | o corpo de criança (números e malha) e a montagem dele e das roupas infantis (BP2.6) |
| `catalogo.py` | escreve o `catalogo.json` e as formas do rosto que o plugin lê (Python puro; roda sozinho no fim do `gerar.py`) |
| `poses.py` | poses de conferência |
| `pintura.py` | texturas, pintadas por conta |
| `medir_molde.py` | mede a cabeça de um modelo e escreve só números |
| `medir_corpo.py`, `medir_distancia.py` | idem, para o corpo. Só os três `medir_*` abrem arquivo do VRoid, e o gerador não usa nenhum |
