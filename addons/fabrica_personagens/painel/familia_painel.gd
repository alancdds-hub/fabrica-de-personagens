@tool
extends VBoxContainer
## Aba "Família": escolhe os dois pais (o NPC da tela, um favorito ou um arquivo), gera filhos que herdam a
## aparência deles e deixa salvar os escolhidos. O cruzamento é do núcleo (nucleo/familia.gd); a lista, os
## filtros e o salvar são os da aba Lote, que fica dentro desta com os controles de geração escondidos.

## Pediram para levar um filho para a edição (como na aba Lote).
signal abrir_pedido(receita: ReceitaNpc, caminho: String)

const Configuracao := preload("../nucleo/configuracao.gd")
const PerfilDeBase := preload("../nucleo/perfil_de_base.gd")
const PerfilDeSorteio := preload("../nucleo/perfil_de_sorteio.gd")
const Regiao := preload("../nucleo/regiao.gd")
const ReceitaNpc := preload("../nucleo/receita_npc.gd")
const Sorteador := preload("../nucleo/sorteador.gd")
const Lote := preload("../nucleo/lote.gd")
const TravaCrianca := preload("../nucleo/trava_crianca.gd")
const LotePainel := preload("lote_painel.gd")

const QUANTIDADE_PADRAO := 6
const SEXOS: Array[String] = ["", "f", "m"]
const LARGURA_DA_FOTO := 90
const ALTURA_DA_FOTO := 160

## Onde "Salvar marcados" grava. Vazio = a pasta de receitas do projeto.
var pasta_receitas := "":
	set(valor):
		pasta_receitas = valor
		if lista != null:
			lista.pasta_receitas = valor
## A lista de filhos (a aba Lote por dentro).
var lista: LotePainel

## () -> ReceitaNpc do NPC da tela, ou null.
var _obter_receita: Callable
## () -> Array[Dictionary] dos favoritos: {"dna", "receita"}, o mais novo primeiro.
var _obter_favoritos: Callable
## () -> Array dos módulos que o projeto tem.
var _obter_definicoes: Callable
## () -> bool: alguma base tem peça infantil?
var _ha_pecas_infantis: Callable
var _bases: Array[PerfilDeBase] = []
var _perfis: Array[PerfilDeSorteio] = []
var _regioes: Array[Regiao] = []
var _pais: Array = [null, null]
var _origens: Array[String] = ["", ""]
var _sorte := RandomNumberGenerator.new()
var _favoritos: Array[Dictionary] = []

var _titulos: Array[Label] = []
var _fotos: Array[TextureRect] = []
var _descricoes: Array[Label] = []
var _escolher_favorito: Array[OptionButton] = []
var _quantidade: SpinBox
var _sexo: OptionButton
var _perfil: OptionButton
var _regiao: OptionButton
var _semente: LineEdit
var _manter_travas: CheckBox
var _crianca: CheckBox
var _aviso_crianca: Label
var _botao_gerar: Button
var _situacao: Label
var _dialogo_arquivo: FileDialog
var _lado_do_arquivo := 0


func _init() -> void:
	name = "Família"
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_sorte.randomize()
	_montar_tela()
	_dialogo_arquivo = FileDialog.new()
	_dialogo_arquivo.access = FileDialog.ACCESS_FILESYSTEM
	_dialogo_arquivo.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_dialogo_arquivo.title = "Escolher um NPC salvo como pai ou mãe"
	_dialogo_arquivo.add_filter("*." + ReceitaNpc.EXTENSAO, "Receita de NPC")
	_dialogo_arquivo.file_selected.connect(func(caminho: String) -> void: escolher_arquivo(_lado_do_arquivo, caminho))
	add_child(_dialogo_arquivo, false, Node.INTERNAL_MODE_BACK)
	visibility_changed.connect(func() -> void:
		if is_visible_in_tree():
			atualizar())


