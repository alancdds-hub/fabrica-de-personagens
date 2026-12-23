@tool
extends HSplitContainer
## Aba "Personagens": escolhe base, peças e cores, sorteia, mostra a prévia e salva ou abre receitas.
##
## Toda mudança na receita passa por _mudar(), que guarda o antes e o depois no desfazer do editor, e
## é aplicada por _aplicar(). O personagem e os nós dele são recriados à vontade: nada os guarda.

const Configuracao := preload("../nucleo/configuracao.gd")
const PerfilDeBase := preload("../nucleo/perfil_de_base.gd")
const CatalogoPecas := preload("../nucleo/catalogo_pecas.gd")
const ReceitaNpc := preload("../nucleo/receita_npc.gd")
const CarregadorModelo := preload("../nucleo/carregador_modelo.gd")
const Montador := preload("../nucleo/montador.gd")
const Sorteador := preload("../nucleo/sorteador.gd")
const PerfilDeSorteio := preload("../nucleo/perfil_de_sorteio.gd")
const Previa3D := preload("previa_3d.gd")

const TEXTO_NENHUMA := "(nenhuma)"
const TEXTO_LIVRE := "Livre (qualquer peça)"
const LADO_MINIATURA := 96

## EditorUndoRedoManager. Nulo fora do editor: as mudanças valem, só não há como desfazer.
var undo: Object
var receita: ReceitaNpc
var previa: Previa3D

var _bases: Array[PerfilDeBase] = []
var _perfis_de_sorteio: Array[PerfilDeSorteio] = []
var _perfil: PerfilDeBase
var _catalogo: CatalogoPecas
## Um por base: guarda as peças já lidas ao trocar de base e voltar.
var _montadores: Dictionary[String, Montador] = {}
## Cada "Nova" ou "Abrir" é um documento: {caminho, salvo (receita como está no disco), avisos}.
## O desfazer volta de um documento para o outro sem perder o que cada um tem salvo.
var _documentos: Array[Dictionary] = []
var _documento := -1
var _ja_abriu := false
var _pasta_relatorios := ""
var _miniaturas: Dictionary[String, Texture2D] = {}
var _sorte := RandomNumberGenerator.new()
var _ao_confirmar := Callable()

var _lista_bases: OptionButton
var _lista_perfis: OptionButton
var _campo_nome: LineEdit
var _campo_semente: LineEdit
var _caixa_pecas: VBoxContainer
var _caixa_cores: VBoxContainer
## encaixe -> {lista, trava}
var _linhas_pecas: Dictionary[String, Dictionary] = {}
## alvo -> {trava, seletor, original, amostras}
var _linhas_cores: Dictionary[String, Dictionary] = {}
var _aviso_queda: Button
var _situacao: Label
var _dialogo_abrir: FileDialog
var _dialogo_salvar: FileDialog
var _dialogo_descartar: ConfirmationDialog


func _init() -> void:
	name = "Personagens"
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split_offset = 390
	_sorte.randomize()
	_montar_coluna()
	_montar_previa()
	_dialogo_abrir = _criar_dialogo(FileDialog.FILE_MODE_OPEN_FILE, "Abrir receita", abrir_receita)
	_dialogo_salvar = _criar_dialogo(FileDialog.FILE_MODE_SAVE_FILE, "Salvar receita", salvar_receita)
	_dialogo_descartar = ConfirmationDialog.new()
	_dialogo_descartar.title = "Mudanças não salvas"
	_dialogo_descartar.dialog_text = "A receita atual tem mudanças que não foram salvas. Continuar sem salvar?"
	_dialogo_descartar.ok_button_text = "Continuar sem salvar"
	_dialogo_descartar.confirmed.connect(func() -> void: _ao_confirmar.call())
	_dialogo_descartar.canceled.connect(_marcar_base)
	add_child(_dialogo_descartar, false, Node.INTERNAL_MODE_BACK)


