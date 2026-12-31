@tool
extends RefCounted
## Transforma o que nucleo/pedido.gd leu em receitas, usando o sorteio de sempre (nucleo/lote.gd): **não há outro sorteio**.
##
##  - Grupo simples ("12 camponeses"): um pedido de lote, com perfil, sexo, idade e região.
##  - Grupo por descrição ("uma mulher alta e gorda, de cabelo ruivo"): para cada NPC monta um modelo (as travas de forma,
##    altura, cor, cabelo, roupa e itens) e deixa o lote sortear o resto, como no resto do plugin.
##
## Evitar parecidos: o lote compara cada NPC novo com os que já existem na cidade (arquivo da cidade, nucleo/cidade.gd) e com os
## do próprio pedido (nucleo/parecido.gd). Quando não dá para evitar, o NPC sai mesmo assim e o resultado avisa.
##
## Nada aqui grava arquivo: `gravar()` faz isso, e só quando quem chama pede.

const Lote := preload("lote.gd")
const Parecido := preload("parecido.gd")
const ReceitaNpc := preload("receita_npc.gd")
const Vocabulario := preload("vocabulario.gd")
const Cidade := preload("cidade.gd")
const ValoresModulos := preload("valores_modulos.gd")
const PerfilDeBase := preload("perfil_de_base.gd")
const PerfilDeSorteio := preload("perfil_de_sorteio.gd")
const CatalogoPecas := preload("catalogo_pecas.gd")
const TravaCrianca := preload("trava_crianca.gd")
const Sorteador := preload("sorteador.gd")
const Dados := preload("dados.gd")
const Desenhos := preload("desenhos.gd")

## Os NPCs prontos (ainda não gravados), na ordem do pedido.
var receitas: Array[ReceitaNpc] = []
## Uma linha por NPC, para mostrar: {"grupo", "nome", "sexo", "perfil", "classe", "idade", "cabelo", "cor_cabelo", "pele", "roupa",
## "altura", "corpo", "rosto", "itens", "etiquetas", "trajes", "id", "receita"}.
var resumos: Array[Dictionary] = []
var avisos: PackedStringArray = []
## NPCs que ficaram parecidos com outro porque não havia peça nem cor para evitar.
var parecidos_inevitaveis: Array[Dictionary] = []
## Grupos que saíram com menos NPCs do que se pediu: {"grupo", "pedidos", "feitos", "motivo"}.
var incompletos: Array[Dictionary] = []
var erro := ""
## A semente que valeu (a do pedido, ou a que foi sorteada).
var semente_usada := 0
var semente_sorteada := false

var cidade: Cidade = null
var lote: Lote
var _voc: Vocabulario
var _itens_vistos: Dictionary = {}
var _gi_atual := 0
var _ordem_no_grupo := 0


func _init(vocabulario: Vocabulario, pasta_personagens: String = "") -> void:
	_voc = vocabulario
	lote = Lote.new(pasta_personagens)


## Gera as receitas de todos os grupos. `opcoes`: {"semente" (-1 = sortear), "limite" (parecido; 0 = não evitar), "cidade" (o objeto
## de nucleo/cidade.gd, ou null)}. Devolve false se o pedido todo não pôde ser feito (veja `erro`).
func gerar(analise: Dictionary, opcoes: Dictionary = {}) -> bool:
	receitas.clear()
	resumos.clear()
	avisos = PackedStringArray()
	parecidos_inevitaveis.clear()
	incompletos.clear()
	erro = ""
	_itens_vistos = {}
	var semente := int(opcoes.get("semente", -1))
	if semente < 0:
		semente = int(analise.get("semente", -1))
	semente_sorteada = semente < 0
	if semente_sorteada:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		semente = rng.randi() % 1000000
	semente_usada = clampi(semente, 0, Sorteador.SEMENTE_MAXIMA)
	cidade = opcoes.get("cidade", null) as Cidade
	var limite := int(opcoes.get("limite", Parecido.LIMITE_PADRAO))
	if limite > 0:
		var conhecidos: Array[Dictionary] = []
		if cidade != null:
			conhecidos = cidade.tracos()
		lote.conhecer(conhecidos, limite)
	if not analise.get("ok", false) or not analise.get("recusa", "").is_empty():
		erro = "o pedido não foi aceito: %s" % analise.get("recusa", analise.get("erro", ""))
		return false
	var grupos: Array = analise.get("grupos", [])
	for gi: int in grupos.size():
		var g: Dictionary = grupos[gi]
		_grupo(g, gi)
	for sem: Dictionary in lote.sem_jeito:
		parecidos_inevitaveis.append(sem)
		avisos.append("não deu para evitar que «%s» fique parecido com «%s» (iguais: %s): faltam peças ou cores para variar mais" % [
			sem["nome"], sem["com"], ", ".join(sem["quais"])])
	if receitas.is_empty():
		erro = "nenhum NPC saiu: %s" % "; ".join(PackedStringArray(incompletos.map(func(i: Dictionary) -> String: return "«%s»: %s" % [i["grupo"], i["motivo"]])))
		return false
	return true


