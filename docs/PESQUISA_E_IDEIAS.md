# Pesquisa e ideias — Fábrica de Personagens

Pesquisa feita em 15/12/2026. Serve de base para o `GDD_PLUGIN.md` e para o `CAMINHO.md`.
Legenda de prioridade: **[E]** essencial · **[B]** bom ter · **[I]** inovação.
Esforço: ● fácil · ●● médio · ●●● difícil · ●●●● muito difícil.

---

## 1. O que já existe (concorrentes e inspirações)

| Ferramenta | Onde | O que tem de bom | O que falta (nossa chance) |
|---|---|---|---|
| **Configura** | Godot 4 (Godot Asset Store) | formas (blendshapes), deformar ossos, trocar malhas, salvar/carregar personagem | 1 acessório por categoria, sem shaders, sem exportar glTF, malhas simples |
| **Humanizer** | Godot 4.3, licença CC0 | criador de humanos completo dentro do Godot | parado em versão antiga do Godot |
| **Godot Character Creation Suite** / **Modular 3D Character System** | itch.io (Godot 4.7) | personagem modular pronto | sem semente, sem monstros, sem IA |
| **UMA** | Unity, código aberto | "DNA" de sliders, guarda-roupa por receitas, atlas automático | só Unity |
| **MetaHuman** | Unreal | rostos realistas, LOD automático | realista demais, preso ao fluxo da Epic |
| **MPFB / MakeHuman**, **CharMorph** | Blender | formas de corpo e rosto muito ricas | ficam no Blender, não no jogo |
| **Character Creator 4** | Reallusion (pago) | formas, roupas que se ajustam, rosto por foto | caro, fora do Godot |

**Conclusão:** no Godot não há nada que junte peças + cores + formas + **semente** + **monstros** + **modo conversa com IA** + **assar NPC leve**. Esse é o espaço do plugin.

## 2. Licença do VRoid (conferido na página oficial de regras do VRoid Studio)

- Modelos exportados do VRoid **podem ser usados e vendidos**, inclusive em jogos.
- **Proibido** criar um programa que gera ou monta modelos, avatares ou itens (com dados do VRoid) **sem licença separada da pixiv**, que pode recusar.
- **Exceção:** se o programa é **só para uso próprio**, não precisa de licença.
- O conteúdo padrão do VRoid (inclusive o corpo base) **não é CC0**.

**O que isso quer dizer para nós:**
1. Uso interno (Bosque Errante, Lumeria): **liberado**, desde que o plugin fique privado e o jogo leve só NPCs assados.
2. Para **vender**, o núcleo do plugin tem que ser **neutro de base** (aceita qualquer humanoide glTF/VRM com esqueleto padrão) e ir **sem nenhuma peça do VRoid**. A demo vai com bases **CC0** (Quaternius, assets CC0 do MakeHuman) e não pode ser anunciada como "gerador de VRoid".
3. Se um dia quiser vender "com suporte oficial a VRoid", pedir licença à pixiv.

## 3. Onde vender

| Loja | Situação (dez/2026) | Taxa |
|---|---|---|
| **Godot Asset Store** (nova, da Godot Foundation) | ainda **sem venda paga**; comprar/vender está no roteiro deles, sem data | — |
| Godot Asset Library (antiga) | só gratuitos | — |
| **Fab** (Epic) | aceita Godot desde o fim de 2025 | 88% para o vendedor; exige selo "feito com IA" se houver IA |
| **itch.io** | aceita ferramentas e assets pagos | o vendedor escolhe a parte do itch (padrão 10%) |

**Recomendação:** lançar primeiro no **itch.io** (mais simples) e no **Fab**; entrar na Godot Asset Store quando abrir venda. Animações do **Mixamo** podem ser usadas em jogos, mas **não podem ser redistribuídas** como arquivo: a versão vendável usa só animações CC0 ou próprias.

## 4. IA ao vivo (modo conversa)

