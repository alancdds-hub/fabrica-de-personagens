@tool
extends VBoxContainer
## Aba "Módulos" da coluna: escolhe quais módulos o NPC da tela usa e preenche os campos deles.
## Não conhece nenhum módulo em especial: tudo sai da definição (nucleo/definicao_modulo.gd), e o que os
## módulos dizem (nomes, dicas, sugestões) vem de terceiros, então só entra em Label, LineEdit e menus
## comuns, nunca em BBCode.
##
## Esta aba só mostra e avisa o que a pessoa pediu; quem muda a receita (e guarda o desfazer) é a
## aba Personagens, que escuta os sinais abaixo.

## Acrescentar o módulo ao NPC.
signal usar_pedido(id: String)
## Tirar o módulo do NPC (a aba Personagens pergunta se houver valor preenchido).
signal tirar_pedido(id: String)
## Escrever num campo. "valor" é null para limpar.
signal valor_pedido(id: String, campo: String, valor: Variant)
## Escrever num campo livre; texto vazio tira o campo.
signal livre_pedido(id: String, nome: String, texto: String)
## Tirar do NPC um valor de campo que o módulo não tem mais.
signal orfao_pedido(id: String, campo: String)
## Travar (ou soltar) um campo que o sorteio preenche: "modulo/campo".
signal trava_pedida(campo: String, ligada: bool)
## Quer ir para a tela que cria e importa módulos.
signal biblioteca_pedida

const DefinicaoModulo := preload("../nucleo/definicao_modulo.gd")
const ValoresModulos := preload("../nucleo/valores_modulos.gd")

const COR_AVISO := Color(1.0, 0.82, 0.35)
const COR_ERRO := Color(1.0, 0.45, 0.4)
const ALTURA_DO_TEXTO := 64
## Quantas letras de uma sugestão aparecem no menu.
const LETRAS_NO_MENU := 80
const TEXTO_ESCOLHA := "Acrescentar..."

var _modulos: Dictionary = {}
var _definicoes: Array[DefinicaoModulo] = []
## Os campos que o sorteio pode preencher ("modulo/campo") e quais deles estão travados.
var _sorteaveis: PackedStringArray = []
var _travados: PackedStringArray = []
var _assinatura := ""
## id do módulo -> aberto? Sem registro, aberto.
var _abertos: Dictionary[String, bool] = {}
## Os campos que estão na tela, para sincronizar sem refazer tudo: {id, campo, tipo, controle, erro}.
var _linhas: Array[Dictionary] = []
var _avisos: Label
var _escolha: OptionButton
var _botao_usar: Button
var _caixa: VBoxContainer
var _vazio: Label


func _init() -> void:
	name = "Módulos"
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var rolagem := ScrollContainer.new()
	rolagem.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(rolagem)
	var tudo := VBoxContainer.new()
	tudo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rolagem.add_child(tudo)

	var explicacao := _rotulo("Listas de campos para o NPC. Escreva o que quiser. O que ele carrega (campos com cadeado) aparece na prévia, e o perfil sorteia; o que você escreve fica.")
	explicacao.modulate = Color(1, 1, 1, 0.7)
	tudo.add_child(explicacao)
	_avisos = _rotulo("")
	_avisos.add_theme_color_override(&"font_color", COR_AVISO)
	_avisos.visible = false
	tudo.add_child(_avisos)

	var escolher := HFlowContainer.new()
	tudo.add_child(escolher)
	_escolha = OptionButton.new()
	_escolha.fit_to_longest_item = false
	_escolha.clip_text = true
	_escolha.custom_minimum_size.x = 150
	_escolha.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_escolha.tooltip_text = "Módulos que o NPC ainda não usa"
	escolher.add_child(_escolha)
	_botao_usar = _botao(escolher, "Usar", "Acrescenta o módulo escolhido ao NPC", func() -> void:
		if _escolha.selected > 0:
			usar_pedido.emit(_escolha.get_item_metadata(_escolha.selected)))
	_botao(escolher, "Criar ou importar...", "Abre a tela de módulos, à direita", func() -> void:
		biblioteca_pedida.emit())

	_vazio = _rotulo("Este NPC não usa nenhum módulo.")
	tudo.add_child(_vazio)
	_caixa = VBoxContainer.new()
	_caixa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tudo.add_child(_caixa)


