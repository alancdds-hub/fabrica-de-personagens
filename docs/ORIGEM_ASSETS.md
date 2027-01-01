# Origem dos assets

De onde vem cada arte que o plugin usa. **Nenhuma peça foi baixada nem gerada por serviço externo.** A arte pronta fica em `personagens/` (fora do git); no git vão só os scripts que a fazem.

| O que | Origem | Pode ir na versão vendável? | `procedencia` |
|---|---|---|---|
| Corpos `Female Model`, `Male Model` e as peças com número até 50 (`cabelo_f04`, `cima_m01`...) | VRoid Studio, exportadas pelo Alan | Não: seguem a licença do VRoid (etapa A22.0) | `vroid` |
| Peças com número de 51 em diante (`vestido_m51`...) | **Feitas por nós**, por script: `ferramentas/blender/costura.py`, lista em `pecas_proprias.json`, moldes em `bl_moldes_*.py` | Malha e textura, sim. Mas veja a ressalva abaixo | `vroid_derivada` (no corpo próprio: `propria_costura`) |
| Roupas infantis (números de 71 em diante: `cima_f71`, `vestido_f71`, `calcado_m72`...) | **Feitas por nós**, por script: `costura.py --infantis`, moldes em `bl_moldes_infantil.py`, costuradas num manequim liso feito por conta (`ManequimInfantil`, em `bl_infantil.py`), e não no corpo do VRoid | Malha e textura, sim; o esqueleto do `.vrm`, com a ressalva abaixo | `vroid_derivada` |
| Corpo de criança (`corpo_infantil.vrm`) | **Derivado do VRoid** por script (`ferramentas/blender/infantil.py`): do corpo careca ficam só cabeça, pescoço, mãos, antebraços e canelas, encolhidos e alisados; tronco, ombros, coxas e pés não existem | Não: segue a licença do VRoid | `vroid_derivada` |
| **Base própria: rosto e olhos**, mulher e homem (`personagens/propria/*/cabeca.vrm` e `cabeca_formas.vrm`; BP1.1) | **Feitos por nós**, do zero, por script: `ferramentas/blender/propria/`. Malha, UV, formas, texturas e esqueleto calculados de `medidas.py`; o gerador não abre arquivo do VRoid. As [proporções](PROPORCOES_ROSTO.md) vêm da média de vários animes e, desde a versão 2 (pedido do dono em 25/12), do VRoid como **molde de medidas**: `medir_molde.py` lê a forma e escreve só números, mudados depois de propósito. Nenhum ponto, UV, textura ou peso foi copiado | Sim, sem ressalva | `propria_base` |
| **Base própria: cabelos** `cabelo_f101`, `cabelo_f102` e `cabelo_m101` (BP1.1), e os outros 18 (BP2.2 e BP2.8) | **Feitos por nós**, por script: `penteados.py`, `penteados_novos.py`, `penteados_mais.py` e `cabelo.py`, malha, textura e ossos. Do molde, só o volume em cm e o jeito das mechas, vistos e medidos | Sim, sem ressalva | `propria_base` |
| **Base própria: corpo**, mulher e homem (`personagens/propria/*/corpo.vrm`; BP1.2) | **Feito por nós**, do zero, por script: `corpo.py`, `pesos.py` e `formas_corpo.py`. Malha, UV, mãos, pesos, textura e formas calculados de `medidas_corpo.py`. O VRoid foi **molde só de medidas**: `medir_corpo.py` lê e escreve números, mudados depois de propósito ([tabela](PROPORCOES_CORPO.md)). Distância ao corpo do VRoid, medida por `medir_distancia.py`: 5,1% dos pontos da mulher e 5,6% dos do homem a menos de 0,5 mm (as mãos dos dois modelos do VRoid, entre si, dão 98%) | Sim, sem ressalva | `propria_base` |
| **Base própria: roupa de vila** `cima_f101`, `baixo_f101`, `calcado_f101`, `cima_m101`, `baixo_m101` e `calcado_m101` (BP1.2); sapato e faixa, `calcado_*102` e `faixa_*101` (BP2.4); botas, sapato fino, luvas e manoplas, `calcado_*103` a `105`, `maos_*101` e `102` (BP2.8) | **Feita por nós**, por script: `roupa.py` e `pintura_roupa.py`, cortada das linhas do nosso corpo; pesos e formas pelas mesmas contas da pele. As `treino_*` (camiseta, calça e tênis) nasceram do mesmo jeito e servem só para conferir as formas | Sim, sem ressalva | `propria_base` |
| **Base própria: roupa costurada**, 24 peças de 51 a 55 (BP2.3) e as do povo, `cima_f53`, `baixo_f56`, `vestido_f56`, `cima_f56` e `cima_m56` (BP2.4), e as 22 dos ofícios (BP2.8), em `personagens/propria/*/` | **Feita por nós**, por script: `propria/bl_recostura.py` veste o nosso corpo e o pescoço do nosso rosto com os mesmos moldes `bl_moldes_*.py`; nenhum arquivo do VRoid é aberto | Sim, sem ressalva | `propria_costura` |
| **Base própria: corpo de criança** (`personagens/propria/*/corpo_infantil.vrm`; BP2.6) | **Feito por nós**, do zero, por script: `propria/corpo_infantil.py` e `bl_infantil_proprio.py`. O rosto sai da nossa superfície da cabeça, com medidas próprias; só existem cabeça, pescoço, mãos, antebraços e canelas. Nenhum arquivo do VRoid é aberto | Sim, sem ressalva | `propria_base` |
| **Base própria: roupas infantis**, 23 peças de 71 a 74 (BP2.6), em `personagens/propria/*/` | **Feitas por nós**, por script: os moldes de `bl_moldes_infantil.py` vestem um manequim liso com as medidas do nosso corpo de criança | Sim, sem ressalva | `propria_costura` |
| Itens da prévia (espada, escudo, foice, galhada, círculo rúnico...) | **Feitos por nós**: formas simples escritas em `addons/fabrica_personagens/itens/*.itens.json` e montadas na hora por `nucleo/itens.gd` | Sim | `propria_desenho` |
| Emblemas (lua, chama, onda, árvore, torre, estrela, martelo) | **Feitos por nós**: desenho vetorial em `addons/fabrica_personagens/emblemas/basicos.emblemas.json` | Sim | `propria_desenho` |
| Desenhos das camadas e marcas (tatuagens, bordados, barbas, rugas, maquiagem, sardas, pintas, rastro de lágrima, cicatriz, sujeira, remendo, curativo, faixas, guirlanda) | **Feitos por nós**: desenho vetorial escrito por `ferramentas/desenhos/gerar_desenhos.py` (rodar de novo dá o mesmo arquivo), em `addons/fabrica_personagens/desenhos/basicos.desenhos.json`. Os "sinais do clã" são inventados, não são de alfabeto nenhum | Sim | `propria_desenho` |
| PNG em `res://desenhos` | De quem os põe lá; o plugin não traz nenhum | Só com direito de uso da imagem | "origem" no `.json` ao lado do PNG |

