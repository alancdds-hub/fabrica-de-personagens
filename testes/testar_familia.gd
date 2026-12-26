extends SceneTree
## Só os testes da trava de criança e das famílias (os mesmos que testar.gd roda):
##   godot --headless --path . --script testes/testar_familia.gd

const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const TestesFamilia := preload("res://testes/testes_familia.gd")


func _initialize() -> void:
	Configuracao.bonecos_de_teste = true  # Estes testes são da base do VRoid; os da base própria estão em testes_propria.gd.
	await process_frame
	var testes := TestesFamilia.new(root)
	await testes.rodar(Configuracao.carregar_bases())
	print("RESULTADO: %d verificações, %d falhas (%d blocos)" % [testes.total, testes.falhas, testes.blocos])
	quit(1 if testes.falhas > 0 else 0)