| Caminho | Custo | Nota |
|---|---|---|
| **Claude Code no VS Code edita a receita** (arquivo de texto) e o plugin recarrega na hora | usa o plano Pro, sem custo extra | o mais barato e já possível; ●● |
| **Servidor MCP do Godot** (existem vários, ex.: godot-ai, Godot-MCP) — o Claude Code mexe direto no editor aberto | plano Pro | precisa instalar um addon e um servidor no PC (pedir o OK do Alan); ●●● |
| **Chat dentro do plugin** com API do Claude | chave de API **paga à parte** do plano Pro | bom para a versão vendável (o comprador põe a própria chave); ●●●● |
| **Voz** | grátis | digitação por voz do Windows (Win+H) já funciona em qualquer caixa de texto; ● |

**Limite real:** a IA só consegue mexer no que o plugin expõe. "Rosto mais fino" precisa de formas de rosto (F2.3); "detalhe na roupa" precisa de decalques e camadas de textura. Peça 3D **nova** exige gerador texto→3D.

**Texto→3D:** TRELLIS (Microsoft) e Hunyuan3D (Tencent) são abertos e permitem uso comercial, mas a licença do Hunyuan exclui UE, Reino Unido e Coreia do Sul, e ambos pedem placa de vídeo muito maior que a RTX 2060 (6 GB). Serviços pagos (Meshy, Tripo) saem sem esqueleto e pesados. **Bom para acessórios de monstro** (chifre, espinho, arma), ruim para personagem inteiro.

## 5. Animação por comando de texto (fica para depois da criação de personagens)

| Caminho | Custo | Qualidade | Nota |
|---|---|---|---|
| **Biblioteca + mistura** (clipes CC0/Mixamo, `AnimationTree`, camadas) | grátis | boa | ● a ●● |
| **Claude escreve poses e quadros-chave** no esqueleto humanoide padrão do Godot | plano Pro | boa para gestos curtos e poses ("pulando num pé só batendo palma" sai simples, meio robótico) | ●●● |
| **IK procedural** (pé no chão, olhar, mão no alvo) | grátis | ótima para ajustes | ●●● |
| **HY-Motion 1.0** (Tencent, aberto, dez/2025) | grátis, mas pede **24 a 26 GB de vídeo** | a melhor aberta; esqueleto SMPL-H, precisa retarget | não roda na RTX 2060; só em nuvem alugada |
| **Serviços pagos**: SayMotion (DeepMotion), Uthana, Rokoko Create (5 exportações grátis/mês), Cinevva | assinatura | boa | exportam FBX/BVH/GLB → retarget no Godot |

O Godot já tem **retarget por `SkeletonProfileHumanoid`**, e os VRM já usam esqueleto humanoide, então qualquer clipe humano entra no personagem.

---

## 6. Lista de funções (agrupadas)

### 6.1 Sistema de base
- [E] ● Perfil de base: mapa de ossos humanoide, lista de encaixes (slots) por base
- [E] ● Importar VRM 1.0 e glTF/GLB
- [E] ●● Núcleo neutro de base (VRoid, Quaternius, MakeHuman, próprio)
- [B] ●● Trocar de base numa receita sem perder cores e escolhas
- [B] ●● **Conjuntos de estilo**: anime (VRoid, MToon) ou realista (MakeHuman / MPFB 2, PBR; saída CC0 com os assets padrão), escolhido por projeto; peças não se misturam

### 6.2 Personagens
- [E] ● Trocar cabelo e roupa; cores com paletas (pele, cabelo, olhos, roupa)
- [E] ● Semente: mesma semente = mesmo NPC
- [E] ● Travas: trava o cabelo e sorteia o resto
- [E] ●● Sliders de corpo e rosto (precisa das formas da F2)
- [E] ●●● Roupa acompanha o corpo; esconder pele sob a roupa
- [B] ● Histórico, desfazer, favoritos
- [B] ● Perfis (camponês, nobre, guarda, herói por classe) com regras de sorteio
- [B] ●● Idade e peso por slider; maquiagem, barba, sardas
- [B] ●● Decalques: tatuagem, cicatriz, bordado, sujeira e desgaste
- [B] ●● Expressões faciais prontas
- [I] ● **Código DNA**: o NPC inteiro num texto curto para copiar e colar
- [I] ●● **Variações vizinhas**: 8 NPCs parecidos com o atual; escolhe e repete (evolução por gosto)
- [I] ●● **Famílias**: cruza duas receitas e gera filhos e parentes parecidos
- [I] ●● **Região**: cada vila tem paleta de pele, cabelo e roupa própria
- [I] ●● **Ficha do NPC**: nome, profissão, frase; roupa coerente com profissão e clima
- [I] ●● **Guarda de bom gosto**: cores harmônicas e regra contra combinações feias

