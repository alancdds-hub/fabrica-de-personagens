@tool
extends VBoxContainer
## Aba "Lote": gera muitos NPCs (ou variações do NPC da tela), mostra em miniaturas, filtra, marca os
## bons e salva as receitas marcadas. A geração é do núcleo (nucleo/lote.gd); aqui fica só a tela.
##
## Faz um NPC por vez e cede um quadro entre os modelos lidos, para o editor não travar.

## Pediram para levar um NPC da lista para a edição. "caminho" vem preenchido se ele já foi salvo.
signal abrir_pedido(receita: ReceitaNpc, caminho: String)
## Acabou de gerar (ou foi cancelado).
signal terminou

const Configuracao := preload("../nucleo/configuracao.gd")
const PerfilDeBase := preload("../nucleo/perfil_de_base.gd")
const PerfilDeSorteio := preload("../nucleo/perfil_de_sorteio.gd")
const Regiao := preload("../nucleo/regiao.gd")
const ReceitaNpc := preload("../nucleo/receita_npc.gd")
const Montador := preload("../nucleo/montador.gd")
const CatalogoPecas := preload("../nucleo/catalogo_pecas.gd")
const Sorteador := preload("../nucleo/sorteador.gd")
const Lote := preload("../nucleo/lote.gd")
const Etiquetas := preload("../nucleo/etiquetas.gd")
const TravaCrianca := preload("../nucleo/trava_crianca.gd")
const EstudioFotos := preload("estudio_fotos.gd")
const AssarPainel := preload("assar_painel.gd")

const QUANTIDADE_PADRAO := 20
const TAMANHO_NA_LISTA := Vector2i(99, 176)
## Uma linha de miniaturas com o nome e a profissão; numa janela baixa, a aba rola.
const ALTURA_DA_LISTA := 230
## Tamanho máximo das texturas nas miniaturas: a memória cai cerca de 16 vezes.
const TEXTURA_DA_MINIATURA := 512
const COR_MARCADO := Color(0.30, 0.55, 0.25, 0.55)
const SEXOS: Array[String] = ["", "f", "m"]

## Onde "Salvar marcados" grava. Vazio = a pasta de receitas do projeto.
var pasta_receitas := ""

## () -> ReceitaNpc do NPC da tela, ou null.
var _obter_receita: Callable
## Um por base, só das miniaturas: a prévia tem os dela, com as texturas inteiras.
var _montadores: Dictionary[String, Montador] = {}
var _bases: Array[PerfilDeBase] = []
var _perfis: Array[PerfilDeSorteio] = []
var _regioes: Array[Regiao] = []
## {receita: ReceitaNpc, miniatura: Texture2D, marcado: bool, caminho: String}
var _itens: Array[Dictionary] = []
var _ocupado := false
var _cancelar := false
var _sorte := RandomNumberGenerator.new()
var _resumo := ""
var _estudio: EstudioFotos

## A fileira de controles de cima (quantidade, sexo, perfil...). Quem usa a lista com outro jeito de gerar
## (a aba Família) esconde esta fileira.
var _controles: HFlowContainer
var _quantidade: SpinBox
var _sexo: OptionButton
var _perfil: OptionButton
var _regiao: OptionButton
var _etiquetas: LineEdit
var _semente: LineEdit
var _crianca: CheckBox
var _manter_travas: CheckBox
var _botao_gerar: Button
var _botao_variar: Button
var _andamento: HBoxContainer
var _barra: ProgressBar
var _filtro_sexo: OptionButton
var _filtro_traje: OptionButton
var _filtro_cabelo: OptionButton
var _filtro_texto: LineEdit
var _so_marcados: CheckBox
var _lista: ItemList
var _botao_salvar: Button
var _botao_assar: Button
## A barra de assar (progresso, cancelar e o que não passou).
var assar: AssarPainel
var _situacao: Label
var _dialogo: ConfirmationDialog
var _ao_confirmar := Callable()


func _init() -> void:
	name = "Lote"
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_sorte.randomize()
	_montar_tela()
	_estudio = EstudioFotos.new()
	add_child(_estudio, false, Node.INTERNAL_MODE_BACK)
	_dialogo = ConfirmationDialog.new()
	_dialogo.title = "Marcados não salvos"
	_dialogo.ok_button_text = "Gerar mesmo assim"
	_dialogo.confirmed.connect(func() -> void: _ao_confirmar.call())
	add_child(_dialogo, false, Node.INTERNAL_MODE_BACK)


