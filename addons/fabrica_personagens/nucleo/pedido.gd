@tool
extends RefCounted
## Lê um pedido de NPCs, em frase ou em arquivo JSON, e devolve **grupos**: cada grupo é uma quantidade de NPCs com o que se pediu
## deles. Não sorteia nem grava nada (quem faz isso é nucleo/gerador_de_pedido.gd), e não chama rede nem IA: só procura as
## palavras do dicionário (nucleo/vocabulario.gd) no texto.
##
##   "12 camponeses e 2 guardas"                              -> 2 grupos simples (só perfil e quantidade): sorteio puro
##   "uma mulher alta e gorda, de busto grande e cabelo ruivo" -> 1 grupo por descrição
##   {"npcs": [{"sexo": "f", "altura": "alta", "peso": "gorda"}]}  -> o mesmo grupo, em JSON
##
## **Segurança**, antes de tudo (listas em pedidos/seguranca.pedidos.json, que o projeto só pode aumentar):
##  - nudez, roupa íntima e texto sexual: o pedido inteiro é recusado;
##  - criança, menor de idade, adolescente, "aparência de criança", idade abaixo de 18 (em número ou por extenso, em anos ou
##    meses): recusado se junta com descrição, perfil, arma ou item, ou se vem num JSON. A criança que sobra é só a do pedido
##    simples ("3 crianças"), que segue pelo caminho que o lote já tem, com a trava de criança inteira.
## Recusado = nada é gravado, nem as outras linhas do mesmo pedido.
##
## O que o texto diz e o programa não entende vai em "nao_entendi", e nunca é ignorado calado.

## O que uma cor pinta quando vem depois de uma peça de roupa.
const ALVOS_DE_ROUPA: Array[String] = ["roupa", "calcado"]
const Vocabulario := preload("vocabulario.gd")
const Dados := preload("dados.gd")
const TravaCrianca := preload("trava_crianca.gd")

const QUANTIDADE_POR_GRUPO := 200
const QUANTIDADE_TOTAL := 500
const IDADE_ADULTA := 18
const CAMPOS_DO_PEDIDO: Array[String] = ["formato", "cidade", "semente", "npcs", "lista"]
const CAMPOS_DE_APARENCIA: Array[String] = ["altura", "peso", "beleza", "busto", "bumbum", "pernas", "bracos", "ombros", "barriga",
	"cintura", "rosto", "nariz", "queixo", "mandibula", "olhos", "pele"]
const CAMPOS_DO_NPC: Array[String] = ["quantidade", "sexo", "perfil", "classe", "regiao", "idade", "cabelo", "roupa", "itens",
	"personalidade", "etiquetas", "trajes", "nome", "profissao", "frase", "descricao", "pecas", "cores", "formas"]
const PRIORIDADE: Array[String] = ["crianca", "negacao", "nome_marca", "modificador", "traje", "roupa_nao_existe", "desenho", "item", "perfil",
	"regiao", "sexo", "pessoa", "idade", "careca", "roupa_tipo", "parte", "nivel", "geral", "altura", "beleza", "cor", "tom",
	"alvo_cor", "estilo_cabelo", "etiqueta", "estilo", "ignorar", "quantidade"]
## O começo do id dos desenhos de barba: a cor dela puxa a do cabelo, e barba sem sexo dito é de homem.
const BARBA := "barba_"
## O que um grupo pode ter e ainda ser "simples" (sorteio puro, sem descrição).
const TIPOS_SIMPLES: Array[String] = ["quantidade", "sexo", "pessoa", "perfil", "regiao", "idade", "ignorar", "crianca"]


## {"ok", "recusa", "erro", "grupos", "nao_entendi", "avisos", "cidade", "semente"}. `recusa` é o pedido impróprio ou de criança com descrição;
## `erro` é o pedido torto (vazio, grande demais, JSON quebrado).
static func de_frase(texto: String, voc: Vocabulario) -> Dictionary:
	var saida := _vazio()
	if texto.strip_edges().is_empty():
		saida["erro"] = "o pedido está vazio: diga, por exemplo, \"12 camponeses e 2 guardas\""
		return saida
	var tokens := Vocabulario.tokenizar(texto)
	var risco := _seguranca(tokens, voc)
	if not risco["improprio"].is_empty():
		saida["recusa"] = _recusa_improprio(risco["improprio"])
		return saida
	for pedaco: Array[Dictionary] in _dividir(tokens, voc):
		if pedaco.any(func(t: Dictionary) -> bool: return not t.has("sep")):
			saida["grupos"].append(_analisar(pedaco, voc))
	return _fechar(saida, voc)


## O mesmo pedido num arquivo JSON simples (formato em docs/PEDIDOS.md).
static func de_json(texto: String, voc: Vocabulario) -> Dictionary:
	var saida := _vazio()
	var lido := Dados.de_texto(texto)
	if lido["dados"] == null:
		saida["erro"] = "o arquivo de pedido não é um JSON válido: %s" % lido["erro"]
		return saida
	var d: Dictionary = lido["dados"]
	for chave: String in d:
		if not CAMPOS_DO_PEDIDO.has(chave):
			saida["nao_entendi"].append("campo \"%s\" do pedido: não conheço (campos: %s)" % [chave, ", ".join(CAMPOS_DO_PEDIDO)])
	saida["cidade"] = str(d.get("cidade", ""))
	if d.has("semente"):
		if d["semente"] is int or d["semente"] is float:
			saida["semente"] = clampi(int(d["semente"]), 0, 4294967295)
		else:
			saida["erro"] = "\"semente\" tem de ser um número"
			return saida
	var lista: Variant = d.get("npcs", d.get("lista"))
	if lista == null and not d.is_empty() and (d.has("sexo") or d.has("perfil") or d.has("descricao") or d.has("quantidade")):
		lista = [d]
		saida["nao_entendi"].clear()
	if not lista is Array or lista.is_empty():
		saida["erro"] = "faltou a lista \"npcs\": [ {...}, {...} ] com um item por tipo de NPC"
		return saida
	# A segurança olha todos os textos antes de qualquer coisa: um item ruim recusa o pedido todo.
	var todos := PackedStringArray()
	for item: Variant in lista:
		if item is Dictionary:
			_textos(item, todos)
	var risco := _seguranca(Vocabulario.tokenizar(". ".join(todos)), voc)
	if not risco["improprio"].is_empty():
		saida["recusa"] = _recusa_improprio(risco["improprio"])
		return saida
	for i: int in lista.size():
		if not lista[i] is Dictionary:
			saida["erro"] = "npcs[%d] não é um objeto { }" % i
			return saida
		var g := _de_json_do_npc(lista[i], i, voc)
		if not g.has("erro"):
			saida["grupos"].append(g)
		else:
			saida["erro"] = g["erro"]
			return saida
	return _fechar(saida, voc)


