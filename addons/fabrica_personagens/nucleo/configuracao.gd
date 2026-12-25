@tool
extends RefCounted
## Pastas do plugin. Ficam nos ajustes do projeto, em "fabrica_personagens/".

const PerfilDeBase := preload("perfil_de_base.gd")
const PerfilDeSorteio := preload("perfil_de_sorteio.gd")
const Regiao := preload("regiao.gd")
const BancoDeFicha := preload("banco_de_ficha.gd")

const PASTA_PERSONAGENS := "fabrica_personagens/pastas/personagens"
const PASTA_RECEITAS := "fabrica_personagens/pastas/receitas"
const PASTA_FOTOS := "fabrica_personagens/pastas/fotos"
const PASTA_MODULOS := "fabrica_personagens/pastas/modulos"
const PASTA_ITENS := "fabrica_personagens/pastas/itens"
const PASTA_EMBLEMAS := "fabrica_personagens/pastas/emblemas"
const PASTA_BASES := "res://addons/fabrica_personagens/bases"
const PASTA_PERFIS := "res://addons/fabrica_personagens/perfis"
const PASTA_REGIOES := "res://addons/fabrica_personagens/regioes"
const PASTA_MODULOS_DE_EXEMPLO := "res://addons/fabrica_personagens/modulos"
const PASTA_ITENS_DO_PLUGIN := "res://addons/fabrica_personagens/itens"
const PASTA_EMBLEMAS_DO_PLUGIN := "res://addons/fabrica_personagens/emblemas"
const ARQUIVO_BANCO_DE_FICHA := "res://addons/fabrica_personagens/fichas/banco.tres"
const PADROES := {
	PASTA_PERSONAGENS: "res://personagens",
	PASTA_RECEITAS: "res://receitas",
	PASTA_FOTOS: "res://fotos_npcs",
	PASTA_MODULOS: "res://modulos",
	PASTA_ITENS: "res://itens",
	PASTA_EMBLEMAS: "res://emblemas",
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


static func pasta_fotos() -> String:
	return str(ProjectSettings.get_setting(PASTA_FOTOS, PADROES[PASTA_FOTOS]))


static func pasta_modulos() -> String:
	return str(ProjectSettings.get_setting(PASTA_MODULOS, PADROES[PASTA_MODULOS]))


static func pasta_itens() -> String:
	return str(ProjectSettings.get_setting(PASTA_ITENS, PADROES[PASTA_ITENS]))


static func pasta_emblemas() -> String:
	return str(ProjectSettings.get_setting(PASTA_EMBLEMAS, PADROES[PASTA_EMBLEMAS]))


static func carregar_bases() -> Array[PerfilDeBase]:
	var lista: Array[PerfilDeBase] = []
	for arquivo: String in ResourceLoader.list_directory(PASTA_BASES):
		if arquivo.get_extension() == "tres":
			var perfil := load(PASTA_BASES.path_join(arquivo)) as PerfilDeBase
			if perfil != null:
				lista.append(perfil)
	return lista


## Os perfis de sorteio, na ordem do painel.
static func carregar_perfis_de_sorteio() -> Array[PerfilDeSorteio]:
	var lista: Array[PerfilDeSorteio] = []
	for arquivo: String in ResourceLoader.list_directory(PASTA_PERFIS):
		if arquivo.get_extension() == "tres":
			var perfil := load(PASTA_PERFIS.path_join(arquivo)) as PerfilDeSorteio
			if perfil != null:
				lista.append(perfil)
	lista.sort_custom(func(a: PerfilDeSorteio, b: PerfilDeSorteio) -> bool: return a.ordem < b.ordem)
	return lista


## As regiões, na ordem do painel.
static func carregar_regioes() -> Array[Regiao]:
	var lista: Array[Regiao] = []
	for arquivo: String in ResourceLoader.list_directory(PASTA_REGIOES):
		if arquivo.get_extension() == "tres":
			var regiao := load(PASTA_REGIOES.path_join(arquivo)) as Regiao
			if regiao != null:
				lista.append(regiao)
	lista.sort_custom(func(a: Regiao, b: Regiao) -> bool: return a.ordem < b.ordem)
	return lista


static func carregar_banco_de_ficha() -> BancoDeFicha:
	return load(ARQUIVO_BANCO_DE_FICHA) as BancoDeFicha
