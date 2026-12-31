@tool
extends RefCounted
## Cruza duas receitas: o filho herda a aparência dos pais.
##
## Pele, cabelo, olhos e sobrancelha saem de um pai, do outro ou de um meio-termo (cada traço sorteia o
## seu), com uma variação pequena para irmãos ficarem parecidos e não iguais. O penteado vem de um dos
## pais na maioria das vezes; se não existe na base do filho (outro sexo), entra o mais parecido dela. As
## formas de rosto e corpo, quando as receitas as têm, seguem o mesmo jeito; sem elas, nada é inventado.
##
## Idade e altura (catálogo 6 em diante): o filho nunca é mais velho que os pais. A idade dele sai da tabela "gera" de
## cada idade dos pais (idades/*.idades.json: filho de adulto é jovem ou adulto, filho de velho é jovem ou adulto), e a
## altura é a dos pais, no meio-termo, quando algum tem altura própria.
##
## Roupa não se herda: sai do sorteio normal (perfil, região, travas), como em qualquer adulto. A ficha é
## nova, com o sobrenome de um dos pais quando algum tem. O parentesco fica na receita do filho, pelo id
## dos pais (nucleo/parentesco.gd). Se o NPC usa um módulo com o campo "familia", o laço entra nele.
##
## Filho criança (receita vazia com idade "crianca"): herda pele, olhos, cabelo e penteado (o mais parecido entre os que
## servem em criança), e veste só roupa infantil, sem perfil nem forma de adulto.
##
## Mesma semente + mesmos pais (na mesma ordem) + mesmas opções = sempre o mesmo filho. Cada traço tira
## os mesmos números do gerador mesmo quando está travado, para travar um não mudar os outros.

const PerfilDeBase := preload("perfil_de_base.gd")
const PerfilDeSorteio := preload("perfil_de_sorteio.gd")
const Regiao := preload("regiao.gd")
const CatalogoPecas := preload("catalogo_pecas.gd")
const ReceitaNpc := preload("receita_npc.gd")
const Sorteador := preload("sorteador.gd")
const DefinicaoModulo := preload("definicao_modulo.gd")
const ValoresModulos := preload("valores_modulos.gd")
const Idades := preload("idades.gd")

## Afasta o gerador da família do das peças e do da ficha (que usa 1 << 32).
const DESVIO := 1 << 33
const ALVOS: Array[String] = ["pele", "cabelo", "olhos"]
## O campo de qualquer módulo que recebe "Filho de ...". É só uma convenção de nome: não há módulo especial.
const CAMPO_FAMILIA := "familia"
## Chance de o penteado vir de um dos pais.
const CHANCE_DE_PENTEADO := 0.7
## O meio-termo fica entre estes pontos da linha de um pai ao outro (0 = um, 1 = outro).
const MEIO_TERMO_DE := 0.3
const MEIO_TERMO_ATE := 0.7
## Quanto irmãos podem se afastar (brilho e força da cor) e (formas) do que os pais dariam.
const VARIACAO_DO_BRILHO := 0.045
const VARIACAO_DA_FORCA := 0.12
const VARIACAO_DA_FORMA := 0.08
const VARIACAO_DA_ALTURA := 0.02


