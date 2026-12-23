@tool
extends RefCounted
## Uma lista de NPCs guardada num .json: o histórico dos sorteios e os favoritos. O mais novo vem
## primeiro, e cada item é {"dna", "quando", "receita"}: a receita inteira, e o DNA para não repetir.
##
## Toda mudança relê o arquivo antes de gravar. Se ele existir e não der para ler, nada é gravado por
## cima: o que estava lá não se perde.

var caminho: String
## 0 = sem limite. Passando dele, o mais antigo sai.
var limite := 0
## Problema da última leitura ou gravação. Vazio = tudo certo.
var erro := ""


func _init(caminho_: String, limite_: int = 0) -> void:
	caminho = caminho_
	limite = limite_


func itens() -> Array[Dictionary]:
	erro = ""
	var lista: Array[Dictionary] = []
	if not FileAccess.file_exists(caminho):
		return lista
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(caminho)) != OK or not (
			json.data is Dictionary and json.data.get("itens") is Array):
		erro = "Não consegui ler %s; não vou gravar por cima" % caminho
		return lista
	for item: Variant in json.data["itens"]:
		if item is Dictionary and item.get("receita") is Dictionary and item.get("dna") is String:
			lista.append(item)
	return lista


func tem(dna: String) -> bool:
	return itens().any(func(item: Dictionary) -> bool: return item["dna"] == dna)


## Põe na frente. Com "sem_repetir", o mesmo NPC mais atrás sai; sem ele, só não entra duas vezes
## seguidas.
func adicionar(dna: String, receita: Dictionary, sem_repetir: bool = false) -> void:
	var lista := itens()
	if not erro.is_empty() or (not lista.is_empty() and lista[0]["dna"] == dna):
		return
	if sem_repetir:
		lista.assign(lista.filter(func(item: Dictionary) -> bool: return item["dna"] != dna))
	lista.push_front({
		"dna": dna,
		"quando": Time.get_datetime_string_from_system(false, true),
		"receita": receita.duplicate(true),
	})
	if limite > 0 and lista.size() > limite:
		lista.resize(limite)
	_gravar(lista)


func remover(dna: String) -> void:
	var lista := itens()
	if not erro.is_empty():
		return
	lista.assign(lista.filter(func(item: Dictionary) -> bool: return item["dna"] != dna))
	_gravar(lista)


func _gravar(lista: Array[Dictionary]) -> void:
	var falha := DirAccess.make_dir_recursive_absolute(caminho.get_base_dir())
	var temporario := caminho + ".novo"
	var arquivo := FileAccess.open(temporario, FileAccess.WRITE) if falha == OK else null
	if arquivo == null:
		erro = "Não consegui gravar %s" % caminho
		return
	var gravou := arquivo.store_string(JSON.stringify({"versao": 1, "itens": lista}, "\t", false) + "\n")
	arquivo.close()
	if not gravou or DirAccess.rename_absolute(temporario, caminho) != OK:
		DirAccess.remove_absolute(temporario)
		erro = "Não consegui gravar %s" % caminho
