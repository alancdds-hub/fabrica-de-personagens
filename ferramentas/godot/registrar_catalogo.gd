extends SceneTree
## Registra no plugin as peças que entraram ou saíram do catálogo, sem abrir o editor. Rode depois do
## separar.py; o arquivo addons/fabrica_personagens/catalogos/versoes.json vai para o git.
##   godot --headless --path . --script ferramentas/godot/registrar_catalogo.gd

const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const CatalogoPecas := preload("res://addons/fabrica_personagens/nucleo/catalogo_pecas.gd")
const PerfilDeBase := preload("res://addons/fabrica_personagens/nucleo/perfil_de_base.gd")
const VersoesCatalogo := preload("res://addons/fabrica_personagens/nucleo/versoes_catalogo.gd")


func _initialize() -> void:
	var instaladas: Array[Dictionary] = []
	for base: PerfilDeBase in Configuracao.carregar_bases():
		var catalogo := CatalogoPecas.new(base, Configuracao.pasta_personagens())
		if catalogo.erro.is_empty():
			instaladas.append(catalogo.para_registro(Configuracao.carregar_perfis_de_sorteio()))
		else:
			print("PULADO %s: %s" % [base.id, catalogo.erro])
	var versoes := VersoesCatalogo.new()
	var mudou := versoes.registrar(instaladas)
	print(versoes.erro if not versoes.erro.is_empty() else mudou if not mudou.is_empty() else "Nada mudou no catálogo")
	quit(0 if versoes.erro.is_empty() else 1)