**Código de outros que vai com o jogo.** O NPC assado usa os shaders do MToon (Masataka SUMI) e vem de modelos lidos pelo importador godot-vrm (V-Sekai e outros). Os dois são MIT: podem ir em jogo vendido, com o aviso de direitos junto. O pacote do jogo já leva o `CREDITOS.txt` com os textos.

## A conferência

Nenhum NPC sai para entrega sem passar por ela (`nucleo/conferencia_de_origem.gd`, A22.0). São duas barreiras, e uma não dispensa a outra:

1. **Origem declarada.** Cada peça diz a sua no campo `procedencia` do catálogo (última coluna acima; a lista que vale é `addons/fabrica_personagens/origens/origens.json`). Sem origem, com origem desconhecida ou que não serve para entrega, não passa. O montador escreve a origem em cada malha, e ela fica gravada na cena.
2. **Comparação com os originais.** `origens/vroid.impressoes` guarda só números de 32 bits, em ordem de tamanho e de 1 em cada 8 pedacinhos, tirados dos 183 modelos do VRoid: dá para reconhecer uma cópia, não para refazer malha nem textura. Onde a pasta `personagens/` existe, compara também a superfície do rosto e os pesos com o modelo aberto; sem ela, avisa que faltou. Leva de 1 a 2 s por NPC.

| Pega | Não pega |
|---|---|
| Malha igual, em outra escala, girada, deslocada, tremida 2 mm, com a ordem dos pontos trocada ou recortada; com UV nova ou textura nova | Mecha de cabelo ou pedaço de até uns 400 triângulos com pontos **e** UV mudados ao mesmo tempo (a peça inteira é barrada, porque a ligação dos triângulos não muda); pedaço sem mudança com menos de uns 60 triângulos escapa às vezes |
| Textura igual, menor, em cinza, de outra cor (tinta por cima), espelhada ou em JPG | Recorte de mais de 1%, giro ou repintura da textura; textura lisa não conta |
| Esqueleto do VRoid, em qualquer escala; pesos iguais, ou copiados da pele do VRoid para outra malha | Pesos copiados e depois muito alisados |
| Rosto refeito por cima do rosto do VRoid (só com a pasta `personagens/`; sem ela, avisa) | Corpo ou cabelo refeito por cima, e semelhança de estilo: isso é olho humano e a origem declarada |

**Rosto nosso com o VRoid de molde.** A conta é que parte dos pontos fica a menos de 0,5 mm do rosto original, já igualados lugar e tamanho. **Acima de 60% não passa** (na prática, a menos de uns 0,4 mm em média); **de 40% a 60% fica em dúvida**: passa, com aviso para olhar; **abaixo de 40% passa** (mais de uns 0,7 mm em média). A versão 1 do rosto dá 17% na mulher e 14% no homem; a versão 2, com o molde em medidas, 23% e 17%; encostada no original, 100%; no molde, mas mudada até 3 mm, 22% a 27%.