func configurar(obter_receita: Callable, obter_favoritos: Callable, obter_definicoes: Callable,
		ha_pecas_infantis: Callable, bases: Array[PerfilDeBase], perfis: Array[PerfilDeSorteio],
		regioes: Array[Regiao]) -> void:
	_obter_receita = obter_receita
	_obter_favoritos = obter_favoritos
	_obter_definicoes = obter_definicoes
	_ha_pecas_infantis = ha_pecas_infantis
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
	lista.configurar(obter_receita, bases, perfis, regioes)
	atualizar()


## Relê o que muda fora daqui: os favoritos e se já há peça infantil.
func atualizar() -> void:
	if not _obter_favoritos.is_valid():
		return
	_favoritos.assign(_obter_favoritos.call())
	for lado: int in 2:
		var caixa := _escolher_favorito[lado]
		caixa.clear()
		caixa.add_item("Favorito..." if not _favoritos.is_empty() else "(sem favoritos)")
		caixa.disabled = _favoritos.is_empty()
		for item: Dictionary in _favoritos:
			var r: Dictionary = item["receita"]
			caixa.add_item("%s · %s" % [str(r.get("ficha", {}).get("nome", "")).strip_edges().left(24)
				if not str(r.get("ficha", {}).get("nome", "")).is_empty() else "semente %d" % int(r.get("semente", 0)),
				str(r.get("sexo", "")).to_upper()])
		caixa.select(0)
	var ha_infantis: bool = _ha_pecas_infantis.is_valid() and _ha_pecas_infantis.call()
	_crianca.disabled = not ha_infantis
	_aviso_crianca.visible = not ha_infantis
	if not ha_infantis:
		_crianca.set_pressed_no_signal(false)
	_perfil.disabled = _crianca.button_pressed


func pai(lado: int) -> ReceitaNpc:
	return _pais[lado]


## Põe o NPC como pai ou mãe (0 ou 1). "origem" é o que aparece na tela: "NPC da tela", "favorito"...
## Devolve por que não deu, ou "".
func definir_pai(lado: int, receita: ReceitaNpc, origem: String) -> String:
	if receita == null:
		return "Não achei esse NPC"
	if receita.e_crianca():
		return _dizer("Criança não pode ser pai nem mãe")
	var base := _base_de(receita.base)
	if base == null:
		return _dizer("Esse NPC usa a base \"%s\", que não está instalada" % receita.base)
	_pais[lado] = ReceitaNpc.de_dicionario(receita.para_dicionario())
	_origens[lado] = origem
	var nome := str(receita.ficha.get("nome", "")).strip_edges()
	_titulos[lado].text = "%s: %s" % [["Pai ou mãe 1", "Pai ou mãe 2"][lado], nome if not nome.is_empty() else "sem nome"]
	var partes := PackedStringArray([origem, "feminino" if base.sexo == "f" else "masculino"])
	if receita.id.is_empty():
		partes.append("ainda não salvo: os filhos não ficam ligados a ele")
	_descricoes[lado].text = " · ".join(partes)
	_fotos[lado].texture = null
	_pintar_foto(lado)
	_dizer("")
	return ""


func escolher_da_tela(lado: int) -> String:
	if not _obter_receita.is_valid() or _obter_receita.call() == null:
		return _dizer("Não há NPC na tela")
	return definir_pai(lado, _obter_receita.call(), "NPC da tela")


func escolher_favorito(lado: int, indice: int) -> String:
	if indice < 0 or indice >= _favoritos.size():
		return _dizer("Não achei esse favorito")
	return definir_pai(lado, ReceitaNpc.de_dicionario(_favoritos[indice]["receita"]), "favorito")


func escolher_arquivo(lado: int, caminho: String) -> String:
	var lida: ReceitaNpc = ReceitaNpc.carregar(caminho)
	if lida == null:
		return _dizer("Não consegui ler %s" % caminho.get_file())
	return definir_pai(lado, lida, caminho.get_file())