## Grava as receitas na pasta e põe os NPCs na cidade. Devolve {"caminhos", "erro"}.
func gravar(pasta_receitas: String) -> Dictionary:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(pasta_receitas))
	var saida := Lote.salvar(receitas, pasta_receitas)
	if not saida["erro"].is_empty():
		return saida
	for i: int in receitas.size():
		resumos[i]["id"] = receitas[i].id
		resumos[i]["receita"] = saida["caminhos"][i]
		if cidade != null:
			cidade.acrescentar(receitas[i], saida["caminhos"][i])
	if cidade != null:
		var err: Error = cidade.salvar()
		if err != OK:
			saida["erro"] = "as receitas foram gravadas, mas não consegui gravar a cidade %s: %s" % [cidade.caminho(), error_string(err)]
	return saida


# --- Um grupo ---

func _grupo(g: Dictionary, gi: int) -> void:
	var rotulo: String = g["texto"]
	_gi_atual = gi
	_ordem_no_grupo = 0
	var semente_do_grupo := _semente_do_grupo(gi)
	var desloca: int = semente_do_grupo % 7
	var quantidade: int = g["quantidade"]
	if g["idade"] == TravaCrianca.IDADE and g["descritivo"] and g["origem"] != "frase":
		# Já foi recusado antes: isto é só uma cinta de segurança.
		erro = "criança não entra em pedido por descrição"
		return
	var perfis := _perfis_do_grupo(g)
	if not perfis["erro"].is_empty():
		incompletos.append({"grupo": rotulo, "pedidos": quantidade, "feitos": 0, "motivo": perfis["erro"]})
		return
	for aviso: String in perfis["avisos"]:
		avisos.append("«%s»: %s" % [rotulo, aviso])
	var lista: Array = perfis["lista"]
	var simples: bool = not g["descritivo"] and lista.size() <= 1 and g["pecas_ids"].is_empty() and g["trajes"].is_empty() \
		and g["nome"].is_empty() and g["profissao"].is_empty() and g["frase"].is_empty() and g["etiquetas_livres"].is_empty()
	var antes := receitas.size()
	if simples:
		_grupo_simples(g, gi, semente_do_grupo, lista[0] if not lista.is_empty() else null)
	else:
		for i: int in quantidade:
			if not _um(g, gi, i, semente_do_grupo, desloca, lista):
				break
	var feitos := receitas.size() - antes
	if feitos < quantidade and not incompletos.any(func(inc: Dictionary) -> bool: return inc["grupo"] == rotulo):
		incompletos.append({"grupo": rotulo, "pedidos": quantidade, "feitos": feitos,
			"motivo": lote.erro if not lote.erro.is_empty() else "não achei mais NPCs diferentes com isso"})
	if feitos < quantidade and feitos > 0:
		avisos.append("«%s»: pediu %d, saíram %d (%s)" % [rotulo, quantidade, feitos, incompletos.back()["motivo"] if not incompletos.is_empty() else ""])


func _semente_do_grupo(gi: int) -> int:
	return ("%d g%d" % [semente_usada, gi]).md5_buffer().decode_u32(0)


## Os perfis que o grupo pode ter: {"lista", "erro", "avisos"}. Lista vazia = sem perfil (livre). Perfil com várias classes e nenhuma
## pedida: todas entram, em rodízio.
func _perfis_do_grupo(g: Dictionary) -> Dictionary:
	var saida := {"lista": [], "erro": "", "avisos": []}
	if g["perfil"].is_empty():
		return saida
	var exato := lote.perfil_de_sorteio(g["perfil"], g["classe"])
	if exato != null:
		saida["lista"] = [exato]
		return saida
	var mesmos: Array = lote.perfis.filter(func(p: PerfilDeSorteio) -> bool: return p.id == g["perfil"] and (g["classe"].is_empty() or p.classe == g["classe"]))
	if mesmos.is_empty():
		saida["erro"] = "não conheço o perfil «%s»" % " ".join([g["perfil"], g["classe"]]).strip_edges()
		return saida
	saida["lista"] = mesmos
	saida["avisos"].append("o perfil %s tem várias classes (%s) e nenhuma foi pedida: saem todas, em rodízio" % [
		g["perfil"], ", ".join(PackedStringArray(mesmos.map(func(p: PerfilDeSorteio) -> String: return p.classe)))])
	return saida


