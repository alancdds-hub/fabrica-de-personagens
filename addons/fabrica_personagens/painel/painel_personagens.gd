@tool
extends HSplitContainer
## Aba "Personagens": escolhe a base e as peças, mostra a prévia e salva ou abre receitas.

const Configuracao := preload("../nucleo/configuracao.gd")
const PerfilDeBase := preload("../nucleo/perfil_de_base.gd")
const CatalogoPecas := preload("../nucleo/catalogo_pecas.gd")
const ReceitaNpc := preload("../nucleo/receita_npc.gd")
const CarregadorModelo := preload("../nucleo/carregador_modelo.gd")
const Montador := preload("../nucleo/montador.gd")
const Previa3D := preload("previa_3d.gd")

const TEXTO_NENHUMA := "(nenhuma)"

var receita: ReceitaNpc
var previa: Previa3D

var _bases: Array[PerfilDeBase] = []
var _perfil: PerfilDeBase
var _catalogo: CatalogoPecas
## Um por base: guarda as peças já lidas ao trocar de base e voltar.
var _montadores: Dictionary[String, Montador] = {}
var _caminho_receita := ""
var _ja_abriu := false
var _pasta_relatorios := ""

var _lista_bases: OptionButton
var _campo_nome: LineEdit
var _grade_pecas: GridContainer
var _listas: Dictionary[String, OptionButton] = {}
var _aviso_queda: Button
var _situacao: Label
var _dialogo_abrir: FileDialog
var _dialogo_salvar: FileDialog


func _init() -> void:
	name = "Personagens"
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split_offset = 340
	_montar_coluna()
	previa = Previa3D.new()
	previa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(previa)
	_dialogo_abrir = _criar_dialogo(FileDialog.FILE_MODE_OPEN_FILE, "Abrir receita", abrir_receita)
	_dialogo_salvar = _criar_dialogo(FileDialog.FILE_MODE_SAVE_FILE, "Salvar receita", salvar_receita)


## Chamado quando a aba aparece. Só aqui lê catálogo e modelos: abrir o editor não fica mais lento.
func ao_abrir() -> void:
	if _ja_abriu:
		return
	_ja_abriu = true
	_bases = Configuracao.carregar_bases()
	for perfil: PerfilDeBase in _bases:
		_lista_bases.add_item(perfil.nome)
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
	_caminho_receita = ""
	_usar_receita(nova, perfil)


func vestir(encaixe: String, id: String) -> void:
	receita.vestir(encaixe, id, _perfil)
	_atualizar_tudo()


func abrir_receita(caminho: String) -> void:
	var lida: ReceitaNpc = ReceitaNpc.carregar(caminho)
	if lida == null:
		_dizer("Não consegui ler %s" % caminho.get_file())
		return
	for perfil: PerfilDeBase in _bases:
		if perfil.id == lida.base:
			_caminho_receita = caminho
			_usar_receita(lida, perfil)
			return
	_dizer("%s usa a base \"%s\", que não está instalada" % [caminho.get_file(), lida.base])


func salvar_receita(caminho: String) -> void:
	# O diálogo pode devolver "ana", "ana.json" ou "ana.npc.json".
	if not caminho.ends_with("." + ReceitaNpc.EXTENSAO):
		caminho = caminho.trim_suffix(".json").trim_suffix(".npc") + "." + ReceitaNpc.EXTENSAO
	var err := receita.salvar(caminho)
	if err != OK:
		_dizer("Não consegui salvar %s: %s" % [caminho, error_string(err)])
		return
	_caminho_receita = caminho
	_dizer("Salvo em %s" % caminho)


