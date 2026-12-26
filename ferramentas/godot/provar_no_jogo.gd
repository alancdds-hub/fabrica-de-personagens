extends SceneTree
## Prova de um NPC assado (A22.4; receita completa em docs/FILA.md, "Prova no jogo (A22.4)"). Três modos, todos com janela:
##   aba      no projeto da Fábrica: foto do NPC montado como na aba
##            godot --path . --script ferramentas/godot/provar_no_jogo.gd -- aba <res://.../nome.npc.json> <pasta>
##   jogo     num projeto vazio que só tem o pacote do jogo (copie este arquivo para lá): a mesma foto, andar, expressão,
##            piscar, olhar, marca, trocar item e estado salvo e lido
##            godot --path <projeto vazio> --script provar_no_jogo.gd -- jogo <res://.../nome.scn> <pasta> [andar.res]
##            (andar.res: uma AnimationLibrary no humanoide do Godot, como a de um .fbx importado com BoneMap; sem ela, o
##            passo é feito aqui mesmo)
##   comparar conta os pontos diferentes entre as fotos dos dois: -- comparar <pasta>
##            (passa com menos de 100 pontos e diferença de até 2 níveis de 255)
## Código de saída: 0 = tudo passou.

const Npc := preload("res://addons/fabrica_personagens/execucao/npc.gd")
const RostoVivo := preload("res://addons/fabrica_personagens/execucao/rosto_vivo.gd")
const VISTAS := {"corpo": [Vector3(0.7, 1.1, 3.0), Vector3(0.0, 0.85, 0.0)], "busto": [Vector3(0.25, 1.5, 0.9), Vector3(0.0, 1.42, 0.0)]}

var _janela := SubViewport.new()
var _camera := Camera3D.new()
var _pasta := ""
var _falhas := 0
var _andar_pronto := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		print("Falta o modo: -- aba|jogo <arquivo> <pasta>  ou  -- comparar <pasta>")
		quit(2)
		return
	_pasta = args[1 if args[0] == "comparar" else mini(2, args.size() - 1)]
	_andar_pronto = args[3] if args.size() > 3 else ""
	DirAccess.make_dir_recursive_absolute(_pasta)
	await process_frame
	match args[0]:
		"aba":
			await _aba(args[1])
		"jogo":
			await _jogo(args[1])
		"comparar":
			_comparar()
	quit(mini(_falhas, 1))


func _ok(condicao: bool, texto: String) -> void:
	print("%s %s" % ["passou " if condicao else "FALHOU ", texto])
	if not condicao:
		_falhas += 1


func _quadros(quantos: int) -> void:
	for i: int in quantos:
		await process_frame


## O mesmo estúdio nos dois projetos: nada dele depende das configurações de cada um.
func _montar_estudio() -> void:
	_janela.size = Vector2i(600, 900)
	_janela.own_world_3d = true
	_janela.msaa_3d = Viewport.MSAA_4X
	_janela.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_janela)
	var ambiente := WorldEnvironment.new()
	ambiente.environment = Environment.new()
	ambiente.environment.background_mode = Environment.BG_COLOR
	ambiente.environment.background_color = Color(0.35, 0.37, 0.4)
	ambiente.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambiente.environment.ambient_light_color = Color(0.6, 0.6, 0.6)
	_janela.add_child(ambiente)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-35.0, 25.0, 0.0)
	sol.shadow_enabled = true
	_janela.add_child(sol)
	_camera.fov = 35.0
	_janela.add_child(_camera)
	_camera.current = true


func _olhar(de: Vector3, para: Vector3) -> void:
	_camera.look_at_from_position(de, para)


func _foto(nome: String) -> Image:
	await _quadros(8)
	await RenderingServer.frame_post_draw
	var imagem := _janela.get_texture().get_image()
	imagem.save_png(_pasta.path_join(nome + ".png"))
	return imagem


func _fotos(prefixo: String) -> void:
	for vista: String in VISTAS:
		_olhar(VISTAS[vista][0], VISTAS[vista][1])
		await _foto("%s_%s" % [prefixo, vista])


## Parado para a foto: sem balanço do cabelo nem piscar.
static func _congelar(no: Node) -> void:
	for molas: SpringBoneSimulator3D in no.find_children("*", "SpringBoneSimulator3D", true, false):
		molas.active = false
	no.process_mode = Node.PROCESS_MODE_DISABLED


