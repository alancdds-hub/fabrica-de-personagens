@tool
extends VBoxContainer
## Aba "Camadas": os desenhos que ficam por cima da pele e da roupa (tatuagem, barba, bordado...), que são da receita, e as marcas de
## estado (sujeira, cicatriz, luto...), que aqui só aparecem na prévia. Só desenha os controles e avisa o que o usuário
## pediu; quem muda a receita (com o Ctrl+Z) é o painel principal.

## A lista nova inteira, pronta para a receita. `juntar` junta as mudanças de uma arrastada num passo só do Ctrl+Z.
signal camadas_pedidas(acao: String, lista: Array, juntar: bool)
signal trava_pedida(chave: String, ligada: bool)
## Só da prévia: {id: {"intensidade", "lugar"}}, no formato do estado.
signal marcas_mudaram(marcas: Dictionary)
## Reler os arquivos de desenhos e marcas (o usuário pôs um PNG na pasta).
signal reler_pedido
signal abrir_pasta_pedido

const ReceitaNpc := preload("../nucleo/receita_npc.gd")
const Desenhos := preload("../nucleo/desenhos.gd")
const MarcasVivas := preload("../execucao/marcas_vivas.gd")

## campo -> [nome, menor, maior, passo, padrão, dica]
const NUMEROS: Dictionary[String, Array] = {
	"x": ["Para o lado", -20.0, 20.0, 0.5, 0.0, "Em centímetros, a partir do meio do lugar"],
	"y": ["Para baixo", -20.0, 20.0, 0.5, 0.0, "Em centímetros; no braço, na direção da mão"],
	"tamanho": ["Tamanho", 0.3, 3.0, 0.05, 1.0, "1 = como foi desenhado"],
	"angulo": ["Giro", -180.0, 180.0, 1.0, 0.0, "Em graus"],
	"forca": ["Força", 0.0, 1.0, 0.05, 1.0, "Quanto o desenho cobre a pele ou o pano"],
}
const MAIS_CAMADAS := 12

var _lugares: Dictionary = {}
var _camadas: Array = []
var _marcas: Dictionary = {}
var _crianca := false
var _marcar_trava := Callable()
var _arrastando := false
var _serie_aberta := false

var _aviso: Label
var _erros: Label
var _lista: ItemList
var _trava: Button
var _tipo: OptionButton
var _desenho: OptionButton
var _por: Button
var _subir: Button
var _descer: Button
var _tirar: Button
var _ajustes: VBoxContainer
var _lugar: OptionButton
var _espelhar: CheckBox
var _cores: Dictionary[String, ColorPickerButton] = {}
var _sliders: Dictionary[String, HSlider] = {}
var _caixas: Dictionary[String, SpinBox] = {}
var _linhas_marcas: VBoxContainer


func _init() -> void:
	name = "Camadas"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