## Gera os filhos com o que está nos controles. Devolve por que não deu, ou "".
func gerar() -> String:
	if lista.gerando():
		return ""
	if _pais[0] == null or _pais[1] == null:
		return _dizer("Escolha os dois pais primeiro")
	var semente: Variant = _ler_semente()
	if semente == null:
		return "semente"
	var perfil_npc: PerfilDeSorteio = null if _perfil.selected <= 0 or _crianca.button_pressed else _perfis[_perfil.selected - 1]
	var pedido := {
		"quantidade": int(_quantidade.value),
		"semente": semente,
		"sexo": SEXOS[_sexo.selected],
		"perfil": "" if perfil_npc == null else perfil_npc.id,
		"classe": "" if perfil_npc == null else perfil_npc.classe,
		"regiao": "" if _regiao.selected <= 0 else _regioes[_regiao.selected - 1].id,
		"pais": [_pais[0], _pais[1]],
		"idade": TravaCrianca.IDADE if _crianca.button_pressed else "",
		"definicoes": _obter_definicoes.call() if _obter_definicoes.is_valid() else [],
	}
	if _manter_travas.button_pressed and _obter_receita.is_valid() and _obter_receita.call() != null:
		pedido["modelo"] = _obter_receita.call()
	var lote := Lote.new()
	if not lote.iniciar(pedido):
		return _dizer(lote.erro)
	var sem_id := PackedStringArray()
	for lado: int in 2:
		if (_pais[lado] as ReceitaNpc).id.is_empty():
			sem_id.append(_titulos[lado].text.get_slice(": ", 1))
	_dizer("" if sem_id.is_empty() else "Atenção: %s ainda não foi salvo, e os filhos só ficam ligados a quem tem id. Salve e gere de novo." % " e ".join(sem_id))
	lista.gerar_com(lote, "Filhos de %s e %s (semente %d)" % [
		_nome_do_pai(0), _nome_do_pai(1), semente])
	return ""


func _nome_do_pai(lado: int) -> String:
	var nome := str((_pais[lado] as ReceitaNpc).ficha.get("nome", "")).strip_edges()
	return nome if not nome.is_empty() else "NPC sem nome"


func _base_de(id: String) -> PerfilDeBase:
	for base: PerfilDeBase in _bases:
		if base.id == id:
			return base
	return null


func _pintar_foto(lado: int) -> void:
	var receita: ReceitaNpc = _pais[lado]
	var foto: Texture2D = await lista.miniatura_de(receita)
	# Outro pai pode ter entrado enquanto a foto saía.
	if _pais[lado] == receita and foto != null:
		_fotos[lado].texture = foto


func _ler_semente() -> Variant:
	var texto := _semente.text.strip_edges()
	if texto.is_empty():
		return _sorte.randi()
	if not texto.is_valid_int():
		_dizer("A semente é um número inteiro, ou fica vazia para sortear uma")
		return null
	return clampi(texto.to_int(), 0, Sorteador.SEMENTE_MAXIMA)


func _dizer(texto: String) -> String:
	_situacao.text = texto
	return texto


