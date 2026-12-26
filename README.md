# Fábrica de Personagens

Plugin **privado** para **Godot 4.7** que gera NPCs adultos com uma **base própria** (rosto, corpo, cabelo e roupa feitos por script, sem arte de terceiros). As bases do VRoid Studio continuam só como boneco de teste.

Ele cria uma aba no editor onde dá para:

- trocar peças de **cabelo** e **roupa**;
- mudar **cores** (pele, cabelo, olhos e cada peça da roupa);
- ajustar **formas de corpo e rosto**;
- **sortear** um NPC inteiro a partir de uma **semente** (mesma semente = mesmo NPC);
- salvar cada NPC como uma **receita fixa** dentro do jogo e "assar" o modelo pronto.

Estilo desejado: mulheres mais femininas (vestidos, roupas mais sensuais sem ser vulgar), homens robustos e bonitos.

Jogos que vão usar: **Bosque Errante** e **Lumeria**. Em cada jogo, basta copiar a pasta
`addons/fabrica_personagens/` (e o importador VRM) para dentro do projeto.

Reserva: se o caminho VRoid travar, usar os pacotes **CC0 da Quaternius** (esqueleto de 65 ossos).

**Para pedir NPCs e levá-los a um jogo:** [docs/GUIA_DE_USO.md](docs/GUIA_DE_USO.md) (serve para qualquer IA que rode comandos).

O plano completo, com etapas e quem faz cada uma, está em [CAMINHO.md](CAMINHO.md).

## Licença e distribuição (importante)

- O VRoid Studio **permite uso comercial** dos modelos feitos nele.
- Porém, a pixiv **proíbe distribuir, sem licença da pixiv, um programa que gera modelos
  combinando peças do VRoid**.
- Por isso:
  - **este plugin é privado** e **não vai junto com o jogo** (nem no build, nem no código publicado);
  - o jogo leva **só as receitas e os modelos prontos** (já assados pelo plugin no editor);
  - o jogo **não monta personagens em tempo de execução** a partir de peças do VRoid;
  - os arquivos de arte do VRoid (`.vroid`, `.vrm`, peças, prévias) **não entram neste repositório**
    (ver `.gitignore`); eles ficam só no computador do Alan.
- Antes de exportar um jogo, conferir que de `addons/fabrica_personagens/` **só vai a pasta `execucao/`** (os NPCs
  prontos precisam dela); o resto do plugin fica **excluído** da exportação.

Todos os direitos reservados. Repositório privado, sem licença de uso para terceiros.