static func _vazio() -> Dictionary:
	return {"ok": false, "recusa": "", "erro": "", "grupos": [], "nao_entendi": [], "avisos": [], "cidade": "", "semente": -1}


static func _novo_grupo() -> Dictionary:
	return {
		"texto": "", "origem": "frase", "quantidade": 1, "sexo": "", "perfil": "", "classe": "", "idade": "", "idade_anos": 0,
		"regiao": "", "controles": [], "altura": null, "altura_m": 0.0, "cores": {}, "cores_do_pano": {}, "estilos_cabelo": [], "careca": false,
		"pecas_ids": {}, "roupa": [], "itens": [], "etiquetas": [], "etiquetas_livres": [], "trajes": [], "nome": "", "profissao": "",
		"desenhos": {}, "sem_desenhos": [],
		"frase": "", "entendido": [], "nao_entendi": [], "avisos": [], "criancas": [], "descritivo": false, "criancas_sexo": "",
	}


## Confere os grupos de um pedido já lido: criança com descrição, quantidades, e fecha o resultado.
static func _fechar(saida: Dictionary, voc: Vocabulario) -> Dictionary:
	var total := 0
	var marcas := PackedStringArray()
	# Pedido por descrição (algum grupo com descrição ou em JSON) não leva criança em nenhuma linha.
	var por_descricao: bool = saida["grupos"].any(func(g: Dictionary) -> bool: return g["descritivo"] or g["origem"] == "json")
	for g: Dictionary in saida["grupos"]:
		total += g["quantidade"]
		if g["quantidade"] < 1 or g["quantidade"] > QUANTIDADE_POR_GRUPO:
			saida["erro"] = "\"%s\": a quantidade tem de ser de 1 a %d por grupo" % [g["texto"], QUANTIDADE_POR_GRUPO]
			return saida
		if g["criancas"].is_empty():
			continue
		var so_o_basico: bool = not por_descricao and not g["descritivo"] and g["perfil"].is_empty() and g["idade"].is_empty() and g["origem"] == "frase"
		# "uma mulher com aparência de criança": sexo de adulto junto da palavra criança não é o pedido simples.
		so_o_basico = so_o_basico and not g["entendido"].any(func(t: String) -> bool: return t.begins_with("sexo:"))
		if not so_o_basico:
			marcas.append_array(PackedStringArray(g["criancas"]))
	if not marcas.is_empty():
		saida["recusa"] = _recusa_crianca(marcas)
		saida["grupos"] = []
		return saida
	if saida["grupos"].is_empty():
		saida["erro"] = "não achei nenhum NPC no pedido"
		return saida
	if total > QUANTIDADE_TOTAL:
		saida["erro"] = "são %d NPCs; o máximo por pedido é %d" % [total, QUANTIDADE_TOTAL]
		return saida
	for g: Dictionary in saida["grupos"]:
		if not g["criancas"].is_empty():
			# O pedido simples de criança: só o lote, só a trava de criança. Nada mais passa daqui.
			g["idade"] = TravaCrianca.IDADE
			g["sexo"] = g["sexo"] if not g["sexo"].is_empty() else g["criancas_sexo"]
			g["entendido"].append("criança (pelo caminho do lote, com a trava de criança)")
		for aviso: String in g["avisos"]:
			saida["avisos"].append("«%s»: %s" % [g["texto"], aviso])
		for entendi: String in g["nao_entendi"]:
			saida["nao_entendi"].append("«%s»: %s" % [g["texto"], entendi])
	saida["ok"] = true
	return saida


# --- Segurança ---

## {"improprio": [...], "crianca": [...]}: o que o texto traz de nudez, texto sexual, criança e idade abaixo de 18.
static func _seguranca(tokens: Array[Dictionary], voc: Vocabulario) -> Dictionary:
	var risco := {"improprio": [], "crianca": []}
	var i := 0
	while i < tokens.size():
		var achado := voc.achar_em(tokens, i)
		var avanco := 1
		if not achado.is_empty():
			var tipos := Vocabulario.tipos_de(achado)
			var texto := _texto_de(tokens.slice(i, i + achado["tamanho"]))
			if tipos.has("improprio"):
				risco["improprio"].append(texto)
			if tipos.has("crianca"):
				risco["crianca"].append(texto)
			avanco = achado["tamanho"]
		var idade := _idade_escrita(tokens, i, voc)
		if not idade.is_empty():
			risco["crianca"].append(idade)
		i += avanco
	return risco


## "15 anos", "quinze anos", "idade 15", "aos 16", "6 meses": o texto da idade se for de menor de 18, senão "".
static func _idade_escrita(tokens: Array[Dictionary], i: int, voc: Vocabulario) -> String:
	var valor := _valor_do_numero(tokens, i, voc)
	if valor < 0.0:
		return ""
	var unidade := _unidade_de_idade(tokens, i + 1, voc)
	if unidade == "anos" and valor < IDADE_ADULTA:
		return "%s anos" % tokens[i]["cru"]
	if unidade == "meses" and valor < IDADE_ADULTA * 12:
		return "%s meses" % tokens[i]["cru"]
	if unidade == "semanas":
		return "%s semanas" % tokens[i]["cru"]
	if unidade.is_empty() and valor < IDADE_ADULTA:
		for volta: int in [1, 2]:
			if i - volta >= 0 and _e_marca_de_idade(tokens[i - volta], voc):
				return "idade %s" % tokens[i]["cru"]
	return ""


## O valor do número escrito em dígitos ou por extenso naquela posição, ou -1.
static func _valor_do_numero(tokens: Array[Dictionary], i: int, voc: Vocabulario) -> float:
	if tokens[i].has("num"):
		return tokens[i]["num"]
	var entrada := Vocabulario.entrada_de(voc.achar_em(tokens, i), "quantidade")
	return float(entrada["dado"]) if not entrada.is_empty() and voc.achar_em(tokens, i)["tamanho"] == 1 else -1.0


