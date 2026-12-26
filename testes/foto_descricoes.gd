extends SceneTree
## Folha de fotos de adultos pedidos por descrição (A22.1): cada NPC vem de uma frase, vestido, de pé, com a frase embaixo.
## Precisa de tela. Não grava receita nenhuma: só monta e fotografa.
##   godot --path . --script testes/foto_descricoes.gd -- <saida.png> [semente]
## Sai uma folha com 4 colunas; o que cada frase pediu aparece na legenda.

const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const PerfilDeBase := preload("res://addons/fabrica_personagens/nucleo/perfil_de_base.gd")
const CatalogoPecas := preload("res://addons/fabrica_personagens/nucleo/catalogo_pecas.gd")
const ReceitaNpc := preload("res://addons/fabrica_personagens/nucleo/receita_npc.gd")
const Montador := preload("res://addons/fabrica_personagens/nucleo/montador.gd")
const Vocabulario := preload("res://addons/fabrica_personagens/nucleo/vocabulario.gd")
const Pedido := preload("res://addons/fabrica_personagens/nucleo/pedido.gd")
const Gerador := preload("res://addons/fabrica_personagens/nucleo/gerador_de_pedido.gd")
const Silhuetas := preload("res://testes/foto_silhuetas.gd")

const TAMANHO := Vector2i(300, 400)
const COLUNAS := 4
const FUNDO := Color(0.86, 0.87, 0.89)
const FRASES: Array[String] = [
	"um homem alto e forte, de ombros largos, cabelo preto curto, camisa cinza e calça",
	"uma mulher baixa e gorda, de cabelo castanho médio e vestido azul",
	"um homem magro e feio, de cabelo desalinhado e casaco",
	"uma mulher bonita de pernas grossas e busto grande, cabelo ruivo comprido e saia",
	"uma mulher alta e magra, de busto pequeno e cabelo loiro preso",
	"um velho baixo e barrigudo, de cabelo grisalho, com um cajado",
	"uma mulher jovem e forte, de ombros largos, cabelo curto espetado, camiseta e calça",
	"um homem gordo de pele escura, careca, de colete",
]

var _janela: SubViewport
var _camera: Camera3D
var _legenda: Label


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var semente := args[1].to_int() if args.size() > 1 else 3
	await process_frame
	_montar_estudio()
	var voc: Vocabulario = Vocabulario.do_projeto(true)
	var fotos: Array[Image] = []
	for i: int in FRASES.size():
		var analise := Pedido.de_frase(FRASES[i], voc)
		var g := Gerador.new(voc)
		if not g.gerar(analise, {"semente": semente + i, "limite": 0}):
			print("NÃO SAIU: ", FRASES[i], " ", g.erro)
			continue
		var r := g.receitas[0]
		print("FRASE ", i + 1, ": ", FRASES[i])
		print("  não entendi: ", analise["nao_entendi"], "  avisos: ", Array(g.avisos))
		print("  ", JSON.stringify(g.resumos[0]))
		var base: PerfilDeBase = null
		for b: PerfilDeBase in Configuracao.carregar_bases():
			if b.id == r.base:
				base = b
		var montador := Montador.new(CatalogoPecas.new(base, Configuracao.pasta_personagens()))
		fotos.append(await _fotografar(montador, r, base, "%d. %s" % [i + 1, FRASES[i]]))
	var linhas := ceili(fotos.size() / float(COLUNAS))
	var folha := Image.create_empty(TAMANHO.x * COLUNAS, TAMANHO.y * linhas, false, Image.FORMAT_RGBA8)
	folha.fill(FUNDO)
	for i: int in fotos.size():
		folha.blend_rect(fotos[i], Rect2i(Vector2i.ZERO, TAMANHO), Vector2i(i % COLUNAS * TAMANHO.x, i / COLUNAS * TAMANHO.y))
	folha.save_png(args[0])
	print("FOTO ", args[0])
	quit()


func _montar_estudio() -> void:
	_janela = SubViewport.new()
	_janela.size = TAMANHO
	_janela.own_world_3d = true
	_janela.transparent_bg = true
	_janela.msaa_3d = Viewport.MSAA_4X
	_janela.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_janela)
	var ambiente := Environment.new()
	ambiente.background_mode = Environment.BG_COLOR
	ambiente.background_color = FUNDO
	ambiente.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambiente.ambient_light_color = Color.WHITE
	ambiente.ambient_light_energy = 0.35
	var mundo := WorldEnvironment.new()
	mundo.environment = ambiente
	_janela.add_child(mundo)
	_camera = Camera3D.new()
	_camera.fov = 25.0
	_camera.near = 0.05
	_janela.add_child(_camera)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-12.0, 15.0, 0.0)
	sol.light_energy = 0.9
	_camera.add_child(sol)
	_legenda = Label.new()
	_legenda.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_legenda.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_legenda.position = Vector2(4, TAMANHO.y - 62)
	_legenda.size = Vector2(TAMANHO.x - 8, 60)
	_legenda.add_theme_font_size_override(&"font_size", 12)
	_legenda.add_theme_color_override(&"font_color", Color.BLACK)
	_janela.add_child(_legenda)
	var direcao := Vector3(0, 0.03, 1).normalized().rotated(Vector3.UP, deg_to_rad(18.0))
	_camera.position = Vector3(0, 0.82, 0) + direcao * 5.6
	_camera.basis = Basis.looking_at(-direcao)


func _fotografar(montador: Montador, r: ReceitaNpc, base: PerfilDeBase, legenda: String) -> Image:
	var modelo := montador.montar(r)
	if modelo == null:
		print("SEM MODELO para ", legenda, ": ", montador.avisos)
		var vazio := Image.create_empty(TAMANHO.x, TAMANHO.y, false, Image.FORMAT_RGBA8)
		vazio.fill(Color.TRANSPARENT)
		return vazio
	var molas := modelo.get_node_or_null(^"secondary")
	if molas != null:
		molas.free()
	_janela.add_child(modelo)
	_legenda.text = legenda
	Silhuetas.posar(modelo.find_child(base.nome_esqueleto, true, false) as Skeleton3D, montador, r, base)
	for i: int in 4:
		await RenderingServer.frame_post_draw
	var foto := _janela.get_texture().get_image()
	foto.convert(Image.FORMAT_RGBA8)
	modelo.free()
	return foto
