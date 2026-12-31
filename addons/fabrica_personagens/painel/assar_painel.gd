@tool
extends VBoxContainer
## A barra de "assar" das abas NPC e Lote: progresso, cancelar e o aviso do que não passou. Fica escondida enquanto não há
## nada sendo assado. Quem assa é nucleo/assador.gd; aqui fica só a tela.

signal terminou(resultados: Array)

const Assador := preload("../nucleo/assador.gd")
const EstudioFotos := preload("estudio_fotos.gd")
const ReceitaNpc := preload("../nucleo/receita_npc.gd")

## Onde gravar. Vazio = a pasta de NPCs do projeto.
var pasta_npcs := ""
## A última janela de aviso, para os testes.
var ultimo_aviso := ""
var _assador: Assador
var _barra: ProgressBar
var _texto: Label
var _aviso: AcceptDialog


func _init() -> void:
	visible = false
	var linha := HBoxContainer.new()
	add_child(linha)
	_barra = ProgressBar.new()
	_barra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_barra.show_percentage = false
	linha.add_child(_barra)
	var botao := Button.new()
	botao.text = "Cancelar"
	botao.tooltip_text = "Para de assar; os prontos ficam"
	botao.pressed.connect(cancelar)
	linha.add_child(botao)
	_texto = Label.new()
	_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_texto)
	_aviso = AcceptDialog.new()
	_aviso.dialog_autowrap = true
	_aviso.min_size = Vector2i(560, 200)
	add_child(_aviso, false, Node.INTERNAL_MODE_BACK)


func assando() -> bool:
	return _assador != null


func cancelar() -> void:
	if _assador != null:
		_assador.cancelado = true
		_texto.text = "Cancelando..."


## Assa as receitas (com id) e devolve um Assador.Resultado para cada uma que foi feita. `estudio`: para os retratos, já com
## tela. O que não passa aparece numa janela, com o porquê de cada um.
func assar(receitas: Array, estudio: EstudioFotos = null, montador: RefCounted = null) -> Array:
	if assando() or receitas.is_empty():
		return []
	_assador = Assador.new(pasta_npcs)
	_barra.max_value = receitas.size()
	_barra.value = 0
	_texto.text = "Assando %s..." % _nome(receitas[0])
	visible = true
	var opcoes := {"estudio": estudio}
	if montador != null:
		opcoes["montador"] = montador
	var feitos: Array = await _assador.varios(receitas, opcoes, func(feitos_: int, quantos: int, _r: RefCounted) -> void:
		_barra.value = feitos_
		if feitos_ < quantos and not _assador.cancelado:
			_texto.text = "Assando %d de %d: %s..." % [feitos_ + 1, quantos, _nome(receitas[feitos_])])
	_assador.gravar_folhas()
	_assador = null
	visible = false
	_avisar(feitos)
	terminou.emit(feitos)
	return feitos


## A frase para a linha de situação da aba.
static func resumo(feitos: Array, pedidos: int, pasta: String) -> String:
	var prontos := feitos.filter(func(r: RefCounted) -> bool: return r.get(&"passa"))
	var de_teste := prontos.filter(func(r: RefCounted) -> bool: return r.get(&"teste"))
	var cancelou := feitos.size() < pedidos or feitos.any(func(r: RefCounted) -> bool: return r.get(&"cancelou"))
	var problemas := feitos.filter(func(r: RefCounted) -> bool: return not r.get(&"passa") and not r.get(&"cancelou"))
	var texto := "%d %s em %s" % [prontos.size(), "NPC assado" if prontos.size() == 1 else "NPCs assados", ProjectSettings.globalize_path(pasta)]
	if not de_teste.is_empty():
		texto += ". %s boneco de teste: a base não serve para entrega e ele não pode ir num jogo (os arquivos dizem .teste)" % ("É" if prontos.size() == 1 else "%d são" % de_teste.size())
	if not problemas.is_empty():
		texto += ". %d não %s" % [problemas.size(), "passou" if problemas.size() == 1 else "passaram"]
	var com_aviso := prontos.filter(func(r: RefCounted) -> bool: return not (r.get(&"roupa") as PackedStringArray).is_empty())
	if not com_aviso.is_empty():
		var fotos: PackedStringArray = com_aviso[0].get(&"fotos")
		texto += ". Roupa atravessando em %d%s" % [com_aviso.size(), "" if fotos.is_empty() else ": veja as fotos em %s" % ProjectSettings.globalize_path(fotos[0].get_base_dir())]
	return texto + (" (cancelado)" if cancelou else "")


func _avisar(feitos: Array) -> void:
	var linhas := PackedStringArray()
	for r: RefCounted in feitos:
		if not r.get(&"passa") and not r.get(&"cancelou"):
			linhas.append(r.call(&"texto"))
	ultimo_aviso = "\n\n".join(linhas)
	if linhas.is_empty():
		return
	_aviso.title = "Não foi assado"
	# Um lote inteiro reprovado não faz uma janela maior que a tela.
	_aviso.dialog_text = ultimo_aviso.left(1800) + ("\n..." if ultimo_aviso.length() > 1800 else "") + "\n\nNada foi gravado para %s." % ("ele" if linhas.size() == 1 else "eles")
	if is_inside_tree() and DisplayServer.get_name() != "headless":
		_aviso.popup_centered()


static func _nome(receita: ReceitaNpc) -> String:
	var nome := str(receita.ficha.get("nome", ""))
	return nome if not nome.is_empty() else receita.id
