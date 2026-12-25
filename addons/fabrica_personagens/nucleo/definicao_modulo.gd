@tool
extends RefCounted
## Um módulo: a lista de campos que alguém quis pôr nos NPCs. Um arquivo .modulo.json por módulo, só
## com dados. Aqui fica o que o módulo pergunta; as respostas de cada NPC ficam na receita dele
## (nucleo/valores_modulos.gd). Formato em docs/RECEITA_NPC.md.
##
## O arquivo pode vir de outra pessoa: é lido como JSON, com limites de tamanho, e nunca com load().
## Quem mostrar os textos na tela deve usar um Label comum, sem BBCode.

const Dados := preload("dados.gd")

const FORMATO := "fabrica_modulo"
const VERSAO_DO_FORMATO := 1
const EXTENSAO := "modulo.json"
## "texto_longo" é texto com caixa grande; "lista" é uma lista de textos.
const TIPOS: Array[String] = ["texto", "texto_longo", "numero", "sim_nao", "lista"]

const TAMANHO_MAXIMO := 256 * 1024
const CAMPOS_MAXIMO := 200
const OPCOES_MAXIMO := 500
const NOME_MAXIMO := 80
const DICA_MAXIMA := 1000
const TEXTO_MAXIMO := 10000
const FUNDO_MAXIMO := 8
const VERSAO_MAXIMA := 1000000
## Nomes que o Windows não deixa usar em arquivo.
const IDS_PROIBIDOS: Array[String] = ["con", "prn", "aux", "nul"]

var id: String = ""
var nome: String = ""
var descricao: String = ""
## Sobe quando os campos mudam (a biblioteca faz isso ao salvar).
var versao: int = 1
## Cada campo: {"id", "nome", "tipo"} e, se quiser, "dica", "opcoes" (sugestões: qualquer outro texto
## também vale), "minimo" e "maximo" (só em número).
var campos: Array[Dictionary] = []
## O que esta versão do plugin não conhece volta igual para o arquivo.
var desconhecidos: Dictionary = {}


func para_dicionario() -> Dictionary:
	var d := {
		"formato": FORMATO,
		"formato_versao": VERSAO_DO_FORMATO,
		"id": id,
		"nome": nome,
		"descricao": descricao,
		"versao": versao,
		"campos": campos.duplicate(true),
	}
	d.merge(desconhecidos.duplicate(true))
	return d


## O campo com este id, ou {} se não houver.
func campo(id_do_campo: String) -> Dictionary:
	for c: Dictionary in campos:
		if c["id"] == id_do_campo:
			return c
	return {}


## Acrescenta um campo e devolve o id dele, feito do nome ("Comida preferida" -> "comida_preferida").
func adicionar_campo(nome_do_campo: String, tipo: String = "texto", opcoes: PackedStringArray = []) -> String:
	var comeco := id_de_nome(nome_do_campo, "campo")
	var novo := comeco
	var numero := 2
	while not campo(novo).is_empty():
		novo = "%s_%d" % [comeco, numero]
		numero += 1
	var c := {"id": novo, "nome": nome_do_campo.strip_edges(), "tipo": tipo}
	if not opcoes.is_empty():
		c["opcoes"] = Array(opcoes)
	campos.append(c)
	return novo


## Tira o campo da lista. O que os NPCs já escreveram nele não é tocado: continua nas receitas, e a
## tela avisa que o módulo não tem mais o campo. Devolve false se não havia esse campo.
func remover_campo(id_do_campo: String) -> bool:
	for i: int in campos.size():
		if campos[i]["id"] == id_do_campo:
			campos.remove_at(i)
			return true
	return false


## Anda com o campo para cima (passo negativo) ou para baixo (positivo). Devolve false se não anda.
func mover_campo(id_do_campo: String, passo: int) -> bool:
	for i: int in campos.size():
		if campos[i]["id"] == id_do_campo:
			var destino := clampi(i + passo, 0, campos.size() - 1)
			if destino == i:
				return false
			var c: Dictionary = campos[i]
			campos.remove_at(i)
			campos.insert(destino, c)
			return true
	return false


## Muda o nome que aparece. O id não muda, para os NPCs continuarem ligados ao campo.
func renomear_campo(id_do_campo: String, novo_nome: String) -> String:
	var c := campo(id_do_campo)
	if c.is_empty():
		return "O módulo %s não tem o campo %s" % [nome, id_do_campo]
	var problema := _erro_de_nome(novo_nome)
	if problema.is_empty():
		c["nome"] = novo_nome
	return problema


## Muda o tipo do campo. Mínimo e máximo só existem em número; o que os NPCs escreveram não é tocado.
func mudar_tipo(id_do_campo: String, tipo: String) -> String:
	var c := campo(id_do_campo)
	if c.is_empty():
		return "O módulo %s não tem o campo %s" % [nome, id_do_campo]
	if not TIPOS.has(tipo):
		return "Tipo desconhecido \"%s\"" % tipo
	c["tipo"] = tipo
	if tipo != "numero":
		c.erase("minimo")
		c.erase("maximo")
	return ""


