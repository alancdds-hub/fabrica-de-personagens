@tool
extends RefCounted
## O catálogo de cada época: que peças existiam em cada versão dele. É o que faz uma semente antiga dar
## o mesmo NPC depois que o catálogo cresce, e o que escolhe a substituta de uma peça que saiu.
##
## Fica em catalogos/versoes.json, no git: só ids e medidas, nenhuma arte. A receita guarda em "catalogo"
## a versão em que foi sorteada; sem o campo, é a 1. O número é um só para todas as bases, e só se
## acrescenta: versão gravada nunca muda.

const Dados := preload("dados.gd")

const ARQUIVO := "res://addons/fabrica_personagens/catalogos/versoes.json"
const FORMATO := "fabrica_catalogo"

static var _do_plugin: RefCounted

var caminho: String
## Problema da última leitura ou gravação. Vazio = tudo certo.
var erro := ""

## base -> id -> {"encaixe", medidas...}
var _pecas: Dictionary = {}
## [{"numero", "data", "novas": {base: [ids]}, "removidas": {base: {id: substituta}}}]
var _versoes: Array = []
## O que cada versão tem, já somado: "base/versão" -> {id: true}
var _somadas: Dictionary[String, Dictionary] = {}


func _init(caminho_: String = ARQUIVO) -> void:
	caminho = caminho_
	recarregar()


## O registro do plugin, lido uma vez só.
static func do_plugin() -> RefCounted:
	if _do_plugin == null:
		_do_plugin = new()
	return _do_plugin


func recarregar() -> void:
	erro = ""
	_pecas = {}
	_versoes = []
	_somadas.clear()
	if not FileAccess.file_exists(caminho):
		return
	var lido := Dados.de_texto(FileAccess.get_file_as_string(caminho))
	var d: Variant = Dados.arrumar(lido["dados"])
	if not (d is Dictionary and d.get("formato") == FORMATO and d.get("pecas") is Dictionary
			and d.get("versoes") is Array):
		erro = "Não consegui ler %s; não vou gravar por cima" % caminho
		return
	_pecas = d["pecas"]
	_versoes = d["versoes"]


## A versão de hoje. Sem registro nenhum, 1.
func atual() -> int:
	return maxi(_versoes.size(), 1)


## Sem registro da base, quem sorteia usa o que está instalado.
func conhece_base(base: String) -> bool:
	return _pecas.has(base)


func conhece_peca(base: String, id: String) -> bool:
	return _pecas.get(base, {}).has(id)


## A peça é infantil no registro? Vale mesmo que ela não esteja instalada.
func e_infantil(base: String, id: String) -> bool:
	return conhece_peca(base, id) and _pecas[base][id].get("infantil", false) == true


## Os ids do encaixe naquela versão, em ordem. Versão 0, ou mais nova que este registro, vale a de hoje.
func ids(base: String, encaixe: String, versao: int) -> PackedStringArray:
	var saida := PackedStringArray()
	for id: String in _da_versao(base, versao):
		if _pecas[base][id]["encaixe"] == encaixe:
			saida.append(id)
	saida.sort()
	return saida


## O id que entra no lugar de uma peça que saiu, ou "" se não houver. A escolha é gravada quando a peça
## sai, para não mudar depois; se a substituta também saiu, vale a substituta dela.
func substituta(base: String, id: String, instaladas: Array[String], fora: PackedStringArray = []) -> String:
	var vistos := {}
	var procurada := id
	while conhece_peca(base, procurada) and not vistos.has(procurada):
		vistos[procurada] = true
		var gravada := ""
		for v: Dictionary in _versoes:
			gravada = v.get("removidas", {}).get(base, {}).get(procurada, gravada)
		if gravada.is_empty():
			break
		if instaladas.has(gravada):
			return gravada
		procurada = gravada
	return _mais_parecida(base, id, instaladas, fora)


## A peça de outra base (ou da mesma) que mais se parece com "id" no mesmo encaixe, entre as candidatas, ou ""
## se não houver. Usada pelas famílias: o filho de outro sexo recebe, no lugar do penteado do pai ou da mãe,
## o que mais se parece com ele na base dele. Compara o tamanho da malha, o balanço (molas) e os materiais;
## o salto, a pele coberta e os perfis não contam, porque mudam de base para base. Peça fora do sorteio só
## entra se a de origem também era fora (um camponês não ganha o penteado de festa por parecença).
func parecida_em_outra_base(base_de: String, id: String, base_para: String, candidatas: Array[String],
		fora_de: PackedStringArray = [], fora_para: PackedStringArray = []) -> String:
	if not conhece_peca(base_de, id):
		return ""
	var original: Dictionary = _pecas[base_de][id]
	var opcoes := candidatas.filter(func(outra: String) -> bool:
		return (conhece_peca(base_para, outra) and _pecas[base_para][outra]["encaixe"] == original["encaixe"]
			and (outra != id or base_de != base_para)))
	if not fora_de.has(id):
		var comuns := opcoes.filter(func(outra: String) -> bool: return not fora_para.has(outra))
		opcoes = comuns if not comuns.is_empty() else opcoes
	opcoes.sort()
	var melhor := ""
	var menor := INF
	for outra: String in opcoes:
		var outra_peca: Dictionary = _pecas[base_para][outra]
		var d := absf(float(original.get("molas", 0)) - float(outra_peca.get("molas", 0))) / 30.0
		d += absf(log(maxf(float(original.get("vertices", 0)), 1.0) / maxf(float(outra_peca.get("vertices", 0)), 1.0)))
		d += 1.0 - _em_comum(original.get("materiais", []), outra_peca.get("materiais", []))
		if d < menor:
			menor = d
			melhor = outra
	return melhor


