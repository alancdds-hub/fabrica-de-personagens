@tool
extends RefCounted
## Quando dois NPCs são parecidos? Cada NPC vira "traços" (só texto e números, que cabem no arquivo da cidade) em seis
## grupos, e dois NPCs da mesma base se parecem quando **5 ou mais dos 6 grupos são iguais**:
##
##   cabelo        a mesma peça de cabelo
##   cor do cabelo cores a menos de 0,16 de distância (RGB de 0 a 1)
##   pele          cores a menos de 0,09: nenhum par vizinho da paleta se confunde, o mesmo tom sim
##   roupa         as mesmas peças de roupa (conjunto, vestido, cima e baixo) e a cor da roupa a menos de 0,18
##   corpo         nenhuma forma de corpo (ou peso) difere mais que 0,30, a altura difere menos que 0,04 e a idade é a mesma
##   rosto         a mesma feição e o mesmo tipo de olho, e nenhuma forma de rosto difere mais que 0,30
##
## Na base própria, que tem umas vinte e cinco formas, corpo e rosto quase nunca saem iguais por essa conta, e ainda há uma roupa e
## poucos cabelos. Nela valem também os quatro primeiros grupos, que são o que se vê de longe: os quatro iguais já é parecido.
##
## NPCs de bases diferentes (homem e mulher) nunca são parecidos. O limite (5) é um número que quem chama pode mudar.

const ReceitaNpc := preload("receita_npc.gd")

const GRUPOS: Array[String] = ["cabelo", "cor do cabelo", "pele", "roupa", "corpo", "rosto"]
const LIMITE_PADRAO := 5
const A_VISTA := 4
const BASE_PROPRIA := "propria_"
const DISTANCIA_COR_CABELO := 0.16
const DISTANCIA_COR_PELE := 0.09
const DISTANCIA_COR_ROUPA := 0.18
const DIFERENCA_DE_FORMA := 0.30
const DIFERENCA_DE_ALTURA := 0.04
const PECAS_DA_ROUPA: Array[String] = ["conjunto", "vestido", "cima", "baixo"]


## Os traços do NPC, como estão no arquivo da cidade.
static func tracos(r: ReceitaNpc) -> Dictionary:
	var roupa := PackedStringArray()
	for encaixe: String in PECAS_DA_ROUPA:
		if r.pecas.has(encaixe):
			roupa.append("%s=%s" % [encaixe, r.pecas[encaixe]])
	var corpo := {}
	var rosto := {}
	for id: String in r.formas:
		if absf(r.formas[id]) < 0.005:
			continue
		if id.begins_with("rosto_"):
			rosto[id] = snappedf(r.formas[id], 0.01)
		else:
			corpo[id] = snappedf(r.formas[id], 0.01)
	return {
		"nome": str(r.ficha.get("nome", "")), "sexo": r.sexo, "base": r.base, "perfil": r.perfil,
		"cabelo": str(r.pecas.get("cabelo", "")), "cor_cabelo": _hex(r, "cabelo"), "pele": _hex(r, "pele"),
		"roupa": ",".join(roupa), "cor_roupa": _hex(r, "roupa"),
		"corpo": corpo, "altura": snappedf(r.altura, 0.01), "idade": r.idade, "rosto": rosto,
		"feicao": "%s %s" % [r.pecas["rosto"], r.pecas["olhos"]] if r.pecas.has("rosto") and r.pecas.has("olhos") else "",
	}


static func _hex(r: ReceitaNpc, alvo: String) -> String:
	return "#" + r.cores[alvo].to_html(false) if r.cores.has(alvo) else ""


## {"iguais": quantos grupos, "quais": os nomes deles}. Bases diferentes: nada igual.
static func comparar(a: Dictionary, b: Dictionary) -> Dictionary:
	var quais := PackedStringArray()
	if str(a.get("base", "")) != str(b.get("base", "")):
		return {"iguais": 0, "quais": quais}
	if str(a.get("cabelo", "")) == str(b.get("cabelo", "")):
		quais.append(GRUPOS[0])
	if _cor_igual(str(a.get("cor_cabelo", "")), str(b.get("cor_cabelo", "")), DISTANCIA_COR_CABELO):
		quais.append(GRUPOS[1])
	if _cor_igual(str(a.get("pele", "")), str(b.get("pele", "")), DISTANCIA_COR_PELE):
		quais.append(GRUPOS[2])
	if str(a.get("roupa", "")) == str(b.get("roupa", "")) and _cor_igual(str(a.get("cor_roupa", "")), str(b.get("cor_roupa", "")), DISTANCIA_COR_ROUPA):
		quais.append(GRUPOS[3])
	var a_vista := quais.size() == A_VISTA and str(a.get("base", "")).begins_with(BASE_PROPRIA)
	if str(a.get("idade", "")) == str(b.get("idade", "")) and absf(float(a.get("altura", 1.0)) - float(b.get("altura", 1.0))) < DIFERENCA_DE_ALTURA \
			and _formas_iguais(a.get("corpo", {}), b.get("corpo", {})):
		quais.append(GRUPOS[4])
	if _mesma_feicao(str(a.get("feicao", "")), str(b.get("feicao", ""))) and _formas_iguais(a.get("rosto", {}), b.get("rosto", {})):
		quais.append(GRUPOS[5])
	return {"iguais": maxi(quais.size(), LIMITE_PADRAO) if a_vista else quais.size(), "quais": quais}


## O mais parecido da lista: {"iguais", "quais", "com": o nome dele}. Lista vazia: nada igual.
static func pior(candidato: Dictionary, outros: Array) -> Dictionary:
	var melhor := {"iguais": 0, "quais": PackedStringArray(), "com": ""}
	for outro: Variant in outros:
		if not outro is Dictionary:
			continue
		var c := comparar(candidato, outro)
		if c["iguais"] > melhor["iguais"]:
			melhor = {"iguais": c["iguais"], "quais": c["quais"], "com": str(outro.get("nome", ""))}
	return melhor


## Os pares da lista que se parecem (de duas a duas), com o limite dado. Serve para conferir uma cidade inteira.
static func pares_parecidos(lista: Array, limite: int = LIMITE_PADRAO) -> Array[Dictionary]:
	var pares: Array[Dictionary] = []
	for i: int in lista.size():
		for j: int in range(i + 1, lista.size()):
			var c := comparar(lista[i], lista[j])
			if c["iguais"] >= limite:
				pares.append({"a": str(lista[i].get("nome", i)), "b": str(lista[j].get("nome", j)), "iguais": c["iguais"], "quais": c["quais"]})
	return pares


static func _cor_igual(a: String, b: String, distancia: float) -> bool:
	if a.is_empty() or b.is_empty():
		return a == b
	if not Color.html_is_valid(a) or not Color.html_is_valid(b):
		return a == b
	var ca := Color.html(a)
	var cb := Color.html(b)
	return Vector3(ca.r - cb.r, ca.g - cb.g, ca.b - cb.b).length() < distancia


## NPC de antes dos tipos de olho não diz a feição: aí só as formas contam.
static func _mesma_feicao(a: String, b: String) -> bool:
	return a.is_empty() or b.is_empty() or a == b


static func _formas_iguais(a: Variant, b: Variant) -> bool:
	if not (a is Dictionary and b is Dictionary):
		return true
	var ids := {}
	for id: Variant in a:
		ids[id] = true
	for id: Variant in b:
		ids[id] = true
	for id: Variant in ids:
		if absf(float(a.get(id, 0.0)) - float(b.get(id, 0.0))) >= DIFERENCA_DE_FORMA:
			return false
	return true
