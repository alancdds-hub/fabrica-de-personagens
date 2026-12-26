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
const PASTA_PERFIS_DO_PROJETO := "fabrica_personagens/pastas/perfis"
const PASTA_ETIQUETAS := "fabrica_personagens/pastas/etiquetas"
const PASTA_IDADES := "fabrica_personagens/pastas/idades"
const PASTA_EXPRESSOES := "fabrica_personagens/pastas/expressoes"
const PASTA_POSES := "fabrica_personagens/pastas/poses"
const PASTA_DESENHOS := "fabrica_personagens/pastas/desenhos"
const PASTA_MARCAS := "fabrica_personagens/pastas/marcas"
const PASTA_NPCS := "fabrica_personagens/pastas/npcs"
const PASTA_PEDIDOS := "fabrica_personagens/pastas/pedidos"
const PASTA_CIDADES := "fabrica_personagens/pastas/cidades"
const PASTA_BASES := "res://addons/fabrica_personagens/bases"
const PASTA_PERFIS := "res://addons/fabrica_personagens/perfis"
const PASTA_REGIOES := "res://addons/fabrica_personagens/regioes"
const PASTA_MODULOS_DE_EXEMPLO := "res://addons/fabrica_personagens/modulos"
const PASTA_ITENS_DO_PLUGIN := "res://addons/fabrica_personagens/itens"
const PASTA_EMBLEMAS_DO_PLUGIN := "res://addons/fabrica_personagens/emblemas"
const PASTA_ETIQUETAS_DO_PLUGIN := "res://addons/fabrica_personagens/etiquetas"
const PASTA_IDADES_DO_PLUGIN := "res://addons/fabrica_personagens/idades"
const PASTA_EXPRESSOES_DO_PLUGIN := "res://addons/fabrica_personagens/expressoes"
const PASTA_POSES_DO_PLUGIN := "res://addons/fabrica_personagens/poses"
const PASTA_DESENHOS_DO_PLUGIN := "res://addons/fabrica_personagens/desenhos"
const PASTA_MARCAS_DO_PLUGIN := "res://addons/fabrica_personagens/marcas"
const PASTA_PEDIDOS_DO_PLUGIN := "res://addons/fabrica_personagens/pedidos"
const ARQUIVO_BANCO_DE_FICHA := "res://addons/fabrica_personagens/fichas/banco.tres"
const PADROES := {
	PASTA_PERSONAGENS: "res://personagens",
	PASTA_RECEITAS: "res://receitas",
	PASTA_FOTOS: "res://fotos_npcs",
	PASTA_MODULOS: "res://modulos",
	PASTA_ITENS: "res://itens",
	PASTA_EMBLEMAS: "res://emblemas",
	PASTA_PERFIS_DO_PROJETO: "res://perfis",
	PASTA_ETIQUETAS: "res://etiquetas",
	PASTA_IDADES: "res://idades",
	PASTA_EXPRESSOES: "res://expressoes",
	PASTA_POSES: "res://poses",
	PASTA_DESENHOS: "res://desenhos",
	PASTA_MARCAS: "res://marcas",
	PASTA_NPCS: "res://npcs",
	PASTA_PEDIDOS: "res://pedidos",
	PASTA_CIDADES: "res://cidades",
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


static func pasta_perfis() -> String:
	return str(ProjectSettings.get_setting(PASTA_PERFIS_DO_PROJETO, PADROES[PASTA_PERFIS_DO_PROJETO]))


static func pasta_etiquetas() -> String:
	return str(ProjectSettings.get_setting(PASTA_ETIQUETAS, PADROES[PASTA_ETIQUETAS]))


static func pasta_idades() -> String:
	return str(ProjectSettings.get_setting(PASTA_IDADES, PADROES[PASTA_IDADES]))


static func pasta_expressoes() -> String:
	return str(ProjectSettings.get_setting(PASTA_EXPRESSOES, PADROES[PASTA_EXPRESSOES]))


static func pasta_poses() -> String:
	return str(ProjectSettings.get_setting(PASTA_POSES, PADROES[PASTA_POSES]))


static func pasta_desenhos() -> String:
	return str(ProjectSettings.get_setting(PASTA_DESENHOS, PADROES[PASTA_DESENHOS]))


static func pasta_marcas() -> String:
	return str(ProjectSettings.get_setting(PASTA_MARCAS, PADROES[PASTA_MARCAS]))


## Onde ficam os NPCs assados (nucleo/assador.gd). Fora do git: são entrega do jogo, não código do plugin.
static func pasta_npcs() -> String:
	return str(ProjectSettings.get_setting(PASTA_NPCS, PADROES[PASTA_NPCS]))


## Ligado (o `--teste` do pedido e os testes antigos), só valem as bases que não servem para entrega: o NPC é o boneco do VRoid.
static var bonecos_de_teste := false


## As bases, com a de menor `ordem` na frente: a própria antes da do VRoid.
static func carregar_bases() -> Array[PerfilDeBase]:
	var lista: Array[PerfilDeBase] = []
	for arquivo: String in ResourceLoader.list_directory(PASTA_BASES):
		if arquivo.get_extension() == "tres":
			var perfil := load(PASTA_BASES.path_join(arquivo)) as PerfilDeBase
			if perfil != null and not (bonecos_de_teste and perfil.entrega):
				# Entra depois das que têm a mesma ordem: a lista não depende de como o Godot ordena.
				var onde := lista.size()
				while onde > 0 and lista[onde - 1].ordem > perfil.ordem:
					onde -= 1
				lista.insert(onde, perfil)
	return lista


## Os perfis de sorteio, na ordem do painel: os do plugin e os da pasta do projeto. Um arquivo novo numa das duas
## basta para o perfil existir na lista, no sorteio, no lote e na ficha. Com o mesmo id e classe, vale o do projeto.
static func carregar_perfis_de_sorteio() -> Array[PerfilDeSorteio]:
	var por_nome: Dictionary[String, PerfilDeSorteio] = {}
	for pasta: String in [PASTA_PERFIS, pasta_perfis()]:
		if not DirAccess.dir_exists_absolute(pasta):
			continue
		for arquivo: String in ResourceLoader.list_directory(pasta):
			if arquivo.get_extension() == "tres":
				var perfil := load(pasta.path_join(arquivo)) as PerfilDeSorteio
				if perfil != null:
					por_nome["%s/%s" % [perfil.id, perfil.classe]] = perfil
	var lista: Array[PerfilDeSorteio] = []
	lista.assign(por_nome.values())
	lista.sort_custom(func(a: PerfilDeSorteio, b: PerfilDeSorteio) -> bool:
		return a.ordem < b.ordem if a.ordem != b.ordem else a.nome < b.nome)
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


## Palavras do projeto para o pedido em frase (nucleo/vocabulario.gd): arquivos *.pedidos.json.
static func pasta_pedidos() -> String:
	return str(ProjectSettings.get_setting(PASTA_PEDIDOS, PADROES[PASTA_PEDIDOS]))


## Uma cidade por arquivo (nucleo/cidade.gd): quem mora nela, para o pedido não repetir parecidos.
static func pasta_cidades() -> String:
	return str(ProjectSettings.get_setting(PASTA_CIDADES, PADROES[PASTA_CIDADES]))
