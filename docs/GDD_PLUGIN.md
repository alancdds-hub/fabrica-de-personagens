# GDD — Fábrica de Personagens (plugin do Godot 4.7.2)

Documento de design do plugin. A pesquisa e a lista completa de ideias estão em `PESQUISA_E_IDEIAS.md`; a ordem de construção está no `CAMINHO.md`.

## Índice
1. Visão geral
2. Objetivos e limites
3. Regras de licença
4. Arquitetura e conjuntos de estilo
5. A receita (formato do NPC)
6. Interface (abas)
7. Criação de personagens
8. Modo conversa (IA)
9. Assar e desempenho
10. Ligar aos jogos
11. Monstros
12. Fábrica de animação
13. Fábrica de skills
14. Versão vendável
15. Ordem de construção
16. Riscos e perguntas abertas

---

## 1. Visão geral
Aba do editor do Godot que cria NPCs e monstros 3D a partir de bases e peças, com cores, formas, sorteio por semente e edição por conversa com IA. Cada criação vira uma **receita** e um **modelo assado** que o jogo usa sem o plugin. Primeiros jogos: **Bosque Errante** e **Lumeria**.

## 2. Objetivos e limites
**Objetivos:** gerar NPCs bonitos e variados rápido; mulheres femininas (vestidos, sensual sem ser vulgar), homens robustos e bonitos; NPC leve no jogo; plugin completo o bastante para vender depois.
**Limites:** o jogo não monta personagens em tempo de execução; o plugin não vai no build; nada do VRoid em NPC nenhum, de uso próprio ou vendido (decisão de 25/12). Quem usa o montador é o Claude, dentro do Godot; o jogo recebe os NPCs prontos.
**Versão do Godot:** 4.7.2; só passa para o 4.8 depois que o teste de troca do Bosque Errante passar.

## 3. Regras de licença
- **Base própria (decisão de 25/12):** corpos, rostos, olhos, cabelos e roupas são nossos. O VRoid é só referência visual: nada de malha, UV, textura ou peso copiado ou levemente alterado. Detalhes no `CAMINHO.md`.
- Versão vendável: núcleo neutro de base, demo com bases CC0, sem peças do VRoid, sem clipes do Mixamo.
- Modelos, skills e animações: anotar origem e licença de cada pacote em `docs/ORIGEM_ASSETS.md`; a versão vendável só usa o que for nosso ou CC0.
- Detalhes: `PESQUISA_E_IDEIAS.md`, seção 2.

## 4. Arquitetura e conjuntos de estilo
| Peça | Papel |
|---|---|
| **PerfilDeBase** (`Resource`) | esqueleto humanoide, lista de encaixes (cabelo, cima, baixo, pés, acessórios), formas disponíveis, fonte (`vroid`, `quaternius`, `makehuman`, `propria`) |
| **Catálogo** | lê as pastas de peças de cada base e monta as listas |
| **Gerador** | aplica receita na base: peças, cores, formas; sorteio por semente |
| **Assador** | salva cena pronta (malha juntada, poucos materiais) + receita |
| **Painel** (`EditorPlugin`) | abas, prévia 3D, fotos |
| **Observador de receita** | recarrega a prévia quando o arquivo da receita muda (modo conversa) |

Tudo em GDScript tipado, em `addons/fabrica_personagens/`.

**Conjuntos de estilo:** por agora os dois jogos (Bosque Errante e Lumeria) são em **anime** e usam **os mesmos assets**, monstros incluídos. Os outros estilos vêm por último.
| Conjunto | Fonte | Visual | Material |
|---|---|---|---|
| **Anime** | base própria (VRoid só como referência visual) | estilo anime | MToon |
| **Realista** | MakeHuman / MPFB 2 (Blender) | mais realista | PBR |
| Outros | Ultra HD, voxel, low poly e cartoon (modelos fornecidos pelo Alan); Quaternius, bases próprias | livre | livre |

