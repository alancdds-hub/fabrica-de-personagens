extends SceneTree
## Folha de roupas em NPCs completos: braços soltos de frente, três-quartos e costas, andando de frente e de
## lado, e o rosto de perto. Precisa de tela.
##   godot --path . --script testes/foto_roupa.gd -- <saida.png> <f|m> <traje> [<traje>...]
## Com equipamento ou emblema, as vistas mudam para mostrá-los.
## Traje: peças separadas por "+", e depois cores e equipamento, se quiser:
##   perfil:heroi guerreiro   (seis NPCs sorteados com este perfil, só de três-quartos)
##   cabelo_f06+cima_f71+baixo_f71+calcado_f71:idade=crianca   (criança: sem a roupa infantil completa não sai foto)
##   cabelo_m05+vestido_m51+calcado_m03:roupa=8fa6cc:cabelo=d9b36c:mao_direita=espada:emblema=lua:lugar=costas

const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const PerfilDeBase := preload("res://addons/fabrica_personagens/nucleo/perfil_de_base.gd")
const CatalogoPecas := preload("res://addons/fabrica_personagens/nucleo/catalogo_pecas.gd")
const ReceitaNpc := preload("res://addons/fabrica_personagens/nucleo/receita_npc.gd")
const PerfilDeSorteio := preload("res://addons/fabrica_personagens/nucleo/perfil_de_sorteio.gd")
const Sorteador := preload("res://addons/fabrica_personagens/nucleo/sorteador.gd")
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
const ERGUENDO := {
	"LeftUpperArm": Vector3(-20, 0, -66), "LeftLowerArm": Vector3(0, -85, 0),
	"RightUpperArm": Vector3(-15, 0, 66), "RightLowerArm": Vector3(0, 85, 0),
}
## pose, giro, altura do alvo (fração da altura), distância
const VISTAS_COM_ITEM: Array[Array] = [
	[SOLTO, 0.0, 0.5, 4.6], [SOLTO, 40.0, 0.5, 4.6], [SOLTO, 200.0, 0.5, 4.6],
	[ERGUENDO, 25.0, 0.5, 4.6], [ERGUENDO, 90.0, 0.5, 4.6], [ERGUENDO, -30.0, 0.72, 1.9],
]
const VISTAS_COM_EMBLEMA: Array[Array] = [
	[SOLTO, 30.0, 0.55, 4.1], [SOLTO, 180.0, 0.55, 4.1], [ANDANDO, 35.0, 0.55, 4.1],
	[SOLTO, 15.0, 0.78, 1.2], [SOLTO, 75.0, 0.8, 1.2], [ANDANDO, 170.0, 0.75, 1.5],
]
const VISTAS: Array[Array] = [
	[SOLTO, 0.0, 0.55, 4.1], [SOLTO, 38.0, 0.55, 4.1], [SOLTO, 180.0, 0.55, 4.1],
	[ANDANDO, 25.0, 0.55, 4.1], [ANDANDO, 90.0, 0.55, 4.1], [SOLTO, 18.0, 0.93, 1.45],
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
			var fotos: Array[Image] = []
			if args[i + 2].begins_with("perfil:"):
				for r: ReceitaNpc in _sorteados(perfil, catalogo, args[i + 2].trim_prefix("perfil:")):
					fotos.append_array(await _fotografar(montador.montar(r), perfil, [VISTAS[1]]))
			else:
				var r := _receita(perfil, catalogo, args[i + 2])
				var npc := montador.montar(r)
				if npc == null:
					print("SEM FOTO: ", montador.avisos)
					continue
				fotos = await _fotografar(npc, perfil, VISTAS_COM_ITEM if not r.modulos.is_empty() else (
					VISTAS_COM_EMBLEMA if not r.emblema.is_empty() else VISTAS))
			for aviso: String in montador.avisos:
				print("AVISO ", aviso)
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
		elif par[0] == "idade":
			receita.idade = par[1]
		elif par[0] in ["emblema", "lugar", "cor_1", "cor_2"]:
			receita.emblema["desenho" if par[0] == "emblema" else par[0]] = par[1]
		else:
			receita.modulos.get_or_add("equipamento", {"versao": 1, "campos": {}})["campos"][par[0]] = par[1]
	return receita


func _sorteados(base: PerfilDeBase, catalogo: CatalogoPecas, nome: String) -> Array[ReceitaNpc]:
	var saida: Array[ReceitaNpc] = []
	for p: PerfilDeSorteio in Configuracao.carregar_perfis_de_sorteio():
		if " ".join([p.id, p.classe]).strip_edges() != nome:
			continue
		for semente: int in VISTAS.size():
			var r := ReceitaNpc.new()
			r.usar_base(base)
			r.catalogo = catalogo.versoes.atual()
			saida.append(Sorteador.sortear(r, 1000 + semente * 7919, catalogo, p))
	return saida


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


func _fotografar(modelo: Node3D, perfil: PerfilDeBase, vistas: Array[Array]) -> Array[Image]:
	var fotos: Array[Image] = []
	var molas := modelo.get_node_or_null(^"secondary")
	if molas != null:
		molas.free()
	_janela.add_child(modelo)
	var esqueleto := modelo.find_child(perfil.nome_esqueleto, true, false) as Skeleton3D
	var altura := esqueleto.get_bone_global_rest(esqueleto.find_bone(perfil.osso_cabeca)).origin.y + 0.2
	await process_frame
	for vista: Array in vistas:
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
	# Só os ossos das poses: a mão fechada em volta do cabo fica como está.
	for osso: String in SOLTO.merged(ANDANDO).merged(ERGUENDO):
		esqueleto.reset_bone_pose(esqueleto.find_bone(osso))
	for osso: String in pose:
		var i := esqueleto.find_bone(osso)
		var giro := Quaternion.from_euler(pose[osso] * PI / 180.0)
		var pai := esqueleto.get_bone_parent(i)
		var base := esqueleto.get_bone_global_rest(pai).basis.get_rotation_quaternion() if pai >= 0 else Quaternion()
		esqueleto.set_bone_pose_rotation(i, base.inverse() * giro * base * esqueleto.get_bone_rest(i).basis.get_rotation_quaternion())
