@tool
extends HBoxContainer
## Dois NPCs lado a lado (A e B). Girar, arrastar ou aproximar um mexe no outro junto, para comparar do
## mesmo ponto. Só mostra o que recebe: quem monta os personagens é o painel.

## Pediram para levar o NPC desse lado (0 = A, 1 = B) para a edição.
signal usar_pedido(lado: int)

const Previa3D := preload("previa_3d.gd")

var previas: Array[Previa3D] = []
var _titulos: Array[Label] = []


func _init() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	for lado: int in 2:
		var coluna := VBoxContainer.new()
		coluna.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add_child(coluna)
		var titulo := Label.new()
		titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		titulo.clip_text = true
		titulo.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		# Para a dica com o texto inteiro aparecer.
		titulo.mouse_filter = Control.MOUSE_FILTER_PASS
		coluna.add_child(titulo)
		_titulos.append(titulo)
		var previa := Previa3D.new()
		previa.size_flags_vertical = Control.SIZE_EXPAND_FILL
		coluna.add_child(previa)
		previas.append(previa)
		var usar := Button.new()
		usar.text = "Usar este (%s)" % "AB"[lado]
		usar.tooltip_text = "Leva este NPC para a edição"
		usar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		usar.pressed.connect(usar_pedido.emit.bind(lado))
		coluna.add_child(usar)
	previas[0].camera_mexida.connect(func() -> void: previas[1].seguir(previas[0]))
	previas[1].camera_mexida.connect(func() -> void: previas[0].seguir(previas[1]))


## Duas linhas no alto de um lado; a dica mostra o texto completo.
func titular(lado: int, texto: String, dica: String) -> void:
	_titulos[lado].text = texto
	_titulos[lado].tooltip_text = dica


## Corpo inteiro dos dois, à distância que o mais alto pede, para a altura continuar comparável.
func enquadrar() -> void:
	for previa: Previa3D in previas:
		previa.enquadrar()
	if previas[0].distancia() >= previas[1].distancia():
		previas[1].seguir(previas[0])
	else:
		previas[0].seguir(previas[1])


func enquadrar_rosto(nome_esqueleto: String, osso_cabeca: String) -> void:
	for previa: Previa3D in previas:
		previa.enquadrar_rosto(nome_esqueleto, osso_cabeca)


func ligar_molas(ligadas: bool) -> void:
	for previa: Previa3D in previas:
		previa.ligar_molas(ligadas)
