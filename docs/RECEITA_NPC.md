# Receita do NPC (`.npc.json`)

Um arquivo de texto por NPC, só com ids, cores e números: nenhuma arte vai dentro. O código é `addons/fabrica_personagens/nucleo/receita_npc.gd`. A pasta padrão é `res://receitas` (muda em Projeto > Configurações do Projeto > Fabrica Personagens).

```json
{
	"versao": 1,
	"id": "npc_4f1c09a27be35d80",
	"tipo": "personagem",
	"fonte": "vroid",
	"estilo": "anime",
	"base": "vroid_feminino",
	"sexo": "f",
	"semente": 0,
	"catalogo": 1,
	"perfil": "",
	"classe": "",
	"regiao": "",
	"pecas": { "cabelo": "cabelo_f05", "vestido": "vestido_f01", "calcado": "calcado_f01" },
	"cores": { "cabelo": "#a03010" },
	"formas": { "corpo_musculo": 0.25, "peso_geral": 0.3, "rosto_fino": 0.4 },
	"altura": 1.04,
	"idade": "velho",
	"pose": "timido",
	"expressao": "feliz",
	"expressao_forca": 0.7,
	"decalques": [],
	"travas": [],
	"ficha": { "nome": "Ana", "profissao": "padeira", "frase": "Volte amanhã, ainda falta o acabamento." },
	"animacoes": [],
	"modulos": {
		"vida": { "versao": 1, "campos": { "sonho": "Ver o mar" }, "livres": { "Comida preferida": "pão de milho" } }
	}
}
```

| Campo | O que é | Já muda a prévia? |
|---|---|---|
| `id` | quem é o NPC, para sempre; o plugin põe ao salvar (veja **Id fixo**) | — |
| `base` | id de um `.tres` em `addons/fabrica_personagens/bases/` | sim |
| `pecas` | encaixe → id da peça; sem o encaixe, fica sem a peça | sim |
| `ficha.nome`, `ficha.profissao`, `ficha.frase` | ficha do NPC; aparece na aba, nas listas e na folha | — |
| `cores` | alvo → cor: `pele`, `cabelo`, `olhos`, `sobrancelha`, `roupa`; sem o alvo, fica a cor da textura | sim |
| `semente` | 0 a 4294967295; é o último sorteio usado | só ao sortear |
| `catalogo` | versão do catálogo em que a semente vale; sem o campo, 1 (veja **Versões do catálogo**) | só ao sortear |
| `travas` | o que o sorteio não muda: nome do encaixe (`"cabelo"`), `cor:` + alvo (`"cor:cabelo"`) `ficha:` + campo (`"ficha:nome"`, `"ficha:profissao"`, `"ficha:frase"`), `item:` + módulo e campo (`"item:equipamento/mao_direita"`), `"emblema"`, `forma:` + id (`"forma:corpo_musculo"`, `"forma:peso_geral"`), `"altura"` ou `"idade"` | só ao sortear |
| `perfil`, `classe` | perfil de sorteio (veja a lista em **Perfis de sorteio**); `classe` só quando o perfil tem mais de uma (`heroi`, `chama`, `mare`); vazio = livre | só ao sortear |
| `regiao` | `floresta`, `litoral` ou `montanha`; vazio = sem região. Muda as cores do sorteio | só ao sortear |
| `idade` | vazio ou `adulto` = o NPC como foi feito; `jovem` e `velho` mudam o mesmo NPC (veja **Corpo, peso, altura e idade**); `crianca` é a pessoa em criança, com a trava ligada (veja **Criança**). Só aparece no arquivo quando preenchido | sim |
| `altura` | 0,5 a 1,5; 1 = a altura do modelo. Escala o personagem inteiro, com os pés no chão. Só aparece no arquivo quando não é 1. Criança ignora | sim |
| `pose` | pose de repouso do NPC parado: `natural` (padrão, vazio), `firme`, `altivo`, `timido`, `cansado`, `relaxado`, `recatado`, ou uma sua (veja **Expressões, olhar e poses**). Só aparece quando preenchida | sim (a prévia já não é um T) |
| `expressao`, `expressao_forca` | expressão padrão do rosto (`neutro` padrão, vazio, `feliz`, `triste`, `cansado`, `assustado`, `chorando`, `rindo`, `bravo`, ou uma sua) e quanto dela aparece (0 a 1, padrão 1). Só aparecem quando preenchidas. O que muda durante o jogo é **estado**, não receita | sim |
| `parentesco` | `{"pais": [ids], "filhos": [ids]}`, pelo `id` dos NPCs (veja **Famílias**). Só aparece quando preenchido | não: é só dado |
| `modulos` | o que o NPC tem em cada módulo (veja **Módulos**) | só os itens conhecidos (veja **Itens na prévia**) |
| `emblema` | `{"desenho": "lua", "lugar": "peito", "cor_1": "#2c3a6b", "cor_2": "#e8d27a"}` (veja **Emblema**). Só aparece quando preenchido; só `desenho` é obrigatório | sim |
| `etiquetas` | lista de personalidade e fama: `["vaidosa", "Rainha do Queijo"]` (veja **Etiquetas**). Só aparece quando preenchida | só ao sortear |
| `trajes` | outras roupas da mesma pessoa, assadas junto com ela: `{"festa": {"nome": "Roupa de festa", "pecas": {"vestido": "vestido_f12", "calcado": "calcado_f01"}, "cores": {"roupa": "#cf8378"}, "emblema": {...}}}`. O id é minúsculo, sem acento nem espaço; `pecas` traz a roupa inteira (o cabelo da receita continua, se o traje não disser outro); `cores` e `emblema` são opcionais. Só aparece quando preenchido. Ainda não há tela para isto: escreva no arquivo (veja **NPC assado**) | não |
| `guardado` | a mesma pessoa na outra idade: `{"adulto": {...}}` numa criança, `{"crianca": {...}}` num adulto que já foi criança (veja **Criança**). O plugin cuida; não escreva à mão | não: é só dado |
| `sorteados` | o que o sorteio pôs nos módulos e no emblema, para ele poder trocar depois sem tocar no que foi escrito à mão. O plugin cuida; não escreva à mão | não: é só dado |
| `formas` (−1 a 1; 0 = o corpo de sempre) | músculos, barriga, nariz... e `peso_geral` (o controle de peso, que move várias formas juntas; veja **Corpo, peso, altura e idade**). Os ids, nomes e limites de cada base estão em `formas` e `conjuntos`, no `bases/*.tres`. A roupa, o cabelo, o emblema e os itens acompanham. Valor além do limite é preso na hora de montar; id que a base não tem fica guardado e não faz nada; criança não usa | sim |
| `decalques` | as camadas da pessoa, na ordem (a última fica por cima): tatuagem, bordado. Veja **Camadas e marcas** | não |
| `animacoes` | guardado; etapa futura | não |

**Neutra de base:** a receita não supõe nada sobre o VRoid. Encaixes, conflitos (vestido tira cima e baixo; conjunto tira tudo menos o cabelo), pastas e nome do esqueleto ficam no `PerfilDeBase`. Base nova = um `.tres` novo na pasta `bases/`.

**Sorteio:** mesma semente + mesmo perfil + mesma região + mesmas etiquetas + mesmas travas (com o que está travado) + mesma versão do catálogo = mesma receita. Peça nova não muda o que uma semente antiga dá. Travar o que saiu e sortear a mesma semente não mexe no resto; se a peça travada briga com o traje, a trava vence. Trajes, pesos, peças fora do sorteio (`fora_do_sorteio`), peças que entram a partir de um catálogo (`desde_catalogo`), pares que não se juntam (`nao_combinam`), paletas e a tabela de materiais que recebem cor ficam no `PerfilDeBase`.

**Id fixo:** a receita ganha o `id` na primeira vez que é salva. Editar, sortear de novo, renomear o arquivo e reabrir não mudam o id, e desfazer não o tira. Receita antiga abre sem id e ganha um ao salvar. **Salvar com outro nome**, com o arquivo antigo ainda lá, faz outro NPC, com outro id; salvar por cima de um NPC que já existe continua sendo aquele NPC. O que vem do histórico, dos favoritos, do DNA, do lote ou das variações também é outro NPC. Quem copiar o arquivo à mão apaga a linha `"id"` da cópia. Pode ser escrito à mão: de 8 a 64 letras minúsculas sem acento, números, `_` ou `-`.

**Versões do catálogo** (`nucleo/versoes_catalogo.gd`): `catalogos/versoes.json` anota que peças existiam em cada versão, com ids e medidas e nenhuma arte. **Sortear** usa o catálogo de hoje; **semente digitada** vale no catálogo daquele NPC, que aparece na dica do campo; o DNA leva a versão junto. Peças que entram ou saem viram uma versão nova quando a aba abre no editor, ou sem ele com `godot --headless --path . --script ferramentas/godot/registrar_catalogo.gd`. Antes disso, a peça nova já pode ser escolhida à mão, mas não sai no sorteio. Faça isso neste projeto e mande o `versoes.json` para o git: a numeração tem de ser a mesma nos jogos. O que ainda muda uma semente antiga é mexer em paleta, peso, `fora_do_sorteio` ou lista de peças antigas de um perfil.

**Emblema** (`nucleo/emblemas.gd`): desenho de guilda, ordem ou templo aplicado na roupa, que dobra com ela. Desenhos: `lua`, `chama`, `onda`, `arvore`, `torre`, `estrela`, `martelo`, em `addons/fabrica_personagens/emblemas/basicos.emblemas.json`; um arquivo `*.emblemas.json` em `res://emblemas` acrescenta outros. Cada um tem `id`, `nome`, as cores de sempre e `svg` (miolo de um SVG de 100 x 100, só com `fill` ou `stroke` iguais a `"cor_1"` e `"cor_2"`). Lugares, no `PerfilDeBase` (`lugares_de_emblema`): `peito`, `centro`, `ombro` e `costas`. O sorteio só põe emblema quando o perfil pede (Chama e Maré) e nunca troca o que você preencheu: preencha uma vez e sorteie a guilda inteira. Sem roupa no lugar, a aba avisa.

