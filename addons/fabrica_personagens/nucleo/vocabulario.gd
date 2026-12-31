@tool
extends RefCounted
## As palavras que o pedido em frase entende. Tudo é dado: pedidos/palavras.pedidos.json e pedidos/seguranca.pedidos.json (do
## plugin) mais os *.pedidos.json da pasta de pedidos do projeto. Listas se somam, o resto troca; as listas de segurança só
## crescem. Perfis, regiões, itens e etiquetas valem pelo nome que têm nos próprios arquivos: criar um perfil já ensina a
## palavra. Sem rede e sem IA: só procura as palavras no texto, sem ligar para maiúscula, acento, plural nem feminino.

const Configuracao := preload("configuracao.gd")
const Dados := preload("dados.gd")
const Etiquetas := preload("etiquetas.gd")
const Itens := preload("itens.gd")
const PerfilDeSorteio := preload("perfil_de_sorteio.gd")
const Regiao := preload("regiao.gd")

const EXTENSAO := ".pedidos.json"
const COM := "áàâãäéèêëíìîïóòôõöúùûüçñ"
const SEM := "aaaaaeeeeiiiiooooouuuucn"
const MAIUSCULAS := "ÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇÑ"

## Tudo o que os arquivos dizem, já somado.
var dados: Dictionary = {}
## Arquivos que não deu para ler.
var erros: PackedStringArray = []
var perfis: Array[PerfilDeSorteio] = []
var regioes: Array[Regiao] = []
var itens: Itens
var etiquetas: Etiquetas

## primeira raiz -> lista de {"raizes", "tipo", "dado", "texto"}
var _indice: Dictionary = {}
## raiz de uma palavra só -> como ela foi escrita no arquivo, para sugerir.
var _exemplos: Dictionary = {}
var _maior := 1

static var _do_projeto: RefCounted


## O vocabulário do plugin e do projeto, lido uma vez. "de_novo" relê os arquivos.
static func do_projeto(de_novo: bool = false) -> RefCounted:
	if _do_projeto == null or de_novo:
		_do_projeto = new()
	return _do_projeto


func _init(pastas: Array[String] = []) -> void:
	if pastas.is_empty():
		pastas = [Configuracao.PASTA_PEDIDOS_DO_PLUGIN, Configuracao.pasta_pedidos()]
	for pasta: String in pastas:
		if not DirAccess.dir_exists_absolute(pasta):
			continue
		var arquivos := Array(DirAccess.get_files_at(pasta))
		arquivos.sort()
		for arquivo: String in arquivos:
			if arquivo.ends_with(EXTENSAO):
				_ler_arquivo(pasta.path_join(arquivo))
	perfis = Configuracao.carregar_perfis_de_sorteio()
	regioes = Configuracao.carregar_regioes()
	itens = Itens.new()
	etiquetas = Etiquetas.do_projeto()
	_construir()


# --- Normalizar ---

## Minúscula e sem acento.
static func sem_acento(texto: String) -> String:
	var saida := ""
	for letra: String in texto.to_lower():
		var i := COM.find(letra)
		saida += SEM[i] if i >= 0 else letra
	return saida


## A palavra reduzida ao que ela tem de comum com o plural, o feminino e o masculino: "camponesas" e "camponês" dão a
## mesma raiz. Palavra curta (até 4 letras) só perde o plural simples, para "pele" e "pelo" não se misturarem.
static func raiz(palavra: String) -> String:
	var p := sem_acento(palavra)
	if p.length() <= 3:
		return p
	for _vez: int in 4:
		var antes := p
		if p.length() > 4 and (p.ends_with("oes") or p.ends_with("aes")):
			p = p.left(p.length() - 3) + "ao"
		elif p.length() > 4 and p.ends_with("ns"):
			p = p.left(p.length() - 2) + "m"
		elif p.length() > 4 and p.ends_with("ais"):
			p = p.left(p.length() - 3) + "al"
		elif p.length() >= 6 and p.ends_with("es"):
			p = p.left(p.length() - 2)
		elif p.length() >= 4 and p.ends_with("s"):
			p = p.left(p.length() - 1)
		elif p.length() >= 6 and p.ends_with("ao"):
			p = p.left(p.length() - 2)
		elif p.length() >= 5 and (p.ends_with("a") or p.ends_with("o") or p.ends_with("e")):
			p = p.left(p.length() - 1)
		if p == antes:
			break
	return p


## "chapeuzinho" -> "chapeu": a raiz sem o diminutivo -zinho, ou "" se não tem. Só vale depois que a palavra inteira não foi achada
## (assim "mulherzinha", que está na lista de criança, continua sendo criança).
static func raiz_sem_diminutivo(r: String) -> String:
	return r.left(r.length() - 4) if r.length() >= 8 and r.ends_with("zinh") else ""


