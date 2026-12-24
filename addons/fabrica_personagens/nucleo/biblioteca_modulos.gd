@tool
extends RefCounted
## Os módulos que o projeto tem: os de exemplo, que vêm com o plugin, e os da pasta do projeto
## (res://modulos). Com o mesmo id, vale o da pasta do projeto. É o que a tela de módulos usa:
##
##     var biblioteca := BibliotecaModulos.new()
##     var lido := biblioteca.importar("C:/baixados/fama.modulo.json")
##     if lido["ja_existe"]: ...  # perguntar, e então importar(caminho, true)
##
## Os módulos saem daqui em cópia: mudar um não vale nada até salvar().

const Configuracao := preload("configuracao.gd")
const DefinicaoModulo := preload("definicao_modulo.gd")
const Dados := preload("dados.gd")

var pasta: String
var pasta_exemplos: String
## Arquivos que não deu para ler na última leitura. Eles ficam onde estão.
var erros: PackedStringArray = []

var _modulos: Dictionary[String, DefinicaoModulo] = {}
## Só os da pasta do projeto: id -> arquivo.
var _caminhos: Dictionary[String, String] = {}


func _init(pasta_: String = "", pasta_exemplos_: String = Configuracao.PASTA_MODULOS_DE_EXEMPLO) -> void:
	pasta = pasta_ if not pasta_.is_empty() else Configuracao.pasta_modulos()
	pasta_exemplos = pasta_exemplos_
	recarregar()


func recarregar() -> void:
	erros.clear()
	_modulos.clear()
	_caminhos.clear()
	_ler_pasta(pasta_exemplos, false)
	_ler_pasta(pasta, true)


## Todos, em ordem de nome.
func modulos() -> Array[DefinicaoModulo]:
	var lista: Array[DefinicaoModulo] = []
	for id: String in _modulos:
		lista.append(modulo(id))
	lista.sort_custom(func(a: DefinicaoModulo, b: DefinicaoModulo) -> bool:
		return a.nome.naturalnocasecmp_to(b.nome) < 0)
	return lista


## O módulo, ou null se não houver.
func modulo(id: String) -> DefinicaoModulo:
	return _copia(_modulos[id]) if _modulos.has(id) else null


## Veio com o plugin e não foi trocado por um do projeto.
func e_de_exemplo(id: String) -> bool:
	return _modulos.has(id) and not _caminhos.has(id)


## Um módulo novo, com um id que ainda não existe. Só entra na lista com salvar().
func criar(nome: String) -> DefinicaoModulo:
	var m := DefinicaoModulo.new()
	m.nome = nome.strip_edges()
	var comeco := DefinicaoModulo.id_de_nome(nome)
	m.id = comeco
	var numero := 2
	while _modulos.has(m.id):
		m.id = "%s_%d" % [comeco, numero]
		numero += 1
	return m


## Um módulo novo igual ao que tem este id, com outro id e outro nome ("Vida" -> "Vida (cópia)"), para
## mudar à vontade. Como criar(), só entra na lista com salvar(). null se não houver o módulo.
func copiar(id: String, nome_novo: String = "") -> DefinicaoModulo:
	if not _modulos.has(id):
		return null
	var m: DefinicaoModulo = _copia(_modulos[id])
	m.nome = nome_novo.strip_edges() if not nome_novo.strip_edges().is_empty() else "%s (cópia)" % m.nome
	m.nome = m.nome.left(DefinicaoModulo.NOME_MAXIMO)
	m.id = criar(m.nome).id
	m.versao = 1
	return m


## Grava na pasta do projeto. Se já havia um com esse id e os campos mudaram, a versão sobe sozinha.
## Devolve por que não deu, ou "".
func salvar(m: DefinicaoModulo) -> String:
	_acertar_versao(m)
	return _gravar(m)


## {"modulo", "erro", "ja_existe"}. Módulo com id que já existe não entra sem "substituir": a tela
## pergunta antes. Os NPCs que já o usam não mudam.
func importar(caminho: String, substituir: bool = false) -> Dictionary:
	return _importar(DefinicaoModulo.de_arquivo(caminho), substituir)


## Como importar(), com o texto colado.
func importar_texto(texto: String, substituir: bool = false) -> Dictionary:
	return _importar(DefinicaoModulo.de_texto(texto), substituir)


