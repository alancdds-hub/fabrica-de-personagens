# Proporções do rosto e do cabelo (BP1.1)

Medidas tiradas **a olho**, com régua sobre imagens de divulgação de animes conhecidos, só para achar a **média do traço**. Nenhuma imagem foi guardada, usada como molde ou como textura, e nenhum personagem foi copiado. Todos os números são proporções, com erro de uns 10%.

- **F** = largura do rosto na linha dos olhos
- **E** = distância da linha dos olhos até a ponta do queixo
- **Altura da cabeça** = do queixo ao topo, com cabelo

## De onde saiu

- Imagens da AniList (23, abertas só na pasta temporária e apagadas). Mulheres: 5 personagens de Sword Art Online e uma de cada: Violet Evergarden, Attack on Titan, Jujutsu Kaisen, Spy×Family, Re:Zero, Fate e Fullmetal Alchemist. Homens: 4 de Sword Art Online e os das mesmas séries, mais Demon Slayer
- Guias de desenho: animeoutline.com, design.tutsplus.com e hackmd.io/@janemaria1991/animeheadstructure (um olho de distância entre os olhos; ombros)

## Comparação

**Estas tabelas são da versão 1** (etiqueta `rosto-v1`). A versão 2, com o VRoid de molde, está no [fim do arquivo](#versão-2-o-vroid-de-molde).

Os nossos números foram calculados de `medidas.py` por conta. Nossa largura F é a da malha inteira, com a têmpora; numa foto de frente o rosto parece um pouco mais estreito. A linha dos olhos, nas referências, conta o volume do cabelo; nas nossas, não: com ele, fica uns 0,03 mais baixa.

### Mulher

| Medida | Referências (média) | Nosso, antes (`cdb40ef`) | Nosso, agora |
|---|---|---|---|
| Linha dos olhos, na altura da cabeça | 0,47 | 0,40 | **0,45** |
| Do olho ao queixo, sobre F | 0,55 a 0,67 (0,61) | 0,67 | **0,64** |
| Altura do olho, sobre E | 0,29 a 0,44 (SAO: 0,38 a 0,44) | 0,30 | **0,34** |
| Distância entre os centros dos olhos, sobre F | 0,50 a 0,62 (0,54) | 0,51 | **0,48** |
| Largura do olho, sobre F | 0,22 a 0,25 | 0,31 | **0,30** (na foto parece menor: o canto curva para trás) |
| Nariz abaixo do olho, sobre E | 0,29 a 0,45 (0,36) | 0,34 | **0,32** |
| Boca abaixo do olho, sobre E | 0,61 a 0,75 (0,71) | 0,59 | **0,58** |
| Pescoço, sobre F | 0,45 a 0,56 | 0,41 | **0,47** |
| Altura do corpo | | 7,1 cabeças | **7,7** (1,61 m; cabeça de adulta) |

### Homem

| Medida | Referências (média) | Nosso, antes (`cdb40ef`) | Nosso, agora |
|---|---|---|---|
| Linha dos olhos, na altura da cabeça | 0,46 a 0,53 | 0,42 | **0,48** |
| Do olho ao queixo, sobre F | 0,62 a 0,75 | 0,74 | **0,74** |
| Altura do olho, sobre E | 0,11 a 0,18 no adulto; 0,35 no jovem de SAO | 0,15 | **0,22** |
| Distância entre os centros dos olhos, sobre F | 0,51 a 0,60 | 0,48 | **0,48** |
| Largura do olho, sobre F | 0,20 a 0,23 | 0,28 | **0,30** (idem) |
| Nariz abaixo do olho, sobre E | 0,32 a 0,55 | 0,38 | **0,35** |
| Boca abaixo do olho, sobre E | 0,60 a 0,75 | 0,63 | **0,60** |
| Pescoço, sobre F | 0,52 a 0,73 | 0,64 | **0,65** (e uns 2 cm mais curto) |
| Altura do corpo | | 7,5 cabeças | **8** (1,76 m) |

## O que mudou, e por quê

- **Testa menor:** topo da cabeça 1,8 cm mais baixo na mulher e 1,5 cm no homem, com os olhos mais altos
- **Olhos:** na mulher, 17% mais altos, com íris mais alta que larga e cílio mais grosso; no homem, 48% mais altos. O espaço entre os olhos da mulher diminuiu em relação ao rosto
- **Nariz e boca:** subiram junto com os olhos e cresceram; a boca da mulher ficou 20% mais larga
- **Pescoço e ombros:** o busto subiu 2,3 cm (mulher) e 2,6 cm (homem); o pescoço da mulher ficou mais largo e o homem ganhou ombros
- **Maxilar do homem:** afina do canto até o queixo, em vez de descer reto
- **Cabelo:** volume acima do crânio, mechas de larguras misturadas que afinam e viram para o lado, linha da testa irregular; o comprido termina em curva e não em linha reta

**Onde ficamos de propósito fora da média:** a boca um pouco mais alta que nas referências e o olho feminino menor que o de Sword Art Online, para a pessoa parecer adulta e o rosto ser nosso.

## Versão 2: o VRoid de molde

Em 25/12 o dono pediu o VRoid como molde. `ferramentas/blender/propria/medir_molde.py` abre os modelos **só para ler** e escreve só números: perfil, nuca, largura por altura e fundo do olho. Desses números saíram curvas de guia, passadas à mão para `medidas.py` e mudadas de propósito. Malha, UV, texturas e pesos continuam nossos. Lidos: os dois modelos de fábrica (`Female Model` e `Male Model`), um cabelo de cada, e mais quatro cabelos só vistos.

Em cm, com o queixo em z = 0 e y = 0 no meio da cabeça. Cada cabeça tem o próprio tamanho (topo sem cabelo: VRoid 24,0 e 25,4; nossa 20,9 e 21,9), então o que vale é a **diferença entre as linhas**, não o número solto.

| Perfil (y, para a frente) | VRoid, mulher | Versão 1 | **Versão 2** | VRoid, homem | Versão 1 | **Versão 2** |
|---|---|---|---|---|---|---|
| Testa, no ponto mais à frente | 10,5 | 9,2 | **8,9** | 10,5 | 9,4 | **9,1** |
| Raiz do nariz, entre os olhos | 9,7 | 8,8 | **8,2** | 10,1 | 9,1 | **8,5** |
| Quanto a raiz entra, da testa | 0,8 | 0,4 | **0,7** | 0,5 | 0,3 | **0,6** |
| Ponta do nariz | 11,7 | 9,8 | **9,9** | 11,8 | 10,2 | **10,3** |
| Quanto o nariz sai, da raiz | 2,0 | 1,0 | **1,7** | 1,8 | 1,1 | **1,8** |
| Lábios | 10,8 | 8,6 | **9,1** | 9,6 | 8,7 | **9,0** |
| Queixo | 9,3 | 8,2 | **8,1** | 8,6 | 8,7 | **8,6** |
| Quanto o queixo recua, dos lábios | 1,5 | 0,3 | **1,0** | 1,0 | 0,0 | **0,4** |
| Pescoço, frente (z = -2) | 3,5 | 2,3 | **2,8** | 3,7 | 3,0 | **3,4** |
| Pescoço, nuca (z = -2) | -3,4 | -4,9 | **-3,6** | -4,5 | -6,2 | **-4,8** |
| Fundo do pescoço, de lado | 6,9 | 7,2 | **6,4** | 8,2 | 9,2 | **8,2** |

**O que veio do molde:** a raiz do nariz marcada, o nariz que sai mais, a boca à frente do queixo, o maxilar que sobe inclinado até a orelha, o pescoço mais para a frente e a íris voltada um pouco para o lado da pele (antes ela sumia de perfil). O cabelo ganhou o volume do molde: 2 a 3 cm acima do couro no topo, nos lados e atrás.

**O que é nosso, de propósito:** crânio mais baixo e estreito, testa menos saltada, lábios menos à frente, rosto que afina mais, nariz do homem reto e com a ponta mais baixa, canto da boca que sobe no neutro, olhos do homem menores e com a sobrancelha inclinada.

**Prova:** no teste da A22.0, 23% dos pontos do rosto da mulher e 17% dos do homem ficam sobre o rosto do VRoid (a versão 1, feita sem molde, dava 17% e 14%). O limite para passar sem dúvida é 40%.

## Feições e tipos de olho (BP2.1)

Partem todos do rosto da versão 2, que não mudou nem um ponto (é a feição 101). Os números estão em `medidas.py`, `FEICOES` e `OLHOS`.

| Feição | O que a separa das outras |
|---|---|
| Mulher 101, Serena | a versão 2 |
| Mulher 102, Delicada | rosto fino, boca pequena e cheia, sobrancelha fina e arqueada |
| Mulher 103, Marcante | mandíbula e maçãs marcadas, boca larga, sobrancelha reta e mais grossa |
| Mulher 104, Redonda | rosto largo e curto, nariz pequeno e largo, sobrancelha curta |
| Mulher 105, Nobre | rosto comprido, dorso do nariz alto, sobrancelha alta |
| Mulher 106, Alegre (BP2.8) | maçãs cheias, queixo curto, nariz arrebitado, boca que sorri |
| Mulher 107, Severa (BP2.8) | queixo e mandíbula firmes, nariz reto e comprido, sobrancelha baixa que sobe para fora |
| Homem 102, Sereno | a versão 2 com lado do nariz, narinas, maçã, olheira e queixo desenhados |
| Homem 103, Bruto | mandíbula pesada, sobrancelha baixa e grossa, nariz largo, sulco ao lado da boca |
| Homem 104, Fino | rosto e nariz finos, sobrancelha fina, sombras leves |
| Homem 105, Bonachão | rosto largo e curto, nariz largo e arrebitado, boca que sorri |
| Homem 106, Nobre | rosto comprido, nariz grande e alto, maçã marcada |
| Homem 107, Jovial (BP2.8) | rosto leve, queixo curto, nariz arrebitado, sobrancelha alta, boca que sorri |
| Homem 108, Calejado (BP2.8) | maçãs e mandíbula fortes, nariz comprido de dorso alto, olheira e sulco marcados |

**O homem de frente** parecia vazio porque quase nada marcava o meio do rosto. As feições de 102 em diante têm sombra no lado do nariz, na órbita e embaixo da maçã, e traço nas narinas, no filtro, na olheira e no queixo. A sombra é macia: com borda dura, parecia sujeira.

**O olho de longe no 3/4** virava uma tira porque seguia a curva do rosto. Em todos os tipos de olho, o canto de fora vem 0,8 cm para a frente (`plano`) e a íris olha mais para a frente (`vira` 0,72; antes, 0,95). Mais que isso, o olho some de perfil.

**Limite dos três primeiros cabelos** (`cabelo_f101`, `cabelo_f102`, `cabelo_m101`): eles não seguem a largura do rosto. Com maçã acima de uns 0,5, a pele fura a mecha do lado. Os da BP2.2 em diante seguem.

## Cabelos (BP2.2)

Seis por sexo no sorteio, todos nossos, mecha por mecha (`penteados_novos.py`).

| Mulher | Homem |
|---|---|
| 103, curto na altura do queixo, com franja | 102, curto penteado: topo liso, sem os degraus do 101 |
| 104, comprido ondulado, até o meio das costas | 103, raspado: uma casca da grossura do fio |
| 105, médio com ondas, até o ombro | 104, curto bagunçado |
| 106, rabo de cavalo com franja | 105, médio repartido ao meio |
| 107, coque baixo | 106, comprido para trás, por trás da orelha |
| 108, trança no ombro | 107, preso na nuca, com rabo curto |

- **Seguem o rosto.** Cada ponto do cabelo anda o mesmo que a pele atrás dele nos traços `rosto_macas`, `rosto_fino` e `rosto_mandibula`, venham da receita ou da feição. No rosto mais largo possível (feição Marcante ou Bruto, com maçã em 1), nenhum cabelo novo entra mais de 1 mm na pele; os de antes entravam 4 mm.
- **Aceitam chapéu e capuz** pelo ajuste que já existe (`nucleo/ajuste_cabelo.gd`): o que sobraria para fora entra, e o resto do penteado não se mexe. Conferido com um chapéu e um capuz de prova, porque a base própria ainda não tem peça de cabeça.
- **Balançam** o 104, o 106 e o 108 da mulher, e o 106 e o 107 do homem.
- **Custo:** de 3.072 (raspado) a 7.742 triângulos.

### Mais seis (BP2.8)

Três por sexo, em `penteados_mais.py`, no sorteio do catálogo 18 em diante. Seguem o rosto e aceitam chapéu como os outros. De 3.826 (calvo) a 7.924 triângulos.

| Mulher | Homem |
|---|---|
| 109, duas tranças para a frente do ombro (balançam) | 108, cacheado curto |
| 110, curtinho repicado | 109, calvo com coroa: só dos lados e atrás. Nunca sai em jovem (`cabelos_fora_do_jovem`, no `.tres` da base) |
| 111, cacheado volumoso | 110, topete para trás |
