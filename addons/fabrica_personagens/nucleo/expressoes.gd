@tool
extends RefCounted
## Expressões do rosto: neutro, feliz, triste, cansado, assustado, chorando, rindo e bravo, e as que você criar. Cada
## uma é dado (expressoes/*.expressoes.json, as do plugin e as do projeto): um nome para um conjunto de formas do rosto
## do VRoid (`Fcl_...`, são 57), com o peso de cada uma na intensidade 1. Nada de código para criar outra.
##
## A receita guarda a expressão padrão do NPC (`expressao` e `expressao_forca`); o que muda durante o jogo é estado
## (execucao/rosto_vivo.gd). Quem põe a expressão num modelo e faz piscar e olhar é o RostoVivo, que o jogo também usa.
## Formato em docs/RECEITA_NPC.md.

const Configuracao := preload("configuracao.gd")
const Dados := preload("dados.gd")
const RostoVivo := preload("../execucao/rosto_vivo.gd")

const EXTENSAO := ".expressoes.json"
const NEUTRO := "neutro"
## Sem expressão na receita, o NPC fica neutro.
const PADRAO := NEUTRO
const FORMA_MAXIMA := 1.0
## No personagem montado, as `regras` do rosto da base dele (PerfilDeBase.rosto). Sem isto, o rosto é o do VRoid.
const META_REGRAS := &"regras_do_rosto"

static var _do_projeto: RefCounted

## id -> a expressão, como está no arquivo.
var expressoes: Dictionary[String, Dictionary] = {}
## Arquivos que não deu para ler.
var erros: PackedStringArray = []


## Com o mesmo id, vale a expressão da pasta do projeto.
func _init(pastas: Array[String] = [Configuracao.PASTA_EXPRESSOES_DO_PLUGIN, Configuracao.pasta_expressoes()]) -> void:
	for pasta: String in pastas:
		if not DirAccess.dir_exists_absolute(pasta):
			continue
		for arquivo: String in DirAccess.get_files_at(pasta):
			if arquivo.ends_with(EXTENSAO):
				_ler_arquivo(pasta.path_join(arquivo))


## As do plugin e do projeto, lidas uma vez. "de_novo" relê os arquivos.
static func do_projeto(de_novo: bool = false) -> RefCounted:
	if _do_projeto == null or de_novo:
		_do_projeto = new()
	return _do_projeto


## As que valem num NPC desta base (id -> expressão): as do projeto, com as da base no lugar das de mesmo id, sem as que o
## rosto dela não sabe fazer. `formas` são os nomes que o rosto tem.
func para_a_base(rosto_da_base: Dictionary, formas: PackedStringArray, para_crianca: bool = false) -> Dictionary:
	var todas := self
	if not str(rosto_da_base.get("expressoes", "")).is_empty():
		todas = _sem_arquivos()
		todas.expressoes = expressoes.duplicate()
		todas._ler_arquivo(str(rosto_da_base["expressoes"]))
	var saida := {}
	for e: Dictionary in todas.lista(para_crianca):
		var pesos: Dictionary = e.get("formas", {})
		if pesos.is_empty() or pesos.keys().any(func(f: String) -> bool: return formas.has(f)):
			saida[str(e["id"])] = e
	return saida


static func _sem_arquivos() -> RefCounted:
	var nenhuma: Array[String] = []
	return new(nenhuma)


func _ler_arquivo(caminho: String) -> void:
	var lido := Dados.de_texto(FileAccess.get_file_as_string(caminho))
	var d: Dictionary = lido["dados"] if lido["dados"] != null else {}
	if not d.get("expressoes") is Array:
		erros.append("%s: esperava {\"expressoes\": [...]} %s" % [caminho.get_file(), lido["erro"]])
		return
	for e: Variant in d["expressoes"]:
		if not e is Dictionary or not Dados.id_simples(str(e.get("id", "")), 2, 24):
			erros.append("%s: expressão sem id válido" % caminho.get_file())
			continue
		if not e.get("formas", {}) is Dictionary:
			erros.append("%s: %s: esperava \"formas\" com o peso de cada forma do rosto" % [caminho.get_file(), e["id"]])
			continue
		expressoes[str(e["id"])] = Dados.arrumar(e)


