extends SceneTree
## Só os testes da A19 (expressões, piscar, olhar, poses e sorteio de pose e expressão).
##   godot --headless --path . --script testes/testar_expressao.gd

const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const TestesExpressao := preload("res://testes/testes_expressao.gd")


func _initialize() -> void:
	Configuracao.bonecos_de_teste = true  # Estes testes são da base do VRoid; os da base própria estão em testes_propria.gd.
	await process_frame
	var t := TestesExpressao.new(root)
	t.rodar(Configuracao.carregar_bases())
	print("CUSTO por NPC e por quadro (microssegundos): ", t.custo_por_npc)
	print("RESULTADO: %d verificações, %d falhas, %d de %d blocos" % [t.total, t.falhas, t.blocos, TestesExpressao.BLOCOS])
	quit(1 if t.falhas > 0 or t.blocos != TestesExpressao.BLOCOS else 0)