func configurar(obter_receita: Callable, bases: Array[PerfilDeBase], perfis: Array[PerfilDeSorteio],
		regioes: Array[Regiao]) -> void:
	_obter_receita = obter_receita
	_bases = bases
	_perfis = perfis
	_regioes = regioes
	_perfil.clear()
	_perfil.add_item("Qualquer perfil")
	for perfil_npc: PerfilDeSorteio in perfis:
		_perfil.add_item(perfil_npc.nome)
	_regiao.clear()
	_regiao.add_item("(sem região)")
	for regiao: Regiao in regioes:
		_regiao.add_item(regiao.nome)
	var ha_infantis := bases.any(func(base: PerfilDeBase) -> bool: return _montador(base).catalogo.tem_infantis())
	_crianca.disabled = not ha_infantis
	_crianca.tooltip_text = "Um lote só de crianças, com roupa infantil completa, sem perfil nem etiquetas. Por enquanto elas são da base do VRoid, só para teste" if ha_infantis \
		else TravaCrianca.EXPLICACAO


func gerando() -> bool:
	return _ocupado


func itens() -> Array[Dictionary]:
	return _itens


## Gera um lote com o que está nos controles.
func gerar() -> void:
	if _ocupado or not _obter_receita.is_valid():
		return
	_antes_de_trocar(func() -> void:
		var semente: Variant = _ler_semente()
		if semente == null:
			return
		var criancas := _crianca.button_pressed and not _crianca.disabled
		var perfil_npc: PerfilDeSorteio = null if _perfil.selected <= 0 or criancas else _perfis[_perfil.selected - 1]
		var pedido := {
			"quantidade": int(_quantidade.value),
			"semente": semente,
			"sexo": SEXOS[_sexo.selected],
			"perfil": "" if perfil_npc == null else perfil_npc.id,
			"classe": "" if perfil_npc == null else perfil_npc.classe,
			"regiao": "" if _regiao.selected <= 0 else _regioes[_regiao.selected - 1].id,
			"etiquetas": [] if criancas else Array(Etiquetas.separar(_etiquetas.text)),
		}
		if criancas:
			pedido["idade"] = TravaCrianca.IDADE
		if _manter_travas.button_pressed:
			pedido["modelo"] = _obter_receita.call()
		var lote := Lote.new()
		if not lote.iniciar(pedido):
			_dizer(lote.erro)
			return
		_rodar(lote, "Lote com a semente %d" % semente))


## Gera variações vizinhas do NPC da tela, na quantidade pedida.
func variar() -> void:
	if _ocupado or not _obter_receita.is_valid():
		return
	_antes_de_trocar(func() -> void:
		var semente: Variant = _ler_semente()
		var receita: ReceitaNpc = _obter_receita.call()
		if semente == null or receita == null:
			return
		var lote := Lote.new()
		if not lote.iniciar_variacoes(receita, int(_quantidade.value), semente):
			_dizer(lote.erro)
			return
		var nome: String = receita.ficha.get("nome", "")
		_rodar(lote, "Variações de %s com a semente %d" % [nome if not nome.is_empty() else "NPC da tela", semente]))


## Esconde (ou mostra) a fileira de controles de geração. A lista, os filtros e o salvar continuam.
func esconder_controles(esconder: bool = true) -> void:
	_controles.visible = not esconder


## Roda um lote já preparado por quem chama (veja nucleo/lote.gd), no lugar de gerar o da tela. Pergunta antes
## se houver marcados sem salvar. "resumo" é o começo da frase de situação.
func gerar_com(lote: Lote, resumo: String) -> void:
	if _ocupado:
		return
	_antes_de_trocar(func() -> void: _rodar(lote, resumo))


## A miniatura de um NPC, ou null (sem janela ou sem modelo). Só ela é feita: nada entra na lista.
func miniatura_de(npc: ReceitaNpc) -> Texture2D:
	return await _fotografar(npc)


## Para depois do NPC que está sendo feito; os prontos ficam.
func cancelar() -> void:
	_cancelar = true


