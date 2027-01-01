# Guia de uso da Fábrica de Personagens

Para quem vai pedir NPCs e pô-los nos jogos: o dono ou qualquer IA que rode comandos neste PC (Claude, Sonnet, Antigravity...). Não precisa conhecer o projeto. Os comandos são para o **PowerShell**.

## 0. Antes de começar

Todo terminal novo (e, em muitas IAs, todo comando) precisa destas duas linhas:

```powershell
Set-Location D:\fabrica-de-personagens
$godot = "D:\Desenvolvedor\Executavel do godot\Godot_v4.7.2-stable_win64_console.exe"
```

Use o `_console.exe`: o outro não mostra o texto. No Git Bash: `cd /d/fabrica-de-personagens` e `"/d/Desenvolvedor/Executavel do godot/Godot_v4.7.2-stable_win64_console.exe"` no lugar de `& $godot`.

**Regras**

- **Não copie nada para os jogos** (`D:\Bosque Errante`, a Lumeria) sem o ok do dono.
- Não feche Godot nem Blender que você não abriu.
- Só adultos por descrição. Nada de nudez. **Criança só no pedido simples** (`"3 crianças"`, `"2 meninas"`, `"3 crianças e 2 guardas"`): criança com descrição, ofício ou arma faz o pedido inteiro ser recusado.
- A arte das peças está só neste PC (pasta `personagens/`, fora do git). Num clone em outro lugar os comandos não funcionam.

## 1. Pedir NPCs

Todo pedido é o mesmo comando; muda o que vai depois do `--`:

```powershell
& $godot --headless --path . --script ferramentas/godot/pedir.gd -- "uma mulher alta e forte, de cabelo ruivo comprido" --so-mostrar
```

| Quero | Depois do `--` |
|---|---|
| Ver o que sairia, sem gravar | `"6 camponeses e 2 guardas" --so-mostrar` |
| **Lote** por tipo | `"6 camponeses e 2 guardas" --cidade=vila_do_moinho` |
| **Por descrição** | `"um homem velho, baixo e gordo, de cabelo grisalho e camisa verde" --cidade=vila_do_moinho` |
| Vários descritos de uma vez, sem erro de leitura | `"--json=C:\caminho\pedido.json"` |
| Já mandar para uma pasta de jogo | acrescente `"--pacote=D:\teste_npc"` |
| Repetir um pedido | o mesmo texto, `--semente=N` (aparece no resultado) e a cidade como estava antes |
| Saber o que se pode pedir | `--listar`, `--listar=perfis`, `pecas`, `cores`, `palavras`, `itens`, `trajes`, `cidades` |
| Todas as opções | `--ajuda` |

**Jeito certo:** rode primeiro com `--so-mostrar`, leia as linhas `NÃO ENTENDI` e `AVISOS`, conte à pessoa o que não dá, e só então rode de verdade, repetindo a `--semente` que apareceu.

- **`--cidade=nome`** guarda quem já mora lá e evita gente parecida. Sempre use. Rodar de novo **soma** moradores, não troca.
- Pedido sem `--so-mostrar` grava as receitas e **assa** (faz o NPC pronto para o jogo): de 3 a 10 s por NPC. Para dezenas, aumente o tempo limite do comando.
- Sem `--headless`, uma janela abre por alguns segundos e saem também os **retratos**. Com `--headless`, não.
- Código de saída (`$LASTEXITCODE`): `0` tudo certo; `1` algum NPC não saiu ou não assou; `2` pedido errado ou recusado (nada foi gravado).

**Pedido em JSON** (grave em UTF-8):

```json
{
  "cidade": "vila_do_moinho",
  "npcs": [
    { "quantidade": 2, "perfil": "guarda" },
    { "sexo": "f", "idade": 35, "altura": "alta", "peso": "gorda", "busto": "grande", "pernas": "grossas",
      "cabelo": { "estilo": "comprido", "cor": "ruivo" }, "cores": { "olhos": "verde", "pele": "clara" },
      "roupa": { "tipo": "saia", "cor": "azul" }, "itens": ["cajado"], "personalidade": ["vaidosa"], "trajes": ["festa"],
      "nome": "Dalva", "profissao": "parteira", "frase": "Respira fundo." }
  ]
}
```