**Peça que saiu do catálogo:** no lugar vai a mais parecida do mesmo encaixe e da mesma base (salto, molas, pele coberta, malha, materiais e perfis em que aparece), e a aba avisa. A receita continua guardando o id original: se a peça voltar, ela volta. A substituta é escolhida uma vez, quando a peça sai, e fica em `removidas` no `versoes.json`; para trocar, mude ali. Id que nunca existiu não ganha substituta: fica de fora, com aviso.

**Perfis de sorteio:** um `.tres` por perfil (`nucleo/perfil_de_sorteio.gd`), com os trajes, as peças de cada encaixe (ids de todas as bases juntos), as paletas, os itens que carrega, o emblema e a ficha. A trava vence o perfil, e o `fora_do_sorteio`, o `desde_catalogo` e o `nao_combinam` da base continuam valendo. Traje com `"fonte": "propria"` vale só nas bases daquela fonte; havendo algum, os trajes sem `fonte` (escritos para o boneco do VRoid) não entram nelas. Perfil novo é só um arquivo: veja **Criar um perfil**. Os que vêm no plugin:

| `perfil` | `classe` |
|---|---|
| `campones`, `artesao`, `nobre`, `guarda`, `ladrao`, `agiota`, `capanga`, `ferreiro`, `alquimista`, `joalheiro`, `taverneiro` | (vazia) |
| `heroi` | `guerreiro`, `arqueiro`, `mago`, `sacerdote`, `necromante`, `druida`, `assassino`, `monge`, `invocador` |
| `chama`, `mare` (exemplos de religião) | `fiel`, `lider` |

**Itens e emblema no sorteio:** o perfil pode pedir um item por campo do módulo Equipamento e um emblema. O id escolhido vai para a receita (`modulos.equipamento.campos` e `emblema`) e é anotado em `sorteados`. Cada campo tem um número próprio: travar um, ou o perfil ganhar outro, não muda peças, cores, ficha nem os outros itens. O que você escreve à mão o sorteio não toca, mesmo sem trava; o que ele pôs sai quando o perfil muda. Os 8 perfis mais antigos só dão itens do catálogo 5 em diante: semente de antes continua igual.

**Ficha sorteada:** o sorteio também dá nome, profissão e frase, em português e conforme o sexo e o perfil. Os nomes ficam em `fichas/banco.tres` (com as profissões e frases do "Livre") e cada perfil tem as suas profissões e frases no próprio `.tres`. A ficha usa um gerador separado (`nucleo/ficha.gd`): semente antiga dá a mesma aparência de antes, e travar o nome não muda a profissão nem a frase. Escrever num campo da aba já o trava; apagar tudo destrava. Receita antiga sem profissão e frase continua sem elas até sortear ou apertar **Preencher o que falta**. Acrescentar item numa lista muda a ficha que uma semente dá; a receita salva guarda o texto.

**Etiquetas** (`nucleo/etiquetas.gd`): personalidade e fama. As conhecidas (`vaidoso`, `desleixado`, `humilde`, `discreto`, `valente`, `temido`, `famoso`, `respeitado`, `procurado`, `desconhecido`, também no feminino) mudam as **chances** de roupa, cor e item no sorteio, sem obrigar nada nem sair do perfil; qualquer outro texto fica só anotado. Na aba **Ficha**: escreva separado por vírgula ou use o menu **Ideias**. A postura usará a mesma lista na A19. Até 20 por NPC, 60 letras cada. São dado: um `*.etiquetas.json` em `res://etiquetas` acrescenta outras ou troca uma pelo mesmo `id`:

```json
{
	"estilos": { "de_mar": ["cima_f04", "cima_m04", "lanterna"] },
	"etiquetas": [
		{ "id": "marujo", "nome": "Marujo", "nome_f": "Maruja", "nomes": ["marinheiro"], "tipo": "personalidade",
			"dica": "roupa de mar e cor clara",
			"estilos": { "de_mar": 3.0, "fino": 0.4 }, "cores": { "roupa": { "clara": 2.0, "escura": 0.5 } } }
	]
}
```

Estilo é um nome para uma lista de ids de peças e itens (`""` é ficar sem item) e pode ser usado por qualquer etiqueta; os do plugin estão em `addons/fabrica_personagens/etiquetas/basicas.etiquetas.json`. O peso multiplica a chance (1 = igual, 3 = três vezes, 0.3 = bem menos). Jeitos de cor: `viva`, `clara`, `apagada` e `escura`. Várias etiquetas juntas se multiplicam, entre 0.1 e 8.

**Regiões:** um `.tres` por região em `addons/fabrica_personagens/regioes/` (`nucleo/regiao.gd`), só com `id`, `nome`, `ordem` e `paletas`. A paleta da região vale mais que a do perfil, e a do perfil mais que a da base; o alvo que a região não define segue o perfil. Peças e ficha não mudam, e a trava vence. Região nova = um arquivo novo na pasta.

**Lote e variações** (`nucleo/lote.gd`, aba **Lote**; filhos de dois pais: veja **Famílias**): gera muitos NPCs sem repetir no mesmo lote (mesmas peças e mesmas cores de pele, cabelo e roupa contam como repetido) e, enquanto houver, sem repetir nome. Mesma semente de lote + mesmas opções + mesma versão do catálogo = mesmo lote, e os 10 primeiros de um lote de 100 são o lote de 10. Cada NPC guarda a própria semente, que o recria na aba. Com "Manter o travado", as cores, os itens e o emblema travados valem para todos e as peças, para o mesmo sexo; nome e frase travados não se copiam. **Variações** mudam uma ou duas coisas do NPC da tela (cabelo, uma peça, cor do cabelo ou da roupa), nunca pele, olhos, ficha nem o que está travado. **Salvar marcados** grava `<nome>.npc.json` na pasta de receitas, com `_2`, `_3` se já houver. O núcleo não depende da aba: `Lote.new().gerar({"quantidade": 12, "perfil": "guarda", "etiquetas": ["temido"], "semente": 7})`.

**Código DNA:** a receita num texto curto (`DNA1-...`, umas 80 letras, ou perto de 200 com a ficha), em `nucleo/dna.gd`. Leva tudo, módulos também (o código fica maior), menos as travas e o id, e não depende do catálogo. Na aba: copie pelo botão, ou cole no campo DNA e aperte Enter. Código cortado ou alterado é recusado.

**Histórico e favoritos:** cada sorteio entra no histórico (os 100 últimos, em `user://fabrica_personagens/historico.json`). Favoritar guarda uma cópia do NPC como está naquele momento em `favoritos.json`, na pasta de receitas. Trazer um deles, ou um DNA, abre um NPC ainda não salvo; Ctrl+Z volta.

**Cores:** em `cabelo`, `olhos` e `sobrancelha` a textura vira cinza clara e é tingida (castanho vira loiro). Em `pele` e `roupa` a cor só multiplica a textura: os detalhes continuam, mas roupa escura não clareia. O material original nunca é alterado.

**Modo conversa:** com a receita aberta ou salva na aba, o arquivo é olhado a cada meio segundo (com a aba na tela). Se mudar por fora, a prévia recarrega e Ctrl+Z volta. Se houver mudança não salva na aba, nada é trocado sem perguntar. JSON inválido ou pela metade, ou base que não existe, só mostra um aviso. Para começar: salve o NPC na aba e peça ao Claude Code para mudar esse `.npc.json`.

**Fotos:** **Retrato** salva o busto do NPC da tela; **Folha de 20** sorteia 20 NPCs com a base, o perfil, a região e as travas da tela (cada um com seu nome), sem mexer no NPC atual, e grava ao lado um `.txt` com o DNA de cada um. A pasta padrão é `res://fotos_npcs` (muda nos ajustes do projeto) e leva um `.gdignore`, para as fotos não entrarem na exportação do jogo.

**Editada à mão ou por IA:** campo que falta fica no padrão, valor errado vira aviso no painel e o resto carrega. Campo que o plugin não conhece volta igual ao salvar. O arquivo é gravado em `.novo` e só depois trocado, para nunca ficar pela metade.

## Criar um perfil

Perfil e classe são só dado: criar um **não mexe em código**. Ele aparece sozinho na lista da aba, no sorteio, no lote, na folha e na ficha.

1. Copie um `.tres` de `addons/fabrica_personagens/perfis/` que seja parecido para `res://perfis/` do seu projeto (a pasta muda nos ajustes do projeto). Os do plugin ficam no plugin; os do jogo, no jogo.
2. Abra no editor (Inspetor) ou num editor de texto e mude os campos abaixo.
3. Reabra o projeto (ou desligue e ligue o plugin): o perfil está na lista.

No jogo pronto, `perfis/` e `etiquetas/` não fazem falta: deixe as duas pastas fora da exportação.

```
[gd_resource type="Resource" load_steps=2 format=3]

[ext_resource type="Script" path="res://addons/fabrica_personagens/nucleo/perfil_de_sorteio.gd" id="1"]

[resource]
script = ExtResource("1")
id = "faroleiro"
classe = ""
nome = "Faroleiro"
ordem = 100
trajes = Array[Dictionary]([{
"encaixes": ["cima", "baixo", "cabeca"],
"peso": 3.0,
"pecas": { "cima": ["cima_f04", "cima_m04"], "baixo": ["baixo_f02", "baixo_m02"], "cabeca": ["cabeca_f54", "cabeca_m54"] }
}])
pecas = { "cabelo": ["cabelo_f08", "cabelo_m03"], "calcado": ["calcado_f01", "calcado_m01"] }
itens = Array[Dictionary]([{ "campo": "equipamento/mao_direita", "pesos": { "lanterna": 3.0, "": 1.0 } }])
emblemas = Array[Dictionary]([{ "desenho": "onda", "lugar": "peito", "peso": 1.0 }, { "desenho": "", "peso": 2.0 }])
paletas = { "roupa": ["#8fa6cc", "#ffffff"], "cabelo": ["#3d2a22", "#aaa6a5"] }
sobrenomes = PackedStringArray("", "do Farol", "Maresia")
profissoes_f = PackedStringArray("faroleira")
profissoes_m = PackedStringArray("faroleiro")
frases = PackedStringArray("A luz não dorme.")
```

