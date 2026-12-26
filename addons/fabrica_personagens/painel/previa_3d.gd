@tool
extends SubViewportContainer
## Prévia do personagem num mundo próprio. Botão esquerdo ou direito gira, o do meio (ou Shift)
## arrasta e a roda aproxima. Só desenha quando algo muda; com as molas ligadas, desenha sempre.

## A pessoa girou, arrastou ou aproximou a câmera com o mouse.
signal camera_mexida

const DISTANCIA_MINIMA := 0.35
const DISTANCIA_MAXIMA := 6.0

var _janela: SubViewport
var _camera: Camera3D
## O disco sob os pés.
var _chao: MeshInstance3D
var _personagem: Node3D
var _molas_ligadas := false
var _animando := false
var _giro := 0.35
var _inclinacao := -0.08
var _distancia := 2.9
var _alvo := Vector3(0.0, 0.85, 0.0)


func _init() -> void:
	stretch = true
	focus_mode = Control.FOCUS_CLICK
	_janela = SubViewport.new()
	_janela.own_world_3d = true
	_janela.msaa_3d = Viewport.MSAA_4X
	_janela.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_janela)

	var ambiente := Environment.new()
	ambiente.background_mode = Environment.BG_COLOR
	ambiente.background_color = Color(0.23, 0.25, 0.29)
	ambiente.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambiente.ambient_light_color = Color.WHITE
	ambiente.ambient_light_energy = 0.35
	var mundo := WorldEnvironment.new()
	mundo.environment = ambiente
	_janela.add_child(mundo)

	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-12.0, 15.0, 0.0)
	sol.light_energy = 0.9
	_janela.add_child(sol)

	_chao = MeshInstance3D.new()
	var disco := CylinderMesh.new()
	disco.top_radius = 0.6
	disco.bottom_radius = 0.6
	disco.height = 0.02
	_chao.mesh = disco
	_chao.position.y = -0.01
	var cor_chao := StandardMaterial3D.new()
	cor_chao.albedo_color = Color(0.36, 0.39, 0.45)
	_chao.material_override = cor_chao
	_janela.add_child(_chao)

	_camera = Camera3D.new()
	_camera.fov = 35.0
	_camera.near = 0.02
	_janela.add_child(_camera)
	_mover_camera()


func _ready() -> void:
	resized.connect(_redesenhar)
	visibility_changed.connect(_redesenhar)


## Fica com o personagem recebido e apaga o anterior.
func mostrar(personagem: Node3D) -> void:
	if personagem != null and personagem == _personagem:
		_redesenhar()
		return
	if _personagem != null:
		_personagem.queue_free()
	_personagem = personagem
	if _personagem != null:
		_aplicar_molas()
		_janela.add_child(_personagem)
	_redesenhar()


func personagem() -> Node3D:
	return _personagem


## Redesenha depois de uma mudança feita no personagem que está na tela.
func atualizar() -> void:
	_redesenhar()
	# A pele só acompanha os ossos no quadro seguinte ao em que o personagem entrou na árvore: sem este segundo desenho, ele
	# ficava na tela de braços abertos até a mudança seguinte.
	if is_inside_tree() and not get_tree().process_frame.is_connected(_redesenhar):
		get_tree().process_frame.connect(_redesenhar, CONNECT_ONE_SHOT)


## Desenha sempre (para o piscar e o olhar da aba Expressão se verem) ou só quando algo muda.
func animar(ligado: bool) -> void:
	_animando = ligado
	_redesenhar()


func ligar_molas(ligadas: bool) -> void:
	_molas_ligadas = ligadas
	if _personagem != null:
		_aplicar_molas()
	_redesenhar()


## Mostra o corpo inteiro, da cabeça aos pés.
func enquadrar() -> void:
	if _personagem == null:
		return
	var topo := 0.0
	for no: Node in _personagem.find_children("*", "MeshInstance3D", true, false):
		# Cabelo de adulto na cabeça da criança: a malha é a de adulto, e a caixa certa vem do montador.
		topo = maxf(topo, (no.get_meta(&"caixa", no.get_aabb()) as AABB).end.y)
	# A altura da receita escala o personagem inteiro.
	topo *= _personagem.scale.y
	_alvo = Vector3(0.0, topo * 0.5, 0.0)
	_distancia = clampf(topo * 0.58 / tan(deg_to_rad(_camera.fov * 0.5)), DISTANCIA_MINIMA, DISTANCIA_MAXIMA)
	_inclinacao = -0.08
	_mover_camera()


