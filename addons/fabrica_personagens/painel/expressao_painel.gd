@tool
extends VBoxContainer
## Aba "Expressão": a expressão do rosto e a força dela, a pose de repouso e, só para a prévia, para onde o NPC olha,
## se pisca, e a opção de ver em T. Só desenha os controles e avisa o que o usuário pediu; quem muda a receita (com o
## Ctrl+Z) é o painel principal. O que a receita guarda é a pose e a expressão padrão do NPC; olhar e piscar são estado
## de jogo, e aqui só existem na prévia.

## A expressão pedida ("neutro" tira a da receita). Criança só recebe as de criança.
signal expressao_pedida(id: String)
## A força de 0 a 1; `juntar` junta as mudanças de uma arrastada num passo só do Ctrl+Z.
signal forca_pedida(valor: float, juntar: bool)
signal pose_pedida(id: String)
signal trava_pedida(chave: String, ligada: bool)
## Só da prévia (não vão para a receita).
signal em_t_mudou(ligado: bool)
signal animar_mudou(ligado: bool)
signal olhar_pedido(modo: String)
## Pede a folha com todas as expressões do NPC da tela.
signal retratos_pedido
signal retrato_pedido

const ReceitaNpc := preload("../nucleo/receita_npc.gd")
const Poses := preload("../nucleo/poses.gd")
const Expressoes := preload("../nucleo/expressoes.gd")

const PASSO := 0.01
## Para onde o NPC olha na prévia: id -> nome.
const OLHARES: Dictionary[String, String] = {
	"frente": "Para a frente", "camera": "Para a câmera", "esquerda": "Para a esquerda dele",
	"direita": "Para a direita dele", "cima": "Para cima", "baixo": "Para baixo"}

var _sexo := "f"
var _expressao: OptionButton
var _trava_expressao: Button
var _dica_expressao: Label
var _forca: HSlider
var _forca_numero: SpinBox
var _pose: OptionButton
var _trava_pose: Button
var _dica_pose: Label
var _aviso: Label
var _em_t: CheckBox
var _animar: CheckBox
var _olhar: OptionButton
var _marcar_trava := Callable()
var _arrastando := false
var _serie_aberta := false
## Para saber se a lista de expressões e poses já é a de criança (ou a de adulto).
var _lista_de_crianca := false


func _init() -> void:
	name = "Expressão"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