func _grupo_simples(g: Dictionary, gi: int, semente_do_grupo: int, perfil: PerfilDeSorteio) -> void:
	var pedido := {"quantidade": g["quantidade"], "semente": semente_do_grupo, "sexo": g["sexo"],
		"perfil": perfil.id if perfil != null else "", "classe": perfil.classe if perfil != null else "",
		"regiao": g["regiao"], "idade": _idade_do_lote(g), "etiquetas": g["etiquetas"]}
	if not lote.iniciar(pedido):
		incompletos.append({"grupo": g["texto"], "pedidos": g["quantidade"], "feitos": 0, "motivo": lote.erro})
		return
	var npc := lote.proximo()
	while npc != null:
		_acabar(npc, g)
		npc = lote.proximo()


## Um NPC de um grupo por descrição (ou de um perfil com várias classes). Devolve false se o lote não conseguiu.
func _um(g: Dictionary, gi: int, i: int, semente_do_grupo: int, desloca: int, perfis: Array) -> bool:
	var sexo: String = g["sexo"]
	if sexo.is_empty():
		sexo = "f" if (semente_do_grupo / 7 + i) % 2 == 0 else "m"
	var perfil: PerfilDeSorteio = perfis[(i + desloca) % perfis.size()] if not perfis.is_empty() else null
	var modelo: ReceitaNpc = null
	var base := _base_do_sexo(sexo)
	if base == null:
		incompletos.append({"grupo": g["texto"], "pedidos": g["quantidade"], "feitos": i, "motivo": "não há base de sexo %s com peças instaladas" % sexo})
		return false
	if g["descritivo"] or not g["pecas_ids"].is_empty():
		modelo = _modelo(g, base, i, desloca)
	var pedido := {"quantidade": 1, "semente": ("%d n%d" % [semente_do_grupo, i]).md5_buffer().decode_u32(0), "sexo": sexo,
		"perfil": perfil.id if perfil != null else "", "classe": perfil.classe if perfil != null else "",
		"regiao": g["regiao"], "idade": _idade_do_lote(g), "etiquetas": g["etiquetas"], "modelo": modelo}
	if not lote.iniciar(pedido):
		incompletos.append({"grupo": g["texto"], "pedidos": g["quantidade"], "feitos": i, "motivo": lote.erro})
		return false
	var npc := lote.proximo()
	if npc == null:
		return false
	_acabar(npc, g)
	return true


## "jovem", "adulto" ou "velho" valem como trava; "crianca" só vem do pedido simples. Vazio: o sorteio escolhe entre os adultos.
func _idade_do_lote(g: Dictionary) -> String:
	# Cabelo de cor pedida e idade não dita: adulto, porque o sorteio podia sortear velho, e o velho tem o cabelo grisalho.
	if g["idade"].is_empty() and g["cores"].has("cabelo") and g["descritivo"]:
		_aviso(g, "a idade não foi dita e o cabelo tem cor pedida: saiu adulto (velho teria cabelo grisalho)")
		return "adulto"
	return g["idade"]


func _base_do_sexo(sexo: String) -> PerfilDeBase:
	for base: PerfilDeBase in lote.bases:
		if base.sexo == sexo and lote.catalogo(base).erro.is_empty():
			return base
	return null


# --- O modelo da descrição ---

## A receita com as travas do que se descreveu. O lote sorteia o resto.
func _modelo(g: Dictionary, base: PerfilDeBase, i: int, desloca: int) -> ReceitaNpc:
	var m := ReceitaNpc.new()
	m.usar_base(base)
	var cat := lote.catalogo(base)
	_corpo(g, m, base)
	_altura(g, m, base)
	_cores(g, m, base)
	_cabelo(g, m, cat, base, i, desloca)
	_roupa(g, m, cat, base, i, desloca)
	_pecas_diretas(g, m, cat, base)
	_itens(g, m)
	return m


func _aviso(g: Dictionary, texto: String) -> void:
	var completo := "«%s»: %s" % [g["texto"], texto]
	if not avisos.has(completo):
		avisos.append(completo)