## Mostra o que o NPC tem. "definicoes" são os módulos instalados. Quando só os valores mudam, os
## controles são só atualizados (quem digita não perde o cursor); mudou a lista, refaz.
## "sorteaveis" e "travados" são os campos ("modulo/campo") que ganham cadeado e os que estão travados.
func atualizar(modulos: Dictionary, definicoes: Array[DefinicaoModulo], sorteaveis: PackedStringArray = [],
		travados: PackedStringArray = []) -> void:
	_modulos = modulos
	_definicoes = definicoes
	_sorteaveis = sorteaveis
	_travados = travados
	var nova := _assinar()
	if nova != _assinatura:
		_assinatura = nova
		_refazer()
	_sincronizar()


## Mensagem de erro de um campo (ex.: número fora do limite). Vazia limpa.
func erro_do_campo(id: String, campo: String, erro: String) -> void:
	for linha: Dictionary in _linhas:
		if linha["id"] == id and linha["campo"] == campo:
			_mostrar_erro(linha["erro"], erro)


## Quantos módulos há na tela.
func total() -> int:
	return _caixa.get_child_count()


## O módulo aparece aberto ou fechado.
func abrir_modulo(id: String, aberto: bool) -> void:
	_abertos[id] = aberto
	_assinatura = ""
	atualizar(_modulos, _definicoes, _sorteaveis, _travados)


## O que cada controle mostra. Só para teste.
func controle(id: String, campo: String) -> Control:
	for linha: Dictionary in _linhas:
		if linha["id"] == id and linha["campo"] == campo:
			return linha["controle"]
	return null


func _definicao(id: String) -> DefinicaoModulo:
	for d: DefinicaoModulo in _definicoes:
		if d.id == id:
			return d
	return null


## Tudo o que decide quais controles existem. O valor de cada um fica de fora.
func _assinar() -> String:
	var partes: Array = []
	for id: String in _modulos:
		var definicao := _definicao(id)
		var campos: Array = []
		var livres: Array = []
		var orfaos: Array = []
		if definicao != null:
			campos = definicao.campos.map(func(c: Dictionary) -> Array:
				return [c["id"], c["tipo"], c.get("opcoes", []), c.get("minimo"), c.get("maximo")])
			orfaos = Array(ValoresModulos.orfaos(_modulos, definicao)).map(func(campo: String) -> Array:
				return [campo, ValoresModulos.como_texto(ValoresModulos.valor(_modulos, id, campo))])
		livres = ValoresModulos.livres(_modulos, id).keys()
		var situacao := ValoresModulos.situacao(_modulos, id, definicao)
		partes.append([id, situacao, _abertos.get(id, true),
			definicao.nome if definicao != null else "", definicao.versao if definicao != null else 0,
			definicao.descricao if definicao != null else "", campos, livres, orfaos,
			JSON.stringify(_modulos[id]) if situacao != "ok" else ""])
	partes.append([Array(_sorteaveis), Array(_travados)])
	partes.append(_definicoes.map(func(d: DefinicaoModulo) -> String: return d.id))
	return JSON.stringify(partes)


func _refazer() -> void:
	for filho: Node in _caixa.get_children():
		_caixa.remove_child(filho)
		filho.queue_free()
	_linhas.clear()
	_vazio.visible = _modulos.is_empty()
	for id: String in _modulos:
		_caixa.add_child(_montar_modulo(id, _definicao(id)))
	_escolha.clear()
	_escolha.add_item(TEXTO_ESCOLHA)
	for d: DefinicaoModulo in _definicoes:
		if not _modulos.has(d.id):
			_escolha.add_item(_curto(d.nome))
			_escolha.set_item_metadata(_escolha.item_count - 1, d.id)
			_escolha.set_item_tooltip(_escolha.item_count - 1, d.descricao)
	_escolha.select(0)
	_botao_usar.disabled = _escolha.item_count <= 1


