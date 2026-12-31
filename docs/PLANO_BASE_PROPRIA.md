# Plano da base própria (BP0)

Feito em 25/12/2026. É plano: nada do plugin foi programado e nenhum modelo final foi feito.

## Resumo para o dono

**O caminho.** Vamos fazer os nossos personagens do zero, por programa, no Blender que já está no PC. Um arquivo nosso diz a medida de cada parte (largura do rosto, tamanho do olho, busto, quadril, altura) e o programa desenha a pessoa. Não precisa baixar nem instalar nada, não custa nada, e nada vem do VRoid nem de ninguém.

**Por que este.** Testei antes de recomendar. Em poucas rodadas, o programa fez uma mulher e um homem em estilo anime, com olhos, cabelo, sorriso, olhos fechados, sombra limpa no rosto e corpo que muda de forma quando se muda um número. As fotos estão em `fotos_npcs/bp0_cabeca_do_zero.png`, `bp0_cabeca_variacoes.png` e `bp0_corpo_do_zero.png`. São rascunhos: o cabelo está achatado em cima, as mãos são simples e os ombros largos demais. Mas mostram que dá.

**Se não ficar bonito.** O rosto continua nosso, e o corpo e as mãos partem de um modelo de uso livre que **já está no seu PC** (pacote da Quaternius). A troca acontece se, depois de três tentativas, a mesma parte ainda não passar na foto.

**O que se aproveita.** Quase todo o plugin: a aba, as receitas, o sorteio, os perfis, as famílias, as poses, as marcas, os emblemas e as nossas roupas feitas por programa, que serão costuradas de novo no corpo novo. O que se refaz são os modelos: corpos, rostos, cabelos e as roupas comuns que vinham do VRoid.

**A primeira entrega (BP1).** Uma mulher e um homem nossos, vestidos, com fotos de todos os lados, expressões, e exemplos de busto, bumbum, pernas, peso, altura, bonito e feio. São três sessões curtas: o rosto, o corpo com a roupa, e a ligação com o plugin. No fim você aprova ou pede mudanças. **Nada mais é modelado antes disso.**

**Até o beta no Bosque.** Enquanto você olha as fotos, a fila faz a parte que entrega o NPC pronto para o jogo. Com a aprovação, vêm mais rostos, cabelos e roupas, o bastante para uma cidade de até 60 moradores adultos sem gente repetida. Crianças ficam para logo depois do beta. Mexer no projeto do Bosque continua esperando o seu ok.

**O maior risco** é o acabamento: mãos, ombros e cabelo. Por isso a BP1 é pequena e é conferida por foto a cada passo.

---

## 1. O que foi testado, e o que não foi

Experimentos descartáveis no Blender 4.5.18, por linha de comando. O código está em `fotos_npcs/bp0_rascunho/` (fora do git) e serve de ponto de partida para a BP1. Ele não abre nenhum arquivo do VRoid.

| Teste | Resultado |
|---|---|
| Cabeça anime só por curvas e contas | **Passou.** Reconhecível de frente, 3/4 e lado na segunda rodada |
| Sombra do rosto limpa | **Passou no Blender.** A luz trata o rosto como um ovo liso, e a cor da sombra sai do tom da pele |
| Olhos fechados, boca aberta, sorriso | **Passou**, com defeito: a íris vaza no canto do olho fechado |
| Outra mulher, homem, homem "feio" | **Passou.** Só mudando números |
| Corpo vestido com busto, quadril, coxas, cintura, peso e ombros por número | **Passou.** A diferença se vê de longe |
| Dobrar quadril e joelho (passo) | **Passou** |
| Esqueleto nosso com nomes do Godot, exportado em VRM e aberto pelo `carregador_modelo.gd` | **Passou.** Os ossos conferidos têm os mesmos eixos de repouso dos atuais, então as poses prontas devem servir |
| Sombra limpa **no Godot**, com o MToon | **Não testado.** É a primeira conferência da BP1.1 |
| Ombro com o braço erguido, mão fechada, sentar | **Não testado** |
| Mesma ordem de pontos em todas as formas | **Não testado.** O corpo do rascunho foi remalhado a cada forma; o definitivo não pode ser |

## 2. Caminhos comparados

"Sozinho" quer dizer: dá para fazer por linha de comando, sem o dono.

