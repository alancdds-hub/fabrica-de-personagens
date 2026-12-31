extends SceneTree
## Só os testes do conversor de receita antiga (os mesmos que testar.gd roda):
##   godot --headless --path . --script testes/testar_conversor.gd

const TestesConversor := preload("res://testes/testes_conversor.gd")


func _initialize() -> void:
	await process_frame
	var testes := TestesConversor.new()
	testes.rodar()
	if testes.blocos != TestesConversor.BLOCOS:
		testes.falhas += 1
		print("FALHOU: algum bloco parou no meio (%d de %d)" % [testes.blocos, TestesConversor.BLOCOS])
	print("RESULTADO: %d verificações, %d falhas (%d blocos)" % [testes.total, testes.falhas, testes.blocos])
	quit(1 if testes.falhas > 0 else 0)
