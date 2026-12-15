# CAMINHO — Fábrica de Personagens

Plano por etapas. Em cada etapa: **quem faz** e **em que modo**.

## Regras de quem faz (do Alan)

| Situação | Quem faz | Modo |
|---|---|---|
| Trabalho na nuvem (planejar, revisar, documentar, integrar pouco código) | Claude na nuvem | **Opus médio** |
| Trabalho difícil | Claude Code no VS Code, sessão nova e curta | **Opus alto / extra alto / máximo** (escolher antes) |
| Pacote de Sonnet com até ~2.000 palavras | **Sonnet do plano Free** (colado no chat) → o Claude do VS Code só coloca nos arquivos | Sonnet Free |
| Trabalho de Sonnet maior que isso | Claude Code no VS Code, sessão nova e curta | **Sonnet do Pro** |
| Dúvida | — | sobe o modelo ou o esforço |

Cada linha abaixo é **uma sessão**. Comece a sessão já no modo indicado.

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
- Meta do VRM masculino diz `modification: prohibited` (a feminina diz `allowModification`). Acertar no VRoid antes de reexportar, para ficar igual.

---

## Importador VRM recomendado

**V-Sekai `godot-vrm`** ("VRM importer, MToon shader and SpringBone" — github.com/V-Sekai/godot-vrm, também na Asset Library).
Lê VRM 0.x e **1.0**, traz o shader **MToon** (visual do VRoid) e os ossos de mola (cabelo e saia balançando).
Instala como `addons/vrm/` + `addons/Godot-MToon-Shader/` em cada jogo (só o shader e os scripts de mola precisam ir no build).

Plano B, se a versão dele não funcionar no Godot 4.7: Blender com o add-on **VRM Add-on for Blender** → exportar `.glb` e usar o importador glTF nativo do Godot com um shader toon próprio. A F3.1 decide isso com teste real.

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
| F1.1 | Lista de peças e regras de exportação (mesma base, mesmas opções de exportação, VRM 1.0, meta igual nos dois sexos, nome `cabelof2.vrm`, `conjuntof2.vrm`…) | Claude na nuvem | Opus médio |
| F1.2 | Fazer as peças no VRoid e exportar cada uma em sua pasta | **Alan** | — (VRoid Studio) |

### F2 — Blender: separar peças e criar formas ☐
| # | Trabalho | Quem faz | Modo |
|---|---|---|---|
| F2.1 | Script Blender (Python) que abre cada `.vrm`, separa cabelo e roupa por material, tira o corpo duplicado e salva cada peça sozinha **no mesmo esqueleto da base** | Claude Code VS Code | **Opus alto** |
| F2.2 | Corpo escondido sob a roupa: marcar regiões (máscara) para o plugin esconder pele que atravessa | Claude Code VS Code | **Opus alto** |
| F2.3 | Esculpir formas de corpo (mulher: mais curvas, cintura, busto, quadril; homem: mais robusto, ombros, braços, barriga) e de rosto (queixo, maçã, nariz, olhos) | **Alan** no Blender, com roteiro do Claude | Opus alto (roteiro) |
| F2.4 | Script que copia as formas do corpo para cada roupa (para a roupa acompanhar o corpo) e exporta tudo em VRM 1.0 | Claude Code VS Code | **Opus alto** |

### F3 — O plugin (subetapas pequenas) ☐
Cada subetapa = uma sessão curta. Testar num projeto Godot 4.7 de teste na raiz deste repositório.

| # | Trabalho | Quem faz | Modo |
|---|---|---|---|
| F3.0 | Projeto de teste (`project.godot`) + instalar e testar o importador VRM com `corpo.vrm` | Claude na nuvem (Alan abre no Godot) | Opus médio |
| F3.1 | **Formato da receita** (`Resource` com semente, sexo, perfil, peças, cores, formas, versão) — vem antes de tudo porque o resto depende dele | Claude na nuvem | Opus médio |
| F3.2 | **Importação VRM** e catálogo de peças (lê as pastas `female/` e `male/`, monta a lista) | Sonnet do Pro no VS Code | Sonnet Pro |
| F3.3 | **Aba da interface** (`plugin.gd` + painel: listas de peças, cores, sliders, prévia 3D) | Sonnet do Free (pacote ≤ 2.000 palavras) → VS Code coloca nos arquivos | Sonnet Free |
| F3.4 | **Sorteio por semente** (regras por sexo, perfil e classe; mesma semente = mesmo NPC) | Sonnet do Free → VS Code coloca | Sonnet Free |
| F3.5 | **Cores** (paletas de pele, cabelo, olhos e roupa no MToon, sem cores feias) | Sonnet do Free → VS Code coloca | Sonnet Free |
| F3.6 | **Encaixe de roupa no corpo** (mesmo esqueleto, formas sincronizadas, esconder pele sob a roupa) | Claude Code VS Code | **Opus alto** |
| F3.7 | **Junção de malhas** para desempenho (uma malha e poucos materiais por NPC, atlas de textura) | Claude Code VS Code | **Opus extra alto** |
| F3.8 | **Assar o NPC pronto**: salvar cena `.scn` do NPC + receita, que roda **sem o plugin** (exigência da licença) | Claude Code VS Code | **Opus alto** |
| F3.9 | **Fotos de 20 NPCs** (10 mulheres, 10 homens) numa folha de contato para aprovação | Sonnet do Free → VS Code coloca; **Alan aprova** | Sonnet Free |
| F3.10 | Ajustes depois da aprovação (regras de sorteio, paletas, formas) | Claude na nuvem | Opus médio |

### F4 — Ligar aos jogos ☐
| # | Trabalho | Quem faz | Modo |
|---|---|---|---|
| F4.1 | Copiar `addons/fabrica_personagens/` + importador para Bosque Errante e Lumeria; excluir o plugin da exportação; checklist | Claude na nuvem + Alan | Opus médio |
| F4.2 | **Vilas**: cada vila tem sua lista de NPCs prontos (receitas assadas) e os coloca no mapa | Sonnet do Pro no VS Code | Sonnet Pro |
| F4.3 | **Criação do grupo**: o jogador escolhe heróis entre modelos **já assados** (perfil `heroi`, classes archer/mage/priest/warrior); nada de montar peças no jogo | Claude Code VS Code | **Opus alto** |
| F4.4 | **Save**: salvar só o id da receita + estado do NPC | Sonnet do Free → VS Code coloca | Sonnet Free |

### Reserva — Quaternius (CC0) ☐
Usar só se o caminho VRoid travar (licença ou técnica). Pacotes modulares CC0 da Quaternius, esqueleto de 65 ossos. A receita (F3.1) já deve ter um campo "fonte" (`vroid` / `quaternius`) para a troca não quebrar nada.

| # | Trabalho | Quem faz | Modo |
|---|---|---|---|
| R1 | Baixar pacotes para `reserva/` (fora do git) e testar no plugin | Alan + Claude Code VS Code | Opus alto |