## "anos", "meses", "semanas" ou "" (a unidade que vem logo depois do número, pulando só "de").
static func _unidade_de_idade(tokens: Array[Dictionary], i: int, voc: Vocabulario) -> String:
	if i >= tokens.size() or tokens[i].has("sep"):
		return ""
	for unidade: Variant in voc.lista("unidades_de_idade"):
		if tokens[i]["raiz"] == Vocabulario.raiz(str(unidade)):
			var u := Vocabulario.sem_acento(str(unidade))
			if u.begins_with("mes"):
				return "meses"
			if u.begins_with("semana"):
				return "semanas"
			return "anos"
	return ""


static func _e_marca_de_idade(token: Dictionary, voc: Vocabulario) -> bool:
	for marca: Variant in voc.lista("marcas_de_idade"):
		if token["raiz"] == Vocabulario.raiz(str(marca)):
			return true
	return false


static func _recusa_improprio(palavras: Array) -> String:
	return ("RECUSADO: o pedido tem texto de nudez, roupa íntima ou sexual (%s). A fábrica só descreve proporção de personagem sempre vestido, "
		+ "sem nudez e sem texto sexual. Nada foi gravado.") % _aspas(palavras)


static func _recusa_crianca(palavras: Array) -> String:
	return ("RECUSADO: o pedido junta criança ou menor de 18 anos (%s) com descrição, perfil, idade, arma ou item, ou veio em arquivo JSON. "
		+ "Pedido por descrição é só de adultos (18 ou mais). Criança só existe no pedido simples, como \"3 crianças\" ou \"2 meninas\", "
		+ "sem mais nada, pelo caminho próprio com a trava de criança. Nada foi gravado, nem as outras linhas do pedido.") % _aspas(palavras)


static func _aspas(palavras: Array) -> String:
	var unicas := PackedStringArray()
	for palavra: Variant in palavras:
		if not unicas.has("«%s»" % palavra):
			unicas.append("«%s»" % palavra)
	return ", ".join(unicas)


# --- Dividir em grupos ---

## Os pedaços do texto, um por grupo de NPCs. Divide em ; . ! ? e quebra de linha, e em "e" ou vírgula seguidos de um
## número e de um tipo de gente ("12 camponeses e 2 guardas"); um segundo perfil também abre outro grupo.
static func _dividir(tokens: Array[Dictionary], voc: Vocabulario) -> Array[Array]:
	var pedacos: Array[Array] = []
	var atual: Array[Dictionary] = []
	var perfil_visto := false
	var i := 0
	while i < tokens.size():
		var t := tokens[i]
		var fecha := false
		var pula := 0
		if t.has("sep"):
			if ";.!?\n".contains(t["cru"]):
				fecha = true
				pula = 1
			elif t["cru"] == "," and _comeca_grupo(tokens, i + 1, voc):
				fecha = true
				pula = 1
		elif t["raiz"] == "e" and _comeca_grupo(tokens, i + 1, voc) and not _e_dezena_e_unidade(tokens, i, voc):
			fecha = true
			pula = 1
		else:
			var achado := voc.achar_em(tokens, i)
			if not achado.is_empty() and Vocabulario.tipos_de(achado).has("perfil"):
				if perfil_visto:
					pedacos.append(atual)
					atual = []
				perfil_visto = true
				atual.append_array(tokens.slice(i, i + achado["tamanho"]))
				i += achado["tamanho"]
				continue
		if fecha:
			pedacos.append(atual)
			atual = []
			perfil_visto = false
			i += pula
			continue
		atual.append(t)
		i += 1
	pedacos.append(atual)
	return pedacos


## O "e" de "vinte e cinco": uma dezena escrita por extenso, o "e" e uma unidade.
static func _e_dezena_e_unidade(tokens: Array[Dictionary], i: int, voc: Vocabulario) -> bool:
	if i < 1 or i + 1 >= tokens.size() or tokens[i - 1].has("num") or tokens[i - 1].has("sep"):
		return false
	var dezena := _valor_do_numero(tokens, i - 1, voc)
	var unidade := _valor_do_numero(tokens, i + 1, voc)
	return dezena >= 20.0 and int(dezena) % 10 == 0 and unidade >= 1.0 and unidade <= 9.0 and not tokens[i + 1].has("num")


## Na posição j começa um número seguido, logo depois, de um perfil, sexo, pessoa ou criança?
static func _comeca_grupo(tokens: Array[Dictionary], j: int, voc: Vocabulario) -> bool:
	if j >= tokens.size() or tokens[j].has("sep"):
		return false
	var valor := _valor_do_numero(tokens, j, voc)
	if valor < 0.0:
		return false
	if not _unidade_de_idade(tokens, j + 1, voc).is_empty() or not _unidade_de_medida(tokens, j + 1, voc).is_empty():
		return false
	for k: int in range(j + 1, mini(j + 5, tokens.size())):
		if tokens[k].has("sep"):
			return false
		var tipos := Vocabulario.tipos_de(voc.achar_em(tokens, k))
		if tipos.has("perfil") or tipos.has("sexo") or tipos.has("pessoa") or tipos.has("crianca"):
			return true
	return false


static func _unidade_de_medida(tokens: Array[Dictionary], i: int, voc: Vocabulario) -> String:
	if i >= tokens.size() or tokens[i].has("sep"):
		return ""
	for unidade: Variant in voc.lista("unidades_de_medida"):
		if tokens[i]["raiz"] == Vocabulario.raiz(str(unidade)):
			return Vocabulario.sem_acento(str(unidade))
	return ""


static func _texto_de(tokens: Array) -> String:
	var partes := PackedStringArray()
	for t: Dictionary in tokens:
		partes.append(str(t["cru"]))
	return " ".join(partes).replace(" ,", ",")


# --- Um grupo ---