Todos os campos: [PEDIDOS](PEDIDOS.md).

### O que cada tipo veste

Escreva o tipo no pedido (`"2 guardas e 1 chama líder"`). A roupa, as cores e os itens saem do perfil, sorteados.

| Tipo | Roupa |
|---|---|
| sem tipo (morador) | roupa de vila, colete, avental ou casaco; mulher também saia longa e vestido; às vezes faixa |
| `camponês` | roupa de vila ou colete; mulher também vestido; às vezes chapéu de palha ou faixa |
| `artesão`, `taverneiro`, `ferreiro` | avental ou colete; artesão e taverneiro também roupa de vila com faixa; taverneira também vestido |
| `alquimista` | avental, casaco, túnica longa (homem) ou vestido (mulher) |
| `nobre`, `joalheiro`, `agiota` | casaco; joalheiro e agiota também colete; nobre e joalheira também vestido |
| `guarda` | sempre de elmo: couraça, ou colete com ombreiras |
| `herói guerreiro` | couraça (às vezes com elmo) ou colete com ombreiras |
| `capanga` | colete (às vezes com ombreiras) ou roupa de vila, de bota |
| `herói arqueiro` | traje de arqueiro, às vezes com capuz |
| `herói assassino`, `ladrão` | traje de arqueiro ou colete; o assassino sempre de capuz, o ladrão na maioria das vezes, e também usa roupa de vila |
| `herói mago`, `herói invocador` | túnica longa (homem), casaco ou vestido (mulher); o mago muitas vezes de chapéu de mago; o invocador também de hábito |
| `herói sacerdote`, `herói druida`, `herói necromante` | hábito; sacerdote e druida também colete; a druida também vestido; necromante sempre de capuz, e o homem também de túnica longa |
| `herói monge` | colete ou roupa de vila com faixa, sempre de chapéu de palha |
| `chama fiel`, `maré fiel` | colete, roupa de vila com faixa ou hábito com capuz claro; mulher também vestido |
| `chama líder`, `maré líder` | hábito (às vezes com ombreiras) ou casaco |

Escreva o tipo **antes** de "líder" ou "fiel": `chama líder` funciona; "líder da chama" não é entendido e sai um de qualquer das duas classes. Com `herói`, `chama` ou `maré` sem a classe, saem as classes em rodízio.

## 2. Onde eles saem

