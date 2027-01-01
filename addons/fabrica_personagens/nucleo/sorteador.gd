@tool
extends RefCounted
## Sorteia peças, cores, ficha, itens e emblema pela semente: mesma semente + mesmo perfil de sorteio + mesma região +
## mesmas etiquetas + mesmas travas (com o que está travado) + mesma versão do catálogo = mesma receita. O que não está
## travado não influi no resultado.
## A versão é a que a receita guarda em "catalogo": peça que entrou depois dela não sai no sorteio, e
## peça que já foi removida continua saindo (o montador põe a substituta).
## Sem perfil de sorteio ("Livre"), vale o sorteio da base.
##
## Cada encaixe e cada cor tira sempre um número do gerador, travado ou não. Assim, travar o cabelo
## de um NPC e sortear a mesma semente de novo não muda o resto. Encaixe que não existia na versão da
## receita não tira número: encaixe novo também não muda semente antiga.
##
## Itens e emblema só saem quando o perfil pede, cada campo com um número próprio, e só trocam o que o próprio
## sorteio tinha posto (ReceitaNpc.sorteados): o que foi escrito à mão fica. Etiquetas conhecidas mudam os pesos;
## sem elas a escolha é a de sempre. Pose e expressão (nucleo/postura.gd) saem só com o catálogo na versão 8 ou mais.

const PerfilDeBase := preload("perfil_de_base.gd")
const CatalogoPecas := preload("catalogo_pecas.gd")
const ReceitaNpc := preload("receita_npc.gd")
const PerfilDeSorteio := preload("perfil_de_sorteio.gd")
const Regiao := preload("regiao.gd")
const Ficha := preload("ficha.gd")
const Etiquetas := preload("etiquetas.gd")
const Postura := preload("postura.gd")
const Configuracao := preload("configuracao.gd")
const Idades := preload("idades.gd")
const SorteioDeCamadas := preload("sorteio_de_camadas.gd")

## O JSON não guarda inteiros maiores que 2^53; 32 bits sobram.
const SEMENTE_MAXIMA := 4294967295
## A partir desta versão do catálogo o sorteio também varia formas de corpo e rosto, peso, altura e idade. Receita
## de versão anterior sorteia como antes: semente antiga dá o mesmo NPC.
const CORPO_DESDE_CATALOGO := 6
## Do catálogo 18 em diante, pano da cor da pele troca de cor: de longe, a blusa parecia ombro nu.
const PANO_LONGE_DA_PELE_DESDE := 18
const PANOS: Array[String] = ["roupa", "blusa", "calca"]
## Distância mínima entre as duas cores, no cubo RGB de 0 a 1.
const LONGE_DA_PELE := 0.11