static func _e_letra(c: String) -> bool:
	return (c >= "a" and c <= "z") or (c >= "A" and c <= "Z") or COM.contains(c) or MAIUSCULAS.contains(c)


static func _e_digito(c: String) -> bool:
	return c >= "0" and c <= "9"


## O texto em pedaços: {"cru", "raiz"} para palavras; mais "num" para números e "hex" para #rrggbb; "sep" para , ; . : ! ? e
## quebra de linha. Tudo o mais (espaço, aspas, hífen) só separa.
static func tokenizar(texto: String) -> Array[Dictionary]:
	var lista: Array[Dictionary] = []
	var i := 0
	var n := texto.length()
	while i < n:
		var c := texto[i]
		if c == "#" and i + 1 < n and "0123456789abcdefABCDEF".contains(texto[i + 1]):
			var j := i + 1
			while j < n and "0123456789abcdefABCDEF".contains(texto[j]):
				j += 1
			lista.append({"cru": texto.substr(i, j - i), "raiz": texto.substr(i, j - i).to_lower(), "hex": true})
			i = j
		elif _e_digito(c):
			var j := i
			while j < n and _e_digito(texto[j]):
				j += 1
			if j + 1 < n and (texto[j] == "," or texto[j] == ".") and _e_digito(texto[j + 1]):
				j += 1
				while j < n and _e_digito(texto[j]):
					j += 1
			var numero := texto.substr(i, j - i)
			lista.append({"cru": numero, "raiz": numero.replace(",", "."), "num": float(numero.replace(",", "."))})
			i = j
		elif _e_letra(c):
			var j := i
			while j < n and _e_letra(texto[j]):
				j += 1
			var palavra := texto.substr(i, j - i)
			var r := raiz(palavra)
			var token := {"cru": palavra, "raiz": r}
			var sem := raiz_sem_diminutivo(r)
			if not sem.is_empty():
				token["alt"] = sem
			lista.append(token)
			i = j
		elif ",;.:!?\n".contains(c):
			lista.append({"cru": c, "raiz": c, "sep": true})
			i += 1
		else:
			i += 1
	return lista


# --- Procurar ---

## Entradas que começam na posição i: {"tamanho", "entradas"}, só as mais compridas; vazio se não há palavra conhecida.
func achar_em(tokens: Array[Dictionary], i: int) -> Dictionary:
	var token := tokens[i]
	if token.has("alt") and not _indice.has(token["raiz"]) and _indice.has(token["alt"]):
		var copia := tokens.duplicate()
		copia[i] = {"cru": token["cru"], "raiz": token["alt"]}
		return achar_em(copia, i)
	if token.has("sep") or token.has("hex") or not _indice.has(token["raiz"]):
		return {}
	var tamanho := 0
	var entradas: Array[Dictionary] = []
	for entrada: Dictionary in _indice[token["raiz"]]:
		var raizes: PackedStringArray = entrada["raizes"]
		if i + raizes.size() > tokens.size() or raizes.size() < tamanho:
			continue
		var serve := true
		for k: int in raizes.size():
			if tokens[i + k].has("sep") or tokens[i + k]["raiz"] != raizes[k]:
				serve = false
				break
		if not serve:
			continue
		if raizes.size() > tamanho:
			tamanho = raizes.size()
			entradas = []
		entradas.append(entrada)
	return {"tamanho": tamanho, "entradas": entradas} if tamanho > 0 else {}


## Os tipos das entradas de um resultado de achar_em.
static func tipos_de(achado: Dictionary) -> PackedStringArray:
	var tipos := PackedStringArray()
	for entrada: Dictionary in achado.get("entradas", []):
		if not tipos.has(entrada["tipo"]):
			tipos.append(entrada["tipo"])
	return tipos


## A primeira entrada do tipo, ou {}.
static func entrada_de(achado: Dictionary, tipo: String) -> Dictionary:
	for entrada: Dictionary in achado.get("entradas", []):
		if entrada["tipo"] == tipo:
			return entrada
	return {}


## A palavra parecida (uma letra a mais, a menos ou trocada) que o vocabulário conhece, ou "". Só para palavras de 5 letras ou mais.
func sugerir(palavra: String) -> String:
	var procurada := raiz(palavra)
	if procurada.length() < 5:
		return ""
	var melhor := ""
	var melhor_distancia := 99
	for chave: String in _exemplos:
		if absi(chave.length() - procurada.length()) > 2 or chave.length() < 4:
			continue
		var d := _distancia(procurada, chave)
		var limite := 2 if procurada.length() >= 7 else 1
		if d <= limite and d < melhor_distancia:
			melhor_distancia = d
			melhor = _exemplos[chave]
	return melhor


