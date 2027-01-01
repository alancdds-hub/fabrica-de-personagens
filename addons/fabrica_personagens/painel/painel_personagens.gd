@tool
extends HSplitContainer
## Aba "Personagens": escolhe base, peças e cores, sorteia, mostra a prévia e salva ou abre receitas.
## À direita, a aba "Lote" (lote_painel.gd) gera muitos de uma vez.
## Também guarda o histórico dos sorteios e os favoritos, lê e copia o código DNA, compara dois NPCs,
## tira fotos e recarrega o NPC quando o arquivo da receita muda por fora (modo conversa).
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
const Comparador := preload("comparador.gd")
const Dna := preload("../nucleo/dna.gd")
const Colecao := preload("../nucleo/colecao.gd")
const EstudioFotos := preload("estudio_fotos.gd")
const Regiao := preload("../nucleo/regiao.gd")
const Ficha := preload("../nucleo/ficha.gd")
const LotePainel := preload("lote_painel.gd")
const FamiliaPainel := preload("familia_painel.gd")
const ModulosDoNpc := preload("modulos_do_npc.gd")
const ModulosPainel := preload("modulos_painel.gd")
const BibliotecaModulos := preload("../nucleo/biblioteca_modulos.gd")
const DefinicaoModulo := preload("../nucleo/definicao_modulo.gd")
const ValoresModulos := preload("../nucleo/valores_modulos.gd")
const TravaCrianca := preload("../nucleo/trava_crianca.gd")
const Infancia := preload("../nucleo/infancia.gd")
const Etiquetas := preload("../nucleo/etiquetas.gd")
const Idades := preload("../nucleo/idades.gd")
const CorpoPainel := preload("corpo_painel.gd")
const ExpressaoPainel := preload("expressao_painel.gd")
const CamadasPainel := preload("camadas_painel.gd")
const Camadas := preload("../nucleo/camadas.gd")
const Desenhos := preload("../nucleo/desenhos.gd")
const MarcasVivas := preload("../execucao/marcas_vivas.gd")
const Poses := preload("../nucleo/poses.gd")
const Expressoes := preload("../nucleo/expressoes.gd")
const Retratos := preload("retratos.gd")
const AssarPainel := preload("assar_painel.gd")

const DICA_DA_SEMENTE := "Digite um número de 0 a %d e aperte Enter" % Sorteador.SEMENTE_MAXIMA
const TEXTO_NENHUMA := "(nenhuma)"
const TEXTO_SEM_EMBLEMA := "Sem emblema"
const TEXTO_LIVRE := "Livre (qualquer peça)"
const TEXTO_SEM_REGIAO := "(sem região)"
const LADO_MINIATURA := 96
## Sorteios guardados; passando disto, o mais antigo sai.
const LIMITE_DO_HISTORICO := 100
const FOTOS_DA_FOLHA := 20
## Lado máximo das texturas na folha: cada foto tem 640 pontos de altura, e todas as peças de uma base em tamanho cheio somam uns 700 MB.
const TEXTURA_DA_FOLHA := 1024
## De quanto em quanto tempo o arquivo da receita aberta é olhado, em segundos.
const INTERVALO_DO_VIGIA := 0.5
## Enquanto um slider de forma é arrastado, o NPC é montado de novo no máximo a cada tanto (cada valor novo custa uns
## 45 ms de malha): o resto só espera a próxima montagem, que sempre usa o último valor.
const ESPERA_ENTRE_MONTAGENS_MS := 80

## EditorUndoRedoManager. Nulo fora do editor: as mudanças valem, só não há como desfazer.
var undo: Object:
	set(valor):
		undo = valor
		if modulos_tela != null:
			modulos_tela.undo = valor
var receita: ReceitaNpc
var previa: Previa3D
var comparador: Comparador
var lote: LotePainel
## Aba Família: escolhe os dois pais e gera os filhos.
var familia: FamiliaPainel
## Os módulos do NPC da tela (aba Módulos, à esquerda) e a tela que cria e importa módulos (à direita).
var modulos_npc: ModulosDoNpc
var corpo: CorpoPainel
## Aba Expressão: expressão, pose, olhar e retratos.
var expressao_aba: ExpressaoPainel
## Aba Camadas: tatuagem e bordado (da receita) e as marcas de estado (só na prévia).
var camadas_aba: CamadasPainel
## Só da prévia (não vai para a receita): ver em T, piscar e olhar andando, e para onde ele olha.
var _previa_em_t := false
## Marcas de estado à mostra na prévia, no formato do .estado.json. Nunca vão para a receita.
var _marcas_da_previa: Dictionary = {}
var _previa_animando := false
var _olhar_da_previa := "frente"
var modulos_tela: ModulosPainel
## Os módulos que o projeto tem. Criada ao abrir a aba, na pasta de módulos dos ajustes do projeto.
var biblioteca: BibliotecaModulos
## Onde ficam os módulos do projeto. Vazio = o padrão dos ajustes.
var pasta_modulos := ""
## Onde o histórico e os favoritos são gravados. Vazio = o padrão, decidido quando a aba abre: o
## histórico fica nos dados do usuário e os favoritos na pasta de receitas do projeto.
var arquivo_historico := ""
var arquivo_favoritos := ""
## Onde as fotos são salvas. Vazio = a pasta dos ajustes do projeto.
var pasta_fotos := ""
var estudio: EstudioFotos

var _bases: Array[PerfilDeBase] = []
var _perfis_de_sorteio: Array[PerfilDeSorteio] = []
var _regioes: Array[Regiao] = []
var _perfil: PerfilDeBase
var _catalogo: CatalogoPecas
## Um por base: guarda as peças já lidas ao trocar de base e voltar.
var _montadores: Dictionary[String, Montador] = {}
## Cada "Nova" ou "Abrir" é um documento: {caminho, salvo (receita como está no disco), avisos,
## texto (o arquivo como foi visto da última vez)}.
## O desfazer volta de um documento para o outro sem perder o que cada um tem salvo.
var _documentos: Array[Dictionary] = []
var _documento := -1
var _ja_abriu := false
var _pasta_relatorios := ""
var _miniaturas: Dictionary[String, Texture2D] = {}
var _sorte := RandomNumberGenerator.new()
var _ao_confirmar := Callable()
var _historico: Colecao
var _favoritos: Colecao
## O NPC (_chave_do_favorito) -> o DNA com que ele foi guardado, para não reler o arquivo a cada mudança.
var _dnas_favoritos: Dictionary[String, String] = {}
## Os dois lados da comparação (A e B): a receita fixada em cada um, ou vazio.
var _lados: Array[Dictionary] = [{}, {}]
## O que cada prévia da comparação está mostrando.
var _na_comparacao: Array[Dictionary] = [{}, {}]
## Versão do arquivo esperando decisão, por haver mudança não salva: {documento, receita, avisos}.
var _do_arquivo: Dictionary = {}
var _fotografando := false
var _arrastando_forma := false
var _ultima_montagem_ms := 0
var _montagem_pendente := false
var _espera_da_montagem: Timer

var _lista_bases: OptionButton
var _lista_perfis: OptionButton
var _lista_regioes: OptionButton
var _caixa_crianca: CheckBox
var _aviso_crianca: Label
var _campo_nome: LineEdit
## campo da ficha -> {texto, trava}
var _linhas_ficha: Dictionary[String, Dictionary] = {}
var _campo_etiquetas: LineEdit
var _menu_etiquetas: MenuButton
var _texto_etiquetas: Label
var _campo_semente: LineEdit
var _caixa_pecas: VBoxContainer
var _caixa_cores: VBoxContainer
var _campo_dna: LineEdit
var _botao_favorito: Button
var _lista_historico: ItemList
var _lista_favoritos: ItemList
var _botao_comparar: CheckButton
## À direita: "NPC" (prévia) e "Lote".
var _abas_direita: TabContainer
## encaixe -> {lista, trava}
var _linhas_pecas: Dictionary[String, Dictionary] = {}
## alvo -> {trava, seletor, original, amostras}
var _linhas_cores: Dictionary[String, Dictionary] = {}
var _caixa_emblema: VBoxContainer
var _lista_emblemas: OptionButton
var _lista_lugares: OptionButton
var _trava_emblema: Button
## "cor_1" (fundo) e "cor_2" (desenho) do emblema.
var _cores_do_emblema: Dictionary[String, ColorPickerButton] = {}
var _aviso_queda: Button
var _aviso_arquivo: VBoxContainer
var _texto_aviso_arquivo: Label
var _rotulo_arquivo: Label
var _botoes_de_foto: Array[Button] = []
var _situacao: Label
## A barra de assar (progresso, cancelar e o que não passou).
var assar: AssarPainel
var _botao_assar: Button
## Assar um NPC ainda não salvo abre a janela de salvar e continua daqui.
var _assar_ao_salvar := false
var _dialogo_abrir: FileDialog
var _dialogo_salvar: FileDialog
var _dialogo_descartar: ConfirmationDialog
var _dialogo_tirar_modulo: ConfirmationDialog
var _modulo_a_tirar := ""


func _init() -> void:
	name = "Personagens"
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split_offset = 390
	_sorte.randomize()
	_montar_coluna()
	_montar_previa()
	estudio = EstudioFotos.new()
	add_child(estudio, false, Node.INTERNAL_MODE_BACK)
	var vigia := Timer.new()
	vigia.wait_time = INTERVALO_DO_VIGIA
	vigia.autostart = true
	vigia.timeout.connect(func() -> void:
		if is_visible_in_tree():
			verificar_arquivo())
	add_child(vigia, false, Node.INTERNAL_MODE_BACK)
	_espera_da_montagem = Timer.new()
	_espera_da_montagem.one_shot = true
	_espera_da_montagem.timeout.connect(_montar_o_que_esperava)
	add_child(_espera_da_montagem, false, Node.INTERNAL_MODE_BACK)
	_dialogo_abrir = _criar_dialogo(FileDialog.FILE_MODE_OPEN_FILE, "Abrir receita", abrir_receita)
	_dialogo_salvar = _criar_dialogo(FileDialog.FILE_MODE_SAVE_FILE, "Salvar receita", salvar_receita)
	_dialogo_salvar.canceled.connect(func() -> void: _assar_ao_salvar = false)
	_dialogo_descartar = ConfirmationDialog.new()
	_dialogo_descartar.title = "Mudanças não salvas"
	_dialogo_descartar.dialog_text = "A receita atual tem mudanças que não foram salvas. Continuar sem salvar?"
	_dialogo_descartar.ok_button_text = "Continuar sem salvar"
	_dialogo_descartar.confirmed.connect(func() -> void: _ao_confirmar.call())
	_dialogo_descartar.canceled.connect(_marcar_base)
	add_child(_dialogo_descartar, false, Node.INTERNAL_MODE_BACK)
	_dialogo_tirar_modulo = ConfirmationDialog.new()
	_dialogo_tirar_modulo.title = "Tirar o módulo do NPC"
	_dialogo_tirar_modulo.ok_button_text = "Tirar"
	_dialogo_tirar_modulo.confirmed.connect(func() -> void: tirar_modulo(_modulo_a_tirar, true))
	add_child(_dialogo_tirar_modulo, false, Node.INTERNAL_MODE_BACK)


