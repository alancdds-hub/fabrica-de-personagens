extends SceneTree
## Só os testes da parte 2 da A18.0 (perfis, itens e emblema no sorteio, etiquetas).
##   godot --headless --path . --script testes/testar_perfis.gd

const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const TestesPerfis := preload("res://testes/testes_perfis.gd")


func _initialize() -> void:
	await process_frame
	var t := TestesPerfis.new(root)
	t.rodar(Configuracao.carregar_bases())
	print("RESULTADO: %d verificações, %d falhas, %d de %d blocos" % [t.total, t.falhas, t.blocos, TestesPerfis.BLOCOS])
	quit(1 if t.falhas > 0 or t.blocos != TestesPerfis.BLOCOS else 0)
