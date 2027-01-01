@tool
extends Resource
## Descreve uma base (corpo + peças) sem amarrar o plugin ao VRoid.
## Cada base é um .tres em addons/fabrica_personagens/bases/.

@export var id: String = ""
@export var nome: String = ""
## Origem da arte: vroid, quaternius, makehuman, propria.
@export var fonte: String = "vroid"
@export var estilo: String = "anime"
@export var sexo: String = "f"
## Um NPC desta base pode ir num jogo? Só a base própria pode; a do VRoid serve de boneco de teste.
@export var entrega: bool = false
## Ordem na lista de bases: a menor vem antes, e é a primeira do sexo que um NPC novo recebe. No empate, a ordem do arquivo.
@export var ordem: int = 100

@export_group("Arquivos")
## Pasta das peças, relativa à pasta de personagens (ajuste do projeto).
@export var pasta: String = ""
@export var arquivo_corpo: String = "corpo_careca.vrm"
@export var arquivo_catalogo: String = "catalogo.json"
@export var formato_peca: String = "{tipo}/{nome}.vrm"
@export var formato_previa: String = "_previas/{nome}.png"
## Quanto da pele a peça tapa (ferramentas/blender/mascaras.py).
@export var formato_mascara: String = "_mascaras/{nome}.json"

## Quanto cada ponto da peça anda em cada forma (ferramentas/blender/formas.py).
@export var formato_formas: String = "_formas/{nome}.json"

## Tudo o que as camadas e as marcas (tatuagem, bordado, sujeira...) precisam saber desta base, num .json ao lado dos perfis:
## lugares, medidas, ossos, que material é de que parte e onde o desenho entra no shader. É o que muda quando a base muda;
## vazio = a base não aceita camadas. Formato em docs/RECEITA_NPC.md.
@export var arquivo_camadas: String = ""

@export_group("Criança")
## Corpo de criança (ferramentas/blender/propria/corpo_infantil.py na base própria, infantil.py na do VRoid): só cabeça, pescoço, mãos, antebraços e canelas. O resto é a roupa.
@export var arquivo_corpo_infantil: String = "corpo_infantil.vrm"
## O que é uma roupa infantil completa: uma destas combinações, inteira. Sem ela o montador não monta a criança.
@export var trajes_infantis: Array[PackedStringArray] = [
	PackedStringArray(["cima", "baixo", "calcado"]), PackedStringArray(["vestido", "calcado"])]
## A primeira versão do catálogo com roupa infantil nesta base. Receita mais antiga que vira criança sorteia por esta.
@export var infantil_desde_catalogo: int = 7
## Cabelos do catálogo de adulto que também servem em criança (simples e curtos). As outras peças têm de ser marcadas
## "infantil" no catálogo.
@export var cabelos_infantis: PackedStringArray = []
## alvo -> cores do sorteio de criança. Alvo fora daqui usa a paleta de sempre (a da região ou a da base).
@export var paletas_infantis: Dictionary = {}

@export_group("Encaixes")
## Ordem em que aparecem no painel. O nome do encaixe é o "tipo" do catálogo.
@export var encaixes: PackedStringArray = []
## Rótulo mostrado no painel: encaixe -> texto.
@export var rotulos: Dictionary = {}
## Encaixes que não podem ser usados juntos: encaixe -> lista de encaixes.
@export var conflitos: Dictionary = {}
## Encaixe do penteado: é ele que se ajeita por baixo de chapéu e capuz.
@export var encaixe_do_cabelo: String = "cabelo"

## Parte da prévia (400x400) que vira miniatura no painel: encaixe -> Rect2i. Sem entrada, a prévia toda.
@export var recortes_miniatura: Dictionary = {}
## O mesmo nas miniaturas de criança: as peças infantis ficam em outra altura, e do cabelo só aparece a cabeça.
@export var recortes_miniatura_infantil: Dictionary = {}

## Encaixe do rosto, nas bases em que ele é uma peça. Vazio = o rosto vem no arquivo do corpo.
@export var encaixe_do_rosto: String = ""
## Encaixe -> peça que entra quando a receita não traz nenhuma (ou traz uma que a base não tem): o rosto e a roupa de baixo
## de tudo. Peça que briga com uma vestida não entra. É o que garante que ninguém aparece sem rosto nem sem roupa.
@export var pecas_fixas: Dictionary = {}
## Encaixe do tipo de olho: peça sem malha, que muda a forma do olho no rosto e a íris. Receita sem ela fica com o olho que veio
## no rosto. Vazio = a base não tem.
@export var encaixe_dos_olhos: String = ""
## Encaixe -> peça com que uma receita nova começa, por cima das fixas. As fixas não mudam, porque receita antiga conta com elas.
@export var pecas_iniciais: Dictionary = {}