| O quê | Onde (dentro de `D:\fabrica-de-personagens`) |
|---|---|
| Receita de cada NPC (texto, é o que se muda) | `receitas\<nome>.npc.json` (nome repetido vira `<nome>_2`) |
| Quem mora na cidade | `cidades\<cidade>.cidade.json` |
| NPC pronto | `npcs\<nome>_npc_<id>\` (a cena `.scn`, a ficha, `retratos\`, `trajes\`) |
| Lista de todos os prontos | `npcs\estoque.json` |
| Pacote para o jogo | a pasta do `--pacote` |

Não faça commit de `receitas\` e `cidades\` sem o dono pedir. Não há comando para apagar um NPC: se o dono pedir, apague a receita e a pasta dele em `npcs\`.

## 3. Ver e mudar um NPC

**Ver.** Os retratos estão em `npcs\<pasta>\retratos\`. Para o corpo inteiro (troque o nome do arquivo; a pasta das fotos tem de ser um caminho completo):

```powershell
& $godot --path . --script ferramentas/godot/provar_no_jogo.gd -- aba res://receitas/dalva.npc.json D:/fotos_npc
```

Saem `aba_corpo.png` e `aba_busto.png`. O dono também pode ver e mexer com o mouse:

```powershell
& "D:\Desenvolvedor\Executavel do godot\Godot_v4.7.2-stable_win64.exe" --editor --path D:\fabrica-de-personagens
```

No alto do editor, **Personagens**; botões **Abrir...**, **Salvar...** e **Assar**. Abrir o editor reescreve o `project.godot` e cria arquivos `.uid`: não faça commit deles.

**Roupa atravessando.** Ao assar, a fábrica confere cada NPC parado, andando, sentado e de braços para cima. Se avisar, veja a foto em `fotos_npcs/conferencia/` (o anel marca o lugar): se incomodar, troque uma das duas peças e asse de novo. O NPC sai mesmo com aviso. Para conferir os que já estão assados, sem mexer neles:

```powershell
& $godot --path . --script ferramentas/godot/conferir.gd -- npcs
```

**Mudar.** Edite a receita (só o pedido; o resto fica igual) e asse de novo:

```powershell
& $godot --path . --script ferramentas/godot/assar.gd -- receitas/dalva.npc.json
```

Com o mesmo `id`, o NPC continua na mesma pasta. Para atualizar o jogo, acrescente `"--pacote=pasta"`.

| Pedido | Campo da receita |
|---|---|
| Cor do cabelo | `cores.cabelo` **e** `cores.sobrancelha`, `#rrggbb` |
| Pele, olhos | `cores.pele`, `cores.olhos` |
| Cor da roupa | `cores.roupa` (gibão, saia da vila, vestido, casaco, camisa do avental), `cores.blusa` (blusa, gola, punhos), `cores.calca` (calça, saia longa, faixa), `cores.couro` (corpete, cinto, bota, sapato) |
| Outra roupa | `pecas.cima`, `baixo`, `vestido`, `calcado`, `maos` (luvas), `faixa`, `cabeca`, `ombros` (ids em `--listar=pecas`). `vestido` toma o lugar de `cima` e `baixo`. Saia longa (`baixo_f56`) só com `cima_f52`, `f53` ou `f56`; faixa só com a roupa de vila ou o vestido de vila: os outros pares se atravessam já parados, e isso a conferência não garante ver |
| Outro cabelo | `pecas.cabelo` (ids em `--listar=pecas`, bases `propria_*`) |
| Feição e tipo de olho | `pecas.rosto` (`rosto_f101` a `107`, `rosto_m101` a `108`) e `pecas.olhos` (`olhos_f101` a `104`, `olhos_m101` a `104`) |
| Corpo, rosto, altura | `formas` (ids e limites em `--listar=formas`), `altura` (0.88 a 1.12) |
| Idade | `idade`: `"jovem"`, `"velho"`; sem o campo, adulto |
| Nome, ofício, frase | `ficha.nome`, `ficha.profissao`, `ficha.frase` |
| Cara e postura | `expressao`, `pose` |

**Receita antiga** (com `"base": "vroid_..."`): o NPC não sai para o jogo enquanto não passar para a base própria. O primeiro comando só mostra o que mudaria; o segundo grava, e a receita de antes fica em `receitas/_antigas/`. Depois confira e asse de novo.

```powershell
& $godot --headless --path . --script ferramentas/godot/converter.gd -- receitas
& $godot --headless --path . --script ferramentas/godot/converter.gd -- receitas --gravar
```

**Nunca mude `id` nem `catalogo`.** Grave em UTF-8 (no PowerShell 5.1, `Get-Content -Encoding utf8` e `Set-Content -Encoding utf8`, senão os acentos estragam). **Variação:** copie a receita com outro nome, **apague a linha `"id"`**, mude 2 ou 3 coisas e asse: ela ganha id próprio. O resto dos pedidos: [COMANDOS_RECEITA](COMANDOS_RECEITA.md).

## 4. No jogo, sem o plugin

O jogo leva só os NPCs prontos e uma pasta pequena de scripts. Ele não monta personagem.