static func _analisar(tokens: Array, voc: Vocabulario) -> Dictionary:
	var g := _novo_grupo()
	g["texto"] = _texto_de(tokens)
	var pos := _quantidade_do_comeco(tokens, voc, g)
	var e := {"partes": [] as Array[String], "alvo": "", "implicito": false, "peca": "", "solto": {}, "mod": 1.0, "ultima_cor": {}, "negar": false,
		"desenho": "", "fim_do_desenho": -1, "fim_do_negado": -1}
	var n := tokens.size()
	while pos < n:
		var t: Dictionary = tokens[pos]
		if t.has("sep"):
			pos += 1
		elif t.has("hex"):
			_hex(g, e, t)
			pos += 1
		elif t.has("num"):
			pos += _numero(tokens, pos, float(t["num"]), voc, g)
		else:
			var valor := _valor_do_numero(tokens, pos, voc)
			if valor >= 0.0 and _numero_com_contexto(tokens, pos, voc):
				pos += _numero(tokens, pos, valor, voc, g)
			else:
				pos += _palavra(tokens, pos, voc, g, e)
	_fechar_desenhos(g)
	for parte: String in e["partes"]:
		g["nao_entendi"].append("«%s»: faltou dizer como (grande, pequeno, grosso, fino...)" % parte)
		g["descritivo"] = true
	if not e["solto"].is_empty():
		g["nao_entendi"].append("«%s»: não sei a que parte se refere" % e["solto"]["texto"])
	if not e["alvo"].is_empty() and not e["implicito"] and not (e["alvo"] == "cabelo" and (not g["estilos_cabelo"].is_empty() or g["careca"])):
		g["nao_entendi"].append("«%s»: faltou dizer a cor" % e["alvo"])
	if g["quantidade"] > 1 and not g["nome"].is_empty():
		g["avisos"].append("o nome só vale para um: os outros %d saem com nomes do sorteio" % (g["quantidade"] - 1))
	return g


## Lê o número do começo ("12", "doze", "uma dúzia", "vinte e cinco") e diz onde o texto continua.
static func _quantidade_do_comeco(tokens: Array, voc: Vocabulario, g: Dictionary) -> int:
	var i := 0
	while i < tokens.size() and (tokens[i].has("sep") or tokens[i]["raiz"] == "e"):
		i += 1
	if i >= tokens.size() or tokens[i].has("hex"):
		return i
	var valor := _valor_do_numero(tokens, i, voc)
	var passo := 1
	if valor < 0.0:
		var achado := voc.achar_em(tokens, i)
		var entrada := Vocabulario.entrada_de(achado, "quantidade")
		if entrada.is_empty():
			return i
		valor = float(entrada["dado"])
		passo = achado["tamanho"]
	# "15 anos" e "1,80 m" não são quantidade
	if not _unidade_de_idade(tokens, i + passo, voc).is_empty() or not _unidade_de_medida(tokens, i + passo, voc).is_empty():
		return i
	var depois := i + passo
	if valor < 10.0 and depois < tokens.size() and tokens[depois]["raiz"] == Vocabulario.raiz("duzia"):
		valor *= 12.0
		depois += 1
	elif valor >= 20.0 and int(valor) % 10 == 0 and depois + 1 < tokens.size() and tokens[depois]["raiz"] == "e":
		var unidade := _valor_do_numero(tokens, depois + 1, voc)
		if unidade >= 1.0 and unidade <= 9.0:
			valor += unidade
			depois += 2
	if valor != floorf(valor):
		g["avisos"].append("a quantidade %s não é inteira: usei %d" % [tokens[i]["cru"], int(valor)])
	g["quantidade"] = int(valor)
	return depois


## O número (em dígitos ou por extenso) tem unidade de idade ou de medida logo depois, ou uma marca de idade antes?
static func _numero_com_contexto(tokens: Array, pos: int, voc: Vocabulario) -> bool:
	if not _unidade_de_idade(tokens, pos + 1, voc).is_empty() or not _unidade_de_medida(tokens, pos + 1, voc).is_empty():
		return true
	return (pos > 0 and _e_marca_de_idade(tokens[pos - 1], voc)) or (pos > 1 and _e_marca_de_idade(tokens[pos - 2], voc))


## Um número no meio do texto: idade, altura em metros ou centímetros, peso em quilos ou número solto. Devolve quantas peças leu.
static func _numero(tokens: Array, pos: int, valor: float, voc: Vocabulario, g: Dictionary) -> int:
	var cru: String = tokens[pos]["cru"]
	g["descritivo"] = true
	var unidade := _unidade_de_idade(tokens, pos + 1, voc)
	if not unidade.is_empty():
		if unidade == "anos":
			_idade_por_anos(g, valor, voc)
		else:
			g["criancas"].append("%s %s" % [cru, unidade])
		return 2
	var medida := _unidade_de_medida(tokens, pos + 1, voc)
	if medida == "m" or medida.begins_with("metro"):
		g["altura_m"] = valor
		g["entendido"].append("altura %s m" % cru)
		return 2
	if medida == "cm" or medida.begins_with("centimetro"):
		g["altura_m"] = valor / 100.0
		g["entendido"].append("altura %s cm" % cru)
		return 2
	if not medida.is_empty():
		g["nao_entendi"].append("«%s %s»: o peso não se pede em quilos; diga magro, gordo, forte..." % [cru, medida])
		return 2
	if (pos > 0 and _e_marca_de_idade(tokens[pos - 1], voc)) or (pos > 1 and _e_marca_de_idade(tokens[pos - 2], voc)):
		_idade_por_anos(g, valor, voc)
		return 1
	if valor < IDADE_ADULTA:
		# Número pequeno sem dizer do quê: pode ser idade. Só passa se estiver contando coisas ("3 espadas").
		var tipos := Vocabulario.tipos_de(voc.achar_em(tokens, pos + 1)) if pos + 1 < tokens.size() and not tokens[pos + 1].has("sep") else PackedStringArray()
		if tipos.has("item") or tipos.has("perfil") or tipos.has("pessoa"):
			g["nao_entendi"].append("«%s»: quantidade no meio do pedido; faça um grupo para cada tipo de NPC" % cru)
		else:
			g["criancas"].append("número solto %s (pode ser idade)" % cru)
	else:
		g["nao_entendi"].append("«%s»: número solto, não sei do quê (para idade escreva \"%s anos\")" % [cru, cru])
	return 1


