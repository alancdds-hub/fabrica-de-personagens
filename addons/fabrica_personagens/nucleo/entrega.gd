@tool
extends RefCounted
## Grava o NPC pronto. A entrega só sai se passar na conferência de origem; o boneco de teste sai sempre, mas marcado por
## dentro e por fora, e nunca passa por entrega.
##   var resultado := Entrega.gravar(personagem, receita, "res://npcs/ana.scn")
##   if not resultado.passa: print(resultado.texto())   # nada foi gravado
##   Entrega.gravar_teste(personagem, receita, "res://npcs/ana.scn")   # grava res://npcs/ana.teste.scn
##
## Com `comum` (a pasta de malhas e texturas que os NPCs dividem, nucleo/assador.gd), a cena só aponta para o que está fora
## dela, e o arquivo gravado também é conferido nisso: tudo o que ele usa tem de estar em `comum`, em execucao/ ou no MToon.

const Conferencia := preload("conferencia_de_origem.gd")
const ReceitaNpc := preload("receita_npc.gd")

const EXECUCAO := "res://addons/fabrica_personagens/execucao/"
const MTOON := "res://addons/Godot-MToon-Shader/"
const FIM_DE_TESTE := ".teste.scn"
const AVISO_DE_TESTE := "BONECO DE TESTE, só para desenvolver: pode ter peça do VRoid. Não pode ir num jogo."


## Confere o personagem, grava num arquivo provisório, confere o que ficou gravado e só então põe no lugar. Se não passa, não
## grava nada e o arquivo que já existia fica como estava.
static func gravar(personagem: Node3D, receita: ReceitaNpc, caminho: String, conferencia: Conferencia = null,
		comum: String = "") -> Conferencia.Resultado:
	if conferencia == null:
		conferencia = Conferencia.new()
	var recusa := Conferencia.Resultado.new()
	if receita == null:
		recusa.barrar("receita", "sem a receita não dá para saber de que base o NPC é")
		return recusa
	if not caminho.ends_with(".scn") or caminho.ends_with(FIM_DE_TESTE):
		recusa.barrar("arquivo", "a entrega é um .scn, e não pode terminar em %s" % FIM_DE_TESTE)
		return recusa
	var resultado := conferencia.conferir(personagem, receita)
	if not resultado.passa:
		return resultado
	var provisorio := caminho.trim_suffix(".scn") + ".conferindo.scn"
	var erro := _gravar_cena(personagem, provisorio, comum, caminho)
	if erro == OK:
		resultado = conferencia.conferir_arquivo(provisorio, receita)
		if not comum.is_empty():
			for problema: String in o_que_falta_no_jogo(provisorio, comum):
				resultado.barrar("arquivo", problema)
				resultado.passa = false
		if resultado.passa:
			erro = DirAccess.rename_absolute(ProjectSettings.globalize_path(provisorio), ProjectSettings.globalize_path(caminho))
	if FileAccess.file_exists(provisorio):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(provisorio))
	if erro != OK:
		resultado.barrar("arquivo", "não consegui gravar %s (%s)" % [caminho, error_string(erro)])
		resultado.passa = false
	return resultado


## O boneco de teste, sem conferência. Devolve o caminho gravado (sempre com .teste.scn no fim) ou "" se não deu.
static func gravar_teste(personagem: Node3D, receita: ReceitaNpc, caminho: String, comum: String = "") -> String:
	var destino := caminho if caminho.ends_with(FIM_DE_TESTE) else caminho.get_basename() + FIM_DE_TESTE
	var antes: Variant = personagem.get_meta(Conferencia.META_DE_TESTE) if personagem.has_meta(Conferencia.META_DE_TESTE) else null
	personagem.set_meta(Conferencia.META_DE_TESTE, "%s Base: %s." % [AVISO_DE_TESTE, receita.base if receita != null else "?"])
	var erro := _gravar_cena(personagem, destino, comum, destino)
	personagem.set_meta(Conferencia.META_DE_TESTE, antes)  # null tira a marca
	return destino if erro == OK else ""