## Aproxima no rosto. Sem o osso da cabeça, não faz nada.
func enquadrar_rosto(nome_esqueleto: String, osso_cabeca: String) -> void:
	var ponto: Variant = _ponto_do_osso(nome_esqueleto, osso_cabeca)
	if ponto == null:
		return
	# O osso fica na base do crânio; o meio do rosto está um pouco acima.
	_alvo = ponto + Vector3(0.0, 0.07, 0.0)
	# Numa prévia estreita (comparação), afasta para o rosto não sair cortado dos lados.
	_distancia = 0.65 * maxf(1.0, 0.75 * size.y / maxf(size.x, 1.0))
	_inclinacao = 0.0
	_mover_camera()


## Onde o osso está no personagem em repouso (o salto já está no esqueleto), ou null se não houver.
func _ponto_do_osso(nome_esqueleto: String, nome_osso: String) -> Variant:
	if _personagem == null:
		return null
	var esqueleto := _personagem.find_child(nome_esqueleto, true, false) as Skeleton3D
	if esqueleto == null or esqueleto.find_bone(nome_osso) < 0:
		return null
	var ponto := esqueleto.transform * esqueleto.get_bone_global_rest(esqueleto.find_bone(nome_osso)).origin
	var pai := esqueleto.get_parent() as Node3D
	while pai != null and pai != _personagem:
		ponto = pai.transform * ponto
		pai = pai.get_parent() as Node3D
	# A escala da altura (e só ela) está na raiz do personagem.
	return _personagem.transform * ponto


## Olha do mesmo ponto que a outra prévia.
func seguir(outra: SubViewportContainer) -> void:
	_giro = outra._giro
	_inclinacao = outra._inclinacao
	_distancia = outra._distancia
	_alvo = outra._alvo
	_mover_camera()


## Onde a câmera está agora, no mundo da prévia (para o olhar "para a câmera").
func posicao_da_camera() -> Vector3:
	return _camera.position


## Quão longe a câmera está do que olha, em metros.
func distancia() -> float:
	return _distancia


## Imagem do quadro atual (precisa de tela; em --headless vem vazia).
func fotografar() -> Image:
	_janela.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	# O esqueleto só se atualiza no quadro seguinte. E não dá para esperar o desenho: com o editor
	# parado (baixo consumo) ele pode não vir, por isso é pedido à força.
	for i: int in 2:
		await get_tree().process_frame
	RenderingServer.force_draw()
	var imagem := _janela.get_texture().get_image()
	_redesenhar()
	return imagem


func _aplicar_molas() -> void:
	# Propriedade do godot-vrm; bases sem molas não têm.
	if &"update_in_editor" in _personagem:
		_personagem.set(&"update_in_editor", _molas_ligadas)
	# As nossas (base própria): paradas, elas também não atrasam a pose, que a prévia desenha uma vez só.
	for molas: SpringBoneSimulator3D in _personagem.find_children("*", "SpringBoneSimulator3D", true, false):
		molas.active = _molas_ligadas


func _redesenhar() -> void:
	_janela.render_target_update_mode = (
		SubViewport.UPDATE_WHEN_VISIBLE if _molas_ligadas or _animando else SubViewport.UPDATE_ONCE)


func _mover_camera() -> void:
	var direcao := Vector3(0.0, 0.0, 1.0).rotated(Vector3.RIGHT, _inclinacao).rotated(Vector3.UP, _giro)
	_camera.position = _alvo + direcao * _distancia
	_camera.basis = Basis.looking_at(-direcao)
	_redesenhar()


func _gui_input(evento: InputEvent) -> void:
	var botao := evento as InputEventMouseButton
	if botao != null and botao.pressed:
		var fator := 0.0
		if botao.button_index == MOUSE_BUTTON_WHEEL_UP:
			fator = 0.9
		elif botao.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			fator = 1.1
		if fator > 0.0:
			_distancia = clampf(_distancia * fator, DISTANCIA_MINIMA, DISTANCIA_MAXIMA)
			_mover_camera()
			accept_event()
			camera_mexida.emit()
		return
	var arrasto := evento as InputEventMouseMotion
	if arrasto == null:
		return
	var mover := arrasto.button_mask & MOUSE_BUTTON_MASK_MIDDLE or (
		arrasto.shift_pressed and arrasto.button_mask & MOUSE_BUTTON_MASK_LEFT)
	if mover:
		var passo := _distancia * 0.0012
		_alvo += _camera.basis.x * -arrasto.relative.x * passo + _camera.basis.y * arrasto.relative.y * passo
	elif arrasto.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT):
		_giro -= arrasto.relative.x * 0.01
		_inclinacao = clampf(_inclinacao - arrasto.relative.y * 0.01, -1.4, 1.4)
	else:
		return
	_mover_camera()
	accept_event()
	camera_mexida.emit()
