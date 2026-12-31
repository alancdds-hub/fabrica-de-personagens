@tool
extends "previa_3d.gd"
## Prévia fora da tela e de tamanho fixo, para as fotos: mesma luz e fundo da prévia, com a pose e a expressão do NPC
## (sem receita, a pose natural: o repouso do VRM é em T). Precisa de tela: em --headless não há imagem.
##
## O retrato padrão (`foto_retrato_padrao`) é o de ficha e de diálogo: fundo transparente e enquadramento sempre igual,
## medido pela cabeça de cada um (de criança a adulto alto, com ou sem chapéu).

const PerfilDeBase := preload("../nucleo/perfil_de_base.gd")
const ReceitaNpc := preload("../nucleo/receita_npc.gd")
const Poses := preload("../nucleo/poses.gd")
const Expressoes := preload("../nucleo/expressoes.gd")
const Itens := preload("../nucleo/itens.gd")
const MarcasVivas := preload("../execucao/marcas_vivas.gd")

## Uma foto de corpo inteiro na folha de contato.
const CELULA := Vector2i(360, 640)
const COLUNAS := 5
const RETRATO := Vector2i(960, 1200)
## Uma foto de corpo inteiro na lista do lote.
const MINIATURA := Vector2i(180, 320)
## Altura mínima no quadro: assim a folha mantém a escala e o cabelo alto não sai cortado.
const ALTURA_MINIMA := 1.8
## Retrato de ficha e de diálogo: tamanho, quantas cabeças de altura o quadro mostra e onde fica a linha dos olhos.
const RETRATO_PADRAO := Vector2i(512, 640)
const RETRATO_CABECAS := 2.6
## A linha dos olhos fica a esta fração da altura da cabeça acima do centro do quadro.
const RETRATO_OLHOS := 0.2
const RETRATO_GIRO := 0.2

var _legenda: Label
## O anel que mostra um lugar na foto de foto_de().
var _anel: Panel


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
	_anel = Panel.new()
	var risco := StyleBoxFlat.new()
	risco.draw_center = false
	risco.border_color = Color(1.0, 0.15, 0.75)
	risco.set_border_width_all(3)
	risco.set_corner_radius_all(1000)
	_anel.add_theme_stylebox_override(&"panel", risco)
	_anel.visible = false
	_janela.add_child(_anel)


## Corpo inteiro com a legenda embaixo. O personagem passa a ser do estúdio. Com a receita (e os itens do montador), vale
## a pose e a expressão dela e os braços seguram o que ela pede.
func foto_corpo(personagem: Node3D, perfil: PerfilDeBase, legenda: String, receita: ReceitaNpc = null, itens: Itens = null) -> Image:
	return await _foto_de_corpo(personagem, perfil, CELULA, legenda, receita, itens)


## Corpo inteiro pequeno, sem legenda, para a lista do lote.
func foto_miniatura(personagem: Node3D, perfil: PerfilDeBase, receita: ReceitaNpc = null, itens: Itens = null) -> Image:
	return await _foto_de_corpo(personagem, perfil, MINIATURA, "", receita, itens)


func _foto_de_corpo(personagem: Node3D, perfil: PerfilDeBase, tamanho: Vector2i, legenda: String, receita: ReceitaNpc,
		itens: Itens) -> Image:
	_preparar(personagem, perfil, tamanho, 35.0, legenda, receita, itens)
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
func foto_retrato(personagem: Node3D, perfil: PerfilDeBase, receita: ReceitaNpc = null, itens: Itens = null) -> Image:
	_preparar(personagem, perfil, RETRATO, 25.0, "", receita, itens)
	var cabeca: Variant = _ponto_do_osso(perfil.nome_esqueleto, perfil.osso_cabeca)
	_alvo = cabeca if cabeca != null else Vector3(0.0, 1.45, 0.0)
	_distancia = 0.31 / tan(deg_to_rad(_camera.fov * 0.5))
	_inclinacao = 0.0
	_mover_camera()
	return await _foto_rgb()


## Fica com o personagem para uma série de foto_de(). Quem chama põe a pose, antes de cada foto.
func receber(personagem: Node3D, perfil: PerfilDeBase, tamanho: Vector2i, receita: ReceitaNpc, itens: Itens) -> void:
	_preparar(personagem, perfil, tamanho, 25.0, "", receita, itens)


## Foto do personagem recebido, na pose em que ele está. `alvo`: o meio do quadro; `giro`: de que lado se olha (0 = de frente,
## PI = de costas); `meia_altura`: metade do que o quadro mostra, em metros; `anel`: onde fazer um anel, ou Vector3.INF.
func foto_de(alvo: Vector3, giro: float, inclinacao: float, meia_altura: float, legenda: String, anel := Vector3.INF) -> Image:
	_legenda.text = legenda
	_alvo = alvo
	_giro = giro
	_inclinacao = inclinacao
	_distancia = meia_altura / tan(deg_to_rad(_camera.fov * 0.5))
	_mover_camera()
	_anel.visible = anel.is_finite()
	if _anel.visible:
		_anel.size = Vector2.ONE * _janela.size.y * 0.16
		_anel.position = _camera.unproject_position(anel) - _anel.size * 0.5
	var foto := await _foto_rgb()
	_anel.visible = false
	return foto


