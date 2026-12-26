extends Node
## O estoque de NPCs assados: quem existe na pasta, para o jogo povoar a cidade durante a partida sem montar ninguém. Lê o
## estoque.json que o plugin grava, sorteia com semente entre os que servem no pedido, carrega em segundo plano e não repete
## quem já está em uso.
##
##   var estoque := Estoque.abrir("res://npcs/estoque.json")      # preload("res://addons/fabrica_personagens/execucao/estoque.gd")
##   add_child(estoque)
##   estoque.chegou.connect(func(id: String, npc: Node3D) -> void: praca.add_child(npc))
##   estoque.pedir({"perfil": "aldeao", "idade": ["adulto", "velho"]}, semente)
##   estoque.devolver(id)                                         # ele saiu da cidade: pode aparecer de novo

## O NPC pedido está pronto, fora da árvore: quem recebe o põe onde quiser. Null se o arquivo não abriu.
signal chegou(id: String, npc: Node3D)

const CAMPOS_DO_FILTRO: Array[String] = ["id", "nome", "profissao", "tipo", "perfil", "classe", "sexo", "idade", "regiao"]

## id -> {"id", "cena", "nome", "perfil", "sexo", "idade", "regiao", "etiquetas", "trajes", "retrato"...}
var npcs: Dictionary = {}
var _em_uso: Dictionary = {}
## id -> tarefa que está carregando
var _tarefas: Dictionary = {}


static func abrir(arquivo: String = "res://npcs/estoque.json") -> Node:
	var estoque: Node = new()
	var lido: Variant = JSON.parse_string(FileAccess.get_file_as_string(arquivo)) if FileAccess.file_exists(arquivo) else null
	if lido is Dictionary and lido.get("npcs") is Array:
		for npc: Dictionary in lido["npcs"]:
			estoque.npcs[npc["id"]] = npc
	else:
		push_warning("Estoque: não consegui ler %s" % arquivo)
	return estoque


func _notification(o_que: int) -> void:
	if o_que == NOTIFICATION_PREDELETE:
		for tarefa: int in _tarefas.values():
			WorkerThreadPool.wait_for_task_completion(tarefa)


## Quem serve no pedido e não está em uso, sempre na mesma ordem. `filtro`: campo -> valor, ou lista de valores que servem;
## "etiquetas" pede que o NPC tenha todas as da lista. Filtro vazio = todos. "idade" de adulto é "adulto".
func disponiveis(filtro: Dictionary = {}) -> PackedStringArray:
	var ids := PackedStringArray()
	for id: String in npcs:
		if not _em_uso.has(id) and _serve(npcs[id], filtro):
			ids.append(id)
	ids.sort()
	return ids


static func _serve(npc: Dictionary, filtro: Dictionary) -> bool:
	for campo: String in filtro:
		var pedido: Variant = filtro[campo]
		if campo == "etiquetas":
			for etiqueta: String in pedido if pedido is Array or pedido is PackedStringArray else [str(pedido)]:
				if not npc.get("etiquetas", []).has(etiqueta):
					return false
		elif not campo in CAMPOS_DO_FILTRO:
			push_warning("Estoque: não sei filtrar por \"%s\"" % campo)
			return false
		elif pedido is Array or pedido is PackedStringArray:
			if not npc.get(campo, "") in pedido:
				return false
		elif npc.get(campo, "") != pedido:
			return false
	return true


## Sorteia um dos que servem e o marca em uso. A mesma semente, com os mesmos em uso, dá sempre o mesmo. "" se não há ninguém.
func escolher(filtro: Dictionary, semente: int) -> String:
	var ids := disponiveis(filtro)
	if ids.is_empty():
		return ""
	var sorte := RandomNumberGenerator.new()
	sorte.seed = semente
	var id := ids[sorte.randi_range(0, ids.size() - 1)]
	_em_uso[id] = true
	return id


## Escolhe e começa a carregar; o NPC vem no sinal `chegou`. Devolve o id, ou "" se não há ninguém assim.
func pedir(filtro: Dictionary, semente: int) -> String:
	var id := escolher(filtro, semente)
	if not id.is_empty():
		pedir_este(id)
	return id


## Carrega um NPC certo (o que estava no save, por exemplo), mesmo que já esteja em uso.
func pedir_este(id: String) -> void:
	_em_uso[id] = true
	if not npcs.has(id):
		chegou.emit.call_deferred(id, null)
	elif not _tarefas.has(id):
		_tarefas[id] = WorkerThreadPool.add_task(_carregar.bind(id, str(npcs[id]["cena"])))


## Ler o arquivo e criar os nós acontece no fio: o jogo só gasta para pôr o NPC na árvore.
func _carregar(id: String, cena: String) -> void:
	var pacote := load(cena) as PackedScene if ResourceLoader.exists(cena) else null
	_entregar.call_deferred(id, pacote.instantiate() if pacote != null else null)


func _entregar(id: String, npc: Node3D) -> void:
	WorkerThreadPool.wait_for_task_completion(_tarefas[id])
	_tarefas.erase(id)
	if npc != null and not _em_uso.has(id):
		npc.free()  # Devolvido antes de chegar.
		return
	chegou.emit(id, npc)


## O NPC saiu: pode ser sorteado de novo. Quem o tira da cena é o jogo.
func devolver(id: String) -> void:
	_em_uso.erase(id)


## Os ids em uso, para o jogo gravar junto com o save...
func em_uso() -> PackedStringArray:
	return PackedStringArray(_em_uso.keys())


## ...e para dizer ao estoque quem já está na cidade ao abrir o save.
func marcar_em_uso(ids: Variant) -> void:
	for id: Variant in ids:
		_em_uso[str(id)] = true
