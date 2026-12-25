extends SceneTree
## Folha de roupas em NPCs completos: braços soltos de frente, três-quartos e costas, andando de frente e de
## lado, e o rosto de perto. Precisa de tela.
##   godot --path . --script testes/foto_roupa.gd -- <saida.png> <f|m> <traje> [<traje>...]
## Traje: peças separadas por "+", e depois cores e equipamento, se quiser:
##   cabelo_m05+vestido_m51+calcado_m03:roupa=8fa6cc:cabelo=d9b36c:mao_direita=espada:emblema=lua

const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const PerfilDeBase := preload("res://addons/fabrica_personagens/nucleo/perfil_de_base.gd")
const CatalogoPecas := preload("res://addons/fabrica_personagens/nucleo/catalogo_pecas.gd")
const ReceitaNpc := preload("res://addons/fabrica_personagens/nucleo/receita_npc.gd")
const Montador := preload("res://addons/fabrica_personagens/nucleo/montador.gd")

const TAMANHO := Vector2i(400, 720)
const SOLTO := {
	"LeftUpperArm": Vector3(0, 0, -68), "RightUpperArm": Vector3(0, 0, 68),
	"LeftLowerArm": Vector3(-14, 0, 0), "RightLowerArm": Vector3(-14, 0, 0),
}
const ANDANDO := {
	"LeftUpperArm": Vector3(28, 0, -62), "RightUpperArm": Vector3(-28, 0, 62),
	"LeftLowerArm": Vector3(-30, 0, 0), "RightLowerArm": Vector3(-45, 0, 0),
	"LeftUpperLeg": Vector3(-32, 0, 0), "LeftLowerLeg": Vector3(22, 0, 0),
	"RightUpperLeg": Vector3(20, 0, 0), "RightLowerLeg": Vector3(24, 0, 0), "Spine": Vector3(4, 8, 0),
}
## pose, giro, altura do alvo (fração da altura), distância
const VISTAS: Array[Array] = [
	[SOLTO, 0.0, 0.5, 3.75], [SOLTO, 38.0, 0.5, 3.75], [SOLTO, 180.0, 0.5, 3.75],
	[ANDANDO, 25.0, 0.5, 3.75], [ANDANDO, 90.0, 0.5, 3.75], [SOLTO, 18.0, 0.86, 1.15],
]

var _janela: SubViewport
var _camera: Camera3D


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_montar_estudio()
	for perfil: PerfilDeBase in Configuracao.carregar_bases():
		if perfil.sexo != args[1]:
			continue
		var catalogo := CatalogoPecas.new(perfil, Configuracao.pasta_personagens())
		var montador := Montador.new(catalogo)
		var folha := Image.create_empty(TAMANHO.x * VISTAS.size(), TAMANHO.y * (args.size() - 2), false, Image.FORMAT_RGB8)
		for i: int in args.size() - 2:
			var modelo := montador.montar(_receita(perfil, catalogo, args[i + 2]))
			for aviso: String in montador.avisos:
				print("AVISO ", aviso)
			var fotos := await _fotografar(modelo, perfil)
			for j: int in fotos.size():
				folha.blit_rect(fotos[j], Rect2i(Vector2i.ZERO, TAMANHO), Vector2i(TAMANHO.x * j, TAMANHO.y * i))
		folha.save_png(args[0])
		print("FOTO ", args[0])
	quit()


func _receita(perfil: PerfilDeBase, catalogo: CatalogoPecas, texto: String) -> ReceitaNpc:
	var partes := texto.split(":")
	var receita := ReceitaNpc.new()
	receita.usar_base(perfil)
	for id: String in partes[0].split("+"):
		if catalogo.peca(id) == null:
			print("AVISO não existe: ", id)
			continue
		receita.vestir(catalogo.peca(id).encaixe, id, perfil)
	for parte: String in partes.slice(1):
		var par := parte.split("=")
		if perfil.alvos_de_cor.has(par[0]):
			receita.cores[par[0]] = Color(par[1])
	return receita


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
	sol.rotation_degrees = Vector3(-12.0, 15.0, 0.0)
	sol.light_energy = 0.9
	_camera.add_child(sol)


func _fotografar(modelo: Node3D, perfil: PerfilDeBase) -> Array[Image]:
	var fotos: Array[Image] = []
	var molas := modelo.get_node_or_null(^"secondary")
	if molas != null:
		molas.free()
	_janela.add_child(modelo)
	var esqueleto := modelo.find_child(perfil.nome_esqueleto, true, false) as Skeleton3D
	var altura := esqueleto.get_bone_global_rest(esqueleto.find_bone(perfil.osso_cabeca)).origin.y + 0.2
	await process_frame
	for vista: Array in VISTAS:
		posar(esqueleto, vista[0])
		var direcao := Vector3(0, 0.06, 1).normalized().rotated(Vector3.UP, deg_to_rad(vista[1]))
		_camera.position = Vector3(0, altura * float(vista[2]), 0) + direcao * float(vista[3])
		_camera.basis = Basis.looking_at(-direcao)
		for i: int in 4:
			await RenderingServer.frame_post_draw
		var foto := _janela.get_texture().get_image()
		foto.convert(Image.FORMAT_RGB8)
		fotos.append(foto)
	modelo.queue_free()
	return fotos


## Giros em graus no espaço do personagem (x = para a esquerda dele, y = para cima, z = para a frente).
static func posar(esqueleto: Skeleton3D, pose: Dictionary) -> void:
	esqueleto.reset_bone_poses()
	for osso: String in pose:
		var i := esqueleto.find_bone(osso)
		var giro := Quaternion.from_euler(pose[osso] * PI / 180.0)
		var pai := esqueleto.get_bone_parent(i)
		var base := esqueleto.get_bone_global_rest(pai).basis.get_rotation_quaternion() if pai >= 0 else Quaternion()
		esqueleto.set_bone_pose_rotation(i, base.inverse() * giro * base * esqueleto.get_bone_rest(i).basis.get_rotation_quaternion())