**1. Pacote.** `--pacote=` (no `pedir.gd` ou no `assar.gd`) copia para a pasta do projeto do jogo `addons\` e `npcs\`. Leva os NPCs assados **naquele comando**; os que já estavam lá continuam. Não mude a pasta `npcs` de lugar. O `npcs\CREDITOS.txt` tem de aparecer no jogo (licenças MIT).

**Antes de gravar num jogo** (só com o ok do dono):

- O pacote **grava por cima** dos arquivos de mesmo nome. Trabalhe num ramo do git do jogo, ou faça uma cópia de reserva.
- Veja se o jogo já tem `addons\Godot-MToon-Shader` ou `addons\vrm`: os shaders e as licenças de lá seriam trocados pelos da Fábrica.
- Prove primeiro num projeto vazio (abaixo).

**Levar uma cidade inteira** (assa de novo todos os moradores e copia juntos; troque o nome da cidade e a pasta):

```powershell
$receitas = (Get-Content -Raw -Encoding utf8 cidades\vila_do_moinho.cidade.json | ConvertFrom-Json).moradores.receita
& $godot --path . --script ferramentas/godot/assar.gd -- $receitas "--pacote=D:\teste_cidade"
```

Se você apagou a receita de um morador, o comando o acusa e sai com código 1. **Tirar um NPC do jogo:** apague a pasta dele em `npcs\` no jogo; o próximo pacote o tira do `estoque.json`.

Para provar num projeto vazio, antes de tocar num jogo (use uma pasta que ainda não existe):

```powershell
$jogo = "D:\teste_npc"
New-Item -ItemType Directory $jogo | Out-Null
Set-Content -Encoding ascii "$jogo\project.godot" 'config_version=5', '[application]', 'config/name="Teste NPC"', 'config/features=PackedStringArray("4.7", "Forward Plus")'
& $godot --headless --path . --script ferramentas/godot/pedir.gd -- "1 mulher de roupa de festa e 1 campones" --cidade=teste --semente=3 "--pacote=$jogo"
& $godot --headless --path $jogo --import
```

(Com `--headless` o pacote vai sem retratos e `retrato()` devolve null; para o jogo de verdade, tire o `--headless` do `pedir.gd` ou do `assar.gd`.)

**2. Exportação.** Se um jogo tiver o plugin inteiro copiado, exclua da exportação tudo em `addons\fabrica_personagens\` **menos** `execucao\`. Com o preset em **Exportar todos os recursos** (o padrão), não precisa de nada: testado com um `.pck`. Se o preset do jogo exporta só o que foi escolhido, confira que `npcs\` e `addons\` entraram (não testado).

**3. Código.** Salve como `D:\teste_npc\exemplo_npcs.gd`:

```gdscript
extends Node3D
## Põe NPCs prontos na cena. Só usa res://addons/fabrica_personagens/execucao/.

const Npc := preload("res://addons/fabrica_personagens/execucao/npc.gd")
const Estoque := preload("res://addons/fabrica_personagens/execucao/estoque.gd")


func _ready() -> void:
	# Câmera e luz só para o exemplo (o jogo já tem as dele).
	var camera := Camera3D.new()
	add_child(camera)
	camera.look_at_from_position(Vector3(0.6, 1.2, 3.8), Vector3(0.6, 0.9, 0.0))
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-35.0, 25.0, 0.0)
	add_child(sol)

	var estoque := Estoque.abrir("res://npcs/estoque.json")
	add_child(estoque)

	# Um certo: os filtros são nome, perfil, sexo, idade, regiao, etiquetas...
	var livres: PackedStringArray = estoque.disponiveis({"sexo": "f"})
	if livres.is_empty():
		push_warning("Nenhuma mulher no estoque")
		return
	var id := livres[0]
	estoque.marcar_em_uso([id])
	var ela := Npc.por(self, estoque.npcs[id]["cena"]) as Npc
	print("posta: ", ela.ficha()["nome"], ", ", ela.ficha()["profissao"])
	ela.expressao("feliz", 0.7)
	ela.olhar_para(camera.global_position)
	ela.piscar()
	# Espere 2 quadros depois de pôr o NPC antes de trocar de roupa, senão o console enche de erros.
	await get_tree().process_frame
	await get_tree().process_frame
	if ela.trajes().has("festa"):
		print("vestir: [", ela.vestir_ja("festa"), "]")   # "" = deu certo
	print("marcar: [", ela.marcar("sujeira", 0.8), "]")
	print("item: [", ela.por_item("mao_direita", "lanterna"), "]")

	# O que mudou nela vai para o save do jogo e volta depois.
	ela.salvar_estado("user://npcs")
	print("estado: [", ela.carregar_estado("user://npcs"), "] traje=", ela.traje(), " itens=", ela.itens())

	# Outro, sorteado entre os livres, carregado sem travar o jogo.
	estoque.chegou.connect(func(_id: String, npc: Node3D) -> void:
		if npc != null:
			npc.position = Vector3(1.2, 0.0, 0.0)
			add_child(npc)
			print("chegou: ", npc.ficha()["nome"]))
	estoque.pedir({}, 42)   # se ninguém servir no filtro, devolve "" e não chega ninguém