func marcar(indice: int, marcado: bool) -> void:
	_itens[indice]["marcado"] = marcado
	for i: int in _lista.item_count:
		if _lista.get_item_metadata(i) == indice:
			if _so_marcados.button_pressed and not marcado:
				_lista.remove_item(i)
			else:
				_pintar_item(i)
			break
	_atualizar_situacao()


## Marca (ou desmarca) tudo o que o filtro está mostrando.
func marcar_visiveis(marcado: bool) -> void:
	for i: int in _lista.item_count:
		_itens[_lista.get_item_metadata(i)]["marcado"] = marcado
	_refazer_lista()


## Grava as receitas marcadas que ainda não foram salvas. Devolve os caminhos.
func salvar_marcados() -> PackedStringArray:
	var indices: Array[int] = []
	var receitas: Array[ReceitaNpc] = []
	for i: int in _itens.size():
		if _itens[i]["marcado"] and _itens[i]["caminho"].is_empty():
			indices.append(i)
			receitas.append(_itens[i]["receita"])
	if receitas.is_empty():
		_dizer("Nada a salvar: clique nas miniaturas para marcar")
		return PackedStringArray()
	var pasta := pasta_receitas if not pasta_receitas.is_empty() else Configuracao.pasta_receitas()
	var gravado := Lote.salvar(receitas, pasta)
	var caminhos: PackedStringArray = gravado["caminhos"]
	for i: int in caminhos.size():
		_itens[indices[i]]["caminho"] = caminhos[i]
	_refazer_lista()
	if not gravado["erro"].is_empty():
		_dizer(gravado["erro"])
	else:
		_dizer("%d receitas salvas em %s" % [caminhos.size(), ProjectSettings.globalize_path(pasta)])
	return caminhos


## Assa os marcados para o jogo. Os que ainda não têm receita gravada são salvos antes: é ao salvar que o NPC ganha o id.
func assar_marcados() -> Array:
	if _ocupado:
		return []
	var marcados := _itens.filter(func(item: Dictionary) -> bool: return item["marcado"])
	if marcados.is_empty():
		_dizer("Nada a assar: clique nas miniaturas para marcar")
		return []
	if marcados.any(func(item: Dictionary) -> bool: return item["caminho"].is_empty()):
		salvar_marcados()
		if marcados.any(func(item: Dictionary) -> bool: return item["caminho"].is_empty()):
			return []
	# Como está no arquivo: o NPC pode ter sido mudado na aba NPC depois do lote.
	var receitas: Array = marcados.map(func(item: Dictionary) -> ReceitaNpc:
		var do_arquivo := ReceitaNpc.carregar(item["caminho"]) as ReceitaNpc
		return do_arquivo if do_arquivo != null else item["receita"])
	_travar_botoes(true)
	_dizer("Assando os marcados...")
	var feitos: Array = await assar.assar(receitas, _estudio)
	_travar_botoes(false)
	_dizer(AssarPainel.resumo(feitos, receitas.size(), assar.pasta_npcs if not assar.pasta_npcs.is_empty() else Configuracao.pasta_npcs()))
	return feitos


func _travar_botoes(ocupado: bool) -> void:
	_ocupado = ocupado
	for botao: Button in [_botao_gerar, _botao_variar, _botao_salvar, _botao_assar]:
		botao.disabled = ocupado


func abrir(indice: int) -> void:
	var item := _itens[indice]
	abrir_pedido.emit(item["receita"], item["caminho"])


func _rodar(lote: Lote, resumo: String) -> void:
	_cancelar = false
	_resumo = resumo
	_itens.clear()
	_refazer_filtro_de_cabelo()
	_refazer_lista()
	_travar_botoes(true)
	_andamento.visible = true
	_barra.max_value = maxi(lote.pedidos(), 1)
	_barra.value = 0
	var falharam := 0
	while not _cancelar:
		var npc := lote.proximo()
		if npc == null:
			break
		var miniatura := await _fotografar(npc)
		if miniatura == null and DisplayServer.get_name() != "headless":
			falharam += 1
		_itens.append({"receita": npc, "miniatura": miniatura, "marcado": false, "caminho": ""})
		if _passa(_itens.size() - 1):
			_por_na_lista(_itens.size() - 1)
		_barra.value = lote.feitos()
		_dizer("Gerando %d de %d..." % [lote.feitos(), lote.pedidos()])
		await get_tree().process_frame
	_estudio.limpar()
	_travar_botoes(false)
	_andamento.visible = false
	_refazer_filtro_de_cabelo()
	if _cancelar:
		_resumo += " (cancelado)"
	elif _itens.size() < lote.pedidos():
		_resumo += " (não há mais NPCs diferentes: saíram %d de %d)" % [_itens.size(), lote.pedidos()]
	if falharam > 0:
		_resumo += " (%d sem miniatura)" % falharam
	_atualizar_situacao()
	terminou.emit()


