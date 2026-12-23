@tool
extends RefCounted
## Receita de um NPC: só texto (ids, cores e números), nenhuma arte.
## Um arquivo .npc.json por personagem. Formato explicado em docs/RECEITA_NPC.md.

const PerfilDeBase := preload("perfil_de_base.gd")

const VERSAO := 1
const EXTENSAO := "npc.json"
const TIPOS: Array[String] = ["personagem", "monstro"]

var tipo: String = "personagem"
var fonte: String = ""
var estilo: String = ""
## Id do PerfilDeBase. O resto da receita não supõe nada sobre a base.
var base: String = ""
var sexo: String = ""
var semente: int = 0
var perfil: String = ""
var classe: String = ""
var regiao: String = ""
## encaixe -> id da peça
var pecas: Dictionary[String, String] = {}
## alvo -> cor
var cores: Dictionary[String, Color] = {}
## nome da forma -> valor, de -1 a 1
var formas: Dictionary[String, float] = {}
var decalques: Array = []
var travas: PackedStringArray = []
var ficha: Dictionary[String, String] = {"nome": "", "profissao": "", "frase": ""}
var animacoes: PackedStringArray = []
## Campos que esta versão não conhece: voltam iguais para o arquivo.
var desconhecidos: Dictionary = {}
## Problemas da última leitura. Vazio = tudo certo.
var avisos: PackedStringArray = []


func usar_base(perfil_base: PerfilDeBase) -> void:
	base = perfil_base.id
	fonte = perfil_base.fonte
	estilo = perfil_base.estilo
	sexo = perfil_base.sexo


## Veste a peça e tira as que não combinam com ela. Id vazio tira a peça do encaixe.
func vestir(encaixe: String, id: String, perfil_base: PerfilDeBase) -> void:
	if id.is_empty():
		pecas.erase(encaixe)
		return
	for outro: String in pecas.keys():
		if perfil_base.conflitam(encaixe, outro):
			pecas.erase(outro)
	pecas[encaixe] = id


## Nome da trava de uma cor. Peças usam só o nome do encaixe, e "cabelo" é peça e também cor.
static func trava_de_cor(alvo: String) -> String:
	return "cor:" + alvo


## Nome da trava de um campo da ficha.
static func trava_de_ficha(campo: String) -> String:
	return "ficha:" + campo


func travado(chave: String) -> bool:
	return travas.has(chave)


func travar(chave: String, ligada: bool) -> void:
	var i := travas.find(chave)
	if ligada and i < 0:
		travas.append(chave)
	elif not ligada and i >= 0:
		travas.remove_at(i)


func para_dicionario() -> Dictionary:
	var cores_texto := {}
	for alvo: String in cores:
		cores_texto[alvo] = "#" + cores[alvo].to_html(cores[alvo].a < 1.0)
	var d := {
		"versao": VERSAO,
		"tipo": tipo,
		"fonte": fonte,
		"estilo": estilo,
		"base": base,
		"sexo": sexo,
		"semente": semente,
		"perfil": perfil,
		"classe": classe,
		"regiao": regiao,
		"pecas": pecas.duplicate(),
		"cores": cores_texto,
		"formas": formas.duplicate(),
		"decalques": decalques.duplicate(true),
		"travas": Array(travas),
		"ficha": ficha.duplicate(),
		"animacoes": Array(animacoes),
	}
	d.merge(desconhecidos.duplicate(true))
	return d


## Aceita receita incompleta ou editada à mão: o que vier errado vira aviso e fica no padrão.
static func de_dicionario(d: Dictionary) -> RefCounted:
	var r: RefCounted = new()
	r._ler(d)
	return r