```

E como `D:\teste_npc\exemplo_npcs.tscn`:

```
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://exemplo_npcs.gd" id="1"]

[node name="Exemplo" type="Node3D"]
script = ExtResource("1")
```

Rodar (abre uma janela e fecha sozinha):

```powershell
& $godot --path D:\teste_npc res://exemplo_npcs.tscn --quit-after 300
```

No fim, apague `D:\teste_npc` e a cidade de prova (as receitas e pastas de NPC que o teste criou também).

**Escolher quem aparece.** `estoque.disponiveis(filtro)` lista os livres; `estoque.pedir(filtro, semente)` sorteia um e o traz no sinal `chegou`. O filtro aceita `id`, `nome`, `profissao`, `tipo`, `perfil`, `classe`, `sexo`, `idade`, `regiao` e `etiquetas`; uma lista vale qualquer um dela:

```gdscript
estoque.pedir({"perfil": "guarda"}, 7)
estoque.pedir({"perfil": "heroi", "classe": "mago"}, 7)
estoque.pedir({"perfil": ["campones", ""], "idade": ["adulto", "velho"]}, 7)   # "" = quem não tem tipo
```

Os valores vão sem acento (`campones`, `ladrao`, `mare`). Quem foi embora: `devolver(id)`. **No save do jogo, guarde os ids** (`em_uso()`) e o estado de cada um, não a semente: com um pacote novo, a mesma semente sorteia outro. Ao abrir o save: `marcar_em_uso(ids)`, `pedir_este(id)` e, com o NPC na cena, `carregar_estado(pasta)`.

**Funções do NPC** (`""` = deu certo; a lista completa está em [RECEITA_NPC](RECEITA_NPC.md#npc-assado)). Chame-as com o NPC já dentro da cena (depois do `_ready`):

| Função | Faz |
|---|---|
| `Npc.por(pai, cena, onde)` | põe o NPC; `onde` é um Transform3D |
| `expressao(id, forca)`, `piscar()`, `olhar_para(ponto)`, `parar_de_olhar()` | rosto: `neutro`, `feliz`, `triste`, `cansado`, `assustado`, `chorando`, `rindo`, `bravo` |
| `marcar(id, intensidade)`, `tirar_marca(id)` | `sujeira`, `desgaste`, `ferido`, `caido`, `luto`, `festa`, `cicatriz` |
| `trajes()`, `vestir(id)` (sinal `vestiu`), `vestir_ja(id)` | só os trajes assados junto; `""` é a roupa de sempre |
| `por_item(lugar, item)`, `tirar_item(lugar)`, `lugares_de_item()` | `mao_direita`, `capa`...; itens em `--listar=itens` |
| `ficha()`, `id()`, `retrato(expressao)`, `modulos()`, `mudar_modulo(modulo, campo, valor)` | quem é |
| `estado()`, `por_estado(e)`, `salvar_estado(pasta)`, `carregar_estado(pasta)` | save |
| `esqueleto()`, `usar_animador(player)` | animação do corpo |

**Andar e animar.** A Fábrica **não tem animações**: use as do jogo, no esqueleto humanoide do Godot (importe o `.fbx` com **BoneMap** e perfil **SkeletonProfileHumanoid**). As trilhas precisam apontar para o esqueleto do NPC, e o quadril não pode deslocar o personagem (quem anda é o jogo):

```gdscript
static func para_o_npc(pronta: AnimationLibrary) -> AnimationLibrary:
	var saida := AnimationLibrary.new()
	for nome: StringName in pronta.get_animation_list():
		var a := pronta.get_animation(nome).duplicate(true) as Animation
		a.loop_mode = Animation.LOOP_LINEAR
		for t: int in a.get_track_count():
			var caminho := a.track_get_path(t)
			a.track_set_path(t, NodePath("Modelo/GeneralSkeleton:" + str(caminho.get_concatenated_subnames())))
			if a.track_get_type(t) == Animation.TYPE_POSITION_3D and str(caminho).ends_with(":Hips"):
				var primeiro: Vector3 = a.track_get_key_value(t, 0)
				for k: int in a.track_get_key_count(t):
					var v: Vector3 = a.track_get_key_value(t, k)
					a.track_set_key_value(t, k, Vector3(primeiro.x, v.y, primeiro.z))
		saida.add_animation(nome, a)
	return saida