## Monta os controles. `lugares`: a tabela da base ({} = a base não aceita camadas). "marcar_trava" é (botão, ligada) -> void.
func montar(lugares: Dictionary, marcar_trava: Callable) -> void:
	_lugares = lugares
	_marcar_trava = marcar_trava
	_camadas = []
	_arrastando = false
	_serie_aberta = false
	for filho: Node in get_children():
		remove_child(filho)
		filho.queue_free()
	_aviso = _texto_pequeno("", self)
	_aviso.add_theme_color_override(&"font_color", Color(1.0, 0.82, 0.35))
	_aviso.visible = false

	_titulo("Da pessoa (ficam na receita)")
	var linha := HBoxContainer.new()
	add_child(linha)
	_trava = Button.new()
	_trava.toggle_mode = true
	_trava.toggled.connect(func(ligada: bool) -> void: trava_pedida.emit(ReceitaNpc.TRAVA_DAS_CAMADAS, ligada))
	if _marcar_trava.is_valid():
		_marcar_trava.call(_trava, false)
	_trava.tooltip_text = "Travar: o sorteio não troca as camadas"
	linha.add_child(_trava)
	_tipo = OptionButton.new()
	_tipo.item_selected.connect(func(_i: int) -> void: _encher_desenhos())
	linha.add_child(_tipo)
	_desenho = OptionButton.new()
	_desenho.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_desenho.clip_text = true
	linha.add_child(_desenho)
	_por = _botao(linha, "Pôr", "Põe este desenho no NPC, por cima dos outros", _pediu_por)

	_lista = ItemList.new()
	_lista.custom_minimum_size.y = 96
	_lista.tooltip_text = "A de cima da lista fica por cima no NPC"
	_lista.item_selected.connect(func(_i: int) -> void: _mostrar_ajustes())
	add_child(_lista)
	var botoes := HBoxContainer.new()
	add_child(botoes)
	_subir = _botao(botoes, "Subir", "Fica por cima da seguinte", _mover.bind(1))
	_descer = _botao(botoes, "Descer", "Fica por baixo da anterior", _mover.bind(-1))
	_tirar = _botao(botoes, "Tirar", "Tira esta camada", _pediu_tirar)

	_ajustes = VBoxContainer.new()
	add_child(_ajustes)
	var linha_lugar := HBoxContainer.new()
	_ajustes.add_child(linha_lugar)
	_rotulo("Lugar", linha_lugar)
	_lugar = OptionButton.new()
	_lugar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for id: String in _lugares:
		_lugar.add_item(str(_lugares[id].get("nome", id)))
		_lugar.set_item_metadata(_lugar.item_count - 1, id)
	_lugar.item_selected.connect(func(i: int) -> void: _pediu("lugar", _lugar.get_item_metadata(i)))
	linha_lugar.add_child(_lugar)
	for campo: String in NUMEROS:
		_linha_de_numero(campo)
	var linha_cores := HBoxContainer.new()
	_ajustes.add_child(linha_cores)
	_rotulo("Cores", linha_cores)
	for campo: String in ["cor", "cor_2"]:
		var cor := ColorPickerButton.new()
		cor.custom_minimum_size = Vector2(44, 24)
		cor.edit_alpha = false
		cor.tooltip_text = "Cor principal" if campo == "cor" else "Segunda cor (nem todo desenho usa)"
		cor.color_changed.connect(func(nova: Color) -> void: _pediu(campo, "#" + nova.to_html(false), true))
		_cores[campo] = cor
		linha_cores.add_child(cor)
	_botao(linha_cores, "Automática", "A cor que se lê bem nesta pele ou neste pano", _cor_automatica)
	_espelhar = CheckBox.new()
	_espelhar.text = "Espelhar"
	_espelhar.toggled.connect(func(ligado: bool) -> void: _pediu("espelhar", ligado))
	linha_cores.add_child(_espelhar)

	var linha_pasta := HFlowContainer.new()
	add_child(linha_pasta)
	_botao(linha_pasta, "Pasta dos meus desenhos", "Ponha aqui um PNG com fundo transparente: ele vira um desenho, sem código. Só para adultos", func() -> void: abrir_pasta_pedido.emit())
	_botao(linha_pasta, "Reler desenhos", "Lê de novo os PNG e as marcas das pastas do projeto", func() -> void: reler_pedido.emit())
	_erros = _texto_pequeno("", self)
	_erros.add_theme_color_override(&"font_color", Color(1.0, 0.6, 0.5))

	add_child(HSeparator.new())
	_titulo("Marcas do momento (só na prévia)")
	_texto_pequeno("Sujeira, cicatriz, luto... mudam durante o jogo e ficam no estado do NPC, não na receita.", self)
	_linhas_marcas = VBoxContainer.new()
	add_child(_linhas_marcas)
	reler()


## Refaz as listas de desenhos e de marcas a partir do que está lido agora.
func reler() -> void:
	var desenhos: Desenhos = Desenhos.do_projeto()
	_erros.text = "\n".join(desenhos.erros)
	_erros.visible = not desenhos.erros.is_empty()
	_tipo.clear()
	for tipo: String in Desenhos.NOMES_DOS_TIPOS:
		if not _desenhos_do_tipo(tipo).is_empty():
			_tipo.add_item(Desenhos.NOMES_DOS_TIPOS[tipo])
			_tipo.set_item_metadata(_tipo.item_count - 1, tipo)
	_encher_desenhos()
	for filho: Node in _linhas_marcas.get_children():
		_linhas_marcas.remove_child(filho)
		filho.queue_free()
	for marca: Dictionary in desenhos.lista_de_marcas(_crianca):
		if _cabe_na_base(marca):
			_linha_de_marca(marca)
	_botao(_linhas_marcas, "Tirar todas as marcas", "A prévia volta ao que está na receita", tirar_marcas)