## Retrato de ficha e de diálogo: fundo transparente (RGBA) e o mesmo enquadramento para todos. O quadro mostra 2,6
## alturas de cabeça, com a linha dos olhos um pouco acima do meio: criança e adulto alto saem com o rosto do mesmo
## tamanho, e chapéu cabe no espaço de cima. `expressao` ("" = a da receita) e `forca` (negativa = a da receita)
## deixam fazer várias expressões do mesmo NPC.
func foto_retrato_padrao(personagem: Node3D, perfil: PerfilDeBase, receita: ReceitaNpc = null, itens: Itens = null,
		expressao: String = "", forca: float = -1.0, tamanho: Vector2i = RETRATO_PADRAO, legenda: String = "") -> Image:
	_preparar(personagem, perfil, tamanho, 20.0, legenda, receita, itens, expressao, forca, true)
	_enquadrar_retrato(personagem, perfil, tamanho)
	var foto := await _foto_rgba()
	_fundo_transparente(false)
	return foto


## Onde a câmera fica e para onde olha, em função da cabeça do personagem (posado).
func _enquadrar_retrato(personagem: Node3D, perfil: PerfilDeBase, tamanho: Vector2i) -> void:
	var esqueleto := personagem.find_child(perfil.nome_esqueleto, true, false) as Skeleton3D
	var olhos := Vector3(0.0, 1.45, 0.0)
	var cabeca := 0.23
	if esqueleto != null:
		var pontos: Array[Vector3] = []
		for osso: String in ["LeftEye", "RightEye"]:
			if esqueleto.find_bone(osso) >= 0:
				pontos.append(_ponto_posado(personagem, esqueleto, osso))
		if pontos.size() == 2:
			olhos = (pontos[0] + pontos[1]) * 0.5
		else:
			olhos = _ponto_posado(personagem, esqueleto, perfil.osso_cabeca) + Vector3(0.0, 0.07, 0.0)
		var rosto := esqueleto.get_node_or_null(^"Face") as MeshInstance3D
		if perfil.altura_da_cabeca > 0.0:
			cabeca = perfil.altura_da_cabeca * personagem.scale.y
		elif rosto != null:
			cabeca = rosto.get_aabb().size.y * personagem.scale.y
	_alvo = olhos - Vector3(0.0, RETRATO_OLHOS * cabeca, 0.0)
	_distancia = (RETRATO_CABECAS * cabeca * 0.5) / tan(deg_to_rad(_camera.fov * 0.5))
	_inclinacao = 0.0
	_giro = RETRATO_GIRO
	_mover_camera()
	personagem.set_meta(&"cabeca", cabeca)


## Onde o osso está agora, com a pose, no mundo da prévia.
func _ponto_posado(personagem: Node3D, esqueleto: Skeleton3D, osso: String) -> Vector3:
	var ponto := esqueleto.transform * esqueleto.get_bone_global_pose(esqueleto.find_bone(osso)).origin
	var pai := esqueleto.get_parent() as Node3D
	while pai != null and pai != personagem:
		ponto = pai.transform * ponto
		pai = pai.get_parent() as Node3D
	return personagem.transform * ponto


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
		legenda: String, receita: ReceitaNpc = null, itens: Itens = null, expressao: String = "", forca: float = -1.0,
		transparente: bool = false) -> void:
	_fundo_transparente(transparente)
	_janela.size = tamanho
	_camera.fov = fov
	_giro = 0.25
	_legenda.text = legenda
	_legenda.position = Vector2(0.0, tamanho.y - 34.0)
	_legenda.size = Vector2(tamanho.x, 28.0)
	mostrar(personagem)
	compor(personagem, perfil, receita, itens, expressao, forca)


## Põe no personagem a pose da receita (a natural, sem receita) e a expressão dela, parada: a prévia e as fotos usam o
## mesmo jeito de compor. As marcas à mostra (nucleo/camadas.gd) mandam: o caído fica deitado e a cara é a que a marca pede.
static func compor(personagem: Node3D, perfil: PerfilDeBase, receita: ReceitaNpc = null, itens: Itens = null,
		expressao: String = "", forca: float = -1.0) -> void:
	var r: ReceitaNpc = receita if receita != null else ReceitaNpc.new()
	(Poses.do_projeto() as Poses).aplicar(personagem, r, perfil, itens)
	var marcas := personagem.get_node_or_null(NodePath(MarcasVivas.NOME_DO_NO)) as MarcasVivas
	if marcas != null:
		marcas.deitar_de_novo()
		var pedida: Dictionary = marcas.expressao_pedida()
		if expressao.is_empty() and not pedida.is_empty():
			expressao = pedida["id"]
			forca = pedida["forca"]
	var id := expressao if not expressao.is_empty() else r.expressao
	(Expressoes.do_projeto() as Expressoes).aplicar(personagem, id if not id.is_empty() else Expressoes.NEUTRO,
		forca if forca >= 0.0 else r.expressao_forca)


func _foto_rgb() -> Image:
	var foto: Image = await fotografar()
	if foto != null:
		foto.convert(Image.FORMAT_RGB8)
	return foto


func _foto_rgba() -> Image:
	var foto: Image = await fotografar()
	if foto != null:
		foto.convert(Image.FORMAT_RGBA8)
	return foto


## Fundo transparente (e sem o disco do chão) para os retratos de ficha.
func _fundo_transparente(ligado: bool) -> void:
	_janela.transparent_bg = ligado
	_chao.visible = not ligado