## Chamado quando a aba aparece. Só aqui lê catálogo e modelos: abrir o editor não fica mais lento.
func ao_abrir() -> void:
	if _ja_abriu:
		return
	_ja_abriu = true
	if biblioteca == null:
		biblioteca = BibliotecaModulos.new(pasta_modulos)
	modulos_tela.configurar(biblioteca, func() -> Dictionary: return {} if receita == null else receita.modulos)
	_bases = Configuracao.carregar_bases()
	for perfil: PerfilDeBase in _bases:
		_lista_bases.add_item(perfil.nome)
	if arquivo_historico.is_empty():
		arquivo_historico = "user://fabrica_personagens/historico.json"
	if arquivo_favoritos.is_empty():
		arquivo_favoritos = Configuracao.pasta_receitas().path_join("favoritos.json")
	if pasta_fotos.is_empty():
		pasta_fotos = Configuracao.pasta_fotos()
	_historico = Colecao.new(arquivo_historico, LIMITE_DO_HISTORICO)
	_favoritos = Colecao.new(arquivo_favoritos)
	_perfis_de_sorteio = Configuracao.carregar_perfis_de_sorteio()
	Etiquetas.do_projeto(true)
	_encher_menu_de_etiquetas()
	_lista_perfis.add_item(TEXTO_LIVRE)
	for perfil_npc: PerfilDeSorteio in _perfis_de_sorteio:
		_lista_perfis.add_item(perfil_npc.nome)
	_regioes = Configuracao.carregar_regioes()
	_lista_regioes.add_item(TEXTO_SEM_REGIAO)
	for regiao: Regiao in _regioes:
		_lista_regioes.add_item(regiao.nome)
	lote.configurar(func() -> ReceitaNpc: return null if receita == null else _copia(), _bases,
		_perfis_de_sorteio, _regioes)
	familia.configurar(func() -> ReceitaNpc: return null if receita == null else _copia(),
		func() -> Array[Dictionary]: return _favoritos.itens(),
		func() -> Array: return biblioteca.modulos(),
		func() -> bool: return _bases.any(func(base: PerfilDeBase) -> bool: return _montador(base).catalogo.tem_infantis()),
		_bases, _perfis_de_sorteio, _regioes)
	var falta := CarregadorModelo.falta_importador()
	if not falta.is_empty():
		_dizer(falta)
	elif _bases.is_empty():
		_dizer("Nenhuma base em %s" % Configuracao.PASTA_BASES)
	else:
		var mudou := _registrar_catalogo()
		nova_receita(_bases[0])
		_atualizar_listas()
		if not mudou.is_empty():
			_dizer(mudou)


## Peças que entraram ou saíram desde a última vez viram uma versão nova do catálogo. Só no editor: teste
## e linha de comando não gravam no plugin (para eles há ferramentas/godot/registrar_catalogo.gd).
func _registrar_catalogo() -> String:
	if not Engine.is_editor_hint():
		return ""
	var instaladas: Array[Dictionary] = []
	for perfil: PerfilDeBase in _bases:
		var catalogo := _montador(perfil).catalogo
		if catalogo.erro.is_empty():
			instaladas.append(catalogo.para_registro(_perfis_de_sorteio))
	var versoes := _montador(_bases[0]).catalogo.versoes
	var mudou := versoes.registrar(instaladas)
	return versoes.erro if mudou.is_empty() else mudou


func mostrar_quedas(relatorios: PackedStringArray, pasta: String) -> void:
	_pasta_relatorios = pasta
	_aviso_queda.visible = not relatorios.is_empty()


## Assa o NPC da tela para o jogo. O que ainda não foi gravado é salvo antes, no arquivo dele; sem arquivo, abre a janela de
## salvar e assa em seguida. Devolve o Assador.Resultado, ou null se não chegou a assar.
func assar_npc() -> RefCounted:
	if receita == null or assar.assando() or _fotografando or not _catalogo.erro.is_empty():
		return null
	if _aviso_arquivo.visible:
		_dizer("O arquivo mudou por fora: escolha primeiro com qual ficar")
		return null
	var caminho: String = _documentos[_documento]["caminho"]
	if caminho.is_empty():
		_assar_ao_salvar = true
		_dizer("Salve o NPC: é ao salvar que ele ganha o id que o jogo usa. Depois ele é assado")
		_abrir_dialogo(_dialogo_salvar)
		return null
	if tem_mudancas() or receita.id.is_empty() or not FileAccess.file_exists(caminho):
		salvar_receita(caminho)
		if receita.id.is_empty() or tem_mudancas():
			return null
	_ocupar_estudio(true)
	_botao_assar.disabled = true
	_dizer("Assando...")
	var feitos: Array = await assar.assar([_copia()], estudio, _montador(_perfil))
	_botao_assar.disabled = false
	_ocupar_estudio(false)
	_dizer(AssarPainel.resumo(feitos, 1, assar.pasta_npcs if not assar.pasta_npcs.is_empty() else Configuracao.pasta_npcs()))
	return null if feitos.is_empty() else feitos[0]


func nova_receita(perfil: PerfilDeBase) -> void:
	var nova := ReceitaNpc.new()
	nova.usar_base(perfil)
	# Perfil e região continuam escolhidos: quem está fazendo guardas do litoral faz mais deles.
	if receita != null:
		nova.perfil = receita.perfil
		nova.classe = receita.classe
		nova.regiao = receita.regiao
	nova.catalogo = _montador(perfil).catalogo.versoes.atual()
	# Na base em que ninguém aparece sem rosto nem sem roupa, a receita já nasce com eles.
	nova.pecas.merge(perfil.pecas_fixas)
	nova.pecas.merge(perfil.pecas_iniciais, true)
	_abrir_documento("Nova receita", nova, "")


func abrir_receita(caminho: String) -> void:
	var texto := FileAccess.get_file_as_string(caminho)
	var lida: ReceitaNpc = ReceitaNpc.de_texto(texto)["receita"]
	if lida == null:
		_dizer("Não consegui ler %s" % caminho.get_file())
		return
	if _perfil_de(lida.base) == null:
		_dizer("%s usa a base \"%s\", que não está instalada" % [caminho.get_file(), lida.base])
		return
	_abrir_documento("Abrir receita", lida, caminho, texto)


func salvar_receita(caminho: String) -> void:
	# O diálogo pode devolver "ana", "ana.json" ou "ana.npc.json".
	if not caminho.ends_with("." + ReceitaNpc.EXTENSAO):
		caminho = caminho.trim_suffix(".json").trim_suffix(".npc") + "." + ReceitaNpc.EXTENSAO
	# O id é do NPC, não do arquivo. Salvar por cima de um NPC que já existe continua sendo ele; salvar com
	# outro nome, com o arquivo antigo ainda lá, faz um NPC novo; sem o antigo, é só mudança de nome.
	var id_antes := receita.id
	var anterior: String = _documentos[_documento]["caminho"]
	var do_destino := ReceitaNpc.id_do_arquivo(caminho)
	if not do_destino.is_empty():
		receita.id = do_destino
	elif not anterior.is_empty() and anterior != caminho and ReceitaNpc.id_do_arquivo(anterior) == receita.id:
		receita.id = ""
	var err := receita.salvar(caminho)
	if err != OK:
		receita.id = id_antes
		_dizer("Não consegui salvar %s: %s" % [caminho, error_string(err)])
		return
	_documentos[_documento]["caminho"] = caminho
	_marcar_no_disco(caminho, FileAccess.get_file_as_string(caminho), receita.para_dicionario())
	_fechar_aviso_do_arquivo()
	_atualizar_rotulo_do_arquivo()
	_dizer("Salvo em %s" % caminho)
	if _assar_ao_salvar:
		_assar_ao_salvar = false
		assar_npc.call_deferred()


## Olha o arquivo da receita aberta. Se mudou por fora (o Claude no VS Code, um editor de texto),
## recarrega a prévia; se houver mudança não salva na aba, avisa antes e deixa escolher.
func verificar_arquivo() -> void:
	if receita == null:
		return
	var caminho: String = _documentos[_documento]["caminho"]
	if caminho.is_empty() or not FileAccess.file_exists(caminho):
		return
	var texto := FileAccess.get_file_as_string(caminho)
	# Outro programa com o arquivo aberto: fica para a próxima volta.
	if FileAccess.get_open_error() != OK or texto == _documentos[_documento]["texto"]:
		return
	var nome := caminho.get_file()
	var lida := ReceitaNpc.de_texto(texto)
	var nova: ReceitaNpc = lida["receita"]
	if nova == null or _perfil_de(nova.base) == null:
		# Guarda o texto para avisar uma vez só; quando o arquivo ficar inteiro, ele muda de novo.
		_documentos[_documento]["texto"] = texto
		var porque: String = lida["erro"] if nova == null else "base \"%s\" não instalada" % nova.base
		_dizer("%s mudou, mas está inválido ou pela metade (%s). Mantive o NPC atual" % [nome, porque])
		return
	var havia_mudancas := tem_mudancas()
	if nova.id.is_empty() and not receita.id.is_empty():
		nova.id = receita.id
		nova.avisos.append("O arquivo ficou sem o id do NPC; salve para gravá-lo de volta")
	var dados: Dictionary = nova.para_dicionario()
	_marcar_no_disco(caminho, texto, dados)
	if dados == receita.para_dicionario():
		_fechar_aviso_do_arquivo()
		_atualizar_rotulo_do_arquivo()
		_dizer("%s está igual ao que está na tela" % nome)
	elif havia_mudancas:
		_do_arquivo = {"documento": _documento, "receita": dados, "avisos": nova.avisos.duplicate()}
		_texto_aviso_arquivo.text = ("%s mudou fora do Godot, e há mudanças não salvas aqui. " +
			"Nada foi trocado. O que você quer?") % nome
		_aviso_arquivo.visible = true
		_atualizar_rotulo_do_arquivo()
		_dizer("")
	else:
		_recarregar(dados, nova.avisos, "Recarreguei %s (mudou fora do Godot). Ctrl+Z volta" % nome)


## Resposta ao aviso: troca o NPC da aba pelo do arquivo. Ctrl+Z traz o trabalho de volta.
func carregar_do_arquivo() -> void:
	if _do_arquivo.is_empty() or _do_arquivo["documento"] != _documento:
		return
	var pedido := _do_arquivo
	_fechar_aviso_do_arquivo()
	_recarregar(pedido["receita"], pedido["avisos"], "Carreguei o arquivo. Ctrl+Z traz de volta o que você tinha")


## Resposta ao aviso: fica com o trabalho da aba; o arquivo só muda se salvar.
func ficar_com_o_meu() -> void:
	_fechar_aviso_do_arquivo()
	_dizer("Mantive o seu NPC. Salvar grava por cima do que está no arquivo")


func _recarregar(dados: Dictionary, avisos: PackedStringArray, mensagem: String) -> void:
	_fechar_aviso_do_arquivo()
	_documentos[_documento]["avisos"] = avisos.duplicate()
	_mudar("Recarregar do arquivo", ReceitaNpc.de_dicionario(dados))
	_atualizar_rotulo_do_arquivo()
	var linhas := PackedStringArray([mensagem]) + receita.avisos
	if _montadores.has(_perfil.id):
		linhas.append_array(_montadores[_perfil.id].avisos)
	_dizer("\n".join(linhas))


## O que está no disco, para todos os documentos abertos desse arquivo.
func _marcar_no_disco(caminho: String, texto: String, dados: Dictionary) -> void:
	for documento: Dictionary in _documentos:
		if documento["caminho"] == caminho:
			documento["texto"] = texto
			documento["salvo"] = dados.duplicate(true)
			documento["id"] = dados.get("id", "")
	receita.id = _documentos[_documento]["id"]


func _fechar_aviso_do_arquivo() -> void:
	_do_arquivo = {}
	_aviso_arquivo.visible = false


func _atualizar_rotulo_do_arquivo() -> void:
	var caminho: String = _documentos[_documento]["caminho"]
	# Sem arquivo, a linha some: a coluna é apertada em tela pequena.
	_rotulo_arquivo.visible = not caminho.is_empty()
	if caminho.is_empty():
		return
	_rotulo_arquivo.text = "Arquivo: %s%s" % [caminho.get_file(), " (não salvo)" if tem_mudancas() else ""]
	_rotulo_arquivo.tooltip_text = "%s\nA prévia recarrega quando ele muda" % ProjectSettings.globalize_path(caminho)


func tem_mudancas() -> bool:
	return receita != null and receita.para_dicionario() != _documentos[_documento]["salvo"]