func _montar_modulo(id: String, definicao: DefinicaoModulo) -> Control:
	var situacao := ValoresModulos.situacao(_modulos, id, definicao)
	var aberto: bool = _abertos.get(id, true)
	var secao := VBoxContainer.new()
	secao.add_child(HSeparator.new())
	var cabecalho := HFlowContainer.new()
	secao.add_child(cabecalho)
	var titulo := Button.new()
	titulo.text = "%s %s" % ["▾" if aberto else "▸", _curto(definicao.nome if definicao != null else id)]
	titulo.flat = true
	titulo.alignment = HORIZONTAL_ALIGNMENT_LEFT
	titulo.clip_text = true
	titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titulo.tooltip_text = "Abrir ou fechar. id: %s" % id
	titulo.pressed.connect(func() -> void: abrir_modulo(id, not aberto))
	cabecalho.add_child(titulo)
	_botao(cabecalho, "Tirar", "Tira o módulo do NPC. Se houver valores, eles saem da receita (Ctrl+Z traz de volta)",
		func() -> void: tirar_pedido.emit(id))
	if not aberto:
		return secao

	if definicao != null and not definicao.descricao.is_empty():
		var descricao := _rotulo(definicao.descricao)
		descricao.modulate = Color(1, 1, 1, 0.7)
		secao.add_child(descricao)
	match situacao:
		"nao_instalado":
			secao.add_child(_aviso("Módulo não instalado aqui. O que o NPC tem nele fica guardado na receita."))
		"mais_nova":
			secao.add_child(_aviso("O NPC usa a versão %s deste módulo e aqui só há a %d. Só leitura; fica guardado como está." % [
				str(_modulos[id].get("versao", "?")), definicao.versao]))
		"formato":
			secao.add_child(_aviso("O que o NPC tem neste módulo está num formato que esta versão não conhece. Só leitura; fica como está."))
	if situacao != "ok":
		secao.add_child(_so_leitura(id))
		return secao

	for campo: Dictionary in definicao.campos:
		secao.add_child(_montar_campo(id, campo))
	var orfaos := ValoresModulos.orfaos(_modulos, definicao)
	if not orfaos.is_empty():
		secao.add_child(_aviso("O módulo não tem mais estes campos. Os valores continuam guardados:"))
		for campo: String in orfaos:
			var linha := HFlowContainer.new()
			secao.add_child(linha)
			var texto := _rotulo("%s: %s" % [campo, ValoresModulos.como_texto(ValoresModulos.valor(_modulos, id, campo))])
			texto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			linha.add_child(texto)
			_botao(linha, "Tirar do NPC", "Apaga só este valor do NPC (Ctrl+Z traz de volta)",
				func() -> void: orfao_pedido.emit(id, campo))
	secao.add_child(_montar_livres(id))
	return secao


func _montar_campo(id: String, campo: Dictionary) -> Control:
	var caixa := VBoxContainer.new()
	var rotulo := _rotulo(campo["nome"])
	if campo.has("dica"):
		rotulo.tooltip_text = campo["dica"]
		rotulo.mouse_filter = Control.MOUSE_FILTER_PASS
	caixa.add_child(rotulo)
	var dica: String = campo.get("dica", "")
	var tipo: String = campo["tipo"]
	var controle: Control
	var linha := HBoxContainer.new()
	var chave := "%s/%s" % [id, campo["id"]]
	if _sorteaveis.has(chave):
		linha.add_child(_botao_de_trava(chave))
	var opcoes: Array = campo.get("opcoes", [])
	match tipo:
		"sim_nao":
			var lista := OptionButton.new()
			lista.fit_to_longest_item = false
			lista.add_item("(não definido)")
			lista.add_item("Sim")
			lista.add_item("Não")
			lista.item_selected.connect(func(i: int) -> void:
				valor_pedido.emit(id, campo["id"], null if i == 0 else i == 1))
			controle = lista
		"texto_longo", "lista":
			var texto := TextEdit.new()
			texto.custom_minimum_size = Vector2(0, ALTURA_DO_TEXTO)
			texto.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
			texto.placeholder_text = dica if tipo == "texto_longo" else (dica if not dica.is_empty() else "um item por linha")
			texto.text_changed.connect(func() -> void: valor_pedido.emit(id, campo["id"], _valor_do_texto(tipo, texto.text)))
			controle = texto
		_:
			var caixa_de_texto := LineEdit.new()
			caixa_de_texto.placeholder_text = dica
			if tipo == "numero":
				caixa_de_texto.placeholder_text = _faixa(campo) if dica.is_empty() else dica
				caixa_de_texto.tooltip_text = "Número" + (" (%s)" % _faixa(campo) if campo.has("minimo") or campo.has("maximo") else "")
			caixa_de_texto.text_changed.connect(func(t: String) -> void:
				valor_pedido.emit(id, campo["id"], _valor_do_texto(tipo, t)))
			controle = caixa_de_texto
	controle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	linha.add_child(controle)
	if not opcoes.is_empty() and tipo != "sim_nao":
		var ao_escolher := func(escolhida: String) -> void:
			if tipo == "lista":
				var itens: Array = _valor_do_texto("lista", controle.get("text"))
				itens.append(escolhida)
				valor_pedido.emit(id, campo["id"], itens)
			elif tipo == "numero":
				valor_pedido.emit(id, campo["id"], _valor_do_texto("numero", escolhida))
			else:
				valor_pedido.emit(id, campo["id"], escolhida)
		linha.add_child(_menu_de_ideias(opcoes, ao_escolher))
	caixa.add_child(linha)
	var erro := _rotulo("")
	erro.add_theme_color_override(&"font_color", COR_ERRO)
	erro.visible = false
	caixa.add_child(erro)
	_linhas.append({"id": id, "campo": campo["id"], "tipo": tipo, "controle": controle, "erro": erro})
	return caixa


