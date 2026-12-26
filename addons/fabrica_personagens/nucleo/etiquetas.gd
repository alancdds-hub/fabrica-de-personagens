@tool
extends RefCounted
## Etiquetas de personalidade e fama (vaidoso, desleixado, humilde, temido, famoso...). Na receita: "etiquetas":
## ["vaidosa", "Rainha do Queijo"]. Etiqueta conhecida pesa no sorteio de roupa, cor, itens, pose e expressão, sem obrigar
## nada; a que ninguém conhece é texto livre e só fica anotada.
##
## São dado (etiquetas/*.etiquetas.json, as do plugin e as do projeto). O arquivo traz "estilos" (nome -> ids de
## peças e de itens; "" é ficar sem item) e "etiquetas", que dizem quanto cada estilo e cada jeito de cor pesa.
## Formato em docs/RECEITA_NPC.md.

const Configuracao := preload("configuracao.gd")
const DefinicaoModulo := preload("definicao_modulo.gd")
const Dados := preload("dados.gd")

const EXTENSAO := ".etiquetas.json"
## Nem várias etiquetas juntas tiram uma peça do sorteio, nem a tornam obrigatória.
const PESO_MINIMO := 0.1
const PESO_MAXIMO := 8.0

static var _do_projeto: RefCounted

## id -> a etiqueta, como está no arquivo.
var etiquetas: Dictionary[String, Dictionary] = {}
## Arquivos que não deu para ler.
var erros: PackedStringArray = []
## id da peça ou do item -> nomes dos estilos.
var _estilos: Dictionary[String, PackedStringArray] = {}
var _nomes: Dictionary[String, String] = {}


## Com o mesmo id, vale a etiqueta da pasta do projeto; os estilos dos arquivos se somam.
func _init(pastas: Array[String] = [Configuracao.PASTA_ETIQUETAS_DO_PLUGIN, Configuracao.pasta_etiquetas()]) -> void:
	for pasta: String in pastas:
		if not DirAccess.dir_exists_absolute(pasta):
			continue
		for arquivo: String in DirAccess.get_files_at(pasta):
			if arquivo.ends_with(EXTENSAO):
				_ler_arquivo(pasta.path_join(arquivo))


## As do plugin e do projeto, lidas uma vez. "de_novo" relê os arquivos.
static func do_projeto(de_novo: bool = false) -> RefCounted:
	if _do_projeto == null or de_novo:
		_do_projeto = new()
	return _do_projeto


func _ler_arquivo(caminho: String) -> void:
	var lido := Dados.de_texto(FileAccess.get_file_as_string(caminho))
	var d: Dictionary = lido["dados"] if lido["dados"] != null else {}
	if not (d.get("etiquetas", []) is Array and d.get("estilos", {}) is Dictionary) or d.is_empty():
		erros.append("%s: esperava {\"estilos\": {...}, \"etiquetas\": [...]} %s" % [caminho.get_file(), lido["erro"]])
		return
	for estilo: String in d.get("estilos", {}):
		if not d["estilos"][estilo] is Array:
			erros.append("%s: estilo %s sem lista de ids" % [caminho.get_file(), estilo])
			continue
		for id: Variant in d["estilos"][estilo]:
			var ja: PackedStringArray = _estilos.get(str(id), PackedStringArray())
			if not ja.has(estilo):
				ja.append(estilo)
			_estilos[str(id)] = ja
	for e: Variant in d.get("etiquetas", []):
		if not e is Dictionary or str(e.get("id", "")).is_empty():
			erros.append("%s: etiqueta sem id" % caminho.get_file())
			continue
		var id := str(e["id"])
		etiquetas[id] = e
		for nome: String in [id, nome_de(e, "m"), nome_de(e, "f")] + Array(e.get("nomes", [])):
			_nomes[DefinicaoModulo.simplificar(nome)] = id


## A etiqueta conhecida pelo id ou pelo nome ("Vaidosa" e "vaidoso" são a mesma), ou {} se for texto livre.
func achar(texto: String) -> Dictionary:
	return etiquetas.get(_nomes.get(DefinicaoModulo.simplificar(texto), ""), {})


## Como a etiqueta se escreve para este sexo ("Vaidoso", "Vaidosa").
static func nome_de(etiqueta: Dictionary, sexo: String) -> String:
	var nome := str(etiqueta.get("nome", etiqueta.get("id", "")))
	return str(etiqueta.get("nome_f", nome)) if sexo == "f" else nome


## "vaidosa, Rainha do Queijo" -> os textos, sem vazios.
static func separar(texto: String) -> PackedStringArray:
	var lista := PackedStringArray()
	for parte: String in texto.split(",", false):
		if not parte.strip_edges().is_empty():
			lista.append(parte.strip_edges())
	return lista


## Só as conhecidas, sem repetir. Vazio = o sorteio é o de sempre.
func conhecidas(textos: PackedStringArray) -> Array[Dictionary]:
	var lista: Array[Dictionary] = []
	for texto: String in textos:
		var e := achar(texto)
		if not e.is_empty() and not lista.has(e):
			lista.append(e)
	return lista


## Quanto as etiquetas puxam para esta peça ou este item (1 = tanto faz).
func peso_do_id(lista: Array[Dictionary], id: String) -> float:
	var peso := 1.0
	for e: Dictionary in lista:
		for estilo: String in _estilos.get(id, PackedStringArray()):
			peso *= _numero(e.get("estilos", {}), estilo)
	return clampf(peso, PESO_MINIMO, PESO_MAXIMO)


## Quanto as etiquetas puxam para esta pose (chave "posturas") ou esta expressão (chave "expressoes"); 1 = tanto faz.
func peso_do_jeito(lista: Array[Dictionary], chave: String, id: String) -> float:
	var peso := 1.0
	for e: Dictionary in lista:
		peso *= _numero(e.get(chave, {}), id)
	return clampf(peso, PESO_MINIMO, PESO_MAXIMO)


func peso_da_cor(lista: Array[Dictionary], alvo: String, cor: Color) -> float:
	var peso := 1.0
	for e: Dictionary in lista:
		var cores: Variant = e.get("cores", {})
		var do_alvo: Variant = cores.get(alvo, {}) if cores is Dictionary else {}
		for jeito: String in jeitos_da_cor(cor):
			peso *= _numero(do_alvo, jeito)
	return clampf(peso, PESO_MINIMO, PESO_MAXIMO)


## Como a cor é: "viva" ou, sem força, "clara" ou "apagada"; e "escura", junto com qualquer uma.
static func jeitos_da_cor(cor: Color) -> PackedStringArray:
	var jeitos := PackedStringArray(["viva" if cor.s >= 0.25 else "clara" if cor.v >= 0.85 else "apagada"])
	if cor.v < 0.6:
		jeitos.append("escura")
	return jeitos


static func _numero(pesos: Variant, chave: String) -> float:
	var n: Variant = pesos.get(chave, 1.0) if pesos is Dictionary else 1.0
	return maxf(float(n), 0.0) if n is int or n is float else 1.0


## Os estilos de uma peça ou de um item ("fino", "simples", "sombrio"...), como estão nos arquivos. Vazio se não tem.
func estilos_do(id: String) -> PackedStringArray:
	return _estilos.get(id, PackedStringArray())
