@tool
extends RefCounted
## O que muda num NPC durante o jogo, separado da receita: a receita é como ele foi feito; o estado, como
## ele está. Liga-se à receita pelo id fixo. Um .estado.json, ou um pedaço do save do jogo: é só JSON, e
## o jogo lê e grava sem o plugin (exemplo em docs/RECEITA_NPC.md).
##
## Guarda módulos no mesmo formato da receita, só com o que mudou. O valor do estado vale mais que o da
## receita, e o vazio ("") diz que o NPC perdeu o que tinha.

const Dados := preload("dados.gd")
const DefinicaoModulo := preload("definicao_modulo.gd")
const ReceitaNpc := preload("receita_npc.gd")
const ValoresModulos := preload("valores_modulos.gd")
const Desenhos := preload("desenhos.gd")

const FORMATO := "fabrica_estado"
const VERSAO := 1
const EXTENSAO := "estado.json"

## Id da receita a que este estado pertence.
var npc: String = ""
var versao: int = VERSAO
var modulos: Dictionary = {}
## O que se vê no corpo e na roupa agora: {"sujeira": {"intensidade": 0.6}, "cicatriz": {"intensidade": 1.0, "lugar":
## "antebraco_d"}}. Só a intensidade, em número, também vale: {"sujeira": 0.6}. Quem mostra é execucao/marcas_vivas.gd.
var marcas: Dictionary = {}
var desconhecidos: Dictionary = {}
## Problemas da última leitura. Vazio = tudo certo.
var avisos: PackedStringArray = []


## Estado novo, sem mudança nenhuma. A receita precisa já ter id (ganha ao ser salva).
static func do_npc(receita: ReceitaNpc) -> RefCounted:
	var e: RefCounted = new()
	e.npc = receita.id
	return e


## Muda um campo só neste estado; a receita fica como está. Devolve por que não deu, ou "".
func definir(definicao: DefinicaoModulo, campo: String, valor: Variant) -> String:
	return ValoresModulos.definir(modulos, definicao, campo, valor, true)


## Põe, muda ou (com intensidade 0) tira uma marca. Devolve por que não deu, ou "". Criança só recebe as de criança.
func marcar(id: String, intensidade: float, lugar: String = "", crianca: bool = false) -> String:
	var desenhos: Desenhos = Desenhos.do_projeto()
	var marca := desenhos.marca(id)
	if marca.is_empty():
		return "não conheço a marca \"%s\"" % id
	if not Desenhos.MarcasVivas.serve(marca, crianca):
		return "a marca \"%s\" não é de criança" % id
	if not lugar.is_empty() and not lugar in marca.get("lugares", []):
		return "a marca \"%s\" não vai em \"%s\"" % [id, lugar]
	if intensidade <= 0.0:
		marcas.erase(id)
		return ""
	if not str(marca.get("grupo", "")).is_empty():
		for outra: String in marcas.keys():
			if outra != id and desenhos.marca(outra).get("grupo", "") == marca["grupo"]:
				marcas.erase(outra)
	marcas[id] = {"intensidade": clampf(intensidade, 0.0, 1.0)}
	if not lugar.is_empty():
		marcas[id]["lugar"] = lugar
	return ""


## Como o NPC está agora: os módulos da receita com os do estado por cima. Nada muda nos dois.
func modulos_atuais(receita: ReceitaNpc) -> Dictionary:
	return ValoresModulos.somar(receita.modulos, modulos)


func para_dicionario() -> Dictionary:
	var d := {"formato": FORMATO, "versao": versao, "npc": npc, "modulos": modulos.duplicate(true)}
	if not marcas.is_empty():
		d["marcas"] = marcas.duplicate(true)
	d.merge(desconhecidos.duplicate(true))
	return d


static func de_dicionario(bruto: Dictionary) -> RefCounted:
	var e: RefCounted = new()
	var d: Dictionary = Dados.arrumar(bruto)
	if d.get("versao", VERSAO) is int:
		e.versao = maxi(d.get("versao", VERSAO), VERSAO)
	if e.versao > VERSAO:
		e.avisos.append("estado da versão %d, mais nova que o plugin (%d)" % [e.versao, VERSAO])
	if d.get("npc") is String and ReceitaNpc.id_valido(d["npc"]):
		e.npc = d["npc"]
	else:
		e.avisos.append("npc: falta o id do NPC")
	if d.get("modulos", {}) is Dictionary:
		e.modulos = d.get("modulos", {})
	else:
		e.avisos.append("modulos: formato inesperado")
	if d.get("marcas", {}) is Dictionary:
		for id: String in d.get("marcas", {}):
			var v: Variant = d["marcas"][id]
			var quanto: Variant = v.get("intensidade", 1.0) if v is Dictionary else v
			if quanto is int or quanto is float:
				e.marcas[id] = v.duplicate(true) if v is Dictionary else {}
				e.marcas[id]["intensidade"] = clampf(quanto, 0.0, 1.0)
			else:
				e.avisos.append("marcas.%s: esperava um número de 0 a 1" % id)
	else:
		e.avisos.append("marcas: formato inesperado")
	for campo: String in d:
		if not campo in ["formato", "versao", "npc", "modulos", "marcas"]:
			e.desconhecidos[campo] = d[campo]
	return e


## {"estado", "erro"}.
static func de_texto(texto: String) -> Dictionary:
	var lido := Dados.de_texto(texto)
	if lido["dados"] == null:
		return {"estado": null, "erro": lido["erro"]}
	if not (lido["dados"].get("formato") is String and lido["dados"]["formato"] == FORMATO):
		return {"estado": null, "erro": "não é um estado de NPC"}
	return {"estado": de_dicionario(lido["dados"]), "erro": ""}


static func caminho_de(pasta: String, id_do_npc: String) -> String:
	return pasta.path_join("%s.%s" % [id_do_npc, EXTENSAO])


func salvar(pasta: String) -> Error:
	return Dados.gravar(caminho_de(pasta, npc), para_dicionario()) if ReceitaNpc.id_valido(npc) else ERR_UNCONFIGURED


## O estado guardado deste NPC, ou null se não houver (ou estiver ilegível, com aviso no console).
static func carregar(pasta: String, id_do_npc: String) -> RefCounted:
	var caminho := caminho_de(pasta, id_do_npc)
	if not ReceitaNpc.id_valido(id_do_npc) or not FileAccess.file_exists(caminho):
		return null
	var lido := de_texto(FileAccess.get_file_as_string(caminho))
	if lido["estado"] == null:
		push_warning("Estado ilegível: %s (%s)" % [caminho, lido["erro"]])
	return lido["estado"]