func vestir(encaixe: String, id: String) -> void:
	var crianca := receita.e_crianca()
	if not id.is_empty() and not _catalogo.serve(id, crianca):
		# A trava de criança: nem à mão se veste peça de adulto numa criança, nem peça infantil num adulto.
		_dizer(("Criança só veste peça infantil: %s fica de fora" if crianca
			else "%s é peça infantil, e adulto não a veste") % id)
		_atualizar_controles()
		return
	var nova := _copia()
	nova.vestir(encaixe, id, _perfil)
	# Criança nunca fica sem roupa: tirou uma peça que faz falta, entra outra na hora.
	var inteira := Infancia.completar(nova, _catalogo)
	var entrou := PackedStringArray()
	for outro: String in inteira.pecas:
		if inteira.pecas[outro] != nova.pecas.get(outro, ""):
			entrou.append("%s (%s)" % [_perfil.rotulo(outro).to_lower(), inteira.pecas[outro]])
	_mudar("Trocar " + _perfil.rotulo(encaixe).to_lower(), inteira)
	_atualizar_controles()
	if not entrou.is_empty():
		_dizer("Criança não fica sem roupa: pus %s" % ", ".join(entrou))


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


## Muda um campo do emblema ("desenho", "lugar", "cor_1", "cor_2"). Desenho vazio tira o emblema; trocar o
## desenho volta às cores dele.
func mudar_emblema(campo: String, valor: String, juntar: bool = false) -> void:
	if receita.e_crianca():
		_dizer("Criança não usa emblema")
		_atualizar_controles()
		return
	var nova := _copia()
	if campo == "desenho":
		nova.emblema.erase("cor_1")
		nova.emblema.erase("cor_2")
	nova.emblema[campo] = valor
	if str(nova.emblema.get("desenho", "")).is_empty():
		nova.emblema = {}
	_mudar("Mudar o emblema: " + campo, nova, _documento, juntar)


## Muda uma forma ou um controle de conjunto (o peso). Valor zero tira a forma da receita. Arrastar um slider junta
## tudo num passo só do Ctrl+Z (`juntar`).
func mudar_forma(id: String, valor: float, juntar: bool = false) -> void:
	if receita == null:
		return
	var e_conjunto := _perfil.conjuntos.has(id)
	if not e_conjunto and not _perfil.formas.has(id):
		_dizer("Esta base não tem a forma \"%s\"" % id)
		return
	if receita.e_crianca():
		_dizer("Criança não usa formas de adulto")
		_atualizar_controles()
		return
	var dados: Dictionary = _perfil.conjuntos[id] if e_conjunto else _perfil.formas[id]
	var limites := _perfil.limites_do_conjunto(id) if e_conjunto else _perfil.limites_da_forma(id)
	valor = snappedf(clampf(valor, limites.x, limites.y), 0.01)
	var nova := _copia()
	if absf(valor) < 0.005:
		nova.formas.erase(id)
	else:
		nova.formas[id] = valor
	_mudar("Mudar a forma: " + str(dados.get("nome", id)), nova, _documento, juntar)


## Muda a altura (a escala do personagem inteiro; 1 = como veio do modelo).
func mudar_altura(valor: float, juntar: bool = false) -> void:
	if receita == null:
		return
	if receita.e_crianca():
		_dizer("Criança não usa a altura de adulto")
		_atualizar_controles()
		return
	var limites := _perfil.limites_da_altura()
	var nova := _copia()
	nova.altura = snappedf(clampf(valor, limites.x, limites.y), 0.01)
	_mudar("Mudar a altura", nova, _documento, juntar)


## Jovem, adulto ou velho: a mesma pessoa em outra idade (nucleo/idades.gd). "adulto" volta ao NPC como foi feito.
func mudar_idade(id: String) -> void:
	if receita == null:
		return
	if receita.e_crianca():
		_dizer("Criança é outra coisa: desligue a opção Criança antes de escolher a idade")
		_atualizar_controles()
		return
	var idades: Idades = Idades.do_projeto()
	if idades.achar(id).is_empty():
		_dizer("Não conheço a idade \"%s\"" % id)
		_atualizar_controles()
		return
	var nova := _copia()
	nova.idade = "" if id == Idades.ADULTO else id
	_mudar("Mudar a idade: " + idades.nome_de(id, nova.sexo).to_lower(), nova)


## A expressão padrão do NPC (nucleo/expressoes.gd). "neutro" tira a da receita. Criança só usa as de criança.
func mudar_expressao(id: String) -> void:
	if receita == null:
		return
	var expressoes: Expressoes = Expressoes.do_projeto()
	if not expressoes.conhece(id):
		_dizer("Não conheço a expressão \"%s\"" % id)
		_atualizar_controles()
		return
	if receita.e_crianca() and not expressoes.serve_a_crianca(id):
		_dizer("Criança não usa a expressão %s" % expressoes.nome_de(id, receita.sexo).to_lower())
		_atualizar_controles()
		return
	var nova := _copia()
	nova.expressao = "" if id == Expressoes.NEUTRO else id
	if nova.expressao.is_empty():
		nova.expressao_forca = 1.0
	_mudar("Mudar a expressão: " + expressoes.nome_de(id, nova.sexo).to_lower(), nova)


## O quanto da expressão aparece (0 a 1).
func mudar_forca_da_expressao(valor: float, juntar: bool = false) -> void:
	if receita == null:
		return
	var nova := _copia()
	nova.expressao_forca = snappedf(clampf(valor, 0.0, 1.0), 0.01)
	_mudar("Mudar a força da expressão", nova, _documento, juntar)


## A pose de repouso do NPC (nucleo/poses.gd). "natural" tira a da receita. Criança só usa as de criança.
func mudar_pose(id: String) -> void:
	if receita == null:
		return
	var poses: Poses = Poses.do_projeto()
	if not poses.conhece(id):
		_dizer("Não conheço a pose \"%s\"" % id)
		_atualizar_controles()
		return
	if receita.e_crianca() and not poses.serve_a_crianca(id):
		_dizer("Criança não usa a pose %s" % poses.nome_de(id, receita.sexo).to_lower())
		_atualizar_controles()
		return
	var nova := _copia()
	nova.pose = "" if id == Poses.PADRAO else id
	_mudar("Mudar a pose: " + poses.nome_de(id, nova.sexo).to_lower(), nova)


## Troca a lista de camadas da receita (nucleo/camadas.gd), já na ordem. Criança só aceita as de criança.
func mudar_camadas(acao: String, lista: Array, juntar: bool = false) -> void:
	if receita == null:
		return
	if receita.e_crianca() and not lista.all(TravaCrianca.serve_a_camada):
		_dizer("Criança não usa essa camada")
		_atualizar_controles()
		return
	var nova := _copia()
	nova.decalques = lista.slice(0, Camadas.CAMADAS_MAXIMO)
	_mudar(acao, nova, _documento, juntar)


## Só da prévia: as marcas de estado (sujeira, luto...) que o NPC mostra agora.
func marcar_na_previa(marcas: Dictionary) -> void:
	_marcas_da_previa = marcas
	_compor_previa()


## Lê de novo os desenhos e as marcas do projeto (um PNG novo na pasta) e atualiza a aba e a prévia.
func reler_desenhos() -> void:
	var desenhos: Desenhos = Desenhos.do_projeto(true)
	camadas_aba.reler()
	_atualizar_controles()
	if previa.personagem() != null:
		_montador(_perfil).repintar(previa.personagem(), receita)
		_compor_previa()
	_dizer("%d desenhos e %d marcas." % [desenhos.dados["desenhos"].size(), desenhos.dados["marcas"].size()] if desenhos.erros.is_empty()
		else "\n".join(desenhos.erros))


func abrir_pasta_de_desenhos() -> void:
	var pasta := Configuracao.pasta_desenhos()
	if DirAccess.make_dir_recursive_absolute(pasta) == OK or DirAccess.dir_exists_absolute(pasta):
		OS.shell_open(ProjectSettings.globalize_path(pasta))
	else:
		_dizer("Não consegui criar a pasta %s" % pasta)


## Só da prévia: ver em T, piscar e olhar andando, e para onde olha.
func ver_em_t(ligado: bool) -> void:
	_previa_em_t = ligado
	if previa.personagem() != null:
		_remontar_pose_da_previa()


func animar_previa(ligado: bool) -> void:
	_previa_animando = ligado
	previa.animar(ligado)
	var rosto := _rosto_da_previa()
	if rosto != null:
		rosto.ativo = ligado
		_expressao_na_previa()


func olhar_na_previa(modo: String) -> void:
	_olhar_da_previa = modo
	_expressao_na_previa()
	previa.atualizar()


## A pose e a expressão da receita no personagem que está na prévia (a menos que se peça o T).
func _compor_previa() -> void:
	var personagem := previa.personagem()
	if personagem == null or receita == null:
		return
	Camadas.marcar(personagem, _marcas_da_previa, _perfil)
	_remontar_pose_da_previa()


func _remontar_pose_da_previa() -> void:
	var personagem := previa.personagem()
	if personagem == null or receita == null:
		return
	var poses: Poses = Poses.do_projeto()
	if _previa_em_t:
		var esqueleto := personagem.find_child(_perfil.nome_esqueleto, true, false) as Skeleton3D
		if esqueleto != null:
			Poses.liberar_ossos(esqueleto)
		personagem.set_meta(&"pose", "")
	else:
		poses.aplicar(personagem, receita, _perfil, _montador(_perfil).itens)
		if _marcas_na_previa() != null:
			_marcas_na_previa().deitar_de_novo()
	_expressao_na_previa()
	previa.atualizar()


func _marcas_na_previa() -> MarcasVivas:
	var personagem := previa.personagem()
	return personagem.get_node_or_null(NodePath(MarcasVivas.NOME_DO_NO)) as MarcasVivas if personagem != null else null


func _rosto_da_previa() -> Node:
	var personagem := previa.personagem()
	return personagem.get_node_or_null(^"RostoVivo") if personagem != null else null


## A expressão da receita e o olhar escolhido, no rosto da prévia (parado, a menos que "piscar e olhar andando" esteja ligado).
func _expressao_na_previa() -> void:
	var personagem := previa.personagem()
	if personagem == null or receita == null:
		return
	var expressoes: Expressoes = Expressoes.do_projeto()
	var rosto := expressoes.rosto_de(personagem, receita.semente)
	if rosto == null:
		return
	rosto.ativo = _previa_animando
	var id := receita.expressao if expressoes.conhece(receita.expressao) else Expressoes.NEUTRO
	var forca := receita.expressao_forca
	# A cara que a marca pede (o ferido, o luto) vale só enquanto ela está à mostra.
	var pedida: Dictionary = _marcas_na_previa().expressao_pedida() if _marcas_na_previa() != null else {}
	if not pedida.is_empty():
		id = pedida["id"]
		forca = pedida["forca"]
	rosto.expressao(id, forca, 0.18 if _previa_animando else 0.0)
	match _olhar_da_previa:
		"camera":
			rosto.olhar_para(previa.posicao_da_camera())
		"esquerda":
			rosto.olhar_na_direcao(25.0, 0.0)
		"direita":
			rosto.olhar_na_direcao(-25.0, 0.0)
		"cima":
			rosto.olhar_na_direcao(0.0, -14.0)
		"baixo":
			rosto.olhar_na_direcao(0.0, 14.0)
		_:
			rosto.parar_de_olhar()
	if not _previa_animando:
		rosto.olhar_ja()


## Volta ao zero as formas dadas, ou todas (e o peso e a altura) se a lista vier vazia. Formas que a base não
## conhece, e a idade, ficam como estão.
func zerar_formas(ids: PackedStringArray = PackedStringArray()) -> void:
	if receita == null or receita.e_crianca():
		return
	var nova := _copia()
	var todos := ids.is_empty()
	var alvo: PackedStringArray = ids
	if todos:
		alvo = PackedStringArray(_perfil.formas.keys() + _perfil.conjuntos.keys())
		nova.altura = 1.0
	elif ids.has("altura"):
		nova.altura = 1.0
	for id: String in alvo:
		nova.formas.erase(id)
	_mudar("Voltar ao zero" if todos else "Voltar ao zero: " + ", ".join(alvo), nova)


