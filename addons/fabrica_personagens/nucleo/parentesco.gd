@tool
extends RefCounted
## Quem é pai, mãe e filho de quem, pelo id fixo dos NPCs. A receita do filho guarda os ids dos pais em
## "parentesco": {"pais": [...]}; os filhos de um NPC são achados varrendo as receitas da pasta (e o
## campo "filhos" de uma receita escrita à mão também vale). Nada disto mexe no arquivo dos pais.

const ReceitaNpc := preload("receita_npc.gd")


## Os ids dos pais gravados na receita.
static func pais_de(receita: ReceitaNpc) -> PackedStringArray:
	return _ids(receita, "pais")


## Os ids dos filhos que a própria receita lista (escritos à mão).
static func filhos_listados(receita: ReceitaNpc) -> PackedStringArray:
	return _ids(receita, "filhos")


## Todas as receitas da pasta (sem as subpastas): [{"caminho", "receita"}], na ordem do nome do arquivo.
static func varrer(pasta: String) -> Array[Dictionary]:
	var lista: Array[Dictionary] = []
	var arquivos := Array(DirAccess.get_files_at(pasta))
	arquivos.sort()
	for arquivo: String in arquivos:
		if not arquivo.ends_with("." + ReceitaNpc.EXTENSAO):
			continue
		var caminho := pasta.path_join(arquivo)
		var lida: ReceitaNpc = ReceitaNpc.carregar(caminho)
		if lida != null:
			lista.append({"caminho": caminho, "receita": lida})
	return lista


## As receitas da pasta cujos pais incluem o id, ou que o NPC com esse id lista como filhos.
## Cada item: {"caminho", "receita"}.
static func filhos_na_pasta(id: String, pasta: String) -> Array[Dictionary]:
	var todas := varrer(pasta)
	var listados := PackedStringArray()
	for item: Dictionary in todas:
		if (item["receita"] as ReceitaNpc).id == id:
			listados.append_array(filhos_listados(item["receita"]))
	return _so_os_que(todas, func(item: Dictionary) -> bool:
		var r: ReceitaNpc = item["receita"]
		return pais_de(r).has(id) or (not r.id.is_empty() and listados.has(r.id)))


## As receitas da pasta que são pais do NPC (pelos ids que ele guarda, ou por listarem ele como filho).
static func pais_na_pasta(receita: ReceitaNpc, pasta: String) -> Array[Dictionary]:
	var guardados := pais_de(receita)
	return _so_os_que(varrer(pasta), func(item: Dictionary) -> bool:
		var pai: ReceitaNpc = item["receita"]
		return not pai.id.is_empty() and (guardados.has(pai.id) or (not receita.id.is_empty() and filhos_listados(pai).has(receita.id))))


## Irmãos: as receitas da pasta que têm algum dos mesmos pais. O próprio NPC não entra.
static func irmaos_na_pasta(receita: ReceitaNpc, pasta: String) -> Array[Dictionary]:
	var pais := pais_de(receita)
	return _so_os_que(varrer(pasta), func(item: Dictionary) -> bool:
		var outra: ReceitaNpc = item["receita"]
		if not receita.id.is_empty() and outra.id == receita.id:
			return false
		return Array(pais_de(outra)).any(func(id: String) -> bool: return pais.has(id)))


static func _ids(receita: ReceitaNpc, lado: String) -> PackedStringArray:
	var ids := PackedStringArray()
	var lista: Variant = receita.parentesco.get(lado, [])
	if lista is Array:
		for id: Variant in lista:
			if id is String:
				ids.append(id)
	return ids


static func _so_os_que(itens: Array[Dictionary], serve: Callable) -> Array[Dictionary]:
	var saida: Array[Dictionary] = []
	for item: Dictionary in itens:
		if serve.call(item):
			saida.append(item)
	return saida