| Campo | O que é |
|---|---|
| `id`, `classe` | vão para `perfil` e `classe` da receita. Use `classe` para agrupar (uma religião: `id` da religião e classes `fiel` e `lider`). Repetir os dois de um perfil do plugin troca o do plugin |
| `nome`, `ordem` | o que aparece na lista e em que lugar |
| `trajes` | cada um com os `encaixes` que veste, o `peso` (3 sai três vezes mais que 1) e as `pecas` de cada encaixe, das duas bases juntas. Tenha ao menos um traje com `cima` e `baixo` por sexo |
| `pecas` | o que não está no traje: `cabelo` e `calcado`. Sem o encaixe, usa todas |
| `itens` | um pedido por campo de item (`equipamento/mao_direita`, `mao_esquerda`, `capa`, `cabeca_topo`, `acessorio_1`, `acessorio_2`), com o peso de cada id de item; `""` é nada |
| `emblemas` | opções de emblema, com `peso`; `desenho` vazio é ficar sem |
| `paletas` | cores de `roupa`, `cabelo`, `pele`, `olhos`; sem o alvo, as da base |
| `sobrenomes`, `profissoes_f`, `profissoes_m`, `frases` | a ficha; vazio usa o banco. Sobrenomes e frases servem aos dois sexos |
| `formas`, `idades` | corpo e idade do sorteio (só do catálogo 6 em diante): `formas = { "corpo_musculo": [0.3, 0.7], "peso_geral": [-0.1, 0.6], "altura": [0.98, 1.06] }` (faixa de cada forma; o que falta usa a da base) e `idades = { "jovem": 1.0, "adulto": 4.0, "velho": 0.5 }` (pesos; o que falta usa o de cada idade). Veja **Corpo, peso, altura e idade** |

- **Silhueta:** um perfil se reconhece de longe pelo item na mão, pelo que tem nas costas e pela cabeça, mais do que pela roupa. Dê a ele uma marca que saia sempre. Confira com `godot --path . --script testes/foto_silhuetas.gd -- <saida.png> f todos`, que mostra todos lado a lado, em cor e em preto, e lista os que mais se parecem.
- **Mudar um perfil já usado:** acrescentar traje ou item muda o que as sementes antigas dão. Para não mudar, ponha `"desde_catalogo": N` no que entra e `"ate_catalogo": N - 1` no que sai, com N maior que a versão de hoje em `catalogos/versoes.json`.
- **Bom gosto:** roupa discreta; no masculino vale a lista `fora_do_sorteio` da base. Criança não usa perfil.

## Famílias

Cruzar duas receitas: o filho herda a aparência dos pais (`nucleo/familia.gd`, aba **Família**).

- **O que se herda:** pele, olhos, cabelo e sobrancelha. Cada traço sorteia o seu: às vezes a cor de um dos pais, às vezes a do outro, às vezes um meio-termo (um ponto na linha de uma cor à outra), com uma variação pequena de brilho e de força da cor. Por isso irmãos saem parecidos, mas não iguais. A sobrancelha vai pelo mesmo caminho do cabelo.
- **Penteado:** em 7 de cada 10 filhos vem de um dos pais. Se o penteado não existe na base do filho (filho de outro sexo, com catálogo diferente), entra o mais parecido da base dele: compara tamanho da malha, balanço (molas) e materiais, e só usa peça que o sorteio daquela base usa. `cabelo_f05` da mãe vira `cabelo_m07` no filho, por exemplo.
- **Formas de rosto e corpo (`formas`):** se os pais as têm, o filho herda cada uma de um, do outro ou do meio, presa entre -1 e 1. Forma que só um dos pais tem vem dele. Pais sem formas, filho sem formas: nada é inventado. (O que a outra base não tem, como `corpo_busto` no filho, fica guardado sem efeito.)
- **O que não se herda:** a roupa sai do sorteio normal, com perfil, região e travas, como em qualquer adulto. A ficha é nova (nome, profissão e frase); o sobrenome vem de um dos pais, quando algum tem (o que vem depois da primeira palavra do nome).
- **Travas:** valem sobre a herança (cor, penteado e nome travados na receita-modelo ficam como estão).
- **Mesma semente + mesmos pais, na mesma ordem + mesmas opções = o mesmo filho.** Trocar a ordem dos pais, ou a semente, dá outro. O filho pode ser de qualquer sexo; no lote, os sexos se alternam.
- **Parentesco, pelo id fixo:** a receita do filho guarda `"parentesco": {"pais": ["npc_...", "npc_..."]}`. Só pai ou mãe que já tem id entra (salve o NPC antes; a aba avisa). Os filhos de um NPC se acham varrendo a pasta de receitas (`nucleo/parentesco.gd`: `filhos_na_pasta`, `pais_na_pasta`, `irmaos_na_pasta`); uma receita escrita à mão também pode listar `"filhos": [ids]`. O arquivo dos pais nunca é mudado.
- **Módulos:** o filho usa os módulos que os pais usam, vazios. Qualquer módulo que tenha um campo `familia` de texto recebe ali "Filho de Ana e Beto" (ou "Filha"), sem caso especial: o **Vida** de exemplo tem esse campo.
- **Lote de filhos:** `Lote.new().gerar({"quantidade": 8, "semente": 3, "pais": [mae, pai]})`, com as mesmas opções do lote (sexo, perfil, região, travas do modelo). Sem repetidos no mesmo lote.
- **Na aba Família:** escolha os dois pais (**NPC da tela**, um **favorito** ou **Arquivo...**), ajuste quantidade, sexo, perfil, região e semente, aperte **Gerar filhos**, clique nas miniaturas para marcar e use **Salvar marcados**; duplo clique abre o filho na aba NPC.

## Corpo, peso, altura e idade

Aba **Corpo** (`painel/corpo_painel.gd`), ao lado de Aparência. Todo número vai para a receita; desfazer é o Ctrl+Z do editor (arrastar um slider vale um passo só).

- **Sliders:** um por forma da base, em grupos (Corpo e Rosto), com cadeado (trava só aquela forma no sorteio), nome, número que se digita, botão `0` e o texto das duas pontas. **Voltar tudo ao zero** zera formas, peso e altura (a idade fica). A roda do mouse rola a aba e não mexe nos sliders.
- **Peso:** `formas.peso_geral` (−0,6 magro a 1,0 gordo) é um *conjunto*: no `bases/*.tres`, `conjuntos` diz quanto de cada forma fina ele soma (`corpo_peso`, barriga, braços, coxas, quadril, cintura e rosto). Os sliders finos nunca são reescritos: o peso soma por cima, e o resultado é preso nos limites de cada forma. Dá para ter "gordo" e ainda ajustar a barriga à mão.
- **Altura:** `altura` escala o personagem inteiro (padrão da base: 0,9 a 1,1). Os pés ficam no chão, o salto cresce junto, o emblema e os itens acompanham. Não é uma forma.
- **Idade:** `jovem`, `adulto` (o NPC como foi feito, sem nada somado) e `velho`. Jovem é adulto jovem, de corpo de adulto; **criança é outra coisa** (veja **Criança**). A idade **não reescreve nada**: cada vez que o NPC é montado, o que ela muda é somado por cima (formas, altura, cor do cabelo, da sobrancelha, da pele e da roupa). Por isso trocar a idade e voltar a Adulto deixa a receita idêntica, e a pessoa continua reconhecível. Velho: cabelo grisalho ou branco (a escolha é fixa para cada NPC), rosto mais caído, corpo mais murcho, um pouco mais baixo, roupa e pele mais sóbrias.
- **O que cada idade muda é dado**, não código. Arquivo `*.idades.json` em `res://idades` (pasta nos ajustes do projeto, `fabrica_personagens/pastas/idades`); o `id` repetido troca o do plugin (`addons/fabrica_personagens/idades/basicas.idades.json`):

```json
{
	"formato": "fabrica_idades",
	"idades": [
		{ "id": "velho", "nome": "Velho", "nome_f": "Velha", "ordem": 3, "peso": 1.6,
			"dica": "texto da aba",
			"formas": { "corpo_musculo": -0.3, "rosto_fino": 0.3 },
			"formas_f": { "corpo_busto": -0.2 },
			"altura": 0.97,
			"gera": { "jovem": 0.25, "adulto": 0.75 },
			"cabelo": [ { "para": "#b2aeac", "mistura": 0.72, "peso": 3 }, { "para": "#ece9e7", "mistura": 0.94, "peso": 2 } ],
			"sobrancelha": { "mistura": 0.9 },
			"pele": { "saturacao": 0.85, "valor": 0.96 },
			"roupa": { "saturacao": 0.55, "valor": 0.88, "sem_cor": "#d8d2c6" } }
	]
}
```

  `formas` (e `formas_f`/`formas_m`, só de um sexo) são somadas às da receita; `peso` é a chance no sorteio quando o perfil não diz outra coisa; `gera` diz que idades um filho dessa idade pode ter; `cabelo` mistura a cor para um cinza ou branco (`mistura` de 0 a 1; várias opções = sorteio por NPC); `roupa.sem_cor` é a cor de uma roupa sem cor na receita. Cada mudança de forma tem de ficar em até 0,35 (o teste confere).
- **Sorteio e lote:** a partir do **catálogo 6**, o sorteio também varia formas, peso, altura e idade, com moderação e conforme o perfil (`formas`, com faixas de cada forma, e `idades`, com pesos, no `.tres` do perfil; sem eles valem `sorteio_do_corpo` e `altura` da base). O guerreiro é mais forte, o mago mais magro, o nobre mais cheio e quase nunca jovem, o líder da Chama e da Maré quase sempre velho. Catálogos de 1 a 5 saem exatamente como antes (conferido por impressão digital, com 8000 sorteios e 120 famílias). Cada campo tem o próprio número: travar um (`forma:...`, `altura`, `idade`) não muda os outros. O lote aceita `"idade": "jovem"|"adulto"|"velho"` no pedido (e trava a idade).
- **Famílias:** o filho herda as formas (como na A13); a idade sai do que os pais podem gerar e nunca é mais velha que o mais novo dos pais (pais podem ser mais velhos que os filhos); a altura fica entre a dos pais, com variação de 2%.
- **Emblema:** acompanha o corpo: o centro do desenho se desloca pelas mesmas formas da roupa.
- **Custo:** cada valor novo de forma custa ~45 ms para montar (repetido, ~19 ms). Ao arrastar, a aba monta no máximo umas 12 vezes por segundo e monta o valor final ao soltar; mudar a altura é só trocar a escala (sem remontar).