## O slider começou ou terminou de ser arrastado. Ao terminar, monta o que ficou esperando.
func _arrasto_de_forma(arrastando: bool) -> void:
	_arrastando_forma = arrastando
	if not arrastando and _montagem_pendente:
		_montar_o_que_esperava()


## Monta já, ou, se um slider está sendo arrastado e acabou de montar, deixa para daqui a pouco.
func _pedir_montagem() -> void:
	var passou := Time.get_ticks_msec() - _ultima_montagem_ms
	if _arrastando_forma and passou < ESPERA_ENTRE_MONTAGENS_MS:
		_montagem_pendente = true
		if _espera_da_montagem.is_stopped():
			_espera_da_montagem.start((ESPERA_ENTRE_MONTAGENS_MS - passou) / 1000.0 + 0.001)
		return
	_montar_o_que_esperava()


func _montar_o_que_esperava() -> void:
	_montagem_pendente = false
	_espera_da_montagem.stop()
	if receita != null:
		_remontar()
	_ultima_montagem_ms = Time.get_ticks_msec()


## Sorteia com uma semente nova, no catálogo de hoje.
func sortear() -> void:
	if receita != null:
		sortear_com(_sorte.randi(), _catalogo.versoes.atual())


## Semente digitada vale no catálogo em que a receita foi feita, para uma semente antiga dar o mesmo NPC.
func sortear_com(semente: int, versao: int = 0) -> void:
	if receita == null or not _catalogo.erro.is_empty():
		return
	var modelo := _copia()
	if versao > 0:
		modelo.catalogo = versao
	var perfil_npc := _perfil_de_sorteio(receita.perfil, receita.classe)
	var regiao := _regiao(receita.regiao)
	_mudar("Sortear", Sorteador.sortear(modelo, semente, _catalogo, perfil_npc, regiao))
	_historico.adicionar(codigo_dna(), receita.para_dicionario())
	_atualizar_listas()
	if not _historico.erro.is_empty():
		_dizer(_historico.erro)
	if perfil_npc == null and not receita.perfil.is_empty():
		_dizer("Não conheço o perfil \"%s\": sorteei livre" % receita.perfil)
	if regiao == null and not receita.regiao.is_empty():
		_dizer("Não conheço a região \"%s\": sorteei sem ela" % receita.regiao)
	if receita.catalogo > _catalogo.versoes.atual():
		_dizer("A receita é do catálogo %d e aqui só há até o %d: o sorteio pode sair diferente" % [
			receita.catalogo, _catalogo.versoes.atual()])


## Só orienta os próximos sorteios; o NPC da tela não muda. Id vazio = livre.
func escolher_perfil(id: String, classe: String = "") -> void:
	if receita.e_crianca() and not id.is_empty():
		_dizer("Criança não usa perfil de sorteio")
		_atualizar_controles()
		return
	var nova := _copia()
	nova.perfil = id
	nova.classe = classe
	_mudar("Mudar o perfil", nova)


## A mesma pessoa em criança, ou de volta em adulta (nucleo/infancia.gd), num passo só do Ctrl+Z. As escolhas da outra
## idade ficam guardadas na receita e voltam iguais. Sem roupa infantil completa no catálogo, não liga: a tela
## explica por quê.
func marcar_crianca(ligada: bool) -> void:
	if receita == null or ligada == receita.e_crianca():
		return
	if ligada and not _catalogo.tem_infantis():
		_dizer(TravaCrianca.explicacao(_perfil))
		_atualizar_controles()
		return
	_mudar("Criança" if ligada else "Adulto", Infancia.virar_crianca(receita, _catalogo) if ligada
		else Infancia.virar_adulto(receita, _catalogo, _regiao(receita.regiao)))
	_dizer("A mesma pessoa, criança. As escolhas de adulto ficam guardadas e voltam ao desligar" if ligada
		else "A mesma pessoa, adulta. A roupa de criança fica guardada")


## Como o perfil: só orienta os próximos sorteios. Id vazio = sem região.
func escolher_regiao(id: String) -> void:
	var nova := _copia()
	nova.regiao = id
	_mudar("Mudar a região", nova)


## Escrever na ficha trava o campo, para o sorteio não apagar o que foi escrito; apagar tudo destrava.
func escrever_ficha(campo: String, texto: String) -> void:
	if receita == null:
		return
	var nova := _copia()
	nova.ficha[campo] = texto
	nova.travar(ReceitaNpc.trava_de_ficha(campo), not texto.is_empty())
	_mudar("Mudar a ficha: " + campo, nova, _documento, true)


## Personalidade e fama, separadas por vírgula. As conhecidas pesam nos próximos sorteios, sem obrigar; as outras só
## ficam anotadas. O NPC da tela não muda.
func escrever_etiquetas(texto: String) -> void:
	if receita == null:
		return
	if receita.e_crianca():
		_dizer("Criança não usa etiquetas de personalidade e fama")
		_atualizar_controles()
		return
	var nova := _copia()
	nova.etiquetas.clear()
	for etiqueta: String in Etiquetas.separar(texto):
		nova.por_etiqueta(etiqueta)
	_mudar("Mudar as etiquetas", nova, _documento, true)


## Põe ou tira uma etiqueta conhecida, pelo id.
func alternar_etiqueta(id: String) -> void:
	if receita == null:
		return
	var conhecidas := Etiquetas.do_projeto()
	var textos := Array(receita.etiquetas)
	var ficam := textos.filter(func(texto: String) -> bool: return str(conhecidas.achar(texto).get("id", "")) != id)
	if ficam.size() == textos.size():
		ficam.append(Etiquetas.nome_de(conhecidas.achar(id), _perfil.sexo))
	escrever_etiquetas(", ".join(ficam))


## Preenche só os campos vazios, com o que a semente do NPC dá.
func preencher_ficha() -> void:
	if receita == null:
		return
	var nova := _copia()
	var sorteada := nova.ficha.duplicate()
	Ficha.sortear(sorteada, PackedStringArray(), nova.semente, _perfil.sexo,
		_perfil_de_sorteio(nova.perfil, nova.classe), Configuracao.carregar_banco_de_ficha(), nova.e_crianca())
	for campo: String in Ficha.CAMPOS:
		if nova.ficha.get(campo, "").is_empty():
			nova.ficha[campo] = sorteada.get(campo, "")
	_mudar("Preencher a ficha", nova)


## Põe o módulo no NPC, ainda sem nada preenchido.
func usar_modulo(id: String) -> void:
	var definicao := _definicao_do_modulo(id)
	if receita == null or definicao == null:
		_dizer("Não conheço o módulo \"%s\"" % id)
		return
	if receita.modulos.has(id):
		_dizer("O NPC já usa %s" % definicao.nome)
		return
	var nova := _copia()
	ValoresModulos.adicionar(nova.modulos, definicao)
	_mudar("Usar o módulo " + definicao.nome, nova)
	_dizer("%s entrou no NPC. Preencha o que quiser; nada é obrigatório" % definicao.nome)


## Tira o módulo do NPC. Com valores preenchidos (ou dados que esta versão não entende), pergunta antes,
## porque eles saem da receita; Ctrl+Z traz de volta. "confirmado" é a resposta já dada.
func tirar_modulo(id: String, confirmado: bool = false) -> void:
	if receita == null or not receita.modulos.has(id):
		return
	var definicao := _definicao_do_modulo(id)
	var nome := id if definicao == null else definicao.nome
	var preenchidos := ValoresModulos.preenchidos(receita.modulos, id)
	var guardado := ValoresModulos.situacao(receita.modulos, id, definicao) != "ok"
	if (preenchidos > 0 or guardado) and not confirmado:
		_modulo_a_tirar = id
		_dialogo_tirar_modulo.dialog_text = ("O NPC tem %s em \"%s\". Tirar o módulo apaga isso da receita. " +
			"Ctrl+Z traz de volta. Tirar mesmo?") % [("%d valores" % preenchidos) if preenchidos > 0 else "dados guardados", nome]
		_dialogo_tirar_modulo.popup_centered()
		return
	var nova := _copia()
	ValoresModulos.remover(nova.modulos, id)
	_mudar("Tirar o módulo " + nome, nova)
	_dizer("Tirei %s do NPC%s. Ctrl+Z traz de volta" % [nome,
		" (%d valores saíram da receita)" % preenchidos if preenchidos > 0 else ""])


## Escreve num campo de um módulo do NPC. Valor null (ou texto vazio) limpa. Devolve por que não deu, ou "".
func preencher_modulo(id: String, campo: String, valor: Variant) -> String:
	var definicao := _definicao_do_modulo(id)
	if receita == null or definicao == null:
		return "Não conheço o módulo \"%s\"" % id
	var nova := _copia()
	var erro := ValoresModulos.definir(nova.modulos, definicao, campo, valor)
	if not erro.is_empty():
		_dizer(erro)
		return erro
	_mudar("Mudar %s: %s" % [definicao.nome, campo], nova, _documento, true)
	return ""


## Escreve num campo livre do módulo (qualquer nome, qualquer texto). Texto vazio tira o campo.
func escrever_livre(id: String, nome: String, texto: String) -> String:
	if receita == null or not receita.modulos.has(id):
		return "O NPC não usa o módulo \"%s\"" % id
	var nova := _copia()
	var existia := ValoresModulos.livres(nova.modulos, id).has(nome.strip_edges())
	var erro := ValoresModulos.definir_livre(nova.modulos, id, nome, texto)
	if not erro.is_empty():
		_dizer(erro)
		return erro
	_mudar("Mudar o campo livre " + nome.strip_edges(), nova, _documento, existia and not texto.is_empty())
	if texto.is_empty() and existia:
		_dizer("Tirei o campo livre \"%s\" do NPC. Ctrl+Z traz de volta" % nome.strip_edges())
	return ""


## Tira do NPC o valor de um campo que o módulo não tem mais.
func tirar_valor_orfao(id: String, campo: String) -> void:
	if receita == null or not receita.modulos.has(id):
		return
	var nova := _copia()
	var antes: Variant = ValoresModulos.valor(nova.modulos, id, campo)
	ValoresModulos.tirar_valor(nova.modulos, id, campo)
	_mudar("Tirar o valor de " + campo, nova)
	_dizer("Tirei \"%s\" (%s) do NPC. Ctrl+Z traz de volta" % [campo, ValoresModulos.como_texto(antes, 60)])


func _definicao_do_modulo(id: String) -> DefinicaoModulo:
	return null if biblioteca == null else biblioteca.modulo(id)


func _atualizar_modulos() -> void:
	if biblioteca != null and receita != null:
		var travados := Array(_perfil.campos_com_item.keys()).filter(func(campo: String) -> bool:
			return receita.travado(ReceitaNpc.trava_de_item(campo)))
		modulos_npc.atualizar(receita.modulos, biblioteca.modulos(), PackedStringArray(_perfil.campos_com_item.keys()),
			PackedStringArray(travados))


## A lista de módulos mudou (criou, importou, apagou): a aba do NPC mostra a lista nova.
func _modulos_mudaram() -> void:
	_atualizar_modulos()


## O código DNA do NPC que está na tela.
func codigo_dna() -> String:
	return "" if receita == null else Dna.codificar(receita, _bases)


## Traz o NPC de um código DNA colado.
func carregar_dna(codigo: String) -> void:
	if receita == null:
		return
	var lido: Dictionary = Dna.decodificar(codigo, _bases)
	if lido["receita"] == null:
		_dizer(lido["erro"])
		return
	_trazer_npc("Colar DNA", lido["receita"])


func copiar_dna() -> void:
	if receita != null:
		DisplayServer.clipboard_set(codigo_dna())
		_dizer("Código DNA copiado")


## Põe o NPC da tela nos favoritos, ou tira se já estiver.
func alternar_favorito() -> void:
	if receita == null:
		return
	var guardado: String = _dnas_favoritos.get(_chave_do_favorito(receita), "")
	if not guardado.is_empty() and _favoritos.tem(guardado):
		_favoritos.remover(guardado)
	else:
		_favoritos.adicionar(codigo_dna(), receita.para_dicionario(), true)
	_atualizar_listas()
	if not _favoritos.erro.is_empty():
		_dizer(_favoritos.erro)


