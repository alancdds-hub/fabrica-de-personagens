@tool
extends VBoxContainer
## Aba "Criar módulos": a lista de módulos do projeto, e uma tela para criar um do zero, copiar um e
## mudar, acrescentar, renomear, reordenar e tirar campos, escolher o tipo de cada um, importar,
## exportar e apagar. Não conhece nenhum módulo em especial: os de exemplo (Vida, Equipamento...) são
## arquivos como os outros, e só não se mexe neles: copia-se e muda-se a cópia.
##
## Quem guarda e lê os arquivos é nucleo/biblioteca_modulos.gd. Aqui se mexe num rascunho do módulo:
## cada mudança vai para o desfazer do editor (Ctrl+Z), e só "Salvar módulo" grava o arquivo. O que os
## NPCs já escreveram num campo que saiu do módulo continua guardado nas receitas.
##
## O que vem de módulo importado é de terceiros: aparece só em Label, LineEdit e menus comuns, nunca em
## BBCode.

## A lista de módulos mudou no disco (salvou, importou, apagou ou releu): as outras telas devem atualizar.
signal mudou

const BibliotecaModulos := preload("../nucleo/biblioteca_modulos.gd")
const DefinicaoModulo := preload("../nucleo/definicao_modulo.gd")
const ValoresModulos := preload("../nucleo/valores_modulos.gd")

const COR_ERRO := Color(1.0, 0.45, 0.4)
const COR_AVISO := Color(1.0, 0.82, 0.35)
const NOME_DO_NOVO := "Novo módulo"
const NOMES_DOS_TIPOS := {
	"texto": "Texto curto", "texto_longo": "Texto longo", "numero": "Número", "sim_nao": "Sim ou não",
	"lista": "Lista de textos",
}

## EditorUndoRedoManager. Nulo fora do editor: as mudanças valem, só não há como desfazer.
var undo: Object
var biblioteca: BibliotecaModulos
## () -> Dictionary: os módulos do NPC da tela, para avisar o que um campo tirado deixa guardado.
var obter_modulos_do_npc: Callable

var _rascunho: DefinicaoModulo
## Id do módulo na biblioteca de onde o rascunho veio; vazio se é novo.
var _aberto := ""
var _novo := false
var _assinatura := ""
var _ao_confirmar := Callable()
var _importar_pendente := ""
## Os controles de cada campo: id do campo -> {nome, dica, opcoes, minimo, maximo}
var _linhas: Dictionary[String, Dictionary] = {}

var _erros_de_leitura: Label
var _lista: ItemList
var _situacao: Label
var _botao_copiar: Button
var _botao_exportar: Button
var _botao_apagar: Button
var _editor: VBoxContainer
var _info: Label
var _campo_nome: LineEdit
var _campo_descricao: LineEdit
var _caixa_campos: VBoxContainer
var _nome_do_campo_novo: LineEdit
var _tipo_do_campo_novo: OptionButton
var _botao_salvar: Button
var _botao_descartar: Button
var _dialogo_importar: FileDialog
var _dialogo_exportar: FileDialog
var _dialogo_substituir: ConfirmationDialog
var _dialogo_apagar: ConfirmationDialog
var _dialogo_descartar: ConfirmationDialog


func _init() -> void:
	name = "Criar módulos"
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_montar_tela()


func configurar(biblioteca_: BibliotecaModulos, obter_modulos: Callable = Callable()) -> void:
	biblioteca = biblioteca_
	obter_modulos_do_npc = obter_modulos
	_refazer_lista()
	_atualizar()


# --- O que a pessoa faz -------------------------------------------------------------------------

## Um módulo novo, vazio. O id sai do nome quando salvar.
func novo() -> void:
	_confirmar_descarte(func() -> void:
		var m := DefinicaoModulo.new()
		m.nome = NOME_DO_NOVO
		_abrir_rascunho(m, "", true)
		_dizer("Escreva o nome, acrescente os campos e aperte Salvar módulo"))