static func _distancia(a: String, b: String) -> int:
	var anterior: Array[int] = []
	for j: int in b.length() + 1:
		anterior.append(j)
	for i: int in a.length():
		var atual: Array[int] = [i + 1]
		for j: int in b.length():
			atual.append(mini(mini(atual[j] + 1, anterior[j + 1] + 1), anterior[j] + (0 if a[i] == b[j] else 1)))
		anterior = atual
	return anterior[b.length()]


## O valor de uma quantidade por extenso ("doze", "meia dúzia") ou -1.
func quantidade_de(texto: String) -> int:
	var tokens := tokenizar(texto)
	if tokens.is_empty():
		return -1
	if tokens[0].has("num"):
		return int(tokens[0]["num"])
	var achado := achar_em(tokens, 0)
	var entrada := entrada_de(achado, "quantidade")
	return int(entrada["dado"]) if not entrada.is_empty() else -1


# --- Dados ---

func lista(chave: String) -> Array:
	var valor: Variant = dados.get(chave, [])
	return valor if valor is Array else []


func mapa(chave: String) -> Dictionary:
	var valor: Variant = dados.get(chave, {})
	return valor if valor is Dictionary else {}


## Ids de cabelo, roupa etc. com os nomes que a gente usa para descrevê-los: id -> lista de tags.
func tags_de_pecas(grupo: String) -> Dictionary:
	var d: Variant = mapa(grupo).get("pecas", {})
	var saida: Dictionary = d.duplicate() if d is Dictionary else {}
	return saida


func _ler_arquivo(caminho: String) -> void:
	var lido := Dados.de_texto(FileAccess.get_file_as_string(caminho))
	if lido["dados"] == null:
		erros.append("%s: %s" % [caminho.get_file(), lido["erro"]])
		return
	_somar(dados, lido["dados"])


## Listas somam (sem repetir), mapas entram um no outro e o resto troca.
static func _somar(destino: Dictionary, origem: Dictionary) -> void:
	for chave: Variant in origem:
		var novo: Variant = origem[chave]
		if not destino.has(chave):
			destino[chave] = novo.duplicate(true) if novo is Array or novo is Dictionary else novo
		elif destino[chave] is Array and novo is Array:
			for item: Variant in novo:
				if not destino[chave].has(item):
					destino[chave].append(item)
		elif destino[chave] is Dictionary and novo is Dictionary:
			_somar(destino[chave], novo)
		else:
			destino[chave] = novo


func _palavra(texto: String, tipo: String, dado: Variant) -> void:
	var tokens := tokenizar(texto)
	if tokens.is_empty() or tokens.any(func(t: Dictionary) -> bool: return t.has("sep") or t.has("hex")):
		return
	var raizes := PackedStringArray()
	for token: Dictionary in tokens:
		raizes.append(token["raiz"])
	if not _indice.has(raizes[0]):
		_indice[raizes[0]] = []
	_indice[raizes[0]].append({"raizes": raizes, "tipo": tipo, "dado": dado, "texto": texto})
	_maior = maxi(_maior, raizes.size())
	if raizes.size() == 1 and tipo != "ignorar" and not _exemplos.has(raizes[0]):
		_exemplos[raizes[0]] = texto


func _palavras(textos: Variant, tipo: String, dado: Variant) -> void:
	if textos is Array:
		for texto: Variant in textos:
			_palavra(str(texto), tipo, dado)


