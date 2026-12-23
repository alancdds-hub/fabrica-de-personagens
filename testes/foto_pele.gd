extends SceneTree
## Confere a pele sob a roupa: cada traje de frente, de lado e de costas, parado e em pose. Precisa de tela.
##   godot --path . --script testes/foto_pele.gd -- <pasta de saída> [f|m|fm] [trajes] [opções]
## Trajes separados por vírgula, peças de um traje por "+": cima_f01+baixo_f01,vestido_f02
##   "pecas" = cada peça sozinha; "combinacoes" = trajes completos variados. Padrão: pecas.
## Opções: marcar (pele em magenta), original (linha extra com o .vrm do VRoid, só para peça sozinha),
##   juntar (6 trajes por folha, menores), sem_mascara (como era antes),
##   medir (sem fotos: conta os pontos de pele a mais e a menos que no original).

const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const PerfilDeBase := preload("res://addons/fabrica_personagens/nucleo/perfil_de_base.gd")
const CatalogoPecas := preload("res://addons/fabrica_personagens/nucleo/catalogo_pecas.gd")
const CarregadorModelo := preload("res://addons/fabrica_personagens/nucleo/carregador_modelo.gd")
const ReceitaNpc := preload("res://addons/fabrica_personagens/nucleo/receita_npc.gd")
const Montador := preload("res://addons/fabrica_personagens/nucleo/montador.gd")

const TAMANHO := Vector2i(330, 600)
const POR_FOLHA := 6
const GIROS: Array[float] = [0.0, 90.0, 180.0]
## Giros em graus no espaço do personagem (x = para a esquerda dele, y = para cima, z = para a frente).
const POSES: Array[Dictionary] = [
	{},
	{
		"LeftUpperArm": Vector3(0, 0, -65), "RightUpperArm": Vector3(0, 0, 65),
		"LeftLowerArm": Vector3(-70, 0, 0), "RightLowerArm": Vector3(-25, 0, 0),
		"LeftUpperLeg": Vector3(-50, 0, 0), "LeftLowerLeg": Vector3(65, 0, 0),
		"RightUpperLeg": Vector3(22, 0, 0), "RightLowerLeg": Vector3(20, 0, 0),
		"RightFoot": Vector3(20, 0, 0), "Spine": Vector3(8, 12, 0),
	},
]

var _janela: SubViewport
var _camera: Camera3D
var _magenta: StandardMaterial3D


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var saida := args[0]
	DirAccess.make_dir_recursive_absolute(saida)
	var sexos := args[1] if args.size() > 1 else "fm"
	var pedido := args[2] if args.size() > 2 else "pecas"
	var opcoes := args.slice(3)
	_montar_estudio()
	for perfil: PerfilDeBase in Configuracao.carregar_bases():
		if not sexos.contains(perfil.sexo):
			continue
		var catalogo := CatalogoPecas.new(perfil, Configuracao.pasta_personagens())
		var montador := Montador.new(catalogo)
		if opcoes.has("sem_mascara"):
			montador.set(&"usar_mascaras", false)
		var folhas: Array[Image] = []
		var trajes := _trajes(pedido, catalogo)
		for i: int in trajes.size():
			if opcoes.has("medir"):
				await _medir(catalogo, montador, trajes[i])
				continue
			var folha := await _folha(catalogo, montador, trajes[i], opcoes)
			var nome := "+".join(trajes[i])
			if not opcoes.has("juntar"):
				folha.save_png(saida.path_join(nome + ".png"))
				print("FOTO ", nome)
				continue
			folha.resize(folha.get_width() * 3 / 5, folha.get_height() * 3 / 5, Image.INTERPOLATE_LANCZOS)
			folhas.append(folha)
			var numero := i / POR_FOLHA + 1
			print("FOTO folha %s%d linha %d: %s" % [perfil.sexo, numero, folhas.size(), nome])
			if folhas.size() == POR_FOLHA or i == trajes.size() - 1:
				_empilhar(folhas).save_png(saida.path_join("folha_%s%d.png" % [perfil.sexo, numero]))
				folhas.clear()
	quit()


func _trajes(pedido: String, catalogo: CatalogoPecas) -> Array[Array]:
	var trajes: Array[Array] = []
	var perfil := catalogo.perfil
	if pedido == "pecas":
		for encaixe: String in perfil.encaixes:
			if encaixe != "cabelo":
				for peca: CatalogoPecas.Peca in catalogo.do_encaixe(encaixe):
					trajes.append([peca.id])
	elif pedido == "combinacoes":
		var cimas := catalogo.do_encaixe("cima")
		var baixos := catalogo.do_encaixe("baixo")
		var calcados := catalogo.do_encaixe("calcado")
		var vestidos := catalogo.do_encaixe("vestido")
		# Toda cima com todo baixo, e os calçados se revezando.
		for i: int in cimas.size():
			for j: int in baixos.size():
				trajes.append([cimas[i].id, baixos[j].id, calcados[(i + j) % calcados.size()].id])
		for i: int in vestidos.size():
			trajes.append([vestidos[i].id, calcados[i % calcados.size()].id])
	else:
		for texto: String in pedido.split(","):
			var traje := Array(texto.split("+"))
			if catalogo.peca(traje[0]) != null:
				trajes.append(traje)
	return trajes


func _montar_estudio() -> void:
	_janela = SubViewport.new()
	_janela.size = TAMANHO
	_janela.own_world_3d = true
	_janela.msaa_3d = Viewport.MSAA_4X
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
	_magenta = StandardMaterial3D.new()
	_magenta.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_magenta.albedo_color = Color(1, 0, 1)