## Um módulo novo igual ao aberto (com as mudanças que estiverem na tela), com outro nome. Serve para
## mudar um de exemplo.
func copiar() -> void:
	if _rascunho == null:
		return
	var copia: DefinicaoModulo
	if not _novo and not _tem_mudancas() and biblioteca.modulo(_aberto) != null:
		copia = biblioteca.copiar(_aberto)
	else:
		copia = _rascunho.duplicar() as DefinicaoModulo
		copia.nome = ("%s (cópia)" % _rascunho.nome).left(DefinicaoModulo.NOME_MAXIMO)
		copia.versao = 1
	_mudar_rascunho("Copiar o módulo", copia, "", true)
	_dizer("Cópia nova, ainda não salva. Mude o que quiser e aperte Salvar módulo")


## Abre um módulo da lista no rascunho.
func abrir(id: String) -> void:
	if biblioteca.modulo(id) == null:
		return
	_confirmar_descarte(func() -> void:
		_abrir_rascunho(biblioteca.modulo(id), id, false)
		_dizer("%s (somente leitura: use Copiar para mudar)" % _rascunho.nome if _somente_leitura() else ""))


func mudar_nome(texto: String) -> void:
	var copia := _copia_para_mexer()
	if copia != null:
		copia.nome = texto
		_mudar_rascunho("Mudar o nome do módulo", copia, _aberto, _novo, true)


func mudar_descricao(texto: String) -> void:
	var copia := _copia_para_mexer()
	if copia != null:
		copia.descricao = texto
		_mudar_rascunho("Mudar a descrição do módulo", copia, _aberto, _novo, true)


## Acrescenta um campo no fim e devolve o id dele ("" se não deu).
func adicionar_campo(nome_do_campo: String, tipo: String = "texto") -> String:
	nome_do_campo = nome_do_campo.strip_edges()
	if _rascunho == null or _somente_leitura():
		return ""
	if nome_do_campo.is_empty():
		_dizer("Escreva o nome do campo", true)
		return ""
	if _rascunho.campos.size() >= DefinicaoModulo.CAMPOS_MAXIMO:
		_dizer("Campos demais (máximo %d)" % DefinicaoModulo.CAMPOS_MAXIMO, true)
		return ""
	var copia := _rascunho.duplicar() as DefinicaoModulo
	var id := copia.adicionar_campo(nome_do_campo, tipo)
	_mudar_rascunho("Acrescentar o campo " + nome_do_campo, copia, _aberto, _novo)
	return id


func renomear_campo(id: String, nome_do_campo: String) -> void:
	var copia := _copia_para_mexer()
	if copia == null:
		return
	var erro := copia.renomear_campo(id, nome_do_campo)
	if not erro.is_empty():
		_dizer(erro, true)
		return
	_mudar_rascunho("Renomear o campo " + id, copia, _aberto, _novo, true)


func mudar_tipo(id: String, tipo: String) -> void:
	var copia := _copia_para_mexer()
	if copia == null:
		return
	var erro := copia.mudar_tipo(id, tipo)
	if not erro.is_empty():
		_dizer(erro, true)
		return
	_mudar_rascunho("Mudar o tipo do campo " + id, copia, _aberto, _novo)
	_dizer("O tipo mudou. O que os NPCs já escreveram nesse campo fica guardado; se não servir ao tipo novo, a aba deles avisa",
		false, true)


func mudar_dica(id: String, texto: String) -> void:
	var copia := _copia_para_mexer()
	if copia == null or copia.campo(id).is_empty():
		return
	if texto.is_empty():
		copia.campo(id).erase("dica")
	else:
		copia.campo(id)["dica"] = texto
	_mudar_rascunho("Mudar a dica do campo " + id, copia, _aberto, _novo, true)


## As sugestões do campo, uma por linha. São só ideias: o NPC pode escrever qualquer outra coisa.
func mudar_opcoes(id: String, texto: String) -> void:
	var copia := _copia_para_mexer()
	if copia == null or copia.campo(id).is_empty():
		return
	var itens: Array = []
	for linha: String in texto.split("\n"):
		if not linha.strip_edges().is_empty():
			itens.append(linha.strip_edges())
	if itens.is_empty():
		copia.campo(id).erase("opcoes")
	else:
		copia.campo(id)["opcoes"] = itens
	_mudar_rascunho("Mudar as sugestões do campo " + id, copia, _aberto, _novo, true)