## Formas do corpo e do rosto: cada controle é um nível de -1 a 1 (ou um valor direto) e vira número dentro do mínimo e do máximo.
func _corpo(g: Dictionary, m: ReceitaNpc, base: PerfilDeBase) -> void:
	var niveis: Dictionary = {}
	var diretos: Dictionary = {}
	var partes := _voc.mapa("partes")
	for c: Dictionary in g["controles"]:
		if c.has("valor"):
			diretos[c["forma"]] = float(c["valor"])
			continue
		var forma := ""
		var nivel: float = c["nivel"]
		if c.has("parte"):
			var def: Dictionary = partes.get(c["parte"], {})
			forma = _primeira_que_existe(base, def.get("formas", {}).get(base.sexo, ""))
			nivel *= float(def.get("sinal", 1))
		else:
			forma = c["forma"]
		if forma.is_empty():
			_aviso(g, "«%s» não existe nesta base" % c.get("parte", "?"))
			continue
		niveis[forma] = clampf(float(niveis.get(forma, 0.0)) + nivel, -1.0, 1.0)
	for forma: String in niveis:
		if not _existe_forma(base, forma):
			_aviso(g, "a base %s não tem a forma «%s»: ignorei" % [base.id, forma])
			continue
		var lim := _limites(base, forma)
		var valor: float = niveis[forma] * (lim.y if niveis[forma] > 0.0 else absf(lim.x))
		m.formas[forma] = snappedf(clampf(valor, lim.x, lim.y), 0.01)
		m.travar(ReceitaNpc.trava_de_forma(forma), true)
	for forma: String in diretos:
		if not _existe_forma(base, forma):
			_aviso(g, "a base %s não tem a forma «%s»: ignorei" % [base.id, forma])
			continue
		var lim := _limites(base, forma)
		var pedido: float = diretos[forma]
		var valor := clampf(pedido, lim.x, lim.y)
		if not is_equal_approx(valor, pedido):
			_aviso(g, "forma %s: %s fica fora do que a base aceita (%s a %s); usei %s" % [forma, pedido, lim.x, lim.y, valor])
		m.formas[forma] = snappedf(valor, 0.01)
		m.travar(ReceitaNpc.trava_de_forma(forma), true)


## A forma de uma parte do corpo pode ser uma lista: vale a primeira que a base tem.
func _primeira_que_existe(base: PerfilDeBase, formas: Variant) -> String:
	if not formas is Array:
		return str(formas)
	for forma: Variant in formas:
		if _existe_forma(base, str(forma)):
			return str(forma)
	return ""


func _existe_forma(base: PerfilDeBase, forma: String) -> bool:
	return base.formas.has(forma) or base.conjuntos.has(forma)


func _limites(base: PerfilDeBase, forma: String) -> Vector2:
	return base.limites_do_conjunto(forma) if base.conjuntos.has(forma) else base.limites_da_forma(forma)


func _altura(g: Dictionary, m: ReceitaNpc, base: PerfilDeBase) -> void:
	var lim := base.limites_da_altura()
	var escala := 1.0
	if g["altura_m"] > 0.0:
		var referencia := base.altura_m if base.altura_m > 0.0 else float(_voc.mapa("altura_de_referencia_m").get(base.sexo, 1.7))
		escala = float(g["altura_m"]) / referencia
		var presa := clampf(escala, lim.x, lim.y)
		if not is_equal_approx(presa, escala):
			_aviso(g, "%s m passa do que esta base aceita (de %.2f a %.2f m para %s); usei %.2f m" % [
				g["altura_m"], lim.x * referencia, lim.y * referencia, "mulher" if base.sexo == "f" else "homem", presa * referencia])
		escala = presa
	elif g["altura"] != null:
		var nivel: float = g["altura"]
		escala = 1.0 + nivel * ((lim.y - 1.0) if nivel > 0.0 else (1.0 - lim.x))
	else:
		return
	m.altura = snappedf(clampf(escala, ReceitaNpc.ALTURA_MINIMA, ReceitaNpc.ALTURA_MAXIMA), 0.01)
	m.travar(ReceitaNpc.TRAVA_DA_ALTURA, true)


func _cores(g: Dictionary, m: ReceitaNpc, base: PerfilDeBase) -> void:
	var cores: Dictionary = g["cores"].duplicate()
	if base.pintura == "direta":
		cores.erase("roupa")
		for alvo: String in g["cores_do_pano"]:
			cores[alvo] = g["cores_do_pano"][alvo]["hex"]
	else:
		for alvo: String in g["cores_do_pano"]:
			var texto: String = g["cores_do_pano"][alvo]["texto"]
			if alvo == "couro":
				_aviso(g, "«%s»: a cor é uma só para toda a roupa e o calçado; não dá para pintar só o calçado" % texto)
			elif g["cores_do_pano"][alvo].has("trocou"):
				_aviso(g, "a cor da roupa é uma só: valeu a última («%s»)" % texto)
	for alvo: String in cores:
		if not base.alvos_de_cor.has(alvo):
			_aviso(g, "esta base não pinta «%s»: ignorei" % alvo)
			continue
		var cor := Color.html(cores[alvo])
		if alvo == "pele":
			var paleta: PackedColorArray = base.paletas.get("pele", PackedColorArray())
			if not paleta.is_empty():
				var melhor := paleta[0]
				for tom: Color in paleta:
					if _distancia(tom, cor) < _distancia(melhor, cor):
						melhor = tom
				if _distancia(melhor, cor) > 0.02:
					_aviso(g, "pele: usei o tom mais próximo da paleta da base (#%s)" % melhor.to_html(false))
				cor = melhor
		m.cores[alvo] = cor
		m.travar(ReceitaNpc.trava_de_cor(alvo), true)
		if alvo == "cabelo" and base.alvos_de_cor.has("sobrancelha") and not g["cores"].has("sobrancelha"):
			m.cores["sobrancelha"] = cor
			m.travar(ReceitaNpc.trava_de_cor("sobrancelha"), true)


