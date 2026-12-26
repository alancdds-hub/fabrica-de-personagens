extends SceneTree
## Só os testes da BP1.3 (a base própria no plugin), com as medidas.
##   godot --headless --path . --script testes/testar_propria.gd

const TestesPropria := preload("res://testes/testes_propria.gd")


func _initialize() -> void:
	await process_frame
	var t := TestesPropria.new(root)
	await t.rodar()
	for linha: String in t.medidas:
		print("MEDIDA ", linha)
	print("RESULTADO: %d verificações, %d falhas, %d de %d blocos" % [t.total, t.falhas, t.blocos, TestesPropria.BLOCOS])
	quit(1 if t.falhas > 0 or t.blocos != TestesPropria.BLOCOS else 0)
