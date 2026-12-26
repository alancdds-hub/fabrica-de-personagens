extends SceneTree
## Só os testes das formas (A15 e A18).
##   godot --headless --path . --script testes/testar_formas.gd

const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const TestesFormas := preload("res://testes/testes_formas.gd")


func _initialize() -> void:
	Configuracao.bonecos_de_teste = true  # Estes testes são da base do VRoid; os da base própria estão em testes_propria.gd.
	await process_frame
	var t := TestesFormas.new()
	t.rodar(Configuracao.carregar_bases())
	print("RESULTADO: %d verificações, %d falhas, %d de %d blocos" % [t.total, t.falhas, t.blocos, TestesFormas.BLOCOS])
	quit(1 if t.falhas > 0 or t.blocos != TestesFormas.BLOCOS else 0)
