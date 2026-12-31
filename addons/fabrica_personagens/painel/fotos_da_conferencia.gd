@tool
extends RefCounted
## Fotos da conferência de roupa (nucleo/conferencia_de_roupa.gd): uma tira por roupa de cada NPC, com ele em cada pose e, de
## perto, os lugares acusados, com um anel; e folhas com muitas tiras, para olhar um lote de uma vez. Precisa de tela.

const Montador := preload("../nucleo/montador.gd")
const ReceitaNpc := preload("../nucleo/receita_npc.gd")
const Conferencia := preload("../nucleo/conferencia_de_roupa.gd")
const EstudioFotos := preload("estudio_fotos.gd")

const CELULA := Vector2i(330, 520)
## Quantos achados saem de perto. Sem achado, o lugar fica vazio: toda tira tem o mesmo tamanho.
const DE_PERTO := 2
const MEIA_ALTURA := 1.05
const MEIA_ALTURA_PERTO := 0.24
const GIRO := 0.5
## Na folha, as tiras são reduzidas e vão em colunas.
const NA_FOLHA := 0.45
const COLUNAS := 2
const POR_FOLHA := 20
const FUNDO := Color(0.23, 0.25, 0.29)


## A tira de um NPC com uma roupa, ou null se ele não montou. O estúdio fica limpo no fim. Precisa de `await`.
static func tira(estudio: EstudioFotos, montador: Montador, receita: ReceitaNpc, conferencia: Conferencia,
		resultado: Conferencia.Resultado, nome: String) -> Image:
	var perfil := montador.catalogo.perfil
	var personagem := montador.montar(receita)
	if personagem == null:
		return null
	estudio.receber(personagem, perfil, CELULA, receita, montador.itens)
	var esqueleto := personagem.find_child(perfil.nome_esqueleto, true, false) as Skeleton3D
	var fotos: Array[Image] = []
	var a_ver := resultado.a_ver()
	for pose: String in conferencia.poses_de(receita):
		var desta := a_ver.filter(func(a: Conferencia.Achado) -> bool: return a.pose == pose)
		conferencia.posar(personagem, receita, perfil, montador.itens, pose)
		fotos.append(await estudio.foto_de(Vector3(0.0, 0.95, 0.0), GIRO if desta.is_empty() else _giro_para(desta[0].rumo), -0.04, MEIA_ALTURA,
			"%s: %s%s" % [nome, conferencia.nome_da_pose(pose), "" if desta.is_empty() else " (%d)" % desta.size()]))
	for a: Conferencia.Achado in _de_perto(a_ver):
		conferencia.posar(personagem, receita, perfil, montador.itens, a.pose)
		var onde := esqueleto.global_transform * a.centro
		fotos.append(await estudio.foto_de(onde, _giro_para(a.rumo), clampf(-asin(a.rumo.y), -0.8, 0.3), MEIA_ALTURA_PERTO, "%s, %s" % [a.lugar, a.nome_da_pose], onde))
	estudio.limpar()
	var junto := Image.create_empty(CELULA.x * (conferencia.poses_de(receita).size() + DE_PERTO), CELULA.y, false, Image.FORMAT_RGB8)
	junto.fill(FUNDO)
	for i: int in fotos.size():
		junto.blit_rect(fotos[i], Rect2i(Vector2i.ZERO, CELULA), Vector2i(i * CELULA.x, 0))
	return junto


## A tira no tamanho em que entra na folha.
static func reduzir(inteira: Image) -> Image:
	var pequena := inteira.duplicate() as Image
	pequena.resize(int(inteira.get_width() * NA_FOLHA), int(inteira.get_height() * NA_FOLHA), Image.INTERPOLATE_LANCZOS)
	return pequena


## As tiras já reduzidas, em folhas de POR_FOLHA.
static func folhas(tiras: Array[Image]) -> Array[Image]:
	var saida: Array[Image] = []
	for comeco: int in range(0, tiras.size(), POR_FOLHA):
		var desta := tiras.slice(comeco, comeco + POR_FOLHA)
		var t: Vector2i = desta[0].get_size()
		var folha := Image.create_empty(t.x * mini(COLUNAS, desta.size()), t.y * ceili(float(desta.size()) / COLUNAS), false, Image.FORMAT_RGB8)
		folha.fill(FUNDO)
		for i: int in desta.size():
			folha.blit_rect(desta[i], Rect2i(Vector2i.ZERO, t), Vector2i(i % COLUNAS * t.x, i / COLUNAS * t.y))
		saida.append(folha)
	return saida


## Os maiores achados, sem repetir o mesmo lugar em outra pose.
static func _de_perto(a_ver: Array[Conferencia.Achado]) -> Array[Conferencia.Achado]:
	var saida: Array[Conferencia.Achado] = []
	var vistos := {}
	for a: Conferencia.Achado in a_ver:
		var chave := [a.de, a.por, a.lugar]
		if saida.size() < DE_PERTO and not vistos.has(chave):
			vistos[chave] = true
			saida.append(a)
	return saida


static func _giro_para(rumo: Vector3) -> float:
	return atan2(rumo.x, rumo.z)