func remover_favorito(dna: String) -> void:
	_favoritos.remover(dna)
	_atualizar_listas()
	if not _favoritos.erro.is_empty():
		_dizer(_favoritos.erro)


## Retrato do NPC da tela. Devolve o caminho do PNG, ou "" se não deu.
func tirar_retrato() -> String:
	if not _pode_fotografar():
		return ""
	var npc := _copia()
	var perfil := _perfil
	var personagem := _montador(perfil).montar(npc)
	if personagem == null:
		_dizer("Não consegui montar o NPC para a foto. %s" % "\n".join(_montador(perfil).avisos))
		return ""
	_ocupar_estudio(true)
	_dizer("Tirando o retrato...")
	var foto: Image = await estudio.foto_retrato(personagem, perfil, npc, _montador(perfil).itens)
	estudio.limpar()
	_ocupar_estudio(false)
	var nome: String = npc.ficha["nome"].to_snake_case().validate_filename()
	return _salvar_foto(foto, "retrato_%s_%s_%s" % [perfil.sexo, _nome_do_perfil_no_arquivo(npc),
		nome if not nome.is_empty() else "semente_%d" % npc.semente])


## Retrato de ficha do NPC da tela: fundo transparente, na pose e na expressão dele, com o mesmo enquadramento de todos.
## Devolve o caminho do PNG, ou "" se não deu.
func tirar_retrato_de_ficha() -> String:
	var fotos := await _retratos_do_npc(PackedStringArray())
	return "" if fotos.is_empty() else _salvar_foto(fotos.values()[0], "ficha_%s" % _nome_do_arquivo(receita))


## Um retrato por expressão (a lista inteira, ou a de criança), todos iguais no enquadramento, e uma folha com todas
## juntas. Devolve os caminhos (a folha primeiro), ou vazio se não deu.
func tirar_retratos_de_todas() -> PackedStringArray:
	var npc := _copia()
	var fotos := await _retratos_do_npc(Retratos.TODAS)
	var caminhos := PackedStringArray()
	if fotos.is_empty():
		return caminhos
	var nome := _nome_do_arquivo(npc)
	var celula: Vector2i = (fotos.values()[0] as Image).get_size()
	var colunas := mini(4, fotos.size())
	var linhas := ceili(float(fotos.size()) / colunas)
	var folha := Image.create_empty(celula.x * colunas, celula.y * linhas, false, Image.FORMAT_RGBA8)
	folha.fill(Color(0.86, 0.87, 0.89))
	var i := 0
	for id: String in fotos:
		folha.blend_rect(fotos[id], Rect2i(Vector2i.ZERO, celula), Vector2i(i % colunas * celula.x, i / colunas * celula.y))
		i += 1
	var da_folha := _salvar_foto(folha, "expressoes_%s" % nome)
	if da_folha.is_empty():
		return caminhos
	caminhos.append(da_folha)
	for id: String in fotos:
		var um := _salvar_foto(fotos[id], "retrato_%s_%s" % [nome, id])
		if not um.is_empty():
			caminhos.append(um)
	return caminhos


func _retratos_do_npc(expressoes: Variant) -> Dictionary:
	if not _pode_fotografar():
		return {}
	var npc := _copia()
	_ocupar_estudio(true)
	_dizer("Tirando os retratos...")
	var fotos: Dictionary = await Retratos.gerar(estudio, _montador(_perfil), npc, expressoes)
	_ocupar_estudio(false)
	if fotos.is_empty():
		_dizer("Não consegui montar o NPC para os retratos")
	return fotos


func _nome_do_arquivo(npc: ReceitaNpc) -> String:
	var nome: String = npc.ficha["nome"].to_snake_case().validate_filename()
	return "%s_%s_%s" % [_perfil.sexo, _nome_do_perfil_no_arquivo(npc), nome if not nome.is_empty() else "semente_%d" % npc.semente]


## Folha de contato de NPCs sorteados com a base, o perfil e as travas da tela; ao lado vai um .txt com
## o DNA de cada um. O NPC da tela não muda. Devolve o caminho do PNG, ou "" se não deu.
func tirar_folha(sementes: PackedInt64Array = PackedInt64Array()) -> String:
	if not _pode_fotografar():
		return ""
	var modelo := _copia()
	if sementes.is_empty():
		modelo.catalogo = _catalogo.versoes.atual()
		for i: int in FOTOS_DA_FOLHA:
			sementes.append(_sorte.randi())
	# Cada NPC da folha ganha nome e frase dele; a profissão travada continua valendo.
	for campo: String in ["nome", "frase"]:
		modelo.ficha[campo] = ""
		modelo.travar(ReceitaNpc.trava_de_ficha(campo), false)
	var perfil := _perfil
	# Um montador só da folha, que se vai com ela: o da tela segue com as texturas inteiras.
	var montador := Montador.new(CatalogoPecas.new(perfil, Configuracao.pasta_personagens()))
	montador.lado_maximo_textura = TEXTURA_DA_FOLHA
	var perfil_npc := _perfil_de_sorteio(modelo.perfil, modelo.classe)
	var regiao := _regiao(modelo.regiao)
	var titulo := "%s · %s · %s · travas: %s" % [perfil.nome, perfil_npc.nome if perfil_npc != null else "Livre",
		regiao.nome if regiao != null else TEXTO_SEM_REGIAO,
		", ".join(modelo.travas) if not modelo.travas.is_empty() else "nenhuma"]
	var linhas := PackedStringArray([titulo,
		"Para trazer um NPC da folha: cole o DNA no campo DNA da aba Personagens e aperte Enter.", ""])
	var fotos: Array[Image] = []
	_ocupar_estudio(true)
	for i: int in sementes.size():
		_dizer("Foto %d de %d..." % [i + 1, sementes.size()])
		var npc: ReceitaNpc = Sorteador.sortear(modelo, sementes[i], montador.catalogo, perfil_npc, regiao)
		var personagem := montador.montar(npc)
		var foto: Image = null
		if personagem != null:
			foto = await estudio.foto_corpo(personagem, perfil, "%02d · %s · %d" % [i + 1, npc.ficha["nome"], npc.semente], npc, montador.itens)
		if foto == null:
			estudio.limpar()
			_ocupar_estudio(false)
			_dizer("Não consegui fotografar o NPC %d; a folha não foi salva. %s" % [i + 1, "\n".join(montador.avisos)])
			return ""
		fotos.append(foto)
		linhas.append("%02d  semente %d  %s, %s  %s" % [i + 1, npc.semente, npc.ficha["nome"], npc.ficha["profissao"],
			", ".join(PackedStringArray(npc.pecas.values()))])
		linhas.append("    %s" % Dna.codificar(npc, _bases))
	estudio.limpar()
	_ocupar_estudio(false)
	var caminho := _salvar_foto(EstudioFotos.juntar(fotos),
		"folha_%s_%s" % [perfil.sexo, _nome_do_perfil_no_arquivo(modelo)])
	if not caminho.is_empty():
		var arquivo := FileAccess.open(caminho.get_basename() + ".txt", FileAccess.WRITE)
		if arquivo != null:
			arquivo.store_string("\n".join(linhas) + "\n")
	return caminho


func _nome_do_perfil_no_arquivo(npc: ReceitaNpc) -> String:
	var perfil_npc := _perfil_de_sorteio(npc.perfil, npc.classe)
	return "livre" if perfil_npc == null else "_".join([perfil_npc.id, perfil_npc.classe]).trim_suffix("_")


func abrir_pasta_de_fotos() -> void:
	if _preparar_pasta_de_fotos():
		OS.shell_open(ProjectSettings.globalize_path(pasta_fotos))


func _pode_fotografar() -> bool:
	if receita == null or _fotografando or not _catalogo.erro.is_empty():
		return false
	if DisplayServer.get_name() == "headless":
		_dizer("Foto precisa de tela")
		return false
	return true


func _ocupar_estudio(ocupado: bool) -> void:
	_fotografando = ocupado
	for botao: Button in _botoes_de_foto:
		botao.disabled = ocupado


## O .gdignore impede o Godot de importar as fotos e de levá-las na exportação do jogo.
func _preparar_pasta_de_fotos() -> bool:
	var pasta := ProjectSettings.globalize_path(pasta_fotos)
	if DirAccess.make_dir_recursive_absolute(pasta) != OK:
		_dizer("Não consegui criar a pasta %s" % pasta)
		return false
	var ignorar := pasta.path_join(".gdignore")
	if not FileAccess.file_exists(ignorar):
		FileAccess.open(ignorar, FileAccess.WRITE)
	return true


func _salvar_foto(foto: Image, nome: String) -> String:
	if foto == null or not _preparar_pasta_de_fotos():
		return ""
	var data := Time.get_datetime_string_from_system(false, true).replace(":", "").replace(" ", "_")
	var sem_fim := pasta_fotos.path_join("%s_%s" % [nome, data])
	var caminho := sem_fim + ".png"
	var numero := 2
	while FileAccess.file_exists(caminho):
		caminho = "%s_%d.png" % [sem_fim, numero]
		numero += 1
	var err := foto.save_png(ProjectSettings.globalize_path(caminho))
	if err != OK:
		_dizer("Não consegui salvar a foto: %s" % error_string(err))
		return ""
	_dizer("Foto salva em %s" % ProjectSettings.globalize_path(caminho))
	return caminho


## Fixa o NPC da tela no lado A (0) ou B (1) da comparação.
func fixar(lado: int) -> void:
	if receita == null:
		return
	_lados[lado] = receita.para_dicionario()
	if _botao_comparar.button_pressed:
		_atualizar_comparacao()
	else:
		_dizer("Guardado como %s. Ligue \"Comparar A e B\" para ver lado a lado" % "AB"[lado])


## Mostra A e B lado a lado. Sem A fixado, o NPC da tela vira o A; sem B, o lado B acompanha a edição.
func comparar(ligado: bool) -> void:
	if receita == null:
		return
	_botao_comparar.set_pressed_no_signal(ligado)
	if ligado and _lados[0].is_empty():
		_lados[0] = receita.para_dicionario()
	previa.visible = not ligado
	comparador.visible = ligado
	if ligado:
		_na_comparacao = [{}, {}]
		_atualizar_comparacao()
		comparador.enquadrar()
	else:
		previa.atualizar()


## Leva para a edição o NPC de um lado da comparação.
func usar_lado(lado: int) -> void:
	var dados := _lados[lado]
	comparar(false)
	if not dados.is_empty():
		_trazer_npc("Usar o " + "AB"[lado], ReceitaNpc.de_dicionario(dados))


## NPC vindo do histórico, dos favoritos, do DNA ou da comparação: entra como um documento novo, ainda
## não salvo, e outro NPC: perde o id. Salvo por cima do arquivo de onde veio, volta a ter o dele. Ctrl+Z
## volta ao que estava.
func _trazer_npc(acao: String, nova: ReceitaNpc) -> void:
	var perfil := _perfil_de(nova.base)
	if perfil == null:
		_dizer("Esse NPC usa a base \"%s\", que não está instalada" % nova.base)
		return
	nova.id = receita.id
	if receita.para_dicionario() == nova.para_dicionario():
		return
	nova.id = ""
	var vazia := ReceitaNpc.new()
	vazia.usar_base(perfil)
	_documentos.append({"caminho": "", "salvo": vazia.para_dicionario(), "avisos": nova.avisos.duplicate(),
		"texto": "", "id": ""})
	_mudar(acao, nova, _documentos.size() - 1)


func _copia() -> ReceitaNpc:
	return ReceitaNpc.de_dicionario(receita.para_dicionario())


func _abrir_documento(acao: String, nova: ReceitaNpc, caminho: String, texto: String = "") -> void:
	_documentos.append({"caminho": caminho, "salvo": nova.para_dicionario(), "avisos": nova.avisos.duplicate(),
		"texto": texto, "id": nova.id})
	_mudar(acao, nova, _documentos.size() - 1)


