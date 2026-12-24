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

const FORMATO := "fabrica_estado"
const VERSAO := 1
const EXTENSAO := "estado.json"

## Id da receita a que este estado pertence.
var npc: String = ""
var versao: int = VERSAO
var modulos: Dictionary = {}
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


## Como o NPC está agora: os módulos da receita com os do estado por cima. Nada muda nos dois.
func modulos_atuais(receita: ReceitaNpc) -> Dictionary:
	return ValoresModulos.somar(receita.modulos, modulos)


func para_dicionario() -> Dictionary:
	var d := {"formato": FORMATO, "versao": versao, "npc": npc, "modulos": modulos.duplicate(true)}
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
	for campo: String in d:
		if not campo in ["formato", "versao", "npc", "modulos"]:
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