## Chamado quando a aba aparece. Só aqui lê catálogo e modelos: abrir o editor não fica mais lento.
func ao_abrir() -> void:
	if _ja_abriu:
		return
	_ja_abriu = true
	_bases = Configuracao.carregar_bases()
	for perfil: PerfilDeBase in _bases:
		_lista_bases.add_item(perfil.nome)
	_perfis_de_sorteio = Configuracao.carregar_perfis_de_sorteio()
	_lista_perfis.add_item(TEXTO_LIVRE)
	for perfil_npc: PerfilDeSorteio in _perfis_de_sorteio:
		_lista_perfis.add_item(perfil_npc.nome)
	var falta := CarregadorModelo.falta_importador()
	if not falta.is_empty():
		_dizer(falta)
	elif _bases.is_empty():
		_dizer("Nenhuma base em %s" % Configuracao.PASTA_BASES)
	else:
		nova_receita(_bases[0])


func mostrar_quedas(relatorios: PackedStringArray, pasta: String) -> void:
	_pasta_relatorios = pasta
	_aviso_queda.visible = not relatorios.is_empty()


func nova_receita(perfil: PerfilDeBase) -> void:
	var nova := ReceitaNpc.new()
	nova.usar_base(perfil)
	# O perfil de sorteio continua escolhido: quem está fazendo guardas faz mais guardas.
	if receita != null:
		nova.perfil = receita.perfil
		nova.classe = receita.classe
	_abrir_documento("Nova receita", nova, "")


func abrir_receita(caminho: String) -> void:
	var lida: ReceitaNpc = ReceitaNpc.carregar(caminho)
	if lida == null:
		_dizer("Não consegui ler %s" % caminho.get_file())
		return
	if _perfil_de(lida.base) == null:
		_dizer("%s usa a base \"%s\", que não está instalada" % [caminho.get_file(), lida.base])
		return
	_abrir_documento("Abrir receita", lida, caminho)


func salvar_receita(caminho: String) -> void:
	# O diálogo pode devolver "ana", "ana.json" ou "ana.npc.json".
	if not caminho.ends_with("." + ReceitaNpc.EXTENSAO):
		caminho = caminho.trim_suffix(".json").trim_suffix(".npc") + "." + ReceitaNpc.EXTENSAO
	var err := receita.salvar(caminho)
	if err != OK:
		_dizer("Não consegui salvar %s: %s" % [caminho, error_string(err)])
		return
	_documentos[_documento]["caminho"] = caminho
	_documentos[_documento]["salvo"] = receita.para_dicionario()
	_dizer("Salvo em %s" % caminho)


func tem_mudancas() -> bool:
	return receita != null and receita.para_dicionario() != _documentos[_documento]["salvo"]


func vestir(encaixe: String, id: String) -> void:
	var nova := _copia()
	nova.vestir(encaixe, id, _perfil)
	_mudar("Trocar " + _perfil.rotulo(encaixe).to_lower(), nova)


## Passa para a peça seguinte (passo 1) ou anterior (-1) do encaixe, incluindo "nenhuma".
func passar_peca(encaixe: String, passo: int) -> void:
	var lista: OptionButton = _linhas_pecas[encaixe]["lista"]
	var i := posmod(lista.selected + passo, lista.item_count)
	vestir(encaixe, lista.get_item_metadata(i))


func travar(chave: String, ligada: bool) -> void:
	var nova := _copia()
	nova.travar(chave, ligada)
	_mudar("Travar" if ligada else "Destravar", nova)


func pintar(alvo: String, cor: Color, juntar: bool = false) -> void:
	var nova := _copia()
	nova.cores[alvo] = cor
	_mudar("Mudar a cor: " + alvo, nova, _documento, juntar)


## Volta o alvo à cor que a textura já tem.
func tirar_cor(alvo: String) -> void:
	var nova := _copia()
	nova.cores.erase(alvo)
	_mudar("Cor original: " + alvo, nova)


## Sorteia com uma semente nova.
func sortear() -> void:
	sortear_com(_sorte.randi())