## Devolve uma receita nova; a recebida não muda. O perfil de sorteio e a região só dizem o que pode
## sair: quem grava "perfil", "classe" e "regiao" na receita é quem chama.
## Receita de criança (idade "crianca"): sem perfil de sorteio, sem formas, com cores alegres, ficha de criança e só peças
## que o catálogo marca como infantis (nucleo/trava_crianca.gd), sempre com a roupa completa. Sem peça infantil, ela fica
## sem roupa (e o montador não a mostra); nunca veste a de adulto.
## Com o catálogo na versão 6 ou mais, e não sendo criança, sorteia também as formas, a altura e a idade (`com_corpo`
## desligado deixa isso para quem chama: as famílias herdam dos pais). Cada forma tem o seu número, então travar uma
## não muda as outras nem as peças.
static func sortear(receita: ReceitaNpc, semente: int, catalogo: CatalogoPecas,
		perfil_npc: PerfilDeSorteio = null, regiao: Regiao = null, com_corpo: bool = true) -> ReceitaNpc:
	var perfil := catalogo.perfil
	var nova: ReceitaNpc = ReceitaNpc.de_dicionario(receita.para_dicionario())
	nova.avisos = receita.avisos.duplicate()
	nova.semente = clampi(semente, 0, SEMENTE_MAXIMA)
	var infantil := nova.e_crianca()
	if infantil:
		perfil_npc = null
		nova.aplicar_trava_de_crianca(catalogo.infantis())
		# Encaixe travado sem peça quer dizer "fica sem": em criança isso só vale para o que não faz parte da roupa.
		for encaixe: String in perfil.falta_na_roupa_infantil([]) + PackedStringArray(["vestido", "conjunto"]):
			if not nova.pecas.has(encaixe):
				nova.travar(encaixe, false)
	var rng := RandomNumberGenerator.new()
	rng.seed = nova.semente
	var pesos := Pesos.new(nova.etiquetas)
	_sortear_pecas(nova, rng, catalogo, perfil_npc, infantil, pesos)
	_sortear_cores(nova, rng, perfil, perfil_npc, regiao, pesos)
	_sortear_itens(nova, perfil_npc, catalogo, pesos)
	Postura.sortear(nova)
	if com_corpo and not infantil and nova.catalogo >= CORPO_DESDE_CATALOGO:
		_sortear_corpo(nova, perfil, perfil_npc)
		_cabelo_da_idade(nova, catalogo, perfil_npc)
	# Depois do corpo: a idade sorteada pesa nas camadas.
	SorteioDeCamadas.sortear(nova, perfil, perfil_npc)
	var fichas_travadas := PackedStringArray()
	for campo: String in Ficha.CAMPOS:
		if nova.travado(ReceitaNpc.trava_de_ficha(campo)):
			fichas_travadas.append(campo)
	Ficha.sortear(nova.ficha, fichas_travadas, nova.semente, perfil.sexo, perfil_npc,
		Configuracao.carregar_banco_de_ficha(), infantil)
	if infantil:
		nova.aplicar_trava_de_crianca(catalogo.infantis())
	return nova


## O que as etiquetas da receita mudam nas chances. Sem etiqueta conhecida, nada.
class Pesos:
	extends RefCounted
	var lista: Array[Dictionary] = []

	func _init(textos: PackedStringArray) -> void:
		if not textos.is_empty():
			lista = Etiquetas.do_projeto().conhecidas(textos)

	func do_id(id: String) -> float:
		return 1.0 if lista.is_empty() else Etiquetas.do_projeto().peso_do_id(lista, id)

	## O id que o número (de 0 a 2^32) aponta.
	func escolher(ids: PackedStringArray, numero: int) -> String:
		return ids[numero % ids.size()] if lista.is_empty() else ids[pela_fracao(numero, Array(ids).map(do_id))]

	func escolher_cor(alvo: String, paleta: PackedColorArray, numero: int) -> Color:
		if lista.is_empty():
			return paleta[numero % paleta.size()]
		return paleta[pela_fracao(numero, Array(paleta).map(func(cor: Color) -> float:
			return Etiquetas.do_projeto().peso_da_cor(lista, alvo, cor)))]

	## Quanto o traje inteiro agrada: a média das peças de cada encaixe, multiplicadas.
	func do_traje(traje: Dictionary) -> float:
		var peso := float(traje.get("peso", 1.0))
		if not lista.is_empty():
			for ids: PackedStringArray in traje["ids"].values():
				var soma := 0.0
				for id: String in ids:
					soma += do_id(id)
				peso *= soma / maxf(ids.size(), 1)
		return peso

	static func pela_fracao(numero: int, pesos: Array) -> int:
		var ponto: float = numero / 4294967296.0 * pesos.reduce(func(a: float, b: float) -> float: return a + b, 0.0)
		for i: int in pesos.size():
			ponto -= pesos[i]
			if ponto < 0.0:
				return i
		return pesos.size() - 1