Cada conjunto tem bases e peças próprias, e peças **não se misturam** entre conjuntos (esqueleto e malhas diferentes). O que é comum a todos: mapa de ossos humanoide, receita, semente, cores, paletas e animações (retarget). O realista e os demais estilos entram no fim (CAMINHO, andar 11), com origem e licença de cada modelo anotadas.

## 5. A receita
Arquivo de texto legível (`.tres` ou JSON), um por NPC:
`versao`, `tipo` (personagem/monstro), `fonte`, `base`, `semente`, `sexo`, `perfil`, `classe`, `regiao`, `pecas{encaixe: id}`, `cores{alvo: cor}`, `formas{nome: valor}`, `decalques[]`, `travas[]`, `ficha{nome, profissao, frase}`, `animacoes[]` (depois).
**Código DNA:** a receita compactada num texto curto para copiar e colar.

## 6. Interface (abas)
1. **Personagens** — peças, cores, formas, semente, travas.
2. **Lote** — gerar muitos, filtrar, variações vizinhas. **Família** — cruzar dois NPCs e gerar filhos que herdam a aparência.
3. **Fotos** — folha de contato, retratos.
4. **Conversa** — instruções do modo conversa e histórico de pedidos.
5. **Monstros** — (bloco B).
6. **Animação** — (bloco C).
7. **Skills** — (bloco S).
8. **Configurações** — pastas, perfis, paletas, orçamento de desempenho.

## 7. Criação de personagens
Do mais simples ao mais difícil:
1. Trocar cabelo e roupa por encaixe.
2. Cores com paletas MToon (pele, cabelo, olhos, roupa) e **guarda de bom gosto**.
3. Semente e travas; perfis (camponês, artesão, nobre, guarda, herói por classe).
4. Histórico, desfazer, favoritos, código DNA, comparar A e B.
5. Variações vizinhas e lote.
6. Ficha do NPC (nome, profissão, frase) e região da vila (paletas próprias).
7. Famílias: cruzar duas receitas.
8. Sliders de corpo e rosto; idade e peso (precisa das formas da F2).
9. Decalques e camadas: tatuagem, cicatriz, bordado, sujeira; maquiagem, barba, sardas.
10. Expressões e poses para retrato.
11. Roupa acompanha o corpo; pele escondida sob a roupa.

## 8. Modo conversa (IA)
- **v1 (primeiro):** o Alan fala com o Claude Code no VS Code ("cabelo mais curto, rosto mais fino, bordado dourado no vestido"); o Claude muda a receita; o plugin recarrega a prévia na hora. Um **dicionário de comandos** (`docs/COMANDOS_RECEITA.md`) explica ao Claude o que cada campo faz. Voz: Win+H do Windows.
- **v2:** servidor MCP do Godot, o Claude mexe no editor aberto (instalar só com o OK do Alan).
- **v3 (vendável):** chat dentro do plugin com chave de API do próprio usuário.
- A IA só muda o que o plugin oferece; peça nova exige texto→3D (seção 11).

## 9. Assar e desempenho
- Assar: cena `.scn` que roda sem o plugin + receita.
- Juntar malhas, atlas de textura, poucos materiais.
- **Selo de orçamento** (verde, amarelo, vermelho) por triângulos, materiais e ossos.
- LOD automático; multidão barata (mesma malha, cores por instância).
- **Níveis gráficos:** o original fica guardado na maior qualidade, e dele saem automaticamente os níveis máximo, alto, médio e baixo (texturas, malha e LOD, contorno, ossos de mola, sombra), para NPC e monstro e para materiais além do MToon. Máximo pensado para 4K em placa forte; o baixo é medido numa GTX 660.