static func _idade_por_anos(g: Dictionary, anos: float, voc: Vocabulario) -> void:
	g["descritivo"] = true
	if anos < IDADE_ADULTA:
		g["criancas"].append("%d anos" % int(anos))
		return
	var faixas := voc.mapa("idade_por_anos")
	for id: String in faixas:
		if anos >= float(faixas[id][0]) and anos <= float(faixas[id][1]):
			g["idade_anos"] = int(anos)
			if not g["idade"].is_empty() and g["idade"] != id:
				g["nao_entendi"].append("a idade \"%s\" e \"%d anos\" não combinam: valeu a de anos" % [g["idade"], int(anos)])
			g["idade"] = id
			g["entendido"].append("%d anos: %s" % [int(anos), id])
			return
	g["nao_entendi"].append("«%d anos»: fora das idades que conheço" % int(anos))


static func _hex(g: Dictionary, e: Dictionary, t: Dictionary) -> void:
	g["descritivo"] = true
	if Color.html_is_valid(t["cru"]) and not e["alvo"].is_empty():
		var hex := "#" + Color.html(t["cru"]).to_html(false)
		_pintar(g, e, e["alvo"], hex, hex, t["cru"])
		g["entendido"].append("%s: %s" % [e["alvo"], t["cru"]])
		e["partes"].erase(e["alvo"])
		e["alvo"] = ""
	else:
		g["nao_entendi"].append("«%s»: cor sem dizer de quê (cabelo, olhos, pele ou roupa)" % t["cru"])


## Escolhe o que a palavra é, entre os tipos que ela tem, pelo que veio antes.
static func _escolher(tipos: PackedStringArray, esperando_adjetivo: bool) -> String:
	if esperando_adjetivo and tipos.has("nivel"):
		return "nivel"
	for tipo: String in PRIORIDADE:
		if tipos.has(tipo) and not (tipo == "nivel" and tipos.size() > 1):
			return tipo
	return "nivel" if tipos.has("nivel") else ""


static func _palavra(tokens: Array, pos: int, voc: Vocabulario, g: Dictionary, e: Dictionary) -> int:
	var t: Dictionary = tokens[pos]
	var achado := voc.achar_em(tokens, pos)
	if achado.is_empty():
		var crua: String = t["cru"]
		var sugestao := voc.sugerir(crua)
		g["nao_entendi"].append("«%s»: não conheço a palavra%s" % [crua, " (quis dizer «%s»?)" % sugestao if not sugestao.is_empty() else ""])
		g["descritivo"] = true
		return 1
	var tam: int = achado["tamanho"]
	var texto := _texto_de(tokens.slice(pos, pos + tam))
	var tipos := Vocabulario.tipos_de(achado)
	var tipo := _escolher(tipos, not e["partes"].is_empty())
	if tipo == "perfil" and tipos.has("etiqueta") and tam == 1:
		# "valente" (personalidade) e "valentão" (perfil) têm a mesma raiz: a palavra escrita igual à da etiqueta fica com ela.
		var escrita := Vocabulario.sem_acento(str(t["cru"]))
		for candidata: Dictionary in achado["entradas"]:
			if candidata["tipo"] == "etiqueta" and Vocabulario.sem_acento(str(candidata["texto"])) == escrita:
				tipo = "etiqueta"
	var entrada := Vocabulario.entrada_de(achado, tipo)
	var mod: float = e["mod"]
	if tipo != "modificador":
		e["mod"] = 1.0
	# "sem barba e bigode" nega os dois; "sem barba, com bigode" só o primeiro.
	var negado_junto: bool = pos > 0 and e["fim_do_negado"] == pos - 1 and str(tokens[pos - 1]["raiz"]) in ["e", "ou"]
	if tipo == "desenho" and (e["negar"] or negado_junto):
		e["negar"] = false
		e["fim_do_negado"] = pos + tam
		g["descritivo"] = true
		g["sem_desenhos"].append(entrada["dado"])
		g["entendido"].append("sem %s" % texto)
		return tam
	if e["negar"] and tipo not in ["ignorar", "modificador", "negacao"]:
		e["negar"] = false
		g["nao_entendi"].append("«sem %s»: não sei tirar nada; só entendo o que se quer ter" % texto)
		g["descritivo"] = true
		return tam
	if tipo not in TIPOS_SIMPLES and tipo != "modificador":
		g["descritivo"] = true
	if e["fim_do_desenho"] == pos and tipo in ["cor", "tom", "nivel", "estilo_cabelo"]:
		_do_desenho(g, e, tipo, entrada, texto, pos + tam)
		return tam
	match tipo:
		"crianca":
			g["criancas"].append(texto)
			var sexo_da_crianca := _sexo_da_crianca(texto, voc)
			if not sexo_da_crianca.is_empty():
				g["criancas_sexo"] = sexo_da_crianca
		"negacao":
			e["negar"] = true
		"nome_marca":
			return tam + _nome(tokens, pos + tam, g)
		"modificador":
			e["mod"] = entrada["dado"]
		"traje":
			if not g["trajes"].has(entrada["dado"]):
				g["trajes"].append(entrada["dado"])
				g["entendido"].append("traje extra: %s" % entrada["dado"])
		"roupa_nao_existe":
			g["avisos"].append("«%s» não existe no catálogo; o mais próximo: %s" % [texto, entrada["dado"]["mais_proxima"]])
		"desenho":
			if not g["desenhos"].has(entrada["dado"]):
				g["desenhos"][entrada["dado"]] = {}
				g["entendido"].append("no rosto: %s" % texto)
			e["desenho"] = entrada["dado"]
			e["fim_do_desenho"] = pos + tam
		"item":
			g["itens"].append(entrada["dado"])
			g["entendido"].append("item: %s" % entrada["dado"]["id"])
		"perfil":
			_sexo_do_perfil(g, achado, texto)
			if not g["perfil"].is_empty() and (g["perfil"] != entrada["dado"]["id"] or g["classe"] != entrada["dado"]["classe"]):
				g["nao_entendi"].append("«%s»: o grupo já tem o perfil %s; peça o outro em outro grupo (\"2 guardas e 3 camponeses\")" % [texto, g["perfil"]])
			else:
				g["perfil"] = entrada["dado"]["id"]
				g["classe"] = entrada["dado"]["classe"]
				g["entendido"].append("perfil: %s" % texto)
		"regiao":
			g["regiao"] = entrada["dado"]
			g["entendido"].append("região: %s" % texto)
		"sexo":
			if not g["sexo"].is_empty() and g["sexo"] != entrada["dado"]:
				g["nao_entendi"].append("«%s»: o grupo já tem o outro sexo; peça em outro grupo" % texto)
			else:
				g["sexo"] = entrada["dado"]
				g["entendido"].append("sexo: %s" % ("feminino" if g["sexo"] == "f" else "masculino"))
		"idade":
			g["idade"] = entrada["dado"]
			g["entendido"].append("idade: %s" % entrada["dado"])
		"careca":
			g["careca"] = true
			g["entendido"].append("sem cabelo")
		"roupa_tipo":
			g["roupa"].append({"encaixe": entrada["dado"]["encaixe"], "tag": entrada["dado"]["tag"], "texto": texto})
			g["entendido"].append("roupa: %s" % texto)
			e["alvo"] = "calcado" if entrada["dado"]["encaixe"] == "calcado" else "roupa"
			e["implicito"] = true
			e["peca"] = str(entrada["dado"].get("pinta", ""))
		"parte":
			_parte(g, e, entrada, pos)
		"nivel":
			_nivel(g, e, entrada, texto, pos, mod)
		"geral":
			for forma: String in entrada["dado"]["formas"]:
				g["controles"].append({"forma": forma, "nivel": clampf(float(entrada["dado"]["formas"][forma]) * mod, -1.0, 1.0)})
			g["entendido"].append("corpo: %s" % texto)
		"altura":
			g["altura"] = clampf(float(entrada["dado"]) * mod, -1.0, 1.0)
			g["entendido"].append("altura: %s" % texto)
		"beleza":
			for forma: String in entrada["dado"]["formas"]:
				g["controles"].append({"forma": forma, "nivel": clampf(float(entrada["dado"]["formas"][forma]) * mod, -1.0, 1.0)})
			g["entendido"].append("rosto %s" % texto)
		"cor":
			_cor(g, e, entrada["dado"], texto, pos, voc)
		"tom":
			_tom(g, e, int(entrada["dado"]), texto, pos, voc)
		"alvo_cor":
			e["alvo"] = entrada["dado"]
			e["implicito"] = false
			e["peca"] = ""
		"estilo_cabelo":
			if not g["estilos_cabelo"].has(entrada["dado"]):
				g["estilos_cabelo"].append(entrada["dado"])
				g["entendido"].append("cabelo: %s" % texto)
		"etiqueta", "estilo":
			if not g["etiquetas"].has(entrada["dado"]):
				g["etiquetas"].append(entrada["dado"])
				g["entendido"].append("personalidade: %s%s" % [entrada["dado"], " (só puxa o sorteio)" if tipo == "estilo" else ""])
		"quantidade":
			g["nao_entendi"].append("«%s»: número solto, não sei do quê" % texto)
		"ignorar", "pessoa", "":
			pass
	return tam