## A paleta de onde o alvo é sorteado: a da região, senão a do perfil, senão a da base. A de criança vale antes de todas.
static func paleta_de(alvo: String, perfil: PerfilDeBase, perfil_npc: PerfilDeSorteio,
		regiao: Regiao, infantil: bool = false) -> PackedColorArray:
	if infantil and perfil.paletas_infantis.get(alvo) is PackedColorArray:
		return perfil.paletas_infantis[alvo]
	var paleta: PackedColorArray = perfil.paletas.get(alvo, PackedColorArray())
	var nome := perfil.alvo_na_paleta(alvo)
	if perfil_npc != null:
		paleta = perfil_npc.paleta(nome, paleta)
	if regiao != null:
		paleta = regiao.paletas.get(nome, paleta)
	return paleta


static func _sortear_pecas(r: ReceitaNpc, rng: RandomNumberGenerator, catalogo: CatalogoPecas,
		perfil_npc: PerfilDeSorteio, infantil: bool, pesos: Pesos) -> void:
	var perfil := catalogo.perfil
	# A receita de quem já foi adulto pode ser de antes da roupa infantil da base.
	var versao := maxi(r.catalogo, perfil.infantil_desde_catalogo) if infantil else r.catalogo
	var trajes := _trajes(catalogo, perfil_npc, versao, infantil)
	# Peça travada que nenhum traje do perfil aceita (guarda de saia longa): vale o traje de quem não tem perfil.
	if perfil_npc != null and not perfil.nao_combinam.is_empty() \
			and not trajes.any(func(t: Dictionary) -> bool: return _serve(r, t, catalogo)):
		trajes = _trajes(catalogo, null, versao, infantil)
	for t: Dictionary in trajes:
		t["peso"] = pesos.do_traje(t)
	var traje := _escolher_traje(r, [rng.randf(), rng.randf()], trajes, catalogo)
	var encaixes_do_traje: Array = traje.get("encaixes", [])
	for encaixe: String in perfil.encaixes:
		if not r.travado(encaixe):
			r.pecas.erase(encaixe)
	for encaixe: String in perfil.encaixes:
		if not catalogo.tem_encaixe(encaixe, versao):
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
			ids = _ids_do_perfil(catalogo, encaixe, perfil_npc.pecas if perfil_npc != null else {}, versao, infantil)
		ids = _que_combinam(perfil, ids, r.pecas.values())
		ids = _que_deixam_vestir(perfil, ids, encaixes_do_traje.filter(
			func(e: String) -> bool: return e != encaixe and not r.pecas.has(e) and not r.travado(e)), traje.get("ids", {}))
		if not ids.is_empty():
			r.pecas[encaixe] = pesos.escolher(ids, numero)


## Os trajes que podem sair, já com os ids de cada encaixe: {"encaixes", "peso", "ids"}. Com perfil de
## sorteio, só entra traje com peça em todos os encaixes, para não sair NPC pela metade; se a base não
## tiver nenhum (base que o perfil não conhece), vale o sorteio livre.
static func _trajes(catalogo: CatalogoPecas, perfil_npc: PerfilDeSorteio, versao: int = 0,
		infantil: bool = false) -> Array[Dictionary]:
	var prontos: Array[Dictionary] = []
	if perfil_npc != null:
		for traje: Dictionary in _trajes_do_perfil(catalogo, perfil_npc, versao):
			var ids := _ids_do_traje(catalogo, traje, versao, infantil)
			if not ids.is_empty() and _completo(ids):
				prontos.append({"encaixes": traje["encaixes"], "peso": traje.get("peso", 1.0), "ids": ids})
		if not prontos.is_empty():
			return prontos
	for traje: Dictionary in _trajes_da_base(catalogo, versao, infantil):
		var ids := _ids_do_traje(catalogo, traje, versao, infantil)
		# Traje com peças escritas, e o de criança, não saem pela metade.
		if (not infantil and not traje.has("pecas")) or _completo(ids):
			prontos.append({"encaixes": traje.get("encaixes", []), "peso": traje.get("peso", 1.0), "ids": ids})
	return prontos


