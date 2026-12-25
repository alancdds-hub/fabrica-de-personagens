@tool
extends RefCounted
## A mesma pessoa em criança e em adulta, pela mesma receita. O que é da pessoa vale nas duas idades (nome, pele, olhos,
## cor do cabelo, parentesco, os módulos dela); o que é da idade troca de lugar: ao virar criança, a roupa, o perfil, as
## formas, a altura, os itens, o emblema, as etiquetas e o ofício de adulto vão para `guardado` na receita, sem apagar
## nada, e voltam iguais ao virar adulta de novo. Jovem, adulto e velho continuam em nucleo/idades.gd.
##
## Nenhuma função muda a receita recebida. Mesma receita + mesmo catálogo = sempre a mesma criança.

const CatalogoPecas := preload("catalogo_pecas.gd")
const ReceitaNpc := preload("receita_npc.gd")
const Sorteador := preload("sorteador.gd")
const TravaCrianca := preload("trava_crianca.gd")
const PerfilDeSorteio := preload("perfil_de_sorteio.gd")
const Regiao := preload("regiao.gd")


## A pessoa em criança: a roupa que ela já tinha usado em criança ou, na primeira vez, uma sorteada pela semente dela.
## Sem roupa infantil no catálogo, devolve a receita como está (adulta).
static func virar_crianca(receita: ReceitaNpc, catalogo: CatalogoPecas) -> ReceitaNpc:
	var nova := _copia(receita)
	if nova.e_crianca() or not catalogo.tem_infantis():
		return nova
	var cabelo: String = nova.pecas.get(catalogo.perfil.encaixe_do_cabelo, "")
	nova.guardar_lado("adulto")
	nova.idade = TravaCrianca.IDADE
	var ja_foi := nova.trazer_lado(TravaCrianca.IDADE)
	if not ja_foi:
		var penteado := cabelo_de_crianca(cabelo, catalogo)
		if not penteado.is_empty():
			nova.pecas[catalogo.perfil.encaixe_do_cabelo] = penteado
	return completar(nova, catalogo, not ja_foi)


## A pessoa adulta de novo, igual ao que era. Quem nasceu criança (no sorteio, no lote ou na família) nunca teve escolhas
## de adulto: a roupa e o ofício saem do sorteio, com a semente e o rosto dela.
static func virar_adulto(receita: ReceitaNpc, catalogo: CatalogoPecas, regiao: Regiao = null) -> ReceitaNpc:
	var nova := _copia(receita)
	if not nova.e_crianca():
		return nova
	var cabelo: String = nova.pecas.get(catalogo.perfil.encaixe_do_cabelo, "")
	nova.guardar_lado(TravaCrianca.IDADE)
	nova.idade = ""
	if nova.trazer_lado("adulto"):
		return nova
	if not cabelo.is_empty():
		nova.pecas[catalogo.perfil.encaixe_do_cabelo] = cabelo
	return _sortear_o_resto(nova, catalogo, regiao, true)


## Veste o que falta para a roupa infantil ficar completa, sem trocar o que ela já usa. Com `tudo`, a cor da roupa e a
## ficha de criança também saem do sorteio. Receita de adulto volta igual.
static func completar(receita: ReceitaNpc, catalogo: CatalogoPecas, tudo: bool = false) -> ReceitaNpc:
	if not receita.e_crianca() or (not tudo and catalogo.perfil.falta_na_roupa_infantil(receita.pecas.keys()).is_empty()):
		return _copia(receita)
	return _sortear_o_resto(receita, catalogo, null, tudo)


## O penteado que a criança usa: o da pessoa adulta, se serve em criança; senão o mais parecido entre os que servem.
static func cabelo_de_crianca(id: String, catalogo: CatalogoPecas) -> String:
	if id.is_empty() or catalogo.serve(id, true):
		return id
	var candidatas: Array[String] = []
	for peca: CatalogoPecas.Peca in catalogo.do_encaixe(catalogo.perfil.encaixe_do_cabelo):
		if catalogo.serve(peca.id, true):
			candidatas.append(peca.id)
	candidatas.sort()
	var parecida := catalogo.versoes.parecida_em_outra_base(catalogo.perfil.id, id, catalogo.perfil.id, candidatas,
		catalogo.perfil.fora_do_sorteio, catalogo.perfil.fora_do_sorteio)
	return parecida if not parecida.is_empty() or candidatas.is_empty() else candidatas[0]


## Sorteia pela semente só o que falta: o que a pessoa já tem fica travado durante o sorteio.
static func _sortear_o_resto(receita: ReceitaNpc, catalogo: CatalogoPecas, regiao: Regiao, tudo: bool) -> ReceitaNpc:
	var molde := _copia(receita)
	for encaixe: String in catalogo.perfil.encaixes:
		molde.travar(encaixe, molde.pecas.has(encaixe) or encaixe == catalogo.perfil.encaixe_do_cabelo)
	var sorteada := Sorteador.sortear(molde, receita.semente, catalogo, null, regiao, false)
	var nova := _copia(receita)
	nova.pecas = sorteada.pecas
	if tudo:
		if sorteada.cores.has("roupa") and not nova.travado(ReceitaNpc.trava_de_cor("roupa")):
			nova.cores["roupa"] = sorteada.cores["roupa"]
		for campo: String in ReceitaNpc.FICHA_DA_IDADE:
			nova.ficha[campo] = sorteada.ficha.get(campo, "")
	return nova


static func _copia(receita: ReceitaNpc) -> ReceitaNpc:
	return ReceitaNpc.de_dicionario(receita.para_dicionario())