## Põe os valores da receita nos controles, sem avisar ninguém.
func atualizar(receita: ReceitaNpc) -> void:
	if _lista == null:
		return
	if receita.e_crianca() != _crianca:
		_crianca = receita.e_crianca()
		reler()
	_aviso.visible = _crianca or _lugares.is_empty()
	_aviso.text = "Esta base ainda não aceita camadas." if _lugares.is_empty() \
		else "Criança só pode ter sardas e pintas, e só recebe as marcas leves da lista."
	var antes := _escolhida()
	var mudou_o_numero := _camadas.size() != receita.decalques.size()
	_camadas = receita.decalques.duplicate(true)
	_lista.clear()
	var desenhos: Desenhos = Desenhos.do_projeto()
	for i: int in range(_camadas.size() - 1, -1, -1):
		var c: Variant = _camadas[i]
		var d: Dictionary = desenhos.desenho(str(c.get("desenho", ""))) if c is Dictionary else {}
		var texto := "não conheço \"%s\"" % (c.get("desenho", "") if c is Dictionary else str(c))
		if not d.is_empty():
			var id_lugar := MarcasVivas.lugar_de(c, d, _lugares)
			texto = "%s · %s%s" % [d["nome"], _lugares.get(id_lugar, {}).get("nome", id_lugar), " (sorteada)" if c.get("sorteada", false) else ""]
		_lista.add_item(texto)
		_lista.set_item_metadata(_lista.item_count - 1, i)
	if not _camadas.is_empty():
		_escolher(_camadas.size() - 1 if mudou_o_numero or antes < 0 else mini(antes, _camadas.size() - 1))
	_por.disabled = _desenho.item_count == 0 or _camadas.size() >= MAIS_CAMADAS or _lugares.is_empty()
	_marcar_trava.call(_trava, receita.travado(ReceitaNpc.TRAVA_DAS_CAMADAS))
	_mostrar_ajustes()


## As marcas à mostra na prévia, no formato do estado.
func marcas() -> Dictionary:
	return _marcas.duplicate(true)


func tirar_marcas() -> void:
	_marcas = {}
	for linha: Node in _linhas_marcas.get_children():
		if linha.has_meta(&"slider"):
			(linha.get_meta(&"slider") as HSlider).set_value_no_signal(0.0)
	marcas_mudaram.emit({})


## Os controles, para os testes.
func controles() -> Dictionary:
	return {"tipo": _tipo, "desenho": _desenho, "por": _por, "lista": _lista, "subir": _subir, "descer": _descer, "tirar": _tirar,
		"lugar": _lugar, "sliders": _sliders, "caixas": _caixas, "cores": _cores, "espelhar": _espelhar, "trava": _trava,
		"marcas": _linhas_marcas, "erros": _erros}


func _encher_desenhos() -> void:
	_desenho.clear()
	if _tipo.item_count == 0:
		return
	for d: Dictionary in _desenhos_do_tipo(str(_tipo.get_item_metadata(maxi(_tipo.selected, 0)))):
		_desenho.add_item(str(d["nome"]) + (" (do projeto)" if d.get("do_projeto", false) else ""))
		_desenho.set_item_metadata(_desenho.item_count - 1, d["id"])


## Os desenhos do tipo que esta base tem onde pôr.
func _desenhos_do_tipo(tipo: String) -> Array[Dictionary]:
	return (Desenhos.do_projeto() as Desenhos).lista(tipo, _crianca).filter(func(d: Dictionary) -> bool: return _lugares.is_empty() or Desenhos.tem_onde(d, _lugares))


## A marca que só tem desenhos em lugares que a base não tem (o choro, sem as medidas do rosto) não aparece na lista.
func _cabe_na_base(marca: Dictionary) -> bool:
	var camadas: Array = marca.get("camadas", [])
	return _lugares.is_empty() or camadas.is_empty() or camadas.any(func(c: Dictionary) -> bool: return _lugares.has(str(c.get("lugar", ""))))


## A posição na receita da camada escolhida, ou -1.
func _escolhida() -> int:
	var quais := _lista.get_selected_items()
	return _lista.get_item_metadata(quais[0]) if not quais.is_empty() else -1


func _escolher(i: int) -> void:
	for linha: int in _lista.item_count:
		if _lista.get_item_metadata(linha) == i:
			_lista.select(linha)