func sortear_com(semente: int) -> void:
	if receita == null or not _catalogo.erro.is_empty():
		return
	var perfil_npc := _perfil_de_sorteio(receita.perfil, receita.classe)
	_mudar("Sortear", Sorteador.sortear(receita, semente, _catalogo, perfil_npc))
	if perfil_npc == null and not receita.perfil.is_empty():
		_dizer("Não conheço o perfil \"%s\": sorteei livre" % receita.perfil)


## Só orienta os próximos sorteios; o NPC da tela não muda. Id vazio = livre.
func escolher_perfil(id: String, classe: String = "") -> void:
	var nova := _copia()
	nova.perfil = id
	nova.classe = classe
	_mudar("Mudar o perfil", nova)


func _copia() -> ReceitaNpc:
	return ReceitaNpc.de_dicionario(receita.para_dicionario())


func _abrir_documento(acao: String, nova: ReceitaNpc, caminho: String) -> void:
	_documentos.append({"caminho": caminho, "salvo": nova.para_dicionario(), "avisos": nova.avisos.duplicate()})
	_mudar(acao, nova, _documentos.size() - 1)


## "juntar" transforma mudanças seguidas de mesmo nome (digitar, arrastar a cor) num desfazer só.
func _mudar(acao: String, nova: ReceitaNpc, documento: int = _documento, juntar: bool = false) -> void:
	var depois := {"documento": documento, "receita": nova.para_dicionario()}
	if receita == null or undo == null:
		_aplicar(depois)
		return
	var antes := {"documento": _documento, "receita": receita.para_dicionario()}
	if antes == depois:
		return
	undo.create_action(acao, UndoRedo.MERGE_ENDS if juntar else UndoRedo.MERGE_DISABLE, null, false, false)
	undo.add_do_method(self, &"_aplicar", depois)
	undo.add_undo_method(self, &"_aplicar", antes)
	undo.commit_action()


func _aplicar(estado: Dictionary) -> void:
	var nova: ReceitaNpc = ReceitaNpc.de_dicionario(estado["receita"])
	_documento = estado["documento"]
	nova.avisos = PackedStringArray(_documentos[_documento]["avisos"])
	var perfil := _perfil_de(nova.base)
	var trocou_base := perfil != _perfil
	var remontar := trocou_base or previa.personagem() == null or nova.pecas != receita.pecas
	var repintar := not remontar and nova.cores != receita.cores
	receita = nova
	if trocou_base:
		_usar_base(perfil)
	_atualizar_controles()
	if remontar:
		_remontar()
		if trocou_base:
			previa.enquadrar()
	elif repintar:
		_montadores[perfil.id].pintor.pintar(previa.personagem(), receita.cores)
		previa.atualizar()


func _perfil_de_sorteio(id: String, classe: String) -> PerfilDeSorteio:
	for perfil_npc: PerfilDeSorteio in _perfis_de_sorteio:
		if perfil_npc.id == id and perfil_npc.classe == classe:
			return perfil_npc
	return null


func _perfil_de(id: String) -> PerfilDeBase:
	for perfil: PerfilDeBase in _bases:
		if perfil.id == id:
			return perfil
	return null


func _usar_base(perfil: PerfilDeBase) -> void:
	_perfil = perfil
	if not _montadores.has(perfil.id):
		_montadores[perfil.id] = Montador.new(CatalogoPecas.new(perfil, Configuracao.pasta_personagens()))
	_catalogo = _montadores[perfil.id].catalogo
	_montar_linhas_pecas()
	_montar_linhas_cores()


func _remontar() -> void:
	if not _catalogo.erro.is_empty():
		previa.mostrar(null)
		_dizer(_catalogo.erro)
		return
	var montador := _montadores[_perfil.id]
	var personagem := montador.montar(receita)
	previa.mostrar(personagem)
	var linhas := receita.avisos + montador.avisos
	if personagem != null and linhas.is_empty():
		linhas.append("%d peças no catálogo. Salto: %.1f mm" % [
			_catalogo.total(), personagem.get_meta(&"salto_mm")])
	_dizer("\n".join(linhas))


