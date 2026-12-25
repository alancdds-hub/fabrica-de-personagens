@tool
extends "previa_3d.gd"
## Prévia fora da tela e de tamanho fixo, para as fotos: mesma luz e fundo da prévia, com os braços
## abaixados (o repouso do VRM é em T). Precisa de tela: em --headless não há imagem.

const PerfilDeBase := preload("../nucleo/perfil_de_base.gd")

## Uma foto de corpo inteiro na folha de contato.
const CELULA := Vector2i(360, 640)
const COLUNAS := 5
const RETRATO := Vector2i(960, 1200)
## Uma foto de corpo inteiro na lista do lote.
const MINIATURA := Vector2i(180, 320)
## Altura mínima no quadro: assim a folha mantém a escala e o cabelo alto não sai cortado.
const ALTURA_MINIMA := 1.8
## Giro em graus em torno do eixo para a frente do personagem.
const BRACOS := {"LeftUpperArm": -68.0, "RightUpperArm": 68.0}

var _legenda: Label


func _init() -> void:
	super()
	stretch = false
	visible = false
	_legenda = Label.new()
	_legenda.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_legenda.add_theme_font_size_override(&"font_size", 20)
	_legenda.add_theme_color_override(&"font_color", Color.WHITE)
	_legenda.add_theme_color_override(&"font_outline_color", Color.BLACK)
	_legenda.add_theme_constant_override(&"outline_size", 4)
	_janela.add_child(_legenda)


## Corpo inteiro com a legenda embaixo. O personagem passa a ser do estúdio.
func foto_corpo(personagem: Node3D, perfil: PerfilDeBase, legenda: String) -> Image:
	return await _foto_de_corpo(personagem, perfil, CELULA, legenda)


## Corpo inteiro pequeno, sem legenda, para a lista do lote.
func foto_miniatura(personagem: Node3D, perfil: PerfilDeBase) -> Image:
	return await _foto_de_corpo(personagem, perfil, MINIATURA, "")


func _foto_de_corpo(personagem: Node3D, perfil: PerfilDeBase, tamanho: Vector2i, legenda: String) -> Image:
	_preparar(personagem, perfil, tamanho, 35.0, legenda)
	var topo := ALTURA_MINIMA
	var salto := float(personagem.get_meta(&"salto_mm", 0.0)) / 1000.0
	for no: Node in personagem.find_children("*", "MeshInstance3D", true, false):
		topo = maxf(topo, (no.get_aabb().end.y + salto) * personagem.scale.y)
	# Mira um pouco abaixo do meio: sobra lugar para a legenda embaixo dos pés.
	_alvo = Vector3(0.0, topo * 0.48, 0.0)
	_distancia = topo * 0.57 / tan(deg_to_rad(_camera.fov * 0.5))
	_inclinacao = -0.04
	_mover_camera()
	return await _foto_rgb()


## Busto do personagem, um pouco de lado.
func foto_retrato(personagem: Node3D, perfil: PerfilDeBase) -> Image:
	_preparar(personagem, perfil, RETRATO, 25.0, "")
	var cabeca: Variant = _ponto_do_osso(perfil.nome_esqueleto, perfil.osso_cabeca)
	_alvo = cabeca if cabeca != null else Vector3(0.0, 1.45, 0.0)
	_distancia = 0.31 / tan(deg_to_rad(_camera.fov * 0.5))
	_inclinacao = 0.0
	_mover_camera()
	return await _foto_rgb()


## Solta o personagem e para de desenhar.
func limpar() -> void:
	mostrar(null)
	_janela.render_target_update_mode = SubViewport.UPDATE_DISABLED


## Folha de contato: as fotos em linhas de COLUNAS.
static func juntar(fotos: Array[Image]) -> Image:
	var linhas := ceili(float(fotos.size()) / COLUNAS)
	var folha := Image.create_empty(CELULA.x * COLUNAS, CELULA.y * linhas, false, Image.FORMAT_RGB8)
	for i: int in fotos.size():
		folha.blit_rect(fotos[i], Rect2i(Vector2i.ZERO, CELULA),
			Vector2i(i % COLUNAS * CELULA.x, i / COLUNAS * CELULA.y))
	return folha


func _preparar(personagem: Node3D, perfil: PerfilDeBase, tamanho: Vector2i, fov: float,
		legenda: String) -> void:
	_janela.size = tamanho
	_camera.fov = fov
	_giro = 0.25
	_legenda.text = legenda
	_legenda.position = Vector2(0.0, tamanho.y - 34.0)
	_legenda.size = Vector2(tamanho.x, 28.0)
	mostrar(personagem)
	_baixar_bracos(perfil.nome_esqueleto)


func _baixar_bracos(nome_esqueleto: String) -> void:
	var esqueleto := _personagem.find_child(nome_esqueleto, true, false) as Skeleton3D
	if esqueleto == null:
		return
	for osso: String in BRACOS:
		var i := esqueleto.find_bone(osso)
		if i < 0:
			continue
		var pai := esqueleto.get_bone_parent(i)
		var base := esqueleto.get_bone_global_rest(pai).basis.get_rotation_quaternion() if pai >= 0 else Quaternion()
		var giro := Quaternion(Vector3.BACK, deg_to_rad(BRACOS[osso]))
		esqueleto.set_bone_pose_rotation(i,
			base.inverse() * giro * base * esqueleto.get_bone_rest(i).basis.get_rotation_quaternion())


func _foto_rgb() -> Image:
	var foto: Image = await fotografar()
	if foto != null:
		foto.convert(Image.FORMAT_RGB8)
	return foto