```

Depois: `player.add_animation_library(&"", para_o_npc(load("res://andar.res")))`, `npc.add_child(player)`, `player.play(...)` e `npc.usar_animador(player)` (longe da câmera ele anima menos vezes).

## 5. O que ainda não existe

- **Roupa:** há roupa de vila, avental, casaco, vestido (só de mulher), saia longa, armadura, hábito, capuz e chapéu, e cada ofício veste a sua. Calça há um modelo só por sexo, fora o da armadura. Luva e óculos não há: o pedido avisa. Sacerdote, necromante, druida e líderes de religião dividem o mesmo hábito, em outras cores e com outros itens.
- **Cabelo:** seis de mulher (curto, comprido ondulado, médio, rabo de cavalo, coque e trança) e seis de homem (curto, raspado, bagunçado, médio, comprido e preso), além de `careca`. Chiquinhas e espetado não há. Barba, bigode, rugas, maquiagem, sardas e pintas são pintados na pele, sem volume. Mulher "de cabelo raspado" sai careca.
- **Criança:** uns 9 anos, 1,23 m, um rosto só por sexo, com 4 penteados de menina e 3 de menino. Roupa infantil comum: camiseta, camisa, casaco, bermuda, calça, sapato e bota; menina também vestido. Não tem perfil, arma, emblema, formas nem altura, por regra do dono. Outras idades (bebê, adolescente) não há.
- **Animações** e gestos: nenhum.
- **Altura** varia pouco (0,88 a 1,12), e "forte", "busto" e "feio" mudam pouco vistos de longe: a roupa cobre.
- **Defeitos conhecidos:** sentado, de perto, ainda aparecem lascas pequenas de uma roupa na outra (colete do arqueiro, couraça e casaco da mulher), e a frente do casaco dobra no colo. NPC assado antes de 31/12 só ganha o encaixe novo se for assado de novo.

`--teste` faz bonecos com peças do VRoid, só para olhar: **não podem ir para um jogo**.

## Se der errado

| Sintoma | O que fazer |
|---|---|
| `$godot` não é reconhecido ou nada aparece | refaça as duas linhas da [parte 0](#0-antes-de-começar) |
| `falta o importador` | `powershell -ExecutionPolicy Bypass -File ferramentas\godot\instalar_importador.ps1` (baixa do GitHub) e depois `& $godot --headless --path . --import` |
| `PEDIDO ERRADO` | leia o motivo; `--ajuda` |
| `--pasta`, `--receitas` recusados | têm de ser `res://...` (dentro do projeto). O `--pacote` pode ser qualquer pasta |
| Retrato não mudou depois de assar de novo | asse **sem** `--headless` |