func _ler(d: Dictionary) -> void:
	var versao: Variant = d.get("versao", VERSAO)
	if not (versao is int or versao is float):
		avisos.append("versao: esperava número")
	elif int(versao) > VERSAO:
		avisos.append("receita da versão %d, mais nova que o plugin (%d)" % [int(versao), VERSAO])
	for campo: String in ["tipo", "fonte", "estilo", "base", "sexo", "perfil", "classe", "regiao"]:
		if d.has(campo):
			if d[campo] is String:
				set(campo, d[campo])
			else:
				avisos.append("%s: esperava texto" % campo)
	if not TIPOS.has(tipo):
		avisos.append("tipo desconhecido: %s" % tipo)
	if base.is_empty():
		avisos.append("base: falta dizer qual base usar")
	var valor_semente: Variant = d.get("semente", 0)
	if valor_semente is int or valor_semente is float:
		semente = int(valor_semente)
	else:
		avisos.append("semente: esperava número")

	var lidas: Dictionary = _pegar(d, "pecas", TYPE_DICTIONARY, {})
	for encaixe: Variant in lidas:
		if lidas[encaixe] is String and not lidas[encaixe].is_empty():
			pecas[str(encaixe)] = lidas[encaixe]
		elif lidas[encaixe] != null and not lidas[encaixe] is String:
			avisos.append("pecas.%s: esperava o id da peça" % encaixe)
	var lidas_cores: Dictionary = _pegar(d, "cores", TYPE_DICTIONARY, {})
	for alvo: Variant in lidas_cores:
		if lidas_cores[alvo] is String and Color.html_is_valid(lidas_cores[alvo]):
			cores[str(alvo)] = Color.html(lidas_cores[alvo])
		else:
			avisos.append("cores.%s: esperava #rrggbb" % alvo)
	var lidas_formas: Dictionary = _pegar(d, "formas", TYPE_DICTIONARY, {})
	for nome: Variant in lidas_formas:
		if lidas_formas[nome] is int or lidas_formas[nome] is float:
			formas[str(nome)] = clampf(lidas_formas[nome], -1.0, 1.0)
		else:
			avisos.append("formas.%s: esperava número de -1 a 1" % nome)
	var lida_ficha: Dictionary = _pegar(d, "ficha", TYPE_DICTIONARY, {})
	for campo: Variant in lida_ficha:
		ficha[str(campo)] = str(lida_ficha[campo])
	decalques = _pegar(d, "decalques", TYPE_ARRAY, []).duplicate(true)
	for item: Variant in _pegar(d, "travas", TYPE_ARRAY, []):
		travas.append(str(item))
	for item: Variant in _pegar(d, "animacoes", TYPE_ARRAY, []):
		animacoes.append(str(item))

	var conhecidos := para_dicionario()
	for campo: Variant in d:
		if not conhecidos.has(campo):
			desconhecidos[campo] = d[campo]


func _pegar(d: Dictionary, campo: String, tipo_esperado: int, padrao: Variant) -> Variant:
	if not d.has(campo) or d[campo] == null:
		return padrao
	if typeof(d[campo]) == tipo_esperado:
		return d[campo]
	avisos.append("%s: formato inesperado" % campo)
	return padrao


## Grava num arquivo temporário e só depois troca, para nunca deixar uma receita pela metade.
func salvar(caminho: String) -> Error:
	var pasta := caminho.get_base_dir()
	var err := DirAccess.make_dir_recursive_absolute(pasta)
	if err != OK:
		return err
	var temporario := caminho + ".novo"
	var arquivo := FileAccess.open(temporario, FileAccess.WRITE)
	if arquivo == null:
		return FileAccess.get_open_error()
	var gravou := arquivo.store_string(JSON.stringify(para_dicionario(), "\t", false) + "\n")
	arquivo.close()
	if not gravou:
		DirAccess.remove_absolute(temporario)
		return ERR_FILE_CANT_WRITE
	return DirAccess.rename_absolute(temporario, caminho)


## Devolve null se o arquivo não existir ou não for uma receita.
static func carregar(caminho: String) -> RefCounted:
	if not FileAccess.file_exists(caminho):
		return null
	var lida := de_texto(FileAccess.get_file_as_string(caminho))
	if lida["receita"] == null:
		push_warning("Receita ilegível: %s (%s)" % [caminho, lida["erro"]])
	return lida["receita"]


## {"receita", "erro"}: a receita escrita no texto, ou null e o porquê (JSON cortado, por exemplo).
static func de_texto(texto: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(texto) != OK:
		return {"receita": null, "erro": "linha %d: %s" % [json.get_error_line() + 1, json.get_error_message()]}
	if not json.data is Dictionary:
		return {"receita": null, "erro": "não é uma receita"}
	return {"receita": de_dicionario(json.data), "erro": ""}