func _atualizar_controles() -> void:
	_marcar_base()
	var perfil_npc := _perfil_de_sorteio(receita.perfil, receita.classe)
	if perfil_npc != null:
		_lista_perfis.select(_perfis_de_sorteio.find(perfil_npc) + 1)
	else:
		# -1 (nada marcado) para um perfil que este plugin não conhece.
		_lista_perfis.select(0 if receita.perfil.is_empty() else -1)
	if _campo_nome.text != receita.ficha["nome"]:
		_campo_nome.text = receita.ficha["nome"]
	_campo_semente.text = str(receita.semente)
	for encaixe: String in _linhas_pecas:
		_marcar(_linhas_pecas[encaixe]["lista"], receita.pecas.get(encaixe, ""))
		_marcar_trava(_linhas_pecas[encaixe]["trava"], receita.travado(encaixe))
	for alvo: String in _linhas_cores:
		var linha := _linhas_cores[alvo]
		var cor: Color = receita.cores.get(alvo, _perfil.cor_da_textura.get(alvo, Color.WHITE))
		var seletor: ColorPickerButton = linha["seletor"]
		# Só quando muda de verdade: repor a cor enquanto se arrasta faria o seletor pular.
		if seletor.color.to_html(false) != cor.to_html(false):
			seletor.color = cor
		linha["original"].disabled = not receita.cores.has(alvo)
		_marcar_trava(linha["trava"], receita.travado(ReceitaNpc.trava_de_cor(alvo)))
		for amostra: Button in linha["amostras"]:
			var escolhida: bool = receita.cores.has(alvo) and (
				receita.cores[alvo].to_html(false) == amostra.get_meta(&"cor").to_html(false))
			_pintar_amostra(amostra, escolhida)


func _marcar_base() -> void:
	_lista_bases.select(_bases.find(_perfil))


func _marcar(lista: OptionButton, id: String) -> void:
	for i: int in lista.item_count:
		if lista.get_item_metadata(i) == id:
			lista.select(i)
			return
	# Peça da receita que não existe no catálogo: o aviso da montagem explica.
	lista.select(0)


func _marcar_trava(botao: Button, ligada: bool) -> void:
	botao.set_pressed_no_signal(ligada)
	if Engine.is_editor_hint():
		var tema: Theme = Engine.get_singleton(&"EditorInterface").get_editor_theme()
		botao.icon = tema.get_icon(&"Lock" if ligada else &"Unlock", &"EditorIcons")
	else:
		botao.text = "🔒" if ligada else "🔓"


