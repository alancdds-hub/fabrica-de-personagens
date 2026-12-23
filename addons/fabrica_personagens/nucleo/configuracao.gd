@tool
extends RefCounted
## Pastas do plugin. Ficam nos ajustes do projeto, em "fabrica_personagens/".

const PerfilDeBase := preload("perfil_de_base.gd")

const PASTA_PERSONAGENS := "fabrica_personagens/pastas/personagens"
const PASTA_RECEITAS := "fabrica_personagens/pastas/receitas"
const PASTA_BASES := "res://addons/fabrica_personagens/bases"
const PADROES := {
	PASTA_PERSONAGENS: "res://personagens",
	PASTA_RECEITAS: "res://receitas",
}


## Mostra os ajustes em Projeto > Configurações do Projeto, sem gravar nada enquanto forem o padrão.
static func registrar() -> void:
	for chave: String in PADROES:
		if not ProjectSettings.has_setting(chave):
			ProjectSettings.set_setting(chave, PADROES[chave])
		ProjectSettings.set_initial_value(chave, PADROES[chave])
		ProjectSettings.set_as_basic(chave, true)
		ProjectSettings.add_property_info({
			"name": chave, "type": TYPE_STRING, "hint": PROPERTY_HINT_GLOBAL_DIR,
		})


static func pasta_personagens() -> String:
	return str(ProjectSettings.get_setting(PASTA_PERSONAGENS, PADROES[PASTA_PERSONAGENS]))


static func pasta_receitas() -> String:
	return str(ProjectSettings.get_setting(PASTA_RECEITAS, PADROES[PASTA_RECEITAS]))


static func carregar_bases() -> Array[PerfilDeBase]:
	var lista: Array[PerfilDeBase] = []
	for arquivo: String in ResourceLoader.list_directory(PASTA_BASES):
		if arquivo.get_extension() == "tres":
			var perfil := load(PASTA_BASES.path_join(arquivo)) as PerfilDeBase
			if perfil != null:
				lista.append(perfil)
	return lista