## Criança

Regra do dono: criança usa só roupa infantil comum e discreta, e fica fora dos perfis e das formas de adulto. Serve para personagem de vila, de uns 8 a 10 anos. A receita é de criança quando `"idade": "crianca"`.

**A roupa é parte da criança.** O corpo infantil (`corpo_infantil.vrm`) só tem cabeça, pescoço, mãos, antebraços e canelas: debaixo da roupa não existe corpo. Sem a roupa infantil completa (**cima, baixo e calçado**, ou **vestido e calçado**) o montador não monta nada (`Montador.montar` devolve null) e a tela diz o que falta. Vale para prévia, fotos, miniaturas, lote, comparação, arquivo editado à mão e troca de peça.

**A mesma pessoa em qualquer idade** (`nucleo/infancia.gd`). Ligar **Criança** guarda, sem apagar, as escolhas de adulto em `guardado.adulto` (peças, perfil, formas, altura, idade, itens do equipamento, emblema, etiquetas, cor da roupa, ofício, frase e as travas disso); desligar traz tudo de volta igual, e a roupa de criança fica em `guardado.crianca` para a próxima vez. Nome, pele, olhos, cabelo, parentesco e os outros módulos são da pessoa e valem nas duas idades. O penteado é o mesmo, se serve em criança; senão, o mais parecido. Quem nasceu criança (sorteio, lote, família) ganha roupa e ofício do sorteio ao virar adulta. Vai no arquivo e no DNA.

**A trava** está no núcleo (`nucleo/trava_crianca.gd`), em todos os caminhos:

- Criança **só veste peça marcada `"infantil": true`** no `catalogo.json`, ou um dos penteados simples de `cabelos_infantis`, no `.tres` da base. Peça de adulto nunca entra, nem como quebra-galho. Adulto também não veste peça infantil.
- Não aceita perfil, classe, etiqueta de personalidade e fama, `formas`, `altura`, emblema, profissão de adulto, nem item que não seja `"infantil": true`, mesmo escrito à mão. O que sai de um arquivo editado vai para `guardado.adulto`.
- Vale ao **sortear**, no **lote** (`"idade": "crianca"` no pedido; recusa perfil), nas **variações**, na **família**, no **DNA**, no **arquivo editado à mão** e no **modo conversa**, no **histórico e nos favoritos**, ao **montar**, nas **fotos** e na **edição na tela**. Tirar à mão uma peça que faz falta põe outra na hora.
- Criança não é pai nem mãe.

**Sorteio:** roupa completa, cores alegres (`paletas_infantis`, no `.tres` da base; sem grisalho) e ficha própria: em `profissao` vai um **afazer** ("cuida das galinhas"), de `afazeres_de_crianca` no `fichas/banco.tres`, com `frases_de_crianca`. Usa as peças do catálogo `infantil_desde_catalogo` da base em diante (7 no VRoid, 16 na própria). O sorteio de adultos nunca dá criança por conta própria: é preciso pedir (caixa **Criança** na aba NPC e na Família, **Crianças** na aba Lote).

**Sem roupa infantil no catálogo** (pasta de personagens antiga), a opção aparece desligada, com a explicação: `python ferramentas/blender/propria/gerar.py --so infantil` faz o corpo e as roupas da base própria (no boneco do VRoid, `ferramentas/blender/costura.py --infantis`).

## Expressões, olhar e poses

A receita guarda a **pose** e a **expressão padrão** do NPC (`pose`, `expressao`, `expressao_forca`). O que muda durante o jogo (rir de uma piada, olhar para o jogador, piscar) é **estado**, e vive no arquivo de execução, não na receita. Receita, semente e DNA antigos abrem e se desenham exatamente como antes (tem teste: sorteios e famílias dos catálogos 1, 3, 4, 5, 6 e 7 por impressão digital).

**Expressões** (`nucleo/expressoes.gd`) são dado: `*.expressoes.json` em `addons/fabrica_personagens/expressoes/` e em `res://expressoes` (muda nos ajustes do projeto; a do projeto vale mais que a do plugin com o mesmo id). Cada uma é um nome para um conjunto das 57 formas do rosto do VRoid (`Fcl_ALL_*`, `Fcl_BRW_*`, `Fcl_EYE_*`, `Fcl_MTH_*`, `Fcl_HA_*`), com o peso de cada forma na força 1. Criar outra não pede código:

```json
{
	"expressoes": [
		{ "id": "soneca", "nome": "Soneca", "nome_f": "Soneca", "ordem": 20, "peso": 0.3,
			"dica": "olhos quase fechados, boca relaxada",
			"formas": { "Fcl_EYE_Close": 0.8, "Fcl_MTH_Small": 0.3 },
			"olhar": [0, 8], "piscar": 0.2, "lagrima": 0.0, "crianca": true }
	]
}
```

`formas`: nome da forma → 0 a 1. `peso`: chance no sorteio (0 = nunca sai sozinha; `chorando` é 0). `olhar`: para onde os olhos ficam, em graus `[para a esquerda dele, para baixo]` (o triste olha um pouco para baixo). `piscar`: 1 = pisca normal, 0 = não pisca (quem ri de olho fechado). `lagrima`: acima de 0 aparecem duas gotas sob os olhos (só o `chorando` as usa). `crianca: false` tira a expressão da lista da criança (nenhuma das 8 do plugin é tirada). Todos os ids de forma são conferidos contra o modelo nos testes. Na força menor que 1 cada peso é multiplicado.

**Piscar.** O intervalo vai de 2,4 a 6,8 s, sorteado a cada vez a partir de uma semente por NPC: ninguém pisca junto, e o mesmo NPC pisca sempre igual. Uma piscada em cada cinco é dupla. Expressão com olho fechado (cansado, chorando) pisca menos, e quem ri de olho fechado não pisca; o piscar e o olho fechado da expressão somam sem passar de 1. As formas de rosto da A16 e da A18 (nariz, mandíbula...) ficam: o piscar só mexe no peso das expressões, nunca na malha (tem teste que compara a malha antes e depois).

**Olhar.** Os olhos giram até 26° para os lados e 16° para cima e para baixo; a cabeça acompanha 30% da volta e até 14° e 9°; um ponto atrás de quem olha (mais de 115°) faz o olhar voltar ao centro em vez de torcer o pescoço. Os ossos dos olhos do VRoid têm o repouso girado: o giro é sempre aplicado nos eixos do osso pai, senão a íris some. Se uma animação mexe na cabeça, o olhar soma por cima dela sem acumular quadro a quadro.

**Poses** (`nucleo/poses.gd`) são dado: `*.poses.json` em `addons/fabrica_personagens/poses/` e em `res://poses`. Cada pose é uma lista de ângulos de osso (graus, nos eixos do osso pai em repouso: x = esquerda do personagem, y = para cima, z = para a frente; nome com `*` vale para os dois lados e o direito é o espelho do esquerdo):

```json
{ "poses": [ { "id": "timido", "nome": "Tímido", "ordem": 4, "peso": 0.8, "dica": "ombros fechados, cabeça baixa",
	"dedos": 0.3, "crianca": true,
	"ossos": { "Head": [14, -4, 4], "*UpperArm": [-14, 3, -80], "*LowerArm": [0, -48, 0] } } ] }
```

Ficam de fora da pose: dedos (curvados de leve, a mão com item fecha sobre ele) e olhos. Em toda pose os **pés ficam retos no chão** e o corpo desce o que as pernas fizeram os pés subirem; os braços se **afastam até 24°** do corpo se roupa larga, peso, idade velha ou item pedem (a folga é medida contra a pele e a roupa do corpo). **Braços com item:** com item na mão o braço sobe um pouco e o item fica de pé, sem cruzar o corpo; item que pende (lanterna, bolsa) fica ao lado; escudo prende no antebraço. As 7 poses do plugin: natural, firme, altivo, tímido, cansado, relaxado e recatado; `firme` e `altivo` (peito aberto) não são de criança. Tirar a pose na aba ("Ver em T") volta ao T do VRM só na prévia. Animações e poses de acampamento são da etapa C1.

**Pose e expressão no sorteio** (`nucleo/postura.gd`), a partir do **catálogo 8**: cada pose e cada expressão tem um `peso` no arquivo, e as **etiquetas** de personalidade e fama o multiplicam, sem obrigar nada: no arquivo de etiquetas, `"posturas": { "firme": 2.5, "timido": 0.3 }` e `"expressoes": { "bravo": 4.0 }` (mesmo limite de 0,1 a 8 vezes das outras). O temido fica firme e bravo mais vezes, o humilde tímido ou recatado, o famoso feliz, o desleixado largado; mas todos continuam podendo sair com qualquer uma. A força da expressão sorteada vai de 0,6 a 1 (neutro, 1). Os números não saem do gerador do sorteio de peças: nada mais do NPC muda. Pose e expressão **travadas** (`travas`: `"pose"`, `"expressao"`) não mudam ao sortear. Criança sorteia só entre as comuns. Catálogo 7 ou menor não ganha pose nem expressão (a prévia mostra natural e neutro). Receita feita à mão com `pose` ou `expressao` que o plugin não conhece abre sem erro e usa a natural e o neutro.

**Criança:** usa as expressões e poses comuns, sem arma, pela mesma trava (`nucleo/trava_crianca.gd`): pose ou expressão de adulto escrita à mão numa criança vai para `guardado.adulto`. A **pose é de cada idade**: ao virar criança a pose do adulto fica guardada e a criança começa na natural; ao crescer, volta. A expressão fica.

**Na aba Expressão** (à esquerda, ao lado de Corpo): expressão e força (o slider arrastado é um passo só do Ctrl+Z), pose, cadeado de cada uma, **Ver em T** (só a prévia), para onde olha (frente, câmera, esquerda, direita, cima, baixo) e **Piscar e olhar andando** (só a prévia; desligado, ela não gasta nada), e os botões de retrato. Tudo passa pelo Ctrl+Z; trocar a pose ou a expressão não remonta o NPC. A prévia da aba já mostra a pose natural, não mais o T.

