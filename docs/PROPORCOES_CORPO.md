# Proporções do corpo (BP1.2)

Corpo próprio da mulher (1,61 m, 7,7 cabeças) e do homem (1,76 m, 8 cabeças), com o VRoid como **molde só em medidas**. `ferramentas/blender/propria/medir_corpo.py` abre os modelos só para ler e escreve números; os de `medidas_corpo.py` foram escolhidos à mão, olhando a tabela, e mudados de propósito. O gerador não abre nenhum arquivo do VRoid. Malha, UV, texturas e pesos são nossos. O rosto está em [PROPORCOES_ROSTO.md](PROPORCOES_ROSTO.md).

## Comparação com o molde

Em cm, a partir do chão. Molde: o corpo sem roupa nem cabelo de cada sexo, medido em números. Como as pessoas têm alturas diferentes, compare também a parte da altura, entre parênteses.

| Medida | VRoid, mulher | **Nossa** | VRoid, homem | **Nosso** |
|---|---|---|---|---|
| Altura total | 157,8 | **160,6** | 173,8 | **176,0** |
| Osso do pescoço | 129,8 (0,82) | **135,7 (0,84)** | 144,3 (0,83) | **148,6 (0,84)** |
| Osso do quadril | 89,3 (0,57) | **91,0 (0,56)** | 99,5 (0,57) | **99,0 (0,56)** |
| Onde as pernas se separam | 77,8 (0,49) | **76,8 (0,47)** | 87,8 (0,51) | **84,0 (0,48)** |
| Joelho | 50,1 (0,32) | **48,6 (0,30)** | 56,2 (0,32) | **52,6 (0,30)** |
| Tornozelo | 8,6 | **8,5** | 10,6 | **10,2** |
| De junta a junta dos ombros | 21,8 | **24,4** | 29,8 | **31,2** |
| Do ombro ao punho | 43,4 (0,28) | **46,0 (0,28)** | 47,0 (0,27) | **51,0 (0,29)** |
| Largura do tronco no peito | 23,6 | **23,4** | 30,8 | **31,0** |
| Largura da cintura | 17,8 | **18,6** | 22,6 | **24,2** |
| Largura do quadril | 26,6 | **28,2** | 30,8 | **30,2** |
| Cintura sobre quadril | 0,67 | **0,66** | 0,73 | **0,80** |
| Busto ou peito, à frente do eixo do corpo | 15,4 | **12,8** | 10,3 | **10,7** |
| Bumbum, atrás do eixo | 8,7 | **9,0** | 9,1 | **8,8** |

**O que veio do molde:** o tronco curto com a cintura alta, o S do perfil (peito para a frente, lombar para dentro, bumbum para trás), a panturrilha que sai para trás abaixo do joelho e o braço fino.

**O que é nosso, de propósito:** ombros mais abertos nos dois, pernas um pouco mais curtas em relação à altura (continuam mais longas que as de uma pessoa real), busto menor no neutro, quadril da mulher mais largo, tronco do homem mais reto na cintura, braços e mãos maiores, pernas que chegam para dentro até o tornozelo e pés mais compridos.

**Ajustes pedidos pelo dono (BP1.3):** o pescoço da mulher perdeu 1,4 cm (o rosto e a emenda não mudaram), as botas dos dois ficaram mais finas e com o bico mais curto, e o gibão do homem assenta no ombro. Antes e depois em `fotos_npcs/corpo_v2/bp1_3_correcoes.png`.

## Formas

Cada forma é uma conta no espaço (`formas_corpo.py`). A mesma conta anda a pele e a roupa. A coluna diz quanto anda o ponto que mais anda, com a forma no máximo.

| Forma (`id`) | Quem | De | Até | Anda no máximo |
|---|---|---|---|---|
| Busto (`corpo_busto`) | mulher | -1 | 1 | 3,8 cm para a frente |
| Peito (`corpo_peito`) | homem | -1 | 1 | 2,5 cm para a frente |
| Bumbum (`corpo_gluteo`), **nova** | os dois | -1 | 1 | 3,4 cm para trás e para cima |
| Quadril (`corpo_quadril`) | os dois | -1 | 1 | 2,8 a 3,1 cm de cada lado |
| Coxas (`corpo_coxas`) | os dois | -1 | 1 | 1,7 a 1,9 cm em volta |
| Panturrilhas (`corpo_panturrilhas`), **nova** | os dois | -1 | 1 | 2,3 a 2,6 cm para trás |
| Cintura (`corpo_cintura`), 1 = fina | os dois | -1 | 1 | 2,2 a 2,8 cm de cada lado |
| Barriga (`corpo_barriga`) | os dois | -0,3 | 1 | 5,6 cm para a frente |
| Ombros (`corpo_ombros`) | os dois | -1 | 1 | 1,8 a 2,1 cm de cada lado |
| Braços (`corpo_bracos`) | os dois | -1 | 1 | 1,0 a 1,5 cm em volta |
| Peso (`corpo_peso`) | os dois | -0,5 | 1 | 5,5 cm na frente, 4,4 a 5,0 dos lados |
| Músculos (`corpo_musculo`) | os dois | -0,4 | 1 | 2,4 a 3,6 cm nos ombros e costas |

**Altura** é escala da pessoa inteira, de 0,88 a 1,12 (mulher de 1,41 a 1,80 m; homem de 1,55 a 1,97 m). A emenda do pescoço, as mãos e os pés não mudam com as formas.

**Cuidado no sorteio:** cada forma no extremo é natural sozinha. Todas em 1 ao mesmo tempo, não: músculos em 1 pedem peito até uns 0,4, e peso em 1 pede barriga até uns 0,6. As 12 pessoas de `testes/foto_corpo.gd` (`PESSOAS`) são misturas que funcionam.

## Prova de que não é cópia

`medir_distancia.py` iguala cada parte do nosso corpo, em tamanho e lugar, à do VRoid do mesmo sexo, do jeito que **mais** as aproxima, e conta os pontos da nossa pele a menos de 0,5 mm da dele: a mesma ideia da conta do rosto, em que abaixo de 40% passa.

| Parte | Mulher | Homem | Para comparar: VRoid mulher sobre VRoid homem |
|---|---|---|---|
| Tronco | 4,4% | 3,9% | |
| Braços | 6,6% | 10,8% | |
| Mãos | 11,6% | 12,5% | 98,1% |
| Pernas | 4,3% | 5,0% | |
| Pés | 6,9% | 5,9% | 85,5% |
| **Média das partes** | **5,1%** | **5,6%** | |
| Corpo inteiro, numa vez só | 4,0% (em média a 9,1 mm) | 3,4% (em média a 8,2 mm) | |

A última coluna mostra que a conta pega uma malha aproveitada: as mãos dos dois modelos do VRoid são a mesma, e ela dá 98%. Malha, UV, esqueleto e pesos passam pela [conferência de origem](ORIGEM_ASSETS.md#a-conferência).
