# Comandos para editar receitas

Dicionário para o Claude Code mudar um `.npc.json` a partir de um pedido em português. O formato está em [RECEITA_NPC.md](RECEITA_NPC.md); aqui fica só o que fazer com cada pedido.

**Para o Alan:** salve o NPC na aba, deixe a aba na tela e peça no Claude Code: "na receita `ana`, deixa o cabelo mais claro". A prévia muda sozinha e Ctrl+Z volta. Para falar em vez de digitar, clique na caixa de texto e aperte **Win+H** (digitação por voz do Windows).

## Como editar (Claude)

1. Abra a receita em `receitas/` (ou na pasta que o ajuste do projeto disser). Sem nome no pedido e com mais de uma receita, pergunte qual.
2. Mude **só** os campos do pedido e deixe o resto igual, inclusive campos e módulos que você não conhece.
   - **`id`: nunca mude.** É por ele que o jogo reconhece o NPC. Num **arquivo novo** feito a partir de outro (variação, versão homem), apague a linha `"id"`: o plugin põe outro ao salvar.
   - **`catalogo`: não mude.** É a versão do catálogo em que a semente vale.
3. `travas` só vale para o sorteio: não impede um pedido direto do Alan. Num pedido vago ("deixa mais nobre", "faz variações"), respeite as travas. Ao escrever na `ficha`, ponha também a trava do campo (`"ficha:nome"`, `"ficha:profissao"`, `"ficha:frase"`), senão o próximo sorteio troca o texto.
4. Confira que o id existe no catálogo da base **daquela** receita e que as peças não brigam. Peça errada não dá erro: a prévia avisa e a deixa de fora.
5. Diga em uma linha o que mudou (peça ou cor de antes → de agora).

## Onde achar os valores

| O quê | Onde |
|---|---|
| Peças que existem | `personagens/female/pecas/catalogo.json` ou `personagens/male/pecas/catalogo.json`: `nome` é o id, `tipo` é o encaixe. O arquivo é grande: busque só as linhas `"nome"` |
| Como a peça é | `previas_pecas.png` na mesma pasta (todas, com o id embaixo) ou `_previas/<id>.png`. **Olhe a figura antes de escolher**: o id não descreve a peça |
| Encaixes, conflitos e `fora_do_sorteio` | `addons/fabrica_personagens/bases/<base>.tres` |
| Paletas de cor | `paletas` e `paletas_extras` em `addons/fabrica_personagens/nucleo/perfil_de_base.gd`; o `.tres` da base pode trocar |
| Peças, cores, itens e emblema de cada tipo de NPC | `addons/fabrica_personagens/perfis/*.tres` e `perfis/*.tres` do projeto (nos mais antigos, as cores estão em números de 0 a 1: converta para `#rrggbb`) |
| Itens que a prévia desenha | `addons/fabrica_personagens/itens/*.itens.json`: busque só as linhas `"id"` |
| Etiquetas que pesam no sorteio | `addons/fabrica_personagens/etiquetas/*.etiquetas.json` e `etiquetas/` do projeto |
| Cores de cada região | `addons/fabrica_personagens/regioes/*.tres` |
| Pais e filhos | `parentesco` na receita; os filhos de um NPC são as receitas da pasta cujo `parentesco.pais` tem o id dele |
| Módulos e seus campos | `modulos/*.modulo.json` (do projeto) e `addons/fabrica_personagens/modulos/*.modulo.json` (exemplos: `vida` e `equipamento`) |
| Peça que saiu e a substituta | `removidas` em `addons/fabrica_personagens/catalogos/versoes.json` |
| Nomes, profissões e frases | `addons/fabrica_personagens/fichas/banco.tres` e os `.tres` dos perfis. São sugestões: texto novo, original e em português, também vale |

As paletas são sugestões: qualquer `#rrggbb` vale. As peças `_f` são da base feminina e as `_m`, da masculina. O mesmo número de **cabelo** não é o mesmo penteado nas duas.

## Base própria (o NPC novo)

A tabela abaixo nasceu para o boneco do VRoid. Numa receita com `base` `propria_*` vale o que muda aqui:

- Peças: só as de `--listar=pecas` do `pedir.gd` (uma roupa por sexo, poucos cabelos). Não há catálogo em `personagens/female` para ela.
- Cor por peça: `cores.roupa`, `cores.blusa`, `cores.calca`, `cores.couro`.
- Criança: existe (peças 71 a 74, com a roupa completa); veja **Criança**, abaixo. Sem `rosto` nem `olhos` em `pecas`.
- Depois de mudar, asse de novo: [GUIA_DE_USO](GUIA_DE_USO.md#3-ver-e-mudar-um-npc).
- **Receita antiga** (`base` `vroid_*`) não vira NPC de jogo. Pedido para "passar para a base nova": não troque a base à mão; rode o [conversor](RECEITA_NPC.md#converter-receita-antiga).

## Pedido → campo

| Pedido | O que mudar |
|---|---|
| "cabelo mais claro / mais escuro / ruivo" | `cores.cabelo` **e** `cores.sobrancelha` (só o sorteio as junta sozinho). Mais claro = o próximo tom mais claro da paleta. Sem cor na receita, o ponto de partida é `cor_da_textura`, no `.tres` da base |
| "pele mais morena", "olhos verdes" | `cores.pele`, `cores.olhos` |
| "volta a cor original" | apague o alvo de `cores` |
| "roupa azul" | `cores.roupa`: tinge **todas** as roupas e o calçado juntos e só escurece ou puxa o tom. Roupa escura não clareia; nesse caso, troque a peça |
| "troca a bota", "outro cabelo", "cabelo comprido" | `pecas.calcado`, `pecas.cabelo`: outro id do mesmo encaixe |
| "mais gordo", "magrinha" | `formas.peso_geral` (−0,6 a 1,0; um passo = 0,3). Move várias formas juntas sem mexer nas outras; para barriga só, `corpo_barriga` |
| "forte", "barrigudo", "ombros largos" | `formas`: `corpo_musculo`, `corpo_barriga`, `corpo_ombros`... Um passo = 0,3 a 0,5. Os ids e limites de cada base estão em `formas`, no `.tres` dela. Tirar: apague o id. Criança não usa |
| "mais alto", "mais baixo" | `altura` (1 = como veio; 0,9 a 1,1; um passo = 0,05). Escala o personagem inteiro |
| "mais velho", "uns 70 anos", "mais novo", "volta ao normal" | `idade`: `"velho"`, `"jovem"`; tirar o campo (ou `"adulto"`) volta ao NPC como foi feito, sem perder nada. O cabelo e a sobrancelha viram grisalho ou branco sozinhos ao montar: a `cores.cabelo` da receita não muda, então voltar ao normal traz a cor de volta. Para "mais velho ainda": some `formas` de rosto e corpo à mão. "Quando era criança": veja **Criança**, abaixo |
| "nariz maior", "rosto mais fino", "queixo comprido" | `formas`: `rosto_nariz`, `rosto_fino`, `rosto_queixo`, `rosto_mandibula`, `rosto_macas`, `rosto_olhos` (os dois últimos são sutis) |
| "outro rosto", "cara de bruto", "olhos puxados" (base própria) | `pecas.rosto` e `pecas.olhos`: feição e tipo de olho, que combinam à vontade ([nomes e números](RECEITA_NPC.md#base-própria)). Tirar `pecas.olhos` volta ao olho que veio no rosto |
| "tira o sapato", "careca" | apague o encaixe de `pecas` |
| "põe um vestido" | `pecas.vestido`, e apague `cima`, `baixo` e `conjunto` |
| "põe calça e camisa" | `pecas.cima` e `pecas.baixo`, e apague `vestido` e `conjunto` |
| "põe o conjunto de..." | `pecas.conjunto`, e apague tudo menos `cabelo` |
| "deixa mais nobre", "cara de guarda" | peças **e** cores tiradas do `.tres` do perfil, mais `perfil` (e `classe`, em `heroi`, `chama` e `mare`), e os itens em `modulos.equipamento.campos`. Mudar só `perfil` não muda a aparência |
| "o nome dela é Ana, padeira" | `ficha.nome` e `ficha.profissao`, e em `travas`: `"ficha:nome"`, `"ficha:profissao"` |
| "dá um nome e uma frase pra ela" | `ficha.nome`, `ficha.frase` (combinando com sexo e perfil), com as travas |
| "ela é do litoral", "cores de montanha" | `regiao` **e** as cores tiradas do `.tres` da região. Mudar só `regiao` não muda a aparência |
| "o sonho dela é ver o mar", "ele tem medo de altura" | `modulos.vida.campos`: `familia`, `sonho`, `medo`, `perda`, `segredo` (textos), `fala` (lista de textos). Módulo que ainda não está no NPC: `"vida": { "versao": 1, "campos": { ... } }`, com a `versao` da definição |
| "põe um escudo na mão esquerda", "dá uma espada pra ele" | `modulos.equipamento.campos`: `cabeca_topo`, `cabeca_meio`, `cabeca_baixo`, `armadura`, `botas`, `capa`, `mao_direita`, `mao_esquerda`, `acessorio_1`, `acessorio_2`. A prévia mostra os itens de `addons/fabrica_personagens/itens/*.itens.json` (procura o nome no texto): nas mãos, nas costas (`capa`), na cintura (`acessorio_1` e `2`) e na cabeça (`cabeca_topo`). O resto fica só anotado: avise. Não mexa em `sorteados`: o que você escreve o sorteio respeita |
| "põe o emblema da lua nas costas", "a guilda dela é a Chama" | `emblema`: `desenho` (`lua`, `chama`, `onda`, `arvore`, `torre`, `estrela`, `martelo`), `lugar` (`peito`, `centro`, `ombro`, `costas`) e, se pedirem, `cor_1` (fundo) e `cor_2` (desenho). Tirar: apague o campo |
| "ela é vaidosa", "ele é temido na cidade" | `etiquetas`: `["vaidosa"]`. Conhecidas: vaidoso, desleixado, humilde, discreto, valente, temido, famoso, respeitado, procurado, desconhecido (no feminino também); outro texto fica só anotado. Só pesa no **próximo sorteio**: para mudar já, troque também peças e cores |
| "cria um perfil de pescador" | arquivo novo em `perfis/` do projeto, a partir de um parecido: [RECEITA_NPC.md](RECEITA_NPC.md#criar-um-perfil) |
| "anota que ela gosta de pão" | não há campo para isso: `modulos.vida.livres`, `"Comida preferida": "pão"` |
| "cria um módulo de fama" | arquivo novo `modulos/fama.modulo.json`, no formato de [RECEITA_NPC.md](RECEITA_NPC.md#módulos). Mudou um que já existe: suba a `versao` |
| "ele perdeu a espada", "está ferido" (durante o jogo) | é **estado**, não receita: fica no `.estado.json` ou no save do jogo |
| "não mexe mais no cabelo" | `travas`: `"cabelo"` trava a peça e `"cor:cabelo"`, a cor; `"item:equipamento/mao_direita"`, um item; `"emblema"`, o emblema |
| "faz ela sorrir", "ele está assustado", "chorando" | `expressao`: `feliz`, `triste`, `cansado`, `assustado`, `chorando`, `rindo`, `bravo` (`neutro` = apagar a linha), e `expressao_forca` de 0 a 1 para menos. Se for criança, as mesmas (sem arma na mão) |
| "põe ela de braços cruzados", "mais cansado", "mais firme" | `pose`: `natural`, `firme`, `altivo`, `timido`, `cansado`, `relaxado`, `recatado`. Criança: sem `firme` e `altivo`. Pose nova (de braços cruzados, por exemplo) é arquivo novo `poses/<nome>.poses.json`: [RECEITA_NPC.md](RECEITA_NPC.md#expressões-olhar-e-poses) |
| "faz uma expressão de desconfiada" | arquivo novo `expressoes/<nome>.expressoes.json`, com `formas` (nomes `Fcl_...` e pesos de 0 a 1) |
| "põe uma tatuagem de lua no braço", "bordado na barra", "tira a tatuagem", "bordado mais claro" | `decalques`: a lista na ordem (a última por cima). Ids, lugares e campos em **Camadas e marcas** do [RECEITA_NPC.md](RECEITA_NPC.md). Ao mudar uma que tem `"sorteada": true`, apague essa palavra, para o sorteio não a trocar. Manga comprida esconde tatuagem no braço: avise. Bordado na barra precisa de vestido ou peça de cima |
| "põe barba", "tira o bigode", "barba ruiva", "mais velho, com rugas", "sardas", "uma pinta perto da boca", "batom vermelho" | `decalques` também: `barba_curta`, `barba_cheia`, `barba_por_fazer`, `barba_bigode`, `barba_cavanhaque`, `barba_costeletas`, `rugas_*`, `maquiagem_*`, `sardas_leves`, `sardas_fortes`, `pinta`, `pintas_tres`. Uma barba só por NPC: troque o `desenho`, não some. Sem `cor`, a barba tem a cor do cabelo. Só na base própria. Criança: só sardas e pintas |
| "usa este desenho meu" | PNG com fundo transparente em `res://desenhos`, e o nome do arquivo vira o `desenho` (limites no RECEITA_NPC) |
| "ela pisca demais", "olha para o jogador" | é do jogo (arquivo `execucao/rosto_vivo.gd`), não da receita |
| "faz um filho da Ana com o Beto", "o filho dos dois" | arquivo novo, **sem a linha `"id"`**, com `base`, `sexo` e as peças de uma base só. Aparência: pele, olhos e cabelo (e `cores.sobrancelha` igual ao cabelo) de uma das receitas, da outra ou um meio-termo (média das cores `#rrggbb`, mexida só um pouco); o penteado de um dos pais, ou o mais parecido da base do filho se for de outro sexo (confira na figura); roupa **não** herda: tire do `.tres` do perfil, como num adulto; `ficha` nova com o sobrenome de um dos pais; e `parentesco`: `{"pais": ["<id da Ana>", "<id do Beto>"]}` com os ids que estão nas receitas deles (se um não tiver `id`, peça para salvar na aba antes). Não mude a receita dos pais. Para vários irmãos, a aba **Família** faz na hora |
| "faz ela criança", "um filho pequeno deles" | veja **Criança**, abaixo. Filhos crianças: aba **Família**, caixa **Criança** |
| "faz uma versão homem" | arquivo novo, sem a linha `"id"`: `base`, `sexo` e **todas** as peças trocadas pelas da outra base, conferidas na figura |
| "faz 5 variações" | veja abaixo |

**Variações:** crie `<nome>_v1.npc.json` a `<nome>_v5.npc.json`, sem mexer no original nem sobrescrever arquivo que já exista, e **sem a linha `"id"`**. Em cada uma, mude 2 ou 3 coisas (cabelo, uma peça, cor da roupa ou do cabelo) e mantenha `base`, `perfil`, pele e travas, salvo pedido. Peças e cores saem do `.tres` do perfil, se houver, e nunca do `fora_do_sorteio`. A aba só acompanha o arquivo aberto: o Alan abre cada variação para ver. Mudar só a `semente` **não** cria variação. Se o Alan só quer ver opções, o botão **Variações do NPC da tela** (aba Lote) faz na hora. Para muitos NPCs de uma vez ("20 guardas"), é a aba **Lote**: perfil, região, sexo, quantidade, marcar os bons e **Salvar marcados**.

**Criança:** melhor pedir ao Alan para ligar a caixa **Criança** na aba (ela guarda as escolhas de adulto e as traz de volta). No arquivo: `"idade": "crianca"` **e a roupa infantil completa** em `pecas`: `cima` + `baixo` + `calcado`, ou `vestido` + `calcado`, só com peças que o `catalogo.json` marca como `"infantil": true` (números 71 em diante). Faltando uma, ou com peça de adulto no meio, **nada aparece na prévia**. Cabelo: um dos `cabelos_infantis` do `.tres` da base. Sem `perfil`, `classe`, `etiquetas`, `formas`, `altura` nem `emblema`, e sem arma ou outro item que não seja `"infantil": true`. Em `ficha.profissao` vai um **afazer** ("ajuda na horta"), nunca um ofício de adulto. Ao passar um adulto para criança à mão, deixe os campos de adulto no arquivo: ao abrir, o plugin os guarda em `guardado`. Não escreva em `guardado`. Não ponha criança como pai ou mãe.

## O que ainda não dá

Diga que não dá e ofereça o mais próximo; não invente campo nem id.

| Pedido | Situação |
|---|---|
| criança em roupa de combate, com perfil, arma ou emblema; roupa de adulto em criança | não existe, por regra do dono: só a roupa infantil comum |
| cabelo ralo, dentes, barba comprida com volume | não há: a barba é pintada na pele |
| barba, maquiagem, tatuagem ou rugas em criança | não existe, por regra do dono: só sardas e pintas |
| sujeira, desgaste, ferido, choro, caído, cicatriz (no corpo ou no rosto), luto, festa | existem, mas são **estado** do jogo (`marcas` no `.estado.json`), não receita: na aba **Camadas** dá para ver na prévia |
| tatuagem ou bordado de adulto em criança | não existe, por regra do dono |
| animação, gesto | `animacoes`, Bloco C |
| cor só da calça ou só da bota; estampa | hoje há uma cor para a roupa toda |
| cabelo mais comprido ou mais curto que os do catálogo | escolha outro cabelo |
| capa, óculos, colar, anel **na prévia** | dá para anotar em `modulos.equipamento`, mas não há desenho deles; armadura, botas e luvas (`pecas.maos`, só na base própria) são peças, não itens |
| usar peça feminina na base masculina, ou o contrário | cada base só usa o próprio catálogo |
| sortear ou gerar lote pelo Claude Code | **existe**: `godot --headless --path . --script ferramentas/godot/pedir.gd -- "12 camponeses e 2 guardas" --cidade=nome` (sorteia, grava as receitas e assa; também por descrição de adultos e por JSON). Veja [PEDIDOS.md](PEDIDOS.md); `--listar` diz o que se pode pedir e `--so-mostrar` mostra sem gravar |

## Se a prévia não mudou

- A receita aberta na aba é outra, ou a aba do plugin não está na tela.
- Há mudança não salva na aba: ela pergunta antes de trocar.
- O JSON ficou inválido (vírgula sobrando, aspas faltando): o aviso diz a linha e o NPC anterior continua.
