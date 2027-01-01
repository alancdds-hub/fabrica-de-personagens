# CAMINHO — Fábrica de Personagens

## Onde estamos

Como um castelo: um andar de cada vez, sem pular. As tabelas de cada andar estão em [Etapas](#etapas).

| Andar | O que é | Estado |
|---|---|---|
| 1 | A aba que cria o NPC (A0 a A9), separação das peças (A14) e pele sob a roupa (A17) | **Feito** — falta aprovar as folhas de fotos |
| 2 | Conversa, lote, ficha e famílias (A10 a A13) | **Feito** — A10 a A13 feitas |
| 3 | Roupas que faltam (A18.0), formas e sliders (A15, A18, A16, A19) | **Feito** — A18.0, A15, A18, A16 e A19 feitas. Fila: [docs/FILA.md](docs/FILA.md) |
| 4 | Decalques e encaixe de roupa (A20, A21) | **Feito** — A20 (a parte 2, do rosto, em 31/12) e A21 (31/12) feitas |
| — | **Base própria e beta no Bosque** (BP0 a BP2, A22 a A22.4): passa na frente, por decisão do dono em 25/12 | **Agora** — plano (BP0), A22.0 e rosto (BP1.1) feitos, e o **rosto versão 2 aprovado pelo dono em 25/12**. A22 (assar) e A22.1 (pedido por comando) feitas. **Corpo (BP1.2) feito e aprovado em 26/12, base própria ligada no plugin (BP1.3) e prova no jogo (A22.4) em 26/12.** Guia mínimo feito em 26/12. **Parado, esperando o ok da A24.** [Decisão](#decisão-do-dono-em-2512-base-própria), [plano](docs/PLANO_BASE_PROPRIA.md) e [ordem até o beta](#ordem-até-o-beta) |
| 5 | NPC pronto para jogo (A22 a A22.4) | |
| 6 | Qualidade gráfica, do máximo ao baixo (A31, A32) | |
| 7 | Monstros (Bloco B) | |
| 8 | Animações prontas (C1) | |
| 9 | Jogos: Bosque Errante e depois Lumeria (A23 a A27) | |
| 10 | Resto da animação, skills e IA avançada (Blocos C, S e D) | |
| 11 | Outros estilos: realista, Ultra HD, voxel, low poly e cartoon (A28 a A30, A33 a A37) | |
| 12 | Versão vendável (Bloco E) | |

Plano por etapas. Em cada etapa: **quem faz** e **em que modo**.

## Regras de quem faz (do Alan)

| Situação | Quem faz | Modo |
|---|---|---|
| Trabalho na nuvem (planejar, revisar, documentar, integrar pouco código) | Claude na nuvem | **Opus médio** |
| Trabalho difícil | Claude Code no VS Code, sessão nova e curta | **Opus alto / extra alto / máximo** (escolher antes) |
| Trabalho de Sonnet, de qualquer tamanho | Claude Code no VS Code, sessão nova e curta | **Sonnet Pro** |
| Dúvida | — | sobe o modelo ou o esforço |

Cada linha abaixo é **uma sessão**. Comece a sessão já no modo indicado.

## Versão do Godot

O plugin fica no **Godot 4.7.2** e só passa para o 4.8 depois que o **teste de troca do Bosque Errante** passar.
No PC do Alan o 4.7.2 está em `D:\Desenvolvedor\Executavel do godot\`; o 4.8 que existe em `D:\` não é para abrir este projeto.

---

## Decisão do dono em 25/12: base própria

- **Nenhum modelo puxado do VRoid será usado, em momento nenhum.** Eles ficam em `personagens/` só como referência visual, para criarmos os nossos, um pouco diferentes, sem ser cópia. Não apagar. Nada de malha, UV, textura ou peso copiado ou levemente alterado.
- **Ajuste do dono em 25/12, 17:52, sobre o rosto da BP1.1:** ainda não aprovado ("de lateral tá muito estranho"). Mais uma rodada, **salvando a versão atual** (etiqueta `rosto-v1`; modelos em `personagens/propria_rosto_v1/` e fotos em `fotos_npcs/rosto_v1/`), agora com o **corpo do VRoid como molde, mudando um pouco a modelagem**. Como fazemos: o molde guia a forma e as proporções (perfil da cabeça primeiro, corpo depois), e a malha, o UV, as texturas e os pesos continuam nossos. Partir da própria malha do VRoid só como teste separado e marcado, fora de NPC de entrega, porque as regras do VRoid proíbem programa que monta modelos com dados dele sem licença da pixiv ([PESQUISA_E_IDEIAS](docs/PESQUISA_E_IDEIAS.md), seção 2). O teste da A22.0 não afrouxa. **Feito em 25/12:** molde só em medidas, 23% (mulher) e 17% (homem) dos pontos sobre o rosto do VRoid, abaixo dos 40%; o teste separado com a malha dele não foi preciso.
- **O jogo não tem montador:** os NPCs entram prontos. Quem usa o montador é o Claude, dentro do Godot.
- **O plugin é adiantado para o beta no Bosque**, gerando NPCs para lá.
- **Hoje ainda vêm do VRoid** ([docs/ORIGEM_ASSETS.md](docs/ORIGEM_ASSETS.md)): corpos, rostos e peças até o número 50. O corpo infantil deriva dele, e as nossas peças 51 em diante usam medidas, pesos e esqueleto dele. Tudo isso será refeito na base própria.
- **É seguro adiantar A22, A22.1 e A22.4**, antes da A21, da A31 e da A32: assar depende da receita e do montador, não do encaixe fino da roupa nem do atlas. Condições: o NPC assado sempre pode ser refeito pela receita; o formato dele aceita juntar malhas depois (A31) sem mudar o que o jogo chama; e **nada do VRoid entra num NPC assado de entrega**, nem na prova da A22.4.

---

## Onde estão os arquivos de arte (fora do git)

Pasta local do Alan: **`D:\fabrica-de-personagens\personagens\`** — ignorada pelo `.gitignore`, **nunca** sobe para o GitHub.
Cópia de segurança: `personagens\female.zip` e `personagens\male.zip` (mesmo conteúdo das pastas).

| Arquivo | Formato | Tamanho | Sexo | O que é |
|---|---|---|---|---|
| `female\corpo.vroid` | .vroid (projeto VRoid) | 4,6 MB | feminino | base sem cabelo |
| `female\corpo.vrm` | .vrm (VRM 1.0) | 12,9 MB | feminino | base sem cabelo, exportada |
| `female\cabelos\cabelof1.vrm` | .vrm (VRM 1.0) | 15,0 MB | feminino | base + cabelo 1 (malha `Hair001`) |
| `female\comum\conjuntof1.vrm` | .vrm (VRM 1.0) | 17,3 MB | feminino | base + roupa 1 (cima, baixo, sapatos) |
| `male\corpo.vroid` | .vroid (projeto VRoid) | 4,5 MB | masculino | base sem cabelo |
| `male\corpo.vrm` | .vrm (VRM 1.0) | 11,9 MB | masculino | base sem cabelo, exportada |
| `male\cabelos\cabelom1.vrm` | .vrm (VRM 1.0) | 14,2 MB | masculino | base + cabelo 1 (malha `Hair001`) |
| `male\comum\conjuntom1.vrm` | .vrm (VRM 1.0) | 12,8 MB | masculino | base + roupa 1 (moletom, calça, sapatos) |
| `female.zip` / `male.zip` | .zip | 30,7 MB / 26,4 MB | — | cópia das pastas |

Também existem: `personagem.json` (`"perfil": "heroi"`), pastas vazias `classes\archer|mage|priest|warrior` e prévias `.png` em `previas\`.

O que se viu dentro dos VRM (importa para F2 e F3):
- Todos são **VRM 1.0** (`VRMC_vrm`, `VRMC_springBone`, `VRMC_materials_mtoon`).
- Cada peça é exportada **junto com o corpo inteiro** (o VRoid não exporta peça sozinha).
- O **cabelo** vem como malha separada (`Hair001 (merged)`) — fácil de tirar.
- A **roupa** vem **fundida na malha do corpo** (`Body (merged)`) — precisa separar por material no Blender.
- O rosto tem 57 formas (expressões); o **corpo não tem nenhuma forma** — formas de corpo serão criadas na F2.
- Base careca e sem roupa usada na F2: `female\Female Model.vrm` e `male\Male Model.vrm` (o `female\corpo.vrm` antigo tem uma touca de cabelo). Peças separadas e formas ficam em `<sexo>\pecas\` (ver [ferramentas/blender/README.md](ferramentas/blender/README.md)).
- O VRoid **apaga a pele debaixo** de blusas, vestidos e conjuntos, mas não debaixo de calças e calçados. Calçado de salto **levanta o esqueleto inteiro** (15–33 mm).
- Meta do VRM masculino diz `modification: prohibited` (a feminina diz `allowModification`). Acertar no VRoid antes de reexportar, para ficar igual.

---

## Importador VRM: decidido, V-Sekai `godot-vrm`

Testado no Godot 4.7.2 com o corpo e as 80 peças: abre tudo, com **MToon** (contorno incluído), ossos de mola e esqueleto igual ao da base. O plano B (`.glb` pelo Blender) não foi preciso.

- Instalar: `ferramentas/godot/instalar_importador.ps1` (versão presa a um commit; `-Destino` instala em outro projeto). `addons/vrm/` e `addons/Godot-MToon-Shader/` ficam fora do git.
- **Por que os materiais vinham sem MToon:** fora do editor, o Godot converte as malhas numa extensão interna. As do godot-vrm eram registradas depois dela, e a troca de material chegava tarde. `nucleo/carregador_modelo.gd` registra com prioridade, de trás para frente. Quem abrir `.vrm` por outro script precisa fazer igual.
- O plugin lê os `.vrm` direto do disco; `personagens/` tem um `.gdignore` e o Godot não importa nada dela.

## Blender MCP

O Alan deixou o **Blender 4.5.18 com o MCP** ligado em `localhost:9876` e liberou o uso quando precisar. Se as ferramentas dele não aparecerem na sessão, usar o Blender por linha de comando (como em `ferramentas/blender/`) e avisar no resumo. Sessões de outros jogos usam o mesmo Blender: conferir a cena antes e não apagar trabalho aberto.

**Nesta pasta:** o servidor `blender` está registrado (escopo local, o mesmo comando e as mesmas variáveis do Lumeria e do Bosque Errante: modo seguro e telemetria desligada). As ferramentas aparecem em sessão nova.

---

## Etapas

Legenda: ☐ a fazer · ☑ feito

### F0 — Base do repositório ☑
| # | Trabalho | Quem faz | Modo |
|---|---|---|---|
| F0 | git, `.gitignore`, README, CLAUDE.md, CAMINHO.md, `addons/fabrica_personagens/plugin.cfg` | Claude na nuvem | Opus médio |

### F1 — Peças no VRoid (versão reduzida) ☐
As bases sem cabelo já existem; já há 1 cabelo e 1 roupa de cada sexo. Como as bases não têm cabelo, **o cabelo é a peça que mais muda a cara do NPC**: priorizar cabelos.

Meta reduzida: **feminino** 5 cabelos + 4 roupas (2 vestidos, 1 saia com blusa, 1 roupa de aventureira); **masculino** 5 cabelos + 4 roupas (camponês, artesão, nobre, guarda).

| # | Trabalho | Quem faz | Modo |
|---|---|---|---|
| F1.1 ☑ | Lista de peças e regras de exportação: feito em [docs/F1_REGRAS_EXPORTACAO.md](docs/F1_REGRAS_EXPORTACAO.md) | Claude na nuvem | Opus médio |
| F1.2 | Fazer as peças no VRoid e exportar cada uma em sua pasta | **Alan** | — (VRoid Studio) |

## Andar 1 — A aba que cria o NPC ☑
Falta só o Alan **aprovar as folhas de fotos** (em `fotos_npcs/`).

| # | Trabalho | Antes | Quem faz | Modo |
|---|---|---|---|---|
| A0 ☑ | **Exportador automático do VRoid** ([ferramentas/exportador_vroid/](ferramentas/exportador_vroid/README.md)), programa separado: escolhe cada preset de cabelo ou roupa no VRoid 2.17, exporta em VRM 1.0 com as regras da F1 (prévia PNG, `.vroid`, `lista.txt`), confere cada `.vrm`, retoma de onde parou, tem modo `--teste` e para com ESC. Testado: ~35 s por peça (`cabelo_f04` a `cabelo_f07`). Comando `lote` (`lote_inicial.json`: 8 partes de cima, 6 de baixo, 5 vestidos, 4 calçados, 10 cabelos, 6 conjuntos de RPG), que volta o corpo à base depois de cada lista e no fim faz relatório, folha de prévias e bipe. Também tem `catalogo` (folha numerada da lista) e `conferir` (reconfere todos os `.vrm`) | apoio à F1.2 | Claude Code no PC do Alan (precisa ver a tela do VRoid) | Opus médio |
| A0.1 ☑ | Rodar `exportador.py lote --sexo f` com o `corpo.vroid` feminino aberto e depois `--sexo m` com o masculino (~25 min cada); conferir `previas_lote.png` e escolher as peças boas | F1.2 | **Alan** (com o script) | — |
| A1 ☑ | Projeto de teste + instalar e testar o importador VRM com `corpo.vrm` | F3.0 | Claude Code | Opus |
| A2 ☑ | **PerfilDeBase** (esqueleto humanoide, encaixes, fonte) + **formato da receita** (campos do GDD seção 5, já neutro de base): [docs/RECEITA_NPC.md](docs/RECEITA_NPC.md) | F3.1 | Claude Code | Opus |
| A3 ☑ | Catálogo de peças (lê o `catalogo.json` de cada base) | F3.2 | Claude Code | Opus |
| A4 ☑ | Aba do editor + prévia 3D + troca de cabelo e roupa, com esqueleto compartilhado, altura do salto, salvar e abrir receita (o acabamento vai com A5 e A6) | F3.3 | Claude Code | Opus |
| A4.1 ☑ | **Log de crash**: `log/registro_execucao.gd` grava um log por execução do editor em `user://fabrica_personagens/logs`; se a anterior não fechou limpo, copia o log para `relatorios` e avisa na aba. Custo: ~3 µs por linha impressa, nada por quadro. Os jogos podem usar uma cópia do arquivo | nova | Claude Code | Opus |
| A5 ☑ | Cores de pele, cabelo, olhos, sobrancelha e roupa (`nucleo/pintor.gd`), com paletas e cor livre. Guarda de bom gosto simples: sobrancelha acompanha o cabelo, cores de fantasia só à mão e, no masculino, vestidos, saias e peças femininas ficam fora do sorteio (lista `fora_do_sorteio` em `bases/vroid_masculino.tres`; **Alan confere**). Pedido: [ferramentas/pedidos/F3_PARTE2_SONNET.md](ferramentas/pedidos/F3_PARTE2_SONNET.md) | F3.5 | Sonnet no VS Code | Sonnet Pro |
| A6 ☑ | Semente e travas (`nucleo/sorteador.gd`) e acabamento da aba: miniaturas, anterior/próxima, Sortear, enquadrar corpo e rosto, desfazer/refazer (Ctrl+Z) e aviso de receita não salva | F3.4 | Sonnet no VS Code | Sonnet Pro |
| A6.1 ☑ | Perfis de sorteio (camponês, artesão, nobre, guarda, herói guerreiro, arqueiro, mago e sacerdote): um `.tres` por perfil em `perfis/`, com peças e paletas; respeita travas e `fora_do_sorteio`; "Livre" sorteia como antes. **Alan confere** as escolhas; o que falta está na tabela do andar 3 | F3.4 | Sonnet no VS Code | Sonnet Pro |
| A7 ☑ | Histórico dos sorteios (os 100 últimos, em `user://fabrica_personagens/historico.json`), favoritos (`receitas/favoritos.json`, vai com o projeto), código DNA (`nucleo/dna.gd`, ~80 letras) e comparar A e B lado a lado com a câmera junta. Desfazer e refazer são os da A6 | nova | Sonnet no VS Code | Sonnet Pro |
| A8 ☑ | Estúdio de fotos: botões **Retrato**, **Folha de 20** (usa base, perfil e travas da tela) e **Abrir fotos** na aba. PNG em `fotos_npcs/` (fora do git), com um `.txt` ao lado da folha com o DNA de cada NPC. ☐ **Alan aprova** as folhas já geradas | F3.9 | Sonnet no VS Code | Sonnet Pro |
| A9 ☑ | **Modo conversa v1**: a prévia recarrega sozinha quando o arquivo da receita aberta muda por fora (Ctrl+Z volta). Com mudança não salva, a aba avisa e pergunta antes; arquivo inválido ou pela metade mostra aviso e mantém o NPC | nova | Sonnet no VS Code | Sonnet Pro |
| A14 ☑ | **Separação automática** ([ferramentas/blender/](ferramentas/blender/README.md), `separar.py`): Blender 4.5 + add-on VRM por linha de comando. Cada `.vrm` de peça vira `personagens/<sexo>/pecas/<tipo>/<nome>.vrm` (só a peça, VRM 1.0, mesmo esqueleto da base, MToon e molas próprias) + `.json` (ossos extras, molas, salto, pele coberta, avisos); também `corpo_careca.vrm`, `catalogo.json`, `relatorio.txt` e `previas_pecas.png`. Calçado de salto: peça descida para o esqueleto da base e `salto_mm` no `.json` (o plugin levanta o personagem). Retoma de onde parou; confere cada peça reabrindo o arquivo. **Rodado em tudo**: 41 peças femininas + 39 masculinas, 0 avisos, 0 erros (~12 min por corpo) | F2.1 | Claude Code | Opus médio |
| A17 ☑ | **Máscaras de pele sob a roupa** ([ferramentas/blender/](ferramentas/blender/README.md), `mascaras.py` + `nucleo/mascara_pele.gd`). O script calcula de quais direções cada roupa tapa a pele, e o montador soma as peças vestidas e tira só a pele tapada por todos os lados; com salto, o pé arqueia como no VRoid. Peça nova: o `separar.py` já faz a máscara. **Rodado em tudo**: 58 roupas; 50 comparadas com o original do VRoid (diferença de até 94 pixels por foto) e 106 trajes conferidos por foto, parados e em pose. Conferência: `testes/foto_pele.gd`. Sobra para a A21: roupa que atravessa **roupa** | F2.2 | Claude Code VS Code | **Opus alto** |

## Andar 2 — Conversa, lote, ficha e famílias ☑

| # | Trabalho | Antes | Quem faz | Modo |
|---|---|---|---|---|
| A10 ☑ | Dicionário de comandos ([docs/COMANDOS_RECEITA.md](docs/COMANDOS_RECEITA.md)) para o Claude Code editar receitas; dica de voz com Win+H. 12 pedidos e 5 variações conferidos em `testes/testar.gd` | nova | Claude na nuvem | Opus médio |
| A11 ☑ | Aba **Lote**: gera muitos (quantidade, sexo, perfil, região, semente que repete), sem repetidos, em miniaturas, com filtros, marcar e salvar; variações vizinhas do NPC da tela; cancelar. Núcleo em `nucleo/lote.gd`, sem a aba (a A22.1 usa). Lote de 100 num editor real: ~15 s na primeira vez, ~7 s depois, editor respondendo (maior parada ~0,3 s). ☐ **Alan confere** o uso. Sobra: o montador da **prévia** e da **Folha de 20** ainda guarda cada peça com as texturas inteiras (até ~1,4 GB por base); limitar antes que pese | nova | Sonnet no VS Code | Sonnet Pro |
| A12 ☑ | Ficha sorteada pela semente (nome, profissão, frase, conforme sexo e perfil), escrita à mão com trava por campo; 3 regiões (floresta, litoral, montanha), um `.tres` por região em `regioes/`. Sementes, receitas e DNA antigos abrem iguais (conferido em 5400 sementes). ☐ **Alan confere** nomes, frases e cores das regiões | nova | Sonnet no VS Code | Sonnet Pro |
| A12.1 ☑ | **Receita base + módulos só de dados**, para servir a vários tipos de jogo: cada módulo é uma lista de campos que a pessoa escolhe, importa ou cria do jeito que quiser, sempre com campo livre. Traz de exemplo: id fixo do NPC, campos de vida (família, sonho, medo, perda, segredo, fala), estado separado da receita e 10 espaços de equipamento (cabeça topo, meio e baixo, armadura, botas, capa, 2 mãos, 2 acessórios). Nada preso a um jogo só; receitas, sementes e DNA antigos continuam abrindo iguais. **Receita com versão**: abre igual quando entram peças novas, e peça removida ganha uma substituta. **Pronto:** módulos em `.modulo.json` (só dado, com limites), Vida e Equipamento de exemplo em `modulos/`, biblioteca para criar, importar e exportar (`nucleo/biblioteca_modulos.gd`; a tela é a A12.2), estado em `nucleo/estado_npc.gd`. Versões do catálogo em `catalogos/versoes.json`: depois do `separar.py`, abra a aba ou rode `ferramentas/godot/registrar_catalogo.gd`, senão a peça nova não sai no sorteio. 5400 sementes e 300 NPCs de lote idênticos aos de antes. Sobra: o equipamento ainda não aparece na prévia | nova | Claude Code VS Code | **Opus alto** |
| A12.2 ☑ | **Telas de módulos**, sem caso especial para nenhum módulo: aba **Módulos** do NPC (escolher os módulos, preencher campos de cada tipo com ideias, texto livre e campos livres; tirar módulo pergunta, avisa e o Ctrl+Z traz de volta; módulo não instalado, de versão mais nova ou em formato estranho fica só para leitura e é mantido ao salvar) e aba **Criar módulos** (novo, copiar um de exemplo, campos: adicionar, renomear, reordenar, tipo, tirar; salvar, importar com pergunta ao repetir id, exportar, apagar com confirmação; desfazer). Campo tirado do módulo não apaga o valor dos NPCs: aparece como guardado. Núcleo completado (tirar, mover e renomear campo, copiar, versão nunca baixa ao importar por cima). Texto de módulo importado só em Label. Testado sem janela e num editor com janela (cópia isolada) (Ctrl+Z real do editor, registro automático de peças). Sobra: equipamento ainda não aparece na prévia (A18.0) | nova | Sonnet do Pro no VS Code | Sonnet Pro, esforço alto |
| A13 ☑ | **Famílias**: cruza duas receitas e o **filho herda a aparência dos pais** (pele, cabelo, olhos e sobrancelha de um, do outro ou no meio-termo natural; penteado herdado, mesmo entre bases, com o parecido do outro sexo; formas de rosto e corpo só se os pais têm, sem inventar). Mesma semente e mesmos pais dão o mesmo filho; sementes diferentes dão irmãos parecidos, não iguais. Roupa **não** é herdada (sorteio normal, com perfil, região e travas); ficha nova, com sobrenome e laço de família quando cabe. Parentesco guardado pelo id fixo (`parentesco`), e o campo `familia` do módulo Vida é preenchido sem caso especial. **Aba Família**: dois pais (NPC da tela, favorito ou arquivo), vários irmãos, salvar os escolhidos, reaproveitando a lista do Lote. **Trava de criança** pronta no núcleo, em todos os caminhos (sorteio, lote, DNA, arquivo e tela): receita `idade: crianca` só aceita peça marcada `infantil` no catálogo, sem perfil nem formas de adulto; como ainda não há peça infantil, a opção Criança aparece desligada na tela, com a explicação (hoje o filho gerado é adulto). Receitas, sementes e DNA antigos desenham iguais (1660 NPCs conferidos com o código anterior). Testado sem janela (7994 verificações, 0 falhas) e num editor com janela (cópia isolada, 21 conferências, 0 falhas), com folha de pais e filhos em `fotos_npcs/`. Sobra: corpo e roupa de criança (A16) | nova | Sonnet do Pro no VS Code | Sonnet Pro, esforço alto |

## Andar 3 — Roupas que faltam, formas e sliders ☐

| # | Trabalho | Antes | Quem faz | Modo |
|---|---|---|---|---|
| A18.0 ☑ | **Roupas, encaixes, emblema, perfis e etiquetas.** *Parte 1:* 24 peças feitas por script (hábito, túnica, armadura, linho com colete, avental, arqueiro, capuz, chapéu, elmo...), pontos fixos de encaixe com itens de formas simples na prévia, e emblema de guilda. *Parte 2:* 16 perfis novos (necromante, druida, assassino, monge, invocador, ladrão, agiota, capanga, ferreiro, alquimista, joalheiro, taverneiro, e fiel e líder da Chama e da Maré), cada um com trajes, paletas, sobrenomes, profissões e frases; o **sorteio dá itens e emblema** que o perfil pede, com trava por campo e sem tocar no que foi escrito à mão; 25 itens novos; **perfil é só dado** (um `.tres` em `res://perfis`, sem código: [docs/RECEITA_NPC.md](docs/RECEITA_NPC.md#criar-um-perfil)); **etiquetas de personalidade e fama** com texto livre, que pesam em roupa, cor e item sem obrigar (postura na A19). Cada classe de combate tem uma marca só dela no contorno, com teste; conferência em `testes/foto_silhuetas.gd`. Sementes dos catálogos 1 a 4 idênticas (8640 receitas); os perfis antigos só dão item do catálogo 5 em diante. Editor real (cópia isolada): 24 conferências com Ctrl+Z, 0 falhas; suíte: 11781 verificações, 0 falhas. ☐ **Alan confere** as folhas `fotos_npcs/a18_0_*.png` e as dúvidas 5 e 6 | nova | Claude Code VS Code | **Opus alto** |
| A15 ☑ | **Formas de corpo e rosto**, por script (`formas.py criar`): 10 de corpo e 6 de rosto, refeitas e conferidas por foto no mínimo, em zero e no máximo, nos dois corpos. No plugin aparecem 9 + 6 por base, com nome e limites naturais (`formas` no `.tres`). Fracas de propósito: olhos e maçãs. ☐ **Alan** esculpe por cima no Blender (**opcional**: depois é só rodar `criar` e `copiar`, [roteiro](docs/F2_ROTEIRO_FORMAS.md)) | F2.3 | Claude Code VS Code; escultura do **Alan** | — |
| A18 ☑ | **Formas copiadas para as 104 peças** (52 por corpo), com relatório, avisos e retomada (`formas.py copiar`, ~50 s por corpo). Nenhum `.vrm` muda: cada peça ganha um `pecas/_formas/<nome>.json`, e o `nucleo/formas.gd` soma o movimento só quando a receita pede. Placa, elmo e chapéu crescem sem derreter; cabelo, item da cintura, emblema e expressões do rosto acompanham. Em zero o NPC é idêntico ao de antes (52 de 52 fotos sem um pixel diferente). Todas as roupas vistas nos extremos: gordo, cheio de curvas, forte e magro, parado e andando (`testes/foto_formas.gd`); 5 calças com aviso de 1% a 3% de pontos na pele, sem aparecer nas fotos; encaixe entre roupas foi para a A21. Custo: +15 MB em disco; em zero, nada; com formas, ~45 ms por valor novo. Suíte: 14352 verificações, 0 falhas | F2.4 | Claude Code VS Code | Opus alto |
| A16 ☑ | **Sliders, peso, altura e idades; e a versão criança.** *Parte 1:* aba **Corpo** (sliders com número, zero, cadeado e Ctrl+Z; peso num controle só; altura com pés no chão; jovem/adulto/velho em dado, somado só ao montar); sorteio, lote e famílias variam corpo e idade com moderação (catálogo 6 em diante). *Parte 2:* **corpo infantil** de vila (uns 9 anos, 1,25 m, igual para menino e menina, sem corpo debaixo da roupa) e **23 roupas infantis** por script (camiseta, camisa, casaco, bermuda, calça, vestido abaixo do joelho, sapato, bota). **A roupa é parte da criança**: sem ela completa nada é montado, em nenhum caminho. A mesma receita vira criança e volta a adulta igual (as escolhas de cada idade ficam em `guardado`). Caixa **Criança** ligada na aba, no Lote e na Família, com afazeres e frases de criança, sem perfil, item de adulto, emblema nem etiqueta. Receitas, sementes e DNA antigos idênticos. Ruga fica para a A20; expressão e pose, para a A19. ☐ **Alan confere** `fotos_npcs/familia_com_criancas_*.png` e `a16_crianca_a_idosa_*.png`, e as dúvidas 9 a 14 | nova | Claude Code VS Code | parte 1 Sonnet alto, parte 2 Opus |
| A19 ☑ | **Expressões, piscar, olhar, poses e retratos.** 8 **expressões** em dado (neutro, feliz, triste, cansado, assustado, chorando com duas lágrimas, rindo, bravo; `.expressoes.json` com as 57 formas do rosto do VRoid e força de 0 a 1; criar outra não pede código). **Piscar** natural (2,4 a 6,8 s, ninguém pisca junto, o mesmo NPC pisca sempre igual) e **olhar** para um ponto (olhos até 26° e 16°, cabeça só um pouco, nunca atrás nem com o olho virado), que convivem com a expressão e com as formas de rosto da A16/A18 (a malha não muda). **Poses** em dado (7: natural, firme, altivo, tímido, cansado, relaxado, recatado): a prévia deixa de ser um T, pés retos no chão, braços sempre fora do corpo e da roupa (afastam até 24°), item de mão sem cruzar o corpo, criança só com as comuns e sem arma, e **Ver em T** na aba. **Etiquetas pesam na pose e na expressão sorteadas** (catálogo 8, sem forçar; o resto do NPC não muda). Aba **Expressão** com cadeados, força, pose, olhar e Ctrl+Z; receita com `pose`, `expressao` e `expressao_forca`. **Retratos** (`Retratos.gerar`, a função que a A22 chama): fundo transparente, 512x640, mesmo enquadramento da criança ao adulto alto, com ou sem chapéu, e o conjunto de todas as expressões de uma vez. O jogo leva só `execucao/rosto_vivo.gd` (arquivo sozinho, sem plugin nem VRoid Studio): 0,6 µs por NPC parado, 8 µs piscando, 5 µs olhando; 132 NPCs parados gastam 0,08 ms por quadro. Receitas, sementes e DNA antigos idênticos (catálogos 1 a 7 por impressão digital). Achados e consertados no caminho: o pé saía de lado (pose) e o afastar dos braços ia para dentro do corpo; trocar de expressão deixava sobra no rosto; o editor tem malhas imediatas no personagem. Sem janela: suíte inteira 33225 verificações, 0 falhas; editor real (cópia isolada): 55 conferências com Ctrl+Z e Ctrl+Y reais, 0 falhas. ☐ **Alan confere** as folhas `fotos_npcs/a19_expressoes.png`, `a19_poses_pessoas.png`, `a19_poses_itens.png` e `a19_enquadramento.png`, e as dúvidas 15 a 19 | nova | Sonnet do Pro no VS Code | Sonnet Pro, esforço alto |

**Peças que faltavam aos perfis.** A coluna "Feito na A18.0" vale para as duas bases; a "Feito na base própria", só para ela (BP2.4 e BP2.8, em `personagens/propria/`). Peça nova se acrescenta no `.tres` do perfil, em traje com `desde_catalogo`:

| Perfil | Feito na A18.0 | Feito na base própria |
|---|---|---|
| Camponês | camisa de linho com colete (`cima_52`), chapéu de palha (`cabeca_54`) | saia longa (`baixo_f56`) |
| Artesão | camisa com avental de couro (`cima_m53`) | luvas (`maos_101`), avental de couro no feminino (`cima_f53`) |
| Nobre | nada | vestido longo de festa (`vestido_f57`), sapato fino (`calcado_105`) |
| Guarda | elmo (`cabeca_53`), couraça (`cima_51`), ombreiras avulsas (`ombros_51`) | uniforme de pano sobre cota de malha (`cima_57`) |
| Guerreiro | armadura de placas (`cima_51` + `baixo_51`), masculina e feminina | manoplas (`maos_102`) e bota de aço (`calcado_104`) |
| Arqueiro | traje de arqueiro (`cima_54`), capuz (`cabeca_51`), aljava (equipamento) | bota baixa (`calcado_103`), com a calça por dentro do cano |
| Mago | chapéu (`cabeca_52`, sempre, do catálogo 5 em diante), túnica longa (`vestido_m52`) | túnica longa feminina (`vestido_f52`) |
| Sacerdote | hábito longo (`vestido_51`), capuz claro (`cabeca_55`) | nada |
| Necromante, Invocador | item: foice; círculo rúnico nas costas | túnica própria, escura e de barra rasgada (`vestido_53`) |
| Druida | itens: galhada, cajado retorcido | manto de folhas (`ombros_52`) |
| Assassino, Ladrão | itens: lâminas cruzadas; saco | lenço no rosto (`cabeca_56`) e capuz com lenço (`cabeca_57`) |
| Monge | itens: vara, chapéu de palha | túnica curta com faixa (`cima_58`) |
| Capanga, Ferreiro, Taverneiro | itens: clava; martelo; bandeja e canecas | avental feminino (`cima_f53`); luvas no ferreiro e no capanga. No boneco do VRoid, ferreira e taverneira seguem de colete |
| Agiota, Joalheiro, Alquimista | itens: bengala, moedas, balança; lupa, caixa de joias; frascos | casaco de comerciante (`cima_56`), casaco escuro do agiota (`cima_55`), avental do alquimista (`cima_59`) |
| Chama e Maré | emblema; itens: resplendor, cajado de fogo, vela; concha, tridente, jarro | vestes da Chama (`vestido_54`) e da Maré (`vestido_55`) |
| Todos | emblema de guilda (7 desenhos, 4 lugares); pontos de encaixe; 43 itens em formas simples | ainda falta: modelos bonitos de arma |

## Andar 4 — Decalques e encaixe de roupa ☐

| # | Trabalho | Antes | Quem faz | Modo |
|---|---|---|---|---|
| A20 ☑ **feita em 31/12** (fotos em `fotos_npcs/a20_2/`, à espera do olhar do Alan) | Decalques e camadas. **Parte 1, feita em 25/12:** tatuagem e bordado na receita; cicatriz, sujeira, desgaste, ferido, caído, luto e festa no estado; PNG da pessoa, aba, sorteio (catálogo 9), trava de criança e o arquivo que o jogo leva. O que é da base está em dado (`bases/*.camadas.json`). **Parte 2, feita em 31/12, só na base própria:** 6 barbas, 4 rugas, 6 maquiagens, sardas e pintas na receita (sorteio no catálogo 17, aba e pedido por palavras); cicatriz no rosto e choro no estado; criança só com sardas e pintas. Um desenho serve a todas as feições (medidas em `propria.camadas.json`). O desenho sem esticar nas pernas veio na BP1.3 | nova | Claude Code VS Code | **Opus alto** |
| A21 ☑ | **Encaixe de roupa na base própria** (31/12), conferido em cada roupa do sorteio, no corpo largo, gordo e forte, andando, sentado e de braços para cima (`testes/foto_base_propria.gd`, `encaixe` e `encaixe_perto`; fotos em `fotos_npcs/a21/`). **Consertado:** a perna atravessava a barra de camisa, colete, avental e casaco ao andar e ao sentar (cada molde pesava a barra de um jeito; agora todos usam a conta da calça); a calça e a saia não são desenhadas onde a peça de cima as tapa (`_mascaras/*__sob__*.json`); camisa que furava o colete e a couraça; barra do gibão que sumia na coxa; pontas da faixa; forro de manga e barra que não mudava de cor; pele que furava o peito do hábito; manchas no avental do homem; a Folha de 20 lê texturas de até 1024. **Já não existe na base própria:** bota por dentro da calça, capuz contra gola alta, roupa escura que não clareia, sombra rosada no rosto, pescoço do menino na gola. **Os casos do boneco do VRoid ficam como estavam:** ele não vai para jogo nenhum. **Sobra:** ver o diário da [FILA](docs/FILA.md) | F3.6 | Claude Code VS Code | **Opus alto** |

## Base própria ☐ (passa na frente)
Corpo feminino e masculino, rosto, olhos, cabelos, roupas e corpo infantil **nossos**, em estilo anime. O VRoid é só referência visual.

| # | Trabalho | Antes | Quem faz | Modo |
|---|---|---|---|---|
| BP0 ☑ | **Plano da base própria:** [docs/PLANO_BASE_PROPRIA.md](docs/PLANO_BASE_PROPRIA.md). Caminho: **tudo nosso, do zero, por script no Blender**, sem baixar nem instalar nada; testado em rascunho (`fotos_npcs/bp0_*.png`). Plano B, só para corpo e mãos: modelo CC0 da Quaternius, já no PC, depois de 3 rodadas sem passar nos critérios de foto | nova | Claude Code VS Code | **Opus extra alto** |
| BP1.1 ☑ **versão 2 aprovada em 25/12** | **Rosto, olhos e cabelo** de uma mulher e um homem: malha fixa, sombra limpa conferida no Godot antes de tudo, 20 formas de expressão, traços do bonito ao feio, 3 cabelos. Critérios e fotos na [seção 5 do plano](docs/PLANO_BASE_PROPRIA.md#5-bp1-a-menor-entrega-que-prova-tudo). Como usar e mudar medidas: [README](ferramentas/blender/propria/README.md); [proporções](docs/PROPORCOES_ROSTO.md). ☑ **Alan aprovou** pelas folhas de `fotos_npcs/rosto_v2/` ("Gostei dessa nova melhorou mto"; a versão 1 está em `rosto_v1/`) | BP0 | Claude Code VS Code | **Opus alto** |
| BP1.2 ☑ **feita e aprovada em 26/12** | **Corpo, mãos, esqueleto, pesos, formas de adulto** (busto, bumbum, quadril, pernas, cintura, peso, músculos, altura) e uma roupa de vila de cada, com as formas pela mesma conta do corpo. Sempre vestidos. Aqui fica o ponto de troca para o plano B. VRoid de molde só em medidas, como no rosto. ☑ **Alan aprovou** ("Sim, aprovo o corpo"), com três correções que abrem a BP1.3. Fotos: `fotos_npcs/corpo_v1/` (a principal é `bp1_2_corpo.png`). Não foi preciso o plano B. [Medidas](docs/PROPORCOES_CORPO.md), [como gerar](ferramentas/blender/propria/README.md) | BP1.1 | Claude Code VS Code | **Opus alto** |
| BP1.3 ☑ **feita em 26/12** (fotos em `fotos_npcs/base_propria/`, à espera do olhar do Alan) | Primeiro, as correções do corpo: pescoço da mulher mais curto, botas menores e colete do homem sem armar nos ombros. Depois, **ligar no plugin:** bases `propria_feminino` e `propria_masculino`, expressões escritas com as nossas formas, sombra pela cor da pele, camadas com uma região por perna, catálogo 10; folha de entrega com a comparação que mostra que não é cópia; gerar tudo de novo sem a pasta do VRoid. Avisar o Alan com as fotos e seguir para a A22.4 e o guia mínimo, que não esperam resposta; a parada é antes da A24 | BP1.2 | Claude Code VS Code + **Alan aprova** | **Opus alto** |
| BP2.1 ☑ **feita em 31/12** (fotos em `fotos_npcs/bp2_1/`, à espera do olhar do Alan) | O que o Alan pedir nas fotos; 5 feições e 4 olhos por sexo; rosto do homem de frente menos simples e olho menos estreito de longe no 3/4. As feições são peças de rosto e o tipo de olho é um encaixe novo, no catálogo 11; receitas e sementes antigas não mudam. [Feições e olhos](docs/PROPORCOES_ROSTO.md#feições-e-tipos-de-olho-bp21) | **aprovação** | Claude Code VS Code | **Opus alto** |
| BP2.2 ☑ **feita em 31/12** (fotos em `fotos_npcs/bp2_2/`, à espera do olhar do Alan) | Cabelos: 6 por sexo, que aceitam capuz e chapéu e seguem a largura do rosto. Corrigidos da versão 2: os degraus no topo do cabelo do homem, e as colunas retas e pontas serrilhadas do comprido. São peças novas, no catálogo 12; os três cabelos de antes ficam na aba e nas receitas antigas, sem mudança. [Os cabelos](docs/PROPORCOES_ROSTO.md#cabelos-bp22) | BP2.1 | Claude Code VS Code | **Opus alto** |
| BP2.3 ☑ **feita em 31/12** (fotos em `fotos_npcs/bp2_3/`, à espera do olhar do Alan) | Recosturar as nossas 24 peças (51 a 55) no corpo novo, com o mesmo número e menos triângulos. São 11 da mulher e 13 do homem, no catálogo 13, com os encaixes `vestido`, `cabeca` e `ombros`; ficam fora do sorteio até a BP2.5 conferir os trajes. [Como são feitas](ferramentas/blender/propria/README.md#corpo-e-roupa) | BP2.1 | Sonnet do Pro no VS Code | Sonnet Pro, esforço alto |
| BP2.4 ☑ **feita em 31/12** (fotos em `fotos_npcs/bp2_4/`, à espera do olhar do Alan) | Roupas novas do povo: saia longa, vestido de vila, casaco de comerciante, sapato, faixa e avental feminino. São 6 peças da mulher e 3 do homem, no catálogo 14, com o encaixe novo `faixa`; ficam fora do sorteio até a BP2.5. [Como são feitas](ferramentas/blender/propria/README.md#corpo-e-roupa) | BP2.3 | Claude Code VS Code | **Opus alto** |
| BP2.5 ☑ **feita em 31/12** (fotos em `fotos_npcs/bp2_5/`, à espera do olhar do Alan) | Perfis, paletas, trajes conferidos por foto, catálogo do beta fechado (o 11 é da BP2.1, o 12, da BP2.2, o 13, da BP2.3, o 14, da BP2.4, e o 15 liga tudo no sorteio) e lote de 60 moradores sem dois parecidos. **Atualização depois da primeira liberação** | BP2.4 | Sonnet do Pro no VS Code | Sonnet Pro, esforço alto |
| BP2.6 ☑ **feita em 31/12** (fotos em `fotos_npcs/bp2_6/`, à espera do olhar do Alan) | *Depois do beta.* **Corpo infantil próprio**, um só, neutro, só com roupa infantil comum, sem perfis nem formas de adulto, como já é; as 23 roupas infantis recosturadas; a trava inteira passa antes de ligar a opção. Catálogo 16 | BP2.3 | Claude Code VS Code | **Opus alto** |
| BP2.7 ☑ **feita em 31/12** (fotos em `fotos_npcs/bp2_7/`, à espera do olhar do Alan) | *Depois do beta.* [Conversor de receita antiga](docs/RECEITA_NPC.md#converter-receita-antiga), com aviso de cada troca e a receita de antes guardada; os testes rodam na base própria, e `-- --vroid` roda a mesma suíte nos bonecos | BP2.5 | Sonnet do Pro no VS Code | Sonnet Pro, esforço alto |
| BP2.8 ☑ **feita em 31/12** (fotos em `fotos_npcs/bp2_8/`, à espera do olhar do Alan) | *Depois do beta.* Mais rostos (2 por sexo) e cabelos (3 por sexo), e as roupas que faltavam aos perfis (tabela do andar 3), com o encaixe novo das luvas. Catálogo 18. Os defeitos de roupa da A22.3 consertados na peça, e a estrela do favorito | BP2.5 | Claude Code VS Code | **Opus alto** |

### Ordem até o beta

Ordem até a **primeira liberação**, aprovada pelo Alan em 25/12 ("Sim, pode ser essa ordem então"):

1. **A22** (assar) e **A22.1** (pedido em uma linha e por descrição).
2. **BP1.2** (corpo), feita em 26/12. **Parado, esperando a aprovação do corpo.**
3. **BP1.3** ☑ (ligar no plugin) e **A22.4** ☑ (prova com a base própria e 60 cópias).
4. **Guia mínimo de uso** ☑ (parte da A22.2), curto, para quem vai pedir os NPCs: [docs/GUIA_DE_USO.md](docs/GUIA_DE_USO.md).
5. **Parar e pedir o ok do Alan para a A24.** Com ele: 2 ou 3 NPCs numa vila do Bosque, e depois a cidade.

O pedido de NPC e o guia **não dependem do Claude**: comando comum de terminal, texto simples e exemplos que o Sonnet, o Antigravity ou outra IA que rode comandos consiga seguir.

**Como atualizações, sem segurar o Bosque:** BP2.1 a BP2.5. **Depois**, nesta ordem: BP2.6, A20 parte 2, A21, A22.3, BP2.7, BP2.8, A31, A32 e o resto. **Exceção:** se na A22.4 as 60 cópias ficarem abaixo de 60 FPS na RTX 2060, a A31 sobe para antes da A24.

## Andar 5 — NPC pronto para jogo ☐

| # | Trabalho | Antes | Quem faz | Modo |
|---|---|---|---|---|
| A22.0 ☑ | **Conferência de origem (25/12).** Nada do VRoid sai num NPC de entrega: cada peça diz a origem (`procedencia`), e a malha, a UV, os pesos, o esqueleto e as texturas são comparados com impressões digitais dos originais, que estão no git só em números. `nucleo/entrega.gd` grava a entrega só se passa, e o boneco de teste sai marcado e nunca passa. Pega cópia em outra escala, tremida, reordenada, recortada, com UV ou textura nova, e rosto refeito por cima; o que não pega está em [ORIGEM_ASSETS](docs/ORIGEM_ASSETS.md#a-conferência). As peças 51 em diante e o corpo infantil não passam até serem refeitos | BP1.1 | Claude Code VS Code | **Opus alto** |
| A22 ☑ | **Assar NPC (25/12).** Da receita sai uma cena que roda sem o plugin, com trajes, itens, ficha, módulos e retratos; o mesmo id e o mesmo caminho ao refazer. **Trocar só a roupa ou a arma** mantém rosto e cabelo. **NPC novo durante o jogo** sai do estoque já assado, em segundo plano, com semente e sem repetir. De longe, para o balanço e o piscar e anima menos vezes. O que o jogo chama é fixo ([NPC assado](docs/RECEITA_NPC.md#npc-assado)), para a A31 mudar por dentro. Botão **Assar** nas abas NPC e Lote, e `ferramentas/godot/assar.gd` pelo terminal. Provado num projeto vazio e num `.pck`: foto idêntica à da aba. A base do VRoid só sai como boneco de teste; a entrega já funciona com a cabeça e o cabelo nossos e espera a BP1.3 ligar a base. Créditos do MToon e do importador (MIT) no pacote | F3.8 | Claude Code VS Code | **Opus alto** |
| A22.1 ☑ | **Feito em 26/12: [docs/PEDIDOS.md](docs/PEDIDOS.md), `ferramentas/godot/pedir.gd`.** Pedido em uma linha pela linha de comando ("12 camponeses e 2 guardas" gera e assa sem abrir a aba; usa o lote da A11). O sorteio **evita dois parecidos na mesma cidade**. **Pedido por descrição:** o Claude, ou outra IA que rode comandos, pede cada NPC **adulto** descrevendo a aparência (busto, bumbum e pernas grandes, pequenos, grossos ou finos; altura, peso, bonito ou feio), a roupa e a personalidade. Criança fica fora disso: só o corpo infantil próprio | nova | Sonnet do Pro no VS Code | Sonnet Pro, esforço alto |
| A22.2 ☑ | **Feita em 31/12.** Guia curto de uso para os jogos. Um **guia mínimo**, que qualquer IA siga, sai antes da primeira liberação; o resto vem depois. **Mínimo feito em 26/12; o resto, em 31/12:** o que cada tipo veste, cuidados antes de gravar num jogo, levar uma cidade inteira e escolher quem aparece ([docs/GUIA_DE_USO.md](docs/GUIA_DE_USO.md)) | nova | Sonnet do Pro no VS Code | Sonnet Pro, esforço alto |
| A22.3 ☑ | **Feita em 31/12.** Conferência automática de cada NPC assado, com foto e aviso de peça atravessando. Ao assar, a fábrica olha a roupa parada, andando, sentada e de braços para cima, avisa o que furou e tira foto com um anel no lugar; folhas de 20 por vez. É aviso: não impede o NPC de sair. `ferramentas/godot/conferir.gd` confere os que já existem ([como funciona](docs/RECEITA_NPC.md#conferência-de-roupa)). ☐ **Alan confere** as fotos em `fotos_npcs/conferencia/` | nova | Claude Code VS Code | **Opus alto** |
| A22.4 ☑ | **Feita em 26/12.** **Prova:** 1 NPC assado, só com a base própria, rodando e andando num projeto vazio de teste, fora dos jogos; e a medição de 60 cópias na RTX 2060. **Resultado**, andando com a animação `andar` do Bosque: 60 mulheres de cabelo comprido de perto a **115 FPS** e a 20 m a 286; 60 homens, **118** e 265. A regra dos 60 FPS passou: **a A31 não sobe** ([números](docs/FILA.md#prova-no-jogo-a224)) | nova | Sonnet do Pro no VS Code | Sonnet Pro, esforço alto |

## Andar 6 — Qualidade gráfica ☐
O original fica sempre guardado na maior qualidade, e os outros níveis saem dele. Assim o jogo roda em 4K numa placa forte e, com gráficos bem reduzidos, numa GTX 660.

| # | Trabalho | Antes | Quem faz | Modo |
|---|---|---|---|---|
| A31 | Juntar malhas e atlas de textura, **guardando o original na maior qualidade**; pensar em materiais além do MToon (reassar os NPCs depois) | F3.7 | Claude Code VS Code | **Opus alto** |
| A32 | Níveis **máximo, alto, médio e baixo** gerados automaticamente do original (texturas, malha e LOD, contorno, ossos de mola, sombra), para NPC e monstro e para materiais além do MToon; o **baixo é medido na GTX 660** do Alan. Mais o selo de orçamento (verde, amarelo, vermelho). Vai da **RTX 5090 à GTX 660**. **Meta: 12 personagens + 120 monstros a 60 FPS na RTX 2060.** O gargalo medido é o **processador animando corpos** (Lumeria, 160 personagens: 28 a 37 FPS, e 65 a 83 sem animação; Bosque, 120 monstros na Alta: 107, e 150 sem animação). Por isso: menos malhas por NPC, versão simples de longe e animação reduzida ao longe. **Versão leve para multidão**, medida com 100 NPCs (celular fora por enquanto) | nova | Claude Code VS Code | **Opus extra alto** |

## Andar 7 — Monstros (Bloco B) ☐

| # | Trabalho | Quem faz | Modo |
|---|---|---|---|
| B1 | Bases de monstro (CC0 ou próprias) + encaixes em ossos: chifres, caudas, asas, espinhos, armas | Sonnet do Pro no VS Code | Sonnet Pro |
| B2 | Tamanho e proporção por osso + cores | Sonnet no VS Code | Sonnet Pro |
| B3 | Escala de ameaça: normal, elite, chefe | Sonnet no VS Code | Sonnet Pro |
| B4 | Padrões procedurais na pele (listras, manchas, escamas) | Claude Code VS Code | **Opus alto** |
| B5 | Mutação por semente (misturar partes de espécies) | Claude Code VS Code | **Opus alto** |
| B6 | Assar monstro (usa A22 e A31) | Claude Code VS Code | **Opus alto** |
| B7 | **Prova:** 1 monstro assado rodando num projeto vazio de teste, fora dos jogos | Claude Code VS Code | **Opus alto** |

## Andar 8 — Animações prontas, antes dos jogos ☐
Sem isto, NPCs e monstros chegariam aos jogos parados. Monstro com esqueleto não humanoide não aproveita a biblioteca humanoide: precisa de animação própria.

| # | Trabalho | Quem faz | Modo |
|---|---|---|---|
| C1 | Biblioteca de animações prontas + prévia + retarget pelo esqueleto humanoide, anotando origem e licença de cada uma. Inclui **poses de acampamento** (sentar, dormir, comer, aquecer as mãos, conversar) | Sonnet do Pro no VS Code | Sonnet Pro |

## Andar 9 — Jogos ☐
Bosque Errante e Lumeria são em **anime** e usam **os mesmos assets**, monstros incluídos. O que muda em como cada um joga se vê depois, com cada jogo.

| # | Trabalho | Antes | Quem faz | Modo |
|---|---|---|---|---|
| A23 | Ajustes depois da aprovação (sorteio, paletas, formas) | F3.10 | Claude na nuvem | Opus médio |
| A24 | Copiar plugin + importador **primeiro para o Bosque Errante** (testar com 2 ou 3 NPCs numa vila) e **depois para a Lumeria**; excluir o plugin da exportação | F4.1 | Claude na nuvem + Alan | Opus médio |
| A25 | Vilas com listas de NPCs assados | F4.2 | Sonnet do Pro no VS Code | Sonnet Pro |
| A26 | Criação do grupo com heróis já assados | F4.3 | Claude Code VS Code | **Opus alto** |
| A27 | Save: id da receita + estado | F4.4 | Sonnet no VS Code | Sonnet Pro |

## Andar 10 — Resto da animação, skills e IA avançada ☐

### Fábrica de animação (resto do Bloco C)
Fica **dentro deste mesmo plugin** e vem antes da versão vendável. O Alan descreve com as palavras dele uma pose ou uma sequência de poses, ela acontece no personagem, e ele corrige falando ("levanta mais o braço").

A ordem das linhas é a ordem de fazer: o ajuste de mãos e pés (C4) vem **antes** do gesto por texto (C3).

| # | Trabalho | Quem faz | Modo |
|---|---|---|---|
| C2 | Mistura e camadas (andar + acenar) | Sonnet do Pro no VS Code | Sonnet Pro |
| C4 | Ajuste automático de mãos e pés (IK): pé no chão, mão no alvo, olhar | Claude Code VS Code | **Opus alto** |
| C3.1 | Gesto por texto: formato da pose + **teste de 10 poses** para o Alan ver a qualidade. Só segue se ele aprovar | Claude Code VS Code + **Alan aprova** | **Opus extra alto** |
| C3.2 | Sequência de poses (quadros-chave com tempo) + correção falando | Claude Code VS Code | **Opus alto** |
| C3.3 | Luta, dança e corrida: partem de animações prontas, alteradas por texto | Claude Code VS Code | **Opus alto** |
| C5 | Texto→animação por serviço externo + importação e retarget (serviço pago só com o OK do Alan) | Claude Code VS Code | **Opus alto** |

### Fábrica de skills (Bloco S)
Começa **depois da animação (se ela der certo)** e antes da versão vendável. Serve para criar skill nova **gastando poucos tokens**: blocos prontos nossos (projétil, área, escudo, rastro, impacto, som) e uma **receita curta por skill** (cor, tamanho, tempo, dano), com variações por semente. Para consultar quando chegar a hora: as skills de habilidades, partículas, shaders e animação da GodotPrompter. Os blocos rodam dentro do jogo, então ficam numa pasta separada da do plugin de personagens (que não vai no build).

| # | Trabalho | Quem faz | Modo |
|---|---|---|---|
| S1 | Exemplos: os assets que o Alan fornecer e, primeiro, as skills do Survivor e do Bosque Errante. Origem e licença de cada pacote em `docs/ORIGEM_ASSETS.md` | **Alan** + Claude Code VS Code | **Opus alto** |
| S2 | Formato da receita de skill e como os blocos entram no jogo | Claude Code VS Code | **Opus extra alto** |
| S3 | Blocos próprios: projétil, área, escudo, rastro, impacto e som | Claude Code VS Code | **Opus alto** |
| S4 | Variações por semente e travas | Sonnet do Pro no VS Code | Sonnet Pro |
| S5 | Aba com prévia da skill | Sonnet do Pro no VS Code | Sonnet Pro |
| S6 | Dicionário de comandos para o Claude escrever e editar receitas de skill | Claude na nuvem | Opus médio |

### IA avançada (Bloco D)
| # | Trabalho | Quem faz | Modo |
|---|---|---|---|
| D1 | Modo conversa v2: servidor MCP do Godot (instalar só com o OK do Alan) | Claude Code VS Code | **Opus alto** |
| D2 | Modo conversa v3: chat no plugin com chave de API do usuário | Claude Code VS Code | **Opus extra alto** |
| D3 | Acessório de monstro por texto→3D: limpar, reduzir e encaixar | Claude Code VS Code | **Opus extra alto** |
| D4 | Multidão barata: mesma malha, cores por instância | Claude Code VS Code | **Opus extra alto** |

## Andar 11 — Outros estilos ☐
Por último. Cada conjunto de estilo tem bases e peças próprias, que **não se misturam** entre conjuntos; receita, semente e animações continuam as mesmas. Os modelos são fornecidos pelo Alan. **Cada pacote de modelo precisa de origem e licença** anotadas em `docs/ORIGEM_ASSETS.md` antes de entrar no projeto.

| # | Trabalho | Quem faz | Modo |
|---|---|---|---|
| A28 | Roteiro e script para gerar bases realistas no MPFB 2 (masculina e feminina, formas de corpo e rosto) e exportar no esqueleto humanoide | **Alan** no Blender + Claude Code VS Code | **Opus alto** |
| A29 | PerfilDeBase realista + catálogo + material PBR (no lugar do MToon) | Sonnet do Pro no VS Code | Sonnet Pro |
| A30 | Seletor de conjunto de estilo no plugin e por projeto | Sonnet no VS Code | Sonnet Pro |
| A33 | Estilo **Ultra HD** com modelos fornecidos pelo Alan; origem e licença de cada um em `docs/ORIGEM_ASSETS.md` | Claude Code VS Code | **Opus alto** |
| A34 | Estilo **voxel** com modelos fornecidos pelo Alan; origem e licença de cada um em `docs/ORIGEM_ASSETS.md` | Claude Code VS Code | **Opus alto** |
| A35 | Estilo **low poly** com modelos fornecidos pelo Alan; origem e licença de cada um em `docs/ORIGEM_ASSETS.md` | Claude Code VS Code | **Opus alto** |
| A36 | Estilo **cartoon** com modelos fornecidos pelo Alan; origem e licença de cada um em `docs/ORIGEM_ASSETS.md` | Claude Code VS Code | **Opus alto** |
| A37 | *Para bem depois, por recado do chat principal em 25/12.* Estilo extra **inspirado no Mojulo** (Apache 2.0, conferir antes), refeito com código próprio. O anime continua sendo o principal | Claude Code VS Code | **Opus alto** |

## Andar 12 — Versão vendável (Bloco E) ☐

| # | Trabalho | Quem faz | Modo |
|---|---|---|---|
| E1 | Núcleo neutro testado com base CC0 (inclui a antiga reserva R1, Quaternius) | Alan + Claude Code VS Code | **Opus alto** |
| E2 | Pacote sem VRoid e sem Mixamo + demo com bases e animações CC0; skills só com blocos nossos ou CC0 | Sonnet do Pro no VS Code | Sonnet Pro |
| E3 | Exportar GLB | Sonnet do Pro no VS Code | Sonnet Pro |
| E4 | Documentação em PT e EN + textos e fotos de loja | Claude na nuvem | Opus médio |
| E5 | Licença do comprador (aviso VRoid) + escolha da loja; publicar só com o OK do Alan | Claude na nuvem + **Alan decide** | Opus médio |
| E6 | Revisão final e testes | Claude Code VS Code | **Opus alto** |

---

## Ideias guardadas (do Alan, ainda sem etapa)
- **Roupas modulares procedurais do zero**, sem nada do VRoid.
- **Claude criando roupas** por conta própria.
- **Construtor de roupas dentro do jogo**, só com peças feitas do zero (com peças do VRoid a licença não deixa).
- **Rostos e olhos**: só depois de as roupas estarem testadas.
- **Monetizar** só conteúdo CC0 ou feito do zero.
- **Roupas de calor e de frio** (25/12, para bem depois).
- **Animações com jeito próprio** (25/12, para bem depois): cada um pula diferente, tropeça, cai.