**Retratos** (`painel/retratos.gd`, `Retratos.gerar`): PNG com **fundo transparente** e o **mesmo enquadramento para todos**: o quadro mostra 2,6 alturas de cabeça (medidas no rosto de cada um), com os olhos sempre na mesma linha, então criança, adulto alto e quem usa chapéu saem com o rosto do mesmo tamanho. **Retrato de ficha** faz o da pose e da expressão do NPC; **Todas as expressões** faz um PNG por expressão (as de criança, se for criança) mais uma folha. Outras etapas (a A22 gera os retratos dos NPCs prontos) chamam:

```gdscript
var estudio := EstudioFotos.new()   # painel/estudio_fotos.gd; precisa de tela (não funciona em --headless)
add_child(estudio)
var retratos: Dictionary = await Retratos.gerar(estudio, montador, receita, Retratos.TODAS)   # id da expressão -> Image RGBA, 512 x 640
Retratos.salvar(retratos, "res://dialogos/retratos", "ana")   # ana_neutro.png, ana_feliz.png...
```

Sem o terceiro argumento de expressões, sai só a da receita; com uma lista (`PackedStringArray(["neutro", "bravo"])`), só essas. O personagem precisa estar na árvore para posar (o estúdio cuida).

**No jogo, sem o plugin e sem o VRoid Studio:** `addons/fabrica_personagens/execucao/rosto_vivo.gd` é um arquivo só, sem dependência de nenhum outro do plugin. Copie-o (e o `basicas.expressoes.json`, se quiser as expressões prontas) para o jogo:

```gdscript
const RostoVivo := preload("res://rosto_vivo.gd")
var rosto := RostoVivo.para(modelo, RostoVivo.ler_expressoes(["res://dados/basicas.expressoes.json"]), semente_do_npc)
rosto.expressao("feliz", 0.7)            # troca (0,2 s de transição; o terceiro argumento muda isso)
rosto.olhar_para(jogador.global_position) # olhos e um pouco da cabeça, com limite
rosto.parar_de_olhar()
rosto.piscar()                            # piscar agora
rosto.passo_a_cada = 4                    # NPC longe da câmera atualiza a cada 4 quadros
rosto.ativo = false                       # desliga: zero custo
```

**Custo medido** por NPC e por quadro (GDScript, nos testes; `testes/testes_expressao.gd`): parado, **0,6 µs**; piscando, 8 µs (uma piscada dura uns 11 quadros, a cada 2,4 a 6,8 s); olhando para um ponto, 5 µs; trocando de expressão, 14 µs (só nos poucos quadros da troca). Para o A32 (12 personagens e 120 monstros, 132 no total): parados, **0,08 ms por quadro**; todos olhando ao mesmo tempo, 0,7 ms; na prática bem menos, porque quase ninguém pisca no mesmo quadro. O custo de GPU de mexer em forma de rosto não entra nessa conta: monstro sem rosto do VRoid não usa o rosto vivo, e `passo_a_cada` e `ativo` cortam o resto. Montar e posar na prévia custa a mais: a pose gasta de ~10 ms (corpo normal) até ~60 ms (roupa larga, peso ou item pedindo o afastamento dos braços) por remontagem.

## Camadas e marcas

Desenhos por cima da pele e da roupa. São duas coisas separadas:

- **Camada** é de quem a pessoa é (tatuagem, bordado, barba, rugas, maquiagem, sardas, pintas) e fica na **receita**, em `decalques`.
- **Marca** é do momento (sujeira, desgaste, cicatriz, ferido, choro, caído, luto, festa), muda durante o jogo e fica no **estado**, nunca na receita.

```json
"decalques": [
	{ "desenho": "tatuagem_ramo", "lugar": "antebraco_e", "tamanho": 1.2, "x": 0.5, "y": -1, "angulo": 10, "cor": "#30384a", "forca": 0.9 },
	{ "desenho": "bordado_flores" }
]
```

Só `desenho` é obrigatório. `lugar` vazio usa o primeiro do desenho; `x` e `y` em centímetros (no braço, `y` vai para a mão); `tamanho` 1 = como foi desenhado; `angulo` em graus; `forca` de 0 a 1; `espelhar` vira de lado; `cor` e `cor_2` vazias = a que se lê bem naquela pele ou pano; `sobre` (`"pele"` ou `"roupa"`) troca onde ele fica. `"sorteada": true` marca as que o sorteio pôs, as únicas que ele troca. Até 12 por NPC. Desenho ou lugar que não existe vira aviso e o NPC abre assim mesmo.

**Desenhos do plugin** (`desenhos/basicos.desenhos.json`, feitos por `ferramentas/desenhos/gerar_desenhos.py`):

| Tipo | Ids |
|---|---|
| tatuagem | `tatuagem_lua`, `tatuagem_ramo`, `tatuagem_ondas`, `tatuagem_sol`, `tatuagem_sinais`, `tatuagem_bracelete` (só nos braços), `tatuagem_pena` |
| bordado | `bordado_flores`, `bordado_folhas`, `bordado_grega`, `bordado_losangos` (na barra; os três últimos também em `punhos`; losangos também em `frente`), `bordado_ramalhete`, `bordado_estrela` (no peito) |
| barba | `barba_curta`, `barba_cheia`, `barba_por_fazer`, `barba_bigode`, `barba_cavanhaque`, `barba_costeletas`; sem `cor`, pega a do cabelo |
| rugas | `rugas_leves`, `rugas_de_idade`, `rugas_da_testa`, `rugas_olheiras` |
| maquiagem | `maquiagem_leve`, `maquiagem_de_festa`, `maquiagem_batom`, `maquiagem_blush`, `maquiagem_sombra`, `maquiagem_delineado` |
| sardas | `sardas_leves`, `sardas_fortes` (criança pode) |
| pintas | `pinta` (escolhe o lugar), `pintas_tres` (criança pode) |

**Lugares:** `pescoco`, `peito`, `peito_e`, `peito_d`, `barriga`, `costas`; `ombro_`, `braco_`, `antebraco_`, `mao_`, `coxa_`, `joelho_` e `canela_` com `e` (esquerdo do NPC) ou `d`; e, só para roupa, `barra`, `punhos`, `frente` e `perto_do_chao`, que dão a volta sozinhos. `barra` e `frente` precisam de vestido ou peça de cima (macacão não tem). **No rosto**, só na base própria: `rosto_todo`, `testa`, `olhos`, `nariz`, `boca`, `queixo`, e `sobrancelha_`, `canto_do_olho_`, `bochecha_` e `canto_da_boca_` com `e` ou `d`. Desenho de rosto só fica no lugar dele, bordado não vai no rosto, e tatuagem e cicatriz entram menores (a aba já desliga o que não serve).

**O seu desenho:** ponha um **PNG com fundo transparente** em `res://desenhos` (nome só com letras minúsculas sem acento, números e `_`) e clique em **Reler desenhos** na aba. Para o NPC poder sair para entrega, o `.json` ao lado do PNG precisa dizer `"origem"` (de quem é o desenho). Limites: 8 a 1024 pontos de lado e 2 MB. O que não serve aparece na aba com o motivo. Só PNG é aberto. Para dizer mais, um `.json` de mesmo nome ao lado: `{"nome": "Brasão da vila", "tipo": "bordado", "tamanho_cm": 6, "lugares": ["costas"], "tingir": true}` (`tipo` é `tatuagem` ou `bordado`; `tingir` deixa a cor da camada pintar o desenho). Desenho do projeto não entra no sorteio nem em criança.

**Marcas** (`marcas/basicas.marcas.json`; as do projeto vão em `res://marcas/*.marcas.json`), no `.estado.json`:

```json
"marcas": { "sujeira": { "intensidade": 0.6 }, "cicatriz": { "intensidade": 1, "lugar": "antebraco_d" }, "desgaste": 0.4 }
```

`luto` e `festa` (recolorem a roupa e põem faixa ou guirlanda; uma tira a outra), `cicatriz` e `cicatriz_costurada` (com `lugar`, no corpo ou no rosto), `desgaste`, `ferido` (faixas e curativos, sem sangue), `sujeira`, `choro` (rastro de lágrima, com a expressão triste), `caido` (deita o corpo). A intensidade vai de 0 a 1 e algumas partes só aparecem a partir de certo ponto (os remendos do desgaste, por exemplo). No plugin: `EstadoNpc.marcar(id, intensidade, lugar, crianca)`.

**Criança:** de camada, só sardas e pintas; nenhuma tatuagem, bordado de adulto, barba, ruga nem maquiagem. E só as marcas que têm o bloco `"crianca"`: luto, festa, ferido (dois curativos) e sujeira leve. A trava vale na receita, no arquivo escrito à mão, no DNA, no sorteio, na família, no estado e também no arquivo que o jogo leva.

**No sorteio**, a partir do **catálogo 9**: no máximo uma tatuagem e um bordado. A chance está em `chances` do arquivo de desenhos (12% e 22%), o perfil pode trocá-la (`camadas = {"tatuagem": 0.4}` no `.tres`) e a idade e as etiquetas pesam (`"camadas": {"tatuagem": 2.2}` na etiqueta). Os números são próprios: nada mais do NPC muda. A trava `"camadas"` segura todas. Os desenhos do rosto entram no **catálogo 17**, no máximo um de cada tipo: barba em 45% dos homens (mulher não), maquiagem em 28% das mulheres (homem não), sardas e pintas em 10%, rugas quase sempre no velho e raras no adulto (`chances_por_idade` e `chances_por_sexo`; `idades` no desenho diz em quais ele sai). À mão, vale tudo em qualquer adulto. Criança não sorteia nenhuma.

**No jogo, sem o plugin:** copie `execucao/marcas_vivas.gd` e `execucao/camadas.gdshaderinc` (na mesma pasta) e o `.json` único que `Desenhos.do_projeto().para_o_jogo(caminho)` escreve (os PNG já vão dentro). O modelo leva os metadados `camadas_mapa` e `camadas`; antes de gravá-lo, chame `Camadas.preparar_para_o_jogo(personagem, perfil)`. As malhas precisam sair com o `CUSTOM0`.

