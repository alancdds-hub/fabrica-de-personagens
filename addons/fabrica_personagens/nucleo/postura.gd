@tool
extends RefCounted
## Pose e expressão sugeridas no sorteio. As etiquetas de personalidade e fama (vaidoso, humilde, temido...) pesam, sem
## obrigar: "posturas" e "expressoes" de cada etiqueta (etiquetas/*.etiquetas.json) multiplicam o "peso" que a própria
## pose ou expressão tem no seu arquivo. Sem etiqueta conhecida, vale só o peso do arquivo (neutro e natural saem mais).
##
## Só a partir do catálogo 8 (CATALOGO_DESDE): receita de versão anterior sorteia como sempre e não ganha pose nem
## expressão. Os números são próprios (não saem do gerador do sorteio de peças), então nada mais muda com isto.
## Pose ou expressão travada (travas "pose" e "expressao") fica como está. Criança só sorteia as comuns de criança.
## "chorando" tem peso 0 no arquivo: só aparece se alguém pedir.

const Poses := preload("poses.gd")
const Expressoes := preload("expressoes.gd")
const Etiquetas := preload("etiquetas.gd")
const ReceitaNpc := preload("receita_npc.gd")

## A versão do catálogo a partir da qual o sorteio sugere pose e expressão.
const CATALOGO_DESDE := 8
## A força da expressão sorteada vai de FORCA_MINIMA a 1 (as de sempre não são todas no máximo).
const FORCA_MINIMA := 0.6


## Põe `pose`, `expressao` e `expressao_forca` na receita, se o catálogo dela já sorteia isso e eles não estão travados.
static func sortear(r: ReceitaNpc) -> void:
	if r.catalogo < CATALOGO_DESDE:
		return
	var crianca := r.e_crianca()
	var etiquetas: Array[Dictionary] = []
	if not r.etiquetas.is_empty():
		etiquetas = Etiquetas.do_projeto().conhecidas(r.etiquetas)
	if not r.travado(ReceitaNpc.TRAVA_DA_POSE):
		var id := _escolher(Poses.do_projeto().lista(crianca), "posturas", etiquetas, _numero(r.semente, "pose"))
		if not id.is_empty():
			r.pose = id
	if not r.travado(ReceitaNpc.TRAVA_DA_EXPRESSAO):
		var id := _escolher(Expressoes.do_projeto().lista(crianca), "expressoes", etiquetas, _numero(r.semente, "expressao"))
		if not id.is_empty():
			r.expressao = id
			var fracao := _numero(r.semente, "expressao_forca") / 4294967296.0
			r.expressao_forca = 1.0 if id == Expressoes.NEUTRO else snappedf(FORCA_MINIMA + (1.0 - FORCA_MINIMA) * fracao, 0.05)


## O id escolhido entre os da lista, pelo peso do arquivo vezes o das etiquetas. "" se nenhum tem chance.
static func _escolher(lista: Array[Dictionary], chave: String, etiquetas: Array[Dictionary], numero: int) -> String:
	var pesos: Array[float] = []
	var total := 0.0
	for item: Dictionary in lista:
		var peso := maxf(float(item.get("peso", 1.0)), 0.0)
		if peso > 0.0 and not etiquetas.is_empty():
			peso *= Etiquetas.do_projeto().peso_do_jeito(etiquetas, chave, str(item["id"]))
		pesos.append(peso)
		total += peso
	if total <= 0.0:
		return ""
	var ponto := numero / 4294967296.0 * total
	for i: int in pesos.size():
		ponto -= pesos[i]
		if ponto < 0.0 and pesos[i] > 0.0:
			return str(lista[i]["id"])
	for i: int in range(pesos.size() - 1, -1, -1):
		if pesos[i] > 0.0:
			return str(lista[i]["id"])
	return ""


static func _numero(semente: int, campo: String) -> int:
	return ("%d %s" % [semente, campo]).md5_buffer().decode_u32(0)