## O mínimo ou o máximo de um campo de número ("minimo" ou "maximo"); texto vazio tira o limite.
func mudar_limite(id: String, limite: String, texto: String) -> void:
	var copia := _copia_para_mexer()
	if copia == null or copia.campo(id).is_empty() or not limite in ["minimo", "maximo"]:
		return
	if texto.strip_edges().is_empty():
		copia.campo(id).erase(limite)
	else:
		var numero: Variant = ValoresModulos.numero_de_texto(texto)
		if numero == null:
			_dizer("%s: esperava número" % limite, true)
			return
		copia.campo(id)[limite] = numero
	_mudar_rascunho("Mudar o %s do campo %s" % [limite, id], copia, _aberto, _novo, true)


func mover_campo(id: String, passo: int) -> void:
	var copia := _copia_para_mexer()
	if copia != null and copia.mover_campo(id, passo):
		_mudar_rascunho("Mover o campo " + id, copia, _aberto, _novo)


## Tira o campo do rascunho. O que os NPCs escreveram nele continua guardado; Ctrl+Z traz o campo de volta.
func remover_campo(id: String) -> void:
	if _rascunho == null or _somente_leitura() or _rascunho.campo(id).is_empty():
		return
	var nome_do_campo: String = _rascunho.campo(id)["nome"]
	var do_npc := 0
	if obter_modulos_do_npc.is_valid() and not _aberto.is_empty():
		var valor: Variant = ValoresModulos.valor(obter_modulos_do_npc.call(), _aberto, id)
		do_npc = 0 if valor in [null, ""] else 1
	var copia := _copia_para_mexer()
	copia.remover_campo(id)
	_mudar_rascunho("Tirar o campo " + id, copia, _aberto, _novo)
	_dizer("Tirei o campo \"%s\"%s. Os NPCs que o preencheram guardam o valor (a aba deles avisa). " % [
		nome_do_campo, " (o NPC da tela tem valor nele)" if do_npc > 0 else ""] +
		"Ctrl+Z traz o campo de volta; a mudança só vale ao salvar", false, true)


## Volta ao módulo como está salvo (ou, se era novo, fecha). Ctrl+Z traz o rascunho de volta.
func descartar() -> void:
	if _rascunho == null:
		return
	if _novo or biblioteca.modulo(_aberto) == null:
		_mudar_rascunho("Descartar o módulo novo", null, "", false)
		_dizer("Descartei o módulo novo. Ctrl+Z traz de volta")
	else:
		_mudar_rascunho("Descartar as mudanças do módulo", biblioteca.modulo(_aberto), _aberto, false)
		_dizer("Voltei ao módulo salvo. Ctrl+Z traz de volta o rascunho")


## Grava o rascunho na pasta de módulos do projeto. Devolve por que não deu, ou "".
func salvar() -> String:
	if _rascunho == null or _somente_leitura():
		return "Nada para salvar"
	var m := _rascunho.duplicar() as DefinicaoModulo
	m.nome = m.nome.strip_edges()
	if _novo:
		m.id = biblioteca.criar(m.nome).id
	var erro := biblioteca.salvar(m)
	if not erro.is_empty():
		_dizer("Não salvei: " + erro, true)
		return erro
	# O rascunho passa a ser o que ficou salvo (com o id e a versão novos), sem entrar no desfazer:
	# o que a tela mostra não muda, só deixa de ser "não salvo".
	_rascunho = m
	_aberto = m.id
	_novo = false
	_assinatura = ""
	_refazer_lista()
	_atualizar()
	_dizer("Salvo: %s (versão %d)" % [m.nome, m.versao])
	mudou.emit()
	return ""


## Pergunta e então apaga o arquivo do módulo aberto. Os valores que os NPCs têm nele ficam nas receitas.
func pedir_apagar() -> void:
	if _aberto.is_empty() or _rascunho == null or biblioteca.e_de_exemplo(_aberto):
		_dizer("Só dá para apagar módulo seu, já salvo", true)
		return
	_dialogo_apagar.dialog_text = ("Apagar o módulo \"%s\"? O arquivo some da pasta de módulos. Os NPCs que o usam " +
		"continuam com os valores guardados, e ele aparece neles como não instalado.") % _rascunho.nome
	_dialogo_apagar.popup_centered()


