extends SceneTree
## Mede o custo de muitas cópias de um NPC assado, num projeto vazio que só tem o pacote do jogo (A22.4; receita completa em
## docs/FILA.md, "Prova no jogo (A22.4)"). Copie este arquivo para o projeto vazio e rode lá, com janela:
##   godot --path <projeto vazio> --script medir_copias.gd -- <res://.../npc.scn> [cópias] [pasta das fotos] [andar.res]
## Com andar.res (uma AnimationLibrary no humanoide do Godot), os NPCs andam com ela; sem, cada osso só balança um pouco.
## Escreve ms por quadro e FPS sem trava: parados, sem balanço, andando, e andando de longe (com e sem poupar).

const Npc := preload("res://addons/fabrica_personagens/execucao/npc.gd")
const OSSOS: Array[String] = ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head", "LeftShoulder", "LeftUpperArm", "LeftLowerArm",
	"LeftHand", "RightShoulder", "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
	"RightUpperLeg", "RightLowerLeg", "RightFoot"]

var _camera := Camera3D.new()
var _copias := 60
var _fotos := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		print("Falta a cena: -- res://npcs/.../nome.scn [cópias] [pasta das fotos]")
		quit(2)
		return
	_copias = int(args[1]) if args.size() > 1 else 60
	_fotos = args[2] if args.size() > 2 else ""
	await process_frame
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var mundo := Node3D.new()
	root.add_child(mundo)
	mundo.add_child(_camera)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-45.0, 30.0, 0.0)
	sol.shadow_enabled = true
	mundo.add_child(sol)
	var chao := MeshInstance3D.new()
	chao.mesh = PlaneMesh.new()
	(chao.mesh as PlaneMesh).size = Vector2(200.0, 200.0)
	mundo.add_child(chao)
	_camera.look_at_from_position(Vector3(0.0, 1.5, 6.0), Vector3(0.0, 1.0, 0.0))
	var vazio := await _medir("cena vazia", -1.0)
	var pacote := load(args[0]) as PackedScene
	var todos: Array[Node] = []
	var inicio := Time.get_ticks_usec()
	for i: int in _copias:
		todos.append(Npc.por(mundo, pacote, Transform3D(Basis(), Vector3((i % 10) - 4.5, 0.0, -float(i / 10)))))
	print("pôr na cena: %.1f ms cada" % ((Time.get_ticks_usec() - inicio) / 1000.0 / _copias))
	await _medir("perto, parados", vazio)
	_molas(todos, false)
	await _medir("perto, parados, sem balanço", vazio)
	_molas(todos, true)
	var andar := _andar(todos[0].esqueleto()) if args.size() < 4 else _pronta(load(args[3]) as AnimationLibrary)
	for n: Node in todos:
		var p := AnimationPlayer.new()
		p.add_animation_library(&"", andar)
		n.add_child(p)
		p.play(andar.get_animation_list()[0])
		n.usar_animador(p)
	await _medir("perto, andando", vazio)
	for longe: float in [20.0, 35.0]:
		_camera.look_at_from_position(Vector3(0.0, 1.5, longe), Vector3(0.0, 1.0, 0.0))
		await _medir("a %d m, andando" % longe, vazio)
		for n: Node in todos:
			n.poupar_de_longe = false
		await _medir("a %d m, andando, sem poupar" % longe, vazio)
		for n: Node in todos:
			n.poupar_de_longe = true
	print("vídeo: %.0f MB" % (Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0))
	quit()


## Balançar um pouco cada osso já custa o mesmo que andar de verdade.
static func _andar(esqueleto: Skeleton3D) -> AnimationLibrary:
	var a := Animation.new()
	a.length = 1.0
	a.loop_mode = Animation.LOOP_LINEAR
	for osso: String in OSSOS:
		var trilha := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(trilha, NodePath("Modelo/GeneralSkeleton:" + osso))
		var parado := esqueleto.get_bone_pose_rotation(esqueleto.find_bone(osso))
		for k: int in 5:
			a.rotation_track_insert_key(trilha, k * 0.25, parado * Quaternion(Vector3.RIGHT, 0.15 * sin(k * PI / 2.0)))
	var saida := AnimationLibrary.new()
	saida.add_animation(&"andar", a)
	return saida


## Uma animação pronta: as trilhas passam a apontar para o esqueleto, a partir do NPC.
static func _pronta(biblioteca: AnimationLibrary) -> AnimationLibrary:
	var nome := biblioteca.get_animation_list()[0]
	var a := biblioteca.get_animation(nome).duplicate(true) as Animation
	a.loop_mode = Animation.LOOP_LINEAR
	for t: int in a.get_track_count():
		a.track_set_path(t, NodePath("Modelo/GeneralSkeleton:" + str(a.track_get_path(t).get_concatenated_subnames())))
	var saida := AnimationLibrary.new()
	saida.add_animation(nome, a)
	return saida


static func _molas(todos: Array[Node], ligadas: bool) -> void:
	for n: Node in todos:
		for molas: SpringBoneSimulator3D in n.find_children("*", "SpringBoneSimulator3D", true, false):
			molas.active = ligadas


func _medir(nome: String, vazio: float) -> float:
	for i: int in 40:
		await process_frame
	var inicio := Time.get_ticks_usec()
	for i: int in 300:
		await process_frame
	var ms := (Time.get_ticks_usec() - inicio) / 300000.0
	print("%-36s %.3f ms por quadro (%.0f FPS)%s" % [nome, ms, 1000.0 / ms, "" if vazio < 0.0 else "; %.3f ms por NPC" % ((ms - vazio) / _copias)])
	if not _fotos.is_empty():
		root.get_texture().get_image().save_png(_fotos.path_join(nome.replace(" ", "_").replace(",", "") + ".png"))
	return ms