func _fotografar(npc: ReceitaNpc) -> Texture2D:
	var base: PerfilDeBase = null
	for perfil: PerfilDeBase in _bases:
		if perfil.id == npc.base:
			base = perfil
	if base == null:
		return null
	var montador := _montador(base)
	while montador.preparar_um(npc):
		await get_tree().process_frame
	if DisplayServer.get_name() == "headless":
		return null
	var personagem := montador.montar(npc)
	if personagem == null:
		return null
	var foto: Image = await _estudio.foto_miniatura(personagem, base, npc, montador.itens)
	return null if foto == null else ImageTexture.create_from_image(foto)


func _montador(base: PerfilDeBase) -> Montador:
	if not _montadores.has(base.id):
		var novo := Montador.new(CatalogoPecas.new(base, Configuracao.pasta_personagens()))
		novo.lado_maximo_textura = TEXTURA_DA_MINIATURA
		_montadores[base.id] = novo
	return _montadores[base.id]


## Gerar de novo apaga a lista: com marcado sem salvar, pergunta antes.
func _antes_de_trocar(acao: Callable) -> void:
	var sem_salvar := 0
	for item: Dictionary in _itens:
		sem_salvar += int(item["marcado"] and item["caminho"].is_empty())
	if sem_salvar == 0:
		acao.call()
		return
	_ao_confirmar = acao
	_dialogo.dialog_text = "Há %d NPCs marcados e não salvos. Gerar de novo apaga a lista." % sem_salvar
	_dialogo.popup_centered()


## A semente digitada, uma nova se o campo estiver vazio, ou null (com aviso) se não for número.
func _ler_semente() -> Variant:
	var texto := _semente.text.strip_edges()
	if texto.is_empty():
		return _sorte.randi()
	if not texto.is_valid_int():
		_dizer("A semente é um número inteiro, ou fica vazia para sortear uma")
		return null
	return clampi(texto.to_int(), 0, Sorteador.SEMENTE_MAXIMA)


func _filtro() -> Dictionary:
	return {
		"sexo": SEXOS[_filtro_sexo.selected],
		"traje": "" if _filtro_traje.selected <= 0 else _filtro_traje.get_item_text(_filtro_traje.selected),
		"cabelo": "" if _filtro_cabelo.selected <= 0 else _filtro_cabelo.get_item_text(_filtro_cabelo.selected),
		"texto": _filtro_texto.text,
	}


func _passa(indice: int) -> bool:
	var item := _itens[indice]
	if _so_marcados.button_pressed and not item["marcado"]:
		return false
	return Lote.passa((item["receita"] as ReceitaNpc).para_dicionario(), _filtro())


func _refazer_lista() -> void:
	_lista.clear()
	for i: int in _itens.size():
		if _passa(i):
			_por_na_lista(i)
	_atualizar_situacao()


## Os cabelos que saíram neste lote; a escolha continua se ainda existir.
func _refazer_filtro_de_cabelo() -> void:
	var antes := _filtro_cabelo.get_item_text(_filtro_cabelo.selected) if _filtro_cabelo.selected > 0 else ""
	var ids := {}
	for item: Dictionary in _itens:
		var id: String = (item["receita"] as ReceitaNpc).pecas.get("cabelo", "")
		if not id.is_empty():
			ids[id] = true
	var ordenados := ids.keys()
	ordenados.sort()
	_filtro_cabelo.clear()
	_filtro_cabelo.add_item("Todo cabelo")
	for id: String in ordenados:
		_filtro_cabelo.add_item(id)
		if id == antes:
			_filtro_cabelo.select(_filtro_cabelo.item_count - 1)
	# A escolha que sumiu deixaria a lista filtrada por um cabelo que não está mais nela.
	if not antes.is_empty() and not ids.has(antes):
		_filtro_cabelo.select(0)
		_refazer_lista()


