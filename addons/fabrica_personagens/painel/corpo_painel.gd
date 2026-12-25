@tool
extends VBoxContainer
## Aba "Corpo": idade, peso, altura e os ajustes finos de corpo e rosto. Só desenha os controles e avisa o que o
## usuário pediu; quem muda a receita (com o Ctrl+Z) é o painel principal. Os sliders vêm da base
## (PerfilDeBase.formas e .conjuntos): nome, grupo, limites e os textos das pontas são dado.
##
## Arrastar um slider é um passo só do Ctrl+Z: o primeiro valor da arrastada abre o passo, os seguintes se juntam a ele.

## Mudou uma forma ou um conjunto (o peso): id, valor e se junta ao passo do Ctrl+Z que já está aberto.
signal controle_pedido(id: String, valor: float, juntar: bool)
signal altura_pedida(valor: float, juntar: bool)
signal idade_pedida(id: String)
## Voltar ao zero: um id, ou lista vazia para todos (formas, peso e altura).
signal zerar_pedido(ids: PackedStringArray)
signal trava_pedida(chave: String, ligada: bool)
## Começou ou terminou de arrastar um slider (o painel remonta o NPC com calma enquanto arrasta).
signal arrasto_mudou(arrastando: bool)

const PerfilDeBase := preload("../nucleo/perfil_de_base.gd")
const ReceitaNpc := preload("../nucleo/receita_npc.gd")
const Idades := preload("../nucleo/idades.gd")

const PASSO := 0.01
const LARGURA_DO_NUMERO := 84
const LARGURA_DA_PONTA := 58
const NOMES_DOS_GRUPOS := {"corpo": "Corpo", "rosto": "Rosto"}

var _perfil: PerfilDeBase
## id -> {"slider", "numero", "trava", "zerar", "padrao", "chave_trava"}. Formas, conjuntos e "altura".
var _linhas: Dictionary[String, Dictionary] = {}
var _idade: OptionButton
var _trava_idade: Button
var _dica_idade: Label
var _zerar_tudo: Button
var _aviso: Label
var _grupos: Dictionary[String, VBoxContainer] = {}
## Como o painel desenha o cadeado (no editor, o ícone do tema).
var _marcar_trava := Callable()
var _arrastando := false
var _serie_aberta := false


func _init() -> void:
	name = "Corpo"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


## Monta os controles da base. "marcar_trava" é (botão, ligada) -> void.
func montar(perfil: PerfilDeBase, marcar_trava: Callable) -> void:
	_perfil = perfil
	_marcar_trava = marcar_trava
	for filho: Node in get_children():
		remove_child(filho)
		filho.queue_free()
	_linhas.clear()
	_grupos.clear()
	_arrastando = false
	_serie_aberta = false

	_aviso = _texto_pequeno("")
	_aviso.add_theme_color_override(&"font_color", Color(1.0, 0.82, 0.35))
	_aviso.visible = false
	add_child(_aviso)

	var linha_idade := HBoxContainer.new()
	add_child(linha_idade)
	_trava_idade = _botao_de_trava(linha_idade, ReceitaNpc.TRAVA_DA_IDADE)
	var rotulo := Label.new()
	rotulo.text = "Idade"
	rotulo.custom_minimum_size.x = 52
	linha_idade.add_child(rotulo)
	_idade = OptionButton.new()
	_idade.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_idade.item_selected.connect(func(i: int) -> void: idade_pedida.emit(_idade.get_item_metadata(i)))
	linha_idade.add_child(_idade)
	_dica_idade = _texto_pequeno("")
	add_child(_dica_idade)
	_encher_idades()

	add_child(HSeparator.new())
	var titulo := Label.new()
	titulo.text = "Peso e altura"
	add_child(titulo)
	for id: String in perfil.conjuntos:
		var dados: Dictionary = perfil.conjuntos[id]
		_linha(self, id, dados, perfil.limites_do_conjunto(id), 0.0, ReceitaNpc.trava_de_forma(id))
	_linha(self, "altura", {
		"nome": "Altura", "menos": "mais baixo", "mais": "mais alto",
		"dica": "Escala o personagem inteiro; os pés ficam no chão"}, perfil.limites_da_altura(), 1.0,
		ReceitaNpc.TRAVA_DA_ALTURA)

	add_child(HSeparator.new())
	_zerar_tudo = Button.new()
	_zerar_tudo.text = "Voltar tudo ao zero"
	_zerar_tudo.tooltip_text = "Zera todas as formas, o peso e a altura (a idade fica). Dá para desfazer com o Ctrl+Z"
	_zerar_tudo.pressed.connect(func() -> void: zerar_pedido.emit(PackedStringArray()))
	add_child(_zerar_tudo)

	var por_grupo: Dictionary[String, Array] = {}
	for id: String in perfil.formas:
		por_grupo.get_or_add(str(perfil.formas[id].get("grupo", "corpo")), []).append(id)
	for grupo: String in por_grupo:
		var cabeca := Button.new()
		cabeca.toggle_mode = true
		cabeca.button_pressed = true
		cabeca.alignment = HORIZONTAL_ALIGNMENT_LEFT
		cabeca.flat = true
		add_child(cabeca)
		var caixa := VBoxContainer.new()
		add_child(caixa)
		_grupos[grupo] = caixa
		var nome_do_grupo: String = NOMES_DOS_GRUPOS.get(grupo, grupo.capitalize())
		var titulo_do_grupo := func(aberto: bool) -> void:
			cabeca.text = "%s %s (%d)" % ["▼" if aberto else "▶", nome_do_grupo, por_grupo[grupo].size()]
			caixa.visible = aberto
		cabeca.toggled.connect(titulo_do_grupo)
		titulo_do_grupo.call(true)
		for id: String in por_grupo[grupo]:
			_linha(caixa, id, perfil.formas[id], perfil.limites_da_forma(id), 0.0, ReceitaNpc.trava_de_forma(id))


