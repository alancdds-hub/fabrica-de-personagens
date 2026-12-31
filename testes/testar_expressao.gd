extends SceneTree
## Só os testes da A19 (expressões, piscar, olhar, poses e sorteio de pose e expressão).
##   godot --headless --path . --script testes/testar_expressao.gd  (com "-- --vroid", nos bonecos de teste)

const Apoio := preload("res://testes/apoio.gd")
const TestesExpressao := preload("res://testes/testes_expressao.gd")


func _initialize() -> void:
	await process_frame
	var t := TestesExpressao.new(root)
	await t.rodar(Apoio.bases_dos_testes())
	print("CUSTO por NPC e por quadro (microssegundos): ", t.custo_por_npc)
	print("RESULTADO: %d verificações, %d falhas, %d de %d blocos" % [t.total, t.falhas, t.blocos, TestesExpressao.BLOCOS])
	quit(1 if t.falhas > 0 or t.blocos != TestesExpressao.BLOCOS else 0)