func _por_na_lista(indice: int) -> void:
	var i := _lista.add_item("", _itens[indice]["miniatura"])
	_lista.set_item_metadata(i, indice)
	_pintar_item(i)


func _pintar_item(i: int) -> void:
	var item := _itens[_lista.get_item_metadata(i)]
	var r: ReceitaNpc = item["receita"]
	var nome: String = r.ficha.get("nome", "")
	if nome.is_empty():
		nome = "semente %d" % r.semente
	var sinal := "✔ " if not item["caminho"].is_empty() else ("★ " if item["marcado"] else "")
	_lista.set_item_text(i, "%s%s\n%s" % [sinal, nome, r.ficha.get("profissao", "")])
	_lista.set_item_custom_bg_color(i, COR_MARCADO if item["marcado"] else Color(0, 0, 0, 0))
	_lista.set_item_tooltip(i, "%s, %s\n\"%s\"\n%s\nsemente %d" % [nome, r.ficha.get("profissao", ""),
		r.ficha.get("frase", ""), ", ".join(PackedStringArray(r.pecas.values())), r.semente])


func _atualizar_situacao() -> void:
	if _ocupado:
		return
	if _itens.is_empty():
		_dizer(_resumo)
		return
	var marcados := 0
	for item: Dictionary in _itens:
		marcados += int(item["marcado"])
	_dizer("%s. %d NPCs, %d à vista, marcados: %d." % [_resumo, _itens.size(), _lista.item_count, marcados])


func _dizer(texto: String) -> void:
	_situacao.text = texto


