# F2.3 — Roteiro para esculpir as formas de corpo e rosto (Alan, no Blender)

As formas já existem, feitas por script (`formas.py criar`). Elas mexem na região certa,
mas são simples. Este roteiro é para deixar cada uma bonita. Não precisa fazer tudo de uma vez:
uma forma por dia já ajuda, e o resto do caminho funciona com as formas do script.

## Antes de começar

1. Rode `python ferramentas\blender\formas.py criar` (se ainda não rodou).
2. Abra no Blender 4.5 (o de `%LOCALAPPDATA%\Programs\Blender\...\blender.exe`):
   `personagens\female\pecas\corpo_formas.blend` (depois o `male`).
3. Olhe `previas_formas.png` na mesma pasta: mostra cada forma em 0 e em +1.

## Regras (para não quebrar nada)

- **Nunca** mexa na forma `Basis`, nas formas `Fcl_...` (expressões do VRoid) nem no esqueleto.
- **Nunca** apague, junte ou crie vértices (nada de "Merge", "Delete", "Subdivide", "Decimate").
  O número de vértices tem que continuar igual: o plugin e as roupas dependem disso.
- Não mexa perto da **costura do pescoço** e da borda do rosto (onde a malha `Body` encontra a `Face`).
  Se mexer, abre um buraco entre o corpo e o rosto.
- Uma forma mexe só na sua região. Ex.: `corpo_cintura` não pode mudar o busto.
- Salve com Ctrl+S no mesmo `corpo_formas.blend`.

## Passo a passo para cada forma

1. Selecione a malha `Body` (formas `corpo_...`) ou `Face` (formas `rosto_...`).
2. Painel da direita → **Dados do objeto** (triângulo verde) → **Shape Keys**.
3. Clique na forma (ex.: `corpo_cintura`) e ligue o **alfinete** ("Shape Key Lock", ícone de alfinete
   embaixo da lista) para ver só ela. Ponha o **Value** em 1.
4. Mude para **Sculpt Mode** (Ctrl+Tab ou menu do topo).
5. Pincéis que servem:
   - **Grab** (G): puxa uma área inteira. O melhor para cintura, quadril, queixo.
   - **Inflate** (I): enche ou esvazia (Ctrl inverte). Bom para busto, braços, coxas, maçãs.
   - **Smooth** (Shift segurado): alisa. Use sempre no fim.
   - Raio (F) grande e força (Shift+F) baixa. Ligue a **simetria X** (ícone de borboleta / "X" no topo).
6. Esculpa a forma no **máximo** que ela deve chegar (o plugin usa de -1 a 1; o -1 é o contrário).
7. Volte ao **Object Mode** e teste o Value entre -1 e 1. Se ficar feio em -1, suavize.
8. Desligue o alfinete, zere o Value e salve.

## O que cada forma deve fazer (alvo em +1)

Corpo feminino (mais curvas, bonita, sem exagero):
- `corpo_busto`: busto maior e redondo, sem empurrar os ombros.
- `corpo_cintura`: cintura bem marcada (−1 = cintura reta).
- `corpo_quadril`: quadril e bumbum mais largos.
- `corpo_coxas`: coxas mais cheias, sem engrossar o joelho.

Corpo masculino (robusto e bonito):
- `corpo_ombros`: ombros largos (deltoide), sem levantar o ombro.
- `corpo_bracos`: bíceps e antebraço fortes; mãos iguais.
- `corpo_peito`: peitoral.
- `corpo_barriga`: barriga para a frente (para NPCs mais velhos / gordos).
- `corpo_musculo`: braços, ombros, peito e coxas fortes, sem barriga.

Os dois:
- `corpo_peso`: corpo todo mais cheio. Cabeça, mãos e pés não mudam. No plugin vai só até −0,6 (magro, sem ficar
  doente); `corpo_musculo` também, e `corpo_barriga` até −0,3.

Rosto (malha `Face`):
- `rosto_queixo`: queixo mais comprido e pontudo.
- `rosto_mandibula`: mandíbula mais larga e quadrada (bom para homens).
- `rosto_fino`: rosto mais fino embaixo dos olhos (−1 = mais redondo).
- `rosto_macas`: maçãs do rosto mais altas.
- `rosto_nariz`: nariz maior.
- `rosto_olhos`: olhos maiores (mexa junto pálpebra, cílios e íris; o branco do olho e a íris têm que
  continuar dentro da pálpebra).

## Quer uma forma nova?

Adicione com o **+** na lista de Shape Keys, dê um nome começando com `corpo_` ou `rosto_`
(só letras minúsculas, sem acento: `corpo_pernas_longas`), esculpa e salve.
Para ela aparecer no plugin é preciso pôr os limites em `ferramentas\blender\formas_dados.py` e o nome em `formas`, no
`.tres` da base: peça ao Claude.

## Depois de esculpir

1. Feche o Blender.
2. Rode `python ferramentas\blender\formas.py criar` (sem `--refazer`): ele mantém o que você
   esculpiu, gera o `corpo_formas.vrm` e a folha de prévias de novo.
3. Rode `python ferramentas\blender\formas.py copiar` para as roupas e cabelos ganharem as formas
   (~50 s por corpo; ele percebe sozinho que o corpo mudou, não precisa de `--refazer`).
4. Olhe `previas_formas.png` e me avise.

Cuidado: `formas.py criar --refazer NOME` **apaga** o que foi esculpido nessa forma e volta à do script.
