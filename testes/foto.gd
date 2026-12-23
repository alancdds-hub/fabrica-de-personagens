extends SceneTree
## Monta algumas receitas e salva fotos da prévia, para conferir o visual MToon. Precisa de tela.
##   godot --path . --script testes/foto.gd -- <pasta de saída>

const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const PerfilDeBase := preload("res://addons/fabrica_personagens/nucleo/perfil_de_base.gd")
const CatalogoPecas := preload("res://addons/fabrica_personagens/nucleo/catalogo_pecas.gd")
const ReceitaNpc := preload("res://addons/fabrica_personagens/nucleo/receita_npc.gd")
const Montador := preload("res://addons/fabrica_personagens/nucleo/montador.gd")
const Previa3D := preload("res://addons/fabrica_personagens/painel/previa_3d.gd")
const TAMANHO := Vector2i(420, 760)


func _initialize() -> void:
	var saida := OS.get_cmdline_user_args()[0]
	var previa := Previa3D.new()
	previa.custom_minimum_size = TAMANHO
	previa.size = TAMANHO
	root.add_child(previa)
	for perfil: PerfilDeBase in Configuracao.carregar_bases():
		var montador := Montador.new(CatalogoPecas.new(perfil, Configuracao.pasta_personagens()))
		var s := perfil.sexo
		var trajes: Array[Dictionary] = [
			{},
			{"cabelo": "cabelo_%s05" % s, "cima": "cima_%s01" % s, "baixo": "baixo_%s04" % s, "calcado": "calcado_%s02" % s},
			{"cabelo": "cabelo_%s08" % s, "vestido": "vestido_%s01" % s, "calcado": "calcado_%s01" % s},
			{"cabelo": "cabelo_%s10" % s, "conjunto": "conjunto_%s05" % s},
		]
		var folha := Image.create_empty(TAMANHO.x * trajes.size(), TAMANHO.y, false, Image.FORMAT_RGB8)
		for i: int in trajes.size():
			var receita: ReceitaNpc = ReceitaNpc.de_dicionario({"base": perfil.id, "pecas": trajes[i]})
			previa.mostrar(montador.montar(receita))
			if i == 0:
				previa.enquadrar()
			for aviso: String in montador.avisos:
				print("AVISO ", aviso)
			var foto: Image = await previa.fotografar()
			foto.convert(Image.FORMAT_RGB8)
			folha.blit_rect(foto, Rect2i(Vector2i.ZERO, TAMANHO), Vector2i(TAMANHO.x * i, 0))
		folha.save_png(saida.path_join("foto_%s.png" % perfil.id))
	quit()
