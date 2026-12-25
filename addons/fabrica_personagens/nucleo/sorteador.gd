@tool
extends RefCounted
## Sorteia peças, cores e ficha pela semente: mesma semente + mesmo perfil de sorteio + mesma região +
## mesmas travas (com o que está travado) + mesma versão do catálogo = mesma receita. O que não está
## travado não influi no resultado.
## A versão é a que a receita guarda em "catalogo": peça que entrou depois dela não sai no sorteio, e
## peça que já foi removida continua saindo (o montador põe a substituta).
## Sem perfil de sorteio ("Livre"), vale o sorteio da base.
##
## Cada encaixe e cada cor tira sempre um número do gerador, travado ou não. Assim, travar o cabelo
## de um NPC e sortear a mesma semente de novo não muda o resto. Encaixe que não existia na versão da
## receita não tira número: encaixe novo também não muda semente antiga.

const PerfilDeBase := preload("perfil_de_base.gd")
const CatalogoPecas := preload("catalogo_pecas.gd")
const ReceitaNpc := preload("receita_npc.gd")
const PerfilDeSorteio := preload("perfil_de_sorteio.gd")
const Regiao := preload("regiao.gd")
const Ficha := preload("ficha.gd")
const Configuracao := preload("configuracao.gd")

## O JSON não guarda inteiros maiores que 2^53; 32 bits sobram.
const SEMENTE_MAXIMA := 4294967295


## Devolve uma receita nova; a recebida não muda. O perfil de sorteio e a região só dizem o que pode
## sair: quem grava "perfil", "classe" e "regiao" na receita é quem chama.
## Receita de criança (idade "crianca"): sem perfil de sorteio, sem formas, e só peças que o catálogo
## marca como infantis (nucleo/trava_crianca.gd). Sem peça infantil, ela fica sem roupa; nunca veste a de
## adulto.
static func sortear(receita: ReceitaNpc, semente: int, catalogo: CatalogoPecas,
		perfil_npc: PerfilDeSorteio = null, regiao: Regiao = null) -> ReceitaNpc:
	var perfil := catalogo.perfil
	var nova: ReceitaNpc = ReceitaNpc.de_dicionario(receita.para_dicionario())
	nova.avisos = receita.avisos.duplicate()
	nova.semente = clampi(semente, 0, SEMENTE_MAXIMA)
	var infantil := nova.e_crianca()
	if infantil:
		perfil_npc = null
		nova.aplicar_trava_de_crianca(catalogo.infantis())
	var rng := RandomNumberGenerator.new()
	rng.seed = nova.semente
	_sortear_pecas(nova, rng, catalogo, perfil_npc, infantil)
	_sortear_cores(nova, rng, perfil, perfil_npc, regiao)
	var fichas_travadas := PackedStringArray()
	for campo: String in Ficha.CAMPOS:
		if nova.travado(ReceitaNpc.trava_de_ficha(campo)):
			fichas_travadas.append(campo)
	Ficha.sortear(nova.ficha, fichas_travadas, nova.semente, perfil.sexo, perfil_npc,
		Configuracao.carregar_banco_de_ficha())
	if infantil:
		# Criança não tem ofício: a profissão sai, a não ser que esteja travada (escrita à mão).
		if not fichas_travadas.has("profissao"):
			nova.ficha["profissao"] = ""
		nova.aplicar_trava_de_crianca(catalogo.infantis())
	return nova


## A paleta de onde o alvo é sorteado: a da região, senão a do perfil, senão a da base.
static func paleta_de(alvo: String, perfil: PerfilDeBase, perfil_npc: PerfilDeSorteio,
		regiao: Regiao) -> PackedColorArray:
	var paleta: PackedColorArray = perfil.paletas.get(alvo, PackedColorArray())
	if perfil_npc != null:
		paleta = perfil_npc.paletas.get(alvo, paleta)
	if regiao != null:
		paleta = regiao.paletas.get(alvo, paleta)
	return paleta


static func _sortear_pecas(r: ReceitaNpc, rng: RandomNumberGenerator, catalogo: CatalogoPecas,
		perfil_npc: PerfilDeSorteio, infantil: bool = false) -> void:
	var perfil := catalogo.perfil
	var traje := _escolher_traje(r, [rng.randf(), rng.randf()],
		_trajes(catalogo, perfil_npc, r.catalogo, infantil), catalogo)
	var encaixes_do_traje: Array = traje.get("encaixes", [])
	for encaixe: String in perfil.encaixes:
		if not r.travado(encaixe):
			r.pecas.erase(encaixe)
	for encaixe: String in perfil.encaixes:
		if not catalogo.tem_encaixe(encaixe, r.catalogo):
			continue
		var numero := rng.randi()
		if r.travado(encaixe) or not (encaixes_do_traje.has(encaixe) or perfil.sempre.has(encaixe)):
			continue
		if _briga(perfil, encaixe, r.pecas.keys()):
			continue
		var ids: PackedStringArray
		if encaixes_do_traje.has(encaixe):
			ids = traje["ids"][encaixe]
		else:
			ids = _ids_do_perfil(catalogo, encaixe, perfil_npc.pecas if perfil_npc != null else {}, r.catalogo, infantil)
		if not ids.is_empty():
			r.pecas[encaixe] = ids[numero % ids.size()]