@export_group("Sorteio")
## Tipos de traje que o sorteio escolhe: {"encaixes": ["cima", "baixo"], "peso": 2.0}. Aceita "pecas" (encaixe -> ids que o
## traje usa; sem isso, todas), "desde_catalogo" e "ate_catalogo", como os trajes dos perfis. É o traje de quem não tem perfil.
## Com "infantil": true, só criança o usa.
@export var trajes: Array[Dictionary] = []
## Encaixes sorteados em todo traje, quando não brigam com ele.
@export var sempre: PackedStringArray = []
## Peças que o sorteio não escolhe. Continuam no painel para escolher à mão.
@export var fora_do_sorteio: PackedStringArray = []
## Peça -> última versão do catálogo em que o sorteio ainda a usa. Semente antiga continua dando a peça, e no painel ela segue.
@export var ate_catalogo: Dictionary = {}
## Peça -> primeira versão do catálogo em que o sorteio a usa: é como uma peça reservada entra sem mudar semente antiga. No
## painel e nas receitas ela vale desde que existe.
@export var desde_catalogo: Dictionary = {}
## Peça -> peças que nenhuma escolha automática (sorteio, variação, pedido) junta com ela: saia longa por cima de saia, faixa
## por cima de cinto. Vale nos dois sentidos. À mão, é livre.
@export var nao_combinam: Dictionary = {}
## Cabelos que o sorteio não dá a jovem (o calvo): sai outro no lugar. À mão, e no cabelo travado, é livre.
@export var cabelos_fora_do_jovem: PackedStringArray = []

## Somas que o sorteio não deixa passar, para o corpo continuar natural: {"se": forma, "ate": {outra: valor}}. Com `se` em 1,
## `outra` vai no máximo até `valor`; com `se` em 0, até o limite dela; no meio, no meio. A mão continua livre.
@export var limites_de_soma: Array[Dictionary] = []

@export_group("Cores")
## Alvos de cor, na ordem do painel e do sorteio.
@export var alvos_de_cor: PackedStringArray = []
## alvo -> trecho do nome do material que recebe a cor.
@export var materiais_de_cor: Dictionary = {}
## alvo -> "cinza" (a textura vira cinza clara e é tingida) ou "multiplicar" (tinta por cima da textura).
@export var modo_de_cor: Dictionary = {}
## alvo -> cor que a textura original tem. No modo "multiplicar", a tinta é a cor pedida ÷ esta.
@export var cor_da_textura: Dictionary = {}
## "" = o jeito de sempre (`modo_de_cor`). "direta" = a cor pedida é a cor de luz do material, e a de sombra e a do contorno
## saem dela; as cores que vieram do arquivo passam da escala linear para a da tela, e a peça com `zonas` no catálogo recebe uma
## cor por pedaço.
@export var pintura: String = ""
## Pedaços do nome dos materiais que não recebem a sombra projetada (só na pintura "direta"): rosto e pele, para a emenda do
## pescoço não aparecer.
@export var sem_sombra_projetada: PackedStringArray = []
## alvo -> o nome dele nas paletas dos perfis de sorteio e das regiões. As cores de tinta feitas para uma base não servem em
## outra: aqui se diz que "roupa" se lê em "pano". Sem entrada, o nome é o do alvo.
@export var nome_na_paleta: Dictionary = {}
## alvo -> cores que o painel oferece e de onde o sorteio tira.
@export var paletas: Dictionary = {
	"pele": PackedColorArray([Color("f7e3d4"), Color("f2d5c0"), Color("e8bf9e"), Color("d6a47f"),
		Color("bd8a64"), Color("a0704c"), Color("7f5439"), Color("5f3d2b")]),
	"cabelo": PackedColorArray([Color("221c1b"), Color("3d2a22"), Color("6b4633"), Color("93603c"),
		Color("a8452a"), Color("c9783a"), Color("d9b36c"), Color("f0ddab"), Color("aaa6a5")]),
	"olhos": PackedColorArray([Color("8a5a34"), Color("5c4031"), Color("b0842f"), Color("5f9457"),
		Color("4f86c6"), Color("7fa3bd"), Color("7d7d88")]),
	"sobrancelha": PackedColorArray([Color("221c1b"), Color("3d2a22"), Color("6b4633"), Color("93603c"),
		Color("a8452a"), Color("c9783a"), Color("d9b36c"), Color("aaa6a5")]),
	"roupa": PackedColorArray([Color("ffffff"), Color("efe2c6"), Color("d2ab85"), Color("cf8378"),
		Color("a3b583"), Color("8fa6cc"), Color("b09cc2"), Color("a6a6a6"), Color("77717e")]),
}
## alvo -> cores que só se escolhem à mão (o sorteio não usa, para não sair NPC estranho).
@export var paletas_extras: Dictionary = {
	"cabelo": PackedColorArray([Color("ece9e7"), Color("4a64a8"), Color("80509a"), Color("d6708a"),
		Color("4f8a63"), Color("a82f36")]),
	"olhos": PackedColorArray([Color("c23b3b"), Color("8a57bd"), Color("e0aa22"), Color("3fb3a8")]),
}