## Uma cópia que se pode mexer sem mudar o original.
func duplicar() -> RefCounted:
	var c: RefCounted = get_script().new()
	c.id = id
	c.nome = nome
	c.descricao = descricao
	c.versao = versao
	c.campos = campos.duplicate(true)
	c.desconhecidos = desconhecidos.duplicate(true)
	return c


## Os dois dizem a mesma coisa? A versão não conta: ela só sobe quando se salva.
func e_igual_a(outro: RefCounted) -> bool:
	return id == outro.id and nome == outro.nome and descricao == outro.descricao \
		and campos == outro.campos and desconhecidos == outro.desconhecidos


## O que está errado no módulo, ou "" se ele pode ser salvo.
func conferir() -> String:
	return de_dicionario(para_dicionario())["erro"]


## Por que o valor não serve neste campo, ou "" se serve. As opções são só sugestões.
func erro_do_valor(id_do_campo: String, valor: Variant) -> String:
	var c := campo(id_do_campo)
	if c.is_empty():
		return "O módulo %s não tem o campo %s" % [nome, id_do_campo]
	match c["tipo"]:
		"texto", "texto_longo":
			if not valor is String:
				return "%s: esperava texto" % c["nome"]
			if valor.length() > TEXTO_MAXIMO:
				return "%s: texto grande demais (máximo %d letras)" % [c["nome"], TEXTO_MAXIMO]
		"numero":
			if not _e_numero(valor):
				return "%s: esperava número" % c["nome"]
			if valor < c.get("minimo", valor) or valor > c.get("maximo", valor):
				return "%s: %s está fora do limite (%s a %s)" % [c["nome"], valor, c.get("minimo", "sem mínimo"),
					c.get("maximo", "sem máximo")]
		"sim_nao":
			if not valor is bool:
				return "%s: esperava sim ou não" % c["nome"]
		"lista":
			if not _e_lista_de_textos(valor, OPCOES_MAXIMO, TEXTO_MAXIMO):
				return "%s: esperava uma lista de textos" % c["nome"]
	return ""


## {"modulo", "erro"}: lê um arquivo de módulo. O tamanho é conferido antes de abrir.
static func de_arquivo(caminho: String) -> Dictionary:
	var arquivo := FileAccess.open(caminho, FileAccess.READ)
	if arquivo == null:
		return _falha("Não consegui abrir %s" % caminho.get_file())
	if arquivo.get_length() > TAMANHO_MAXIMO:
		return _falha("%s é grande demais para um módulo (máximo %d KB)" % [caminho.get_file(), TAMANHO_MAXIMO / 1024])
	return de_texto(arquivo.get_as_text())


## {"modulo", "erro"}: lê o texto de um módulo.
static func de_texto(texto: String) -> Dictionary:
	if texto.length() > TAMANHO_MAXIMO:
		return _falha("Texto grande demais para um módulo (máximo %d KB)" % (TAMANHO_MAXIMO / 1024))
	var lido := Dados.de_texto(texto.trim_prefix("\uFEFF"))
	if lido["dados"] == null:
		return _falha("Não é um arquivo de módulo (%s)" % lido["erro"])
	return de_dicionario(lido["dados"])


## {"modulo", "erro"}. Diferente da receita, aqui um erro recusa o módulo inteiro: melhor avisar quem
## importa do que aceitar pela metade.
static func de_dicionario(bruto: Dictionary) -> Dictionary:
	if Dados.fundo_demais(bruto, FUNDO_MAXIMO):
		return _falha("Módulo com dados aninhados demais")
	var d: Dictionary = Dados.arrumar(bruto)
	if not (d.get("formato") is String and d["formato"] == FORMATO):
		return _falha("Não é um módulo da Fábrica de Personagens (falta \"formato\": \"%s\")" % FORMATO)
	if not d.get("formato_versao") is int or d["formato_versao"] < 1:
		return _falha("formato_versao: esperava um número inteiro")
	if d["formato_versao"] > VERSAO_DO_FORMATO:
		return _falha("Este módulo foi feito por uma versão mais nova do plugin. Atualize o plugin para usar")
	if not (d.get("id") is String and id_valido(d["id"])):
		return _falha("id: use de 2 a 40 letras minúsculas sem acento, números ou _")
	var problema := _erro_de_nome(d.get("nome"))
	if not problema.is_empty():
		return _falha("nome do módulo: " + problema)
	if not (d.get("descricao", "") is String and d.get("descricao", "").length() <= DICA_MAXIMA):
		return _falha("descricao: esperava texto de até %d letras" % DICA_MAXIMA)
	var versao_lida: Variant = d.get("versao", 1)
	if not (versao_lida is int and versao_lida >= 1 and versao_lida <= VERSAO_MAXIMA):
		return _falha("versao: esperava um número inteiro a partir de 1")
	var lista: Variant = d.get("campos")
	if not lista is Array:
		return _falha("campos: esperava uma lista de campos")
	if lista.size() > CAMPOS_MAXIMO:
		return _falha("Campos demais: %d (máximo %d)" % [lista.size(), CAMPOS_MAXIMO])
	var m: RefCounted = new()
	var vistos := {}
	for i: int in lista.size():
		problema = _erro_do_campo(lista[i], vistos)
		if not problema.is_empty():
			return _falha("Campo %d: %s" % [i + 1, problema])
		vistos[lista[i]["id"]] = true
		m.campos.append(lista[i])
	m.id = d["id"]
	m.nome = d["nome"]
	m.descricao = d.get("descricao", "")
	m.versao = versao_lida
	for chave: String in d:
		if not chave in ["formato", "formato_versao", "id", "nome", "descricao", "versao", "campos"]:
			m.desconhecidos[chave] = d[chave]
	return {"modulo": m, "erro": ""}