func _aba(arquivo: String) -> void:
	_montar_estudio()
	var receita_npc: GDScript = load("res://addons/fabrica_personagens/nucleo/receita_npc.gd")
	var receita: Variant = receita_npc.de_dicionario(JSON.parse_string(FileAccess.get_file_as_string(arquivo)))
	var base: Variant = load("res://addons/fabrica_personagens/bases/%s.tres" % receita.base)
	var configuracao: GDScript = load("res://addons/fabrica_personagens/nucleo/configuracao.gd")
	var catalogo: Variant = load("res://addons/fabrica_personagens/nucleo/catalogo_pecas.gd").new(base, configuracao.pasta_personagens())
	var montador: Variant = load("res://addons/fabrica_personagens/nucleo/montador.gd").new(catalogo)
	var personagem: Node3D = montador.montar(receita)
	_janela.add_child(personagem)
	load("res://addons/fabrica_personagens/painel/estudio_fotos.gd").compor(personagem, base, receita, montador.itens)
	_congelar(personagem)
	await _fotos("aba")


func _jogo(cena: String) -> void:
	_montar_estudio()
	var npc := Npc.por(_janela, cena) as Npc
	_ok(npc != null, "o NPC assado abre no projeto vazio")
	if npc == null:
		return
	_congelar(npc)
	await _fotos("jogo")
	npc.process_mode = Node.PROCESS_MODE_INHERIT
	for molas: SpringBoneSimulator3D in npc.find_children("*", "SpringBoneSimulator3D", true, false):
		molas.active = true
	print("ficha: %s, %s" % [npc.ficha()["nome"], npc.ficha()["profissao"]])
	await _andar(npc)
	await _rosto(npc)
	await _marca(npc)
	await _item_e_estado(npc, cena)


## Um passo de um segundo: pernas, joelhos e braços, em volta do eixo de lado do corpo.
func _passada(esqueleto: Skeleton3D) -> AnimationLibrary:
	var a := Animation.new()
	a.length = 1.0
	a.loop_mode = Animation.LOOP_LINEAR
	var ossos := {"LeftUpperLeg": [0.0, -0.45, 0.0], "RightUpperLeg": [PI, -0.45, 0.0], "LeftLowerLeg": [PI / 2.0, 0.4, 0.4],
		"RightLowerLeg": [PI * 1.5, 0.4, 0.4], "LeftUpperArm": [PI, -0.3, 0.0], "RightUpperArm": [0.0, -0.3, 0.0]}
	for osso: String in ossos:
		var i := esqueleto.find_bone(osso)
		var pai := esqueleto.get_bone_global_rest(esqueleto.get_bone_parent(i)).basis.get_rotation_quaternion()
		var parado := esqueleto.get_bone_pose_rotation(i)
		var trilha := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(trilha, NodePath("Modelo/GeneralSkeleton:" + osso))
		for k: int in 9:
			var fase: float = k / 8.0 * TAU + ossos[osso][0]
			var giro := Quaternion(Vector3.RIGHT, ossos[osso][1] * sin(fase) + ossos[osso][2])
			a.rotation_track_insert_key(trilha, k / 8.0, pai.inverse() * giro * pai * parado)
	var saida := AnimationLibrary.new()
	saida.add_animation(&"andar", a)
	return saida


func _andar(npc: Npc) -> void:
	var esqueleto := npc.esqueleto()
	var coxa := esqueleto.find_bone("LeftUpperLeg")
	var pose_parada := {}
	var quadril := esqueleto.find_bone("Hips")
	var quadril_parado := esqueleto.get_bone_pose_position(quadril)
	for i: int in esqueleto.get_bone_count():
		pose_parada[i] = esqueleto.get_bone_pose_rotation(i)
	var player := AnimationPlayer.new()
	var nome := &"andar"
	if _andar_pronto.is_empty():
		player.add_animation_library(&"", _passada(esqueleto))
	else:
		var pronta := _no_npc(load(_andar_pronto) as AnimationLibrary)
		player.add_animation_library(&"", pronta)
		nome = pronta.get_animation_list()[0]
	var chao := _pe_mais_baixo(esqueleto)
	npc.add_child(player)
	player.play(nome)
	npc.usar_animador(player)
	var pes := PackedFloat32Array()
	var antes := npc.position
	var giros: Array[Quaternion] = []
	var fotos := 0
	var inicio := Time.get_ticks_msec()
	var ultimo := inicio
	var duracao := 2500
	while Time.get_ticks_msec() - inicio < duracao:
		await process_frame
		var agora := Time.get_ticks_msec()
		npc.position.z += 0.9 * (agora - ultimo) / 1000.0
		ultimo = agora
		giros.append(esqueleto.get_bone_pose_rotation(coxa))
		if agora - inicio > 200:
			pes.append(_pe_mais_baixo(esqueleto) - chao)
		if agora - inicio > fotos * 600 + 200 and fotos < 4:
			_olhar(npc.position + Vector3(3.2, 1.1, 1.2), npc.position + Vector3(0.0, 0.85, 0.0))
			await _quadros(1)
			await RenderingServer.frame_post_draw
			_janela.get_texture().get_image().save_png(_pasta.path_join("andando_%d.png" % fotos))
			fotos += 1
	var mexeu := 0.0
	for giro: Quaternion in giros:
		mexeu = maxf(mexeu, giro.angle_to(giros[0]))
	_ok(npc.position.z - antes.z > 1.5 and mexeu > 0.3, "anda: avançou %.2f m, a coxa girou %.0f graus" % [npc.position.z - antes.z, rad_to_deg(mexeu)])
	if not _andar_pronto.is_empty():
		var baixo := 100.0
		var alto := -100.0
		for y: float in pes:
			baixo = minf(baixo, y)
			alto = maxf(alto, y)
		_ok(baixo > -0.06 and alto < 0.08, "animação pronta: o pé de apoio fica no chão (de %.0f a %.0f cm; motion_scale %.2f)" % [baixo * 100.0, alto * 100.0, esqueleto.motion_scale])
	player.stop()
	npc.usar_animador(null)
	player.free()
	npc.position = antes
	for i: int in pose_parada:
		esqueleto.set_bone_pose_rotation(i, pose_parada[i])
	esqueleto.set_bone_pose_position(quadril, quadril_parado)