## Encaixe -> os ids que o traje pode usar nele.
static func _ids_do_traje(catalogo: CatalogoPecas, traje: Dictionary, versao: int, infantil: bool) -> Dictionary:
	var ids := {}
	for encaixe: String in traje.get("encaixes", []):
		var todos := _ids(catalogo, encaixe, versao, infantil)
		ids[encaixe] = _so_os_da_lista(todos, traje["pecas"].get(encaixe, [])) if traje.has("pecas") else todos
	return ids


static func _completo(ids: Dictionary) -> bool:
	return ids.values().all(func(lista: PackedStringArray) -> bool: return not lista.is_empty())


## Os trajes da base que valem na versão pedida do catálogo (0 = a de hoje) e só pedem encaixes que já existiam nela. O
## marcado "infantil" é só de criança.
static func _trajes_da_base(catalogo: CatalogoPecas, versao: int, infantil: bool = false) -> Array[Dictionary]:
	var epoca := versao if versao > 0 else catalogo.versoes.atual()
	return catalogo.perfil.trajes.filter(func(traje: Dictionary) -> bool:
		return _vale_na_epoca(traje, epoca) and (infantil or not traje.get("infantil", false)) and not traje.get("encaixes", []).any(
			func(e: String) -> bool: return not catalogo.tem_encaixe(e, versao)))


## Os trajes do perfil que valem na versão pedida do catálogo (0 = a de hoje). "ate_catalogo" aposenta um traje
## quando chega roupa melhor, e "desde_catalogo" faz o contrário: assim o perfil muda sem mexer nas sementes
## antigas. Traje com "fonte" só vale nas bases daquela fonte; havendo algum, os trajes sem fonte (escritos para outra
## arte) não entram nela.
static func _trajes_do_perfil(catalogo: CatalogoPecas, perfil_npc: PerfilDeSorteio, versao: int) -> Array[Dictionary]:
	var epoca := versao if versao > 0 else catalogo.versoes.atual()
	var da_epoca := perfil_npc.trajes.filter(_vale_na_epoca.bind(epoca))
	var proprios := da_epoca.filter(func(t: Dictionary) -> bool: return t.get("fonte", "") == catalogo.perfil.fonte)
	return proprios if not proprios.is_empty() else da_epoca.filter(func(t: Dictionary) -> bool: return not t.has("fonte"))


## Os ids que podem ir junto das peças já vestidas (PerfilDeBase.nao_combinam).
static func _que_combinam(perfil: PerfilDeBase, ids: PackedStringArray, vestidas: Array) -> PackedStringArray:
	var saida := PackedStringArray()
	for id: String in ids:
		if perfil.combina(id, vestidas):
			saida.append(id)
	return saida


## Os ids que ainda deixam peça para cada encaixe do traje que falta vestir: o calçado sai antes do vestido, e a bota de aço
## não combina com nenhum. Sem nenhum id assim, ficam todos.
static func _que_deixam_vestir(perfil: PerfilDeBase, ids: PackedStringArray, faltam: Array, ids_do_traje: Dictionary) -> PackedStringArray:
	var saida := PackedStringArray()
	for id: String in ids:
		if faltam.all(func(e: String) -> bool:
				var opcoes: PackedStringArray = ids_do_traje.get(e, PackedStringArray())
				return opcoes.is_empty() or not _que_combinam(perfil, opcoes, [id]).is_empty()):
			saida.append(id)
	return ids if saida.is_empty() else saida


## Vale para traje, item e emblema do perfil.
static func _vale_na_epoca(d: Dictionary, epoca: int) -> bool:
	return epoca >= int(d.get("desde_catalogo", 0)) and epoca <= int(d.get("ate_catalogo", epoca))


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
	var pecas_travadas: Array = []
	for encaixe: String in catalogo.perfil.encaixes:
		if r.travado(encaixe) and r.pecas.has(encaixe):
			travadas.append(encaixe)
			pecas_travadas.append(r.pecas[encaixe])
	var tem := false
	for encaixe: String in traje.get("encaixes", []):
		if _briga(catalogo.perfil, encaixe, travadas):
			return false
		if r.travado(encaixe):
			tem = tem or r.pecas.has(encaixe)
		else:
			var ids: PackedStringArray = traje["ids"][encaixe]
			if not ids.is_empty() and _que_combinam(catalogo.perfil, ids, pecas_travadas).is_empty():
				return false
			tem = tem or not ids.is_empty()
	return tem


