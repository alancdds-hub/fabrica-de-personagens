extends SceneTree
## Só os testes da A22 (assar o NPC e o que o jogo chama nele).
##   godot --headless --path . --script testes/testar_assar.gd

const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const TestesAssar := preload("res://testes/testes_assar.gd")


func _initialize() -> void:
	Configuracao.bonecos_de_teste = true  # Estes testes são da base do VRoid; os da base própria estão em testes_propria.gd.
	await process_frame
	var t := TestesAssar.new(root)
	await t.rodar(Configuracao.carregar_bases())
	print("MEDIDAS:\n  ", "\n  ".join(t.medidas))
	print("RESULTADO: %d verificações, %d falhas, %d de %d blocos" % [t.total, t.falhas, t.blocos, TestesAssar.BLOCOS])
	quit(1 if t.falhas > 0 or t.blocos != TestesAssar.BLOCOS else 0)