## As trilhas do arquivo apontam para "%GeneralSkeleton:osso"; aqui o caminho é a partir do NPC.
static func _no_npc(pronta: AnimationLibrary) -> AnimationLibrary:
	var saida := AnimationLibrary.new()
	for nome: StringName in pronta.get_animation_list():
		var a := pronta.get_animation(nome).duplicate(true) as Animation
		a.loop_mode = Animation.LOOP_LINEAR
		for t: int in a.get_track_count():
			var caminho := a.track_get_path(t)
			a.track_set_path(t, NodePath("Modelo/GeneralSkeleton:" + str(caminho.get_concatenated_subnames())))
			# Só o passo no lugar: quem anda com o NPC é o jogo.
			if a.track_get_type(t) == Animation.TYPE_POSITION_3D and str(caminho).ends_with(":Hips"):
				var primeiro: Vector3 = a.track_get_key_value(t, 0)
				for k: int in a.track_get_key_count(t):
					var v: Vector3 = a.track_get_key_value(t, k)
					a.track_set_key_value(t, k, Vector3(primeiro.x, v.y, primeiro.z))
		saida.add_animation(nome, a)
	return saida


## Altura do mais baixo dos ossos dos pés (tornozelo e ponta), no mundo.
static func _pe_mais_baixo(esqueleto: Skeleton3D) -> float:
	var menor := 100.0
	for osso: String in ["LeftFoot", "RightFoot", "LeftToes", "RightToes"]:
		var i := esqueleto.find_bone(osso)
		if i >= 0:
			menor = minf(menor, (esqueleto.global_transform * esqueleto.get_bone_global_pose(i).origin).y)
	return menor


func _pesos(malha: MeshInstance3D) -> PackedFloat32Array:
	var saida := PackedFloat32Array()
	for i: int in malha.mesh.get_blend_shape_count():
		saida.append(malha.get_blend_shape_value(i))
	return saida


func _rosto(npc: Npc) -> void:
	_olhar(VISTAS["busto"][0], VISTAS["busto"][1])
	var malha: MeshInstance3D = RostoVivo.achar_rosto(npc, npc.dados["rosto"]["regras"])
	_ok(malha != null and npc.expressoes().size() == 8, "rosto com as 8 expressões: %s" % ", ".join(npc.expressoes()))
	if malha == null:
		return
	npc.expressao("neutro", 1.0, 0.0)
	await _quadros(2)
	var neutro := _pesos(malha)
	var foto_neutra := await _foto("rosto_neutro")
	npc.expressao("bravo", 1.0, 0.0)
	await _quadros(2)
	_ok(_pesos(malha) != neutro and _diferentes(foto_neutra, await _foto("rosto_bravo")) > 100, "expressão: neutro -> bravo muda o rosto")
	npc.expressao("neutro", 1.0, 0.0)

	# Piscar: espera os olhos abertos, manda piscar e vê o peso subir e voltar.
	var formas: Array = npc.dados["rosto"]["regras"]["piscar"]
	var fechado := func() -> float:
		return malha.get_blend_shape_value(malha.find_blend_shape_by_name(str(formas[0])))
	await _quadros(30)
	var inicio := Time.get_ticks_msec()
	while fechado.call() > 0.0 and Time.get_ticks_msec() - inicio < 2000:
		await process_frame
	var parado: float = fechado.call()
	npc.piscar()
	var maior := 0.0
	inicio = Time.get_ticks_msec()
	while Time.get_ticks_msec() - inicio < 500:
		await process_frame
		maior = maxf(maior, fechado.call())
	_ok(parado < 0.01 and maior > 0.5, "piscar: o olho vai de %.2f a %.2f" % [parado, maior])

	var esqueleto := npc.esqueleto()
	var olho := esqueleto.find_bone("LeftEye")
	await _quadros(30)
	var antes := esqueleto.get_bone_pose_rotation(olho)
	npc.olhar_para(npc.global_position + Vector3(2.0, 1.4, 1.5))
	inicio = Time.get_ticks_msec()
	while Time.get_ticks_msec() - inicio < 800:
		await process_frame
	var giro := esqueleto.get_bone_pose_rotation(olho).angle_to(antes)
	_ok(giro > 0.05, "olhar: o olho gira %.0f graus para o ponto" % rad_to_deg(giro))
	await _foto("rosto_olhando")
	npc.parar_de_olhar()
	await _quadros(30)