static func _sortear_cores(r: ReceitaNpc, rng: RandomNumberGenerator, perfil: PerfilDeBase,
		perfil_npc: PerfilDeSorteio, regiao: Regiao, pesos: Pesos) -> void:
	for alvo: String in perfil.alvos_de_cor:
		var numero := rng.randi()
		if r.travado(ReceitaNpc.trava_de_cor(alvo)):
			continue
		var paleta := paleta_de(alvo, perfil, perfil_npc, regiao, r.e_crianca())
		if paleta.is_empty():
			r.cores.erase(alvo)
		else:
			r.cores[alvo] = pesos.escolher_cor(alvo, paleta, numero)
			if r.catalogo >= PANO_LONGE_DA_PELE_DESDE and perfil.pintura == "direta" and alvo in PANOS and r.cores.has("pele") and parece_pele(r.cores[alvo], r.cores["pele"]):
				var longe := PackedColorArray(Array(paleta).filter(func(c: Color) -> bool: return not parece_pele(c, r.cores["pele"])))
				if not longe.is_empty():
					r.cores[alvo] = pesos.escolher_cor(alvo, longe, numero)
	# Guarda de bom gosto: sobrancelha acompanha o cabelo.
	if perfil.alvos_de_cor.has("sobrancelha") and not r.travado(ReceitaNpc.trava_de_cor("sobrancelha")):
		if r.cores.has("cabelo"):
			r.cores["sobrancelha"] = r.cores["cabelo"]
		else:
			r.cores.erase("sobrancelha")


static func parece_pele(pano: Color, pele: Color) -> bool:
	return Vector3(pano.r - pele.r, pano.g - pele.g, pano.b - pele.b).length() < LONGE_DA_PELE


## Formas, peso, altura e idade, cada um com o seu número e dentro da faixa do perfil (ou da base). Só troca o que não
## está travado ("forma:<id>", "altura", "idade"); as formas que a base não conhece ficam como estão.
static func _sortear_corpo(r: ReceitaNpc, perfil: PerfilDeBase, perfil_npc: PerfilDeSorteio) -> void:
	var controles: Array[String] = []
	controles.assign(perfil.formas.keys() + perfil.conjuntos.keys())
	for id: String in controles:
		if not r.travado(ReceitaNpc.trava_de_forma(id)):
			r.formas.erase(id)
	for id: String in controles:
		var faixa := faixa_do_corpo(id, perfil, perfil_npc)
		if faixa.is_empty() or r.travado(ReceitaNpc.trava_de_forma(id)):
			continue
		var limites := perfil.limites_do_conjunto(id) if perfil.conjuntos.has(id) else perfil.limites_da_forma(id)
		var valor := snappedf(clampf(_na_faixa(r.semente, "forma:" + id, faixa), limites.x, limites.y), 0.01)
		if absf(valor) >= 0.01:
			r.formas[id] = valor
	if not perfil.limites_de_soma.is_empty():
		_segurar_a_soma(r, perfil)
	if not r.travado(ReceitaNpc.TRAVA_DA_ALTURA):
		var faixa := faixa_do_corpo("altura", perfil, perfil_npc)
		var limites := perfil.limites_da_altura()
		r.altura = 1.0 if faixa.is_empty() else snappedf(clampf(_na_faixa(r.semente, "altura", faixa), limites.x, limites.y), 0.01)
	if not r.travado(ReceitaNpc.TRAVA_DA_IDADE):
		var pesos := Idades.do_projeto().pesos_do_sorteio(perfil_npc) as Dictionary
		var ids := pesos.keys()
		if not ids.is_empty() and pesos.values().any(func(peso: float) -> bool: return peso > 0.0):
			var escolhida: String = ids[Pesos.pela_fracao(_numero_do_campo(r.semente, "idade"), pesos.values())]
			r.idade = "" if escolhida == Idades.ADULTO else escolhida