## Acrescenta uma versão se alguma peça entrou ou saiu das bases dadas. Cada item: {"base", "pecas": {id:
## {"encaixe", medidas}}, "fora": ids fora do sorteio}. Devolve o que mudou, ou "" se nada.
func registrar(instaladas: Array[Dictionary]) -> String:
	if not erro.is_empty():
		return ""
	var novas := {}
	var removidas := {}
	var resumo := PackedStringArray()
	for item: Dictionary in instaladas:
		var base: String = item["base"]
		var pecas: Dictionary = item["pecas"]
		var antes := _da_versao(base, 0)
		var entraram: Array = pecas.keys().filter(func(id: String) -> bool: return not antes.has(id))
		var sairam: Array = antes.keys().filter(func(id: String) -> bool: return not pecas.has(id))
		entraram.sort()
		sairam.sort()
		if not entraram.is_empty():
			novas[base] = entraram
			resumo.append("%s: entraram %s" % [base, ", ".join(PackedStringArray(entraram))])
		_pecas.get_or_add(base, {}).merge(pecas, true)
		if not sairam.is_empty():
			var ids_de_agora: Array[String] = []
			ids_de_agora.assign(pecas.keys())
			removidas[base] = {}
			for id: String in sairam:
				removidas[base][id] = _mais_parecida(base, id, ids_de_agora, item.get("fora", PackedStringArray()))
				resumo.append("%s: saiu %s, no lugar entra %s" % [base, id,
					removidas[base][id] if not removidas[base][id].is_empty() else "nada"])
	if resumo.is_empty():
		return ""
	_versoes.append({"numero": _versoes.size() + 1, "data": Time.get_date_string_from_system(),
		"novas": novas, "removidas": removidas})
	_somadas.clear()
	var err := Dados.gravar(caminho, {"formato": FORMATO, "formato_versao": 1, "versoes": _versoes, "pecas": _pecas})
	if err != OK:
		recarregar()
		erro = "Não consegui gravar %s: %s" % [caminho, error_string(err)]
		return ""
	return "Catálogo versão %d. %s" % [atual(), "; ".join(resumo)]


func _da_versao(base: String, versao: int) -> Dictionary:
	var ate := _versoes.size() if versao <= 0 else mini(versao, _versoes.size())
	var chave := "%s/%d" % [base, ate]
	if not _somadas.has(chave):
		var tem := {}
		for i: int in ate:
			for id: String in _versoes[i].get("removidas", {}).get(base, {}):
				tem.erase(id)
			for id: String in _versoes[i].get("novas", {}).get(base, []):
				tem[id] = true
		_somadas[chave] = tem
	return _somadas[chave]


## A mais parecida do mesmo encaixe (a base já garante o sexo). Peça fora do sorteio só substitui outra
## que também estava fora: um camponês não acorda de saia de festa.
func _mais_parecida(base: String, id: String, instaladas: Array[String], fora: PackedStringArray) -> String:
	if not conhece_peca(base, id):
		return ""
	var original: Dictionary = _pecas[base][id]
	var candidatas := instaladas.filter(func(outra: String) -> bool:
		return (outra != id and conhece_peca(base, outra) and _pecas[base][outra]["encaixe"] == original["encaixe"]
			# Peça de adulto nunca substitui a infantil, nem o contrário.
			and _pecas[base][outra].get("infantil", false) == original.get("infantil", false)))
	if not fora.has(id):
		var comuns := candidatas.filter(func(outra: String) -> bool: return not fora.has(outra))
		candidatas = comuns if not comuns.is_empty() else candidatas
	candidatas.sort()
	var melhor := ""
	var menor := INF
	for outra: String in candidatas:
		var d := _distancia(original, _pecas[base][outra])
		if d < menor:
			menor = d
			melhor = outra
	return melhor


## Quanto menor, mais parecida: salto, balanço (molas), pele coberta, tamanho da malha, materiais e em
## que perfis de sorteio aparecem.
static func _distancia(a: Dictionary, b: Dictionary) -> float:
	var d := absf(float(a.get("salto_mm", 0)) - float(b.get("salto_mm", 0))) / 30.0
	d += absf(float(a.get("molas", 0)) - float(b.get("molas", 0))) / 30.0
	d += absf(float(a.get("pele", 0)) - float(b.get("pele", 0))) / 25.0
	d += absf(log(maxf(float(a.get("vertices", 0)), 1.0) / maxf(float(b.get("vertices", 0)), 1.0)))
	for lista: String in ["materiais", "perfis"]:
		d += 1.0 - _em_comum(a.get(lista, []), b.get(lista, []))
	return d


static func _em_comum(a: Array, b: Array) -> float:
	if a.is_empty() and b.is_empty():
		return 1.0
	var juntos := {}
	for item: Variant in a + b:
		juntos[item] = true
	var iguais := a.filter(func(item: Variant) -> bool: return b.has(item)).size()
	return float(iguais) / juntos.size()
