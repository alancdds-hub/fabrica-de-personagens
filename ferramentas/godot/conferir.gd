extends SceneTree
## Procura peça de roupa atravessando peça em NPCs que já existem, sem assar de novo. Na pasta do projeto:
##
##   godot --path . --script ferramentas/godot/conferir.gd -- receitas/ana.npc.json [outra.npc.json ...]
##   godot --path . --script ferramentas/godot/conferir.gd -- npcs          (todos os que estão assados numa pasta)
##
## Monta a receita com as peças de hoje: NPC assado antes de uma peça mudar precisa ser assado de novo para ficar igual.
## Fotos em fotos_npcs/conferencia/, uma por roupa, e folhas com todos. Com --headless, só o texto.
##
## Código de saída: 0 = nada atravessa; 1 = há o que olhar (ou uma receita não montou); 2 = pedido errado.

const Assador := preload("res://addons/fabrica_personagens/nucleo/assador.gd")
const ReceitaNpc := preload("res://addons/fabrica_personagens/nucleo/receita_npc.gd")
const EstudioFotos := preload("res://addons/fabrica_personagens/painel/estudio_fotos.gd")
const CarregadorModelo := preload("res://addons/fabrica_personagens/nucleo/carregador_modelo.gd")


func _initialize() -> void:
	quit(await _rodar(OS.get_cmdline_user_args()))


func _rodar(pedido: PackedStringArray) -> int:
	await process_frame
	var receitas := PackedStringArray()
	for parte: String in pedido:
		if parte.begins_with("-"):
			return _pedido_errado("não conheço a opção %s" % parte)
		if DirAccess.dir_exists_absolute(parte):
			receitas.append_array(_receitas_em(parte))
		elif FileAccess.file_exists(parte):
			receitas.append(parte)
		else:
			return _pedido_errado("não existe %s" % parte)
	if receitas.is_empty():
		return _pedido_errado("não achei nenhuma receita (.%s)" % ReceitaNpc.EXTENSAO)
	var falta := CarregadorModelo.falta_importador()
	if not falta.is_empty():
		return _pedido_errado(falta)
	var assador := Assador.new()
	var opcoes := {}
	if DisplayServer.get_name() != "headless":
		opcoes["estudio"] = EstudioFotos.new()
		root.add_child(opcoes["estudio"])
	var a_olhar := 0
	for i: int in receitas.size():
		var lida := ReceitaNpc.de_texto(FileAccess.get_file_as_string(receitas[i]))
		if lida["receita"] == null:
			print("NÃO CONFERI: %s não é uma receita de NPC: %s" % [receitas[i], lida["erro"]])
			a_olhar += 1
			continue
		var r := await assador.conferir_roupa(lida["receita"], opcoes)
		if not r.passa:
			print("NÃO CONFERI: %s\n  %s" % [receitas[i], "\n  ".join(r.motivos)])
		else:
			print("%s: %s" % ["LIMPO" if r.roupa.is_empty() else "OLHAR", r.nome if not r.nome.is_empty() else receitas[i]])
			for linha: String in r.texto_da_roupa():
				print(linha)
		if not r.passa or not r.roupa.is_empty():
			a_olhar += 1
		if (i + 1) % Assador.ESQUECER_A_CADA == 0:
			assador.esquecer()
	for folha: String in assador.gravar_folhas():
		print("FOLHA DA CONFERÊNCIA: %s" % folha)
	print("RESULTADO: %d conferidos, %d para olhar" % [receitas.size(), a_olhar])
	return 0 if a_olhar == 0 else 1


## As receitas da pasta e das pastas dentro dela, menos as que começam com "_".
func _receitas_em(pasta: String) -> PackedStringArray:
	var lista := PackedStringArray()
	for arquivo: String in DirAccess.get_files_at(pasta):
		if arquivo.ends_with("." + ReceitaNpc.EXTENSAO):
			lista.append(pasta.path_join(arquivo))
	for sub: String in DirAccess.get_directories_at(pasta):
		if not sub.begins_with("_"):
			lista.append_array(_receitas_em(pasta.path_join(sub)))
	return lista


func _pedido_errado(motivo: String) -> int:
	print("PEDIDO ERRADO: %s" % motivo)
	print("Uso: godot --path . --script ferramentas/godot/conferir.gd -- receitas/ana.npc.json | npcs")
	return 2
