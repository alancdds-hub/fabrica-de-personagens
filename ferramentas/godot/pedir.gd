extends SceneTree
## Pede NPCs sem abrir o editor, por uma linha ou por descrição. Comando comum de terminal, na pasta do projeto:
##
##   godot --headless --path . --script ferramentas/godot/pedir.gd -- "12 camponeses e 2 guardas" --cidade=vila_do_moinho
##   godot --headless --path . --script ferramentas/godot/pedir.gd -- "uma mulher alta e gorda, de cabelo ruivo" --so-mostrar
##   godot --headless --path . --script ferramentas/godot/pedir.gd -- --listar
##
## Todas as opções: --ajuda (e docs/PEDIDOS.md). Código de saída: 0 = tudo certo; 1 = algum NPC não saiu ou não assou; 2 = pedido
## errado ou recusado (nada foi gravado).

const Executor := preload("res://addons/fabrica_personagens/nucleo/executor_de_pedido.gd")


func _initialize() -> void:
	quit(await _rodar(OS.get_cmdline_user_args()))


func _rodar(argumentos: PackedStringArray) -> int:
	await process_frame
	var resposta: Dictionary = await Executor.new().executar(argumentos, self)
	print(resposta["saida"])
	return resposta["codigo"]