## Grava uma cópia do módulo num arquivo, para mandar a alguém. Devolve por que não deu, ou "".
func exportar(id: String, caminho: String) -> String:
	if not _modulos.has(id):
		return "Não conheço o módulo %s" % id
	if not caminho.ends_with("." + DefinicaoModulo.EXTENSAO):
		caminho = caminho.trim_suffix(".json").trim_suffix(".modulo") + "." + DefinicaoModulo.EXTENSAO
	var err := Dados.gravar(caminho, _modulos[id].para_dicionario())
	return "" if err == OK else "Não consegui gravar %s: %s" % [caminho, error_string(err)]


## Apaga o arquivo de um módulo do projeto (a tela pergunta antes). Os valores que os NPCs têm nele
## continuam nas receitas. Se havia um de exemplo com o mesmo id, ele volta. Os de exemplo não se apagam.
func apagar(id: String) -> String:
	if not _caminhos.has(id):
		return "Só dá para apagar módulo da pasta do projeto"
	var err := DirAccess.remove_absolute(_caminhos[id])
	recarregar()
	return "" if err == OK else "Não consegui apagar o módulo %s: %s" % [id, error_string(err)]


func _importar(lido: Dictionary, substituir: bool) -> Dictionary:
	lido["ja_existe"] = false
	if lido["modulo"] == null:
		return lido
	var m: DefinicaoModulo = lido["modulo"]
	if _modulos.has(m.id) and not substituir:
		lido["ja_existe"] = true
		lido["erro"] = "Já existe um módulo \"%s\" (%s, versão %d)" % [m.id, _modulos[m.id].nome, _modulos[m.id].versao]
		return lido
	_acertar_versao(m)
	lido["erro"] = _gravar(m)
	return lido


## Trocar um módulo por outro de mesmo id nunca baixa a versão (os NPCs avisariam), e sobe se mudou.
func _acertar_versao(m: DefinicaoModulo) -> void:
	var antes := modulo(m.id)
	if antes != null and m.versao <= antes.versao:
		m.versao = antes.versao
		if m.para_dicionario() != antes.para_dicionario():
			m.versao += 1


func _gravar(m: DefinicaoModulo) -> String:
	var problema := m.conferir()
	if not problema.is_empty():
		return problema
	# Maior que o limite, o arquivo não abriria de volta.
	if JSON.stringify(m.para_dicionario(), "\t", false).to_utf8_buffer().size() >= DefinicaoModulo.TAMANHO_MAXIMO:
		return "Módulo grande demais (máximo %d KB)" % (DefinicaoModulo.TAMANHO_MAXIMO / 1024)
	var caminho: String = _caminhos.get(m.id, pasta.path_join("%s.%s" % [m.id, DefinicaoModulo.EXTENSAO]))
	if not _caminhos.has(m.id) and FileAccess.file_exists(caminho):
		return "%s já existe e não é um módulo que eu consiga ler; não gravei por cima" % caminho
	var err := Dados.gravar(caminho, m.para_dicionario())
	if err != OK:
		return "Não consegui gravar %s: %s" % [caminho, error_string(err)]
	_modulos[m.id] = _copia(m)
	_caminhos[m.id] = caminho
	return ""


func _ler_pasta(de: String, do_projeto: bool) -> void:
	if not DirAccess.dir_exists_absolute(de):
		return
	for arquivo: String in DirAccess.get_files_at(de):
		if not arquivo.ends_with("." + DefinicaoModulo.EXTENSAO):
			continue
		var caminho := de.path_join(arquivo)
		var lido := DefinicaoModulo.de_arquivo(caminho)
		var m: DefinicaoModulo = lido["modulo"]
		if m == null:
			erros.append("%s: %s" % [arquivo, lido["erro"]])
		elif do_projeto and _caminhos.has(m.id):
			erros.append("%s: o id \"%s\" já é o de %s" % [arquivo, m.id, _caminhos[m.id].get_file()])
		else:
			_modulos[m.id] = m
			if do_projeto:
				_caminhos[m.id] = caminho


static func _copia(m: DefinicaoModulo) -> DefinicaoModulo:
	return m.duplicar() as DefinicaoModulo
