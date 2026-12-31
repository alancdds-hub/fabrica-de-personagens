extends SceneTree
## Só os testes da A18.0 (roupas, encaixes, emblema).
##   godot --headless --path . --script testes/testar_roupas.gd  (com "-- --vroid", nos bonecos de teste)

const Apoio := preload("res://testes/apoio.gd")
const TestesRoupas := preload("res://testes/testes_roupas.gd")


func _initialize() -> void:
	await process_frame
	var t := TestesRoupas.new()
	await t.rodar(Apoio.bases_dos_testes())
	print("RESULTADO: %d verificações, %d falhas, %d de %d blocos" % [t.total, t.falhas, t.blocos, TestesRoupas.BLOCOS])
	quit(1 if t.falhas > 0 or t.blocos != TestesRoupas.BLOCOS else 0)
