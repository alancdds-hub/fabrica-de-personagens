@tool
extends RefCounted
## Código DNA: a receita num texto curto, para copiar e colar. Recria o mesmo NPC.
##
## Vai tudo menos as travas, que são do momento da edição e não do personagem, e o id: quem cola um
## código faz outro NPC igual, que ganha o próprio id ao ser salvo. Não depende do
## catálogo: as peças vão pelo id, então peça nova não muda o que um código antigo recria.
##
## Formato: "DNA1-" + base64 (com - e _) de: versão, base, semente, perfil, classe, nome, peças,
## cores, o resto em JSON (quase sempre vazio) e 2 bytes de conferência. Peça com id no padrão
## "cabelo_f05" ocupa 2 bytes; cor ocupa 3.

const PerfilDeBase := preload("perfil_de_base.gd")
const ReceitaNpc := preload("receita_npc.gd")

const PREFIXO := "DNA1-"
const VERSAO := 1
## A posição é gravada no código: só se acrescenta no fim.
const ENCAIXES: Array[String] = ["cabelo", "conjunto", "vestido", "cima", "baixo", "calcado", "cabeca",
	"ombros"]
const ALVOS: Array[String] = ["pele", "cabelo", "olhos", "sobrancelha", "roupa"]
const SEMENTE_MAXIMA := 4294967295


static func codificar(receita: ReceitaNpc, bases: Array[PerfilDeBase]) -> String:
	var d := receita.para_dicionario()
	d.erase("id")
	var padrao := _padrao(receita.base, bases)
	var bytes := PackedByteArray([VERSAO])
	var resto := {}

	for campo: String in ["base", "perfil", "classe"]:
		_por_texto(bytes, d[campo], campo, resto)
	var semente: int = d["semente"]
	if semente < 0 or semente > SEMENTE_MAXIMA:
		resto["semente"] = semente
		semente = 0
	bytes.resize(bytes.size() + 4)
	bytes.encode_u32(bytes.size() - 4, semente)
	_por_texto(bytes, d["ficha"]["nome"], "nome", resto)

	var curtas := PackedByteArray()
	var longas := {}
	for encaixe: String in d["pecas"]:
		var numero := _numero_da_peca(encaixe, d["pecas"][encaixe], str(d["sexo"]))
		if ENCAIXES.has(encaixe) and numero >= 0:
			curtas.append_array([ENCAIXES.find(encaixe), numero])
		else:
			longas[encaixe] = d["pecas"][encaixe]
	bytes.append(curtas.size() / 2)
	bytes.append_array(curtas)
	if not longas.is_empty():
		resto["pecas"] = longas

	var mascara := 0
	var tons := PackedByteArray()
	var outras := {}
	for i: int in ALVOS.size():
		var texto: String = d["cores"].get(ALVOS[i], "")
		if texto.length() == 7:  # "#rrggbb"
			mascara |= 1 << i
			tons.append_array(texto.substr(1).hex_decode())
	for alvo: String in d["cores"]:
		if not ALVOS.has(alvo) or d["cores"][alvo].length() != 7:
			outras[alvo] = d["cores"][alvo]
	bytes.append(mascara)
	bytes.append_array(tons)
	if not outras.is_empty():
		resto["cores"] = outras

	var ficha: Dictionary = d["ficha"].duplicate()
	ficha.erase("nome")
	var ficha_padrao: Dictionary = padrao["ficha"].duplicate()
	ficha_padrao.erase("nome")
	if ficha != ficha_padrao:
		resto.get_or_add("ficha", {}).merge(ficha)
	for campo: String in d:
		if campo in ["base", "perfil", "classe", "semente", "ficha", "pecas", "cores", "travas"]:
			continue
		if not padrao.has(campo) or d[campo] != padrao[campo]:
			resto[campo] = d[campo]
	if not resto.is_empty():
		bytes.append_array(JSON.stringify(resto, "", true, true).to_utf8_buffer())

	bytes.append_array(_conferencia(bytes))
	return PREFIXO + Marshalls.raw_to_base64(bytes).replace("+", "-").replace("/", "_").replace("=", "")


