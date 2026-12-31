extends SceneTree
## Só os testes da A16 (sliders de corpo e rosto, peso, altura e idades).
##   godot --headless --path . --script testes/testar_corpo.gd  (com "-- --vroid", nos bonecos de teste)

const Apoio := preload("res://testes/apoio.gd")
const TestesCorpo := preload("res://testes/testes_corpo.gd")


func _initialize() -> void:
	await process_frame
	var t := TestesCorpo.new(root)
	await t.rodar(Apoio.bases_dos_testes())
	print("RESULTADO: %d verificações, %d falhas, %d de %d blocos" % [t.total, t.falhas, t.blocos, TestesCorpo.BLOCOS])
	quit(1 if t.falhas > 0 or t.blocos != TestesCorpo.BLOCOS else 0)
