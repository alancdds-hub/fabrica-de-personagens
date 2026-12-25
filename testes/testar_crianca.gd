extends SceneTree
## Só os testes da versão criança (os mesmos que testar.gd roda):
##   godot --headless --path . --script testes/testar_crianca.gd

const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const TestesCrianca := preload("res://testes/testes_crianca.gd")


func _initialize() -> void:
	await process_frame
	var t := TestesCrianca.new(root)
	await t.rodar(Configuracao.carregar_bases())
	print("RESULTADO: %d verificações, %d falhas, %d de %d blocos" % [t.total, t.falhas, t.blocos, TestesCrianca.BLOCOS])
	quit(1 if t.falhas > 0 or t.blocos != TestesCrianca.BLOCOS else 0)