## Apaga de vez (a pergunta já foi feita).
func apagar() -> String:
	if _aberto.is_empty():
		return "Nada aberto"
	var nome_apagado := _rascunho.nome if _rascunho != null else _aberto
	var erro := biblioteca.apagar(_aberto)
	if not erro.is_empty():
		_dizer(erro, true)
		return erro
	_rascunho = null
	_aberto = ""
	_novo = false
	_refazer_lista()
	_atualizar()
	_dizer("Apaguei o módulo \"%s\". Os NPCs que o usam continuam com os valores guardados" % nome_apagado)
	mudou.emit()
	return ""


## Lê um arquivo .modulo.json. Se o id já existe, pergunta antes de trocar.
func importar_arquivo(caminho: String, substituir: bool = false) -> void:
	var lido := biblioteca.importar(caminho, substituir)
	if lido["ja_existe"]:
		_importar_pendente = caminho
		_dialogo_substituir.dialog_text = "%s.\nSubstituir pelo do arquivo? Os NPCs que o usam não mudam." % lido["erro"]
		var m: DefinicaoModulo = lido["modulo"]
		if m != null and m.id == _aberto and _tem_mudancas():
			_dialogo_substituir.dialog_text += "\nAs mudanças não salvas deste módulo na tela se perdem."
		_dialogo_substituir.popup_centered()
		return
	if not lido["erro"].is_empty():
		_dizer("Não importei %s: %s" % [caminho.get_file(), lido["erro"]], true)
		return
	var importado: DefinicaoModulo = lido["modulo"]
	_importar_pendente = ""
	_refazer_lista()
	if _aberto == importado.id or not _tem_mudancas():
		_abrir_rascunho(biblioteca.modulo(importado.id), importado.id, false)
	_atualizar()
	_dizer("Importei \"%s\" (%d campos)" % [importado.nome, importado.campos.size()])
	mudou.emit()


## Grava uma cópia do módulo salvo num arquivo, para mandar a alguém.
func exportar_para(caminho: String) -> String:
	if _aberto.is_empty():
		_dizer("Salve o módulo antes de exportar", true)
		return "Salve o módulo antes de exportar"
	var erro := biblioteca.exportar(_aberto, caminho)
	if not erro.is_empty():
		_dizer(erro, true)
	else:
		_dizer("Exportei \"%s\" em %s%s" % [biblioteca.modulo(_aberto).nome, caminho,
			" (a versão salva: as mudanças da tela não foram)" if _tem_mudancas() else ""])
	return erro


## Relê a pasta de módulos (quem mudou os arquivos por fora).
func reler() -> void:
	biblioteca.recarregar()
	_refazer_lista()
	_atualizar()
	mudou.emit()
	_dizer("Pasta lida de novo: %d módulos" % biblioteca.modulos().size())


func rascunho() -> DefinicaoModulo:
	return _rascunho


func aberto() -> String:
	return _aberto


func tem_mudancas() -> bool:
	return _tem_mudancas()


## Um exemplo que vem com o plugin não se muda: copia-se.
func somente_leitura() -> bool:
	return _somente_leitura()


func situacao() -> String:
	return _situacao.text


# --- Por dentro ---------------------------------------------------------------------------------

func _somente_leitura() -> bool:
	return _rascunho != null and not _novo and not _aberto.is_empty() and biblioteca.e_de_exemplo(_aberto)


func _tem_mudancas() -> bool:
	if _rascunho == null:
		return false
	if _novo:
		return true
	var salvo := biblioteca.modulo(_aberto)
	return salvo == null or not salvo.e_igual_a(_rascunho)


## Uma cópia do rascunho para mexer, ou null (com aviso) se não há como: nada aberto, ou é um exemplo.
func _copia_para_mexer() -> DefinicaoModulo:
	if _rascunho == null:
		return null
	if _somente_leitura():
		_dizer("Este módulo vem com o plugin e não se muda: use Copiar", true)
		return null
	return _rascunho.duplicar() as DefinicaoModulo


func _estado(m: DefinicaoModulo, id: String, novo_: bool) -> Dictionary:
	return {"rascunho": null if m == null else m.duplicar(), "aberto": id, "novo": novo_}