## Jovem com cabelo que não é da idade dele (PerfilDeBase.cabelos_fora_do_jovem) ganha outro, sempre o mesmo para a mesma semente.
static func _cabelo_da_idade(r: ReceitaNpc, catalogo: CatalogoPecas, perfil_npc: PerfilDeSorteio) -> void:
	var fora := catalogo.perfil.cabelos_fora_do_jovem
	if r.idade != Idades.JOVEM or r.travado("cabelo") or not fora.has(str(r.pecas.get("cabelo", ""))):
		return
	var ids := _ids_do_perfil(catalogo, "cabelo", perfil_npc.pecas if perfil_npc != null else {}, r.catalogo, false)
	var outros := Array(ids).filter(func(id: String) -> bool: return not fora.has(id))
	if not outros.is_empty():
		r.pecas["cabelo"] = outros[_numero_do_campo(r.semente, "cabelo_da_idade") % outros.size()]


## Forma que, somada às outras, deixaria o corpo estranho desce até onde a base diz (PerfilDeBase.limites_de_soma), contando
## o que os conjuntos já põem nela.
static func _segurar_a_soma(r: ReceitaNpc, perfil: PerfilDeBase) -> void:
	var soma := {}
	for id: String in perfil.formas:
		soma[id] = float(r.formas.get(id, 0.0))
		for conjunto: String in perfil.conjuntos:
			soma[id] += float(r.formas.get(conjunto, 0.0)) * float(perfil.conjuntos[conjunto].get("formas", {}).get(id, 0.0))
	for id: String in perfil.formas:
		var sobra: float = soma[id] - perfil.teto_no_sorteio(id, soma)
		if sobra > 0.0 and not r.travado(ReceitaNpc.trava_de_forma(id)):
			r.formas[id] = snappedf(maxf(float(r.formas.get(id, 0.0)) - sobra, perfil.limites_da_forma(id).x), 0.01)
			soma[id] -= sobra


## A faixa [menor, maior] em que o sorteio varia um controle: a do perfil de sorteio, senão a da base; vazia se não há.
static func faixa_do_corpo(id: String, perfil: PerfilDeBase, perfil_npc: PerfilDeSorteio) -> Array:
	var faixa: Variant = perfil_npc.formas.get(id) if perfil_npc != null else null
	if not (faixa is Array and faixa.size() == 2):
		faixa = perfil.sorteio_do_corpo.get(id)
	if faixa is Array and faixa.size() == 2 and (faixa[0] is int or faixa[0] is float) and (faixa[1] is int or faixa[1] is float):
		return [minf(float(faixa[0]), float(faixa[1])), maxf(float(faixa[0]), float(faixa[1]))]
	return []


## Um número da faixa, com a maior chance perto do meio (a média de dois sorteios): ninguém sai só com os extremos.
static func _na_faixa(semente: int, campo: String, faixa: Array) -> float:
	var u := (_numero_do_campo(semente, campo + ":a") + _numero_do_campo(semente, campo + ":b")) / 8589934592.0
	return lerpf(faixa[0], faixa[1], u)


