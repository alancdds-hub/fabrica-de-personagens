# Proporções do rosto e do cabelo (BP1.1)

Medidas tiradas **a olho**, com régua sobre imagens de divulgação de animes conhecidos, só para achar a **média do traço**. Nenhuma imagem foi guardada, usada como molde ou como textura, e nenhum personagem foi copiado. Todos os números são proporções, com erro de uns 10%.

- **F** = largura do rosto na linha dos olhos
- **E** = distância da linha dos olhos até a ponta do queixo
- **Altura da cabeça** = do queixo ao topo, com cabelo

## De onde saiu

- Imagens da AniList (23, abertas só na pasta temporária e apagadas). Mulheres: 5 personagens de Sword Art Online e uma de cada: Violet Evergarden, Attack on Titan, Jujutsu Kaisen, Spy×Family, Re:Zero, Fate e Fullmetal Alchemist. Homens: 4 de Sword Art Online e os das mesmas séries, mais Demon Slayer
- Guias de desenho: animeoutline.com, design.tutsplus.com e hackmd.io/@janemaria1991/animeheadstructure (um olho de distância entre os olhos; ombros)

## Comparação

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
| Altura do corpo | | 7,1 cabeças | **7,7** (1,62 m; cabeça de adulta) |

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
