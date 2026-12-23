@tool
extends RefCounted
## Lista as peças de uma base, lendo o catalogo.json feito por ferramentas/blender/separar.py.

const PerfilDeBase := preload("perfil_de_base.gd")


class Peca:
	extends RefCounted
	var id: String
	var encaixe: String
	var caminho: String
	var caminho_previa: String
	var caminho_mascara: String
	## Quanto a sola levanta o personagem, em milímetros.
	var salto_mm: float
	var avisos: PackedStringArray


var perfil: PerfilDeBase
var pasta: String
var erro: String = ""
var _pecas: Dictionary[String, Peca] = {}
var _por_encaixe: Dictionary[String, Array] = {}


func _init(perfil_: PerfilDeBase, pasta_personagens: String) -> void:
	perfil = perfil_
	pasta = pasta_personagens.path_join(perfil.pasta)
	recarregar()


func recarregar() -> void:
	erro = ""
	_pecas.clear()
	_por_encaixe.clear()
	var caminho := pasta.path_join(perfil.arquivo_catalogo)
	if not FileAccess.file_exists(caminho):
		erro = "Catálogo não encontrado: %s (rode ferramentas/blender/separar.py)" % caminho
		return
	var dados: Variant = JSON.parse_string(FileAccess.get_file_as_string(caminho))
	if not (dados is Dictionary and dados.get("pecas") is Array):
		erro = "Catálogo ilegível: %s" % caminho
		return
	for item: Variant in dados["pecas"]:
		if not item is Dictionary:
			continue
		var tipo := str(item.get("tipo", ""))
		var nome := str(item.get("nome", ""))
		if nome.is_empty() or not perfil.encaixes.has(tipo):
			continue  # O próprio corpo também aparece na lista.
		var campos := {"tipo": tipo, "nome": nome}
		var peca := Peca.new()
		peca.id = nome
		peca.encaixe = tipo
		peca.caminho = pasta.path_join(perfil.formato_peca.format(campos))
		peca.caminho_previa = pasta.path_join(perfil.formato_previa.format(campos))
		peca.caminho_mascara = pasta.path_join(perfil.formato_mascara.format(campos))
		peca.salto_mm = float(item.get("salto_mm", 0.0))
		peca.avisos = PackedStringArray(item.get("avisos", []))
		_pecas[nome] = peca
		if not _por_encaixe.has(tipo):
			_por_encaixe[tipo] = []
		_por_encaixe[tipo].append(peca)


func caminho_corpo() -> String:
	return pasta.path_join(perfil.arquivo_corpo)


func peca(id: String) -> Peca:
	return _pecas.get(id)


func do_encaixe(encaixe: String) -> Array[Peca]:
	var lista: Array[Peca] = []
	lista.assign(_por_encaixe.get(encaixe, []))
	return lista


func total() -> int:
	return _pecas.size()