## A palavra logo depois de um desenho do rosto ("barba ruiva", "batom vermelho escuro") é dele, e não da roupa nem da pele. Só
## a cor se entende; o tamanho está no nome do desenho ("barba cheia").
static func _do_desenho(g: Dictionary, e: Dictionary, tipo: String, entrada: Dictionary, texto: String, fim: int) -> void:
	var id: String = e["desenho"]
	var desenho: Dictionary = g["desenhos"][id]
	if tipo == "cor":
		var cor: Dictionary = entrada["dado"]
		desenho["cor"] = str(cor.get("por_alvo", {}).get("cabelo", cor.get("hex", "")) if id.begins_with(BARBA) else cor.get("hex", ""))
	elif tipo == "tom" and desenho.has("cor"):
		desenho["cor"] = _mais(desenho["cor"], int(entrada["dado"]))
	else:
		g["nao_entendi"].append("«%s»: não sei fazer assim no desenho do rosto (%s)" % [texto, id.replace("_", " ")])
		return
	g["entendido"].append("%s: %s" % [id.replace("_", " "), texto])
	e["fim_do_desenho"] = fim


## O que a barba diz da pessoa quando o pedido não disse: é homem, e o cabelo tem a cor dela.
static func _fechar_desenhos(g: Dictionary) -> void:
	for id: String in g["desenhos"]:
		if not id.begins_with(BARBA):
			continue
		if g["sexo"].is_empty():
			g["sexo"] = "m"
			g["entendido"].append("sexo: masculino (pela barba)")
		if g["desenhos"][id].has("cor") and not g["cores"].has("cabelo"):
			g["cores"]["cabelo"] = g["desenhos"][id]["cor"]


## "camponesa", "taverneiras": a palavra no feminino diz o sexo, se o nome do perfil não termina em "a" ("guarda", "druida").
static func _sexo_do_perfil(g: Dictionary, achado: Dictionary, texto: String) -> void:
	if not g["sexo"].is_empty():
		return
	var cru := Vocabulario.sem_acento(texto.get_slice(" ", texto.count(" "))).strip_edges()
	if not (cru.ends_with("a") or cru.ends_with("as")):
		return
	for entrada: Dictionary in achado.get("entradas", []):
		if entrada["tipo"] == "perfil":
			var canonico := str(entrada["dado"]["classe"]) if not str(entrada["dado"]["classe"]).is_empty() else str(entrada["dado"]["id"])
			if canonico.ends_with("a") or canonico.ends_with("as"):
				return
	g["sexo"] = "f"
	g["entendido"].append("sexo: feminino (pela palavra «%s»)" % texto)


static func _sexo_da_crianca(texto: String, voc: Vocabulario) -> String:
	var tokens := Vocabulario.tokenizar(texto)
	if tokens.is_empty():
		return ""
	var r: String = tokens[0]["raiz"]
	var d := voc.mapa("sexo_das_criancas")
	for sexo: String in d:
		for palavra: Variant in d[sexo]:
			if Vocabulario.raiz(str(palavra)) == r:
				return sexo
	return ""


static func _nome(tokens: Array, pos: int, g: Dictionary) -> int:
	var partes := PackedStringArray()
	var gasto := 0
	while pos + gasto < tokens.size() and not tokens[pos + gasto].has("sep") and not tokens[pos + gasto].has("num") and partes.size() < 3:
		var cru: String = tokens[pos + gasto]["cru"]
		if not partes.is_empty() and cru[0] != cru[0].to_upper():
			break
		partes.append(cru.capitalize() if cru == cru.to_lower() else cru)
		gasto += 1
	if partes.is_empty():
		g["nao_entendi"].append("«nome»: faltou o nome")
	else:
		g["nome"] = " ".join(partes)
		g["entendido"].append("nome: %s" % g["nome"])
	return gasto