## "vazia" é de onde o filho parte: a base dele, a versão do catálogo, perfil, região, idade e as travas.
## "pais" são dois ReceitaNpc. "bases" são as bases instaladas (para as cores de origem e o que está fora do
## sorteio). "definicoes" são os módulos que o projeto tem, para escrever o laço no campo "familia".
## Devolve uma receita nova; nenhuma das recebidas muda.
static func gerar(vazia: ReceitaNpc, pais: Array, semente: int, catalogo: CatalogoPecas,
		bases: Array[PerfilDeBase], perfil_npc: PerfilDeSorteio = null, regiao: Regiao = null,
		definicoes: Array = []) -> ReceitaNpc:
	var a: ReceitaNpc = pais[0]
	var b: ReceitaNpc = pais[1]
	var filho := Sorteador.sortear(vazia, semente, catalogo, perfil_npc, regiao, false)
	var rng := RandomNumberGenerator.new()
	rng.seed = filho.semente + DESVIO

	# Os sorteios de cada traço, sempre na mesma ordem e na mesma quantidade.
	var sorteios := {}
	for alvo: String in ALVOS:
		sorteios[alvo] = _sorteio_de_cor(rng)
	var tira_penteado := rng.randf()
	var de_qual_penteado := rng.randf()
	var de_qual_sobrenome := rng.randf()
	var sorteios_de_forma := {}
	for nome: String in _nomes_de_forma(a, b):
		sorteios_de_forma[nome] = _sorteio_de_cor(rng)

	if not filho.e_crianca():
		_herdar_formas(filho, a, b, sorteios_de_forma)
	for alvo: String in ALVOS:
		if not filho.travado(ReceitaNpc.trava_de_cor(alvo)):
			_herdar_cor(filho, alvo, alvo, a, b, sorteios[alvo], bases)
	# A sobrancelha acompanha o cabelo: o mesmo pai e o mesmo meio-termo, a não ser que esteja travada.
	if catalogo.perfil.alvos_de_cor.has("sobrancelha") and not filho.travado(ReceitaNpc.trava_de_cor("sobrancelha")):
		_herdar_cor(filho, "sobrancelha", "cabelo", a, b, sorteios["cabelo"], bases)
	if tira_penteado < CHANCE_DE_PENTEADO and not filho.travado("cabelo"):
		_herdar_penteado(filho, a, b, de_qual_penteado, catalogo, bases)
	_herdar_rosto(filho, a, b, catalogo)
	if not filho.travado(ReceitaNpc.trava_de_ficha("nome")):
		_dar_sobrenome(filho, a, b, de_qual_sobrenome)
	_herdar_modulos(filho, a, b, definicoes)
	if not filho.e_crianca() and filho.catalogo >= Sorteador.CORPO_DESDE_CATALOGO:
		_herdar_idade_e_altura(filho, a, b, catalogo.perfil)
	var ids := PackedStringArray()
	for pai: ReceitaNpc in [a, b]:
		if not pai.id.is_empty() and not ids.has(pai.id):
			ids.append(pai.id)
	if not ids.is_empty():
		filho.parentesco["pais"] = Array(ids)
	return filho


## A idade do filho pela tabela "gera" das idades dos pais (a média das duas), e a altura entre as deles. Respeita as
## travas "idade" e "altura". Cada coisa tem o seu número, para não mexer no resto.
static func _herdar_idade_e_altura(filho: ReceitaNpc, a: ReceitaNpc, b: ReceitaNpc, perfil: PerfilDeBase) -> void:
	var idades: Idades = Idades.do_projeto()
	if not filho.travado(ReceitaNpc.TRAVA_DA_IDADE):
		var tabela := {}
		for pai: ReceitaNpc in [a, b]:
			var gera := idades.gera_de(idades.id_de(pai.idade))
			for id: String in gera:
				tabela[id] = tabela.get(id, 0.0) + float(gera[id]) * 0.5
		# Filho nunca é mais velho que o mais novo dos pais.
		var limite := mini(idades.ordem_de(a.idade), idades.ordem_de(b.idade))
		var ids := tabela.keys().filter(func(id: String) -> bool: return idades.ordem_de(id) <= limite)
		ids.sort_custom(func(x: String, y: String) -> bool: return idades.ordem_de(x) < idades.ordem_de(y))
		if not ids.is_empty():
			var escolhida: String = ids[Sorteador.Pesos.pela_fracao(Sorteador._numero_do_campo(filho.semente, "familia:idade"),
				ids.map(func(id: String) -> float: return tabela[id]))]
			filho.idade = "" if escolhida == Idades.ADULTO else escolhida
	if not filho.travado(ReceitaNpc.TRAVA_DA_ALTURA) and (a.altura != 1.0 or b.altura != 1.0):
		var ponto := lerpf(MEIO_TERMO_DE, MEIO_TERMO_ATE, Sorteador._numero_do_campo(filho.semente, "familia:altura") / 4294967296.0)
		var variacao := (Sorteador._numero_do_campo(filho.semente, "familia:altura_variacao") / 4294967296.0 * 2.0 - 1.0) * VARIACAO_DA_ALTURA
		var limites := perfil.limites_da_altura()
		filho.altura = snappedf(clampf(lerpf(a.altura, b.altura, ponto) + variacao, limites.x, limites.y), 0.01)