- Conferir um arquivo: `godot --headless --path . --script testes/testar_origem.gd -- arquivo.scn` (sem arquivo, roda os testes e mostra as medidas).
- NPC assado (`nucleo/assador.gd`): confere duas vezes, o personagem montado e o arquivo gravado, com os trajes e os itens; e recusa cena que aponte para fora do que o jogo recebe ou guarde caminho deste PC. Um traje reprovado reprova o NPC inteiro.
- Gravar: `Entrega.gravar(personagem, receita, "res://npcs/ana.scn")` (`nucleo/entrega.gd`) recusa o que não passa e não grava nada. `Entrega.gravar_teste(...)` grava `ana.teste.scn`, que diz por dentro que é boneco de teste e nunca passa.
- Arquivo novo do VRoid na pasta: rodar `ferramentas/godot/impressoes_vroid.gd`. Peça sem o campo: `python ferramentas/blender/procedencia.py`.

### A base própria não é cópia (BP1.3)

NPC inteiro, vestido, montado pelo plugin (`testes/foto_base_propria.gd -- saida.png comparacao`; a folha é `fotos_npcs/base_propria/comparacao_vroid.png`). Parte igual à do VRoid, no pior pedaço de cada um:

| Conta | Base própria, mulher | Base própria, homem | Boneco do VRoid |
|---|---|---|---|
| Ligação dos triângulos | 2,2% | 1,5% | 100% |
| UV | 0,3% | 0% | 100% |
| Forma da malha | 0% | 0% | 100% |
| Pesos iguais; parecidos com os da pele dele | 0%; 6,9% | 0%; 10,4% | 100%; 97% |
| Rosto por cima do dele | 16,5% | 15,4% | 99% |
| Esqueleto (comprimentos que coincidem) | 13,2% | 17,0% | 100% |
| Resultado | **passa** | **passa** | **não passa** |

**Gerada de novo sem o VRoid (26/12/2026):** numa cópia do projeto tirada do git, sem pasta `personagens/` nenhuma, `gerar.py` fez tudo em 7 min 20 s, e os 76 arquivos de modelo e de dados saíram **iguais, byte a byte**, aos daqui. Só os 4 `.blend` de trabalho diferem, porque o Blender grava a hora dentro deles.

## Observações

**Base própria (a partir da BP1).** Rosto e três cabelos (BP1.1), corpo e uma roupa de vila de cada sexo (BP1.2), feições e olhos (BP2.1) mais 12 cabelos (BP2.2), e 4 feições e 6 cabelos (BP2.8) já existem; outros cabelos e roupas serão feitos por nós, do zero, por script, sem abrir arquivo do VRoid. Cada parte ganha uma linha na tabela acima quando existir; sem linha aqui, a parte não entra num NPC de entrega. Regras e teste: [PLANO_BASE_PROPRIA.md](PLANO_BASE_PROPRIA.md#6-como-provar-que-nada-foi-copiado).

**Ressalva das peças nossas.** A malha é desenhada pelo molde e a textura é pintada por conta: nenhum vértice, triângulo, UV ou imagem do VRoid entra nelas. O corpo do VRoid é usado como manequim, e dele vêm três coisas:

1. as **medidas** (contorno do corpo em cada altura), para a roupa servir;
2. os **pesos dos ossos**, copiados do ponto de pele mais perto;
3. o **esqueleto** do `.vrm` (nomes, posições e a ficha VRM), para vestir no mesmo personagem.

Para a versão vendável: gerar de novo com um corpo de outra origem (o `costura.py` só precisa trocar o corpo). O `.vrm` pronto de hoje, feito sobre o corpo do VRoid, não deve ser vendido.

## Skills de terceiros

Textos e scripts de apoio para o Claude Code. Não são arte, não entram no plugin nem no jogo, e ficam **só no PC do dono** (`.gitignore`), copiados sem mudança, com `LICENSE` e `ORIGEM.txt` em cada pasta.

| Pastas em `.claude/skills/` | Origem | Commit conferido em 26/12/2026 | Licença |
|---|---|---|---|
| `blender-core`, `blender-character-rigging`, `blender-clothing`, `blender-facial-shapekeys`, `blender-asset-qa` | https://github.com/EL4CTEO/blender-skills (2.1.2) | `04fbfe6f4e93a9c9df623144e4ba64e43645a58b` | MIT, EL4CTEO |
| `gdscript-advanced`, `shader-basics`, `particles-vfx`, `animation-system`, `ability-system` | https://github.com/jame581/GodotPrompter (1.18.1) | `d791c0eb50ef973d4d5645ac42dbe08b2a663694` | MIT, GodotPrompter Contributors |

- **Desfazer:** apagar essas dez pastas. Nada mais foi mudado no Claude Code: nem configuração, nem permissão, nem hook.
- **Refazer ou atualizar:** clonar, usar o commit acima e copiar as pastas de `skills/`. Commit novo precisa de conferência nova antes.
