extends SceneTree
## Folha de silhuetas: todos os perfis lado a lado, pequenos, coloridos em cima e em preto embaixo, com os itens nas
## mãos numa pose de pé. No fim, escreve os pares que mais se confundem só pelo contorno. Precisa de tela.
##   godot --path . --script testes/foto_silhuetas.gd -- <saida.png> <f|m> [combate|todos] [NPCs por perfil] [semente]
## "combate" são as classes de herói e o guarda. A comparação junta todos os NPCs de cada perfil.

const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const PerfilDeBase := preload("res://addons/fabrica_personagens/nucleo/perfil_de_base.gd")
const PerfilDeSorteio := preload("res://addons/fabrica_personagens/nucleo/perfil_de_sorteio.gd")
const CatalogoPecas := preload("res://addons/fabrica_personagens/nucleo/catalogo_pecas.gd")
const ReceitaNpc := preload("res://addons/fabrica_personagens/nucleo/receita_npc.gd")
const Sorteador := preload("res://addons/fabrica_personagens/nucleo/sorteador.gd")
const Montador := preload("res://addons/fabrica_personagens/nucleo/montador.gd")

const TAMANHO := Vector2i(264, 340)
const COLUNAS := 8
const GIRO_DA_CAMERA := 22.0
const FUNDO := Color(0.86, 0.87, 0.89)
const BRACO_SOLTO := 66.0
## Para onde vai o antebraço direito que segura alguma coisa (o esquerdo é o espelho).
const RUMO := Vector3(-0.72, 0.05, 0.69)

var _janela: SubViewport
var _camera: Camera3D
var _legenda: Label


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var so_combate := args.size() > 2 and args[2] == "combate"
	var por_perfil := args[3].to_int() if args.size() > 3 else 1
	var primeira := args[4].to_int() if args.size() > 4 else 1
	await process_frame
	_montar_estudio()
	for base: PerfilDeBase in Configuracao.carregar_bases():
		if base.sexo != args[1]:
			continue
		var catalogo := CatalogoPecas.new(base, Configuracao.pasta_personagens())
		var montador := Montador.new(catalogo)
		var coloridas: Array[Image] = []
		var pretas: Array[Image] = []
		var contornos: Dictionary[String, Array] = {}
		var perfis := Configuracao.carregar_perfis_de_sorteio().filter(func(p: PerfilDeSorteio) -> bool:
			return not so_combate or p.id in ["heroi", "guarda"])
		for i: int in por_perfil:
			for p: PerfilDeSorteio in perfis:
				var r := ReceitaNpc.new()
				r.usar_base(base)
				r.catalogo = catalogo.versoes.atual()
				r = Sorteador.sortear(r, primeira + i * 7919, catalogo, p)
				var foto := await _fotografar(montador, r, base, p.nome)
				for aviso: String in montador.avisos:
					print("AVISO ", p.nome, ": ", aviso)
				coloridas.append(foto)
				pretas.append(_preta(foto))
				contornos.get_or_add(p.nome, []).append(_mapa(foto))
		_juntar(coloridas, pretas, perfis.size() if so_combate else COLUNAS).save_png(args[0])
		print("FOTO ", args[0])
		_comparar(contornos)
	quit()


## Uma fila colorida e, logo abaixo, a mesma fila em preto.
func _juntar(coloridas: Array[Image], pretas: Array[Image], colunas: int) -> Image:
	var filas := ceili(coloridas.size() / float(colunas))
	var folha := Image.create_empty(TAMANHO.x * colunas, TAMANHO.y * filas * 2, false, Image.FORMAT_RGBA8)
	folha.fill(FUNDO)
	for i: int in coloridas.size():
		var onde := Vector2i(i % colunas * TAMANHO.x, i / colunas * 2 * TAMANHO.y)
		folha.blend_rect(coloridas[i], Rect2i(Vector2i.ZERO, TAMANHO), onde)
		folha.blend_rect(pretas[i], Rect2i(Vector2i.ZERO, TAMANHO), onde + Vector2i(0, TAMANHO.y))
	return folha


func _preta(foto: Image) -> Image:
	var saida := foto.duplicate() as Image
	for y: int in TAMANHO.y - 26:
		for x: int in TAMANHO.x:
			saida.set_pixel(x, y, Color.TRANSPARENT if foto.get_pixel(x, y).a < 0.4 else Color.BLACK)
	return saida


## O contorno em quadros de 2 x 2: 1 onde há personagem.
func _mapa(foto: Image) -> PackedByteArray:
	var mapa := PackedByteArray()
	for y: int in range(0, TAMANHO.y - 26, 2):
		for x: int in range(0, TAMANHO.x, 2):
			mapa.append(0 if foto.get_pixel(x, y).a < 0.4 else 1)
	return mapa