func _montar_coluna() -> void:
	var margem := MarginContainer.new()
	for lado: String in ["left", "top", "right", "bottom"]:
		margem.add_theme_constant_override("margin_" + lado, 8)
	margem.custom_minimum_size.x = 370
	add_child(margem)
	var coluna := VBoxContainer.new()
	margem.add_child(coluna)

	_aviso_queda = Button.new()
	_aviso_queda.text = "O Godot não fechou direito da última vez. Ver relatório"
	_aviso_queda.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_aviso_queda.visible = false
	_aviso_queda.pressed.connect(func() -> void: OS.shell_open(ProjectSettings.globalize_path(_pasta_relatorios)))
	coluna.add_child(_aviso_queda)

	_lista_bases = OptionButton.new()
	_lista_bases.item_selected.connect(func(i: int) -> void:
		if _bases[i] != _perfil:
			_confirmar_descarte(func() -> void: nova_receita(_bases[i])))
	coluna.add_child(_lista_bases)

	var linha_perfil := HBoxContainer.new()
	coluna.add_child(linha_perfil)
	var rotulo_perfil := Label.new()
	rotulo_perfil.text = "Perfil"
	linha_perfil.add_child(rotulo_perfil)
	_lista_perfis = OptionButton.new()
	_lista_perfis.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lista_perfis.tooltip_text = "Orienta o próximo sorteio: peças e cores"
	_lista_perfis.item_selected.connect(func(i: int) -> void:
		if receita == null:
			return
		if i == 0:
			escolher_perfil("")
		else:
			escolher_perfil(_perfis_de_sorteio[i - 1].id, _perfis_de_sorteio[i - 1].classe))
	linha_perfil.add_child(_lista_perfis)

	_campo_nome = LineEdit.new()
	_campo_nome.placeholder_text = "Nome do NPC"
	_campo_nome.text_changed.connect(_mudar_nome)
	coluna.add_child(_campo_nome)

	var linha_semente := HBoxContainer.new()
	coluna.add_child(linha_semente)
	var rotulo := Label.new()
	rotulo.text = "Semente"
	linha_semente.add_child(rotulo)
	_campo_semente = LineEdit.new()
	_campo_semente.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_campo_semente.tooltip_text = "Digite um número de 0 a %d e aperte Enter" % Sorteador.SEMENTE_MAXIMA
	_campo_semente.text_submitted.connect(_semente_digitada)
	linha_semente.add_child(_campo_semente)
	var botao_sortear := Button.new()
	botao_sortear.text = "Sortear"
	botao_sortear.tooltip_text = "Sorteia o que não está travado"
	botao_sortear.pressed.connect(sortear)
	linha_semente.add_child(botao_sortear)

	var rolagem := ScrollContainer.new()
	rolagem.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	coluna.add_child(rolagem)
	var conteudo := VBoxContainer.new()
	conteudo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rolagem.add_child(conteudo)

	conteudo.add_child(HSeparator.new())
	_caixa_pecas = VBoxContainer.new()
	conteudo.add_child(_caixa_pecas)
	conteudo.add_child(HSeparator.new())
	_caixa_cores = VBoxContainer.new()
	conteudo.add_child(_caixa_cores)

	coluna.add_child(HSeparator.new())
	var botoes := HBoxContainer.new()
	coluna.add_child(botoes)
	_botao(botoes, "Nova", func() -> void:
		if receita != null:
			_confirmar_descarte(func() -> void: nova_receita(_perfil)))
	_botao(botoes, "Abrir...", func() -> void:
		if receita != null:
			_confirmar_descarte(func() -> void: _abrir_dialogo(_dialogo_abrir)))
	_botao(botoes, "Salvar...", func() -> void: _abrir_dialogo(_dialogo_salvar))

	_situacao = Label.new()
	_situacao.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	coluna.add_child(_situacao)


func _montar_previa() -> void:
	var direita := VBoxContainer.new()
	direita.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(direita)
	previa = Previa3D.new()
	previa.size_flags_vertical = Control.SIZE_EXPAND_FILL
	direita.add_child(previa)
	var barra := HBoxContainer.new()
	barra.alignment = BoxContainer.ALIGNMENT_CENTER
	direita.add_child(barra)
	var corpo := Button.new()
	corpo.text = "Corpo inteiro"
	corpo.pressed.connect(previa.enquadrar)
	barra.add_child(corpo)
	var rosto := Button.new()
	rosto.text = "Rosto"
	rosto.pressed.connect(func() -> void:
		if _perfil != null:
			previa.enquadrar_rosto(_perfil.nome_esqueleto, _perfil.osso_cabeca))
	barra.add_child(rosto)
	var molas := CheckBox.new()
	molas.text = "Cabelo e saia balançando"
	molas.toggled.connect(func(ligadas: bool) -> void: previa.ligar_molas(ligadas))
	barra.add_child(molas)


