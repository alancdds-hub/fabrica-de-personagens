extends SceneTree
## Só os testes da A18.0 (roupas, encaixes, emblema).
##   godot --headless --path . --script testes/testar_roupas.gd

const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const TestesRoupas := preload("res://testes/testes_roupas.gd")


func _initialize() -> void:
	Configuracao.bonecos_de_teste = true  # Estes testes são da base do VRoid; os da base própria estão em testes_propria.gd.
	await process_frame
	var t := TestesRoupas.new()
	t.rodar(Configuracao.carregar_bases())
	print("RESULTADO: %d verificações, %d falhas, %d de %d blocos" % [t.total, t.falhas, t.blocos, TestesRoupas.BLOCOS])
	quit(1 if t.falhas > 0 or t.blocos != TestesRoupas.BLOCOS else 0)
