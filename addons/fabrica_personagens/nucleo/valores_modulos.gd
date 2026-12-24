@tool
extends RefCounted
## O que cada NPC tem nos módulos. Vale igual para a receita e para o estado, que guardam os dois:
##
##     "modulos": { "vida": { "versao": 1, "campos": { "sonho": "ver o mar" }, "livres": { "Medo de": "gatos" } } }
##
## "campos" são os da definição do módulo; "livres" é o que a pessoa quis acrescentar só naquele NPC.
## Módulo que este plugin não conhece, ou de versão mais nova, fica como está.

const DefinicaoModulo := preload("definicao_modulo.gd")

const LIVRES_MAXIMO := 200


static func tem(modulos: Dictionary, id: String) -> bool:
	return modulos.has(id)


## Põe o módulo no NPC, ainda sem nada preenchido. Se já estiver, não muda nada.
static func adicionar(modulos: Dictionary, definicao: DefinicaoModulo) -> void:
	if not modulos.has(definicao.id):
		modulos[definicao.id] = {"versao": definicao.versao, "campos": {}}


static func remover(modulos: Dictionary, id: String) -> void:
	modulos.erase(id)


static func valor(modulos: Dictionary, id: String, campo: String, padrao: Variant = null) -> Variant:
	return _parte(modulos, id, "campos").get(campo, padrao)


static func livres(modulos: Dictionary, id: String) -> Dictionary:
	return _parte(modulos, id, "livres").duplicate(true)


## Escreve num campo do módulo. Devolve por que não deu, ou "". Texto ou lista vazia apaga o campo; com
## "guardar_vazio" fica o vazio escrito (o estado usa, para dizer que o NPC perdeu o que tinha).
static func definir(modulos: Dictionary, definicao: DefinicaoModulo, campo: String, novo: Variant,
		guardar_vazio: bool = false) -> String:
	if novo is PackedStringArray:
		novo = Array(novo)
	var erro := definicao.erro_do_valor(campo, novo)
	if erro.is_empty():
		erro = _preparar(modulos, definicao.id, "campos", definicao.versao)
	if not erro.is_empty():
		return erro
	var campos: Dictionary = modulos[definicao.id]["campos"]
	if not guardar_vazio and (novo is String or novo is Array) and novo.is_empty():
		campos.erase(campo)
	else:
		campos[campo] = novo.duplicate(true) if novo is Array else novo
	return ""


## Campo livre: qualquer nome e qualquer texto, em qualquer módulo. Texto vazio apaga.
static func definir_livre(modulos: Dictionary, id: String, nome: String, texto: String) -> String:
	nome = nome.strip_edges()
	if nome.is_empty() or nome.length() > DefinicaoModulo.NOME_MAXIMO:
		return "O nome do campo livre deve ter de 1 a %d letras" % DefinicaoModulo.NOME_MAXIMO
	if texto.length() > DefinicaoModulo.TEXTO_MAXIMO:
		return "%s: texto grande demais (máximo %d letras)" % [nome, DefinicaoModulo.TEXTO_MAXIMO]
	var erro := _preparar(modulos, id, "livres", 1)
	if not erro.is_empty():
		return erro
	var parte: Dictionary = modulos[id]["livres"]
	if texto.is_empty():
		parte.erase(nome)
	elif parte.size() >= LIVRES_MAXIMO and not parte.has(nome):
		return "Campos livres demais (máximo %d)" % LIVRES_MAXIMO
	else:
		parte[nome] = texto
	if parte.is_empty():
		modulos[id].erase("livres")
	return ""


## Problemas para mostrar na tela. Nada é apagado nem consertado sozinho.
static func conferir(modulos: Dictionary, definicoes: Array[DefinicaoModulo]) -> PackedStringArray:
	var avisos := PackedStringArray()
	for id: String in modulos:
		var definicao: DefinicaoModulo = null
		for d: DefinicaoModulo in definicoes:
			if d.id == id:
				definicao = d
		if definicao == null:
			avisos.append("%s: módulo não instalado; os dados dele ficam guardados" % id)
			continue
		if not (modulos[id] is Dictionary and modulos[id].get("campos", {}) is Dictionary):
			avisos.append("%s: formato que esta versão não conhece; ficou como estava" % definicao.nome)
			continue
		var versao: Variant = modulos[id].get("versao", 1)
		if versao is int and versao > definicao.versao:
			avisos.append("%s: o NPC usa a versão %d e aqui só há a %d" % [definicao.nome, versao, definicao.versao])
		var campos := _parte(modulos, id, "campos")
		for campo: String in campos:
			if definicao.campo(campo).is_empty():
				avisos.append("%s: o campo %s não está mais no módulo; o valor fica guardado" % [definicao.nome, campo])
			elif not campos[campo] in [null, ""]:
				var erro := definicao.erro_do_valor(campo, campos[campo])
				if not erro.is_empty():
					avisos.append("%s: %s" % [definicao.nome, erro])
	return avisos


## Os módulos da receita com os do estado por cima: como o NPC está agora. Nenhum dos dois muda.
static func somar(da_receita: Dictionary, do_estado: Dictionary) -> Dictionary:
	var soma := da_receita.duplicate(true)
	for id: String in do_estado:
		if not (soma.get(id) is Dictionary and do_estado[id] is Dictionary):
			soma[id] = do_estado[id].duplicate(true) if do_estado[id] is Dictionary else do_estado[id]
			continue
		for parte: String in do_estado[id]:
			var novo: Variant = do_estado[id][parte]
			if novo is Dictionary and soma[id].get(parte) is Dictionary:
				soma[id][parte].merge(novo.duplicate(true), true)
			elif parte != "versao" or not soma[id].has("versao"):
				soma[id][parte] = novo
	return soma


static func _parte(modulos: Dictionary, id: String, parte: String) -> Dictionary:
	var m: Variant = modulos.get(id)
	if m is Dictionary and m.get(parte) is Dictionary:
		return m[parte]
	return {}


## Deixa o módulo pronto para receber valor, sem passar por cima de formato que não conhece.
static func _preparar(modulos: Dictionary, id: String, parte: String, versao: int) -> String:
	if not modulos.has(id):
		modulos[id] = {"versao": versao, "campos": {}}
	var m: Variant = modulos[id]
	if not m is Dictionary or not m.get(parte, {}) is Dictionary:
		return "O módulo %s deste NPC está num formato que esta versão não conhece; não mexi nele" % id
	if not m.has(parte):
		m[parte] = {}
	if parte == "campos":
		var antiga: Variant = m.get("versao", 1)
		m["versao"] = maxi(versao, antiga) if antiga is int else versao
	return ""