## Toda mudança passa por aqui, para o desfazer do editor poder voltar.
func _mudar_rascunho(acao: String, m: DefinicaoModulo, id: String, novo_: bool, juntar: bool = false) -> void:
	var depois := _estado(m, id, novo_)
	if undo == null:
		_aplicar(depois)
		return
	var antes := _estado(_rascunho, _aberto, _novo)
	if _iguais(antes, depois):
		return
	undo.create_action(acao, UndoRedo.MERGE_ENDS if juntar else UndoRedo.MERGE_DISABLE, null, false, false)
	undo.add_do_method(self, &"_aplicar", depois)
	undo.add_undo_method(self, &"_aplicar", antes)
	undo.commit_action()


func _iguais(a: Dictionary, b: Dictionary) -> bool:
	if a["aberto"] != b["aberto"] or a["novo"] != b["novo"] or (a["rascunho"] == null) != (b["rascunho"] == null):
		return false
	return a["rascunho"] == null or a["rascunho"].e_igual_a(b["rascunho"])


func _aplicar(estado: Dictionary) -> void:
	_rascunho = null if estado["rascunho"] == null else estado["rascunho"].duplicar()
	_aberto = estado["aberto"]
	_novo = estado["novo"]
	_atualizar()


## Abre um rascunho sem passar pelo desfazer (abrir não é editar).
func _abrir_rascunho(m: DefinicaoModulo, id: String, novo_: bool) -> void:
	_aplicar(_estado(m, id, novo_))
	_refazer_lista()
	_atualizar()


func _confirmar_descarte(acao: Callable) -> void:
	if not _tem_mudancas():
		acao.call()
		return
	_ao_confirmar = acao
	_dialogo_descartar.dialog_text = "O módulo \"%s\" tem mudanças que não foram salvas. Continuar e descartar?" % _rascunho.nome
	_dialogo_descartar.popup_centered()


func _refazer_lista() -> void:
	_lista.clear()
	if biblioteca == null:
		return
	for m: DefinicaoModulo in biblioteca.modulos():
		var i := _lista.add_item("%s%s" % [_curto(m.nome), " (exemplo)" if biblioteca.e_de_exemplo(m.id) else ""])
		_lista.set_item_metadata(i, m.id)
		_lista.set_item_tooltip(i, "id: %s, versão %d, %d campos\n%s" % [m.id, m.versao, m.campos.size(), m.descricao])
		if m.id == _aberto:
			_lista.select(i)
	_erros_de_leitura.visible = biblioteca != null and not biblioteca.erros.is_empty()
	_erros_de_leitura.text = "Não consegui ler (os arquivos ficam onde estão):\n" + "\n".join(biblioteca.erros)


func _atualizar() -> void:
	if biblioteca == null:
		return
	var aberto := _rascunho != null
	_editor.visible = aberto
	var so_leitura := _somente_leitura()
	var salvo := biblioteca.modulo(_aberto) if not _aberto.is_empty() else null
	_botao_copiar.disabled = not aberto
	_botao_exportar.disabled = _aberto.is_empty() or salvo == null
	_botao_apagar.disabled = _aberto.is_empty() or salvo == null or biblioteca.e_de_exemplo(_aberto)
	_botao_apagar.tooltip_text = "Apaga o arquivo do módulo" if not _botao_apagar.disabled else \
		"Só dá para apagar módulo seu, já salvo"
	_lista.deselect_all()
	for i: int in _lista.item_count:
		if _lista.get_item_metadata(i) == _aberto and aberto:
			_lista.select(i)
	if not aberto:
		return
	if _novo:
		_info.text = "Módulo novo, ainda não salvo. O id sai do nome ao salvar e não muda mais."
	else:
		_info.text = "id: %s · versão %d%s" % [_aberto, salvo.versao if salvo != null else 0,
			" · vem com o plugin: somente leitura. Use Copiar para mudar" if so_leitura else
			" · não salvo" if _tem_mudancas() else ""]
	_botao_salvar.disabled = so_leitura or not _tem_mudancas()
	_botao_descartar.disabled = so_leitura or not _tem_mudancas()
	var assinatura := JSON.stringify([_aberto, _novo, so_leitura, _rascunho.campos.map(func(c: Dictionary) -> Array:
		return [c["id"], c["tipo"]])])
	if assinatura != _assinatura:
		_assinatura = assinatura
		_refazer_campos(so_leitura)
	_sincronizar(so_leitura)