## "juntar" transforma mudanças seguidas de mesmo nome (digitar, arrastar a cor) num desfazer só.
func _mudar(acao: String, nova: ReceitaNpc, documento: int = _documento, juntar: bool = false) -> void:
	if nova.e_crianca():
		# Qualquer caminho até aqui (sorteio, lote, DNA, favoritos, arquivo, edição) passa pela trava.
		var tirou := nova.aplicar_trava_de_crianca(_montador_da_base(nova.base).catalogo.infantis())
		if not tirou.is_empty():
			nova.avisos.append_array(tirou)
			_dizer("\n".join(tirou))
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
	# O id é do documento: desfazer até antes de salvar não tira o id que o NPC ganhou.
	nova.id = _documentos[_documento]["id"]
	var perfil := _perfil_de(nova.base)
	var trocou_base := perfil != _perfil
	var trocou_de_idade := receita != null and receita.e_crianca() != nova.e_crianca()
	var remontar := trocou_base or previa.personagem() == null or _montador(perfil).muda(receita, nova)
	var repintar := not remontar and (nova.cores != receita.cores or nova.emblema != receita.emblema)
	var so_camadas := not remontar and not repintar and nova.decalques != receita.decalques
	var antes_da_altura := receita.altura if receita != null else 1.0
	var rosto_antes: Array = [receita.pose, receita.expressao, receita.expressao_forca] if receita != null else []
	receita = nova
	if trocou_base:
		_usar_base(perfil)
	elif trocou_de_idade:
		# As listas mostram só o que serve a esta idade.
		_montar_linhas_pecas()
		_montar_linhas_cores()
	# O aviso é do documento em que apareceu.
	if not _do_arquivo.is_empty() and _do_arquivo["documento"] != _documento:
		_fechar_aviso_do_arquivo()
	_atualizar_controles()
	if remontar:
		if trocou_base or trocou_de_idade:
			_remontar()
			previa.enquadrar()
		else:
			_pedir_montagem()
	elif repintar:
		_montadores[perfil.id].repintar(previa.personagem(), receita)
		previa.atualizar()
	elif nova.altura != antes_da_altura:
		_montadores[perfil.id].ajustar_altura(previa.personagem(), receita)
		previa.atualizar()
	if so_camadas:
		Camadas.trocar(previa.personagem(), receita, perfil)
		previa.atualizar()
	if not remontar and rosto_antes != [nova.pose, nova.expressao, nova.expressao_forca]:
		_compor_previa()
	if comparador.visible:
		_atualizar_comparacao()


func _atualizar_comparacao() -> void:
	for lado: int in 2:
		var fixado := not _lados[lado].is_empty()
		var dados: Dictionary = _lados[lado] if fixado else receita.para_dicionario()
		var npc: ReceitaNpc = ReceitaNpc.de_dicionario(dados)
		var perfil := _perfil_de(npc.base)
		var nome := str(dados.get("ficha", {}).get("nome", ""))
		comparador.titular(lado, "%s%s\n%s" % ["AB"[lado], "" if fixado else " (na edição)",
			nome if not nome.is_empty() else _perfil_e_sexo(dados)], _titulo(dados))
		var antes := _na_comparacao[lado]
		if perfil == null or antes == dados:
			continue
		_na_comparacao[lado] = dados
		var montador := _montador(perfil)
		var tela: Previa3D = comparador.previas[lado]
		if not antes.is_empty() and tela.personagem() != null and not montador.muda(ReceitaNpc.de_dicionario(antes), npc):
			montador.repintar(tela.personagem(), npc)
			tela.atualizar()
		else:
			tela.mostrar(montador.montar(npc))
			if tela.personagem() != null:
				EstudioFotos.compor(tela.personagem(), perfil, npc, montador.itens)
				tela.atualizar()
			if antes.is_empty():
				comparador.enquadrar()


## Nome curto de um NPC para as listas: nome (ou a semente), perfil e sexo da base.
func _titulo(dados: Dictionary) -> String:
	var nome := str(dados.get("ficha", {}).get("nome", ""))
	return "%s · %s" % [nome if not nome.is_empty() else "semente %d" % int(dados.get("semente", 0)),
		_perfil_e_sexo(dados)]


func _perfil_e_sexo(dados: Dictionary) -> String:
	var perfil_npc := _perfil_de_sorteio(str(dados.get("perfil", "")), str(dados.get("classe", "")))
	var perfil := _perfil_de(str(dados.get("base", "")))
	return "%s · %s" % [perfil_npc.nome if perfil_npc != null else "Livre",
		perfil.sexo.to_upper() if perfil != null else "?"]


func _atualizar_listas() -> void:
	_preencher(_lista_historico, _historico.itens())
	var favoritos := _favoritos.itens()
	_preencher(_lista_favoritos, favoritos)
	_dnas_favoritos.clear()
	for item: Dictionary in favoritos:
		_dnas_favoritos[_chave_do_favorito(ReceitaNpc.de_dicionario(item["receita"]))] = item["dna"]
	if receita != null:
		_marcar_favorito()


func _preencher(lista: ItemList, itens: Array[Dictionary]) -> void:
	lista.clear()
	for item: Dictionary in itens:
		var dados: Dictionary = item["receita"]
		var i := lista.add_item(_titulo(dados), _miniatura_do_npc(dados))
		var pecas: Variant = dados.get("pecas")
		lista.set_item_tooltip(i, "%s\n%s" % [str(item.get("quando", "")),
			", ".join(PackedStringArray(pecas.values())) if pecas is Dictionary else ""])
		lista.set_item_metadata(i, item)


## A miniatura da peça que mais identifica o NPC: a roupa, ou o cabelo.
func _miniatura_do_npc(dados: Dictionary) -> Texture2D:
	var perfil := _perfil_de(str(dados.get("base", "")))
	var pecas: Variant = dados.get("pecas")
	if perfil == null or not pecas is Dictionary:
		return null
	for encaixe: String in ["conjunto", "vestido", "cima", "cabelo"]:
		var peca := _montador(perfil).catalogo.para_vestir(encaixe, str(pecas.get(encaixe, "")),
			str(dados.get("idade", "")) == TravaCrianca.IDADE)
		if peca != null:
			return _miniatura(peca, dados.get("idade", "") == TravaCrianca.IDADE, perfil)
	return null


## O mesmo NPC, escrito sempre igual: sem o id e as travas, como no DNA, e com os números sem a última casa, que muda quando a
## receita passa por um arquivo. O DNA não serve para isto: ele guarda todas as casas.
static func _chave_do_favorito(npc: ReceitaNpc) -> String:
	var dados := npc.para_dicionario()
	dados.erase("id")
	dados.erase("travas")
	return JSON.stringify(JSON.parse_string(JSON.stringify(dados)), "", true)


func _marcar_favorito() -> void:
	var favorito := _dnas_favoritos.has(_chave_do_favorito(receita))
	_botao_favorito.text = "★ Favorito" if favorito else "☆ Favoritar"


func _montador(perfil: PerfilDeBase) -> Montador:
	if not _montadores.has(perfil.id):
		_montadores[perfil.id] = Montador.new(CatalogoPecas.new(perfil, Configuracao.pasta_personagens()))
	return _montadores[perfil.id]


func _perfil_de_sorteio(id: String, classe: String) -> PerfilDeSorteio:
	for perfil_npc: PerfilDeSorteio in _perfis_de_sorteio:
		if perfil_npc.id == id and perfil_npc.classe == classe:
			return perfil_npc
	return null


func _regiao(id: String) -> Regiao:
	for regiao: Regiao in _regioes:
		if regiao.id == id:
			return regiao
	return null


func _montador_da_base(id: String) -> Montador:
	return _montador(_perfil_de(id) if _perfil_de(id) != null else _perfil)


func _perfil_de(id: String) -> PerfilDeBase:
	for perfil: PerfilDeBase in _bases:
		if perfil.id == id:
			return perfil
	return null


func _usar_base(perfil: PerfilDeBase) -> void:
	_perfil = perfil
	_catalogo = _montador(perfil).catalogo
	_montar_linhas_pecas()
	_montar_linhas_cores()
	_montar_linhas_do_emblema()
	corpo.montar(perfil, _marcar_trava)
	expressao_aba.montar(perfil.sexo, _marcar_trava)
	camadas_aba.montar(perfil.dados_das_camadas().get("lugares", {}), _marcar_trava)


func _remontar() -> void:
	if not _catalogo.erro.is_empty():
		previa.mostrar(null)
		_dizer(_catalogo.erro)
		return
	var montador := _montadores[_perfil.id]
	var personagem := montador.montar(receita)
	previa.mostrar(personagem)
	_compor_previa()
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
	var regiao := _regiao(receita.regiao)
	if regiao != null:
		_lista_regioes.select(_regioes.find(regiao) + 1)
	else:
		_lista_regioes.select(0 if receita.regiao.is_empty() else -1)
	for campo: String in _linhas_ficha:
		var caixa: LineEdit = _linhas_ficha[campo]["texto"]
		var texto: String = receita.ficha.get(campo, "")
		# Só quando muda: repor o texto levaria o cursor para o começo enquanto se digita.
		if caixa.text != texto:
			caixa.text = texto
		caixa.tooltip_text = texto
		if campo == "profissao":
			caixa.placeholder_text = "Afazer" if receita.e_crianca() else "Profissão"
		_marcar_trava(_linhas_ficha[campo]["trava"], receita.travado(ReceitaNpc.trava_de_ficha(campo)))
	_atualizar_etiquetas()
	corpo.atualizar(receita)
	expressao_aba.atualizar(receita)
	camadas_aba.atualizar(receita)
	var sem_infantis := not _catalogo.tem_infantis()
	_caixa_crianca.set_pressed_no_signal(receita.e_crianca())
	# Desligada enquanto não houver peça infantil (e a criança que já existe pode voltar a adulto).
	_caixa_crianca.disabled = sem_infantis and not receita.e_crianca()
	_aviso_crianca.visible = _caixa_crianca.disabled
	_aviso_crianca.text = TravaCrianca.explicacao(_perfil)
	_lista_perfis.disabled = receita.e_crianca()
	_campo_semente.text = str(receita.semente)
	_campo_semente.tooltip_text = "%s\nVale no catálogo %d, o deste NPC" % [DICA_DA_SEMENTE, receita.catalogo]
	_campo_dna.text = codigo_dna()
	_marcar_favorito()
	_atualizar_rotulo_do_arquivo()
	_atualizar_modulos()
	for encaixe: String in _linhas_pecas:
		_marcar(_linhas_pecas[encaixe]["lista"], receita.pecas.get(encaixe, ""))
		_marcar_trava(_linhas_pecas[encaixe]["trava"], receita.travado(encaixe))
	_atualizar_emblema()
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


func _encher_menu_de_etiquetas() -> void:
	var popup := _menu_etiquetas.get_popup()
	popup.clear()
	var conhecidas: Dictionary = Etiquetas.do_projeto().etiquetas
	var tipo := ""
	for id: String in conhecidas:
		var e: Dictionary = conhecidas[id]
		if str(e.get("tipo", "")) != tipo:
			tipo = str(e.get("tipo", ""))
			popup.add_separator(tipo.capitalize())
		popup.add_check_item("")
		popup.set_item_metadata(-1, id)
		popup.set_item_tooltip(-1, str(e.get("dica", "")))


func _atualizar_etiquetas() -> void:
	var conhecidas := Etiquetas.do_projeto()
	# Só quando a lista muda: repor o texto tiraria a vírgula que se acabou de digitar.
	if Etiquetas.separar(_campo_etiquetas.text) != receita.etiquetas:
		_campo_etiquetas.text = ", ".join(receita.etiquetas)
	_campo_etiquetas.editable = not receita.e_crianca()
	_menu_etiquetas.disabled = receita.e_crianca()
	var linhas := PackedStringArray()
	var livres := PackedStringArray()
	var ids: Array[String] = []
	for texto: String in receita.etiquetas:
		var e: Dictionary = conhecidas.achar(texto)
		if e.is_empty():
			livres.append(texto)
		else:
			ids.append(str(e["id"]))
			linhas.append("%s: %s." % [texto, e.get("dica", "pesa no sorteio")])
	if not livres.is_empty():
		linhas.append("Só anotado: %s." % ", ".join(livres))
	_texto_etiquetas.text = "\n".join(linhas) if not linhas.is_empty() \
		else "Etiqueta conhecida (menu Ideias) pesa no próximo sorteio, sem obrigar. Outro texto fica só anotado."
	var popup := _menu_etiquetas.get_popup()
	for i: int in popup.item_count:
		if popup.get_item_metadata(i) != null:
			var id: String = popup.get_item_metadata(i)
			popup.set_item_text(i, Etiquetas.nome_de(conhecidas.achar(id), _perfil.sexo))
			popup.set_item_checked(i, ids.has(id))