## As expressões na ordem da tela. Para criança, só as que servem a ela.
func lista(para_crianca: bool = false) -> Array[Dictionary]:
	var saida: Array[Dictionary] = []
	for id: String in expressoes:
		if not para_crianca or serve_a_crianca(id):
			saida.append(expressoes[id])
	saida.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("ordem", 100)) < int(b.get("ordem", 100)) if a.get("ordem") != b.get("ordem") else str(a["id"]) < str(b["id"]))
	return saida


func achar(id: String) -> Dictionary:
	return expressoes.get(id, {})


func conhece(id: String) -> bool:
	return expressoes.has(id)


## Criança usa as expressões comuns de criança: todas, menos as que o arquivo marca com "crianca": false.
func serve_a_crianca(id: String) -> bool:
	return expressoes.has(id) and expressoes[id].get("crianca", true) != false


func nome_de(id: String, sexo: String) -> String:
	var e := achar(id)
	return str(e.get("nome_f", e.get("nome", id))) if sexo == "f" else str(e.get("nome", id))


## O dicionário que o RostoVivo usa (id -> expressão).
func para_o_rosto() -> Dictionary:
	return expressoes.duplicate()


## O que está estranho numa expressão: forma que o rosto do VRoid não tem, ou peso fora de 0 a 1. `nomes_das_formas` são os
## nomes que o modelo tem (veja `formas_do_modelo`). Vazio = tudo certo.
func conferir(id: String, nomes_das_formas: PackedStringArray) -> PackedStringArray:
	var avisos := PackedStringArray()
	var formas: Dictionary = achar(id).get("formas", {})
	for nome: String in formas:
		if not nomes_das_formas.has(nome):
			avisos.append("%s: o rosto não tem a forma %s" % [id, nome])
		var peso: Variant = formas[nome]
		if not (peso is int or peso is float) or float(peso) < 0.0 or float(peso) > FORMA_MAXIMA:
			avisos.append("%s: %s: esperava um peso de 0 a 1" % [id, nome])
	return avisos


## Os nomes das formas do rosto de um personagem montado.
static func formas_do_modelo(personagem: Node, regras: Dictionary = {}) -> PackedStringArray:
	var nomes := PackedStringArray()
	if regras.is_empty():
		regras = personagem.get_meta(META_REGRAS, {})
	var rosto := RostoVivo.achar_rosto(personagem, regras)
	if rosto != null:
		for i: int in rosto.mesh.get_blend_shape_count():
			nomes.append(str(rosto.mesh.get_blend_shape_name(i)))
	return nomes


## O rosto vivo do personagem: o que já está nele, ou um novo, parado (sem piscar, para a prévia não gastar à toa).
func rosto_de(personagem: Node3D, semente: int = 0) -> Node:
	var rosto := personagem.get_node_or_null(^"RostoVivo")
	if rosto == null:
		var regras: Dictionary = personagem.get_meta(META_REGRAS, {})
		var delas := para_o_rosto() if regras.is_empty() else para_a_base(regras, formas_do_modelo(personagem, regras))
		rosto = RostoVivo.para(personagem, delas, semente, regras)
		if rosto != null:
			rosto.ativo = false
	return rosto


## Põe a expressão no modelo, na hora e parada. Devolve false se o modelo não tem rosto com expressões.
func aplicar(personagem: Node3D, id: String, intensidade: float = 1.0) -> bool:
	var rosto := rosto_de(personagem)
	if rosto == null:
		return false
	rosto.expressao(id if conhece(id) else NEUTRO, intensidade, 0.0)
	return true