## 10. Ligar aos jogos
Vilas com listas de NPCs assados; criação do grupo com heróis já assados; save guarda só o id da receita e o estado. (Etapas A24 a A27 do CAMINHO.)
- Os dois jogos são em anime e usam os mesmos assets, monstros incluídos; o que muda em como cada um joga se vê depois.
- Antes dos jogos: NPC e monstro provados num projeto vazio, níveis gráficos prontos e a biblioteca de animações.
- Ordem: primeiro o Bosque Errante, depois a Lumeria.

## 11. Monstros
- Bases CC0 ou próprias com encaixes em ossos: chifres, caudas, asas, espinhos, armas.
- Tamanho e proporção por osso; cores e padrões procedurais.
- **Escala de ameaça**: normal, elite, chefe.
- **Mutação** por semente misturando partes de espécies.
- Acessório novo por texto→3D (serviço externo), limpo e encaixado.

## 12. Fábrica de animação (depois da criação de personagens)
Fica dentro deste plugin. O Alan descreve com as palavras dele uma pose ou uma sequência de poses, ela acontece no personagem, e ele corrige falando ("levanta mais o braço"). A biblioteca de animações (item 1) vem antes de ligar aos jogos; o resto, depois deles. Na ordem de construção:
1. Biblioteca de animações prontas e prévia (parado, andar, correr), retarget pelo esqueleto humanoide.
2. Mistura e camadas (andar + acenar).
3. **Ajuste automático de mãos e pés** (IK): pé no chão, mão no alvo, olhar. Vem antes do gesto por texto, para as poses não saírem com o pé boiando ou a mão atravessando o corpo.
4. **Gesto por texto**: o Claude escreve poses e quadros-chave ("pulando num pé só batendo palma"). Começa com um **teste de 10 poses** para o Alan ver a qualidade antes de seguir.
5. Luta, dança e corrida **partem de animações prontas**, alteradas por texto (não são escritas do zero).
6. Texto→animação por IA externa (SayMotion, Uthana, Rokoko…) com importação e retarget automático.

## 13. Fábrica de skills
Depois da animação (se ela der certo) e antes da versão vendável.
- **Blocos próprios:** projétil, área, escudo, rastro, impacto, som.
- **Receita curta por skill:** quais blocos, cor, tamanho, tempo e dano. Variações por semente.
- **Objetivo:** criar skill nova gastando poucos tokens (o Claude escreve a receita, não o código).
- **Exemplos:** assets fornecidos pelo Alan; as skills do Survivor e do Bosque Errante entram primeiro.
- **Licença:** anotar origem e licença de cada pacote; a versão vendável só usa blocos nossos ou CC0.
- **No jogo:** ao contrário do plugin de personagens, os blocos rodam durante o jogo, então ficam numa pasta que vai no build.

## 14. Versão vendável
Pacote sem VRoid e sem Mixamo; demo com bases e animações CC0; documentação em PT e EN; licença do comprador com aviso sobre VRoid; lojas: itch.io e Fab primeiro, Godot Asset Store quando abrir venda; selo "feito com IA" onde a loja pedir.

## 15. Ordem de construção
Um andar de cada vez, sem pular. Detalhes e estado no `CAMINHO.md`.
1. Aba que cria o NPC.
2. Conversa, lote, ficha e famílias.
3. Roupas que faltam, formas e sliders.
4. Decalques e encaixe de roupa.
5. NPC pronto para jogo, provado num projeto vazio.
6. Níveis gráficos.
7. Monstros, com a mesma prova.
8. Biblioteca de animações.
9. Jogos: Bosque Errante, depois Lumeria.
10. Resto da animação, skills (se a animação der certo) e IA avançada.
11. Outros estilos: realista, Ultra HD, voxel, low poly e cartoon.
12. Versão vendável.

## 16. Riscos e perguntas abertas
- Importador VRM no Godot 4.7 ainda não testado (F3.0).
- Formas de corpo e rosto dependem do trabalho no Blender (F2).
- Placa de vídeo de 6 GB não roda IA de animação ou 3D local; serviços pagos precisam do OK do Alan.
- Godot Asset Store sem venda paga por enquanto.