func _montar_linhas_pecas() -> void:
	_limpar(_caixa_pecas)
	_linhas_pecas.clear()
	for encaixe: String in _perfil.encaixes:
		var linha := HBoxContainer.new()
		_caixa_pecas.add_child(linha)
		var trava := _botao_de_trava(linha, encaixe)
		var rotulo := Label.new()
		rotulo.text = _perfil.rotulo(encaixe)
		rotulo.custom_minimum_size.x = 84
		rotulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		linha.add_child(rotulo)
		_botao_pequeno(linha, "<", "Peça anterior", passar_peca.bind(encaixe, -1))
		var lista := OptionButton.new()
		lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lista.fit_to_longest_item = false
		lista.custom_minimum_size.y = 44
		lista.clip_text = true
		lista.add_theme_constant_override(&"icon_max_width", 40)
		lista.get_popup().add_theme_constant_override(&"icon_max_width", 64)
		lista.add_item(TEXTO_NENHUMA)
		lista.set_item_metadata(0, "")
		for peca: CatalogoPecas.Peca in _catalogo.do_encaixe(encaixe):
			var miniatura := _miniatura(peca)
			if miniatura != null:
				lista.add_icon_item(miniatura, peca.id)
			else:
				lista.add_item(peca.id)
			lista.set_item_metadata(lista.item_count - 1, peca.id)
		lista.item_selected.connect(func(i: int) -> void: vestir(encaixe, lista.get_item_metadata(i)))
		linha.add_child(lista)
		_botao_pequeno(linha, ">", "Próxima peça", passar_peca.bind(encaixe, 1))
		_linhas_pecas[encaixe] = {"lista": lista, "trava": trava}


func _montar_linhas_cores() -> void:
	_limpar(_caixa_cores)
	_linhas_cores.clear()
	for alvo: String in _perfil.alvos_de_cor:
		var linha := HBoxContainer.new()
		_caixa_cores.add_child(linha)
		var trava := _botao_de_trava(linha, ReceitaNpc.trava_de_cor(alvo))
		var rotulo := Label.new()
		rotulo.text = _perfil.rotulo(alvo)
		rotulo.custom_minimum_size.x = 96
		linha.add_child(rotulo)
		var seletor := ColorPickerButton.new()
		seletor.edit_alpha = false
		seletor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		seletor.custom_minimum_size.y = 28
		seletor.tooltip_text = "Cor livre"
		seletor.color_changed.connect(func(cor: Color) -> void: pintar(alvo, cor, true))
		linha.add_child(seletor)
		var original := _botao_pequeno(linha, "Original", "Volta à cor da textura", tirar_cor.bind(alvo))

		var caixa := HFlowContainer.new()
		_caixa_cores.add_child(caixa)
		var cores: PackedColorArray = _perfil.paletas.get(alvo, PackedColorArray()) + _perfil.paletas_extras.get(
			alvo, PackedColorArray())
		var amostras: Array[Button] = []
		for cor: Color in cores:
			var amostra := Button.new()
			amostra.custom_minimum_size = Vector2(24, 24)
			amostra.tooltip_text = "#" + cor.to_html(false)
			amostra.set_meta(&"cor", cor)
			amostra.pressed.connect(pintar.bind(alvo, cor))
			_pintar_amostra(amostra, false)
			caixa.add_child(amostra)
			amostras.append(amostra)
		_linhas_cores[alvo] = {"trava": trava, "seletor": seletor, "original": original, "amostras": amostras}


func _pintar_amostra(amostra: Button, escolhida: bool) -> void:
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = amostra.get_meta(&"cor")
	estilo.set_corner_radius_all(4)
	estilo.set_border_width_all(3 if escolhida else 1)
	estilo.border_color = Color.WHITE if escolhida else Color(0, 0, 0, 0.5)
	for nome: StringName in [&"normal", &"hover", &"pressed"]:
		amostra.add_theme_stylebox_override(nome, estilo)