## Quanto os contornos de dois perfis coincidem: a média, entre os NPCs, do que está nos dois sobre o que está em algum.
func _comparar(contornos: Dictionary[String, Array]) -> void:
	var pares: Array[Array] = []
	var nomes := contornos.keys()
	for i: int in nomes.size():
		for j: int in range(i + 1, nomes.size()):
			var soma := 0.0
			for a: PackedByteArray in contornos[nomes[i]]:
				for b: PackedByteArray in contornos[nomes[j]]:
					var juntos := 0
					var algum := 0
					for k: int in a.size():
						juntos += a[k] & b[k]
						algum += a[k] | b[k]
					soma += juntos / float(maxi(algum, 1))
			pares.append([soma / (contornos[nomes[i]].size() * contornos[nomes[j]].size()), nomes[i], nomes[j]])
	pares.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for par: Array in pares.slice(0, 12):
		print("PARECIDOS %.2f  %s x %s" % par)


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
	_legenda.position = Vector2(0, TAMANHO.y - 26)
	_legenda.size = Vector2(TAMANHO.x, 24)
	_legenda.add_theme_font_size_override(&"font_size", 14)
	_legenda.add_theme_color_override(&"font_color", Color.BLACK)
	_janela.add_child(_legenda)
	var direcao := Vector3(0, 0.03, 1).normalized().rotated(Vector3.UP, deg_to_rad(GIRO_DA_CAMERA))
	_camera.position = Vector3(0, 1.12, 0) + direcao * 6.2
	_camera.basis = Basis.looking_at(-direcao)


func _fotografar(montador: Montador, r: ReceitaNpc, base: PerfilDeBase, legenda: String) -> Image:
	var modelo := montador.montar(r)
	var molas := modelo.get_node_or_null(^"secondary")
	if molas != null:
		molas.free()
	_janela.add_child(modelo)
	_legenda.text = legenda
	posar(modelo.find_child(base.nome_esqueleto, true, false) as Skeleton3D, montador, r, base)
	for i: int in 4:
		await RenderingServer.frame_post_draw
	var foto := _janela.get_texture().get_image()
	foto.convert(Image.FORMAT_RGBA8)
	modelo.free()
	return foto


## Braços soltos; a mão que segura um item vem à frente e para o lado, com o item de pé. O que se
## leva pendurado (lanterna, bolsa, balança) pende do braço solto.
static func posar(esqueleto: Skeleton3D, montador: Montador, r: ReceitaNpc, base: PerfilDeBase) -> void:
	var mostrados := montador.itens.mostrados(r, base)
	for lado: Array in [["Right", "mao_direita", 1.0], ["Left", "mao_esquerda", -1.0]]:
		var s: float = lado[2]
		_girar(esqueleto, lado[0] + "UpperArm", Quaternion(Vector3.BACK, deg_to_rad(BRACO_SOLTO * s)))
		var item: Dictionary = montador.itens.itens.get(mostrados.get("equipamento/" + lado[1], ""), {})
		if item.is_empty() or item.has("ponto_no_lugar_de"):
			_girar(esqueleto, lado[0] + "LowerArm", Quaternion(Vector3.BACK, deg_to_rad(74.0 * s)))
			continue
		if item.get("ajustes", {}).has(lado[1]):
			_girar(esqueleto, lado[0] + "UpperArm", Quaternion(Vector3.BACK, deg_to_rad(52.0 * s)))
			_girar(esqueleto, lado[0] + "LowerArm", Quaternion(Vector3.BACK, deg_to_rad(90.0 * s)))
			continue
		# Em repouso o item aponta para a frente (Z); aqui ele aponta para cima.
		var rumo := Vector3(RUMO.x * s, RUMO.y, RUMO.z).normalized()
		var do_braco := Vector3(-s, 0, 0)
		var acima := (Vector3.UP - rumo * rumo.y).normalized()
		var giro := Basis(rumo, acima, rumo.cross(acima)) \
			* Basis(do_braco, Vector3.BACK, do_braco.cross(Vector3.BACK)).inverse()
		_girar(esqueleto, lado[0] + "LowerArm", giro.get_rotation_quaternion())
		_girar(esqueleto, lado[0] + "Hand", giro.get_rotation_quaternion())
	esqueleto.force_update_all_bone_transforms()


## Põe o osso girado, a partir do repouso, nos eixos do personagem.
static func _girar(esqueleto: Skeleton3D, osso: String, giro: Quaternion) -> void:
	var i := esqueleto.find_bone(osso)
	var pai := esqueleto.get_bone_global_pose(esqueleto.get_bone_parent(i)).basis.get_rotation_quaternion()
	esqueleto.set_bone_pose_rotation(i,
		pai.inverse() * giro * esqueleto.get_bone_global_rest(i).basis.get_rotation_quaternion())