| Caminho | Qualidade provável em anime | Risco | Licença (conferida em 25/12/2026) | Sozinho | "Nosso"? |
|---|---|---|---|---|---|
| **A. Do zero, por script** (recomendado) | Boa no rosto e nas formas; média em mãos e cabelo até afinar | Acabamento | Não há: tudo é nosso | Sim | **Sim, sem ressalva** |
| **B. Corpo CC0 da Quaternius**, deformado, com a nossa cabeça | Boa no corpo e nas mãos; o corpo de origem é de super-herói e precisa ficar mais leve | Médio: ajustar proporções e formas | [CC0 1.0](https://quaternius.com/packs/universalbasecharacters.html), também escrita dentro do zip | Sim | Livre para usar, mudar e vender; "partiu de um modelo livre" |
| **C. MakeHuman / MPFB 2** | Corpo realista muito bom; o rosto é realista e teria de ser refeito | Médio: instalar extensão; muito trabalho para "animar" | [Malhas, formas e texturas do núcleo em CC0; código GPLv3; o que se gera é de quem gera](https://raw.githubusercontent.com/makehumancommunity/mpfb2/master/LICENSE.md). Packs extras: [a maioria CC0, alguns CC-BY](https://static.makehumancommunity.org/assets/assetpacks.html) | Sim, depois de instalado | Como o B |
| **D. Corpos base da Blender Studio** | Boa escultura, com cabeças estilizadas; pelo que se sabe, sem esqueleto | Médio: falta esqueleto, peso e forma | CC0, segundo a [página de downloads](https://www.blender.org/download/demo-files/). A página recusou a leitura automática e o texto veio do buscador: **conferir à mão antes de baixar** | Sim | Como o B |
| **E. Combinar: corpo CC0 + cabeça, cabelo e roupa nossos** | A melhor garantia para mãos e ombros | Emenda no pescoço | A do corpo escolhido | Sim | Como o B |
| **F. Gerador por IA** | Boa em foto, ruim em jogo: malha suja, sem formas, esqueleto a refazer | **Alto:** não garante que não parece obra de outro | [Hunyuan3D 2.1](https://huggingface.co/tencent/Hunyuan3D-2.1/raw/main/LICENSE) não vale na União Europeia, no Reino Unido nem na Coreia do Sul. [TRELLIS.2](https://huggingface.co/microsoft/TRELLIS.2-4B) é MIT, mas pede 24 GB de vídeo (a placa daqui tem 6). Serviços pagos: só com ok do dono | Em parte | Duvidoso |
| **G. Artista, ou escultura do Alan** | A melhor possível | Custo e prazo; contrato que passe os direitos | A do contrato | Não | Sim, com contrato |

**Dentro do caminho A**, as técnicas:

| Técnica | Uso |
|---|---|
| Superfície definida por curvas, com uma malha fixa assentada em cima | **A escolhida** para rosto e corpo: mesma ordem de pontos em toda forma e expressão |
| Malha-gaiola simples, subdividida uma vez | **A escolhida** para mãos, ombros e virilha, onde a dobra pede linhas bem colocadas |
| Campos de distância e remalha | Só para rascunho: juntam volumes bem, mas mudam os pontos a cada vez, e aí nenhuma forma funciona |
| Modificador Skin do Blender | Não: volume pobre |

### Recomendação

**Caminho A.** É o único que responde "nossos" sem ressalva, não baixa nada, repete sempre igual e guarda no git só o programa e os números. E ajuda no encaixe: **a forma é uma conta no espaço, e a mesma conta empurra o corpo e a roupa**, em vez de copiar depois de um para o outro.

### Plano B e a hora de trocar

Uma **rodada** é: mudar, gerar, fotografar, olhar. Cada parte tem os critérios da seção 5.

| Se isto acontecer | Fazer |
|---|---|
| Mão, ombro ou silhueta do corpo falha no mesmo critério por **3 rodadas** | **B1:** partir do corpo da Quaternius só para corpo e mãos. O zip já está no PC, em `D:\Bosque Errante\downloads verificados\Universal Base Characters[Standard].zip` (129 MB): **copiar** o que for preciso para `personagens/reserva_cc0/`, sem mexer naquela pasta. Anotar em `ORIGEM_ASSETS.md`. Uma sessão a mais |
| O B1 também falha | **B2:** MPFB 2. Precisa do ok do dono, porque instala: extensão 2.0.18, 46 MB, GPLv3 no código e CC0 nos modelos, em [extensions.blender.org](https://extensions.blender.org/add-ons/mpfb/). Serve depois à A28 |
| O **rosto** falha por 3 rodadas, ou o dono reprova duas vezes | Não trocar por IA nem por rosto pronto. O Alan esculpe por cima da nossa malha (a ordem dos pontos se mantém), ou se contrata um artista, com ok dele |

O plano B **nunca** mexe no rosto, no cabelo nem na roupa: é o rosto que faz o personagem ser nosso.

## 3. As partes difíceis

| Parte | Como resolver |
|---|---|
| **Rosto anime** | Superfície por curvas: largura por altura, perfil da frente e de trás, e relevo suave de nariz, bochecha, lábio, queixo e órbita. A malha é montada **uma vez**, no rosto neutro, com anéis em volta de olhos e boca; toda variação só move os pontos. Sempre conferir frente, 3/4, lado e de cima, pois o rosto que só funciona de frente é o erro comum |
| **Olhos** | Branco e íris são peças separadas, um pouco atrás da abertura; a íris é um disco com desenho nosso, preso ao osso do olho. Quando o olho fecha, a mesma forma recua a íris (corrige o vazamento do rascunho). Limites do olhar: os que já existem (26° e 16°) |
| **Sombra limpa** | Três coisas juntas: (1) normais do rosto quase iguais às de um ovo liso, gravadas no arquivo; (2) expressões movem pontos e **não** mudam as normais; (3) cor da sombra calculada da pele, e não fixa. Hoje `pintor.gd` multiplica toda pele por `Color(0.97, 0.81, 0.86)`: é a provável origem do rosa |
| **Expressões, fala, piscar, olhar** | 20 formas próprias, com nomes nossos: piscar (2), olho sorrindo, arregalado, semicerrado, sobrancelha (sobe, desce, triste, brava), boca (a, i, u, e, o, sorriso, triste, cerrada, rindo) e 2 de reserva. Hoje são 57, e as 8 expressões prontas usam só 18. Expressão de rosto inteiro (feliz, bravo...) é soma das nossas formas, não forma à parte |
| **Mãos** | Gaiola de cinco dedos com três linhas por dobra, subdividida uma vez. É a parte menos provada: tem ponto de troca próprio (plano B1) |
| **Pesos em ombro, quadril e joelho** | Peso por distância ao osso com alisamento, igual dos dois lados, no máximo 4 ossos por ponto. O cálculo automático do Blender serviu bem no teste. A roupa recebe o peso da nossa pele mais próxima |
| **Cabelo** | Casca que cobre o couro mais mechas em curva com ponta de folha, e brilho pintado em faixa. Corrigir: volume no alto e nuca. Teto de 8 mil triângulos (hoje há cabelo de 32 mil) e 12 ossos de balanço |
| **UV e texturas** | UV por região (rosto, tronco, cada perna, cada braço, mãos), sem costura à vista. Texturas pintadas por conta, em **branco e cinza**: a cor vem de um número no material, e NPCs diferentes dividem a mesma imagem |
| **Formas por descrição** | Tabela palavra → número (seção 3.1) |
| **Bonito e feio** | Conjunto de traços, não um botão: ver 3.2 |
| **Peso para o computador** | Orçamento em 3.3 |

### 3.1 Formas do adulto

Os nomes das formas atuais continuam (`corpo_peso`, `corpo_busto`, `corpo_quadril`, `corpo_coxas`...), porque sorteio, perfis, idades e famílias já os usam. Entram três: `corpo_gluteo` (separado do quadril), `corpo_panturrilhas` e, no rosto, os traços da seção 3.2.

| Palavra do pedido | Valor |
|---|---|
| muito pequeno, muito fino | −1,0 |
| pequeno, fino | −0,6 |
| médio, ou nada dito | 0 |
| grande, grosso | +0,6 |
| muito grande, muito grosso | +1,0 |

- −1 e +1 são o limite do **natural**: vistos na folha de extremos e ajustados por foto. Nada passa disso.
- **Altura** é escala, como hoje. A faixa sobe para 0,88 a 1,12.
- Pedido em conflito ("magra de pernas grossas") funciona, porque peso e partes são contas separadas que somam.
- **Só adulto.** O corpo infantil não tem nenhuma forma, e as travas atuais (`trava_crianca.gd`, `Formas.valores_de`) continuam iguais. Teste: pedir qualquer forma a uma criança não muda um ponto da malha.

### 3.2 Bonito e feio

- **Bonito:** olhos um pouco maiores, mandíbula limpa, nariz menor, sobrancelha bem desenhada, rosto simétrico.
- **Feio:** nariz grande ou torto, olhos pequenos ou juntos, mandíbula pesada ou queixo curto, sobrancelha grossa, leve assimetria. Cada feio **sorteia 2 ou 3 traços**, para não saírem todos iguais.
- É feição com caráter, de quem existe numa vila: nunca caricatura nem deboche. **Não depende de cor de pele, peso nem idade**, e isso tem teste.

### 3.3 Orçamento por NPC vestido

| | Hoje (VRoid) | Meta | Teto |
|---|---|---|---|
| Triângulos | 30 a 65 mil | 25 mil | 32 mil |
| Superfícies (materiais) | ~13 (só o rosto tem 8) | 8 antes da A31, 4 depois | 9 |
| Ossos | 62 + até 130 de balanço | 54 + 12 | 54 + 20 |
| Formas no arquivo do jogo | 57 | 20, só no rosto (as do corpo já saem aplicadas) | 24 |

Divisão: rosto 5 mil, corpo 6, cabelo 8, roupa 6. O gargalo medido é o processador animando corpos, então **osso e balanço pesam mais que triângulo**. As nossas roupas atuais têm 8 a 17 mil triângulos e precisam emagrecer ao ser recosturadas.

A meta de 12 personagens + 120 monstros a 60 FPS na RTX 2060 é da A32. Dela, uma parte barata vem já na A22: o NPC longe da câmera **para o balanço e o piscar, tira o contorno e anima menos vezes por segundo**.

## 4. O que continua, o que adapta, o que se refaz

O núcleo já é quase neutro: fora dos dados das bases, só `rosto_vivo.gd`, `perfil_de_base.gd` e `basicas.expressoes.json` citam o VRoid.

### Continua como está

| O quê | Observação |
|---|---|
| Receita, DNA, semente, versões do catálogo, módulos, estado, famílias, ficha, regiões, etiquetas, lote, aba | A base nova é mais uma base: `propria_feminino` e `propria_masculino` |
| `montador.gd`, `carregador_modelo.gd`, `formas.gd`, `mascara_pele.gd`, `ajuste_cabelo.gd` | Trabalham com dados por peça; os dados são gerados de novo |
| `poses.gd`, `postura.gd`, `idades.gd`, `infancia.gd`, `trava_crianca.gd` | Poses usam ângulo de osso; os eixos foram conferidos |
| `emblemas.gd`, `itens.gd`, `desenhos.gd`, `camadas.gd`, `marcas_vivas.gd` | Os lugares e medidas vêm do dado da base |
| Importador VRM e shader MToon | São da comunidade, com licença MIT; **não são do VRoid**. No jogo, a licença MIT pede o aviso nos créditos: tarefa da A22 |
| Moldes de roupa: `bl_moldes_*.py`, `bl_pintura.py`, `costura.py` | Não têm nome do VRoid. Só trocam o manequim |

### Precisa de adaptador (tudo na BP1.3)

| Arquivo | Mudança |
|---|---|
| `bases/propria_*.tres` e `bases/propria.camadas.json` | Novos. Trazem materiais, encaixes, formas, pontos, medidas, e **uma região para cada perna** |
| `nucleo/perfil_de_base.gd` | Três campos: `entrega` (pode ir para o jogo?), `arquivo_expressoes` (como já existe `arquivo_camadas`) e a regra da cor da sombra |
| `expressoes/propria.expressoes.json`, `nucleo/expressoes.gd`, `execucao/rosto_vivo.gd` | Arquivo novo com as mesmas 8 expressões (mesmos ids) escritas com as nossas formas. O de hoje fica igual, só para as bases antigas. A forma de piscar, hoje fixa no código (`Fcl_EYE_Close`), passa a vir do arquivo: nada com nome do VRoid vai para o jogo |
| `nucleo/pintor.gd` | Cor da sombra pela pele quando a base pedir; nas bases antigas, igual a hoje |
| `itens/basicos.itens.json` | Os 4 itens que são peças (capuz, chapéu de mago, elmo, chapéu de palha) ganham as bases novas |
| `perfis/*.tres` (24), `catalogos/versoes.json` | As peças da BP1 entram no **catálogo 10** e as da BP2 do 11 em diante, um número novo por etapa que traga peça (a BP2.1 usou o 11, e a BP2.2, o 12), com `desde_catalogo` igual. Sementes antigas não mudam |
| `bl_molde.py`, `bl_comum.py`, `bl_mascara.py`, `bl_formas_pecas.py` | Nome dos ossos e materiais por tabela; pele achada pelo nome nosso |

### Refaz

| O quê | Onde |
|---|---|
| Corpos, rostos, olhos, cabelos, esqueleto, pesos, formas e expressões | BP1 e BP2.1 a BP2.2 |
| As 24 peças nossas do adulto (51 a 55): **mesmo número**, costuradas no corpo novo | BP2.3 |
| Roupas comuns, que hoje são só do VRoid: calça, saia, vestido, casaco, bota, sapato | BP1.2 e BP2.4 |
| Corpo infantil próprio e as 23 roupas infantis (71 em diante) | BP2.6 |

### Regras de número e receitas antigas

- **Números 1 a 50 são do VRoid para sempre.** Peça nossa vai de 51 a 99 (as que já existem) e de 101 em diante (as novas). A base própria com uma peça de 1 a 50 é erro no teste.
- **Receita antiga** continua abrindo igual na base antiga, aqui no PC. Ela **não vira NPC de entrega**. Não há nenhuma receita salva no projeto hoje, então o conversor pode esperar (BP2.7): leva cor, formas, idade, altura, ficha, etiquetas, módulos, itens e camadas, e troca a peça do VRoid pela nossa mais parecida, com aviso.
- **As bases antigas não são apagadas.** Ficam com `entrega = false`, no fim da lista, com a palavra "referência" no nome.

## 5. BP1: a menor entrega que prova tudo

Uma mulher e um homem, sempre vestidos. **Três sessões de Opus alto**, porque numa só não cabe com calma. Cada uma acaba com foto; a aprovação do dono é no fim da terceira.

Os arquivos: programa em `ferramentas/blender/propria/` (git), todos os números em `medidas.py`, modelos em `personagens/propria/feminino/` e `masculino/` (fora do git). Um comando gera tudo de novo.

### BP1.1 Rosto, olhos e cabelo

**Entra:** as duas cabeças com pescoço e gola; olhos; sobrancelha; boca com dentes e língua; 20 formas de expressão; os traços da seção 3.2; **um cabelo de cada**, mais um segundo para a mulher (comprido), para provar os ossos de balanço.

**Ordem:** (1) cabeça do rascunho com malha fixa, direto no Godot, para provar a sombra; (2) rosto neutro; (3) olhos; (4) cabelo; (5) expressões; (6) variações, do bonito ao feio.

### BP1.2 Corpo, mãos, formas e roupa

**Entra:** corpo feminino e masculino com a mesma malha e números diferentes; mãos; esqueleto de 54 ossos; pesos; formas da seção 3.1; **uma roupa de vila de cada** (túnica simples com cinto, calça e bota; na mulher, a calça pode ser saia), com as formas pela mesma conta do corpo; máscara da pele escondida.

**Ordem:** (1) silhueta parada; (2) mãos, com o ponto de troca do plano B; (3) pesos nas quatro poses difíceis; (4) roupa; (5) formas uma a uma, depois somadas.

O corpo por baixo é um manequim liso, sem detalhe íntimo nenhum, e só aparece em foto com roupa.

### BP1.3 Ligar no plugin e folha de entrega

**Entra:** os adaptadores da seção 4; as duas bases na aba; receita → montador → foto; piscar, olhar, 8 expressões, 7 poses; uma tatuagem na perna e um bordado (provam a região nova); DNA de ida e volta; a comparação com o VRoid; testes. **Prova de repetição:** gerar tudo numa cópia sem a pasta do VRoid e dar o mesmo resultado.

### O que é aceitável

| Item | Aceitável | Não aceitável |
|---|---|---|
| Rosto | Bonito e coerente em 5 ângulos e de cima; queixo, nariz e boca legíveis de lado | Rosto que só funciona de frente; olho saindo da cabeça; queixo que some |
| Sombra | Uma borda só, limpa, com 3 luzes e 4 tons de pele; cor da mesma família da pele; pescoço combina | Mancha, risco no nariz, rosa em pele escura |
| Olhos | Brilho e cor visíveis a 3 m; nada vaza ao piscar nem no limite do olhar | Íris fora do branco, olhar vesgo |
| Expressões | As 8 reconhecidas sem legenda | Boca que rasga, pele por cima do cílio |
| Cabelo | Volume no alto e atrás; sem couro à vista em 8 ângulos | Topo achatado, buraco na nuca, mecha dentro do rosto |
| Mãos | Cinco dedos claros a 1 m; fecham sem virar do avesso | Luva, dedo colado ou torto |
| Dobras | Braço a 90° e abaixado, cotovelo a 90°, sentado e passo: volume mantido | Ombro que afunda, joelho de papel |
| Formas | Diferença visível em miniatura de 256 pontos; continua natural e de bom gosto | Só se nota medindo, ou vira caricatura |
| Roupa | Nada atravessa nos extremos, parado e andando | Pele ou calça furando a túnica |
| Custo | Dentro do teto da seção 3.3 | Acima do teto |

Um "não aceitável" depois de 3 rodadas aciona a tabela do plano B. Defeito pequeno que sobrar vai escrito na entrega, sem esconder.

### Fotos da entrega

Todas do Godot, com a luz padrão do estúdio, vestidos, em `fotos_npcs/`:

1. `bp1_1_rostos.png`: 5 ângulos de cada um, com 3 luzes.
2. `bp1_1_expressoes.png`: as 8, nos dois.
3. `bp1_1_variacoes.png`: 6 rostos por sexo, do bonito ao feio, em 4 tons de pele.
4. `bp1_2_corpo.png`: frente, 3/4, lado e costas; parado, passo, sentado, braço erguido, mãos de perto.
5. `bp1_2_formas.png`: menor, médio e maior de busto, bumbum, quadril, pernas, peso e altura; e 4 pessoas misturadas por descrição.
6. `bp1_3_nao_e_copia.png`: nosso e VRoid lado a lado, na mesma luz e no mesmo ângulo, os contornos sobrepostos e uma tabela de medidas.
7. `bp1_3_no_plugin.png`: os dois montados por receita na aba.

**Se o dono pedir mudança:** até duas voltas curtas na sessão que cobre aquela parte. Reprovou de novo: plano B da parte, ou escultura do Alan.

## 6. Como provar que nada foi copiado

### Regras de trabalho

1. **Quem gera a base não abre o VRoid.** O comando liga um vigia do Python (`sys.addaudithook`) que derruba a execução se ela tentar abrir algo de `personagens/female`, `personagens/male` ou um `.vroid`.
2. Toda medida é um número escrito em `medidas.py`, com proporção decidida por nós. O rascunho usou altura de quadril parecida com a do corpo atual, por conveniência: na BP1 as proporções são definidas do zero.
3. Proibido usar modelo do VRoid como superfície para assentar, alisar, projetar ou copiar peso. **Ajuste do dono em 25/12, 17:52:** ele pode servir de **molde**: `medir_molde.py` lê perfil, larguras, posição da orelha, do pescoço e do olho e escreve só uma tabela de números; quem escolhe os de `medidas.py` olha a tabela e muda de propósito. O gerador não lê essa tabela, e o rosto tem de ficar abaixo de 40% na conferência.
4. Textura nasce de conta nossa. Nunca de imagem do VRoid recolorida.
5. **Só o programa que confere e o que mede o molde** leem os dois lados, e nenhum dos dois grava modelo.
6. Cada peça leva no `.json` a origem, o programa e a versão que a fez.

### O teste que barra (A22.0)

**Primeira barreira, a origem.** O NPC só é assado se a base tiver `entrega = true` e **todas** as partes disserem de onde vieram, com linha em `docs/ORIGEM_ASSETS.md`. Sem origem declarada, barra. Na dúvida, barra.

**Segunda barreira, a impressão digital.** Um índice pequeno é calculado uma vez de todos os modelos do VRoid (só resumos numéricos, sem conteúdo, pode ir ao git). O NPC assado é comparado:

| O quê | Barra se |
|---|---|
| Malha | mesma lista de triângulos em qualquer superfície, ou mais de 2% dos pontos na mesma posição depois de igualar a altura |
| UV | mais de 0,5% dos triângulos com o mesmo recorte na textura |
| Pesos | mais de 5% dos pontos com 2 ossos ou mais têm os mesmos valores no ponto vizinho |
| Textura | mesma imagem ou muito parecida, já em cinza (imagem lisa não conta) |
| Nomes | qualquer `N00_`, `J_Bip_`, `J_Sec_`, `Fcl_` |
| Superfície do rosto | mais de 60% dos pontos a menos de 0,5 mm do rosto do VRoid: pega malha refeita por cima |

**Feito na A22.0:** os limites que valem, o que a conferência pega e o que não pega estão em [ORIGEM_ASSETS.md](ORIGEM_ASSETS.md#a-conferência). A malha é comparada pela ligação dos triângulos (10%) e pela forma (2%), que não dependem de escala nem de lugar; peso copiado da pele com mudança barra acima de 15%.

Os limites são ponto de partida, a acertar com o **teste do teste**, que tem de barrar: peça do VRoid pura, em outra escala, com pontos tremidos 2 mm, com outra textura, e refeita por cima. E tem de deixar passar as nossas. Distância do corpo é só aviso, porque dois corpos humanos sempre se parecem.

**Terceira prova:** a base é gerada de novo numa cópia sem a pasta do VRoid, com o mesmo resultado.

## 7. Ordem até o beta no Bosque

| # | Etapa | Recebe pronto | Entrega |
|---|---|---|---|
| 1 | **BP1.1, BP1.2, BP1.3** | Este plano e o rascunho | Mulher e homem nossos no plugin, e a folha. **Avisar o dono** |
| 2 | **A22.0** | As bases da BP1 e a comparação | O teste que barra o VRoid |
| 3 | **A22** | Retratos (A19), marcas (A20), `rosto_vivo.gd` | NPC pronto, que roda sem o plugin |
| 4 | **A22.1** | Lote (A11), formas (BP1), assar (A22) | Pedido em uma linha e por descrição |
| 5 | **A22.4** | Tudo acima | Prova num projeto vazio, com medição |
| 6 | **BP2.1 a BP2.5** (**só com a aprovação**) | O visual aprovado | Variedade para a cidade |
| 7 | **A22.2** | O pedido em uma linha | Guia curto para o Bosque |
| 8 | **A24** (**só com o ok do dono**) | NPCs assados e o guia | 2 ou 3 NPCs numa vila, depois a cidade |

As etapas 2 a 5 não dependem do visual: se a aprovação trouxer mudança, os NPCs são assados de novo pela receita. Se a aprovação demorar além delas, a fila adianta a A22.2 e a A22.3.

**Três pedidos à A22**, para não refazer depois:
- O NPC assado leva a própria receita e a versão do assador, e o jogo o chama por funções fixas (roupa, expressão, marca, olhar). A A31 junta malhas por dentro sem mudar essas funções.
- Mantém o CUSTOM0 e os metadados das camadas (recado da A20).
- Medir o balanço do próprio Godot (`SpringBoneSimulator3D`) contra o do importador. Se servir, o importador não vai para o jogo e o processador trabalha menos.

**Na A22.4:** tocar uma animação humanoide de andar, e 60 cópias na tela na RTX 2060. **Abaixo de 60 FPS, a A31 sobe para antes da A24.** O Bosque já tem animações no esqueleto humanoide do Godot (parado, andar), e as mesmas devem servir: por isso a C1 pode esperar.

### Mínimo de variedade para o beta valer a pena

A cidade principal do Bosque tem até 60 moradores. Por sexo:

| | Mínimo | Como |
|---|---|---|
| Rostos | 5 feições, mais variação leve de cada uma | Formas sobre a mesma cabeça |
| Olhos | 4 desenhos | Forma e textura |
| Cabelos | 6, em 8 cores | 1 ou 2 da BP1, o resto na BP2.2 |
| Trajes completos | 6: camponês, artesão, vila (colete), comerciante, guarda, hábito | Metade recosturada, metade nova |
| Na cabeça | capuz, chapéu de palha, elmo, chapéu de mago | Recosturados |

São 180 combinações de rosto, cabelo e traje por sexo antes de cor, corpo e idade. O sorteio só usa **trajes conferidos por foto**, e assim o encaixe fino de roupa sobre roupa (A21) pode esperar.

### O que fica para depois do beta

| Etapa | Por que pode esperar |
|---|---|
| BP2.6, criança | A cidade funciona sem ela, e a trava de roupa merece uma sessão só para isso. Até lá, a opção Criança fica desligada na base própria |
| A21, encaixe fino | O beta usa só trajes conferidos |
| A20 parte 2, rugas e barba | Idade se lê por cabelo, corpo e rosto. É a primeira a voltar, pois barba dá muita variedade |
| A22.3, conferência automática | 60 NPCs se conferem em 3 folhas de fotos |
| A31 e A32 | Só sobem se a medição da A22.4 falhar |
| BP2.7, receitas antigas | Não há receita salva |
| Monstros, C1, A23 | O Bosque já tem monstros e animações |

## 8. BP2 em sessões

| # | Trabalho | Modo |
|---|---|---|
| BP2.1 | O que o dono pediu nas fotos; 5 feições e 4 olhos por sexo | Opus alto |
| BP2.2 | Cabelos: chegar a 6 por sexo (curto, médio, longo, preso, trança, raspado ou careca), que aceitem capuz e chapéu | Opus alto |
| BP2.3 | Recosturar as 24 peças nossas (51 a 55) no corpo novo, dentro do orçamento, com máscaras, formas e os itens de cabeça. Os moldes estão prontos | Sonnet alto |
| BP2.4 | Roupas novas do povo: saia longa, vestido de vila, casaco de comerciante, sapato, faixa e avental feminino | Opus alto |
| BP2.5 | Perfis, paletas, trajes conferidos, catálogo do beta fechado (12 ou o que estiver valendo) e **lote de 60 moradores** em folha, sem dois parecidos. **Fecha o conteúdo do beta** | Sonnet alto |
| BP2.6 | *(depois do beta)* Corpo infantil próprio, um só, neutro, sem formas nem perfis, e as 23 roupas infantis recosturadas. A trava atual inteira passa na base nova antes de ligar a opção | Opus alto |
| BP2.7 | *(depois do beta)* Conversor de receita antiga; testes passam a usar a base própria | Sonnet alto |
| BP2.8 | *(depois do beta)* Mais rostos, cabelos e as roupas que faltam aos perfis (tabela do andar 3 do CAMINHO) | Opus alto |

Nenhuma pede Opus extra alto.

## 9. Riscos

| Risco | O que fazer |
|---|---|
| Mãos, ombros ou cabelo sem acabamento | Três rodadas e plano B1, já no PC |
| Sombra limpa no Blender e suja no Godot | Primeira conferência da BP1.1. Se o MToon não der conta, um shader próprio só para o rosto |
| O dono não gostar do estilo | Fotos já na BP1.1; mudar proporção é mudar número |
| Parecer com o VRoid sem querer | Folha de comparação na entrega; proporções próprias desde o começo |
| Formas que somadas quebram a roupa | Mesma conta no corpo e na roupa; folha de extremos |
| 60 moradores pesados | Freio ao longe na A22 e medição na A22.4, antes de fazer variedade demais |
| Duas bases ao mesmo tempo confundirem | `entrega = false` nas antigas e trava no assador |
| A malha mudar depois da aprovação e invalidar máscaras e formas | A ordem dos pontos é congelada no fim da BP1.2, com teste; depois, só números mudam |

## 10. Baixar e instalar

**Nada**, no caminho recomendado. Plano B1: nada (já no PC, 129 MB). Plano B2: MPFB 2, 46 MB, com ok do dono. Espaço livre hoje no D: 48 GB; a base própria deve ocupar menos de 1 GB.

## 11. Fontes e o que não deu para ler

- MPFB 2 e MakeHuman: [LICENSE.md](https://raw.githubusercontent.com/makehumancommunity/mpfb2/master/LICENSE.md), [licença do projeto](https://static.makehumancommunity.org/about/license.html), [packs](https://static.makehumancommunity.org/assets/assetpacks.html). Versão e tamanho da extensão: índice de extensões guardado no Blender do PC.
- Quaternius: [página do pacote](https://quaternius.com/packs/universalbasecharacters.html) e `License_Standard.txt` no zip. O pacote "Fantasy Races Kit", da mesma pasta, **não** é CC0: não usar.
- IA: [Hunyuan3D 2.1](https://huggingface.co/tencent/Hunyuan3D-2.1/raw/main/LICENSE), [TRELLIS.2](https://huggingface.co/microsoft/TRELLIS.2-4B).
- VRoid: [diretrizes](https://vroid.com/en/studio/guidelines), conferidas antes em [PESQUISA_E_IDEIAS.md](PESQUISA_E_IDEIAS.md). A página recusou a leitura automática hoje.
- Recusaram a leitura automática: `blender.org`, `extensions.blender.org`, `vroid.com` e `tripo3d.ai`. O que vem delas está marcado, e se confere à mão antes de usar.
