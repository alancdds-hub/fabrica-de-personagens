extends SceneTree
## Monta algumas receitas e salva fotos da prévia, para conferir o visual MToon. Precisa de tela.
##   godot --path . --script testes/foto.gd -- <pasta de saída>

const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const PerfilDeBase := preload("res://addons/fabrica_personagens/nucleo/perfil_de_base.gd")
const CatalogoPecas := preload("res://addons/fabrica_personagens/nucleo/catalogo_pecas.gd")
const ReceitaNpc := preload("res://addons/fabrica_personagens/nucleo/receita_npc.gd")
const Montador := preload("res://addons/fabrica_personagens/nucleo/montador.gd")
const Previa3D := preload("res://addons/fabrica_personagens/painel/previa_3d.gd")
const Sorteador := preload("res://addons/fabrica_personagens/nucleo/sorteador.gd")
const TAMANHO := Vector2i(420, 760)


func _initialize() -> void:
	var saida := OS.get_cmdline_user_args()[0]
	# Em _initialize a árvore ainda não começou: sem este quadro a primeira foto não tem get_tree().
	await process_frame
	var previa := Previa3D.new()
	previa.custom_minimum_size = TAMANHO
	previa.size = TAMANHO
	root.add_child(previa)
	for perfil: PerfilDeBase in Configuracao.carregar_bases():
		var catalogo := CatalogoPecas.new(perfil, Configuracao.pasta_personagens())
		var montador := Montador.new(catalogo)
		var s := perfil.sexo
		var trajes: Array[Dictionary] = [
			{},
			{"cabelo": "cabelo_%s05" % s, "cima": "cima_%s01" % s, "baixo": "baixo_%s04" % s, "calcado": "calcado_%s02" % s},
			{"cabelo": "cabelo_%s08" % s, "vestido": "vestido_%s01" % s, "calcado": "calcado_%s01" % s},
			{"cabelo": "cabelo_%s10" % s, "conjunto": "conjunto_%s05" % s},
		]
		var receitas: Array[ReceitaNpc] = []
		for traje: Dictionary in trajes:
			receitas.append(ReceitaNpc.de_dicionario({"base": perfil.id, "pecas": traje}))
		await _folha(previa, montador, receitas, false, saida.path_join("foto_%s.png" % perfil.id))

		# A primeira sem cor, para comparar; as outras com tons bem diferentes.
		var base: ReceitaNpc = ReceitaNpc.de_dicionario({"base": perfil.id, "pecas": trajes[1]})
		var tons: Array[Dictionary] = [
			{},
			{"pele": "#f2d5c0", "cabelo": "#f0ddab", "olhos": "#4f86c6", "sobrancelha": "#f0ddab", "roupa": "#8fa6cc"},
			{"pele": "#d6a47f", "cabelo": "#a8452a", "olhos": "#5f9457", "sobrancelha": "#a8452a", "roupa": "#a3b583"},
			{"pele": "#a0704c", "cabelo": "#221c1b", "olhos": "#8a5a34", "sobrancelha": "#221c1b", "roupa": "#cf8378"},
			{"pele": "#5f3d2b", "cabelo": "#aaa6a5", "olhos": "#b0842f", "sobrancelha": "#aaa6a5", "roupa": "#efe2c6"},
			{"pele": "#f7e3d4", "cabelo": "#d6708a", "olhos": "#8a57bd", "sobrancelha": "#d6708a", "roupa": "#77717e"},
		]
		receitas.clear()
		for cores: Dictionary in tons:
			var receita: ReceitaNpc = ReceitaNpc.de_dicionario(base.para_dicionario())
			for alvo: String in cores:
				receita.cores[alvo] = Color(cores[alvo])
			receitas.append(receita)
		await _folha(previa, montador, receitas, false, saida.path_join("cores_%s.png" % perfil.id))
		await _folha(previa, montador, receitas, true, saida.path_join("rostos_%s.png" % perfil.id))

		# Oito sorteios seguidos.
		receitas.clear()
		for semente: int in 8:
			receitas.append(Sorteador.sortear(base, semente + 1, catalogo))
		await _folha(previa, montador, receitas, false, saida.path_join("sorteio_%s.png" % perfil.id))

		# Uma folha com todos os perfis de sorteio: um por linha, seis NPCs em cada.
		var linhas: Array[Image] = []
		var vazia: ReceitaNpc = ReceitaNpc.de_dicionario({"base": perfil.id})
		for perfil_npc in Configuracao.carregar_perfis_de_sorteio():
			receitas.clear()
			for semente: int in 6:
				receitas.append(Sorteador.sortear(vazia, semente + 1, catalogo, perfil_npc))
			linhas.append(await _linha(previa, montador, receitas, false))
		var folha := Image.create_empty(linhas[0].get_width(), linhas[0].get_height() * linhas.size(),
			false, Image.FORMAT_RGB8)
		for i: int in linhas.size():
			folha.blit_rect(linhas[i], Rect2i(Vector2i.ZERO, linhas[i].get_size()),
				Vector2i(0, linhas[0].get_height() * i))
		folha.resize(folha.get_width() / 2, folha.get_height() / 2, Image.INTERPOLATE_LANCZOS)
		folha.save_png(saida.path_join("perfis_%s.png" % perfil.id))
	quit()


func _folha(previa: Previa3D, montador: Montador, receitas: Array[ReceitaNpc], rosto: bool,
		caminho: String) -> void:
	(await _linha(previa, montador, receitas, rosto)).save_png(caminho)


func _linha(previa: Previa3D, montador: Montador, receitas: Array[ReceitaNpc], rosto: bool) -> Image:
	var folha := Image.create_empty(TAMANHO.x * receitas.size(), TAMANHO.y, false, Image.FORMAT_RGB8)
	for i: int in receitas.size():
		previa.mostrar(montador.montar(receitas[i]))
		if rosto:
			previa.enquadrar_rosto(montador.catalogo.perfil.nome_esqueleto, montador.catalogo.perfil.osso_cabeca)
		elif i == 0:
			previa.enquadrar()
		for aviso: String in montador.avisos:
			print("AVISO ", aviso)
		var foto: Image = await previa.fotografar()
		foto.convert(Image.FORMAT_RGB8)
		folha.blit_rect(foto, Rect2i(Vector2i.ZERO, TAMANHO), Vector2i(TAMANHO.x * i, 0))
	return folha
