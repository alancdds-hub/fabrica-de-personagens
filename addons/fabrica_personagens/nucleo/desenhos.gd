@tool
extends RefCounted
## Os desenhos das camadas (tatuagem, bordado...) e as marcas de estado (cicatriz, sujeira, luto...), do plugin e do projeto.
##
## Do plugin: desenhos/*.desenhos.json, feitos por ferramentas/desenhos/gerar_desenhos.py, e marcas/*.marcas.json.
## Do projeto: um PNG com transparência em res://desenhos já é um desenho, sem código e sem arquivo a mais ("rosa_azul.png"
## vira o desenho "rosa_azul"). Quem quiser diz mais num "rosa_azul.json" ao lado: nome, tipo ("tatuagem" ou "bordado"),
## tamanho_cm, lugares, tingir, origem (de quem é o desenho; sem ela o NPC não sai para entrega). Marcas novas vão em res://marcas. Formato em docs/RECEITA_NPC.md.
##
## Do projeto só se abre PNG, lido como PNG (nada de load() em arquivo do usuário), com limite de tamanho; e nenhum desenho
## do projeto serve a criança.

const Configuracao := preload("configuracao.gd")
const Dados := preload("dados.gd")
const MarcasVivas := preload("../execucao/marcas_vivas.gd")

const EXTENSAO := ".desenhos.json"
const EXTENSAO_DAS_MARCAS := ".marcas.json"
## Limites do PNG do usuário: o lado em pontos e o arquivo em bytes.
const LADO_MAXIMO := 1024
const LADO_MINIMO := 8
const PESO_MAXIMO := 2 * 1024 * 1024
const TAMANHO_PADRAO_CM := 10.0
const TIPOS_DO_PROJETO: Array[String] = ["tatuagem", "bordado"]
## Os únicos tipos de camada que criança pode ter na receita. As marcas de criança estão em cada marca.
const TIPOS_DE_CRIANCA: Array[String] = ["sardas", "pintas"]
const NOMES_DOS_TIPOS := {"tatuagem": "Tatuagem", "bordado": "Bordado na roupa", "sardas": "Sardas", "pintas": "Pintas",
	"barba": "Barba", "maquiagem": "Maquiagem", "rugas": "Rugas"}

static var _do_projeto: RefCounted

## O que o MarcasVivas usa: {"desenhos": {id: ...}, "marcas": {id: ...}}.
var dados := {"desenhos": {}, "marcas": {}}
## Chance de cada tipo no sorteio, do plugin: tipo -> número de 0 a 1.
var chances: Dictionary = {}
## Quanto a idade puxa a chance: idade -> {tipo: vezes}.
var chances_por_idade: Dictionary = {}
## O mesmo para o sexo: "f" ou "m" -> {tipo: vezes}.
var chances_por_sexo: Dictionary = {}
## Arquivos que não deu para usar, e por quê (a aba mostra).
var erros: PackedStringArray = []


## O que é do projeto entra por último, mas não troca um desenho ou marca do plugin.
func _init(desenhos_do_projeto: String = Configuracao.pasta_desenhos(), marcas_do_projeto: String = Configuracao.pasta_marcas()) -> void:
	for arquivo: String in _arquivos(Configuracao.PASTA_DESENHOS_DO_PLUGIN, EXTENSAO):
		var d := _ler(arquivo)
		chances.merge(d.get("chances", {}))
		chances_por_idade.merge(d.get("chances_por_idade", {}))
		chances_por_sexo.merge(d.get("chances_por_sexo", {}))
		_somar("desenhos", d, arquivo)
	for arquivo: String in _arquivos(Configuracao.PASTA_MARCAS_DO_PLUGIN, EXTENSAO_DAS_MARCAS):
		_somar("marcas", _ler(arquivo), arquivo)
	for arquivo: String in _arquivos(desenhos_do_projeto, ".png"):
		_ler_png(arquivo)
	for arquivo: String in _arquivos(marcas_do_projeto, EXTENSAO_DAS_MARCAS):
		_somar("marcas", _ler(arquivo), arquivo)


## Lidos uma vez. "de_novo" relê os arquivos.
static func do_projeto(de_novo: bool = false) -> RefCounted:
	if _do_projeto == null or de_novo:
		_do_projeto = new()
	return _do_projeto