static func id_valido(texto: String) -> bool:
	return Dados.id_simples(texto, 2, 40) and not IDS_PROIBIDOS.has(texto) \
		and not (texto.length() == 4 and (texto.begins_with("com") or texto.begins_with("lpt")) and texto[3].is_valid_int())


## Um id a partir do nome que a pessoa escreveu: "Vida & Família" -> "vida_familia".
static func simplificar(texto: String) -> String:
	const COM := "áàâãäéèêëíìîïóòôõöúùûüçñ"
	const SEM := "aaaaaeeeeiiiiooooouuuucn"
	var saida := ""
	for letra: String in texto.to_lower():
		var i := COM.find(letra)
		var limpa := SEM[i] if i >= 0 else letra
		if Dados.id_simples(limpa, 1, 1, ""):
			saida += limpa
		elif not saida.is_empty() and not saida.ends_with("_"):
			saida += "_"
	return saida.trim_suffix("_")


static func id_de_nome(texto: String, padrao: String = "modulo") -> String:
	var saida := simplificar(texto).left(34).trim_suffix("_")  # Sobra lugar para "_2", "_3"...
	return saida if id_valido(saida) else ("%s_%s" % [padrao, saida]).trim_suffix("_")


static func _falha(erro: String) -> Dictionary:
	return {"modulo": null, "erro": erro}


static func _erro_de_nome(valor: Variant) -> String:
	if not valor is String or valor.strip_edges().is_empty():
		return "falta o nome"
	if valor.length() > NOME_MAXIMO:
		return "nome com mais de %d letras" % NOME_MAXIMO
	for letra: String in valor:
		if letra.unicode_at(0) < 32:
			return "o nome tem de caber em uma linha"
	return ""


static func _erro_do_campo(c: Variant, vistos: Dictionary) -> String:
	if not c is Dictionary:
		return "esperava { \"id\", \"nome\", \"tipo\" }"
	if not (c.get("id") is String and id_valido(c["id"])):
		return "id: use de 2 a 40 letras minúsculas sem acento, números ou _"
	if vistos.has(c["id"]):
		return "o id \"%s\" está repetido" % c["id"]
	var problema := _erro_de_nome(c.get("nome"))
	if not problema.is_empty():
		return problema
	if not (c.get("tipo") is String and TIPOS.has(c["tipo"])):
		return "tipo desconhecido \"%s\" (use %s)" % [str(c.get("tipo", "")).left(40), ", ".join(PackedStringArray(TIPOS))]
	if c.has("dica") and not (c["dica"] is String and c["dica"].length() <= DICA_MAXIMA):
		return "dica: esperava texto de até %d letras" % DICA_MAXIMA
	if c.has("opcoes") and not _e_lista_de_textos(c["opcoes"], OPCOES_MAXIMO, DICA_MAXIMA):
		return "opcoes: esperava uma lista de até %d textos" % OPCOES_MAXIMO
	for limite: String in ["minimo", "maximo"]:
		if c.has(limite) and not _e_numero(c[limite]):
			return "%s: esperava número" % limite
	if c.has("minimo") and c.has("maximo") and c["minimo"] > c["maximo"]:
		return "o mínimo é maior que o máximo"
	return ""


static func _e_numero(valor: Variant) -> bool:
	return valor is int or (valor is float and is_finite(valor))


static func _e_lista_de_textos(valor: Variant, itens: int, letras: int) -> bool:
	if not (valor is Array or valor is PackedStringArray) or valor.size() > itens:
		return false
	for item: Variant in valor:
		if not item is String or item.length() > letras:
			return false
	return true