## Devolve {"receita": ReceitaNpc ou null, "erro": texto}. Aceita o código com espaços e quebras de
## linha no meio, como às vezes sai ao copiar de uma conversa.
static func decodificar(codigo: String, bases: Array[PerfilDeBase]) -> Dictionary:
	var texto := ""
	for pedaco: String in codigo.replace("\n", " ").replace("\t", " ").replace("\r", " ").split(" ", false):
		texto += pedaco
	if not texto.begins_with(PREFIXO):
		return _falha("Não é um código DNA (começa com %s)" % PREFIXO)
	texto = texto.substr(PREFIXO.length()).replace("-", "+").replace("_", "/")
	var formato := RegEx.create_from_string("^[A-Za-z0-9+/]+$")
	if formato.search(texto) == null or texto.length() % 4 == 1:
		return _falha("Código DNA incompleto ou com letra estranha")
	while texto.length() % 4 != 0:
		texto += "="
	var bytes := Marshalls.base64_to_raw(texto)
	if bytes.size() < 3 or _conferencia(bytes.slice(0, -2)) != bytes.slice(-2):
		return _falha("Código DNA incompleto ou alterado")
	bytes = bytes.slice(0, -2)
	if bytes[0] != VERSAO:
		return _falha("Código DNA de uma versão mais nova do plugin")

	var leitor := Leitor.new(bytes)
	leitor.pos = 1
	var base := leitor.texto()
	var perfil := leitor.texto()
	var classe := leitor.texto()
	var semente := leitor.inteiro_de_32()
	var nome := leitor.texto()
	var curtas: Array[PackedByteArray] = []
	for i: int in leitor.byte():
		curtas.append(leitor.pedaco(2))
	var mascara := leitor.byte()
	var cores := {}
	for i: int in ALVOS.size():
		if mascara & (1 << i):
			cores[ALVOS[i]] = "#" + leitor.pedaco(3).hex_encode()
	var resto := {}
	if leitor.pos < bytes.size():
		var lido: Variant = JSON.parse_string(bytes.slice(leitor.pos).get_string_from_utf8())
		if lido is Dictionary:
			resto = lido
		else:
			leitor.quebrado = true
	if leitor.quebrado:
		return _falha("Código DNA estragado")

	var d := _padrao(resto.get("base", base), bases)
	d.merge({"base": base, "perfil": perfil, "classe": classe, "semente": semente}, true)
	d["ficha"]["nome"] = nome
	var pecas := {}
	for par: PackedByteArray in curtas:
		if par.size() == 2 and par[0] < ENCAIXES.size():
			pecas[ENCAIXES[par[0]]] = "%s_%s%02d" % [ENCAIXES[par[0]], str(resto.get("sexo", d["sexo"])), par[1]]
	d["pecas"] = pecas
	d["cores"] = cores
	for campo: String in resto:
		if campo in ["pecas", "cores", "ficha"] and resto[campo] is Dictionary:
			d[campo].merge(resto[campo], true)
		else:
			d[campo] = resto[campo]
	d.erase("id")
	var receita: ReceitaNpc = ReceitaNpc.de_dicionario(d)
	return {"receita": receita, "erro": ""}


class Leitor:
	extends RefCounted
	var bytes: PackedByteArray
	var pos := 0
	## Passou do fim.
	var quebrado := false

	func _init(bytes_: PackedByteArray) -> void:
		bytes = bytes_

	func pedaco(n: int) -> PackedByteArray:
		if pos + n > bytes.size():
			quebrado = true
			pos = bytes.size()
			var zeros := PackedByteArray()
			zeros.resize(n)
			return zeros
		pos += n
		return bytes.slice(pos - n, pos)

	func byte() -> int:
		return pedaco(1)[0]

	func inteiro_de_32() -> int:
		return pedaco(4).decode_u32(0)

	func texto() -> String:
		return pedaco(byte()).get_string_from_utf8()


static func _falha(erro: String) -> Dictionary:
	return {"receita": null, "erro": erro}


## A receita vazia da base: o que o código não precisa levar.
static func _padrao(base: String, bases: Array[PerfilDeBase]) -> Dictionary:
	var r := ReceitaNpc.new()
	for perfil: PerfilDeBase in bases:
		if perfil.id == base:
			r.usar_base(perfil)
	return r.para_dicionario()


## Um byte com o tamanho e o texto. Texto grande demais vai inteiro no resto.
static func _por_texto(bytes: PackedByteArray, texto: String, campo: String, resto: Dictionary) -> void:
	var dados := texto.to_utf8_buffer()
	if dados.size() > 255:
		if campo == "nome":
			resto["ficha"] = {"nome": texto}
		else:
			resto[campo] = texto
		dados = PackedByteArray()
	bytes.append(dados.size())
	bytes.append_array(dados)


## N se o id é exatamente "<encaixe>_<sexo>NN", senão -1.
static func _numero_da_peca(encaixe: String, id: String, sexo: String) -> int:
	var comeco := "%s_%s" % [encaixe, sexo]
	var numero := id.trim_prefix(comeco).to_int()
	return numero if numero >= 0 and numero <= 255 and id == "%s%02d" % [comeco, numero] else -1


static func _conferencia(bytes: PackedByteArray) -> PackedByteArray:
	var soma := HashingContext.new()
	soma.start(HashingContext.HASH_MD5)
	soma.update(bytes)
	return soma.finish().slice(0, 2)