func _marca(npc: Npc) -> void:
	_olhar(VISTAS["corpo"][0], VISTAS["corpo"][1])
	var molas := npc.find_children("*", "SpringBoneSimulator3D", true, false)
	for m: SpringBoneSimulator3D in molas:
		m.active = false
	var limpo := await _foto("marca_antes")
	var problema := npc.marcar("sujeira", 1.0)
	var marcas := npc.get_node_or_null(^"Modelo/MarcasVivas")
	for i: int in 600:
		if marcas == null or marcas.pronto():
			break
		await process_frame
	var pontos := _diferentes(limpo, await _foto("marca_sujeira"))
	_ok(problema.is_empty() and npc.marcas().has("sujeira") and pontos > 200, "marca: sujeira aparece (%d pontos mudaram) %s" % [pontos, problema])


func _item_e_estado(npc: Npc, cena: String) -> void:
	var sem := await _foto("item_antes")
	var problema := npc.por_item("mao_direita", "espada")
	var com := _diferentes(sem, await _foto("item_espada"))
	_ok(problema.is_empty() and npc.itens().get("mao_direita") == "espada" and com > 200, "item: espada na mão (%d pontos) %s" % [com, problema])
	problema = npc.por_item("mao_direita", "lanterna")
	var trocado := await _foto("item_lanterna")
	_ok(problema.is_empty() and npc.itens().get("mao_direita") == "lanterna" and _diferentes(sem, trocado) > 100, "item: troca por lanterna %s" % problema)

	npc.mudar_modulo("vida", "sonho", "voltar para casa")
	var guardado := npc.estado()
	var onde := "user://prova_a22_4"
	_ok(npc.salvar_estado(onde) == OK, "estado gravado")
	var outro := Npc.por(_janela, cena, Transform3D(Basis(), Vector3(5.0, 0.0, 0.0))) as Npc
	_ok(outro.itens().get("mao_direita", "") != "lanterna" and outro.marcas().is_empty(), "um novo nasce como saiu da fábrica")
	var lido := outro.carregar_estado(onde)
	await _quadros(30)
	var iguais := JSON.stringify(outro.estado(), "", true) == JSON.stringify(guardado, "", true)
	_ok(lido.is_empty() and iguais and outro.itens() == npc.itens() and outro.marcas().has("sujeira") and outro.modulos()["vida"]["campos"]["sonho"] == "voltar para casa",
		"estado salvo e lido: item, marca e módulo voltam %s %s" % [lido, "" if iguais else str(outro.estado())])
	DirAccess.remove_absolute(onde.path_join(npc.id() + ".estado.json"))
	DirAccess.remove_absolute(onde)
	npc.tirar_item("mao_direita")
	npc.tirar_marca("sujeira")
	_ok(npc.marcas().is_empty() and not npc.itens().has("mao_direita"), "tirar item e marca")


## Pontos em que as duas fotos diferem (-1: tamanhos diferentes).
static func _diferentes(a: Image, b: Image) -> int:
	if a == null or b == null or a.get_size() != b.get_size():
		return -1
	var x := a.duplicate() as Image
	var y := b.duplicate() as Image
	x.convert(Image.FORMAT_RGB8)
	y.convert(Image.FORMAT_RGB8)
	var p := x.get_data()
	var q := y.get_data()
	var total := 0
	for i: int in range(0, p.size(), 3):
		if p[i] != q[i] or p[i + 1] != q[i + 1] or p[i + 2] != q[i + 2]:
			total += 1
	return total


func _comparar() -> void:
	for vista: String in VISTAS:
		var a := Image.load_from_file(_pasta.path_join("aba_%s.png" % vista))
		var b := Image.load_from_file(_pasta.path_join("jogo_%s.png" % vista))
		var pontos := _diferentes(a, b)
		var medida := a.compute_image_metrics(b, false) if a != null and b != null and a.get_size() == b.get_size() else {}
		# Um ou dois níveis em poucos pontos é arredondamento, não se vê.
		var maior: float = medida.get("max", 255.0)
		_ok(pontos >= 0 and pontos < 100 and maior <= 2.0, "foto %s: jogo igual à aba a olho (%d pontos diferentes, o maior em %d de 255)" % [vista, pontos, maior])