static func _distancia(a: Color, b: Color) -> float:
	return (a.r - b.r) * (a.r - b.r) + (a.g - b.g) * (a.g - b.g) + (a.b - b.b) * (a.b - b.b)


## As peças do encaixe que servem para adulto e estão instaladas.
func _do_encaixe(cat: CatalogoPecas, encaixe: String) -> Array[String]:
	var ids: Array[String] = []
	for p: CatalogoPecas.Peca in cat.do_encaixe(encaixe):
		if cat.serve(p.id, false) and not cat.aposentada(p.id, 0):
			ids.append(p.id)
	ids.sort()
	return ids


func _cabelo(g: Dictionary, m: ReceitaNpc, cat: CatalogoPecas, base: PerfilDeBase, i: int, desloca: int) -> void:
	if g["pecas_ids"].has("cabelo"):
		return
	if g["careca"] or _so_raspando(g, cat):
		m.travar("cabelo", true)
		return
	if not base.pecas_fixas.is_empty():
		_cabelo_mais_proximo(g, m, cat, base, i, desloca)
		return
	var estilos: Array = g["estilos_cabelo"]
	if estilos.is_empty():
		return
	var tags := _voc.tags_de_pecas("cabelos")
	var pontos: Dictionary = {}
	var melhor := 0
	for id: String in _do_encaixe(cat, "cabelo"):
		var tem: Array = tags.get(id, [])
		var n := 0
		for estilo: Variant in estilos:
			n += int(tem.has(estilo))
		pontos[id] = n
		melhor = maxi(melhor, n)
	if melhor == 0:
		_aviso(g, "não tenho cabelo «%s» nesta base; o cabelo saiu do sorteio. Cabelos que existem: %s" % [
			" ".join(PackedStringArray(estilos)), _estilos_que_existem(tags, cat)])
		return
	var candidatos: Array[String] = []
	for id: String in pontos:
		if pontos[id] == melhor:
			candidatos.append(id)
	candidatos.sort()
	if melhor < estilos.size():
		_aviso(g, "nenhum cabelo tem tudo de «%s»; usei o que tem mais (%s)" % [" ".join(PackedStringArray(estilos)), ", ".join(PackedStringArray(tags.get(candidatos[0], [])))])
	m.pecas["cabelo"] = candidatos[(i + desloca) % candidatos.size()]
	m.travar("cabelo", true)


## Pediram cabelo raspado e a base não tem um: careca é mais perto do que qualquer cabelo curto.
func _so_raspando(g: Dictionary, cat: CatalogoPecas) -> bool:
	var tags := _voc.tags_de_pecas("cabelos")
	for estilo: Variant in _voc.mapa("cabelos").get("sem_peca_vira_careca", []):
		if g["estilos_cabelo"].has(estilo) and not _do_encaixe(cat, "cabelo").any(func(id: String) -> bool: return Array(tags.get(id, [])).has(estilo)):
			return true
	return false