```gdscript
const MarcasVivas := preload("res://npc/marcas_vivas.gd")
var marcas = MarcasVivas.para(modelo, MarcasVivas.ler(["res://npc/desenhos_e_marcas.json"]))
marcas.por_estado(estado.get("marcas", {}))
marcas.marcar("sujeira", 0.6)
```

Custo medido (sem janela, neste PC): nada por quadro; trocar uma marca para o jogo por 2 a 3 ms e desenha a textura em uns 15 ms num fio à parte (outro décimo de ms para entregá-la). Nenhuma malha nem material a mais. Memória: cada parte pintada (pele, roupa) usa uma textura de 1024 × 1024 (uns 5,3 MB; com `escala` 0.5, 1,3 MB) e o rosto, uma de 1024 × 768 (uns 4 MB), dividida entre NPCs com os mesmos desenhos; mais 12 bytes por ponto da malha.

**O que é da base, e não do código:** `arquivo_camadas` no `.tres` da base aponta um `.json` (`bases/propria.camadas.json`, `bases/vroid.camadas.json`) com os nomes de material de cada parte, os ossos, as medidas, os lugares e onde o desenho entra no shader. Base nova = outro `.json`. Shader próprio: três linhas, escritas no começo do `camadas.gdshaderinc`; shader de fora: a lista `shader.trocas`.

**O rosto (bloco `rosto` do `.json` da base):** cada feição tem boca, nariz e olhos num lugar. Para um desenho só servir a todas, e à criança, o bloco guarda a altura e a largura de 8 pontos em cada feição (queixo, boca, nariz, pálpebra de baixo, olho, pálpebra de cima, sobrancelha, testa), e o plugin leva cada ponto da pele ao lugar dele no rosto padrão (a feição 101 da mulher). Quem mede e escreve é `ferramentas/blender/propria/medir_papel_do_rosto.py`. **Feição nova ou mudada: rodar de novo**; sem as medidas ela fica sem desenho no rosto, e o teste acusa. O rosto do VRoid não tem essas medidas, então nele nada disso aparece.

**Limites:** a barba é pintada, sem volume: de perfil não passa do queixo. Franja comprida esconde as linhas da testa. No boneco do VRoid, o desenho nas pernas sai esticado (na base própria, não: há uma área por perna).

## Módulos

Por cima da aparência, cada NPC pode ter módulos: listas de campos que você escolhe, importa ou cria. Um módulo é só dado, num `.modulo.json`:

```json
{
	"formato": "fabrica_modulo",
	"formato_versao": 1,
	"id": "fama",
	"nome": "Fama",
	"descricao": "O que o povo acha dele",
	"versao": 1,
	"campos": [
		{ "id": "apelido", "nome": "Apelido", "tipo": "texto", "opcoes": ["O Justo", "Mão Leve"] },
		{ "id": "pontos", "nome": "Pontos", "tipo": "numero", "minimo": -10, "maximo": 10 }
	]
}
```

- **Tipos:** `texto`, `texto_longo`, `numero` (com `minimo` e `maximo`, se quiser), `sim_nao` e `lista` (de textos). Todo campo aceita `dica`.
- **Sempre livre:** `opcoes` são sugestões, e qualquer outro texto vale. Além disso, todo módulo aceita `livres` em cada NPC: um nome e um texto inventados na hora.
- **Onde ficam:** os do projeto em `res://modulos` (muda nos ajustes do projeto) e dois de exemplo em `addons/fabrica_personagens/modulos/`: **Vida** (família, sonho, medo, perda, segredo, fala) e **Equipamento** (cabeça topo, meio e baixo, armadura, botas, capa, duas mãos, dois acessórios). São arquivos comuns, sem nada especial no código. Um do projeto com o mesmo `id` vale no lugar do exemplo.
- **Itens na prévia:** a base diz que campos podem ter item (`campos_com_item`: `"equipamento/mao_direita"` → ponto) e onde ficam os pontos fixos do corpo (`pontos_de_encaixe`: mãos, antebraços, costas, cintura dos dois lados e cabeça; osso, posição em metros, para onde vai a ponta e para onde vai a face). O item é procurado pelo nome dentro do texto do campo ("Espada velha do avô" é a espada); o que não for achado continua só anotado.
	- **Arquivo de item** (`*.itens.json`, em `addons/fabrica_personagens/itens/` e em `res://itens`, que vale mais): `id`, `nome`, `nomes` (outros nomes) e `partes`, com formas simples: `caixa` (`tamanho`), `torno` (`secoes`: altura, largura e espessura; `lados`), `tubo` (`pontos`, `raio`), `chapa` (`contorno`, `espessura`) e `casca` (`linhas`, `curva`), todas com `cor`, `posicao` e `giro`. A origem é onde a mão segura, +Y a ponta e +Z a frente. `ajustes` muda a posição num ponto (a espada na cintura aponta para baixo), `segurar: false` deixa a mão aberta e `infantil: true` libera para criança. Em vez de `partes`, `peca` veste uma peça do catálogo quando o encaixe dela está livre (elmo, capuz, chapéu).
	- **No jogo:** `Itens.no_osso(base, esqueleto, ponto)` dá o lugar do ponto visto do osso, para prender o modelo do jogo num `BoneAttachment3D`; ou copie os números da base.
- **Importar:** o arquivo é lido como texto JSON, nunca com `load()`, e nada nele é executado. Limites: 256 KB, 200 campos, 500 opções por campo. Fora do formato, ele é recusado com o motivo. Módulo com `id` repetido só entra se você mandar substituir.
- **Nada se perde:** módulo que não está instalado, de versão mais nova ou num formato estranho fica na receita como veio. Trocar ou apagar a definição não apaga o que os NPCs têm. A `versao` sobe sozinha quando um módulo muda. Número com mais de 15 algarismos: guarde como texto.
- **Sorteio:** só preenche os campos de item que o perfil pede (veja **Itens e emblema no sorteio**), e nunca por cima do que você escreveu. Na aba **Módulos** esses campos têm um cadeado cada.

**Na aba Personagens:**

- **Escolher os módulos do NPC** (aba **Módulos**, à esquerda): em "Acrescentar módulo..." escolha um e aperte **Usar**; cada módulo vira uma seção com os campos dele. Escreva o que quiser: "Ideias" só preenche a caixa, e qualquer outro texto vale. Todo módulo tem **campos livres** ("novo campo livre" + texto + Acrescentar). **Tirar** o módulo pergunta antes se houver valores, avisa quantos saíram da receita, e Ctrl+Z traz tudo de volta. Módulos não instalados, de versão mais nova ou em formato estranho aparecem como tais, só para leitura, e ficam como estão ao salvar. Fora os itens da prévia, isto não muda aparência, semente nem travas (o código DNA só fica maior).
- **Criar, copiar, importar e apagar módulos** (aba **Criar módulos**, à direita): **Novo** começa em branco; **Copiar** faz uma cópia do aberto para mudar (os de exemplo só abrem para leitura: copie e mude a cópia); em cada campo mude nome, tipo, dica, sugestões (uma por linha), mínimo e máximo (número), ▲ ▼ para reordenar e ✕ para tirar; **Adicionar campo** põe no fim. Tudo vai para o Ctrl+Z da aba, e **Salvar módulo** grava o arquivo em `res://modulos` (o id sai do nome na primeira vez e não muda mais; a versão sobe sozinha). **Importar...** lê um `.modulo.json`: se o id já existe, a tela pergunta antes de substituir, e erro de arquivo aparece em texto claro. **Exportar...** grava o módulo salvo. **Apagar** pergunta antes e só apaga o arquivo do módulo.
- **O que fica guardado:** tirar um campo de um módulo não apaga o que os NPCs já escreveram nele: o valor continua na receita, e a aba Módulos mostra "o módulo não tem mais estes campos" com um botão **Tirar do NPC** (Ctrl+Z traz de volta). Mudar o tipo de um campo também não mexe nos valores; o que não servir ao tipo novo é avisado.
- Os textos dos módulos (nome, dica, sugestões) são de terceiros: aparecem sempre como texto simples, nunca como formatação.

**No código:** `nucleo/biblioteca_modulos.gd` lista, cria, salva, importa, exporta e apaga; `nucleo/definicao_modulo.gd` é um módulo; `nucleo/valores_modulos.gd` lê e escreve em `receita.modulos` (`definir`, `definir_livre`, `valor`, `conferir`, `situacao`, `orfaos`). As telas são `painel/modulos_painel.gd` (criar e importar) e `painel/modulos_do_npc.gd` (os módulos de cada NPC); nenhuma sabe de módulo nenhum em especial.

## Estado

O que muda durante o jogo não vai na receita. Fica num estado, ligado ao NPC pelo `id`: um `<id>.estado.json` ou um pedaço do save do jogo. Ele guarda módulos no mesmo formato, só com o que mudou:

```json
{
	"formato": "fabrica_estado",
	"versao": 1,
	"npc": "npc_4f1c09a27be35d80",
	"modulos": { "equipamento": { "versao": 1, "campos": { "mao_direita": "machado", "botas": "" } } }
}
```

O valor do estado vale mais que o da receita, e o vazio diz que o NPC perdeu o que tinha. A expressão e o olhar do momento também são estado: o jogo os dá ao `RostoVivo` (veja **Expressões, olhar e poses**) e não precisa gravá-los na receita. No plugin: `nucleo/estado_npc.gd` (`do_npc`, `definir`, `salvar`, `carregar`, `modulos_atuais`). Cicatriz, sujeira, desgaste, ferido, caído, luto e festa ficam em `marcas` (veja **Camadas e marcas**).

**No jogo, sem o plugin,** receita, módulos e estado são JSON comum:

```gdscript
var npc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://npcs/ana.npc.json"))
var estado: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://npcs/%s.estado.json" % npc["id"]))
var na_mao: String = npc["modulos"]["equipamento"]["campos"].get("mao_direita", "")
na_mao = estado["modulos"].get("equipamento", {}).get("campos", {}).get("mao_direita", na_mao)
```

## NPC assado

Assar é transformar a receita numa cena pronta (`.scn`), que o jogo abre sem o plugin, sem o VRoid e sem montar peça nenhuma. O código é `nucleo/assador.gd`. Mudar a receita e assar de novo mantém o id e o caminho; a mesma receita dá os mesmos arquivos.