func _atualizar_emblema() -> void:
	_marcar_trava(_trava_emblema, receita.travado(ReceitaNpc.TRAVA_DO_EMBLEMA))
	var emblemas := _montador(_perfil).emblemas
	var tem := not receita.emblema.is_empty()
	_marcar(_lista_emblemas, str(emblemas.achar(str(receita.emblema.get("desenho", ""))).get("id", "")))
	_marcar(_lista_lugares, emblemas.lugar_de(receita.emblema, _perfil))
	_lista_lugares.disabled = not tem
	_lista_emblemas.disabled = receita.e_crianca()
	_trava_emblema.disabled = receita.e_crianca()
	for qual: String in _cores_do_emblema:
		var seletor := _cores_do_emblema[qual]
		var cor := emblemas.cor(receita.emblema, qual)
		seletor.disabled = not tem
		if seletor.color.to_html(false) != cor.to_html(false):
			seletor.color = cor


func _marcar_base() -> void:
	_lista_bases.select(_bases.find(_perfil))


func _marcar(lista: OptionButton, id: String) -> void:
	for i: int in lista.item_count:
		if lista.get_item_metadata(i) == id:
			lista.select(i)
			return
	# Peça da receita que não existe no catálogo: o aviso da montagem explica.
	lista.select(0)
	if not id.is_empty():
		lista.text = "%s (não está no catálogo)" % id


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

	_aviso_arquivo = VBoxContainer.new()
	_aviso_arquivo.visible = false
	coluna.add_child(_aviso_arquivo)
	_texto_aviso_arquivo = Label.new()
	_texto_aviso_arquivo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_texto_aviso_arquivo.add_theme_color_override(&"font_color", Color(1.0, 0.82, 0.35))
	_aviso_arquivo.add_child(_texto_aviso_arquivo)
	var respostas := HBoxContainer.new()
	_aviso_arquivo.add_child(respostas)
	_botao(respostas, "Ficar com o meu", ficar_com_o_meu)
	_botao(respostas, "Carregar o arquivo", carregar_do_arquivo)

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

	var linha_regiao := HBoxContainer.new()
	coluna.add_child(linha_regiao)
	var rotulo_regiao := Label.new()
	rotulo_regiao.text = "Região"
	linha_regiao.add_child(rotulo_regiao)
	_lista_regioes = OptionButton.new()
	_lista_regioes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lista_regioes.tooltip_text = "Orienta as cores do próximo sorteio"
	_lista_regioes.item_selected.connect(func(i: int) -> void:
		if receita != null:
			escolher_regiao("" if i == 0 else _regioes[i - 1].id))
	linha_regiao.add_child(_lista_regioes)

	_caixa_crianca = CheckBox.new()
	_caixa_crianca.text = "Criança"
	_caixa_crianca.tooltip_text = "A mesma pessoa em criança: roupa infantil completa, sem perfil, formas, itens nem emblema de adulto. O que ela tem de adulta fica guardado e volta ao desligar"
	_caixa_crianca.toggled.connect(func(ligada: bool) -> void:
		if receita != null and ligada != receita.e_crianca():
			marcar_crianca(ligada))
	coluna.add_child(_caixa_crianca)
	_aviso_crianca = Label.new()
	_aviso_crianca.text = TravaCrianca.EXPLICACAO
	_aviso_crianca.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_aviso_crianca.add_theme_font_size_override(&"font_size", 12)
	_aviso_crianca.visible = false
	coluna.add_child(_aviso_crianca)

	_campo_nome = _linha_de_ficha(coluna, "nome", "Nome do NPC")

	var linha_semente := HBoxContainer.new()
	coluna.add_child(linha_semente)
	var rotulo := Label.new()
	rotulo.text = "Semente"
	linha_semente.add_child(rotulo)
	_campo_semente = LineEdit.new()
	_campo_semente.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_campo_semente.tooltip_text = DICA_DA_SEMENTE
	_campo_semente.text_submitted.connect(_semente_digitada)
	linha_semente.add_child(_campo_semente)
	var botao_sortear := Button.new()
	botao_sortear.text = "Sortear"
	botao_sortear.tooltip_text = "Sorteia o que não está travado"
	botao_sortear.pressed.connect(sortear)
	linha_semente.add_child(botao_sortear)

	var abas := TabContainer.new()
	abas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	coluna.add_child(abas)
	var rolagem := ScrollContainer.new()
	rolagem.name = "Aparência"
	rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	abas.add_child(rolagem)
	var conteudo := VBoxContainer.new()
	conteudo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rolagem.add_child(conteudo)

	var rolagem_corpo := ScrollContainer.new()
	rolagem_corpo.name = "Corpo"
	rolagem_corpo.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	abas.add_child(rolagem_corpo)
	corpo = CorpoPainel.new()
	rolagem_corpo.add_child(corpo)
	corpo.controle_pedido.connect(mudar_forma)
	corpo.altura_pedida.connect(mudar_altura)
	corpo.idade_pedida.connect(mudar_idade)
	corpo.zerar_pedido.connect(zerar_formas)
	corpo.trava_pedida.connect(travar)
	corpo.arrasto_mudou.connect(_arrasto_de_forma)

	var rolagem_expressao := ScrollContainer.new()
	rolagem_expressao.name = "Expressão"
	rolagem_expressao.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	abas.add_child(rolagem_expressao)
	expressao_aba = ExpressaoPainel.new()
	rolagem_expressao.add_child(expressao_aba)
	expressao_aba.expressao_pedida.connect(mudar_expressao)
	expressao_aba.forca_pedida.connect(mudar_forca_da_expressao)
	expressao_aba.pose_pedida.connect(mudar_pose)
	expressao_aba.trava_pedida.connect(travar)
	expressao_aba.em_t_mudou.connect(ver_em_t)
	expressao_aba.animar_mudou.connect(animar_previa)
	expressao_aba.olhar_pedido.connect(olhar_na_previa)
	expressao_aba.retrato_pedido.connect(tirar_retrato_de_ficha)
	expressao_aba.retratos_pedido.connect(func() -> void: tirar_retratos_de_todas())

	var rolagem_camadas := ScrollContainer.new()
	rolagem_camadas.name = "Camadas"
	rolagem_camadas.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	abas.add_child(rolagem_camadas)
	camadas_aba = CamadasPainel.new()
	rolagem_camadas.add_child(camadas_aba)
	camadas_aba.camadas_pedidas.connect(mudar_camadas)
	camadas_aba.trava_pedida.connect(travar)
	camadas_aba.marcas_mudaram.connect(marcar_na_previa)
	camadas_aba.reler_pedido.connect(reler_desenhos)
	camadas_aba.abrir_pasta_pedido.connect(abrir_pasta_de_desenhos)

	var rolagem_ficha := ScrollContainer.new()
	rolagem_ficha.name = "Ficha"
	rolagem_ficha.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	abas.add_child(rolagem_ficha)
	var aba_ficha := VBoxContainer.new()
	aba_ficha.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rolagem_ficha.add_child(aba_ficha)
	_linha_de_ficha(aba_ficha, "profissao", "Profissão")
	_linha_de_ficha(aba_ficha, "frase", "Frase curta")
	var preencher := Button.new()
	preencher.text = "Preencher o que falta"
	preencher.tooltip_text = "Completa nome, profissão e frase vazios pela semente do NPC"
	preencher.pressed.connect(preencher_ficha)
	aba_ficha.add_child(preencher)
	var explicacao := Label.new()
	explicacao.text = "Sortear troca a ficha, menos o que estiver travado. O que você escreve fica travado."
	explicacao.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	aba_ficha.add_child(explicacao)
	aba_ficha.add_child(HSeparator.new())
	var linha_etiquetas := HBoxContainer.new()
	aba_ficha.add_child(linha_etiquetas)
	_campo_etiquetas = LineEdit.new()
	_campo_etiquetas.placeholder_text = "Personalidade e fama"
	_campo_etiquetas.tooltip_text = "Etiquetas separadas por vírgula: vaidosa, temida, Rainha do Queijo..."
	_campo_etiquetas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_campo_etiquetas.text_changed.connect(escrever_etiquetas)
	linha_etiquetas.add_child(_campo_etiquetas)
	_menu_etiquetas = MenuButton.new()
	_menu_etiquetas.text = "Ideias"
	_menu_etiquetas.tooltip_text = "As etiquetas que pesam no sorteio. Você pode escrever qualquer outra coisa"
	var popup := _menu_etiquetas.get_popup()
	popup.hide_on_checkable_item_selection = false
	popup.index_pressed.connect(func(i: int) -> void: alternar_etiqueta(popup.get_item_metadata(i)))
	linha_etiquetas.add_child(_menu_etiquetas)
	_texto_etiquetas = Label.new()
	_texto_etiquetas.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_texto_etiquetas.modulate = Color(1, 1, 1, 0.7)
	aba_ficha.add_child(_texto_etiquetas)

	modulos_npc = ModulosDoNpc.new()
	abas.add_child(modulos_npc)
	modulos_npc.usar_pedido.connect(usar_modulo)
	modulos_npc.tirar_pedido.connect(func(id: String) -> void: tirar_modulo(id))
	modulos_npc.valor_pedido.connect(func(id: String, campo: String, valor: Variant) -> void:
		modulos_npc.erro_do_campo(id, campo, preencher_modulo(id, campo, valor)))
	modulos_npc.livre_pedido.connect(func(id: String, nome: String, texto: String) -> void:
		escrever_livre(id, nome, texto))
	modulos_npc.orfao_pedido.connect(tirar_valor_orfao)
	modulos_npc.trava_pedida.connect(func(campo: String, ligada: bool) -> void:
		travar(ReceitaNpc.trava_de_item(campo), ligada))
	modulos_npc.biblioteca_pedida.connect(func() -> void: _abas_direita.current_tab = modulos_tela.get_index())

	_lista_historico = _criar_lista_de_npcs("Voltar a este sorteio")
	_lista_historico.name = "Histórico"
	abas.add_child(_lista_historico)

	var aba_favoritos := VBoxContainer.new()
	aba_favoritos.name = "Favoritos"
	abas.add_child(aba_favoritos)
	_lista_favoritos = _criar_lista_de_npcs("Abrir este favorito")
	_lista_favoritos.size_flags_vertical = Control.SIZE_EXPAND_FILL
	aba_favoritos.add_child(_lista_favoritos)
	var linha_favoritos := HBoxContainer.new()
	aba_favoritos.add_child(linha_favoritos)
	_botao(linha_favoritos, "Tirar o selecionado", func() -> void:
		for i: int in _lista_favoritos.get_selected_items():
			remover_favorito(_lista_favoritos.get_item_metadata(i)["dna"]))

	_caixa_pecas = VBoxContainer.new()
	conteudo.add_child(_caixa_pecas)
	conteudo.add_child(HSeparator.new())
	_caixa_cores = VBoxContainer.new()
	conteudo.add_child(_caixa_cores)
	conteudo.add_child(HSeparator.new())
	_caixa_emblema = VBoxContainer.new()
	conteudo.add_child(_caixa_emblema)

	coluna.add_child(HSeparator.new())
	var linha_dna := HBoxContainer.new()
	coluna.add_child(linha_dna)
	var rotulo_dna := Label.new()
	rotulo_dna.text = "DNA"
	linha_dna.add_child(rotulo_dna)
	_campo_dna = LineEdit.new()
	_campo_dna.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_campo_dna.select_all_on_focus = true
	_campo_dna.tooltip_text = "O código deste NPC. Cole outro aqui e aperte Enter para trazê-lo"
	_campo_dna.text_submitted.connect(func(texto: String) -> void:
		carregar_dna(texto)
		if receita != null:
			_campo_dna.text = codigo_dna())
	linha_dna.add_child(_campo_dna)
	_botao_pequeno(linha_dna, "Copiar", "Copia o código DNA", copiar_dna)
	_botao_favorito = _botao_pequeno(linha_dna, "☆ Favoritar", "Põe ou tira dos favoritos", alternar_favorito)

	var botoes := HBoxContainer.new()
	coluna.add_child(botoes)
	_botao(botoes, "Nova", func() -> void:
		if receita != null:
			_confirmar_descarte(func() -> void: nova_receita(_perfil)))
	_botao(botoes, "Abrir...", func() -> void:
		if receita != null:
			_confirmar_descarte(func() -> void: _abrir_dialogo(_dialogo_abrir)))
	_botao(botoes, "Salvar...", func() -> void: _abrir_dialogo(_dialogo_salvar))
	botoes.get_child(-1).tooltip_text = "Depois de salvo, a prévia recarrega quando o arquivo muda por fora"
	_botao(botoes, "Assar", func() -> void: assar_npc())
	_botao_assar = botoes.get_child(-1)
	_botao_assar.tooltip_text = "Faz deste NPC a cena pronta para o jogo, com os trajes, a ficha e os retratos"

	_rotulo_arquivo = Label.new()
	_rotulo_arquivo.clip_text = true
	_rotulo_arquivo.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	# Para a dica com o caminho inteiro aparecer.
	_rotulo_arquivo.mouse_filter = Control.MOUSE_FILTER_PASS
	coluna.add_child(_rotulo_arquivo)

	_situacao = Label.new()
	_situacao.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	coluna.add_child(_situacao)
	assar = AssarPainel.new()
	coluna.add_child(assar)