## Base que ainda tem poucas peças: pedido que ela não atende por inteiro usa a mais próxima e diz qual. O comprimento pesa mais que o
## resto (quem pediu "comprido e cacheado" estranha mais um cabelo curto do que um liso).
func _cabelo_mais_proximo(g: Dictionary, m: ReceitaNpc, cat: CatalogoPecas, base: PerfilDeBase, i: int, desloca: int) -> void:
	var estilos: Array = g["estilos_cabelo"]
	if estilos.is_empty():
		return
	var tags := _voc.tags_de_pecas("cabelos")
	var parecidos: Dictionary = _voc.mapa("cabelos").get("comprimentos", {})
	var medida := INF
	for estilo: Variant in estilos:
		if parecidos.has(estilo):
			medida = float(parecidos[estilo])
			break
	var candidatos: Array[String] = []
	var melhor := -INF
	for id: String in _do_encaixe(cat, base.encaixe_do_cabelo):
		var tem: Array = tags.get(id, [])
		var nota := 0.0
		for estilo: Variant in estilos:
			nota += float(tem.has(estilo) and not parecidos.has(estilo))
		if is_finite(medida):
			for tag: Variant in tem:
				if parecidos.has(tag):
					nota -= 10.0 * absf(float(parecidos[tag]) - medida)
		if nota > melhor + 0.001:
			candidatos.clear()
			melhor = nota
		if nota >= melhor - 0.001:
			candidatos.append(id)
	if candidatos.is_empty():
		_aviso(g, "não há cabelo instalado nesta base")
		return
	candidatos.sort()
	var escolhido := candidatos[(i + desloca) % candidatos.size()]
	var falta := PackedStringArray()
	for estilo: Variant in estilos:
		if not Array(tags.get(escolhido, [])).has(estilo):
			falta.append(str(estilo))
	if not falta.is_empty():
		_aviso(g, "ainda não tenho cabelo «%s» nesta base; usei o mais próximo: %s (%s)" % [
			" ".join(falta), escolhido, ", ".join(PackedStringArray(tags.get(escolhido, [])))])
	m.pecas[base.encaixe_do_cabelo] = escolhido
	m.travar(base.encaixe_do_cabelo, true)


func _estilos_que_existem(tags: Dictionary, cat: CatalogoPecas) -> String:
	var vistos := PackedStringArray()
	for id: String in _do_encaixe(cat, "cabelo"):
		for t: Variant in tags.get(id, []):
			if not vistos.has(str(t)):
				vistos.append(str(t))
	return ", ".join(vistos)


func _roupa(g: Dictionary, m: ReceitaNpc, cat: CatalogoPecas, base: PerfilDeBase, i: int, desloca: int) -> void:
	var tags := _voc.tags_de_pecas("roupas")
	for pedido: Dictionary in g["roupa"]:
		var encaixe: String = pedido["encaixe"]
		if not base.pecas_fixas.is_empty():
			_roupa_mais_proxima(g, m, cat, base, pedido, i, desloca)
			continue
		if not base.encaixes.has(encaixe):
			_aviso(g, "esta base não tem o encaixe «%s» (para «%s»)" % [encaixe, pedido["texto"]])
			continue
		var candidatas: Array[String] = []
		for id: String in _do_encaixe(cat, encaixe):
			if pedido["tag"].is_empty() or Array(tags.get(id, [])).has(pedido["tag"]):
				candidatas.append(id)
		if candidatas.is_empty():
			_aviso(g, "não tenho «%s» nesta base (%s que existem: %s); a roupa saiu do sorteio" % [pedido["texto"], encaixe, _tags_do_encaixe(tags, cat, encaixe)])
			continue
		var escolhida := candidatas[(i + desloca) % candidatas.size()]
		var tinha := m.pecas.size()
		m.vestir(encaixe, escolhida, base)
		m.travar(encaixe, true)
		if m.pecas.size() < tinha + 1 and not m.pecas.is_empty():
			_aviso(g, "«%s» não combina com outra peça pedida: ficou a última" % pedido["texto"])


## O mesmo, para a roupa: serve a peça com aquele nome em qualquer encaixe (a saia da nossa roupa de vila vem com a parte de cima);
## sem nenhuma, a do mesmo lugar do corpo, com aviso. A mais próxima é uma escolha automática, como o sorteio: fica na roupa de
## morador (os trajes da base); o resto só entra por nome ou por id. Nome sem tag ("vestido") é qualquer roupa de morador dele.
func _roupa_mais_proxima(g: Dictionary, m: ReceitaNpc, cat: CatalogoPecas, base: PerfilDeBase, pedido: Dictionary, i: int, desloca: int) -> void:
	var tags := _voc.tags_de_pecas("roupas")
	var ids: Array[String] = []
	var livres := func(encaixe: String) -> Array[String]:
		var do_morador := Sorteador.pecas_dos_trajes_da_base(cat, encaixe)
		return _do_encaixe(cat, encaixe).filter(func(id: String) -> bool:
			if base.fora_do_sorteio.has(id):
				return false
			# O que se sorteia em todo traje (cabelo, calçado) não precisa estar escrito num.
			return do_morador.has(id) or (do_morador.is_empty() and base.sempre.has(encaixe)))
	var lugar: String = pedido["encaixe"]
	if not base.encaixes.has(lugar) or livres.call(lugar).is_empty():
		lugar = base.trajes[0]["encaixes"][0] if not base.trajes.is_empty() else base.encaixes[0]
	for encaixe: String in base.encaixes:
		for id: String in _do_encaixe(cat, encaixe):
			if not pedido["tag"].is_empty() and Array(tags.get(id, [])).has(pedido["tag"]):
				ids.append(id)
	var tem := not ids.is_empty()
	if not tem:
		ids = livres.call(lugar)
		tem = pedido["tag"].is_empty() and lugar == pedido["encaixe"] and not ids.is_empty()
	if ids.is_empty():
		_aviso(g, "não há peça para «%s» instalada nesta base" % pedido["texto"])
		return
	var escolhida := ids[(i + desloca) % ids.size()]
	if not tem:
		_aviso(g, "ainda não tenho «%s» nesta base; usei o mais próximo: %s (%s)" % [
			pedido["texto"], escolhida, ", ".join(PackedStringArray(tags.get(escolhida, ["sem nome"])))])
	var encaixe_da_peca := cat.peca(escolhida).encaixe
	m.vestir(encaixe_da_peca, escolhida, base)
	m.travar(encaixe_da_peca, true)


