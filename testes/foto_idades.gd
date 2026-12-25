extends SceneTree
## Folha de idades: a mesma pessoa criança (vestida com a roupa infantil), jovem, adulta e velha (corpo inteiro e rosto de perto), uma pessoa por linha.
## Precisa de tela.
##   godot --path . --script testes/foto_idades.gd -- <saida.png> <f|m> [<perfil>[,<perfil>...]] [<semente inicial>]
## Cada linha é um sorteio do perfil (sem idade e sem travas além da idade), repetido nas quatro idades. Sem perfil,
## usa campones, nobre e guerreiro.

const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const PerfilDeBase := preload("res://addons/fabrica_personagens/nucleo/perfil_de_base.gd")
const PerfilDeSorteio := preload("res://addons/fabrica_personagens/nucleo/perfil_de_sorteio.gd")
const CatalogoPecas := preload("res://addons/fabrica_personagens/nucleo/catalogo_pecas.gd")
const ReceitaNpc := preload("res://addons/fabrica_personagens/nucleo/receita_npc.gd")
const Sorteador := preload("res://addons/fabrica_personagens/nucleo/sorteador.gd")
const Montador := preload("res://addons/fabrica_personagens/nucleo/montador.gd")
const Infancia := preload("res://addons/fabrica_personagens/nucleo/infancia.gd")
const FotoRoupa := preload("res://testes/foto_roupa.gd")

const TAMANHO := Vector2i(300, 540)
const IDADES: Array[String] = ["crianca", "jovem", "", "velho"]
const VISTAS: Array[Array] = [[FotoRoupa.SOLTO, 30.0, 0.52, 3.6], [FotoRoupa.SOLTO, 14.0, 0.925, 0.62]]

var _janela: SubViewport
var _camera: Camera3D


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_montar_estudio()
	var perfis_pedidos := (args[2] if args.size() > 2 else "campones,nobre,heroi guerreiro").split(",", false)
	var semente := int(args[3]) if args.size() > 3 else 100
	for base: PerfilDeBase in Configuracao.carregar_bases():
		if base.sexo != args[1]:
			continue
		var montador := Montador.new(CatalogoPecas.new(base, Configuracao.pasta_personagens()))
		var linhas: Array[Array] = []
		for nome: String in perfis_pedidos:
			var perfil_npc: PerfilDeSorteio = null
			for p: PerfilDeSorteio in Configuracao.carregar_perfis_de_sorteio():
				if " ".join([p.id, p.classe]).strip_edges() == nome.strip_edges():
					perfil_npc = p
			var r := ReceitaNpc.new()
			r.usar_base(base)
			r.catalogo = montador.catalogo.versoes.atual()
			if perfil_npc != null:
				r.perfil = perfil_npc.id
				r.classe = perfil_npc.classe
			r = Sorteador.sortear(r, semente, montador.catalogo, perfil_npc)
			semente += 17
			var fotos: Array[Image] = []
			for idade: String in IDADES:
				var copia := ReceitaNpc.de_dicionario(r.para_dicionario())
				if idade == "crianca":
					copia.idade = ""
					copia = Infancia.virar_crianca(copia, montador.catalogo)
				else:
					copia.idade = idade
				var npc := montador.montar(copia)
				if npc == null:
					print("SEM FOTO: ", montador.avisos)
					continue
				fotos.append_array(await _fotografar(npc, base, VISTAS))
			print("LINHA ", nome, " semente ", r.semente, " formas ", r.formas, " altura ", r.altura, " cabelo ", r.cores.get("cabelo"))
			linhas.append(fotos)
		_salvar(linhas, args[0])
	quit()


func _salvar(linhas: Array[Array], saida: String) -> void:
	var colunas := 0
	for fotos: Array in linhas:
		colunas = maxi(colunas, fotos.size())
	var folha := Image.create_empty(TAMANHO.x * colunas, TAMANHO.y * linhas.size(), false, Image.FORMAT_RGB8)
	for i: int in linhas.size():
		for j: int in linhas[i].size():
			folha.blit_rect(linhas[i][j], Rect2i(Vector2i.ZERO, TAMANHO), Vector2i(TAMANHO.x * j, TAMANHO.y * i))
	folha.save_png(saida)
	print("FOTO ", saida)


func _montar_estudio() -> void:
	_janela = SubViewport.new()
	_janela.size = TAMANHO
	_janela.own_world_3d = true
	_janela.msaa_3d = Viewport.MSAA_8X
	_janela.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_janela)
	var ambiente := Environment.new()
	ambiente.background_mode = Environment.BG_COLOR
	ambiente.background_color = Color(0.23, 0.25, 0.29)
	ambiente.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambiente.ambient_light_color = Color.WHITE
	ambiente.ambient_light_energy = 0.35
	var mundo := WorldEnvironment.new()
	mundo.environment = ambiente
	_janela.add_child(mundo)
	_camera = Camera3D.new()
	_camera.fov = 30.0
	_camera.near = 0.05
	_janela.add_child(_camera)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-14.0, 22.0, 0.0)
	sol.light_energy = 0.9
	_camera.add_child(sol)


func _fotografar(modelo: Node3D, perfil: PerfilDeBase, vistas: Array[Array]) -> Array[Image]:
	var fotos: Array[Image] = []
	var molas := modelo.get_node_or_null(^"secondary")
	if molas != null:
		molas.free()
	_janela.add_child(modelo)
	var esqueleto := modelo.find_child(perfil.nome_esqueleto, true, false) as Skeleton3D
	# Mesma câmera para as quatro idades: a diferença de altura aparece na foto.
	var altura := esqueleto.get_bone_global_rest(esqueleto.find_bone(perfil.osso_cabeca)).origin.y + 0.2
	altura = 1.55 + 0.2 if perfil.sexo == "f" else 1.62 + 0.2
	await process_frame
	for vista: Array in vistas:
		FotoRoupa.posar(esqueleto, vista[0])
		var direcao := Vector3(0, 0.06, 1).normalized().rotated(Vector3.UP, deg_to_rad(vista[1]))
		var alvo := Vector3(0, altura * float(vista[2]), 0)
		if float(vista[3]) < 1.0:
			# Rosto de perto: segue a cabeça de cada um, e não a câmera das outras fotos.
			alvo = modelo.transform * (esqueleto.transform * esqueleto.get_bone_global_pose(esqueleto.find_bone(perfil.osso_cabeca)).origin + Vector3(0, 0.07, 0))
		_camera.position = alvo + direcao * float(vista[3])
		_camera.basis = Basis.looking_at(-direcao)
		for i: int in 3:
			await RenderingServer.frame_post_draw
		var foto := _janela.get_texture().get_image()
		foto.convert(Image.FORMAT_RGB8)
		fotos.append(foto)
	modelo.queue_free()
	return fotos