## O que a cena usa e o jogo não recebe: arquivo fora de `comum`, de execucao/ e do MToon, script embutido e caminho deste
## computador. Vazio = o jogo tem tudo.
static func o_que_falta_no_jogo(caminho: String, comum: String) -> PackedStringArray:
	var problemas := PackedStringArray()
	var vistos := {}
	var fila: Array[String] = [caminho]
	while not fila.is_empty():
		var arquivo: String = fila.pop_back()
		for usado: String in usados_por(arquivo):
			if vistos.has(usado):
				continue
			vistos[usado] = true
			if not (usado.begins_with(EXECUCAO) or usado.begins_with(MTOON) or usado.begins_with(comum.trim_suffix("/") + "/")):
				problemas.append("aponta para %s, que não vai para o jogo" % usado)
			elif not FileAccess.file_exists(usado):
				problemas.append("aponta para %s, que não existe" % usado)
			else:
				fila.append(usado)
	var pacote := ResourceLoader.load(caminho, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	var estado := pacote.get_state() if pacote != null else null
	for i: int in estado.get_node_count() if estado != null else 0:
		for j: int in estado.get_node_property_count(i):
			var valor: Variant = estado.get_node_property_value(i, j)
			if valor is Script and not (valor as Script).resource_path.begins_with(EXECUCAO):
				problemas.append("o nó %s tem um script que não é de execucao/" % estado.get_node_name(i))
			for texto: String in _textos(valor):
				if _caminho_deste_pc(texto):
					problemas.append("o nó %s guarda um caminho deste computador (%s)" % [estado.get_node_name(i), texto])
	return problemas


## Os arquivos que este usa: as dependências de um recurso, ou os #include de um shader.
static func usados_por(caminho: String) -> PackedStringArray:
	var lista := PackedStringArray()
	if caminho.get_extension() in ["gdshader", "gdshaderinc"]:
		for linha: String in FileAccess.get_file_as_string(caminho).split("\n"):
			if linha.strip_edges().begins_with("#include \""):
				var incluido := linha.get_slice("\"", 1)
				lista.append(incluido if incluido.is_absolute_path() else caminho.get_base_dir().path_join(incluido).simplify_path())
	elif caminho.get_extension() == "gd":
		# Os scripts de execucao/ só usam arquivos da pasta deles.
		for linha: String in FileAccess.get_file_as_string(caminho).split("\n"):
			if linha.contains("preload(\""):
				var usado := linha.get_slice("preload(\"", 1).get_slice("\"", 0)
				lista.append(usado if usado.is_absolute_path() else caminho.get_base_dir().path_join(usado).simplify_path())
	elif FileAccess.file_exists(caminho):
		for d: String in ResourceLoader.get_dependencies(caminho):
			# "uid://...::tipo::res://..." ou só o caminho.
			lista.append(d.get_slice("::", d.get_slice_count("::") - 1))
	return lista


static func _caminho_deste_pc(texto: String) -> bool:
	if texto.begins_with("user://") or texto.begins_with("file://"):
		return true
	return texto.length() > 2 and texto[1] == ":" and texto[2] in ["/", "\\"] and texto[0].to_lower() >= "a" and texto[0].to_lower() <= "z"


static func _textos(valor: Variant) -> PackedStringArray:
	var saida := PackedStringArray()
	if valor is String or valor is StringName or valor is NodePath:
		saida.append(str(valor))
	elif valor is Array:
		for v: Variant in valor:
			saida.append_array(_textos(v))
	elif valor is Dictionary:
		for v: Variant in valor.values():
			saida.append_array(_textos(v))
	return saida


static func _gravar_cena(personagem: Node3D, caminho: String, comum: String = "", definitivo: String = "") -> Error:
	# Nó sem dono, ou com outro dono (modelo pendurado na cena), some do arquivo sem aviso.
	personagem.scene_file_path = ""
	for no: Node in personagem.find_children("*", "", true, false):
		no.scene_file_path = ""
		no.owner = personagem
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(caminho.get_base_dir()))
	if not comum.is_empty():
		_numerar(personagem)
	var pacote := PackedScene.new()
	var erro := pacote.pack(personagem)
	if erro != OK:
		return erro
	if comum.is_empty():
		return ResourceSaver.save(pacote, caminho, ResourceSaver.FLAG_BUNDLE_RESOURCES | ResourceSaver.FLAG_COMPRESS)
	# O Godot sorteia um número para cada nó: aqui ele sai do caminho do nó, para o arquivo ser sempre o mesmo.
	var conteudo: Dictionary = pacote.get(&"_bundled")
	if conteudo.get("node_ids") is PackedInt32Array:
		var ids := PackedInt32Array()
		for i: int in pacote.get_state().get_node_count():
			ids.append(("%s" % pacote.get_state().get_node_path(i)).md5_text().left(7).hex_to_int() + 1)
		conteudo["node_ids"] = ids
		pacote.set(&"_bundled", conteudo)
	erro = ResourceSaver.save(pacote, caminho, ResourceSaver.FLAG_COMPRESS)
	return erro if erro != OK else por_uid(caminho, definitivo)


## O mesmo arquivo tem sempre o mesmo UID (tirado do caminho dele): assar de novo dá o mesmo arquivo, e quem já usa a cena
## pelo UID continua achando.
static func por_uid(caminho: String, definitivo: String) -> Error:
	return ResourceSaver.set_uid(caminho, uid_de(definitivo))


static func uid_de(caminho: String) -> int:
	return ("fabrica:" + caminho).md5_text().left(15).hex_to_int()


## Os recursos de dentro da cena ganham nomes em ordem, em vez dos sorteados pelo Godot.
static func _numerar(personagem: Node3D) -> void:
	var achados: Array[Resource] = []
	var vistos := {}
	for no: Node in [personagem] + personagem.find_children("*", "", true, false):
		Conferencia.ImpressaoDigital.juntar_recursos(no, achados, vistos)
	var n := 0
	for recurso: Resource in achados:
		if recurso.resource_path.is_empty() or recurso.is_built_in():
			n += 1
			recurso.resource_scene_unique_id = "%s_%d" % [recurso.get_class().to_lower(), n]