func _tags_do_encaixe(tags: Dictionary, cat: CatalogoPecas, encaixe: String) -> String:
	var vistos := PackedStringArray()
	for id: String in _do_encaixe(cat, encaixe):
		for t: Variant in tags.get(id, []):
			if not vistos.has(str(t)):
				vistos.append(str(t))
	return ", ".join(vistos) if not vistos.is_empty() else "nenhuma com nome"


## Peças pedidas por id (JSON): "pecas": {"cabelo": "cabelo_f05"}.
func _pecas_diretas(g: Dictionary, m: ReceitaNpc, cat: CatalogoPecas, base: PerfilDeBase) -> void:
	for encaixe: String in g["pecas_ids"]:
		var id: String = g["pecas_ids"][encaixe]
		var p := cat.peca(id)
		if not base.encaixes.has(encaixe):
			_aviso(g, "peça «%s»: esta base não tem o encaixe «%s» (encaixes: %s)" % [id, encaixe, ", ".join(base.encaixes)])
		elif p == null or p.encaixe != encaixe or not cat.serve(id, false):
			var existem := _do_encaixe(cat, encaixe)
			_aviso(g, "peça «%s» não existe em «%s» nesta base; peças que existem: %s" % [id, encaixe, ", ".join(PackedStringArray(existem.slice(0, 12)))])
		else:
			m.vestir(encaixe, id, base)
			m.travar(encaixe, true)


func _itens(g: Dictionary, m: ReceitaNpc) -> void:
	var usados: Dictionary = {}
	for item: Dictionary in g["itens"]:
		var campo: String = item["campo"]
		if usados.has(campo):
			_aviso(g, "«%s» e «%s» pedem o mesmo lugar (%s): ficou o primeiro" % [usados[campo], item["id"], item["campo"]])
			continue
		var err := ValoresModulos.escrever(m.modulos, campo.get_slice("/", 0), campo.get_slice("/", 1), item["id"])
		if not err.is_empty():
			_aviso(g, "item «%s»: %s" % [item["id"], err])
			continue
		usados[campo] = item["id"]
		m.sorteados[campo] = item["id"]
		m.travar(ReceitaNpc.trava_de_item(campo), true)


# --- Depois do sorteio ---

## O que o sorteio não sabe: nome, ofício e frase pedidos, personalidade livre e trajes extras. Também anota o resumo.
func _acabar(npc: ReceitaNpc, g: Dictionary) -> void:
	if not g["nome"].is_empty() and _ordem_no_grupo == 0:
		npc.ficha["nome"] = g["nome"]
		npc.travar(ReceitaNpc.trava_de_ficha("nome"), true)
	if not g["profissao"].is_empty():
		npc.ficha["profissao"] = g["profissao"]
		npc.travar(ReceitaNpc.trava_de_ficha("profissao"), true)
	if not g["frase"].is_empty():
		npc.ficha["frase"] = g["frase"]
		npc.travar(ReceitaNpc.trava_de_ficha("frase"), true)
	for livre: String in g["etiquetas_livres"]:
		npc.por_etiqueta(livre)
	_trajes(npc, g)
	_desenhos(npc, g)
	if npc.e_crianca() and g["descritivo"]:
		avisos.append("«%s»: o lote devolveu uma criança num pedido por descrição; descartei" % g["texto"])
		return
	_ordem_no_grupo += 1
	receitas.append(npc)
	resumos.append(_resumo(npc, g))