## Quatro números de 0 a 1: o jeito (um, outro ou meio-termo), o ponto do meio-termo, e a variação do brilho
## e da força da cor.
static func _sorteio_de_cor(rng: RandomNumberGenerator) -> Array[float]:
	return [rng.randf(), rng.randf(), rng.randf(), rng.randf()]


## Com a cor do alvo de cada pai (ou a que a textura da base dele já tem), escolhe um, o outro ou o meio.
## "alvo" é o que recebe a cor no filho; "de" é de onde vêm as cores nos pais (a sobrancelha usa as dela).
static func _herdar_cor(filho: ReceitaNpc, alvo: String, de: String, a: ReceitaNpc, b: ReceitaNpc,
		sorteio: Array[float], bases: Array[PerfilDeBase]) -> void:
	var cor_a: Variant = _cor_do_pai(a, alvo, de, bases)
	var cor_b: Variant = _cor_do_pai(b, alvo, de, bases)
	if cor_a == null and cor_b == null:
		filho.cores.erase(alvo)
		return
	var cor: Color
	if cor_a == null or cor_b == null:
		cor = cor_a if cor_b == null else cor_b
	elif sorteio[0] < 1.0 / 3.0:
		cor = cor_a
	elif sorteio[0] < 2.0 / 3.0:
		cor = cor_b
	else:
		var ponto := lerpf(MEIO_TERMO_DE, MEIO_TERMO_ATE, sorteio[1])
		cor = (cor_a as Color).lerp(cor_b, ponto)
	# Criança não herda o grisalho: fica com a cor que o sorteio infantil deu.
	if filho.e_crianca() and de == "cabelo" and cor.s < 0.12 and cor.v > 0.45:
		if alvo == "sobrancelha" and filho.cores.has("cabelo"):
			filho.cores[alvo] = filho.cores["cabelo"]
		return
	filho.cores[alvo] = _variar(cor, sorteio[2], sorteio[3])


## A cor que o pai tem neste alvo; se não tem, a da textura da base dele; se nem isso, null.
static func _cor_do_pai(pai: ReceitaNpc, alvo: String, de: String, bases: Array[PerfilDeBase]) -> Variant:
	if pai.cores.has(alvo):
		return pai.cores[alvo]
	# A sobrancelha sem cor própria acompanha o cabelo do pai, como no sorteio.
	if alvo != de and pai.cores.has(de):
		return pai.cores[de]
	for base: PerfilDeBase in bases:
		if base.id == pai.base and base.cor_da_textura.has(alvo):
			return base.cor_da_textura[alvo]
	return null


static func _variar(cor: Color, brilho: float, forca: float) -> Color:
	var v := clampf(cor.v + (brilho * 2.0 - 1.0) * VARIACAO_DO_BRILHO, 0.0, 1.0)
	var s := clampf(cor.s * (1.0 + (forca * 2.0 - 1.0) * VARIACAO_DA_FORCA), 0.0, 1.0)
	return Color.from_hsv(cor.h, s, v, cor.a)


