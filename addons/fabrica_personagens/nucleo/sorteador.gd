@tool
extends RefCounted
## Sorteia peças e cores pela semente: mesma semente + mesmas travas (com o que está travado) +
## mesmo catálogo = mesma receita. O que não está travado não influi no resultado.
##
## Cada encaixe e cada cor tira sempre um número do gerador, travado ou não. Assim, travar o cabelo
## de um NPC e sortear a mesma semente de novo não muda o resto.

const PerfilDeBase := preload("perfil_de_base.gd")
const CatalogoPecas := preload("catalogo_pecas.gd")
const ReceitaNpc := preload("receita_npc.gd")

## O JSON não guarda inteiros maiores que 2^53; 32 bits sobram.
const SEMENTE_MAXIMA := 4294967295


## Devolve uma receita nova; a recebida não muda.
static func sortear(receita: ReceitaNpc, semente: int, catalogo: CatalogoPecas) -> ReceitaNpc:
	var perfil := catalogo.perfil
	var nova: ReceitaNpc = ReceitaNpc.de_dicionario(receita.para_dicionario())
	nova.avisos = receita.avisos.duplicate()
	nova.semente = clampi(semente, 0, SEMENTE_MAXIMA)
	var rng := RandomNumberGenerator.new()
	rng.seed = nova.semente
	_sortear_pecas(nova, rng, catalogo)
	_sortear_cores(nova, rng, perfil)
	return nova


static func _sortear_pecas(r: ReceitaNpc, rng: RandomNumberGenerator, catalogo: CatalogoPecas) -> void:
	var perfil := catalogo.perfil
	var traje := _escolher_traje(r, [rng.randf(), rng.randf()], catalogo)
	for encaixe: String in perfil.encaixes:
		if not r.travado(encaixe):
			r.pecas.erase(encaixe)
	for encaixe: String in perfil.encaixes:
		var numero := rng.randi()
		if r.travado(encaixe) or not (traje.has(encaixe) or perfil.sempre.has(encaixe)):
			continue
		if _briga(perfil, encaixe, r.pecas.keys()):
			continue
		var ids := _ids(catalogo, encaixe)
		if not ids.is_empty():
			r.pecas[encaixe] = ids[numero % ids.size()]


## Encaixes do traje sorteado. O primeiro número escolhe entre todos; só se o escolhido brigar com uma
## trava é que o segundo escolhe entre os que sobram. Assim travar o que saiu não muda o traje.
static func _escolher_traje(r: ReceitaNpc, fracoes: Array[float], catalogo: CatalogoPecas) -> Array:
	var perfil := catalogo.perfil
	var primeiro := _pelo_peso(perfil.trajes, fracoes[0])
	if _serve(r, primeiro, catalogo):
		return primeiro.get("encaixes", [])
	var possiveis: Array[Dictionary] = []
	for traje: Dictionary in perfil.trajes:
		if _serve(r, traje, catalogo):
			possiveis.append(traje)
	return _pelo_peso(possiveis, fracoes[1]).get("encaixes", [])


static func _pelo_peso(trajes: Array[Dictionary], fracao: float) -> Dictionary:
	var total := 0.0
	for traje: Dictionary in trajes:
		total += float(traje.get("peso", 1.0))
	var ponto := fracao * total
	for traje: Dictionary in trajes:
		ponto -= float(traje.get("peso", 1.0))
		if ponto < 0.0:
			return traje
	return {} if trajes.is_empty() else trajes.back()


## Tem o que vestir e não briga com nenhuma peça travada.
static func _serve(r: ReceitaNpc, traje: Dictionary, catalogo: CatalogoPecas) -> bool:
	var travadas: Array = []
	for encaixe: String in catalogo.perfil.encaixes:
		if r.travado(encaixe) and r.pecas.has(encaixe):
			travadas.append(encaixe)
	var tem := false
	for encaixe: String in traje.get("encaixes", []):
		if _briga(catalogo.perfil, encaixe, travadas):
			return false
		if r.travado(encaixe):
			tem = tem or r.pecas.has(encaixe)
		else:
			tem = tem or not _ids(catalogo, encaixe).is_empty()
	return tem


static func _sortear_cores(r: ReceitaNpc, rng: RandomNumberGenerator, perfil: PerfilDeBase) -> void:
	for alvo: String in perfil.alvos_de_cor:
		var numero := rng.randi()
		if r.travado(ReceitaNpc.trava_de_cor(alvo)):
			continue
		var paleta: PackedColorArray = perfil.paletas.get(alvo, PackedColorArray())
		if paleta.is_empty():
			r.cores.erase(alvo)
		else:
			r.cores[alvo] = paleta[numero % paleta.size()]
	# Guarda de bom gosto: sobrancelha acompanha o cabelo.
	if perfil.alvos_de_cor.has("sobrancelha") and not r.travado(ReceitaNpc.trava_de_cor("sobrancelha")):
		if r.cores.has("cabelo"):
			r.cores["sobrancelha"] = r.cores["cabelo"]
		else:
			r.cores.erase("sobrancelha")


static func _briga(perfil: PerfilDeBase, encaixe: String, outros: Array) -> bool:
	for outro: String in outros:
		if outro != encaixe and perfil.conflitam(encaixe, outro):
			return true
	return false


## Ids que o sorteio pode usar, em ordem fixa para a semente não depender da ordem do catálogo.
static func _ids(catalogo: CatalogoPecas, encaixe: String) -> PackedStringArray:
	var ids := PackedStringArray()
	for peca: CatalogoPecas.Peca in catalogo.do_encaixe(encaixe):
		if not catalogo.perfil.fora_do_sorteio.has(peca.id):
			ids.append(peca.id)
	ids.sort()
	return ids