## Põe os valores da receita nos controles, sem avisar ninguém (nem repetir o que acabou de ser pedido).
func atualizar(receita: ReceitaNpc) -> void:
	if _perfil == null:
		return
	var crianca := receita.e_crianca()
	_aviso.visible = crianca
	_aviso.text = "Criança não usa formas, peso nem altura de adulto." if crianca else ""
	for id: String in _linhas:
		var linha := _linhas[id]
		var valor: float = receita.altura if id == "altura" else float(receita.formas.get(id, 0.0))
		var slider: HSlider = linha["slider"]
		var numero: SpinBox = linha["numero"]
		valor = clampf(valor, slider.min_value, slider.max_value)
		# Só quando muda de verdade: repor o valor no meio de uma arrastada faria o slider pular.
		if not is_equal_approx(slider.value, valor):
			slider.set_value_no_signal(valor)
		if not is_equal_approx(numero.value, valor):
			numero.set_value_no_signal(valor)
		slider.editable = not crianca
		numero.editable = not crianca
		linha["zerar"].disabled = crianca or is_equal_approx(valor, linha["padrao"])
		_marcar_trava.call(linha["trava"], receita.travado(linha["chave_trava"]))
	var tem_algo := receita.altura != 1.0 or _perfil.formas.keys().any(func(id: String) -> bool: return receita.formas.has(id)) \
		or _perfil.conjuntos.keys().any(func(id: String) -> bool: return receita.formas.has(id))
	_zerar_tudo.disabled = crianca or not tem_algo
	_idade.disabled = crianca
	_trava_idade.disabled = crianca
	_marcar_trava.call(_trava_idade, receita.travado(ReceitaNpc.TRAVA_DA_IDADE))
	var id_da_idade := "" if crianca else (Idades.do_projeto() as Idades).id_de(receita.idade)
	var achou := false
	for i: int in _idade.item_count:
		if _idade.get_item_metadata(i) == id_da_idade:
			_idade.select(i)
			achou = true
	if not achou:
		_idade.select(-1)
		_idade.text = "Criança" if crianca else "?"
	var d := (Idades.do_projeto() as Idades).achar(id_da_idade)
	_dica_idade.text = str(d.get("dica", ""))


## Os controles de um id (para os testes e para o painel).
func linha(id: String) -> Dictionary:
	return _linhas.get(id, {})


func ids() -> PackedStringArray:
	return PackedStringArray(_linhas.keys())


