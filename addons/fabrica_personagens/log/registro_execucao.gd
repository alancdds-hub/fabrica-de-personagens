@tool
extends Logger
## Log de cada execução, com aviso de fechamento que não foi limpo.
##
## Enquanto o programa está aberto o arquivo se chama "<canal>_<data>_<pid>.aberto.log". Ao fechar
## direito ele perde o ".aberto". Se na próxima abertura ainda houver um ".aberto.log" que ninguém
## segura, aquela execução caiu, e o log dela é copiado para a pasta de relatórios.
##
## Custo: nada por quadro. Só há trabalho quando algo é impresso, e a gravação é limitada em tamanho.
## Não depende do resto do plugin: um jogo pode usar uma cópia deste arquivo.

const MARCA_ABERTO := ".aberto.log"
const LOGS_GUARDADOS := 10
const RELATORIOS_GUARDADOS := 20
const TAMANHO_MAXIMO := 1024 * 1024
## Acima disso no mesmo segundo, para de descarregar a cada linha (um erro repetido não trava nada).
const DESCARGAS_POR_SEGUNDO := 100

## Relatórios criados nesta abertura, um por execução que caiu.
var relatorios_novos: PackedStringArray = []

var _pasta_logs: String
var _pasta_relatorios: String
var _arquivo: FileAccess
var _caminho: String
var _trava := Mutex.new()
var _bytes := 0
var _segundo := -1
var _descargas := 0


## "canal" separa programas que usam a mesma pasta, por exemplo "editor" e "jogo".
static func iniciar(canal: String, pasta: String) -> Logger:
	var registro: Logger = new()
	registro._abrir(canal, pasta)
	OS.add_logger(registro)
	return registro


## Chame ao fechar normalmente. Sem esta chamada, a próxima abertura entende que houve queda.
func encerrar() -> void:
	OS.remove_logger(self)
	_trava.lock()
	if _arquivo != null:
		_arquivo.store_line("--- fechamento limpo em %s" % Time.get_datetime_string_from_system(false, true))
		_arquivo.close()
		_arquivo = null
		DirAccess.rename_absolute(_caminho, _caminho.replace(MARCA_ABERTO, ".log"))
	_trava.unlock()


func pasta_relatorios() -> String:
	return _pasta_relatorios


func _abrir(canal: String, pasta: String) -> void:
	_pasta_logs = pasta.path_join("logs")
	_pasta_relatorios = pasta.path_join("relatorios")
	DirAccess.make_dir_recursive_absolute(_pasta_logs)
	_recolher_quedas(canal)
	_limpar(_pasta_logs, canal, LOGS_GUARDADOS)
	_limpar(_pasta_relatorios, canal, RELATORIOS_GUARDADOS)

	var agora := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	_caminho = _pasta_logs.path_join("%s_%s_%d%s" % [canal, agora, OS.get_process_id(), MARCA_ABERTO])
	_arquivo = FileAccess.open(_caminho, FileAccess.WRITE)
	if _arquivo == null:
		return
	_escrever("--- %s | %s | Godot %s | %s %s | %s" % [
		canal,
		Time.get_datetime_string_from_system(false, true),
		Engine.get_version_info()["string"],
		OS.get_name(),
		OS.get_version(),
		RenderingServer.get_video_adapter_name(),
	])


func _recolher_quedas(canal: String) -> void:
	for nome: String in DirAccess.get_files_at(_pasta_logs):
		if not (nome.begins_with(canal + "_") and nome.ends_with(MARCA_ABERTO)):
			continue
		# No Windows não dá para renomear um arquivo aberto por outro programa: se falhar, aquela
		# execução ainda está rodando (dois editores ao mesmo tempo, por exemplo).
		var fechado := nome.replace(MARCA_ABERTO, ".queda.log")
		var destino := _pasta_logs.path_join(fechado)
		if DirAccess.rename_absolute(_pasta_logs.path_join(nome), destino) != OK:
			continue
		DirAccess.make_dir_recursive_absolute(_pasta_relatorios)
		var relatorio := _pasta_relatorios.path_join(fechado)
		if DirAccess.copy_absolute(destino, relatorio) == OK:
			relatorios_novos.append(relatorio)


## O nome tem a data, então a ordem alfabética é a ordem do tempo.
func _limpar(pasta: String, canal: String, guardar: int) -> void:
	var nomes: Array[String] = []
	for nome: String in DirAccess.get_files_at(pasta):
		if nome.begins_with(canal + "_") and nome.ends_with(".log") and not nome.ends_with(MARCA_ABERTO):
			nomes.append(nome)
	nomes.sort()
	for i: int in maxi(0, nomes.size() - guardar):
		DirAccess.remove_absolute(pasta.path_join(nomes[i]))


func _log_message(mensagem: String, erro: bool) -> void:
	_escrever(("[erro] " if erro else "") + mensagem.strip_edges(false, true))


func _log_error(funcao: String, arquivo: String, linha: int, codigo: String, explicacao: String,
		_avisar_editor: bool, tipo: int, pilhas: Array[ScriptBacktrace]) -> void:
	var rotulo := "AVISO" if tipo == ERROR_TYPE_WARNING else "ERRO"
	var texto := "%s: %s\n    em %s (%s:%d)" % [
		rotulo, explicacao if not explicacao.is_empty() else codigo, funcao, arquivo, linha]
	for pilha: ScriptBacktrace in pilhas:
		if not pilha.is_empty():
			texto += "\n" + pilha.format(4)
	_escrever(texto)


## Pode ser chamado de qualquer thread. Nada aqui pode imprimir: voltaria para cá.
func _escrever(linha: String) -> void:
	_trava.lock()
	if _arquivo != null and _bytes < TAMANHO_MAXIMO:
		_bytes += linha.length() + 1
		_arquivo.store_line(linha)
		var cheio := _bytes >= TAMANHO_MAXIMO
		if cheio:
			_arquivo.store_line("--- limite de tamanho do log")
		var segundo := Time.get_ticks_msec() / 1000
		if segundo != _segundo:
			_segundo = segundo
			_descargas = 0
		if cheio or _descargas < DESCARGAS_POR_SEGUNDO:
			_descargas += 1
			_arquivo.flush()
	_trava.unlock()
