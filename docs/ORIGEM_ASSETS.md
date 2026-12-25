# Origem dos assets

De onde vem cada arte que o plugin usa. **Nenhuma peça foi baixada nem gerada por serviço externo.** A arte pronta fica em `personagens/` (fora do git); no git vão só os scripts que a fazem.

| O que | Origem | Pode ir na versão vendável? |
|---|---|---|
| Corpos `Female Model`, `Male Model` e as peças com número até 50 (`cabelo_f04`, `cima_m01`...) | VRoid Studio, exportadas pelo Alan | Não: seguem a licença do VRoid (etapa A22.0) |
| Peças com número de 51 em diante (`vestido_m51`...) | **Feitas por nós**, por script: `ferramentas/blender/costura.py`, lista em `pecas_proprias.json`, moldes em `bl_moldes_*.py` | Malha e textura, sim. Mas veja a ressalva abaixo |
| Roupas infantis (números de 71 em diante: `cima_f71`, `vestido_f71`, `calcado_m72`...) | **Feitas por nós**, por script: `costura.py --infantis`, moldes em `bl_moldes_infantil.py`, costuradas num manequim liso feito por conta (`ManequimInfantil`, em `bl_infantil.py`), e não no corpo do VRoid | Malha e textura, sim; o esqueleto do `.vrm`, com a ressalva abaixo |
| Corpo de criança (`corpo_infantil.vrm`) | **Derivado do VRoid** por script (`ferramentas/blender/infantil.py`): do corpo careca ficam só cabeça, pescoço, mãos, antebraços e canelas, encolhidos e alisados; tronco, ombros, coxas e pés não existem | Não: segue a licença do VRoid |
| **Base própria: rosto e olhos**, mulher e homem (`personagens/propria/*/cabeca.vrm` e `cabeca_formas.vrm`; BP1.1) | **Feitos por nós**, do zero, por script: `ferramentas/blender/propria/`. Malha, UV, formas, texturas e esqueleto calculados de `medidas.py`; nenhum arquivo do VRoid é aberto. As [proporções](PROPORCOES_ROSTO.md) vêm da média de vários animes, só em números | Sim, sem ressalva |
| **Base própria: cabelos** `cabelo_f101`, `cabelo_f102` e `cabelo_m101` (BP1.1) | **Feitos por nós**, por script: `penteados.py` e `cabelo.py`, malha, textura e ossos | Sim, sem ressalva |
| Itens da prévia (espada, escudo, foice, galhada, círculo rúnico...) | **Feitos por nós**: formas simples escritas em `addons/fabrica_personagens/itens/*.itens.json` e montadas na hora por `nucleo/itens.gd` | Sim |
| Emblemas (lua, chama, onda, árvore, torre, estrela, martelo) | **Feitos por nós**: desenho vetorial em `addons/fabrica_personagens/emblemas/basicos.emblemas.json` | Sim |
| Desenhos das camadas e marcas (tatuagens, bordados, cicatriz, sujeira, remendo, curativo, faixas, guirlanda) | **Feitos por nós**: desenho vetorial escrito por `ferramentas/desenhos/gerar_desenhos.py` (rodar de novo dá o mesmo arquivo), em `addons/fabrica_personagens/desenhos/basicos.desenhos.json`. Os "sinais do clã" são inventados, não são de alfabeto nenhum | Sim |
| PNG em `res://desenhos` | De quem os põe lá; o plugin não traz nenhum | Só com direito de uso da imagem |

**Base própria (a partir da BP1).** Rosto e três cabelos já existem (BP1.1); corpos, outros cabelos e roupas serão feitos por nós, do zero, por script, sem abrir arquivo do VRoid. Cada parte ganha uma linha na tabela acima quando existir; sem linha aqui, a parte não entra num NPC de entrega. Regras e teste: [PLANO_BASE_PROPRIA.md](PLANO_BASE_PROPRIA.md#6-como-provar-que-nada-foi-copiado).

**Ressalva das peças nossas.** A malha é desenhada pelo molde e a textura é pintada por conta: nenhum vértice, triângulo, UV ou imagem do VRoid entra nelas. O corpo do VRoid é usado como manequim, e dele vêm três coisas:

1. as **medidas** (contorno do corpo em cada altura), para a roupa servir;
2. os **pesos dos ossos**, copiados do ponto de pele mais perto;
3. o **esqueleto** do `.vrm` (nomes, posições e a ficha VRM), para vestir no mesmo personagem.

Para a versão vendável: gerar de novo com um corpo de outra origem (o `costura.py` só precisa trocar o corpo). O `.vrm` pronto de hoje, feito sobre o corpo do VRoid, não deve ser vendido.