## Miniatura da peça: o pedaço da prévia onde o encaixe aparece. Nulo se a prévia não abrir.
func _miniatura(peca: CatalogoPecas.Peca) -> Texture2D:
	if _miniaturas.has(peca.caminho_previa):
		return _miniaturas[peca.caminho_previa]
	if not FileAccess.file_exists(peca.caminho_previa):
		return null
	var imagem := Image.load_from_file(ProjectSettings.globalize_path(peca.caminho_previa))
	if imagem == null:
		return null
	if _perfil.recortes_miniatura.has(peca.encaixe):
		var recorte: Rect2i = _perfil.recortes_miniatura[peca.encaixe]
		imagem = imagem.get_region(recorte.intersection(Rect2i(Vector2i.ZERO, imagem.get_size())))
	var escala := float(LADO_MINIATURA) / maxi(imagem.get_width(), imagem.get_height())
	imagem.resize(maxi(1, roundi(imagem.get_width() * escala)), maxi(1, roundi(imagem.get_height() * escala)),
		Image.INTERPOLATE_LANCZOS)
	var textura := ImageTexture.create_from_image(imagem)
	_miniaturas[peca.caminho_previa] = textura
	return textura


func _mudar_nome(texto: String) -> void:
	if receita == null:
		return
	var nova := _copia()
	nova.ficha["nome"] = texto
	_mudar("Mudar o nome", nova, _documento, true)


func _semente_digitada(texto: String) -> void:
	if receita == null:
		return
	if texto.strip_edges().is_valid_int():
		sortear_com(texto.strip_edges().to_int())
	else:
		_dizer("A semente é um número inteiro")
	_campo_semente.text = str(receita.semente)


func _confirmar_descarte(acao: Callable) -> void:
	if not tem_mudancas():
		acao.call()
		return
	_ao_confirmar = acao
	_dialogo_descartar.popup_centered()


func _limpar(caixa: Container) -> void:
	for filho: Node in caixa.get_children():
		caixa.remove_child(filho)
		filho.queue_free()


func _botao(pai: Control, texto: String, acao: Callable) -> void:
	var botao := Button.new()
	botao.text = texto
	botao.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	botao.pressed.connect(acao)
	pai.add_child(botao)


func _botao_pequeno(pai: Control, texto: String, dica: String, acao: Callable) -> Button:
	var botao := Button.new()
	botao.text = texto
	botao.tooltip_text = dica
	botao.pressed.connect(acao)
	pai.add_child(botao)
	return botao


func _botao_de_trava(pai: Control, chave: String) -> Button:
	var botao := Button.new()
	botao.toggle_mode = true
	botao.tooltip_text = "Travar: o sorteio não muda"
	botao.toggled.connect(func(ligada: bool) -> void: travar(chave, ligada))
	_marcar_trava(botao, false)
	pai.add_child(botao)
	return botao


func _criar_dialogo(modo: FileDialog.FileMode, titulo: String, acao: Callable) -> FileDialog:
	var dialogo := FileDialog.new()
	dialogo.access = FileDialog.ACCESS_FILESYSTEM
	dialogo.file_mode = modo
	dialogo.title = titulo
	dialogo.add_filter("*." + ReceitaNpc.EXTENSAO, "Receita de NPC")
	dialogo.file_selected.connect(acao)
	add_child(dialogo, false, Node.INTERNAL_MODE_BACK)
	return dialogo


func _abrir_dialogo(dialogo: FileDialog) -> void:
	if receita == null:
		return
	var pasta := ProjectSettings.globalize_path(Configuracao.pasta_receitas())
	DirAccess.make_dir_recursive_absolute(pasta)
	dialogo.current_dir = pasta
	if dialogo == _dialogo_salvar:
		var nome: String = receita.ficha["nome"].to_snake_case().validate_filename()
		var caminho: String = _documentos[_documento]["caminho"]
		if not caminho.is_empty():
			nome = caminho.get_file()
		elif nome.is_empty():
			nome = "npc." + ReceitaNpc.EXTENSAO
		else:
			nome += "." + ReceitaNpc.EXTENSAO
		dialogo.current_file = nome
	dialogo.popup_centered_ratio(0.6)


func _dizer(texto: String) -> void:
	_situacao.text = texto
