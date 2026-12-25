extends SceneTree
## Só os testes da A20 (camadas da receita e marcas de estado).
##   godot --headless --path . --script testes/testar_camadas.gd

const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const TestesCamadas := preload("res://testes/testes_camadas.gd")


func _initialize() -> void:
	await process_frame
	var t := TestesCamadas.new(root)
	t.rodar(Configuracao.carregar_bases())
	print("CUSTO (microssegundos): ", t.custo)
	print("RESULTADO: %d verificações, %d falhas, %d de %d blocos" % [t.total, t.falhas, t.blocos, TestesCamadas.BLOCOS])
	quit(1 if t.falhas > 0 or t.blocos != TestesCamadas.BLOCOS else 0)