func _receita(perfil: PerfilDeBase, catalogo: CatalogoPecas, traje: Array) -> ReceitaNpc:
	var receita := ReceitaNpc.new()
	receita.usar_base(perfil)
	for id: String in traje:
		receita.vestir(catalogo.peca(id).encaixe, id, perfil)
	return receita


func _original(catalogo: CatalogoPecas, id: String) -> Node3D:
	var caminho := catalogo.pasta.get_base_dir().path_join("roupas/%s.vrm" % id)
	return CarregadorModelo.carregar(caminho, false)


func _empilhar(folhas: Array[Image]) -> Image:
	var altura := 0
	for folha: Image in folhas:
		altura += folha.get_height()
	var junta := Image.create_empty(folhas[0].get_width(), altura, false, Image.FORMAT_RGB8)
	var y := 0
	for folha: Image in folhas:
		junta.blit_rect(folha, Rect2i(Vector2i.ZERO, folha.get_size()), Vector2i(0, y))
		y += folha.get_height()
	return junta


func _folha(catalogo: CatalogoPecas, montador: Montador, traje: Array, opcoes: PackedStringArray) -> Image:
	var modelos: Array[Node3D] = [montador.montar(_receita(catalogo.perfil, catalogo, traje))]
	for aviso: String in montador.avisos:
		print("AVISO ", aviso)
	if opcoes.has("original") and traje.size() == 1:
		var original := _original(catalogo, traje[0])
		if original != null:
			modelos.append(original)
	var colunas := POSES.size() * GIROS.size()
	var folha := Image.create_empty(TAMANHO.x * colunas, TAMANHO.y * modelos.size(), false, Image.FORMAT_RGB8)
	for linha: int in modelos.size():
		if opcoes.has("marcar"):
			_marcar(modelos[linha])
		var fotos := await _fotografar(modelos[linha], catalogo.perfil)
		for i: int in fotos.size():
			folha.blit_rect(fotos[i], Rect2i(Vector2i.ZERO, TAMANHO), Vector2i(TAMANHO.x * i, TAMANHO.y * linha))
	return folha


func _medir(catalogo: CatalogoPecas, montador: Montador, traje: Array) -> void:
	var montado := montador.montar(_receita(catalogo.perfil, catalogo, traje))
	var original := _original(catalogo, traje[0])
	if original == null:
		print("MEDIDA %-13s  o original não abriu" % traje[0])
		montado.free()
		return
	_marcar(montado)
	_marcar(original)
	var a := await _fotografar(montado, catalogo.perfil)
	var b := await _fotografar(original, catalogo.perfil)
	var texto := ""
	for i: int in a.size():
		var a_mais := 0
		var a_menos := 0
		for y: int in TAMANHO.y:
			for x: int in TAMANHO.x:
				var na := _e_magenta(a[i].get_pixel(x, y))
				if na != _e_magenta(b[i].get_pixel(x, y)):
					if na:
						a_mais += 1
					else:
						a_menos += 1
		texto += "  +%d -%d" % [a_mais, a_menos]
	print("MEDIDA %-13s%s" % [traje[0], texto])


func _e_magenta(cor: Color) -> bool:
	return cor.r > 0.8 and cor.b > 0.8 and cor.g < 0.25


## Só a pele do corpo: o rosto fica como está.
func _marcar(modelo: Node3D) -> void:
	for no: Node in modelo.find_children("*", "MeshInstance3D", true, false):
		var malha := no as MeshInstance3D
		for i: int in malha.mesh.get_surface_count():
			var material := malha.mesh.surface_get_material(i)
			if material != null and material.resource_name.contains("Body_00_SKIN"):
				malha.set_surface_override_material(i, _magenta)


func _fotografar(modelo: Node3D, perfil: PerfilDeBase) -> Array[Image]:
	var fotos: Array[Image] = []
	# Sem molas: a saia balançando muda a foto e esconde a diferença que interessa.
	var molas := modelo.get_node_or_null(^"secondary")
	if molas != null:
		molas.free()
	_janela.add_child(modelo)
	var esqueleto := modelo.find_child(perfil.nome_esqueleto, true, false) as Skeleton3D
	for pose: Dictionary in POSES:
		_posar(esqueleto, pose)
		for giro: float in GIROS:
			var direcao := Vector3(0, 0.06, 1).normalized().rotated(Vector3.UP, deg_to_rad(giro))
			# Parado os braços ficam abertos; a câmera recua o bastante para caberem.
			_camera.position = Vector3(0, 0.87, 0) + direcao * (5.4 if pose.is_empty() and giro != 90.0 else 3.7)
			_camera.basis = Basis.looking_at(-direcao)
			for i: int in 3:
				await RenderingServer.frame_post_draw
			var foto := _janela.get_texture().get_image()
			foto.convert(Image.FORMAT_RGB8)
			fotos.append(foto)
	modelo.queue_free()
	return fotos


func _posar(esqueleto: Skeleton3D, pose: Dictionary) -> void:
	esqueleto.reset_bone_poses()
	for osso: String in pose:
		var i := esqueleto.find_bone(osso)
		if i < 0:
			print("AVISO osso não encontrado: ", osso)
			continue
		var graus: Vector3 = pose[osso] * PI / 180.0
		var giro := Quaternion.from_euler(graus)
		# O giro é dado no espaço do personagem; passa para o espaço do osso pai em repouso.
		var pai := esqueleto.get_bone_parent(i)
		var base := esqueleto.get_bone_global_rest(pai).basis.get_rotation_quaternion() if pai >= 0 else Quaternion()
		esqueleto.set_bone_pose_rotation(i, base.inverse() * giro * base * esqueleto.get_bone_rest(i).basis.get_rotation_quaternion())