## Itens e emblema que o perfil pede. Tira primeiro o que um sorteio anterior pôs, para o herói que virou camponês
## não continuar de espada.
static func _sortear_itens(r: ReceitaNpc, perfil_npc: PerfilDeSorteio, catalogo: CatalogoPecas, pesos: Pesos) -> void:
	for campo: String in r.sorteados.keys():
		if not r.travado(ReceitaNpc.trava_de_item(campo)):
			r.tirar_sorteado(campo)
	if perfil_npc == null:
		return
	var epoca := r.catalogo if r.catalogo > 0 else catalogo.versoes.atual()
	for pedido: Dictionary in perfil_npc.itens:
		var campo := str(pedido.get("campo", ""))
		if campo.get_slice_count("/") != 2 or not _vale_na_epoca(pedido, epoca) or not _campo_livre(r, campo):
			continue
		var chances: Dictionary = pedido.get("pesos", {})
		if chances.is_empty():
			continue
		var ids := chances.keys()
		var escolhido := str(ids[Pesos.pela_fracao(_numero_do_campo(r.semente, campo),
			ids.map(func(id: Variant) -> float: return float(chances[id]) * pesos.do_id(str(id))))])
		if not escolhido.is_empty():
			r.por_sorteado(campo, escolhido)
	var emblemas := perfil_npc.emblemas.filter(_vale_na_epoca.bind(epoca))
	if emblemas.is_empty() or not _campo_livre(r, ReceitaNpc.TRAVA_DO_EMBLEMA):
		return
	var escolhido: Dictionary = emblemas[Pesos.pela_fracao(_numero_do_campo(r.semente, ReceitaNpc.TRAVA_DO_EMBLEMA),
		emblemas.map(func(e: Dictionary) -> float: return float(e.get("peso", 1.0))))].duplicate()
	for so_do_perfil: String in ["peso", "desde_catalogo", "ate_catalogo"]:
		escolhido.erase(so_do_perfil)
	if not str(escolhido.get("desenho", "")).is_empty():
		r.por_sorteado(ReceitaNpc.TRAVA_DO_EMBLEMA, escolhido)


static func _campo_livre(r: ReceitaNpc, campo: String) -> bool:
	return not r.travado(ReceitaNpc.trava_de_item(campo)) and r.valor_sorteavel(campo) == null


## Cada campo tem o seu número: travar um, ou o perfil ganhar outro, não muda o resto.
static func _numero_do_campo(semente: int, campo: String) -> int:
	return ("%d %s" % [semente, campo]).md5_buffer().decode_u32(0)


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
	for id: String in catalogo.ids_da_versao(encaixe, versao):
		if catalogo.aposentada(id, versao) or not catalogo.liberada(id, versao):
			continue
		# Peça infantil é só de criança, e criança só usa peça infantil.
		if not catalogo.perfil.fora_do_sorteio.has(id) and catalogo.serve(id, infantil):
			ids.append(id)
	return ids


## Tudo o que o sorteio pode pôr num encaixe com este perfil, somando as listas dos trajes e a geral.
## Sem perfil, ou sem nada dele nesta base, todas as peças do sorteio. Usado pelas variações do lote.
static func opcoes_de_peca(catalogo: CatalogoPecas, encaixe: String, perfil_npc: PerfilDeSorteio,
		versao: int = 0, infantil: bool = false) -> PackedStringArray:
	var permitidas := []
	if perfil_npc != null:
		permitidas.append_array(perfil_npc.pecas.get(encaixe, []))
		for traje: Dictionary in _trajes_do_perfil(catalogo, perfil_npc, versao):
			permitidas.append_array(traje.get("pecas", {}).get(encaixe, []))
	else:
		# Sem perfil, a variação fica na roupa de morador: armadura e hábito só à mão ou pelo perfil.
		permitidas.append_array(pecas_dos_trajes_da_base(catalogo, encaixe, versao))
	return _ids_do_perfil(catalogo, encaixe, {encaixe: permitidas}, versao, infantil)


## As peças do encaixe que os trajes da base escrevem, na versão pedida; vazio se nenhum escreve.
static func pecas_dos_trajes_da_base(catalogo: CatalogoPecas, encaixe: String, versao: int = 0) -> Array:
	var saida := []
	for traje: Dictionary in _trajes_da_base(catalogo, versao):
		saida.append_array(traje.get("pecas", {}).get(encaixe, []))
	return saida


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