func _botao_de_trava(chave: String) -> Button:
	var botao := Button.new()
	var ligada := _travados.has(chave)
	botao.toggle_mode = true
	botao.button_pressed = ligada
	botao.tooltip_text = "Travar: o sorteio não muda"
	if Engine.is_editor_hint():
		var tema: Theme = Engine.get_singleton(&"EditorInterface").get_editor_theme()
		botao.icon = tema.get_icon(&"Lock" if ligada else &"Unlock", &"EditorIcons")
	else:
		botao.text = "🔒" if ligada else "🔓"
	botao.toggled.connect(func(sim: bool) -> void: trava_pedida.emit(chave, sim))
	return botao


func _montar_livres(id: String) -> Control:
	var caixa := VBoxContainer.new()
	var livres := ValoresModulos.livres(_modulos, id)
	var titulo := _rotulo("Campos livres (só deste NPC)")
	titulo.modulate = Color(1, 1, 1, 0.7)
	caixa.add_child(titulo)
	for nome: String in livres:
		var cabecalho := HBoxContainer.new()
		caixa.add_child(cabecalho)
		var rotulo := _rotulo(nome)
		rotulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cabecalho.add_child(rotulo)
		_botao(cabecalho, "✕", "Tira este campo livre do NPC (Ctrl+Z traz de volta)",
			func() -> void: livre_pedido.emit(id, nome, ""))
		var texto := LineEdit.new()
		texto.text = str(livres[nome])
		texto.text_changed.connect(func(t: String) -> void: livre_pedido.emit(id, nome, t))
		caixa.add_child(texto)
		_linhas.append({"id": id, "campo": "livre:" + nome, "tipo": "livre", "controle": texto, "erro": _rotulo("")})
	var novo := HFlowContainer.new()
	caixa.add_child(novo)
	var nome_novo := LineEdit.new()
	nome_novo.placeholder_text = "novo campo livre"
	nome_novo.custom_minimum_size.x = 100
	nome_novo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	novo.add_child(nome_novo)
	var texto_novo := LineEdit.new()
	texto_novo.placeholder_text = "texto"
	texto_novo.custom_minimum_size.x = 100
	texto_novo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	novo.add_child(texto_novo)
	var acrescentar := func() -> void: livre_pedido.emit(id, nome_novo.text, texto_novo.text)
	texto_novo.text_submitted.connect(func(_t: String) -> void: acrescentar.call())
	_botao(novo, "Acrescentar", "Um campo que o módulo não previa, só neste NPC", acrescentar)
	return caixa


## Módulo que não se edita: mostra o que há, sem mexer.
func _so_leitura(id: String) -> Control:
	var caixa := VBoxContainer.new()
	var m: Variant = _modulos[id]
	var linhas := PackedStringArray()
	if m is Dictionary:
		for parte: Variant in m:
			var conteudo: Variant = m[parte]
			if conteudo is Dictionary:
				for chave: Variant in conteudo:
					linhas.append("%s: %s" % [chave, ValoresModulos.como_texto(conteudo[chave], 160)])
			else:
				linhas.append("%s: %s" % [parte, ValoresModulos.como_texto(conteudo, 160)])
	else:
		linhas.append(ValoresModulos.como_texto(m, 300))
	if linhas.size() > 40:
		linhas = linhas.slice(0, 40) + PackedStringArray(["..."])
	caixa.add_child(_rotulo("\n".join(linhas)))
	return caixa


func _sincronizar() -> void:
	var avisos := ValoresModulos.conferir(_modulos, _definicoes)
	_avisos.visible = not avisos.is_empty()
	_avisos.text = "\n".join(avisos)
	for linha: Dictionary in _linhas:
		var id: String = linha["id"]
		var campo: String = linha["campo"]
		var tipo: String = linha["tipo"]
		var controle: Control = linha["controle"]
		if tipo == "livre":
			var texto := str(ValoresModulos.livres(_modulos, id).get(campo.trim_prefix("livre:"), ""))
			if (controle as LineEdit).text != texto:
				(controle as LineEdit).text = texto
			continue
		var valor: Variant = ValoresModulos.valor(_modulos, id, campo)
		_colocar_valor(controle, tipo, valor)
		var erro := ""
		var definicao := _definicao(id)
		if definicao != null and not valor in [null, ""]:
			erro = definicao.erro_do_valor(campo, valor)
		_mostrar_erro(linha["erro"], erro)