@export_group("Esqueleto")
@export var nome_esqueleto: String = "GeneralSkeleton"
## Osso usado para enquadrar o rosto.
@export var osso_cabeca: String = "Head"
## Altura da cabeça em metros, para o enquadramento dos retratos. 0 = a da malha do rosto; diga quando ela traz o pescoço junto.
@export var altura_da_cabeca: float = 0.0
## Altura da pessoa em metros com a altura em 1, para o pedido em metros ("1,80 m"). 0 = a de `altura_de_referencia_m`, do dicionário.
@export var altura_m: float = 0.0
## Trecho do nome do material da pele do corpo, a que some debaixo da roupa.
@export var material_pele_do_corpo: String = "Body_00_SKIN"

## Como são as formas do rosto para o RostoVivo (`regras` em execucao/rosto_vivo.gd): {"prefixo", "piscar", "fecham",
## "limite_dos_olhos"}. "expressoes" é o caminho de um .expressoes.json com as expressões nas formas desta base, no lugar das
## de mesmo id. Vazio = o rosto do VRoid.
@export var rosto: Dictionary = {}

## As molas do cabelo já são as do jogo (nucleo/molas_do_jogo.gd) na prévia, e não as do importador.
@export var molas_do_jogo: bool = false

@export_group("Formas")
## Formas de corpo e rosto que esta base oferece, na ordem da tela: nome da forma (o mesmo da receita) ->
## {"nome", "grupo" ("corpo" ou "rosto"), "minimo", "maximo", "menos", "mais"} ("menos" e "mais" são os textos das
## pontas). Em zero o corpo é o de sempre. Forma fora daqui é ignorada.
@export var formas: Dictionary = {}
## Controles que mexem em várias formas ao mesmo tempo (o peso): id -> {"nome", "dica", "minimo", "maximo", "menos",
## "mais", "formas": {forma: quanto anda a cada 1 do controle}}. O valor fica em `formas` da receita, com o id do
## controle, e é somado por cima do que cada forma já tem: não mexe nos ajustes finos e some se voltar a zero.
@export var conjuntos: Dictionary = {}
## Quanto o sorteio varia, forma por forma: id da forma, do conjunto ou "altura" -> [menor, maior]. O perfil de sorteio
## pode trocar a faixa. O que não está aqui o sorteio não mexe.
@export var sorteio_do_corpo: Dictionary = {}
## Altura: a receita guarda quanto o personagem inteiro é escalado (1 = como veio do modelo). {"minimo", "maximo"}.
@export var altura: Dictionary = {"minimo": 0.9, "maximo": 1.1}

@export_group("Itens")
## Pontos fixos onde o personagem segura ou carrega coisas: ponto -> {"osso", "posicao", "acima", "frente"}.
## Tudo nos eixos do personagem em repouso (T; x para a esquerda dele, y para cima, z para a frente), em metros a
## partir do osso. "acima" é para onde vai a ponta do item (+Y dele) e "frente", a face (+Z dele).
@export var pontos_de_encaixe: Dictionary = {}
## Campo de módulo que pode dizer um item ("modulo/campo") -> ponto de encaixe.
@export var campos_com_item: Dictionary = {}
## Ponto -> {osso do dedo: giro em graus}: como a mão se fecha quando segura alguma coisa.
@export var dedos_ao_segurar: Dictionary = {}
## Os braços se afastam do corpo quando entram nele (nucleo/poses.gd). Perto do ombro eles sempre encostam: aqui se diz a partir
## de que pedaço do braço se mede (0 = o ombro, 1 = o cotovelo). Roupa de cava larga pede mais.
@export var folga_do_ombro: float = 0.25
## Lugares do emblema de guilda, o primeiro é o de sempre: lugar -> {"nome", "centro" (metros, em repouso),
## "olhar" (de onde se vê para o corpo), "acima", "tamanho" (lado, em metros)}.
@export var lugares_de_emblema: Dictionary = {}