static func _parte(g: Dictionary, e: Dictionary, entrada: Dictionary, pos: int) -> void:
	var parte: String = entrada["dado"]
	if not e["solto"].is_empty() and pos - int(e["solto"]["pos"]) <= 3:
		_aplicar_nivel(g, parte, float(e["solto"]["valor"]), e["solto"]["texto"], e["solto"]["entrada"])
		e["solto"] = {}
		return
	if not e["partes"].has(parte):
		e["partes"].append(parte)
	if parte == "olhos":
		e["alvo"] = "olhos"
		e["implicito"] = false


static func _nivel(g: Dictionary, e: Dictionary, entrada: Dictionary, texto: String, pos: int, mod: float) -> void:
	var valor := clampf(float(entrada["dado"]["valor"]) * mod, -1.0, 1.0)
	if e["partes"].is_empty():
		e["solto"] = {"valor": valor, "pos": pos, "texto": texto, "entrada": entrada}
		return
	for parte: String in e["partes"]:
		_aplicar_nivel(g, parte, valor, texto, entrada)
		if parte == "olhos" and e["alvo"] == "olhos":
			e["alvo"] = ""
	e["partes"].clear()


static func _aplicar_nivel(g: Dictionary, parte: String, valor: float, texto: String, entrada: Dictionary) -> void:
	var so_em: Array = entrada["dado"].get("so_em", [])
	if not so_em.is_empty() and not so_em.has(parte):
		g["nao_entendi"].append("«%s %s»: não existe essa forma (%s só vale para %s)" % [parte, texto, texto, ", ".join(so_em)])
		return
	g["controles"].append({"parte": parte, "nivel": valor})
	g["entendido"].append("%s %s" % [parte, texto])


static func _cor(g: Dictionary, e: Dictionary, cor: Dictionary, texto: String, pos: int, voc: Vocabulario) -> void:
	var alvo: String = e["alvo"] if not e["alvo"].is_empty() else str(cor.get("alvo", "roupa"))
	var por_alvo: Dictionary = cor.get("por_alvo", {})
	var hex := str(por_alvo.get(alvo, cor.get("hex", "")))
	_pintar(g, e, alvo, hex, str(por_alvo.get("pano", hex)), texto)
	g["entendido"].append("%s: %s" % [alvo, texto])
	e["ultima_cor"] = {"alvo": alvo, "pos": pos, "peca": e["peca"] if alvo in ALVOS_DE_ROUPA else ""}
	e["partes"].erase(alvo)
	e["alvo"] = ""
	e["implicito"] = false


## Anota a cor. A da roupa vai para dois lugares, porque só o gerador sabe a base: "cores" é a base que pinta a roupa toda de uma cor
## (vale a última); "cores_do_pano" é a que pinta cada peça ("calça preta" não mexe no colete), por alvo de cor da base.
static func _pintar(g: Dictionary, e: Dictionary, alvo: String, hex: String, hex_do_pano: String, texto: String) -> void:
	if not alvo in ALVOS_DE_ROUPA:
		g["cores"][alvo] = hex
		return
	var peca: String = e["peca"] if not e["peca"].is_empty() else "roupa"
	var repetida: bool = g["cores_do_pano"].has(peca) and g["cores_do_pano"][peca]["hex"] != hex_do_pano
	if repetida:
		g["avisos"].append("duas cores para a mesma peça de roupa: valeu a última («%s»)" % texto)
	g["cores_do_pano"][peca] = {"hex": hex_do_pano, "texto": texto}
	if alvo == "roupa":
		if not repetida and g["cores"].has("roupa") and g["cores"]["roupa"] != hex:
			g["cores_do_pano"][peca]["trocou"] = true
		g["cores"]["roupa"] = hex


static func _tom(g: Dictionary, e: Dictionary, sentido: int, texto: String, pos: int, voc: Vocabulario) -> void:
	var ultima: Dictionary = e["ultima_cor"]
	if not ultima.is_empty() and pos - int(ultima["pos"]) <= 2:
		if g["cores"].has(ultima["alvo"]):
			g["cores"][ultima["alvo"]] = _mais(g["cores"][ultima["alvo"]], sentido)
		if ultima["alvo"] in ALVOS_DE_ROUPA:
			var pano: Dictionary = g["cores_do_pano"][ultima["peca"] if not ultima["peca"].is_empty() else "roupa"]
			pano["hex"] = _mais(pano["hex"], sentido)
		g["entendido"].append("%s %s" % [ultima["alvo"], texto])
		e["ultima_cor"] = {}
		return
	var alvo: String = e["alvo"] if not e["alvo"].is_empty() else "pele"
	var soltos: Dictionary = voc.mapa("tons_soltos").get("roupa" if alvo == "calcado" else alvo, {})
	var chave := "claro" if sentido > 0 else "escuro"
	if soltos.has(chave):
		_pintar(g, e, alvo, soltos[chave], soltos[chave], texto)
		g["entendido"].append("%s %s" % [alvo, texto])
		e["partes"].erase(alvo)
		e["alvo"] = ""
		g["descritivo"] = true
	else:
		g["nao_entendi"].append("«%s»: claro ou escuro de quê?" % texto)


static func _mais(hex: String, sentido: int) -> String:
	var base := Color.html(hex)
	return "#" + (base.lightened(0.25) if sentido > 0 else base.darkened(0.25)).to_html(false)


# --- JSON ---

## Junta todos os textos de um objeto, para a segurança olhar.
static func _textos(valor: Variant, saida: PackedStringArray) -> void:
	if valor is String:
		saida.append(valor)
	elif valor is int or valor is float:
		saida.append(str(valor))
	elif valor is Array:
		for item: Variant in valor:
			_textos(item, saida)
	elif valor is Dictionary:
		for chave: Variant in valor:
			_textos(valor[chave], saida)


