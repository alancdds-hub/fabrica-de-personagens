@tool
extends RefCounted
## Uma cidade é um arquivo de texto do projeto (`res://cidades/<id>.cidade.json`) com quem já mora nela: o id e o nome do NPC,
## onde está a receita e os traços de aparência (nucleo/parecido.gd). É com eles que um pedido novo evita criar alguém
## parecido com quem já existe, mesmo em outro pedido, outro dia. Nome de cidade é livre, não há lista: a primeira vez que
## ela aparece num pedido o arquivo nasce. O plugin só acrescenta moradores; para tirar um, apague a linha dele (ou o arquivo).
##
##     {"formato": "fabrica_cidade", "versao": 1, "id": "vila_do_moinho", "nome": "Vila do Moinho",
##      "moradores": [{"id": "npc_...", "nome": "Ana", "sexo": "f", "perfil": "campones", "receita": "res://receitas/ana.npc.json",
##                     "tracos": {...}}]}

const Dados := preload("dados.gd")
const DefinicaoModulo := preload("definicao_modulo.gd")
const ReceitaNpc := preload("receita_npc.gd")
const Parecido := preload("parecido.gd")

const EXTENSAO := ".cidade.json"
const VERSAO := 1
const FORMATO := "fabrica_cidade"

var id := ""
var nome := ""
var pasta := ""
var moradores: Array[Dictionary] = []
## Por que não deu para abrir (nome impossível, arquivo ilegível...).
var erro := ""


## "Vila do Moinho" -> "vila_do_moinho". Vazio se o nome não serve.
static func id_de(texto: String) -> String:
	var simples := DefinicaoModulo.simplificar(texto.strip_edges())
	return simples if Dados.id_simples(simples, 2, 40) else ""


## Abre a cidade pelo nome ou pelo id; sem arquivo, é uma cidade nova e vazia.
static func abrir(texto: String, pasta_das_cidades: String) -> RefCounted:
	var cidade: RefCounted = new()
	cidade.pasta = pasta_das_cidades
	cidade.id = id_de(texto)
	cidade.nome = texto.strip_edges()
	if cidade.id.is_empty():
		cidade.erro = "o nome da cidade \"%s\" não serve: use letras, números e espaço, de 2 a 40" % texto
		return cidade
	var caminho: String = cidade.caminho()
	if FileAccess.file_exists(caminho):
		var lido := Dados.de_texto(FileAccess.get_file_as_string(caminho))
		if lido["dados"] == null or lido["dados"].get("moradores", []) is not Array:
			cidade.erro = "não consegui ler %s (%s)" % [caminho, lido["erro"] if lido["dados"] == null else "faltou a lista \"moradores\""]
			return cidade
		cidade.nome = str(lido["dados"].get("nome", cidade.nome))
		for morador: Variant in lido["dados"]["moradores"]:
			if morador is Dictionary and morador.get("tracos") is Dictionary:
				cidade.moradores.append(morador)
	return cidade


func caminho() -> String:
	return pasta.path_join(id + EXTENSAO)


## Os traços de todos os moradores, para comparar.
func tracos() -> Array[Dictionary]:
	var lista: Array[Dictionary] = []
	for morador: Dictionary in moradores:
		lista.append(morador["tracos"])
	return lista


## Põe o NPC na cidade (se já mora, troca a linha dele). A receita tem de ter id.
func acrescentar(receita: ReceitaNpc, caminho_da_receita: String) -> void:
	var morador := {
		"id": receita.id, "nome": str(receita.ficha.get("nome", "")), "sexo": receita.sexo, "perfil": receita.perfil,
		"receita": caminho_da_receita, "tracos": Parecido.tracos(receita),
	}
	for i: int in moradores.size():
		if moradores[i].get("id", "") == receita.id and not receita.id.is_empty():
			moradores[i] = morador
			return
	moradores.append(morador)


func salvar() -> Error:
	if not erro.is_empty():
		return ERR_INVALID_DATA
	return Dados.gravar(caminho(), {"formato": FORMATO, "versao": VERSAO, "id": id, "nome": nome, "moradores": moradores})


## Resumo para a lista de cidades: {"id", "nome", "moradores"}.
static func resumo_das_cidades(pasta_das_cidades: String) -> Array[Dictionary]:
	var lista: Array[Dictionary] = []
	if not DirAccess.dir_exists_absolute(pasta_das_cidades):
		return lista
	var arquivos := Array(DirAccess.get_files_at(pasta_das_cidades))
	arquivos.sort()
	for arquivo: String in arquivos:
		if arquivo.ends_with(EXTENSAO):
			var cidade := abrir(arquivo.trim_suffix(EXTENSAO), pasta_das_cidades)
			if cidade.erro.is_empty():
				lista.append({"id": cidade.id, "nome": cidade.nome, "moradores": cidade.moradores.size()})
	return lista