func _usar_receita(nova: ReceitaNpc, perfil: PerfilDeBase) -> void:
	var trocou_base := perfil != _perfil
	receita = nova
	_perfil = perfil
	if not _montadores.has(perfil.id):
		_montadores[perfil.id] = Montador.new(CatalogoPecas.new(perfil, Configuracao.pasta_personagens()))
	_catalogo = _montadores[perfil.id].catalogo
	_lista_bases.select(_bases.find(perfil))
	_campo_nome.text = receita.ficha["nome"]
	_montar_listas()
	_atualizar_tudo()
	if trocou_base:
		previa.enquadrar()


func _atualizar_tudo() -> void:
	for encaixe: String in _listas:
		_marcar(_listas[encaixe], receita.pecas.get(encaixe, ""))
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


func _marcar(lista: OptionButton, id: String) -> void:
	for i: int in lista.item_count:
		if lista.get_item_metadata(i) == id:
			lista.select(i)
			return
	# Peça da receita que não existe no catálogo: o aviso da montagem explica.
	lista.select(0)


func _montar_listas() -> void:
	for filho: Node in _grade_pecas.get_children():
		_grade_pecas.remove_child(filho)
		filho.queue_free()
	_listas.clear()
	for encaixe: String in _perfil.encaixes:
		var rotulo := Label.new()
		rotulo.text = _perfil.rotulo(encaixe)
		_grade_pecas.add_child(rotulo)
		var lista := OptionButton.new()
		lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lista.add_item(TEXTO_NENHUMA)
		lista.set_item_metadata(0, "")
		for peca: CatalogoPecas.Peca in _catalogo.do_encaixe(encaixe):
			lista.add_item(peca.id)
			lista.set_item_metadata(lista.item_count - 1, peca.id)
		lista.item_selected.connect(func(i: int) -> void: vestir(encaixe, lista.get_item_metadata(i)))
		_grade_pecas.add_child(lista)
		_listas[encaixe] = lista


func _montar_coluna() -> void:
	var margem := MarginContainer.new()
	for lado: String in ["left", "top", "right", "bottom"]:
		margem.add_theme_constant_override("margin_" + lado, 8)
	margem.custom_minimum_size.x = 300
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
	_lista_bases.item_selected.connect(func(i: int) -> void: nova_receita(_bases[i]))
	coluna.add_child(_lista_bases)

	_campo_nome = LineEdit.new()
	_campo_nome.placeholder_text = "Nome do NPC"
	_campo_nome.text_changed.connect(func(texto: String) -> void: receita.ficha["nome"] = texto)
	coluna.add_child(_campo_nome)

	coluna.add_child(HSeparator.new())
	_grade_pecas = GridContainer.new()
	_grade_pecas.columns = 2
	coluna.add_child(_grade_pecas)

	var molas := CheckBox.new()
	molas.text = "Cabelo e saia balançando"
	molas.toggled.connect(func(ligadas: bool) -> void: previa.ligar_molas(ligadas))
	coluna.add_child(molas)

	coluna.add_child(HSeparator.new())
	var botoes := HBoxContainer.new()
	coluna.add_child(botoes)
	_botao(botoes, "Nova", func() -> void: nova_receita(_perfil))
	_botao(botoes, "Abrir...", func() -> void: _abrir_dialogo(_dialogo_abrir))
	_botao(botoes, "Salvar...", func() -> void: _abrir_dialogo(_dialogo_salvar))

	_situacao = Label.new()
	_situacao.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_situacao.size_flags_vertical = Control.SIZE_EXPAND_FILL
	coluna.add_child(_situacao)


func _botao(pai: Control, texto: String, acao: Callable) -> void:
	var botao := Button.new()
	botao.text = texto
	botao.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	botao.pressed.connect(acao)
	pai.add_child(botao)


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
		if not _caminho_receita.is_empty():
			nome = _caminho_receita.get_file()
		elif nome.is_empty():
			nome = "npc." + ReceitaNpc.EXTENSAO
		else:
			nome += "." + ReceitaNpc.EXTENSAO
		dialogo.current_file = nome
	dialogo.popup_centered_ratio(0.6)


func _dizer(texto: String) -> void:
	_situacao.text = texto