func _colocar_valor(controle: Control, tipo: String, valor: Variant) -> void:
	match tipo:
		"sim_nao":
			var lista := controle as OptionButton
			var indice := 0 if not valor is bool else (1 if valor else 2)
			if lista.selected != indice:
				lista.select(indice)
		"lista":
			var texto := controle as TextEdit
			if valor is Array:
				if _valor_do_texto("lista", texto.text) != valor:
					texto.text = "\n".join(PackedStringArray(valor))
			elif texto.text != ValoresModulos.como_texto(valor) and valor != null:
				texto.text = ValoresModulos.como_texto(valor)
			elif valor == null and not texto.text.is_empty():
				texto.text = ""
		"texto_longo":
			var texto := controle as TextEdit
			var novo := "" if valor == null else ValoresModulos.como_texto(valor, 100000)
			if texto.text != novo:
				texto.text = novo
		"numero":
			var caixa := controle as LineEdit
			if valor == null:
				# Texto que não é número não vai para a receita: não apagar o que a pessoa está digitando.
				if ValoresModulos.numero_de_texto(caixa.text) != null:
					caixa.text = ""
			elif ValoresModulos.numero_de_texto(caixa.text) != valor:
				caixa.text = ValoresModulos.como_texto(valor)
		_:
			var caixa := controle as LineEdit
			var novo := "" if valor == null else ValoresModulos.como_texto(valor, 100000)
			if caixa.text != novo:
				caixa.text = novo


## O que a pessoa digitou, na forma que a receita guarda. Número que não é número vira o próprio texto
## (a receita recusa, e a tela mostra o motivo); vazio vira null, que limpa o campo.
func _valor_do_texto(tipo: String, texto: String) -> Variant:
	match tipo:
		"numero":
			if texto.strip_edges().is_empty():
				return null
			var numero: Variant = ValoresModulos.numero_de_texto(texto)
			return texto if numero == null else numero
		"lista":
			var itens: Array = []
			for linha: String in texto.split("\n"):
				if not linha.strip_edges().is_empty():
					itens.append(linha.strip_edges())
			return itens
	return texto


func _faixa(campo: Dictionary) -> String:
	if campo.has("minimo") and campo.has("maximo"):
		return "de %s a %s" % [campo["minimo"], campo["maximo"]]
	if campo.has("minimo"):
		return "a partir de %s" % campo["minimo"]
	if campo.has("maximo"):
		return "até %s" % campo["maximo"]
	return "número"


func _menu_de_ideias(opcoes: Array, escolher: Callable) -> MenuButton:
	var menu := MenuButton.new()
	menu.text = "Ideias"
	menu.tooltip_text = "Sugestões do módulo. Você pode escrever qualquer outra coisa"
	var popup := menu.get_popup()
	for i: int in opcoes.size():
		popup.add_item(_curto(str(opcoes[i])), i)
	popup.id_pressed.connect(func(i: int) -> void: escolher.call(str(opcoes[i])))
	return menu


func _mostrar_erro(rotulo: Label, erro: String) -> void:
	rotulo.text = erro
	rotulo.visible = not erro.is_empty()


func _curto(texto: String) -> String:
	texto = texto.replace("\n", " ")
	return texto if texto.length() <= LETRAS_NO_MENU else texto.left(LETRAS_NO_MENU) + "..."


func _aviso(texto: String) -> Label:
	var rotulo := _rotulo(texto)
	rotulo.add_theme_color_override(&"font_color", COR_AVISO)
	return rotulo


## Label comum, sem BBCode, que quebra a linha em vez de alargar a coluna.
func _rotulo(texto: String) -> Label:
	var rotulo := Label.new()
	rotulo.text = texto
	rotulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rotulo.custom_minimum_size.x = 60
	return rotulo


func _botao(pai: Control, texto: String, dica: String, acao: Callable) -> Button:
	var botao := Button.new()
	botao.text = texto
	botao.tooltip_text = dica
	botao.pressed.connect(acao)
	pai.add_child(botao)
	return botao