func _mostrar_ajustes() -> void:
	var i := _escolhida()
	var c: Dictionary = _camadas[i] if i >= 0 and _camadas[i] is Dictionary else {}
	var d: Dictionary = (Desenhos.do_projeto() as Desenhos).desenho(str(c.get("desenho", "")))
	_ajustes.visible = not d.is_empty()
	_tirar.disabled = i < 0
	_subir.disabled = i < 0 or i == _camadas.size() - 1
	_descer.disabled = i <= 0
	if d.is_empty():
		return
	var id_lugar := MarcasVivas.lugar_de(c, d, _lugares)
	_lugar.select(-1)
	for linha: int in _lugar.item_count:
		_lugar.set_item_disabled(linha, not Desenhos.combina(d, str(_lugar.get_item_metadata(linha)), _lugares))
		if _lugar.get_item_metadata(linha) == id_lugar:
			_lugar.select(linha)
	for campo: String in NUMEROS:
		var valor := MarcasVivas._numero(c, campo, NUMEROS[campo][4])
		_sliders[campo].set_value_no_signal(valor)
		_caixas[campo].set_value_no_signal(valor)
	for campo: String in _cores:
		var texto := str(c.get(campo, ""))
		var regra: Variant = d.get("cor_1" if campo == "cor" else "cor_2", "#ffffff")
		var padrao := str(regra[0]) if regra is Array else str(regra)
		_cores[campo].color = Color.html(texto) if Color.html_is_valid(texto) else Color.html(padrao) if Color.html_is_valid(padrao) else Color.WHITE
	_espelhar.set_pressed_no_signal(c.get("espelhar", false) == true)


func _pediu_por() -> void:
	if _desenho.item_count == 0:
		return
	var id := str(_desenho.get_item_metadata(maxi(_desenho.selected, 0)))
	var nova := {"desenho": id}
	nova["lugar"] = MarcasVivas.lugar_de(nova, (Desenhos.do_projeto() as Desenhos).desenho(id), _lugares)
	camadas_pedidas.emit("Pôr camada: " + _desenho.get_item_text(maxi(_desenho.selected, 0)), _camadas + [nova], false)


func _pediu_tirar() -> void:
	var i := _escolhida()
	if i >= 0:
		var lista := _camadas.duplicate(true)
		lista.remove_at(i)
		camadas_pedidas.emit("Tirar camada", lista, false)


func _mover(para: int) -> void:
	var i := _escolhida()
	if i < 0 or i + para < 0 or i + para >= _camadas.size():
		return
	var lista := _camadas.duplicate(true)
	var c: Variant = lista.pop_at(i)
	lista.insert(i + para, c)
	_escolher(i + para)
	camadas_pedidas.emit("Mudar a ordem das camadas", lista, false)


## Um campo da camada escolhida. O valor padrão sai do arquivo; camada mexida à mão deixa de ser do sorteio.
func _pediu(campo: String, valor: Variant, juntar: bool = false) -> void:
	var i := _escolhida()
	if i < 0 or not _camadas[i] is Dictionary:
		return
	var lista := _camadas.duplicate(true)
	var c: Dictionary = lista[i]
	c.erase("sorteada")
	if (NUMEROS.has(campo) and is_equal_approx(valor, NUMEROS[campo][4])) or (campo == "espelhar" and not valor):
		c.erase(campo)
	else:
		c[campo] = snappedf(valor, 0.01) if valor is float else valor
	camadas_pedidas.emit("Mudar a camada: %s" % (str(NUMEROS[campo][0]) if NUMEROS.has(campo) else campo).to_lower(), lista, juntar)


func _cor_automatica() -> void:
	var i := _escolhida()
	if i >= 0 and _camadas[i] is Dictionary:
		var lista := _camadas.duplicate(true)
		for campo: String in ["cor", "cor_2", "sorteada"]:
			lista[i].erase(campo)
		camadas_pedidas.emit("Cor automática na camada", lista, false)