func _sincronizar(so_leitura: bool) -> void:
	_poe(_campo_nome, _rascunho.nome)
	_poe(_campo_descricao, _rascunho.descricao)
	_campo_nome.editable = not so_leitura
	_campo_descricao.editable = not so_leitura
	for c: Dictionary in _rascunho.campos:
		var linha: Dictionary = _linhas.get(c["id"], {})
		if linha.is_empty():
			continue
		_poe(linha["nome"], c["nome"])
		_poe(linha["dica"], c.get("dica", ""))
		if linha.has("opcoes"):
			_poe(linha["opcoes"], "\n".join(PackedStringArray(c.get("opcoes", []))))
		for limite: String in ["minimo", "maximo"]:
			if linha.has(limite):
				_poe(linha[limite], str(c[limite]) if c.has(limite) else "")


## Só troca o texto se mudou: repor o texto levaria o cursor para o começo enquanto se digita.
func _poe(controle: Control, texto: String) -> void:
	if controle.get("text") != texto:
		controle.set("text", texto)


func _refazer_campos(so_leitura: bool) -> void:
	for filho: Node in _caixa_campos.get_children():
		_caixa_campos.remove_child(filho)
		filho.queue_free()
	_linhas.clear()
	for i: int in _rascunho.campos.size():
		_caixa_campos.add_child(_montar_campo(_rascunho.campos[i], i, so_leitura))


func _montar_campo(c: Dictionary, indice: int, so_leitura: bool) -> Control:
	var id: String = c["id"]
	var cartao := PanelContainer.new()
	var caixa := VBoxContainer.new()
	cartao.add_child(caixa)
	var linhas := {}
	var primeira := HFlowContainer.new()
	caixa.add_child(primeira)
	var numero := Label.new()
	numero.text = "%d." % (indice + 1)
	primeira.add_child(numero)
	var nome := LineEdit.new()
	nome.placeholder_text = "nome do campo"
	nome.custom_minimum_size.x = 100
	nome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nome.tooltip_text = "id: %s (não muda, para os NPCs continuarem ligados ao campo)" % id
	nome.text_changed.connect(func(t: String) -> void: renomear_campo(id, t))
	primeira.add_child(nome)
	linhas["nome"] = nome
	var tipo := OptionButton.new()
	tipo.fit_to_longest_item = false
	for t: String in DefinicaoModulo.TIPOS:
		tipo.add_item(NOMES_DOS_TIPOS.get(t, t))
		tipo.set_item_metadata(tipo.item_count - 1, t)
		if t == c["tipo"]:
			tipo.select(tipo.item_count - 1)
	tipo.tooltip_text = "O tipo do campo"
	tipo.item_selected.connect(func(i: int) -> void: mudar_tipo(id, tipo.get_item_metadata(i)))
	primeira.add_child(tipo)
	var cima := _botao(primeira, "▲", "Sobe o campo", func() -> void: mover_campo(id, -1))
	cima.disabled = indice == 0
	var baixo := _botao(primeira, "▼", "Desce o campo", func() -> void: mover_campo(id, 1))
	baixo.disabled = indice == _rascunho.campos.size() - 1
	var remover := _botao(primeira, "✕", "Tira o campo (Ctrl+Z traz de volta). O que os NPCs escreveram nele fica guardado",
		func() -> void: remover_campo(id))
	var dica := LineEdit.new()
	dica.placeholder_text = "dica (o que escrever aqui)"
	dica.text_changed.connect(func(t: String) -> void: mudar_dica(id, t))
	caixa.add_child(dica)
	linhas["dica"] = dica
	if c["tipo"] == "numero":
		var faixa := HFlowContainer.new()
		caixa.add_child(faixa)
		for limite: String in ["minimo", "maximo"]:
			var caixa_limite := LineEdit.new()
			caixa_limite.placeholder_text = "sem " + limite.replace("minimo", "mínimo").replace("maximo", "máximo")
			caixa_limite.custom_minimum_size.x = 90
			caixa_limite.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			caixa_limite.text_changed.connect(func(t: String) -> void: mudar_limite(id, limite, t))
			faixa.add_child(caixa_limite)
			linhas[limite] = caixa_limite
			caixa_limite.editable = not so_leitura
	elif c["tipo"] != "sim_nao":
		var opcoes := TextEdit.new()
		opcoes.placeholder_text = "sugestões, uma por linha (só ideias: o NPC escreve o que quiser)"
		opcoes.custom_minimum_size.y = 56
		opcoes.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		opcoes.text_changed.connect(func() -> void: mudar_opcoes(id, opcoes.text))
		caixa.add_child(opcoes)
		linhas["opcoes"] = opcoes
		opcoes.editable = not so_leitura
	_linhas[id] = linhas
	if so_leitura:
		for controle: Control in [nome, dica, tipo, cima, baixo, remover]:
			if controle is LineEdit:
				controle.editable = false
			else:
				controle.disabled = true
	return cartao