func _montar_previa() -> void:
	_abas_direita = TabContainer.new()
	_abas_direita.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(_abas_direita)
	var direita := VBoxContainer.new()
	direita.name = "NPC"
	_abas_direita.add_child(direita)
	lote = LotePainel.new()
	lote.abrir_pedido.connect(_abrir_do_lote)
	_abas_direita.add_child(lote)
	familia = FamiliaPainel.new()
	familia.abrir_pedido.connect(_abrir_do_lote)
	_abas_direita.add_child(familia)
	modulos_tela = ModulosPainel.new()
	modulos_tela.undo = undo
	modulos_tela.mudou.connect(_modulos_mudaram)
	_abas_direita.add_child(modulos_tela)
	previa = Previa3D.new()
	previa.size_flags_vertical = Control.SIZE_EXPAND_FILL
	direita.add_child(previa)
	comparador = Comparador.new()
	comparador.visible = false
	comparador.usar_pedido.connect(usar_lado)
	direita.add_child(comparador)
	var barra := HFlowContainer.new()
	barra.alignment = FlowContainer.ALIGNMENT_CENTER
	direita.add_child(barra)
	var corpo := Button.new()
	corpo.text = "Corpo inteiro"
	corpo.pressed.connect(func() -> void:
		if comparador.visible:
			comparador.enquadrar()
		else:
			previa.enquadrar())
	barra.add_child(corpo)
	var rosto := Button.new()
	rosto.text = "Rosto"
	rosto.pressed.connect(func() -> void:
		if _perfil == null:
			return
		if comparador.visible:
			comparador.enquadrar_rosto(_perfil.nome_esqueleto, _perfil.osso_cabeca)
		else:
			previa.enquadrar_rosto(_perfil.nome_esqueleto, _perfil.osso_cabeca))
	barra.add_child(rosto)
	var molas := CheckBox.new()
	molas.text = "Cabelo e saia balançando"
	molas.toggled.connect(func(ligadas: bool) -> void:
		previa.ligar_molas(ligadas)
		comparador.ligar_molas(ligadas))
	barra.add_child(molas)
	barra.add_child(VSeparator.new())
	_botao_pequeno(barra, "Fixar como A", "Guarda o NPC da tela no lado A", fixar.bind(0))
	_botao_pequeno(barra, "Fixar como B", "Guarda o NPC da tela no lado B", fixar.bind(1))
	_botao_comparar = CheckButton.new()
	_botao_comparar.text = "Comparar A e B"
	_botao_comparar.toggled.connect(comparar)
	barra.add_child(_botao_comparar)
	barra.add_child(VSeparator.new())
	_botoes_de_foto = [
		_botao_pequeno(barra, "Retrato", "Salva em PNG o busto do NPC da tela", tirar_retrato),
		_botao_pequeno(barra, "Folha de %d" % FOTOS_DA_FOLHA,
			"Sorteia %d NPCs (base, perfil e travas da tela) e salva numa folha PNG" % FOTOS_DA_FOLHA,
			func() -> void: tirar_folha()),
	]
	_botao_pequeno(barra, "Abrir fotos", "Abre a pasta das fotos", abrir_pasta_de_fotos)


## Um NPC da aba Lote vai para a edição. O que já foi salvo abre pelo arquivo, para continuar ligado a ele.
## Não pergunta nada: como no histórico, Ctrl+Z volta ao que estava.
func _abrir_do_lote(npc: ReceitaNpc, caminho: String) -> void:
	_abas_direita.current_tab = 0
	if caminho.is_empty() or not FileAccess.file_exists(caminho):
		_trazer_npc("Abrir do lote", ReceitaNpc.de_dicionario(npc.para_dicionario()))
	else:
		abrir_receita(caminho)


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
			if not _catalogo.serve(peca.id, _lista_de_crianca()):
				continue
			var miniatura := _miniatura(peca, _lista_de_crianca())
			if miniatura != null:
				lista.add_icon_item(miniatura, peca.id)
			else:
				lista.add_item(peca.id)
			lista.set_item_metadata(lista.item_count - 1, peca.id)
		lista.item_selected.connect(func(i: int) -> void: vestir(encaixe, lista.get_item_metadata(i)))
		linha.add_child(lista)
		_botao_pequeno(linha, ">", "Próxima peça", passar_peca.bind(encaixe, 1))
		_linhas_pecas[encaixe] = {"lista": lista, "trava": trava}


func _lista_de_crianca() -> bool:
	return receita != null and receita.e_crianca()


func _montar_linhas_do_emblema() -> void:
	_limpar(_caixa_emblema)
	_cores_do_emblema.clear()
	var linha := HBoxContainer.new()
	_caixa_emblema.add_child(linha)
	_trava_emblema = _botao_de_trava(linha, ReceitaNpc.TRAVA_DO_EMBLEMA)
	var rotulo := Label.new()
	rotulo.text = "Emblema"
	rotulo.custom_minimum_size.x = 96
	linha.add_child(rotulo)
	_lista_emblemas = OptionButton.new()
	_lista_emblemas.tooltip_text = "Desenho de guilda, ordem ou templo aplicado na roupa"
	_lista_emblemas.add_item(TEXTO_SEM_EMBLEMA)
	_lista_emblemas.set_item_metadata(0, "")
	var emblemas := _montador(_perfil).emblemas
	for id: String in emblemas.desenhos:
		var figura := emblemas.imagem({"desenho": id}, 48)
		if figura != null:
			_lista_emblemas.add_icon_item(ImageTexture.create_from_image(figura), str(emblemas.desenhos[id].get("nome", id)))
		else:
			_lista_emblemas.add_item(str(emblemas.desenhos[id].get("nome", id)))
		_lista_emblemas.set_item_metadata(-1, id)
	_lista_emblemas.item_selected.connect(func(i: int) -> void:
		mudar_emblema("desenho", _lista_emblemas.get_item_metadata(i)))
	_lista_lugares = OptionButton.new()
	_lista_lugares.tooltip_text = "Onde o emblema fica"
	for lugar: String in _perfil.lugares_de_emblema:
		_lista_lugares.add_item(str(_perfil.lugares_de_emblema[lugar].get("nome", lugar)))
		_lista_lugares.set_item_metadata(-1, lugar)
	_lista_lugares.item_selected.connect(func(i: int) -> void:
		mudar_emblema("lugar", _lista_lugares.get_item_metadata(i)))
	for lista: OptionButton in [_lista_emblemas, _lista_lugares]:
		lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lista.fit_to_longest_item = false
		lista.clip_text = true
		lista.add_theme_constant_override(&"icon_max_width", 24)
		linha.add_child(lista)
	var cores := HBoxContainer.new()
	_caixa_emblema.add_child(cores)
	for qual: String in ["cor_1", "cor_2"]:
		var seletor := ColorPickerButton.new()
		seletor.edit_alpha = false
		seletor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		seletor.custom_minimum_size.y = 24
		seletor.tooltip_text = "Cor do fundo do emblema" if qual == "cor_1" else "Cor do desenho do emblema"
		seletor.color_changed.connect(func(cor: Color) -> void: mudar_emblema(qual, "#" + cor.to_html(false), true))
		cores.add_child(seletor)
		_cores_do_emblema[qual] = seletor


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
		if _lista_de_crianca() and _perfil.paletas_infantis.has(alvo):
			cores = _perfil.paletas_infantis[alvo]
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


## Miniatura da peça: o pedaço da prévia onde o encaixe aparece. Nulo se a prévia não abrir. Para criança, o cabelo
## mostra só a cabeça do manequim.
func _miniatura(peca: CatalogoPecas.Peca, crianca: bool, perfil: PerfilDeBase = _perfil) -> Texture2D:
	var chave := peca.caminho_previa + ("|crianca" if crianca else "")
	if _miniaturas.has(chave):
		return _miniaturas[chave]
	if not FileAccess.file_exists(peca.caminho_previa):
		return null
	var imagem := Image.load_from_file(ProjectSettings.globalize_path(peca.caminho_previa))
	if imagem == null:
		return null
	var recortes := perfil.recortes_miniatura_infantil if crianca else perfil.recortes_miniatura
	if recortes.has(peca.encaixe):
		var recorte: Rect2i = recortes[peca.encaixe]
		imagem = imagem.get_region(recorte.intersection(Rect2i(Vector2i.ZERO, imagem.get_size())))
	var escala := float(LADO_MINIATURA) / maxi(imagem.get_width(), imagem.get_height())
	imagem.resize(maxi(1, roundi(imagem.get_width() * escala)), maxi(1, roundi(imagem.get_height() * escala)),
		Image.INTERPOLATE_LANCZOS)
	var textura := ImageTexture.create_from_image(imagem)
	_miniaturas[chave] = textura
	return textura


## Cadeado e caixa de texto de um campo da ficha.
func _linha_de_ficha(pai: Control, campo: String, dica: String) -> LineEdit:
	var linha := HBoxContainer.new()
	pai.add_child(linha)
	var trava := _botao_de_trava(linha, ReceitaNpc.trava_de_ficha(campo))
	var caixa := LineEdit.new()
	caixa.placeholder_text = dica
	caixa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caixa.text_changed.connect(func(texto: String) -> void: escrever_ficha(campo, texto))
	linha.add_child(caixa)
	_linhas_ficha[campo] = {"texto": caixa, "trava": trava}
	return caixa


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


## Lista do histórico ou dos favoritos: um clique traz o NPC.
func _criar_lista_de_npcs(dica: String) -> ItemList:
	var lista := ItemList.new()
	lista.fixed_icon_size = Vector2i(48, 48)
	lista.tooltip_text = dica
	var trazer := func(i: int) -> void:
		var item: Dictionary = lista.get_item_metadata(i)
		_trazer_npc(dica, ReceitaNpc.de_dicionario(item["receita"]))
	lista.item_clicked.connect(func(i: int, _onde: Vector2, botao: int) -> void:
		if botao == MOUSE_BUTTON_LEFT:
			trazer.call(i))
	lista.item_activated.connect(trazer)
	return lista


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