func _linha_de_numero(campo: String) -> void:
	var dados: Array = NUMEROS[campo]
	var linha := HBoxContainer.new()
	_ajustes.add_child(linha)
	_rotulo(dados[0], linha).tooltip_text = dados[5]
	var slider := HSlider.new()
	slider.min_value = dados[1]
	slider.max_value = dados[2]
	slider.step = dados[3]
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.scrollable = false
	slider.tooltip_text = dados[5]
	slider.drag_started.connect(func() -> void:
		_arrastando = true
		_serie_aberta = false)
	slider.drag_ended.connect(func(_mudou: bool) -> void:
		_arrastando = false
		_serie_aberta = false)
	slider.value_changed.connect(func(valor: float) -> void:
		var juntar := _arrastando and _serie_aberta
		_serie_aberta = _arrastando
		_pediu(campo, valor, juntar))
	linha.add_child(slider)
	_sliders[campo] = slider
	var caixa := SpinBox.new()
	caixa.min_value = dados[1]
	caixa.max_value = dados[2]
	caixa.step = dados[3]
	caixa.custom_minimum_size.x = 84
	caixa.select_all_on_focus = true
	caixa.value_changed.connect(func(valor: float) -> void: _pediu(campo, valor))
	linha.add_child(caixa)
	_caixas[campo] = caixa


func _linha_de_marca(marca: Dictionary) -> void:
	var id := str(marca["id"])
	var linha := HBoxContainer.new()
	_linhas_marcas.add_child(linha)
	_rotulo(str(marca.get("nome", id)), linha, 104).tooltip_text = str(marca.get("dica", ""))
	var slider := HSlider.new()
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = _marcas.get(id, {}).get("intensidade", 0.0)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.scrollable = false
	slider.tooltip_text = str(marca.get("dica", ""))
	linha.add_child(slider)
	linha.set_meta(&"slider", slider)
	linha.set_meta(&"marca", id)
	var lugar: OptionButton = null
	if marca.get("lugares") is Array and not _crianca:
		lugar = OptionButton.new()
		for l: Variant in marca["lugares"]:
			if _lugares.has(str(l)):
				lugar.add_item(str(_lugares[str(l)]["nome"]))
				lugar.set_item_metadata(lugar.item_count - 1, str(l))
				if _marcas.get(id, {}).get("lugar", "") == str(l):
					lugar.select(lugar.item_count - 1)
		linha.add_child(lugar)
		linha.set_meta(&"lugar", lugar)
	var mudou := func(_v: Variant) -> void: _marca_mudou(marca, slider.value, lugar)
	slider.value_changed.connect(mudou)
	if lugar != null:
		lugar.item_selected.connect(mudou)


func _marca_mudou(marca: Dictionary, valor: float, lugar: OptionButton) -> void:
	var id := str(marca["id"])
	_marcas.erase(id)
	if valor > 0.0:
		# Luto e festa não valem juntos: a última mexida fica.
		var grupo := str(marca.get("grupo", ""))
		for linha: Node in _linhas_marcas.get_children():
			var outra := str(linha.get_meta(&"marca", ""))
			if not grupo.is_empty() and _marcas.has(outra) and str((Desenhos.do_projeto() as Desenhos).marca(outra).get("grupo", "")) == grupo:
				_marcas.erase(outra)
				(linha.get_meta(&"slider") as HSlider).set_value_no_signal(0.0)
		_marcas[id] = {"intensidade": valor}
		if lugar != null and lugar.selected >= 0:
			_marcas[id]["lugar"] = lugar.get_item_metadata(lugar.selected)
	marcas_mudaram.emit(marcas())


func _titulo(texto: String) -> void:
	var rotulo := Label.new()
	rotulo.text = texto
	add_child(rotulo)


func _rotulo(texto: String, pai: Control, largura: int = 84) -> Label:
	var rotulo := Label.new()
	rotulo.text = texto
	rotulo.custom_minimum_size.x = largura
	rotulo.mouse_filter = Control.MOUSE_FILTER_PASS
	pai.add_child(rotulo)
	return rotulo


func _botao(pai: Control, texto: String, dica: String, o_que: Callable) -> Button:
	var botao := Button.new()
	botao.text = texto
	botao.tooltip_text = dica
	botao.pressed.connect(o_que)
	pai.add_child(botao)
	return botao


func _texto_pequeno(texto: String, pai: Control) -> Label:
	var rotulo := Label.new()
	rotulo.text = texto
	rotulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rotulo.add_theme_font_size_override(&"font_size", 12)
	rotulo.modulate = Color(1, 1, 1, 0.8)
	pai.add_child(rotulo)
	return rotulo