## O penteado de um dos pais (o outro, se ele não tem). Fora da base do filho, ou fora do que cabe nele
## (criança só usa peça infantil), entra o mais parecido da base dele.
static func _herdar_penteado(filho: ReceitaNpc, a: ReceitaNpc, b: ReceitaNpc, sorteio: float,
		catalogo: CatalogoPecas, bases: Array[PerfilDeBase]) -> void:
	for pai: ReceitaNpc in ([a, b] if sorteio < 0.5 else [b, a]):
		var id: String = pai.pecas.get("cabelo", "")
		if id.is_empty():
			continue
		var escolhida := _penteado_para(filho, pai, id, catalogo, bases)
		if not escolhida.is_empty():
			filho.pecas["cabelo"] = escolhida
			return


## O tipo de olho vem de um dos pais (os números são os mesmos nos dois sexos). A feição vem do pai da mesma base, metade das
## vezes. Só do catálogo em que a base ganhou os tipos de olho em diante, e cada coisa com o seu número: o resto não muda.
static func _herdar_rosto(filho: ReceitaNpc, a: ReceitaNpc, b: ReceitaNpc, catalogo: CatalogoPecas) -> void:
	var perfil := catalogo.perfil
	if perfil.encaixe_dos_olhos.is_empty() or filho.e_crianca() or not catalogo.tem_encaixe(perfil.encaixe_dos_olhos, filho.catalogo):
		return
	for encaixe: String in [perfil.encaixe_dos_olhos, perfil.encaixe_do_rosto]:
		var numero := Sorteador._numero_do_campo(filho.semente, "familia:" + encaixe)
		if filho.travado(encaixe) or (encaixe == perfil.encaixe_do_rosto and (numero >> 1) % 2 == 0):
			continue
		var servem := Sorteador.ids_do_sorteio(catalogo, encaixe, filho.catalogo)
		for pai: ReceitaNpc in ([a, b] if numero % 2 == 0 else [b, a]):
			var id: String = pai.pecas.get(encaixe, "")
			if encaixe == perfil.encaixe_dos_olhos:
				id = id.replace("_" + pai.sexo, "_" + filho.sexo)
			if servem.has(id):
				filho.pecas[encaixe] = id
				break


static func _penteado_para(filho: ReceitaNpc, pai: ReceitaNpc, id: String, catalogo: CatalogoPecas,
		bases: Array[PerfilDeBase]) -> String:
	var infantil := filho.e_crianca()
	if pai.base == filho.base and catalogo.peca(id) != null and catalogo.serve(id, infantil):
		return id
	# Peça que saiu do catálogo: vale a substituta de sempre.
	if pai.base == filho.base and catalogo.peca(id) == null:
		var substituta := catalogo.para_vestir("cabelo", id, infantil)
		if substituta != null and catalogo.serve(substituta.id, infantil):
			return substituta.id
	var fora_de := PackedStringArray()
	for base: PerfilDeBase in bases:
		if base.id == pai.base:
			fora_de = base.fora_do_sorteio
	var candidatas: Array[String] = []
	var fora_para := catalogo.perfil.fora_do_sorteio
	for outra: String in catalogo.ids_da_versao("cabelo", filho.catalogo):
		if catalogo.peca(outra) != null and catalogo.serve(outra, infantil) and not catalogo.aposentada(outra, filho.catalogo):
			candidatas.append(outra)
	return catalogo.versoes.parecida_em_outra_base(pai.base, id, catalogo.perfil.id, candidatas, fora_de, fora_para)


## Os nomes de forma que algum dos pais tem, em ordem fixa.
static func _nomes_de_forma(a: ReceitaNpc, b: ReceitaNpc) -> Array[String]:
	var nomes: Array[String] = []
	for pai: ReceitaNpc in [a, b]:
		for nome: String in pai.formas:
			if not nomes.has(nome):
				nomes.append(nome)
	nomes.sort()
	return nomes


