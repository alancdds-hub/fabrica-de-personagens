extends SceneTree
## Assa receitas sem abrir o editor. Comando comum de terminal, na pasta do projeto:
##
##   godot --headless --path . --script ferramentas/godot/assar.gd -- receitas/ana.npc.json [outra.npc.json ...]
##
## Depois do "--":
##   --teste            aceita base que não serve para entrega: sai um boneco de teste (.teste.scn), que não pode ir num jogo
##   --pasta=res://x    onde gravar (padrão: o ajuste do projeto, res://npcs)
##   --pacote=C:/jogo   no fim, copia para essa pasta o que o jogo recebe (os NPCs assados agora)
##   --limpar           no fim, apaga malhas e texturas que nenhum NPC da pasta usa mais
##   --sem-conferir     não procura peça atravessando peça (a conferência só avisa; o NPC sai do mesmo jeito)
## Sem --headless saem também os retratos e as fotos da conferência (abre uma janela por alguns segundos).
##
## Código de saída: 0 = saiu tudo; 1 = algum NPC não saiu (o porquê está no texto); 2 = pedido errado.

const Assador := preload("res://addons/fabrica_personagens/nucleo/assador.gd")
const EstudioFotos := preload("res://addons/fabrica_personagens/painel/estudio_fotos.gd")
const CarregadorModelo := preload("res://addons/fabrica_personagens/nucleo/carregador_modelo.gd")


func _initialize() -> void:
	quit(await _rodar(OS.get_cmdline_user_args()))


func _rodar(pedido: PackedStringArray) -> int:
	await process_frame
	var receitas := PackedStringArray()
	var pasta := ""
	var pacote := ""
	var teste := false
	var limpar := false
	var opcoes := {}
	for parte: String in pedido:
		if parte == "--teste":
			teste = true
		elif parte == "--limpar":
			limpar = true
		elif parte == "--sem-conferir":
			opcoes["conferir_roupa"] = false
		elif parte.begins_with("--pasta="):
			pasta = parte.trim_prefix("--pasta=")
		elif parte.begins_with("--pacote="):
			pacote = parte.trim_prefix("--pacote=")
		elif parte.begins_with("-"):
			return _pedido_errado("não conheço a opção %s" % parte)
		else:
			receitas.append(parte)
	if receitas.is_empty():
		return _pedido_errado("faltou dizer que receita assar")
	if not pasta.is_empty() and not pasta.begins_with("res://"):
		return _pedido_errado("--pasta tem de ser dentro do projeto (res://...): a cena guarda esse caminho")
	var falta := CarregadorModelo.falta_importador()
	if not falta.is_empty():
		return _pedido_errado(falta)

	var assador := Assador.new(pasta)
	opcoes["teste"] = teste
	if DisplayServer.get_name() != "headless":
		opcoes["estudio"] = EstudioFotos.new()
		root.add_child(opcoes["estudio"])
	var ids := PackedStringArray()
	var falharam := 0
	for receita: String in receitas:
		var r := await assador.assar_arquivo(receita, opcoes)
		print(r.texto())
		if r.passa:
			ids.append(r.id)
		else:
			falharam += 1
			if not teste and Array(r.motivos).any(func(m: String) -> bool: return m.contains("VRoid")):
				print("  (para um boneco de teste, que não pode ir num jogo, peça com --teste)")
				print("  (se a receita é antiga, da base do VRoid, passe-a para a base própria: ferramentas/godot/converter.gd -- <receita>)")
	for folha: String in assador.gravar_folhas():
		print("FOLHA DA CONFERÊNCIA: %s" % folha)
	if limpar:
		print("Sobras apagadas: %d" % assador.limpar_sobras())
	if not pacote.is_empty() and not ids.is_empty():
		var levado := assador.pacote(pacote, ids, teste)
		if levado["erro"].is_empty():
			print("PACOTE: %d arquivos, %.1f MB em %s" % [levado["arquivos"], levado["bytes"] / 1048576.0, pacote])
		else:
			print("PACOTE NÃO SAIU: %s" % levado["erro"])
			falharam += 1
	print("RESULTADO: %d prontos, %d com problema" % [ids.size(), falharam])
	return 0 if falharam == 0 else 1


func _pedido_errado(motivo: String) -> int:
	print("PEDIDO ERRADO: %s" % motivo)
	print("Uso: godot --headless --path . --script ferramentas/godot/assar.gd -- receitas/ana.npc.json [--teste] [--pasta=res://npcs] [--pacote=pasta] [--limpar] [--sem-conferir]")
	return 2
