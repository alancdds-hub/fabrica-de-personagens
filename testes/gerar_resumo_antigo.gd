extends SceneTree
## Imprime as impressões digitais de testes/resumo_antigo.gd. Rodar no código ANTES de uma mudança que não pode
## alterar semente antiga, e copiar os números para o teste.
##   godot --headless --path . --script testes/gerar_resumo_antigo.gd

const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const Resumo := preload("res://testes/resumo_antigo.gd")


func _initialize() -> void:
	await process_frame
	var bases := Configuracao.carregar_bases()
	for versao: int in [1, 3, 4, 5, 6, 10, 11, 12, 13, 14, 15, 16, 17]:
		print("SORTEIOS %d %s" % [versao, Resumo.sorteios(bases, versao)])
	for versao: int in [1, 5, 6, 10, 11, 12, 13, 14, 15, 16, 17]:
		print("FAMILIAS %d %s" % [versao, Resumo.familias(bases, versao)])
	quit()