## Monta os controles. "marcar_trava" é (botão, ligada) -> void.
func montar(sexo: String, marcar_trava: Callable) -> void:
	_sexo = sexo
	_marcar_trava = marcar_trava
	for filho: Node in get_children():
		remove_child(filho)
		filho.queue_free()
	_arrastando = false
	_serie_aberta = false
	_aviso = _texto_pequeno("")
	_aviso.add_theme_color_override(&"font_color", Color(1.0, 0.82, 0.35))
	_aviso.visible = false
	add_child(_aviso)

	var titulo := Label.new()
	titulo.text = "Rosto"
	add_child(titulo)
	var linha_expressao := HBoxContainer.new()
	add_child(linha_expressao)
	_trava_expressao = _botao_de_trava(linha_expressao, ReceitaNpc.TRAVA_DA_EXPRESSAO)
	_trava_expressao.tooltip_text = "Travar: o sorteio não muda a expressão"
	_expressao = OptionButton.new()
	_expressao.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_expressao.item_selected.connect(func(i: int) -> void: expressao_pedida.emit(_expressao.get_item_metadata(i)))
	linha_expressao.add_child(_expressao)
	_dica_expressao = _texto_pequeno("")
	add_child(_dica_expressao)

	var linha_forca := HBoxContainer.new()
	add_child(linha_forca)
	var rotulo_forca := Label.new()
	rotulo_forca.text = "Força"
	rotulo_forca.custom_minimum_size.x = 52
	linha_forca.add_child(rotulo_forca)
	_forca = HSlider.new()
	_forca.min_value = 0.0
	_forca.max_value = 1.0
	_forca.step = PASSO
	_forca.value = 1.0
	_forca.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_forca.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_forca.scrollable = false
	_forca.tooltip_text = "Quanto da expressão aparece (1 = inteira)"
	_forca.drag_started.connect(func() -> void:
		_arrastando = true
		_serie_aberta = false)
	_forca.drag_ended.connect(func(_mudou: bool) -> void:
		_arrastando = false
		_serie_aberta = false)
	_forca.value_changed.connect(func(valor: float) -> void: _pediu_forca(valor, _arrastando and _serie_aberta, true))
	linha_forca.add_child(_forca)
	_forca_numero = SpinBox.new()
	_forca_numero.min_value = 0.0
	_forca_numero.max_value = 1.0
	_forca_numero.step = PASSO
	_forca_numero.custom_minimum_size.x = 84
	_forca_numero.select_all_on_focus = true
	_forca_numero.value = 1.0
	_forca_numero.value_changed.connect(func(valor: float) -> void: _pediu_forca(valor, false, false))
	linha_forca.add_child(_forca_numero)

	add_child(HSeparator.new())
	var titulo_pose := Label.new()
	titulo_pose.text = "Pose de repouso"
	add_child(titulo_pose)
	var linha_pose := HBoxContainer.new()
	add_child(linha_pose)
	_trava_pose = _botao_de_trava(linha_pose, ReceitaNpc.TRAVA_DA_POSE)
	_trava_pose.tooltip_text = "Travar: o sorteio não muda a pose"
	_pose = OptionButton.new()
	_pose.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pose.item_selected.connect(func(i: int) -> void: pose_pedida.emit(_pose.get_item_metadata(i)))
	linha_pose.add_child(_pose)
	_dica_pose = _texto_pequeno("")
	add_child(_dica_pose)
	_em_t = CheckBox.new()
	_em_t.text = "Ver em T (o repouso do VRM)"
	_em_t.tooltip_text = "Só na prévia: mostra o modelo sem pose, como o VRM vem. Não muda a receita"
	_em_t.toggled.connect(func(ligado: bool) -> void: em_t_mudou.emit(ligado))
	add_child(_em_t)

	add_child(HSeparator.new())
	var titulo_olhar := Label.new()
	titulo_olhar.text = "Olhar e piscar (só na prévia)"
	add_child(titulo_olhar)
	_olhar = OptionButton.new()
	for id: String in OLHARES:
		_olhar.add_item(OLHARES[id])
		_olhar.set_item_metadata(_olhar.item_count - 1, id)
	_olhar.tooltip_text = "Os olhos giram até um limite e a cabeça acompanha pouco. \"Para a câmera\" olha para onde a câmera está agora"
	_olhar.item_selected.connect(func(i: int) -> void: olhar_pedido.emit(_olhar.get_item_metadata(i)))
	add_child(_olhar)
	_animar = CheckBox.new()
	_animar.text = "Piscar e olhar andando"
	_animar.tooltip_text = "Liga o piscar natural (cada NPC pisca numa hora) e o olhar suave. Desligado, a prévia fica parada e não gasta nada"
	_animar.toggled.connect(func(ligado: bool) -> void: animar_mudou.emit(ligado))
	add_child(_animar)

	add_child(HSeparator.new())
	var titulo_retrato := Label.new()
	titulo_retrato.text = "Retratos"
	add_child(titulo_retrato)
	var botoes := HFlowContainer.new()
	add_child(botoes)
	var um := Button.new()
	um.text = "Retrato de ficha"
	um.tooltip_text = "PNG com fundo transparente, na pose e na expressão do NPC; o enquadramento é o mesmo para todos"
	um.pressed.connect(func() -> void: retrato_pedido.emit())
	botoes.add_child(um)
	var todos := Button.new()
	todos.text = "Todas as expressões"
	todos.tooltip_text = "Um PNG por expressão, todos com o mesmo enquadramento, mais uma folha com todas juntas"
	todos.pressed.connect(func() -> void: retratos_pedido.emit())
	botoes.add_child(todos)
	_lista_de_crianca = false
	_encher_listas(false)