## Os trajes que podem sair, já com os ids de cada encaixe: {"encaixes", "peso", "ids"}. Com perfil de
## sorteio, só entra traje com peça em todos os encaixes, para não sair NPC pela metade; se a base não
## tiver nenhum (base que o perfil não conhece), vale o sorteio livre.
static func _trajes(catalogo: CatalogoPecas, perfil_npc: PerfilDeSorteio, versao: int = 0,
		infantil: bool = false) -> Array[Dictionary]:
	var prontos: Array[Dictionary] = []
	if perfil_npc != null:
		for traje: Dictionary in _trajes_da_epoca(catalogo, perfil_npc, versao):
			var ids := {}
			var completo := true
			for encaixe: String in traje.get("encaixes", []):
				var lista: Variant = traje.get("pecas", {}).get(encaixe, [])
				ids[encaixe] = _so_os_da_lista(_ids(catalogo, encaixe, versao, infantil), lista)
				completo = completo and not ids[encaixe].is_empty()
			if completo and not ids.is_empty():
				prontos.append({"encaixes": traje["encaixes"], "peso": traje.get("peso", 1.0), "ids": ids})
		if not prontos.is_empty():
			return prontos
	for traje: Dictionary in catalogo.perfil.trajes:
		if traje.get("encaixes", []).any(func(e: String) -> bool: return not catalogo.tem_encaixe(e, versao)):
			continue
		var ids := {}
		for encaixe: String in traje.get("encaixes", []):
			ids[encaixe] = _ids(catalogo, encaixe, versao, infantil)
		prontos.append({"encaixes": traje.get("encaixes", []), "peso": traje.get("peso", 1.0), "ids": ids})
	return prontos


## Os trajes do perfil que valem na versão pedida do catálogo (0 = a de hoje). "ate_catalogo" aposenta um traje
## quando chega roupa melhor, e "desde_catalogo" faz o contrário: assim o perfil muda sem mexer nas sementes
## antigas.
static func _trajes_da_epoca(catalogo: CatalogoPecas, perfil_npc: PerfilDeSorteio, versao: int) -> Array[Dictionary]:
	var epoca := versao if versao > 0 else catalogo.versoes.atual()
	return perfil_npc.trajes.filter(func(t: Dictionary) -> bool:
		return epoca >= int(t.get("desde_catalogo", 0)) and epoca <= int(t.get("ate_catalogo", epoca)))


## O traje sorteado. O primeiro número escolhe entre todos; só se o escolhido brigar com uma trava é que
## o segundo escolhe entre os que sobram. Assim travar o que saiu não muda o traje.
static func _escolher_traje(r: ReceitaNpc, fracoes: Array[float], trajes: Array[Dictionary],
		catalogo: CatalogoPecas) -> Dictionary:
	var primeiro := _pelo_peso(trajes, fracoes[0])
	if _serve(r, primeiro, catalogo):
		return primeiro
	var possiveis: Array[Dictionary] = []
	for traje: Dictionary in trajes:
		if _serve(r, traje, catalogo):
			possiveis.append(traje)
	return _pelo_peso(possiveis, fracoes[1])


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
			tem = tem or not traje["ids"][encaixe].is_empty()
	return tem


static func _sortear_cores(r: ReceitaNpc, rng: RandomNumberGenerator, perfil: PerfilDeBase,
		perfil_npc: PerfilDeSorteio, regiao: Regiao) -> void:
	for alvo: String in perfil.alvos_de_cor:
		var numero := rng.randi()
		if r.travado(ReceitaNpc.trava_de_cor(alvo)):
			continue
		var paleta := paleta_de(alvo, perfil, perfil_npc, regiao)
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


## Ids do encaixe que o sorteio pode usar para adulto (ou, com "infantil", para criança), na versão pedida.
static func ids_do_sorteio(catalogo: CatalogoPecas, encaixe: String, versao: int, infantil: bool = false) -> PackedStringArray:
	return _ids(catalogo, encaixe, versao, infantil)


## Ids que o sorteio pode usar, em ordem fixa para a semente não depender da ordem do catálogo.
static func _ids(catalogo: CatalogoPecas, encaixe: String, versao: int, infantil: bool = false) -> PackedStringArray:
	var ids := PackedStringArray()
	var infantis := catalogo.infantis()
	for id: String in catalogo.ids_da_versao(encaixe, versao):
		# Peça infantil é só de criança, e criança só usa peça infantil.
		if not catalogo.perfil.fora_do_sorteio.has(id) and infantis.has(id) == infantil:
			ids.append(id)
	return ids


## Tudo o que o sorteio pode pôr num encaixe com este perfil, somando as listas dos trajes e a geral.
## Sem perfil, ou sem nada dele nesta base, todas as peças do sorteio. Usado pelas variações do lote.
static func opcoes_de_peca(catalogo: CatalogoPecas, encaixe: String, perfil_npc: PerfilDeSorteio,
		versao: int = 0, infantil: bool = false) -> PackedStringArray:
	var permitidas := []
	if perfil_npc != null:
		permitidas.append_array(perfil_npc.pecas.get(encaixe, []))
		for traje: Dictionary in _trajes_da_epoca(catalogo, perfil_npc, versao):
			permitidas.append_array(traje.get("pecas", {}).get(encaixe, []))
	return _ids_do_perfil(catalogo, encaixe, {encaixe: permitidas}, versao, infantil)


## Os ids da lista que o perfil permite no encaixe; sem lista (ou sem nenhum desta base), todos.
static func _ids_do_perfil(catalogo: CatalogoPecas, encaixe: String, permitidas: Dictionary,
		versao: int, infantil: bool = false) -> PackedStringArray:
	var todos := _ids(catalogo, encaixe, versao, infantil)
	var escolhidos := _so_os_da_lista(todos, permitidas.get(encaixe, []))
	return todos if escolhidos.is_empty() else escolhidos


## Mantém a ordem dos ids, para a ordem escrita no perfil não mudar o resultado da semente.
static func _so_os_da_lista(ids: PackedStringArray, lista: Variant) -> PackedStringArray:
	var saida := PackedStringArray()
	for id: String in ids:
		if lista.has(id):
			saida.append(id)
	return saida