static func _arquivos(pasta: String, fim: String) -> PackedStringArray:
	var lista := PackedStringArray()
	if DirAccess.dir_exists_absolute(pasta):
		for arquivo: String in DirAccess.get_files_at(pasta):
			if arquivo.to_lower().ends_with(fim):
				lista.append(pasta.path_join(arquivo))
	lista.sort()
	return lista


func _ler(caminho: String) -> Dictionary:
	var lido := Dados.de_texto(FileAccess.get_file_as_string(caminho))
	if lido["dados"] == null:
		erros.append("%s: %s" % [caminho.get_file(), lido["erro"]])
		return {}
	return Dados.arrumar(lido["dados"])


func _somar(grupo: String, d: Dictionary, arquivo: String) -> void:
	var lista: Variant = d.get(grupo, [])
	for item: Variant in lista if lista is Array else []:
		if not item is Dictionary or not Dados.id_simples(str(item.get("id", "")), 2, 40):
			erros.append("%s: há um item sem id válido (letras minúsculas sem acento, números e _)" % arquivo.get_file())
		elif dados[grupo].has(item["id"]):
			erros.append("%s: o id \"%s\" já existe; use outro" % [arquivo.get_file(), item["id"]])
		else:
			dados[grupo][str(item["id"])] = item


func _ler_png(caminho: String) -> void:
	var arquivo := caminho.get_file()
	var id := arquivo.get_basename()
	if not Dados.id_simples(id, 2, 40):
		erros.append("%s: o nome do arquivo só pode ter letras minúsculas sem acento, números e _" % arquivo)
		return
	if dados["desenhos"].has(id):
		erros.append("%s: já existe um desenho com esse nome; dê outro" % arquivo)
		return
	var lido := ler_png(caminho)
	if not lido["erro"].is_empty():
		erros.append("%s: %s" % [arquivo, lido["erro"]])
		return
	var extra := {}
	if FileAccess.file_exists(caminho.get_basename() + ".json"):
		extra = _ler(caminho.get_basename() + ".json")
	var tipo := str(extra.get("tipo", "tatuagem"))
	if not TIPOS_DO_PROJETO.has(tipo):
		erros.append("%s.json: o tipo é \"tatuagem\" ou \"bordado\"; usei tatuagem" % id)
		tipo = "tatuagem"
	var cm: Variant = extra.get("tamanho_cm", TAMANHO_PADRAO_CM)
	var largo := clampf(cm, 1.0, 40.0) if cm is int or cm is float else TAMANHO_PADRAO_CM
	var medida: Vector2i = lido["tamanho"]
	var maior := float(maxi(medida.x, medida.y))
	var tela := [-largo * medida.x / maior * 0.5, -largo * medida.y / maior * 0.5, largo * medida.x / maior, largo * medida.y / maior]
	var lugares: Array = []
	for lugar: Variant in extra.get("lugares", []) if extra.get("lugares", []) is Array else []:
		lugares.append(str(lugar))
	dados["desenhos"][id] = {"id": id, "nome": str(extra.get("nome", id.capitalize())), "tipo": tipo, "do_projeto": true, "origem": str(extra.get("origem", "")),
		"sobre": "roupa" if tipo == "bordado" else "pele", "tela": tela, "png": lido["base64"], "tingir": extra.get("tingir", false) == true,
		"lugares": lugares if not lugares.is_empty() else (["peito"] if tipo == "bordado" else ["braco_e", "braco_d", "costas"])}


