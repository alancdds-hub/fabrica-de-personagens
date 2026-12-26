extends SceneTree
## Só os testes da A22.1 (pedido em uma linha ou por descrição).
##   godot --headless --path . --script testes/testar_pedido.gd

const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const TestesPedido := preload("res://testes/testes_pedido.gd")


func _initialize() -> void:
	Configuracao.bonecos_de_teste = true  # Estes testes são da base do VRoid; os da base própria estão em testes_propria.gd.
	await process_frame
	var t := TestesPedido.new(root)
	await t.rodar(Configuracao.carregar_bases())
	print("MEDIDAS:\n  ", "\n  ".join(t.medidas))
	print("RESULTADO: %d verificações, %d falhas, %d de %d blocos" % [t.total, t.falhas, t.blocos, TestesPedido.BLOCOS])
	quit(1 if t.falhas > 0 or t.blocos != TestesPedido.BLOCOS else 0)
