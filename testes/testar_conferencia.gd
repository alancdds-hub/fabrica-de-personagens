extends SceneTree
## Só os testes da A22.3 (peça atravessando peça).
##   godot --headless --path . --script testes/testar_conferencia.gd

const TestesConferencia := preload("res://testes/testes_conferencia.gd")


func _initialize() -> void:
	await process_frame
	var t := TestesConferencia.new(root)
	await t.rodar()
	print("RESULTADO: %d verificações, %d falhas, %d de %d blocos" % [t.total, t.falhas, t.blocos, TestesConferencia.BLOCOS])
	quit(1 if t.falhas > 0 or t.blocos != TestesConferencia.BLOCOS else 0)