func esta_arrastando() -> bool:
	return _arrastando


func _encher_idades() -> void:
	_idade.clear()
	var idades: Idades = Idades.do_projeto()
	for d: Dictionary in idades.lista():
		_idade.add_item(idades.nome_de(str(d["id"]), _perfil.sexo))
		_idade.set_item_metadata(_idade.item_count - 1, str(d["id"]))
		_idade.set_item_tooltip(_idade.item_count - 1, str(d.get("dica", "")))


## Duas linhas: o cadeado, o nome, o número e o zero; e embaixo o slider com o texto de cada ponta.
func _linha(pai: Control, id: String, dados: Dictionary, limites: Vector2, padrao: float, chave_trava: String) -> void:
	var caixa := VBoxContainer.new()
	caixa.add_theme_constant_override(&"separation", 0)
	pai.add_child(caixa)
	var de_cima := HBoxContainer.new()
	caixa.add_child(de_cima)
	var trava := _botao_de_trava(de_cima, chave_trava)
	var nome := Label.new()
	nome.text = str(dados.get("nome", id))
	nome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nome.clip_text = true
	nome.mouse_filter = Control.MOUSE_FILTER_PASS
	nome.tooltip_text = str(dados.get("dica", ""))
	de_cima.add_child(nome)
	var numero := SpinBox.new()
	numero.min_value = limites.x
	numero.max_value = limites.y
	numero.step = PASSO
	numero.custom_minimum_size.x = LARGURA_DO_NUMERO
	numero.select_all_on_focus = true
	numero.tooltip_text = "Digite um valor e aperte Enter"
	numero.value_changed.connect(func(valor: float) -> void: _pediu(id, valor, false))
	de_cima.add_child(numero)
	var zerar := Button.new()
	zerar.text = "0"
	zerar.tooltip_text = "Voltar ao zero" if id != "altura" else "Voltar à altura do modelo (1,00)"
	zerar.pressed.connect(func() -> void: zerar_pedido.emit(PackedStringArray([id])))
	de_cima.add_child(zerar)

	var de_baixo := HBoxContainer.new()
	caixa.add_child(de_baixo)
	var menos := _texto_pequeno(str(dados.get("menos", "")))
	menos.custom_minimum_size.x = LARGURA_DA_PONTA
	menos.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	menos.autowrap_mode = TextServer.AUTOWRAP_OFF
	menos.clip_text = true
	de_baixo.add_child(menos)
	var slider := HSlider.new()
	slider.min_value = limites.x
	slider.max_value = limites.y
	slider.step = PASSO
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# A roda do mouse rola a aba, e não muda o corpo sem querer.
	slider.scrollable = false
	slider.drag_started.connect(_comecou_arrasto)
	slider.drag_ended.connect(func(_mudou: bool) -> void: _terminou_arrasto())
	slider.value_changed.connect(func(valor: float) -> void: _pediu(id, valor, _arrastando and _serie_aberta, true))
	de_baixo.add_child(slider)
	var mais := _texto_pequeno(str(dados.get("mais", "")))
	mais.custom_minimum_size.x = LARGURA_DA_PONTA
	mais.autowrap_mode = TextServer.AUTOWRAP_OFF
	mais.clip_text = true
	de_baixo.add_child(mais)
	_linhas[id] = {"slider": slider, "numero": numero, "trava": trava, "zerar": zerar, "padrao": padrao,
		"chave_trava": chave_trava}


func _pediu(id: String, valor: float, juntar: bool, do_slider: bool = false) -> void:
	if do_slider and _arrastando:
		_serie_aberta = true
	if id == "altura":
		altura_pedida.emit(valor, juntar)
	else:
		controle_pedido.emit(id, valor, juntar)


func _comecou_arrasto() -> void:
	_arrastando = true
	_serie_aberta = false
	arrasto_mudou.emit(true)


func _terminou_arrasto() -> void:
	_arrastando = false
	_serie_aberta = false
	arrasto_mudou.emit(false)


func _botao_de_trava(pai: Control, chave: String) -> Button:
	var botao := Button.new()
	botao.toggle_mode = true
	botao.tooltip_text = "Travar: o sorteio não muda"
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