func _montar_tela() -> void:
	var pais := HFlowContainer.new()
	add_child(pais)
	for lado: int in 2:
		var caixa := VBoxContainer.new()
		caixa.custom_minimum_size.x = 250
		pais.add_child(caixa)
		var titulo := Label.new()
		titulo.text = ["Pai ou mãe 1", "Pai ou mãe 2"][lado]
		titulo.clip_text = true
		caixa.add_child(titulo)
		_titulos.append(titulo)
		var linha := HBoxContainer.new()
		caixa.add_child(linha)
		var foto := TextureRect.new()
		foto.custom_minimum_size = Vector2(LARGURA_DA_FOTO, ALTURA_DA_FOTO)
		foto.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		foto.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		linha.add_child(foto)
		_fotos.append(foto)
		var lado_direito := VBoxContainer.new()
		lado_direito.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		linha.add_child(lado_direito)
		var descricao := Label.new()
		descricao.text = "Escolha: o NPC da tela, um favorito ou um arquivo"
		descricao.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		descricao.custom_minimum_size.x = 150
		lado_direito.add_child(descricao)
		_descricoes.append(descricao)
		_botao(lado_direito, "NPC da tela", "Usa o NPC que está na aba NPC, como está agora", escolher_da_tela.bind(lado))
		var favorito := OptionButton.new()
		favorito.tooltip_text = "Escolhe um dos favoritos"
		favorito.item_selected.connect(func(i: int) -> void:
			if i > 0:
				escolher_favorito(lado, i - 1))
		lado_direito.add_child(favorito)
		_escolher_favorito.append(favorito)
		_botao(lado_direito, "Arquivo...", "Abre uma receita salva", func() -> void:
			_lado_do_arquivo = lado
			var pasta := ProjectSettings.globalize_path(Configuracao.pasta_receitas())
			DirAccess.make_dir_recursive_absolute(pasta)
			_dialogo_arquivo.current_dir = pasta
			_dialogo_arquivo.popup_centered_ratio(0.6))

	var controles := HFlowContainer.new()
	add_child(controles)
	_quantidade = SpinBox.new()
	_quantidade.min_value = 1
	_quantidade.max_value = Lote.QUANTIDADE_MAXIMA
	_quantidade.value = QUANTIDADE_PADRAO
	_quantidade.suffix = "filhos"
	_quantidade.tooltip_text = "Quantos filhos gerar"
	_quantidade.custom_minimum_size.x = 130
	controles.add_child(_quantidade)
	_sexo = _opcoes(controles, ["Os dois sexos", "Filhas", "Filhos"])
	_sexo.tooltip_text = "O filho pode ser de qualquer sexo, mesmo com pais de outra base"
	_perfil = _opcoes(controles, [])
	_perfil.tooltip_text = "Perfil da roupa dos filhos (a roupa não é herdada)"
	_regiao = _opcoes(controles, [])
	_regiao.tooltip_text = "Região dos filhos: as cores da roupa"
	_semente = LineEdit.new()
	_semente.placeholder_text = "semente"
	_semente.tooltip_text = "Vazia: filhos novos. Com um número: repete os mesmos filhos dos mesmos pais"
	_semente.custom_minimum_size.x = 110
	controles.add_child(_semente)
	_manter_travas = CheckBox.new()
	_manter_travas.text = "Manter o travado"
	_manter_travas.button_pressed = true
	_manter_travas.tooltip_text = "As travas do NPC da tela valem para os filhos (cor, peça e ficha), e a trava vence a herança"
	controles.add_child(_manter_travas)
	_crianca = CheckBox.new()
	_crianca.text = "Criança"
	_crianca.tooltip_text = "Crianças só vestem peça infantil e não têm perfil"
	_crianca.toggled.connect(func(ligada: bool) -> void: _perfil.disabled = ligada)
	controles.add_child(_crianca)
	_botao_gerar = _botao(controles, "Gerar filhos", "Cruza os dois pais e mostra os filhos abaixo", func() -> void: gerar())

	_aviso_crianca = Label.new()
	_aviso_crianca.text = TravaCrianca.EXPLICACAO
	_aviso_crianca.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_aviso_crianca.add_theme_font_size_override(&"font_size", 12)
	add_child(_aviso_crianca)
	_situacao = Label.new()
	_situacao.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_situacao)

	lista = LotePainel.new()
	lista.esconder_controles()
	lista.abrir_pedido.connect(func(receita: ReceitaNpc, caminho: String) -> void: abrir_pedido.emit(receita, caminho))
	add_child(lista)


func _opcoes(pai_: Control, textos: Array) -> OptionButton:
	var caixa := OptionButton.new()
	for texto: String in textos:
		caixa.add_item(texto)
	pai_.add_child(caixa)
	return caixa


func _botao(pai_: Control, texto: String, dica: String, acao: Callable) -> Button:
	var botao := Button.new()
	botao.text = texto
	botao.tooltip_text = dica
	botao.pressed.connect(acao)
	pai_.add_child(botao)
	return botao