func _construir() -> void:
	_indice = {}
	_exemplos = {}
	var quantidades := mapa("quantidades")
	for texto: String in quantidades:
		_palavra(texto, "quantidade", int(quantidades[texto]))
	for sexo: String in mapa("sexos"):
		_palavras(mapa("sexos")[sexo], "sexo", sexo)
	_palavras(lista("pessoas"), "pessoa", true)
	for idade: String in mapa("idades"):
		_palavras(mapa("idades")[idade], "idade", idade)
	_construir_perfis()
	for regiao: Regiao in regioes:
		for texto: String in [regiao.id, regiao.nome]:
			_palavra(texto, "regiao", regiao.id)
	var partes := mapa("partes")
	for parte: String in partes:
		_palavras(partes[parte].get("palavras", []), "parte", parte)
	var niveis := mapa("niveis")
	for nome: String in niveis:
		_palavras(niveis[nome].get("palavras", []), "nivel", niveis[nome])
	var modificadores := mapa("modificadores")
	for texto: String in modificadores:
		_palavra(texto, "modificador", float(modificadores[texto]))
	var gerais := mapa("gerais")
	for nome: String in gerais:
		_palavras(gerais[nome].get("palavras", []), "geral", gerais[nome])
	var alturas := mapa("alturas")
	for nome: String in alturas:
		_palavras(alturas[nome].get("palavras", []), "altura", float(alturas[nome].get("valor", 0.0)))
	var beleza := mapa("beleza")
	for nome: String in beleza:
		_palavras(beleza[nome].get("palavras", []), "beleza", beleza[nome])
	var cores := mapa("cores")
	for nome: String in cores:
		_palavras(cores[nome].get("palavras", []), "cor", cores[nome])
	var alvos := mapa("alvos_de_cor")
	for alvo: String in alvos:
		_palavras(alvos[alvo], "alvo_cor", alvo)
	var tons := mapa("tons")
	for texto: String in tons:
		_palavra(texto, "tom", int(tons[texto]))
	var cabelos := mapa("cabelos")
	var estilos: Variant = cabelos.get("estilos", {})
	for tag: String in estilos if estilos is Dictionary else {}:
		_palavras(estilos[tag], "estilo_cabelo", tag)
	_palavras(cabelos.get("careca", []), "careca", true)
	var roupas := mapa("roupas")
	var tipos: Variant = roupas.get("tipos", {})
	for nome: String in tipos if tipos is Dictionary else {}:
		_palavras(tipos[nome].get("palavras", []), "roupa_tipo", tipos[nome])
	var inexistentes: Variant = roupas.get("nao_existem", {})
	for nome: String in inexistentes if inexistentes is Dictionary else {}:
		_palavras(inexistentes[nome].get("palavras", []), "roupa_nao_existe", {"nome": nome, "mais_proxima": inexistentes[nome].get("mais_proxima", "")})
	var do_rosto := mapa("desenhos_do_rosto")
	for id: String in do_rosto:
		_palavras(do_rosto[id], "desenho", id)
	_construir_itens()
	_construir_etiquetas()
	var viram := mapa("estilos_viram_etiqueta")
	for id: String in viram:
		_palavras(viram[id], "estilo", id)
	var trajes := mapa("trajes_extras")
	for id: String in trajes:
		_palavras(trajes[id].get("palavras", []), "traje", id)
	_palavras(lista("nome_marca"), "nome_marca", true)
	_palavras(lista("negacao"), "negacao", true)
	_palavras(lista("ignorar"), "ignorar", true)
	_palavras(lista("criancas"), "crianca", true)
	_palavras(lista("improprios"), "improprio", true)


func _construir_perfis() -> void:
	var extras := mapa("perfis_extra")
	for perfil: PerfilDeSorteio in perfis:
		var dado := {"id": perfil.id, "classe": perfil.classe}
		_palavra(perfil.nome.replace(":", " "), "perfil", dado)
		_palavra(perfil.id.replace("_", " "), "perfil", {"id": perfil.id, "classe": ""} if not perfil.classe.is_empty() else dado)
		if not perfil.classe.is_empty() and perfis.filter(func(p: PerfilDeSorteio) -> bool: return p.classe == perfil.classe).size() == 1:
			_palavra(perfil.classe, "perfil", dado)
		var chave := perfil.id if perfil.classe.is_empty() else "%s/%s" % [perfil.id, perfil.classe]
		_palavras(extras.get(chave, []), "perfil", dado)


func _construir_itens() -> void:
	var campos := mapa("itens_campos")
	var extras := mapa("itens_extra")
	for id: String in itens.itens:
		var campo := str(dados.get("item_campo_padrao", ""))
		for candidato: String in campos:
			if campos[candidato] is Array and campos[candidato].has(id):
				campo = candidato
		var dado := {"id": id, "campo": campo}
		var item: Dictionary = itens.itens[id]
		_palavra(id.replace("_", " "), "item", dado)
		_palavra(str(item.get("nome", id)), "item", dado)
		_palavras(item.get("nomes", []), "item", dado)
		_palavras(extras.get(id, []), "item", dado)


func _construir_etiquetas() -> void:
	var extras := mapa("etiquetas_extra")
	for id: String in etiquetas.etiquetas:
		var e: Dictionary = etiquetas.etiquetas[id]
		for texto: String in [id, Etiquetas.nome_de(e, "m"), Etiquetas.nome_de(e, "f")] + Array(e.get("nomes", [])):
			_palavra(texto, "etiqueta", id)
		_palavras(extras.get(id, []), "etiqueta", id)