func _montar_tela() -> void:
	var rolagem := ScrollContainer.new()
	rolagem.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(rolagem)
	var tudo := VBoxContainer.new()
	tudo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tudo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rolagem.add_child(tudo)

	# Sem rótulos na frente: a área é estreita com os painéis do editor abertos.
	var controles := HFlowContainer.new()
	_controles = controles
	tudo.add_child(controles)
	_quantidade = SpinBox.new()
	_quantidade.min_value = 1
	_quantidade.max_value = Lote.QUANTIDADE_MAXIMA
	_quantidade.value = QUANTIDADE_PADRAO
	_quantidade.suffix = "NPCs"
	_quantidade.tooltip_text = "Quantos gerar"
	_quantidade.custom_minimum_size.x = 130
	controles.add_child(_quantidade)
	_sexo = _opcoes(controles, ["Os dois sexos", "Feminino", "Masculino"])
	_perfil = _opcoes(controles, [])
	_perfil.tooltip_text = "Perfil dos NPCs do lote"
	_regiao = _opcoes(controles, [])
	_regiao.tooltip_text = "Região do lote: as cores"
	_etiquetas = LineEdit.new()
	_etiquetas.placeholder_text = "etiquetas"
	_etiquetas.tooltip_text = "Personalidade e fama de todos do lote, separadas por vírgula: humilde, procurado... " \
		+ "As da aba Ficha pesam no sorteio; outras ficam só anotadas"
	_etiquetas.custom_minimum_size.x = 120
	controles.add_child(_etiquetas)
	_semente = LineEdit.new()
	_semente.placeholder_text = "semente"
	_semente.tooltip_text = "Vazia: um lote novo. Com um número: repete o mesmo lote"
	_semente.custom_minimum_size.x = 120
	controles.add_child(_semente)
	_crianca = CheckBox.new()
	_crianca.text = "Crianças"
	_crianca.toggled.connect(func(ligada: bool) -> void:
		_perfil.disabled = ligada
		_etiquetas.editable = not ligada)
	controles.add_child(_crianca)
	_manter_travas = CheckBox.new()
	_manter_travas.text = "Manter o travado"
	_manter_travas.button_pressed = true
	_manter_travas.tooltip_text = "As cores, os itens e o emblema travados no NPC da tela valem para todos; as peças, para o mesmo sexo"
	controles.add_child(_manter_travas)
	_botao_gerar = _botao(controles, "Gerar lote", "Gera NPCs novos com as opções acima", gerar)
	_botao_variar = _botao(controles, "Variações do NPC da tela",
		"NPCs parecidos com o da aba NPC: muda uma ou duas coisas e respeita as travas", variar)

	_andamento = HBoxContainer.new()
	_andamento.visible = false
	tudo.add_child(_andamento)
	_barra = ProgressBar.new()
	_barra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_barra.show_percentage = false
	_andamento.add_child(_barra)
	_botao(_andamento, "Cancelar", "Para de gerar; os prontos ficam", cancelar)

	var filtros := HFlowContainer.new()
	tudo.add_child(filtros)
	_filtro_sexo = _opcoes(filtros, ["Mostrar: todos", "Feminino", "Masculino"])
	_filtro_traje = _opcoes(filtros, ["Todo traje", "conjunto", "vestido", "cima e baixo"])
	_filtro_cabelo = _opcoes(filtros, ["Todo cabelo"])
	for lista: OptionButton in [_filtro_sexo, _filtro_traje, _filtro_cabelo]:
		lista.item_selected.connect(func(_i: int) -> void: _refazer_lista())
	_filtro_texto = LineEdit.new()
	_filtro_texto.placeholder_text = "Buscar..."
	_filtro_texto.tooltip_text = "Nome, profissão, frase ou id de peça"
	_filtro_texto.custom_minimum_size.x = 130
	_filtro_texto.clear_button_enabled = true
	_filtro_texto.text_changed.connect(func(_t: String) -> void: _refazer_lista())
	filtros.add_child(_filtro_texto)
	_so_marcados = CheckBox.new()
	_so_marcados.text = "Só marcados"
	_so_marcados.toggled.connect(func(_l: bool) -> void: _refazer_lista())
	filtros.add_child(_so_marcados)

	_lista = ItemList.new()
	_lista.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lista.custom_minimum_size.y = ALTURA_DA_LISTA
	_lista.max_columns = 0
	_lista.icon_mode = ItemList.ICON_MODE_TOP
	_lista.fixed_icon_size = TAMANHO_NA_LISTA
	_lista.fixed_column_width = TAMANHO_NA_LISTA.x + 10
	_lista.same_column_width = true
	_lista.max_text_lines = 2
	_lista.allow_rmb_select = true
	# Dois cliques marcam e desmarcam antes de abrir: a marca fica como estava.
	_lista.item_clicked.connect(func(i: int, _onde: Vector2, botao: int) -> void:
		var indice: int = _lista.get_item_metadata(i)
		if botao == MOUSE_BUTTON_LEFT:
			marcar(indice, not _itens[indice]["marcado"])
		elif botao == MOUSE_BUTTON_RIGHT:
			abrir(indice))
	_lista.item_activated.connect(func(i: int) -> void: abrir(_lista.get_item_metadata(i)))
	tudo.add_child(_lista)

	_situacao = Label.new()
	_situacao.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_situacao.text = "Clique marca; duplo clique ou botão direito abre na aba NPC."
	tudo.add_child(_situacao)
	assar = AssarPainel.new()
	tudo.add_child(assar)
	var acoes := HFlowContainer.new()
	tudo.add_child(acoes)
	_botao(acoes, "Marcar todos", "Marca tudo o que o filtro mostra", marcar_visiveis.bind(true))
	_botao(acoes, "Desmarcar", "Desmarca tudo o que o filtro mostra", marcar_visiveis.bind(false))
	_botao(acoes, "Abrir", "Leva o NPC selecionado para a aba NPC", func() -> void:
		for i: int in _lista.get_selected_items():
			abrir(_lista.get_item_metadata(i)))
	_botao_salvar = _botao(acoes, "Salvar marcados", "Grava uma receita para cada marcado, sem sobrescrever",
		func() -> void: salvar_marcados())
	_botao_assar = _botao(acoes, "Assar marcados", "Faz de cada marcado o NPC pronto para o jogo (salva antes a receita que falta)",
		func() -> void: assar_marcados())


func _opcoes(pai: Control, textos: Array) -> OptionButton:
	var lista := OptionButton.new()
	for texto: String in textos:
		lista.add_item(texto)
	pai.add_child(lista)
	return lista


func _botao(pai: Control, texto: String, dica: String, acao: Callable) -> Button:
	var botao := Button.new()
	botao.text = texto
	botao.tooltip_text = dica
	botao.pressed.connect(acao)
	pai.add_child(botao)
	return botao