## {"base64", "tamanho", "erro"}: confere o arquivo antes de abrir a imagem (o cabeçalho diz o tamanho dela).
static func ler_png(caminho: String) -> Dictionary:
	var falha := func(erro: String) -> Dictionary: return {"base64": "", "tamanho": Vector2i.ZERO, "erro": erro}
	if caminho.get_extension().to_lower() != "png":
		return falha.call("só PNG serve")
	var arquivo := FileAccess.open(caminho, FileAccess.READ)
	if arquivo == null:
		return falha.call("não consegui abrir")
	if arquivo.get_length() > PESO_MAXIMO:
		return falha.call("tem %.1f MB; o limite é %d MB" % [arquivo.get_length() / 1048576.0, PESO_MAXIMO / 1048576])
	var bytes := arquivo.get_buffer(arquivo.get_length())
	if bytes.size() < 33 or bytes.slice(0, 8) != PackedByteArray([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]):
		return falha.call("não é um PNG de verdade")
	var largura := bytes[16] << 24 | bytes[17] << 16 | bytes[18] << 8 | bytes[19]
	var altura := bytes[20] << 24 | bytes[21] << 16 | bytes[22] << 8 | bytes[23]
	if largura > LADO_MAXIMO or altura > LADO_MAXIMO or largura < LADO_MINIMO or altura < LADO_MINIMO:
		return falha.call("tem %d x %d pontos; cada lado precisa ter de %d a %d" % [largura, altura, LADO_MINIMO, LADO_MAXIMO])
	var imagem := Image.new()
	if imagem.load_png_from_buffer(bytes) != OK:
		return falha.call("o PNG está estragado")
	if imagem.detect_alpha() == Image.ALPHA_NONE:
		return falha.call("não tem transparência: o fundo apareceria como um quadrado na pele")
	imagem.convert(Image.FORMAT_RGBA8)
	return {"base64": Marshalls.raw_to_base64(imagem.save_png_to_buffer()), "tamanho": Vector2i(largura, altura), "erro": ""}


func desenho(id: String) -> Dictionary:
	return dados["desenhos"].get(id, {})


func marca(id: String) -> Dictionary:
	return dados["marcas"].get(id, {})


## Os desenhos que se escolhem numa camada (os que são só de marca ficam de fora), por tipo e nome.
func lista(tipo: String = "", crianca: bool = false) -> Array[Dictionary]:
	var saida: Array[Dictionary] = []
	for d: Dictionary in dados["desenhos"].values():
		if str(d.get("tipo", "")) != "marca" and (tipo.is_empty() or d["tipo"] == tipo) and (not crianca or camada_de_crianca(d["id"])):
			saida.append(d)
	saida.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a["nome"]).naturalnocasecmp_to(str(b["nome"])) < 0 if a["tipo"] == b["tipo"] else str(a["tipo"]) > str(b["tipo"]))
	return saida


## As marcas, na ordem do arquivo. Para criança, só as que dizem o que fazer nela.
func lista_de_marcas(crianca: bool = false) -> Array[Dictionary]:
	var saida: Array[Dictionary] = []
	for m: Dictionary in dados["marcas"].values():
		if MarcasVivas.serve(m, crianca):
			saida.append(m)
	return saida


## O desenho tem onde ficar numa base com estes lugares? (A base sem medidas do rosto não tem onde pôr barba.) O do projeto
## sempre aparece: quem o fez pode ter escrito um lugar errado, e o aviso da montagem diz qual.
static func tem_onde(d: Dictionary, lugares: Dictionary) -> bool:
	return d.get("do_projeto", false) == true or d.get("lugares", []).any(func(l: String) -> bool: return lugares.has(l))


## O desenho serve neste lugar? O feito só para o rosto (barba, ruga) fica nos lugares dele, o da roupa nunca vai no rosto, e
## a tatuagem vai em qualquer um.
static func combina(d: Dictionary, lugar: String, lugares: Dictionary) -> bool:
	var do_rosto := func(l: String) -> bool: return lugares.get(l, {}).get("parte", "") == "rosto"
	var dele: Array = d.get("lugares", [])
	if not dele.is_empty() and dele.all(do_rosto):
		return dele.has(lugar)
	return str(d.get("sobre", "")) != "roupa" or not do_rosto.call(lugar)


func camada_de_crianca(id: String) -> bool:
	var d := desenho(id)
	return d.get("crianca", false) == true and d.get("do_projeto", false) != true and TIPOS_DE_CRIANCA.has(str(d.get("tipo", "")))


## O arquivo único que o jogo leva: todos os desenhos (os do projeto já dentro dele) e todas as marcas.
func para_o_jogo(caminho: String) -> Error:
	return gravar_para_o_jogo(dados, caminho)


static func gravar_para_o_jogo(quais: Dictionary, caminho: String) -> Error:
	return Dados.gravar(caminho, {"formato": "fabrica_desenhos_e_marcas", "desenhos": quais["desenhos"].values(), "marcas": quais["marcas"].values()})