**Como assar**

- Na aba **NPC**, botão **Assar**; na aba **Lote**, marque e use **Assar marcados** (com progresso e cancelar). O que não passa aparece numa janela, com o porquê.
- Pelo terminal, na pasta do projeto, sem abrir o editor:

```
godot --headless --path . --script ferramentas/godot/assar.gd -- receitas/ana.npc.json receitas/beto.npc.json
```

| Opção (depois do `--`) | O que faz |
|---|---|
| `--teste` | aceita base que não serve para entrega (o VRoid) e faz um **boneco de teste** |
| `--pasta=res://npcs` | onde gravar; tem de ser dentro do projeto |
| `--pacote=C:/meu_jogo` | copia para lá tudo o que o jogo recebe. NPC que já estava lá continua |
| `--limpar` | apaga malhas e texturas que nenhum NPC da pasta usa mais |
| `--sem-conferir` | não procura peça de roupa atravessando peça ([conferência de roupa](#conferência-de-roupa)) |

Saída 0 = saiu tudo; 1 = algum não saiu; 2 = pedido errado. O texto diz o porquê. Sem `--headless`, abre uma janela por alguns segundos e faz também os retratos.

**Só vai para um jogo o que passa na conferência de origem** ([como funciona](ORIGEM_ASSETS.md#a-conferência)): a base precisa de `entrega = true` no `.tres`, e hoje só a [própria](#base-própria) tem. As outras viram boneco de teste: arquivos `.teste.scn`, numa pasta comum à parte, com `estoque.teste.json`, que nenhum pacote de entrega leva.

**O que sai** (pasta em Projeto > Configurações do Projeto > Fabrica Personagens, padrão `res://npcs`; fora do git)

```
npcs/
	estoque.json                    lista de todos: id, cena, nome, perfil, sexo, idade, região, etiquetas, trajes, retratos
	ana_npc_4f1c.../                a pasta é achada pelo id: mudar o nome do NPC não muda o caminho
		ana.scn                     a cena
		ana.npc.json, ana.ficha.json   a receita; a ficha com os módulos, para o jogo ler sem abrir a cena
		trajes/festa.scn
		retratos/ana_feliz.png ...
	_comum/                         malhas, texturas, shaders e itens, uma vez só para todos os NPCs
```

O jogo recebe isso, a pasta `addons/fabrica_personagens/execucao/`, os shaders do MToon e o `CREDITOS.txt` (as licenças MIT têm de aparecer no jogo). O `--pacote` junta tudo. Não mude a pasta `npcs` de lugar no jogo: as cenas guardam o caminho.

**No jogo**, só estas funções (`execucao/npc.gd`). Os nomes não mudam quando o plugin mudar a cena por dentro. As que podem não dar certo devolvem o porquê em texto; `""` = deu certo.

```gdscript
const Npc := preload("res://addons/fabrica_personagens/execucao/npc.gd")

var ana := Npc.por(self, "res://npcs/ana_npc_4f1c.../ana.scn", $Banca.global_transform) as Npc
ana.expressao("feliz", 0.7)
ana.vestir("festa")
ana.usar_animador($AnimationPlayer)
```

| Função | O que faz |
|---|---|
| `Npc.por(pai, cena, onde)` | põe o NPC na cena; `cena` é o caminho ou a PackedScene. Null se não for um NPC |
| `expressao(id, forca, transicao)`, `expressoes()` | muda a expressão; as que ele tem |
| `piscar()` | pisca agora; sozinho já pisca de tempos em tempos |
| `olhar_para(ponto)`, `parar_de_olhar()` | olhos e cabeça seguem um ponto do mundo |
| `marcar(id, intensidade, opcoes)`, `tirar_marca(id)`, `marcas()` | cicatriz, sujeira, ferido, caído, luto, festa (veja **Camadas e marcas**) |
| `trajes()`, `traje()`, `vestir(id)`, `vestir_ja(id)` | troca a roupa por outra já assada (`""` = a de sempre). `vestir` lê em segundo plano e avisa no sinal `vestiu(traje)`; `vestir_ja` espera. Rosto, itens, marcas e animação continuam |
| `lugares_de_item()`, `itens()`, `por_item(lugar, item)`, `tirar_item(lugar)` | o que ele carrega. `item` é o id ou um texto ("espada velha"). O braço acompanha, e o módulo de equipamento também |
| `ficha()`, `id()`, `e_crianca()`, `retrato(expressao)` | quem ele é |
| `modulos()`, `mudar_modulo(modulo, campo, valor)` | os módulos como estão agora: receita mais o que mudou |
| `estado()`, `por_estado(e)`, `salvar_estado(pasta)`, `carregar_estado(pasta)` | o que mudou no jogo, no formato de **Estado**, mais `traje`. Estado vazio volta a como saiu da fábrica |
| `esqueleto()`, `usar_animador(mixer)` | o Skeleton3D, com ossos no nome do humanoide do Godot (o nó é o mesmo depois de trocar de roupa); quem toca as animações do corpo, para o NPC as poupar de longe. As trilhas apontam para `Modelo/GeneralSkeleton:<osso>`, a partir do NPC |
| `poupar_de_longe` | `false` = faz tudo em qualquer distância (cena de conversa) |

**Longe da câmera** o NPC gasta menos: a partir de 12 m, animação, rosto e balanço andam juntos, 30 vezes por segundo; de 25 m, sem balanço nem piscar, 15 vezes; de 45 m, 6. As faixas são dado: `execucao/distancias.json`, ou `Npc.distancias` em jogo. Sem `usar_animador`, a animação do corpo não é poupada.

**NPC novo durante a partida** sai do estoque já assado, carregado em segundo plano:

```gdscript
const Estoque := preload("res://addons/fabrica_personagens/execucao/estoque.gd")

var estoque := Estoque.abrir("res://npcs/estoque.json")
add_child(estoque)
estoque.chegou.connect(func(id: String, npc: Node3D) -> void: praca.add_child(npc))
estoque.pedir({"perfil": "campones", "idade": ["adulto", "velho"], "etiquetas": ["leal"]}, semente)
```

`pedir` sorteia com a semente entre os que servem e não estão em uso, e devolve o id (`""` = ninguém). `devolver(id)` libera quem foi embora; `em_uso()` e `marcar_em_uso(ids)` vão e voltam do save; `pedir_este(id)` traz um certo; `disponiveis(filtro)` só lista.

**Criança** assada segue a mesma trava, também durante o jogo: só traje infantil completo, e só item, marca e expressão de criança, mesmo que o pedido venha de um estado mexido à mão.

### Conferência de roupa

Ao assar um NPC de entrega, a fábrica procura **peça atravessando peça** no corpo dele e avisa (`nucleo/conferencia_de_roupa.gd`). É só aviso: o NPC sai do mesmo jeito, e os arquivos dele são os mesmos com ou sem a conferência. Boneco de teste só é conferido com a opção `"conferir_roupa": true` do assador.

- **Poses:** a da receita, andando, sentado e de braços para cima (`conferencia/aperto.poses.json`; outra pose não pede código). Cada traje é conferido.
- **A regra:** o que está tapado por outra camada no corpo sem formas, em repouso, tem de continuar tapado. Se aparece na pose, logo à frente da camada que o tapava, furou. Peças da mesma cor não contam. Pele logo à frente de roupa rente conta sempre.
- **Lasca pequena não avisa:** até 1,5 cm² (3 sentado, 6 de braços para cima; `lasca_cm2` no arquivo das poses) ou menos de 1 mm de altura.
- **Fotos** (só sem `--headless`): `fotos_npcs/conferencia/`, uma tira por roupa, com as quatro poses e dois closes com um anel no lugar do defeito, e folhas com 20 roupas cada. Não vão para a pasta do NPC nem para o pacote.
- **Tempo:** cerca de 1 s por roupa.

```
godot --path . --script ferramentas/godot/conferir.gd -- receitas/ana.npc.json
godot --path . --script ferramentas/godot/conferir.gd -- npcs
```

O `conferir.gd` confere sem assar: uma ou mais receitas, ou todos os NPCs de uma pasta. Saída 0 = nada atravessa; 1 = há o que olhar; 2 = pedido errado. Ele monta com as peças de hoje: NPC assado antes de uma peça mudar só fica igual se for assado de novo.

**O que ela não vê:** cabelo, rosto, emblema e itens (arma, bolsa); outras poses e as animações do jogo; pano que já nasce furando outro no corpo sem formas; peça que fica longe do corpo ou entorta sem furar.

## Converter receita antiga

Receita com `base` `vroid_*` abre como sempre, mas não vira NPC de jogo. O conversor a passa para a base própria (`nucleo/conversor_de_receita.gd`; a tabela das peças é `bases/vroid.conversao.json`, e trocar um par não pede código).

```
godot --headless --path . --script ferramentas/godot/converter.gd -- receitas            (só mostra)
godot --headless --path . --script ferramentas/godot/converter.gd -- receitas --gravar   (grava)
```

- **Fica igual:** `id`, ficha, parentesco, perfil, região, idade, altura, etiquetas, módulos, itens, emblema, camadas, pose, expressão, travas do que continua existindo e as cores da pessoa. Peça nossa que já existia (armadura, colete, hábito, infantis) é a mesma.
- **Muda, com uma linha de aviso cada:** peça do VRoid vira a nossa mais parecida, com a cor que se via; rosto e olhos, que lá vinham no corpo, entram como `rosto_f101` ou `rosto_m102` e olho amendoado; forma fora do limite da base nova é presa; conjunto vira peças soltas.
- **O que não tem par sai, com aviso.** Nada se troca calado.
- **`catalogo`** passa a ser o de hoje: a semente antiga não recria mais a pessoa, e a receita, sim.
- **Com `--gravar`,** a receita de antes fica em `_antigas/`, ao lado, e as cidades em que o NPC mora são postas em dia. Rodar de novo não faz nada: a receita já é da base própria.
- **Precisa das peças das duas bases** no PC. Sem as do VRoid, a criança perde a roupa que tinha e ganha outra infantil completa, com aviso.
- **Depois:** `conferir.gd` na receita, e assar de novo o NPC que já estava assado.

Saída 0 = deu certo; 1 = alguma receita não foi convertida; 2 = pedido errado.

## Base própria

Bases `propria_feminino` e `propria_masculino` (BP1.3), as que a aba e o `pedir.gd` usam primeiro. As do VRoid ficam no fim da lista e servem só de boneco de teste. O arquivo da base (`bases/*.tres`, campos explicados em `nucleo/perfil_de_base.gd`) diz tudo o que é dela:

| Campo | O que faz |
|---|---|
| `entrega = true` | o NPC pode ir para um jogo, se passar na conferência |
| `ordem` | lugar na lista: menor vem primeiro |
| `encaixe_do_rosto`, `pecas_fixas` | o rosto é uma peça; e **ninguém sai sem roupa**: encaixe vazio ou peça que não existe vira a daqui, com aviso |
| `encaixe_dos_olhos` | o tipo de olho é uma peça **sem malha** (`olhos_f101` a `104`, `olhos_m101` a `104`): liga uma forma no rosto e troca a íris. Receita sem ela fica com o olho que veio no rosto |
| `pecas_iniciais` | com que rosto e olhos uma receita **nova** começa na aba. As `pecas_fixas` não mudam, porque receita antiga conta com elas |
| `ate_catalogo` | última versão do catálogo em que o sorteio usa a peça. O `rosto_m101` sai do sorteio no 11, e os cabelos `f101`, `f102` e `m101`, no 12; seguem na aba e nas receitas antigas |
| `desde_catalogo` | o contrário do `ate_catalogo`: primeira versão do catálogo em que o sorteio usa a peça. À mão, na aba e nas receitas, ela vale desde que existe. As 24 peças costuradas e as do povo entram no 15 |
| `nao_combinam` | pares que o sorteio, as variações e o pedido nunca juntam (saia longa por cima do corpete com saia; faixa por cima de cinto), e uma peça só sai se deixar opção para o resto do traje. À mão, é livre |
| `trajes` | a roupa de quem não tem perfil (o morador): cada traje diz os encaixes, o peso e as peças; `ate_catalogo` e `desde_catalogo` valem como nos perfis |
| `pintura = "direta"`, `nome_na_paleta` | a cor da receita é a cor que se vê, e a sombra sai dela. Alvos novos: `blusa`, `couro` (corpete, cinto e bota) e `calca` |
| `sem_sombra_projetada` | a pele não recebe sombra de outra peça: rosto, pescoço e mãos ficam da mesma cor em qualquer luz |
| `limites_de_soma` | só no sorteio: músculo alto segura o busto e peso alto segura a barriga. Na mão, é livre |
| `rosto` | formas de piscar, limite do olhar (17° e 11°), lágrima e arquivo de expressões. Vazio = as regras do VRoid |
| `molas_do_jogo` | o cabelo comprido balança com as nossas molas também na aba |
| `folga_do_ombro`, `altura_da_cabeca`, `altura_m` | braço junto do corpo, retrato e pedido em metros |

Peça nova: gerar ([README](../ferramentas/blender/propria/README.md)), pôr no catálogo (`ferramentas/godot/registrar_catalogo.gd`), tirar a miniatura (`ferramentas/godot/previas.gd`), dar as tags em `pedidos/palavras.pedidos.json`. O número vai de 101 em diante.

**Feições e olhos (BP2.1, catálogo 11):** cada sexo sorteia 5 feições (`pecas.rosto`) e 4 tipos de olho (`pecas.olhos`), que combinam à vontade: 20 rostos por sexo antes dos traços e das cores. Filho puxa o tipo de olho de um dos pais. Receita e semente do catálogo 10 ou anterior dão o mesmo NPC de antes.

**Cabelos (BP2.2, catálogo 12):** 6 por sexo no sorteio (`cabelo_f103` a `f108`, `cabelo_m102` a `m107`; [quais são](PROPORCOES_ROSTO.md#cabelos-bp22)). Eles abrem e fecham com a largura do rosto: a peça de rosto diz no `catalogo.json` quanto a feição usa de cada traço (`largura`), e o montador soma isso ao que a receita pede. Os três de antes não se mexem, e receita e semente do catálogo 11 ou anterior dão o mesmo NPC.

| | 101 | 102 | 103 | 104 | 105 | 106 | 107 | 108 |
|---|---|---|---|---|---|---|---|---|
| Rosto, mulher | Serena (a de antes) | Delicada | Marcante | Redonda | Nobre | Alegre | Severa | |
| Rosto, homem | Simples (o de antes; só à mão) | Sereno | Bruto | Fino | Bonachão | Nobre | Jovial | Calejado |
| Olhos, os dois | Amendoado | Redondo | Puxado | Caído | | | | |

**Roupa costurada (BP2.3, catálogo 13):** 11 peças para a mulher e 13 para o homem (números 51 a 55): armadura, hábito e túnica, camisas, capuzes, chapéus e ombreiras. Três encaixes novos: `vestido` (tira `cima` e `baixo`), `cabeca` (aperta o cabelo por baixo) e `ombros`. Os itens de cabeça (chapéu de palha, chapéu de mago, capuz e elmo) vestem a peça. O sorteio as usa do catálogo 15 em diante, nos trajes dos perfis.

**Roupa sob roupa (A21):** no adulto, o montador não desenha o pedaço da calça ou da saia que a peça de `cima` tapa (`_mascaras/<de baixo>__sob__<de cima>.json`), para uma não furar a outra. Não é campo da receita: vale sozinho, e par sem arquivo fica inteiro.

**Roupas do povo (BP2.4, catálogo 14):** na mulher, saia longa (`baixo_f56`), vestido de vila (`vestido_f56`), casaco de comerciante (`cima_f56`), camisa e avental de couro (`cima_f53`), sapato com meia (`calcado_f102`) e faixa (`faixa_f101`); no homem, casaco (`cima_m56`), sapato (`calcado_m102`) e faixa (`faixa_m101`). Encaixe novo: `faixa`, na cintura, por cima da roupa. Cores: a saia longa e a faixa pegam `calca`; o sapato, `couro`; o vestido e o casaco, `roupa` (a gola, os punhos e o colete de dentro, `blusa`); a camisa do avental, `roupa`. Combinações conferidas em foto: a saia longa vai com o colete (`cima_f52`), o avental ou o casaco, e não com o corpete da vila, que já tem saia; a faixa vai com a roupa da vila e com o vestido, e não com o que já tem cinto (`cima_*52`, `53`, `54` e `56`); essas regras estão em `nao_combinam`.

**Perfis e moradores (BP2.5, catálogo 15):** cada um dos 24 perfis tem trajes próprios para a base própria (guarda de armadura, sacerdote de hábito, camponês de chapéu de palha, ferreiro e taverneiro de avental, nobre de casaco ou vestido), e o morador sem perfil ganha 7 trajes na mulher e 5 no homem. Sementes dos catálogos 14 e anteriores dão a mesma roupa de antes. O lote de 60 moradores sem dois parecidos está em `testes/testes_propria.gd` e nas fotos de `testes/foto_base_propria.gd -- <saida.png> moradores` (os trajes, um a um, no modo `trajes`).

**Criança (BP2.6, catálogo 16):** corpo infantil nosso (`corpo_infantil.vrm`, 1,23 m, uns 9 anos, com o rosto e as 20 expressões) e 23 roupas (71 a 74), pela mesma trava ([Criança](#criança)). Não tem nenhuma forma, feição nem tipo de olho para escolher: pedir uma forma não muda um ponto da malha (tem teste). Os penteados são `cabelos_infantis`, no `.tres`. Lote de crianças salvo com catálogo até 15 continua no boneco do VRoid; sementes de adulto não mudam.

**Desenhos do rosto (A20 parte 2, catálogo 17):** barba, rugas, maquiagem, sardas e pintas na receita, cicatriz e choro no estado ([Camadas e marcas](#camadas-e-marcas)). Nenhuma peça nova; sementes do catálogo 16 ou anterior dão o mesmo NPC.

**Ofícios, rostos e cabelos (BP2.8, catálogo 18):** 2 feições e 3 cabelos a mais por sexo ([quais são](PROPORCOES_ROSTO.md#mais-seis-bp28)) e as roupas que faltavam aos perfis. Sementes do catálogo 17 ou anterior dão o mesmo NPC. Encaixe novo: `maos`, que esconde a mão e entra por baixo da manga.

| Peça | O que é | Perfis |
|---|---|---|
| `vestido_f52` | túnica longa de maga | mago |
| `vestido_*53` | túnica escura de barra rasgada | necromante, invocador |
| `vestido_*54`, `vestido_*55` | vestes da Chama e da Maré | líderes e fiéis das duas |
| `vestido_f57` | vestido longo de festa | nobre; "roupa de festa" |
| `cima_*55` | casaco escuro de gola clara | agiota |
| `cima_*57` | uniforme de guarda: sobreveste sobre cota de malha | guarda |
| `cima_*58` | túnica curta de monge, com faixa | monge |
| `cima_*59` | camisa e avental manchado | alquimista |
| `cabeca_*56`, `cabeca_*57` | lenço no rosto; capuz com lenço | ladrão, assassino |
| `ombros_*52` | manto de folhas | druida |
| `calcado_*103`, `104`, `105` | bota baixa; bota de aço; sapato fino | arqueiro, ladrão e assassino; guerreiro; nobre |
| `maos_*101`, `102` | luvas de couro; manoplas | ofícios de mão e armas; guerreiro |

A bota de aço só sai com a armadura ou o uniforme de guarda, e o manto de folhas não vai com capuz nem com o casaco: está em `nao_combinam`. `cabelos_fora_do_jovem`, no `.tres` da base, diz que cabelos o sorteio não dá a jovem (o calvo). Do 18 em diante, roupa, blusa ou calça sorteada da cor da pele troca por outra da mesma paleta.

**Medidas do NPC assado:** 23.466 (mulher) e 23.794 (homem) triângulos, 9 superfícies e 9 materiais, 74 ossos e 7 molas com cabelo comprido, 55 ossos e nenhuma mola no homem. O boneco do VRoid vai de 37 a 57 mil triângulos, 15 a 16 materiais e 109 a 142 ossos sem contar os do balanço (189 com eles, e 38 molas, no que a A22 mediu).