## Põe os valores da receita nos controles, sem avisar ninguém.
func atualizar(receita: ReceitaNpc) -> void:
	if _expressao == null:
		return
	var crianca := receita.e_crianca()
	if crianca != _lista_de_crianca:
		_encher_listas(crianca)
	_aviso.visible = crianca
	_aviso.text = "Criança usa só as expressões e poses comuns de criança, sem arma na mão." if crianca else ""
	var expressoes := Expressoes.do_projeto() as Expressoes
	var poses := Poses.do_projeto() as Poses
	var id_expressao := receita.expressao if expressoes.conhece(receita.expressao) else Expressoes.NEUTRO
	_selecionar(_expressao, id_expressao, receita.expressao)
	_dica_expressao.text = str(expressoes.achar(id_expressao).get("dica", ""))
	var id_pose := poses.id_de(receita)
	_selecionar(_pose, id_pose, receita.pose)
	_dica_pose.text = str(poses.achar(id_pose).get("dica", ""))
	var neutro := id_expressao == Expressoes.NEUTRO
	_forca.editable = not neutro
	_forca_numero.editable = not neutro
	if not is_equal_approx(_forca.value, receita.expressao_forca):
		_forca.set_value_no_signal(receita.expressao_forca)
	if not is_equal_approx(_forca_numero.value, receita.expressao_forca):
		_forca_numero.set_value_no_signal(receita.expressao_forca)
	_marcar_trava.call(_trava_expressao, receita.travado(ReceitaNpc.TRAVA_DA_EXPRESSAO))
	_marcar_trava.call(_trava_pose, receita.travado(ReceitaNpc.TRAVA_DA_POSE))


## O que a prévia mostra: ver em T, piscar e olhar andando, e para onde olha.
func em_t() -> bool:
	return _em_t.button_pressed


func animando() -> bool:
	return _animar.button_pressed


func modo_do_olhar() -> String:
	return str(_olhar.get_item_metadata(maxi(_olhar.selected, 0)))


## Os controles, para os testes.
func controles() -> Dictionary:
	return {"expressao": _expressao, "forca": _forca, "forca_numero": _forca_numero, "pose": _pose, "olhar": _olhar,
		"em_t": _em_t, "animar": _animar, "trava_expressao": _trava_expressao, "trava_pose": _trava_pose}


func _encher_listas(crianca: bool) -> void:
	_lista_de_crianca = crianca
	var expressoes := Expressoes.do_projeto() as Expressoes
	var poses := Poses.do_projeto() as Poses
	_expressao.clear()
	for e: Dictionary in expressoes.lista(crianca):
		_expressao.add_item(expressoes.nome_de(str(e["id"]), _sexo))
		_expressao.set_item_metadata(_expressao.item_count - 1, str(e["id"]))
		_expressao.set_item_tooltip(_expressao.item_count - 1, str(e.get("dica", "")))
	_pose.clear()
	for p: Dictionary in poses.lista(crianca):
		_pose.add_item(poses.nome_de(str(p["id"]), _sexo))
		_pose.set_item_metadata(_pose.item_count - 1, str(p["id"]))
		_pose.set_item_tooltip(_pose.item_count - 1, str(p.get("dica", "")))


## Marca o item de id dado; se a receita tem um id que a lista não tem (de outro projeto), mostra o texto dele.
func _selecionar(lista: OptionButton, id: String, texto_da_receita: String) -> void:
	for i: int in lista.item_count:
		if lista.get_item_metadata(i) == id:
			lista.select(i)
			return
	lista.select(-1)
	lista.text = texto_da_receita if not texto_da_receita.is_empty() else "?"


func _pediu_forca(valor: float, juntar: bool, do_slider: bool) -> void:
	if do_slider and _arrastando:
		_serie_aberta = true
	forca_pedida.emit(valor, juntar)


func _botao_de_trava(pai: Control, chave: String) -> Button:
	var botao := Button.new()
	botao.toggle_mode = true
	botao.toggled.connect(func(ligada: bool) -> void: trava_pedida.emit(chave, ligada))
	if _marcar_trava.is_valid():
		_marcar_trava.call(botao, false)
	pai.add_child(botao)
	return botao


func _texto_pequeno(texto: String) -> Label:
	var rotulo := Label.new()
	rotulo.text = texto
	rotulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rotulo.add_theme_font_size_override(&"font_size", 12)
	rotulo.modulate = Color(1, 1, 1, 0.8)
	return rotulo