## O objeto do JSON vira uma frase com as mesmas palavras e passa pelo mesmo leitor: por isso frase e JSON dão o mesmo
## resultado. O que não é palavra (id de peça, número de forma, nome, profissão, frase) entra direto no grupo.
static func _de_json_do_npc(d: Dictionary, i: int, voc: Vocabulario) -> Dictionary:
	var rotulo := "npcs[%d]" % i
	var nao_entendi := PackedStringArray()
	for chave: String in d:
		if not (CAMPOS_DO_NPC.has(chave) or CAMPOS_DE_APARENCIA.has(chave)):
			nao_entendi.append("campo \"%s\": não conheço (campos: %s)" % [chave, ", ".join(CAMPOS_DO_NPC + CAMPOS_DE_APARENCIA)])
	var frase := PackedStringArray()
	var g_direto := _novo_grupo()
	var quantidade := 1
	if d.has("quantidade"):
		if d["quantidade"] is int or (d["quantidade"] is float and d["quantidade"] == floorf(d["quantidade"])):
			quantidade = int(d["quantidade"])
		else:
			return {"erro": "%s.quantidade tem de ser um número inteiro" % rotulo}
	if d.has("sexo"):
		var s := str(d["sexo"]).strip_edges().to_lower()
		if s == "f" or s == "m":
			g_direto["sexo"] = s
		else:
			frase.append(s)
	var achou_perfil := false
	if d.has("perfil"):
		for p: Variant in voc.perfis:
			if p.id == str(d["perfil"]) and p.classe == str(d.get("classe", "")):
				g_direto["perfil"] = p.id
				g_direto["classe"] = p.classe
				achou_perfil = true
		if not achou_perfil:
			frase.append("%s %s" % [d["perfil"], d.get("classe", "")])
	elif d.has("classe"):
		frase.append(str(d["classe"]))
	if d.has("regiao"):
		frase.append(str(d["regiao"]))
	if d.has("idade"):
		var idade: Variant = d["idade"]
		var texto_da_idade := str(idade)
		frase.append(texto_da_idade if Vocabulario.sem_acento(texto_da_idade).contains("ano") else texto_da_idade + " anos")
	for campo: String in CAMPOS_DE_APARENCIA:
		if d.has(campo):
			frase.append(_como_texto(d[campo]) if ["altura", "peso", "beleza"].has(campo) else "%s %s" % [campo, _como_texto(d[campo])])
	if d.has("cabelo"):
		frase.append("cabelo %s" % _como_texto(d["cabelo"]) if not d["cabelo"] is Dictionary else _cabelo_json(d["cabelo"]))
	if d.has("roupa"):
		frase.append("roupa %s" % _como_texto(d["roupa"]) if not d["roupa"] is Dictionary else _roupa_json(d["roupa"]))
	for campo: String in ["itens", "personalidade", "etiquetas"]:
		if d.has(campo):
			if not d[campo] is Array:
				return {"erro": "%s.%s tem de ser uma lista de textos" % [rotulo, campo]}
			if campo == "etiquetas":
				for livre: Variant in d[campo]:
					g_direto["etiquetas_livres"].append(str(livre))
			else:
				for item: Variant in d[campo]:
					frase.append(str(item))
	if d.has("trajes"):
		if not d["trajes"] is Array:
			return {"erro": "%s.trajes tem de ser uma lista: [\"festa\", \"trabalho\"]" % rotulo}
		for traje: Variant in d["trajes"]:
			frase.append("roupa de %s" % traje)
	if d.has("cores"):
		if not d["cores"] is Dictionary:
			return {"erro": "%s.cores tem de ser um objeto: {\"cabelo\": \"ruivo\", \"roupa\": \"#8fa6cc\"}" % rotulo}
		for alvo: Variant in d["cores"]:
			# A vírgula separa: sem ela, "olhos verde pele clara" lê "verde pele" e a pele fica sem a cor dela.
			frase.append("%s %s," % [alvo, d["cores"][alvo]])
	if d.has("descricao"):
		frase.append(str(d["descricao"]))
	var tokens := Vocabulario.tokenizar(" ".join(frase).trim_suffix(",").replace("_", " "))
	var g := _analisar(tokens, voc)
	g["origem"] = "json"
	g["descritivo"] = true
	g["texto"] = "%s: %s" % [rotulo, g["texto"]]
	if d.has("quantidade"):
		g["quantidade"] = quantidade
	for chave: String in ["sexo", "perfil", "classe"]:
		if not g_direto[chave].is_empty():
			g[chave] = g_direto[chave]
	g["etiquetas_livres"] = g_direto["etiquetas_livres"]
	for texto: String in nao_entendi:
		g["nao_entendi"].append(texto)
	if d.has("nome"):
		g["nome"] = str(d["nome"]).left(60)
	if d.has("profissao"):
		g["profissao"] = str(d["profissao"]).left(60)
	if d.has("frase"):
		g["frase"] = str(d["frase"]).left(200)
	if d.has("pecas"):
		if not d["pecas"] is Dictionary:
			return {"erro": "%s.pecas tem de ser um objeto: {\"cabelo\": \"cabelo_f05\"}" % rotulo}
		for encaixe: Variant in d["pecas"]:
			g["pecas_ids"][str(encaixe)] = str(d["pecas"][encaixe])
			g["entendido"].append("peça %s: %s" % [encaixe, d["pecas"][encaixe]])
	if d.has("formas"):
		if not d["formas"] is Dictionary:
			return {"erro": "%s.formas tem de ser um objeto: {\"corpo_busto\": 0.5}" % rotulo}
		for forma: Variant in d["formas"]:
			if d["formas"][forma] is int or d["formas"][forma] is float:
				g["controles"].append({"forma": str(forma), "valor": float(d["formas"][forma])})
				g["entendido"].append("forma %s: %s" % [forma, d["formas"][forma]])
			else:
				g["nao_entendi"].append("forma \"%s\": o valor tem de ser um número de -1 a 1" % forma)
	return g


static func _como_texto(valor: Variant) -> String:
	if valor is Array:
		return " ".join(PackedStringArray(valor.map(func(v: Variant) -> String: return str(v))))
	return str(valor)


static func _cabelo_json(d: Dictionary) -> String:
	return "cabelo %s %s" % [_como_texto(d.get("estilo", "")), _como_texto(d.get("cor", ""))]


static func _roupa_json(d: Dictionary) -> String:
	return "roupa %s %s" % [_como_texto(d.get("tipo", d.get("peca", ""))), _como_texto(d.get("cor", ""))]