## Cada forma vem de um pai, do outro ou do meio, de -1 a 1. Forma que só um dos pais tem vem dele: nada é
## inventado para quem não tem.
static func _herdar_formas(filho: ReceitaNpc, a: ReceitaNpc, b: ReceitaNpc, sorteios: Dictionary) -> void:
	for nome: String in sorteios:
		if filho.travado("forma:" + nome):
			continue
		var s: Array[float] = sorteios[nome]
		var valor: float
		if a.formas.has(nome) and b.formas.has(nome):
			if s[0] < 1.0 / 3.0:
				valor = a.formas[nome]
			elif s[0] < 2.0 / 3.0:
				valor = b.formas[nome]
			else:
				valor = lerpf(a.formas[nome], b.formas[nome], lerpf(MEIO_TERMO_DE, MEIO_TERMO_ATE, s[1]))
		else:
			valor = a.formas[nome] if a.formas.has(nome) else b.formas[nome]
		filho.formas[nome] = clampf(valor + (s[2] * 2.0 - 1.0) * VARIACAO_DA_FORMA, -1.0, 1.0)


## Sobrenome: o que vem depois do primeiro nome de um dos pais (o outro, se o primeiro não tem).
static func _dar_sobrenome(filho: ReceitaNpc, a: ReceitaNpc, b: ReceitaNpc, sorteio: float) -> void:
	var primeiro := a if sorteio < 0.5 else b
	var segundo := b if sorteio < 0.5 else a
	var sobrenome := sobrenome_de(primeiro)
	if sobrenome.is_empty():
		sobrenome = sobrenome_de(segundo)
	var nome: String = filho.ficha.get("nome", "")
	if not sobrenome.is_empty() and not nome.is_empty():
		filho.ficha["nome"] = "%s %s" % [nome.split(" ", false)[0], sobrenome]


## "Maria da Silva" -> "da Silva". Nome de uma palavra só não tem sobrenome.
static func sobrenome_de(receita: ReceitaNpc) -> String:
	var palavras := str(receita.ficha.get("nome", "")).strip_edges().split(" ", false)
	return " ".join(palavras.slice(1)) if palavras.size() > 1 else ""


## O filho usa os módulos que os pais usam (vazios) e, onde o módulo tem o campo "familia", ganha o laço.
static func _herdar_modulos(filho: ReceitaNpc, a: ReceitaNpc, b: ReceitaNpc, definicoes: Array) -> void:
	for pai: ReceitaNpc in [a, b]:
		for id: String in pai.modulos:
			var m: Variant = pai.modulos[id]
			if not filho.modulos.has(id) and m is Dictionary and m.get("campos", {}) is Dictionary:
				filho.modulos[id] = {"versao": m["versao"] if m.get("versao") is int else 1, "campos": {}}
	var texto := laco(filho, a, b)
	if texto.is_empty():
		return
	for definicao: DefinicaoModulo in definicoes:
		var campo := definicao.campo(CAMPO_FAMILIA)
		if filho.modulos.has(definicao.id) and not campo.is_empty() and campo["tipo"] in ["texto", "texto_longo"] \
				and ValoresModulos.situacao(filho.modulos, definicao.id, definicao) == "ok":
			ValoresModulos.definir(filho.modulos, definicao, CAMPO_FAMILIA, texto)


## "Filho de Ana e Beto" / "Filha de ...": o laço de família em texto.
static func laco(filho: ReceitaNpc, a: ReceitaNpc, b: ReceitaNpc) -> String:
	var nomes: Array[String] = []
	for pai: ReceitaNpc in [a, b]:
		var nome := str(pai.ficha.get("nome", "")).strip_edges()
		if not nome.is_empty() and not nomes.has(nome):
			nomes.append(nome)
	if nomes.is_empty():
		return ""
	return "%s de %s" % ["Filha" if filho.sexo == "f" else "Filho", " e ".join(PackedStringArray(nomes))]