static var _camadas: Dictionary[String, Dictionary] = {}


## O que está em arquivo_camadas, lido uma vez, ou {}.
func dados_das_camadas() -> Dictionary:
	if arquivo_camadas.is_empty():
		return {}
	if not _camadas.has(arquivo_camadas):
		var caminho := (get_script() as Script).resource_path.get_base_dir().path_join("../bases").simplify_path().path_join(arquivo_camadas)
		var lido: Variant = JSON.parse_string(FileAccess.get_file_as_string(caminho)) if FileAccess.file_exists(caminho) else null
		_camadas[arquivo_camadas] = lido if lido is Dictionary else {}
		if not lido is Dictionary:
			push_warning("Não consegui ler %s" % caminho)
	return _camadas[arquivo_camadas]


## Os encaixes que faltam para a roupa infantil ficar completa, pela combinação que já tem mais peças vestidas (no empate,
## a primeira). Vazio = completa.
func falta_na_roupa_infantil(vestidos: Array) -> PackedStringArray:
	var saida := PackedStringArray(["cima", "baixo", "calcado"])
	var mais := -1
	for traje: PackedStringArray in trajes_infantis:
		var falta := PackedStringArray()
		for encaixe: String in traje:
			if not vestidos.has(encaixe):
				falta.append(encaixe)
		if traje.is_empty():
			continue
		if falta.is_empty():
			return falta
		if traje.size() - falta.size() > mais:
			mais = traje.size() - falta.size()
			saida = falta
	return saida


## O nome do alvo nas paletas dos perfis e das regiões.
func alvo_na_paleta(alvo: String) -> String:
	return str(nome_na_paleta.get(alvo, alvo))


## Até onde o sorteio pode levar a forma `id`, com as outras em `valores`.
func teto_no_sorteio(id: String, valores: Dictionary) -> float:
	var teto := limites_da_forma(id).y
	var livre := teto
	for regra: Dictionary in limites_de_soma:
		var ate: Dictionary = regra.get("ate", {})
		if ate.has(id):
			teto = minf(teto, lerpf(livre, float(ate[id]), clampf(float(valores.get(regra.get("se", ""), 0.0)), 0.0, 1.0)))
	return teto


func rotulo(encaixe: String) -> String:
	return str(rotulos.get(encaixe, encaixe.capitalize()))


## x = o menor valor que a forma aceita nesta base, y = o maior.
func limites_da_forma(forma: String) -> Vector2:
	var dados: Dictionary = formas.get(forma, {})
	return Vector2(dados.get("minimo", 0.0), dados.get("maximo", 0.0))


## x = o menor valor que o controle (conjunto) aceita, y = o maior.
func limites_do_conjunto(conjunto: String) -> Vector2:
	var dados: Dictionary = conjuntos.get(conjunto, {})
	return Vector2(dados.get("minimo", 0.0), dados.get("maximo", 0.0))


## x = a menor altura (escala) que a base aceita, y = a maior.
func limites_da_altura() -> Vector2:
	return Vector2(altura.get("minimo", 1.0), altura.get("maximo", 1.0))


## Alvo de cor do material, ou "" se ele não recebe cor.
func alvo_do_material(nome_material: String) -> String:
	for alvo: String in alvos_de_cor:
		var trecho := str(materiais_de_cor.get(alvo, ""))
		if not trecho.is_empty() and nome_material.contains(trecho):
			return alvo
	return ""


## A peça pode ir junto de todas as outras (nao_combinam)?
func combina(id: String, outras: Array) -> bool:
	for outra: Variant in outras:
		if (nao_combinam.get(id, []) as Array).has(outra) or (nao_combinam.get(outra, []) as Array).has(id):
			return false
	return true


## Vale nos dois sentidos, mesmo que o .tres só liste um deles.
func conflitam(a: String, b: String) -> bool:
	return (conflitos.get(a, []) as Array).has(b) or (conflitos.get(b, []) as Array).has(a)