func _dizer(texto: String, erro: bool = false, aviso: bool = false) -> void:
	_situacao.text = texto
	_situacao.visible = not texto.is_empty()
	if erro:
		_situacao.add_theme_color_override(&"font_color", COR_ERRO)
	elif aviso:
		_situacao.add_theme_color_override(&"font_color", COR_AVISO)
	else:
		_situacao.remove_theme_color_override(&"font_color")


func _curto(texto: String) -> String:
	texto = texto.replace("\n", " ")
	return texto if texto.length() <= 80 else texto.left(80) + "..."


func _montar_tela() -> void:
	var rolagem := ScrollContainer.new()
	rolagem.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(rolagem)
	var tudo := VBoxContainer.new()
	tudo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rolagem.add_child(tudo)

	var explicacao := Label.new()
	explicacao.text = ("Módulos são listas de campos para os NPCs: o que o seu jogo precisar. " +
		"Crie do zero, copie um de exemplo e mude, ou importe um arquivo .modulo.json. Depois escolha os " +
		"módulos de cada NPC na aba Módulos, à esquerda.")
	explicacao.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	explicacao.custom_minimum_size.x = 60
	tudo.add_child(explicacao)
	_erros_de_leitura = Label.new()
	_erros_de_leitura.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_erros_de_leitura.custom_minimum_size.x = 60
	_erros_de_leitura.add_theme_color_override(&"font_color", COR_AVISO)
	_erros_de_leitura.visible = false
	tudo.add_child(_erros_de_leitura)

	var botoes := HFlowContainer.new()
	tudo.add_child(botoes)
	_botao(botoes, "Novo", "Um módulo em branco", novo)
	_botao_copiar = _botao(botoes, "Copiar", "Um módulo novo igual ao aberto, para mudar", copiar)
	_botao(botoes, "Importar...", "Lê um arquivo .modulo.json", func() -> void: _dialogo_importar.popup_centered_ratio(0.6))
	_botao_exportar = _botao(botoes, "Exportar...", "Grava o módulo salvo num arquivo .modulo.json",
		func() -> void:
			_dialogo_exportar.current_file = _aberto + "." + DefinicaoModulo.EXTENSAO
			_dialogo_exportar.popup_centered_ratio(0.6))
	_botao_apagar = _botao(botoes, "Apagar", "Apaga o arquivo do módulo", pedir_apagar)
	_botao(botoes, "Reler", "Lê a pasta de módulos de novo", reler)

	_lista = ItemList.new()
	_lista.custom_minimum_size = Vector2(60, 110)
	_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lista.auto_height = false
	_lista.item_selected.connect(func(i: int) -> void:
		var id: String = _lista.get_item_metadata(i)
		if id != _aberto:
			abrir(id))
	tudo.add_child(_lista)

	_situacao = Label.new()
	_situacao.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_situacao.custom_minimum_size.x = 60
	_situacao.visible = false
	tudo.add_child(_situacao)

	_editor = VBoxContainer.new()
	_editor.visible = false
	tudo.add_child(_editor)
	_editor.add_child(HSeparator.new())
	_info = Label.new()
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.custom_minimum_size.x = 60
	_info.modulate = Color(1, 1, 1, 0.7)
	_editor.add_child(_info)
	_campo_nome = LineEdit.new()
	_campo_nome.placeholder_text = "nome do módulo"
	_campo_nome.text_changed.connect(mudar_nome)
	_editor.add_child(_campo_nome)
	_campo_descricao = LineEdit.new()
	_campo_descricao.placeholder_text = "para que serve (opcional)"
	_campo_descricao.text_changed.connect(mudar_descricao)
	_editor.add_child(_campo_descricao)
	var titulo := Label.new()
	titulo.text = "Campos"
	_editor.add_child(titulo)
	_caixa_campos = VBoxContainer.new()
	_editor.add_child(_caixa_campos)
	var novo_campo := HFlowContainer.new()
	_editor.add_child(novo_campo)
	_nome_do_campo_novo = LineEdit.new()
	_nome_do_campo_novo.placeholder_text = "nome do novo campo"
	_nome_do_campo_novo.custom_minimum_size.x = 100
	_nome_do_campo_novo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	novo_campo.add_child(_nome_do_campo_novo)
	_tipo_do_campo_novo = OptionButton.new()
	_tipo_do_campo_novo.fit_to_longest_item = false
	for t: String in DefinicaoModulo.TIPOS:
		_tipo_do_campo_novo.add_item(NOMES_DOS_TIPOS.get(t, t))
		_tipo_do_campo_novo.set_item_metadata(_tipo_do_campo_novo.item_count - 1, t)
	novo_campo.add_child(_tipo_do_campo_novo)
	var acrescentar := func() -> void:
		if not adicionar_campo(_nome_do_campo_novo.text, _tipo_do_campo_novo.get_item_metadata(_tipo_do_campo_novo.selected)).is_empty():
			_nome_do_campo_novo.text = ""
	_nome_do_campo_novo.text_submitted.connect(func(_t: String) -> void: acrescentar.call())
	_botao(novo_campo, "Adicionar campo", "Põe o campo no fim da lista", acrescentar)
	var gravar := HFlowContainer.new()
	_editor.add_child(gravar)
	_botao_salvar = _botao(gravar, "Salvar módulo", "Grava o módulo na pasta de módulos do projeto", func() -> void: salvar())
	_botao_descartar = _botao(gravar, "Descartar mudanças", "Volta ao módulo como está salvo (Ctrl+Z desfaz)", descartar)

	_dialogo_importar = FileDialog.new()
	_dialogo_importar.access = FileDialog.ACCESS_FILESYSTEM
	_dialogo_importar.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_dialogo_importar.title = "Importar módulo"
	_dialogo_importar.add_filter("*.%s" % DefinicaoModulo.EXTENSAO, "Módulo")
	_dialogo_importar.file_selected.connect(func(caminho: String) -> void: importar_arquivo(caminho))
	add_child(_dialogo_importar, false, Node.INTERNAL_MODE_BACK)
	_dialogo_exportar = FileDialog.new()
	_dialogo_exportar.access = FileDialog.ACCESS_FILESYSTEM
	_dialogo_exportar.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	_dialogo_exportar.title = "Exportar módulo"
	_dialogo_exportar.add_filter("*.%s" % DefinicaoModulo.EXTENSAO, "Módulo")
	_dialogo_exportar.file_selected.connect(func(caminho: String) -> void: exportar_para(caminho))
	add_child(_dialogo_exportar, false, Node.INTERNAL_MODE_BACK)
	_dialogo_substituir = ConfirmationDialog.new()
	_dialogo_substituir.title = "Módulo repetido"
	_dialogo_substituir.ok_button_text = "Substituir"
	_dialogo_substituir.confirmed.connect(func() -> void: importar_arquivo(_importar_pendente, true))
	add_child(_dialogo_substituir, false, Node.INTERNAL_MODE_BACK)
	_dialogo_apagar = ConfirmationDialog.new()
	_dialogo_apagar.title = "Apagar módulo"
	_dialogo_apagar.ok_button_text = "Apagar"
	_dialogo_apagar.confirmed.connect(func() -> void: apagar())
	add_child(_dialogo_apagar, false, Node.INTERNAL_MODE_BACK)
	_dialogo_descartar = ConfirmationDialog.new()
	_dialogo_descartar.title = "Mudanças não salvas"
	_dialogo_descartar.ok_button_text = "Descartar"
	_dialogo_descartar.confirmed.connect(func() -> void: _ao_confirmar.call())
	_dialogo_descartar.canceled.connect(_atualizar)
	add_child(_dialogo_descartar, false, Node.INTERNAL_MODE_BACK)


func _botao(pai: Control, texto: String, dica: String, acao: Callable) -> Button:
	var botao := Button.new()
	botao.text = texto
	botao.tooltip_text = dica
	botao.pressed.connect(acao)
	pai.add_child(botao)
	return botao