## Barba, rugas, maquiagem, sardas e pintas pedidas. O desenho pedido tira o do mesmo tipo que o sorteio pôs, e "sem barba" só tira.
func _desenhos(npc: ReceitaNpc, g: Dictionary) -> void:
	if (g["desenhos"].is_empty() and g["sem_desenhos"].is_empty()) or npc.e_crianca():
		return
	var desenhos: Desenhos = Desenhos.do_projeto()
	var base := _base_do_sexo(npc.sexo)
	var lugares: Dictionary = base.dados_das_camadas().get("lugares", {}) if base != null else {}
	var tipos: Array = (g["desenhos"].keys() + g["sem_desenhos"]).map(func(id: String) -> String: return str(desenhos.desenho(id).get("tipo", "")))
	npc.decalques = npc.decalques.filter(func(c: Variant) -> bool:
		return not (c is Dictionary and c.get("sorteada", false) == true and tipos.has(str(desenhos.desenho(str(c.get("desenho", ""))).get("tipo", "")))))
	for id: String in g["desenhos"]:
		var d := desenhos.desenho(id)
		var cabem: Array = d.get("lugares", []).filter(func(l: String) -> bool: return lugares.has(l))
		if cabem.is_empty():
			_aviso(g, "esta base não tem onde pôr «%s»: ignorei" % str(d.get("nome", id)))
			continue
		npc.decalques.append({"desenho": id, "lugar": cabem[_ordem_no_grupo % cabem.size()]}.merged(g["desenhos"][id]))


func _trajes(npc: ReceitaNpc, g: Dictionary) -> void:
	if g["trajes"].is_empty():
		return
	var base := _base_do_sexo(npc.sexo)
	if base == null:
		return
	var cat := lote.catalogo(base)
	var extras := _voc.mapa("trajes_extras")
	for id: String in g["trajes"]:
		var def: Dictionary = extras.get(id, {})
		var por_encaixe: Dictionary = def.get("pecas", {}).get(npc.sexo, {})
		var pecas := {}
		for encaixe: String in por_encaixe:
			for peca_id: Variant in por_encaixe[encaixe]:
				var p := cat.peca(str(peca_id))
				if p != null and p.encaixe == encaixe and cat.serve(p.id, false):
					pecas[encaixe] = p.id
					break
		var cores: Dictionary = def.get("cores", {}).get(npc.sexo, {})
		if pecas.is_empty() and not base.pecas_fixas.is_empty() and not cores.is_empty():
			# A mesma roupa em outras cores, até haver peça de festa e de trabalho.
			for encaixe: String in npc.pecas:
				if not encaixe in [base.encaixe_do_cabelo, base.encaixe_do_rosto, base.encaixe_dos_olhos]:
					pecas[encaixe] = npc.pecas[encaixe]
			_aviso(g, "traje «%s»: ainda não há peça dele nesta base; usei a mesma roupa em outras cores" % id)
			npc.trajes[id] = {"nome": str(def.get("nome", id.capitalize())), "pecas": pecas, "cores": _uma_cor_de_cada(cores, npc.semente)}
			continue
		if pecas.is_empty():
			_aviso(g, "traje «%s»: as peças dele não estão instaladas nesta base; ficou sem" % id)
			continue
		npc.trajes[id] = {"nome": str(def.get("nome", id.capitalize())), "pecas": pecas}
		if not base.pecas_fixas.is_empty() and not cores.is_empty():
			npc.trajes[id]["cores"] = _uma_cor_de_cada(cores, npc.semente)


static func _uma_cor_de_cada(cores: Dictionary, semente: int) -> Dictionary:
	var saida := {}
	for alvo: String in cores:
		var opcoes: Array = cores[alvo]
		saida[alvo] = opcoes[posmod(semente, opcoes.size())]
	return saida


func _resumo(npc: ReceitaNpc, g: Dictionary) -> Dictionary:
	var t := Parecido.tracos(npc)
	var itens := PackedStringArray()
	var campos: Array = _voc.mapa("itens_campos").keys()
	campos.append(str(_voc.dados.get("item_campo_padrao", "")))
	for campo: String in campos:
		var valor: Variant = ValoresModulos.valor(npc.modulos, campo.get_slice("/", 0), campo.get_slice("/", 1))
		if valor is String and not valor.is_empty():
			itens.append(valor)
	return {
		"grupo": g["texto"], "grupo_indice": _gi_atual, "nome": t["nome"], "sexo": npc.sexo, "perfil": npc.perfil, "classe": npc.classe,
		"idade": npc.idade if not npc.idade.is_empty() else "adulto", "cabelo": t["cabelo"], "cor_cabelo": t["cor_cabelo"], "pele": t["pele"],
		"roupa": t["roupa"], "altura": t["altura"], "corpo": t["corpo"], "rosto": t["rosto"], "itens": Array(itens),
		"etiquetas": Array(npc.etiquetas), "trajes": npc.trajes.keys(), "profissao": str(npc.ficha.get("profissao", "")), "id": "", "receita": "",
	}