### 6.3 Monstros
- [E] ●● Bases de monstro (CC0 ou próprias) com encaixes em ossos: chifres, caudas, asas, espinhos, armas
- [E] ● Tamanho e proporção por osso; cores e padrões
- [B] ●● Padrões procedurais na pele (listras, manchas, escamas)
- [I] ●● **Escala de ameaça**: o mesmo monstro vira normal, elite e chefe (maior, mais chifres, cor mais forte)
- [I] ●●● **Mutação por semente**: misturar partes de espécies
- [I] ●●●● Acessório novo por texto→3D

### 6.4 Modo conversa e IA
- [E] ●● v1: Claude Code edita a receita, o plugin recarrega ao vivo
- [B] ● Voz pelo Windows (Win+H)
- [B] ●●● v2: servidor MCP do Godot
- [I] ●●●● v3: chat no plugin com chave de API própria (versão vendável)

### 6.5 Editor e fluxo
- [E] ● Prévia 3D com giro e luz
- [E] ● Estúdio de fotos: folha de contato e retrato para diálogos
- [B] ● Lote: gerar 50 NPCs e filtrar
- [B] ● Comparar A e B lado a lado

### 6.6 Desempenho e assar
- [E] ●●● Assar NPC em cena que roda sem o plugin
- [E] ●●●● Uma malha e poucos materiais por NPC; atlas
- [B] ●●● LOD automático
- [I] ●● **Selo de orçamento**: verde, amarelo ou vermelho por triângulos, materiais e ossos
- [I] ●●●● **Multidão barata**: mesma malha, só cores mudam por instância

### 6.7 Animação (depois)
- [E] ● Biblioteca e prévia (parado, andar, correr)
- [B] ●● Mistura e camadas (andar + acenar)
- [I] ●●● Gesto por texto escrito pelo Claude
- [I] ●●●● Texto→animação por IA externa + retarget automático

### 6.8 Exportar e vender
- [E] ● Exportar receita e cena assada
- [B] ●● Exportar GLB
- [E] ●● Pacote vendável sem VRoid, demo CC0, documentação em PT e EN, licença do comprador

---

## 7. As 10 inovações principais

1. **Modo conversa** sem custo extra (Claude Code + recarga ao vivo).
2. **Código DNA** do NPC para copiar e colar.
3. **Variações vizinhas** (evolução por gosto).
4. **Famílias** e **regiões** com aparência coerente.
5. **Ficha do NPC** com profissão, nome e roupa coerente.
6. **Escala de ameaça** dos monstros (normal, elite, chefe).
7. **Mutação** de monstros por semente.
8. **Selo de orçamento** de desempenho.
9. **Multidão barata** só com cores por instância.
10. **Gesto por texto** escrito pelo Claude (fase de animação).

## Fontes
- [Regras do VRoid Studio](https://vroid.com/en/studio/guidelines)
- [Configura (fórum Godot)](https://forum.godotengine.org/t/plugin-release-configura-a-character-creator-creation-tool/141683) · [Humanizer](https://www.godotengine.org/asset-library/asset/3699)
- [Godot Asset Store (anúncio)](https://godotengine.org/article/introducing-the-godot-asset-store/) · [Fab, um ano de vendas](https://www.strayspark.studio/blog/fab-marketplace-12-month-retrospective-seller-2026)
- [HY-Motion 1.0](https://github.com/Tencent-Hunyuan/HY-Motion-1.0) · [Rokoko Create](https://www.cgchannel.com/2026/04/rokoko-create-generates-full-body-animations-for-free/) · [Guia de geradores de animação 2026](https://app.cinevva.com/guides/ai-animation-generators-3d)
- [Retarget de esqueletos no Godot 4.7](https://docs.godotengine.org/en/4.7/tutorials/assets_pipeline/retargeting_3d_skeletons.html) · [godot-ai (MCP)](https://github.com/hi-godot/godot-ai)
