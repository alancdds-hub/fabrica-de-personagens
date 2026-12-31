@tool
extends RefCounted
## Gera muitos NPCs de uma vez, ou variações vizinhas de um NPC. Só faz receitas: não precisa da aba,
## de tela nem de abrir modelo, e por isso serve também para a linha de comando.
##
##     var lote := Lote.new()
##     var guardas := lote.gerar({"quantidade": 12, "perfil": "guarda", "semente": 7})
##
## Mesmo pedido + mesma versão do catálogo = mesmo lote, e os 10 primeiros de um lote de 100 são o lote de 10.
## Cada receita sai com a própria semente: sorteá-la de novo na aba dá o mesmo NPC. O mesmo objeto não
## repete NPC entre uma chamada e outra ("12 camponeses e 2 guardas" são duas chamadas).
##
## Para não travar a tela, use iniciar() ou iniciar_variacoes() e depois proximo(), um de cada vez.

const Configuracao := preload("configuracao.gd")
const PerfilDeBase := preload("perfil_de_base.gd")
const PerfilDeSorteio := preload("perfil_de_sorteio.gd")
const Regiao := preload("regiao.gd")
const CatalogoPecas := preload("catalogo_pecas.gd")
const ReceitaNpc := preload("receita_npc.gd")
const Sorteador := preload("sorteador.gd")
const TravaCrianca := preload("trava_crianca.gd")
const Idades := preload("idades.gd")
const Familia := preload("familia.gd")
const BibliotecaModulos := preload("biblioteca_modulos.gd")
const Parecido := preload("parecido.gd")

const QUANTIDADE_MAXIMA := 1000
## Sementes tentadas para achar um NPC que ainda não saiu, antes de dar o lote por esgotado.
const TENTATIVAS := 300
## Cores que contam para dizer que dois NPCs são o mesmo. Só os olhos diferentes não bastam.
const CORES_QUE_DIFEREM: Array[String] = ["pele", "cabelo", "roupa"]
const SEM_CRIANCA_PROPRIA := "Falta a criança da base própria (gere com ferramentas/blender/propria/gerar.py --so infantil). Os pais são " + \
	"dela, então o filho criança não sai; peça filhos adultos."
## Quantas coisas uma variação muda, no máximo.
const MUDANCAS_POR_VARIACAO := 2

var bases: Array[PerfilDeBase] = []
var perfis: Array[PerfilDeSorteio] = []
var regioes: Array[Regiao] = []
## Quantos grupos iguais (de 6, nucleo/parecido.gd) fazem um NPC novo parecer um que já existe. 0 = não compara: o sorteio é o
## de sempre. Ligado, o sorteio tenta outra semente quando sai parecido, e só aceita um parecido quando não há mais como (veja
## sem_jeito).
var limite_de_parecido := 0
## Os traços dos que já existem (cidade, pedidos anteriores); cada NPC feito entra aqui sozinho.
var parecidos_com: Array[Dictionary] = []
## O que não deu para evitar por falta de peças e cores: {"nome", "com", "iguais", "quais"}.
var sem_jeito: Array[Dictionary] = []
## Por que o último iniciar() não deu certo.
var erro := ""

var _pasta_personagens: String
var _catalogos: Dictionary[String, CatalogoPecas] = {}
var _rng := RandomNumberGenerator.new()
## Assinatura de cada NPC que já saiu.
var _vistos: Dictionary[String, bool] = {}
## "sexo/nome" de cada nome que já saiu.
var _nomes: Dictionary[String, bool] = {}
var _pedidos := 0
var _feitos := 0
## Em lote: {sexos, perfil, regiao, modelo}. Em variações: {original, catalogo, perfil, regiao, opcoes}.
var _trabalho: Dictionary = {}


func _init(pasta_personagens: String = "") -> void:
	_pasta_personagens = Configuracao.pasta_personagens() if pasta_personagens.is_empty() else pasta_personagens
	bases = Configuracao.carregar_bases()
	perfis = Configuracao.carregar_perfis_de_sorteio()
	regioes = Configuracao.carregar_regioes()


## O lote inteiro de uma vez. Lista vazia se o pedido estiver errado (veja "erro").
func gerar(pedido: Dictionary) -> Array[ReceitaNpc]:
	var lista: Array[ReceitaNpc] = []
	if iniciar(pedido):
		for r: ReceitaNpc in _todos():
			lista.append(r)
	return lista


## Pedido: {"quantidade", "semente", "sexo" ("f", "m" ou "" = os dois, alternados), "perfil" e
## "classe" (vazios = livre), "regiao" (vazio = sem), "modelo" (receita cujas travas valem: as de cor
## para todos, as de peça só para a mesma base), "catalogo" (versão do catálogo; sem ele, a de hoje),
## "etiquetas" (lista de personalidade e fama, para todos: nucleo/etiquetas.gd), "idade" ("jovem", "adulto" ou "velho"
## para todos; "crianca" liga a trava de
## criança: sem perfil, só peça infantil; sem peça infantil no catálogo o pedido é recusado), "pais" (duas receitas: em vez de sortear do zero, cada NPC é um filho deles, como em
## nucleo/familia.gd; só a roupa, o perfil, a região, a ficha e as travas saem do sorteio normal),
## "definicoes" (os módulos que o projeto tem, para o laço de família; sem eles, os da pasta de módulos)}.
## Só "quantidade" é obrigatório.
func iniciar(pedido: Dictionary) -> bool:
	_trabalho = {}
	_feitos = 0
	_pedidos = 0
	erro = ""
	var id_perfil := str(pedido.get("perfil", ""))
	var classe := str(pedido.get("classe", ""))
	var perfil_npc := perfil_de_sorteio(id_perfil, classe)
	if perfil_npc == null and not id_perfil.is_empty():
		erro = "Não conheço o perfil \"%s\"" % " ".join([id_perfil, classe]).strip_edges()
		return false
	var id_regiao := str(pedido.get("regiao", ""))
	var regiao := regiao_de(id_regiao)
	if regiao == null and not id_regiao.is_empty():
		erro = "Não conheço a região \"%s\"" % id_regiao
		return false
	var modelo: ReceitaNpc = pedido.get("modelo")
	var sexo := str(pedido.get("sexo", ""))
	var idade := str(pedido.get("idade", ""))
	if idade == TravaCrianca.IDADE and not id_perfil.is_empty():
		erro = "Criança não usa perfil de sorteio"
		return false
	var pais: Array = pedido.get("pais", [])
	if not pais.is_empty():
		if pais.size() != 2 or not pais.all(func(pai: Variant) -> bool: return pai is ReceitaNpc):
			erro = "Para ter filhos preciso de dois pais"
			return false
		if pais.any(func(pai: ReceitaNpc) -> bool: return pai.e_crianca()):
			erro = "Criança não pode ser pai nem mãe"
			return false
		if idade == TravaCrianca.IDADE:
			for base: PerfilDeBase in bases:
				if base.entrega and pais.any(func(pai: ReceitaNpc) -> bool: return pai.base == base.id) and not catalogo(base).tem_infantis():
					erro = SEM_CRIANCA_PROPRIA
					return false
	var fonte := ""
	for base: PerfilDeBase in bases:
		if not pais.is_empty() and base.id == pais[0].base:
			fonte = base.fonte
	var versao_pedida := int(pedido.get("catalogo", 0))
	var sexos := {}  # sexo -> base
	for base: PerfilDeBase in bases:
		if not (sexo.is_empty() or base.sexo == sexo):
			continue
		if not catalogo(base).erro.is_empty():
			continue
		if idade == TravaCrianca.IDADE and not catalogo(base).tem_infantis():
			continue
		var do_modelo: bool = modelo != null and modelo.base == base.id
		# Num catálogo antigo, a base que ainda não existia não entra: o lote de antes continua igual.
		if not do_modelo and not catalogo(base).existia_na_versao(versao_pedida):
			continue
		# O mesmo para a criança: antes da roupa infantil da base própria, ela saía da do VRoid.
		if idade == TravaCrianca.IDADE and base.entrega and pais.is_empty() and not do_modelo \
				and versao_pedida > 0 and versao_pedida < base.infantil_desde_catalogo:
			continue
		# O filho é da mesma espécie de base dos pais, quando há.
		var da_familia: bool = not fonte.is_empty() and base.fonte == fonte and sexos.has(base.sexo) and sexos[base.sexo].fonte != fonte
		if not sexos.has(base.sexo) or do_modelo or da_familia:
			sexos[base.sexo] = base
	if sexos.is_empty():
		erro = TravaCrianca.EXPLICACAO if idade == TravaCrianca.IDADE else "Nenhuma base com peças para esse pedido"
		return false
	_rng.seed = clampi(int(pedido.get("semente", 0)), 0, Sorteador.SEMENTE_MAXIMA)
	_pedidos = clampi(int(pedido.get("quantidade", 0)), 0, QUANTIDADE_MAXIMA)
	var versao := int(pedido.get("catalogo", 0))
	var definicoes: Array = pedido.get("definicoes", [])
	if not pais.is_empty() and not pedido.has("definicoes"):
		definicoes = BibliotecaModulos.new().modulos()
	_trabalho = {"sexos": sexos.values(), "perfil": perfil_npc, "regiao": regiao, "modelo": modelo,
		"idade": idade, "etiquetas": pedido.get("etiquetas", []), "pais": pais, "definicoes": definicoes,
		"catalogo": versao if versao > 0 else catalogo(sexos.values()[0]).versoes.atual()}
	return true


## Variações vizinhas: cada uma muda uma ou duas coisas (cabelo, uma peça, cor do cabelo ou da roupa).
## Pele, olhos, ficha, módulos e o que estiver travado não mudam. São outros NPCs: cada um ganha o próprio id
## ao ser salvo. As peças vêm do catálogo de hoje, ou da versão pedida.
func iniciar_variacoes(receita: ReceitaNpc, quantidade: int, semente: int, versao: int = 0) -> bool:
	_trabalho = {}
	_feitos = 0
	_pedidos = 0
	erro = ""
	var base: PerfilDeBase = null
	for candidata: PerfilDeBase in bases:
		if candidata.id == receita.base:
			base = candidata
	if base == null or not catalogo(base).erro.is_empty():
		erro = "A base \"%s\" não está instalada ou não tem peças" % receita.base
		return false
	var perfil_npc := perfil_de_sorteio(receita.perfil, receita.classe)
	var regiao := regiao_de(receita.regiao)
	var opcoes := _opcoes_de_mudanca(receita, catalogo(base), perfil_npc, regiao, versao)
	if opcoes.is_empty():
		erro = "Não há o que variar: está tudo travado, ou não há outra peça nem cor"
		return false
	_vistos[assinatura(receita)] = true
	_rng.seed = clampi(semente, 0, Sorteador.SEMENTE_MAXIMA)
	_pedidos = clampi(quantidade, 0, QUANTIDADE_MAXIMA)
	var original := receita.para_dicionario()
	original.erase("id")
	_trabalho = {"original": original, "base": base, "opcoes": opcoes}
	return true


## O próximo NPC, ou null quando o pedido acabou (ou não há mais como fazer um diferente).
func proximo() -> ReceitaNpc:
	if _trabalho.is_empty() or _feitos >= _pedidos:
		return null
	var npc := _variar() if _trabalho.has("original") else _sortear()
	if npc == null:
		_trabalho = {}
		return null
	_feitos += 1
	_vistos[assinatura(npc)] = true
	_nomes[_chave_do_nome(npc)] = true
	if limite_de_parecido > 0:
		parecidos_com.append(Parecido.tracos(npc))
	return npc


## Diz ao lote quem já existe (traços como os guarda a cidade, nucleo/parecido.gd): ele passa a evitar NPCs parecidos com eles e
## os mesmos nomes. "limite" é o de limite_de_parecido.
func conhecer(tracos: Array[Dictionary], limite: int = Parecido.LIMITE_PADRAO) -> void:
	limite_de_parecido = limite
	for traco: Dictionary in tracos:
		parecidos_com.append(traco)
		if not str(traco.get("nome", "")).is_empty():
			_nomes["%s/%s" % [traco.get("sexo", ""), traco["nome"]]] = true


func feitos() -> int:
	return _feitos


func pedidos() -> int:
	return _pedidos


func catalogo(base: PerfilDeBase) -> CatalogoPecas:
	if not _catalogos.has(base.id):
		_catalogos[base.id] = CatalogoPecas.new(base, _pasta_personagens)
	return _catalogos[base.id]


func perfil_de_sorteio(id: String, classe: String) -> PerfilDeSorteio:
	for perfil_npc: PerfilDeSorteio in perfis:
		if perfil_npc.id == id and perfil_npc.classe == classe:
			return perfil_npc
	return null


func regiao_de(id: String) -> Regiao:
	for regiao: Regiao in regioes:
		if regiao.id == id:
			return regiao
	return null


## O que faz dois NPCs parecerem o mesmo: base, peças e as cores que mais aparecem.
static func assinatura(r: ReceitaNpc) -> String:
	var partes := PackedStringArray([r.base])
	var encaixes := r.pecas.keys()
	encaixes.sort()
	for encaixe: String in encaixes:
		partes.append("%s=%s" % [encaixe, r.pecas[encaixe]])
	for alvo: String in CORES_QUE_DIFEREM:
		partes.append(r.cores[alvo].to_html(false) if r.cores.has(alvo) else "-")
	return "|".join(partes)


## "conjunto", "vestido", "cima e baixo" ou "outro".
static func traje(pecas: Dictionary) -> String:
	for encaixe: String in ["conjunto", "vestido"]:
		if pecas.has(encaixe):
			return encaixe
	return "cima e baixo" if pecas.has("cima") or pecas.has("baixo") else "outro"


## Filtro da lista: {"sexo", "traje", "cabelo", "texto"}; o que for vazio não filtra. O texto procura no
## nome, na profissão, na frase e nos ids das peças, sem ligar para maiúscula.
static func passa(receita: Dictionary, filtro: Dictionary) -> bool:
	var pecas: Dictionary = receita.get("pecas", {})
	var sexo := str(filtro.get("sexo", ""))
	if not sexo.is_empty() and str(receita.get("sexo", "")) != sexo:
		return false
	var roupa := str(filtro.get("traje", ""))
	if not roupa.is_empty() and traje(pecas) != roupa:
		return false
	var cabelo := str(filtro.get("cabelo", ""))
	if not cabelo.is_empty() and str(pecas.get("cabelo", "")) != cabelo:
		return false
	var texto := str(filtro.get("texto", "")).strip_edges().to_lower()
	if texto.is_empty():
		return true
	var tudo := PackedStringArray(receita.get("ficha", {}).values() + pecas.values())
	return "\n".join(tudo).to_lower().contains(texto)


## Grava cada receita num arquivo novo na pasta, sem nunca passar por cima de um que já exista.
## Cada arquivo é um NPC, com o próprio id: a mesma receita duas vezes na lista vira dois.
## Devolve {"caminhos": PackedStringArray, "erro": texto}.
static func salvar(receitas: Array[ReceitaNpc], pasta: String) -> Dictionary:
	var caminhos := PackedStringArray()
	var ids := {}
	for r: ReceitaNpc in receitas:
		var nome := str(r.ficha.get("nome", "")).to_snake_case().validate_filename()
		if nome.is_empty():
			nome = "%s_%s_%d" % [r.perfil if not r.perfil.is_empty() else "npc", r.sexo, r.semente]
		var caminho := pasta.path_join("%s.%s" % [nome, ReceitaNpc.EXTENSAO])
		var numero := 2
		while FileAccess.file_exists(caminho):
			caminho = pasta.path_join("%s_%d.%s" % [nome, numero, ReceitaNpc.EXTENSAO])
			numero += 1
		if ids.has(r.id):
			r = ReceitaNpc.de_dicionario(r.para_dicionario())
			r.id = ""
		var err := r.salvar(caminho)
		ids[r.id] = true
		if err != OK:
			return {"caminhos": caminhos, "erro": "Não consegui salvar %s: %s" % [caminho, error_string(err)]}
		caminhos.append(caminho)
	return {"caminhos": caminhos, "erro": ""}


func _todos() -> Array[ReceitaNpc]:
	var lista: Array[ReceitaNpc] = []
	var npc := proximo()
	while npc != null:
		lista.append(npc)
		npc = proximo()
	return lista


## Alterna os sexos. Se um deles esgotar (muita coisa travada), o lote segue só com o outro.
func _sortear() -> ReceitaNpc:
	var sexos: Array = _trabalho["sexos"]
	while not sexos.is_empty():
		var i := _feitos % sexos.size()
		var npc := _sortear_um(sexos[i])
		if npc != null:
			return npc
		sexos.remove_at(i)
	return null


func _sortear_um(base: PerfilDeBase) -> ReceitaNpc:
	var perfil_npc: PerfilDeSorteio = _trabalho["perfil"]
	var regiao: Regiao = _trabalho["regiao"]
	var vazia := _vazia(base, perfil_npc, regiao, _trabalho["modelo"])
	var ha_nome_livre := _nomes_usados(base.sexo) < _quantos_nomes(base.sexo, perfil_npc)
	var melhor: ReceitaNpc = null
	var melhor_pior := {}
	for tentativa: int in TENTATIVAS:
		var npc: ReceitaNpc
		if _trabalho["pais"].is_empty():
			npc = Sorteador.sortear(vazia, _rng.randi(), catalogo(base), perfil_npc, regiao)
		else:
			npc = Familia.gerar(vazia, _trabalho["pais"], _rng.randi(), catalogo(base), bases, perfil_npc, regiao,
				_trabalho["definicoes"])
		if _vistos.has(assinatura(npc)):
			continue
		# Nome repetido só se evita enquanto for fácil: ele não pode impedir um NPC novo.
		if ha_nome_livre and tentativa < TENTATIVAS / 2 and _nomes.has(_chave_do_nome(npc)):
			continue
		if limite_de_parecido > 0 and not parecidos_com.is_empty():
			var pior := Parecido.pior(Parecido.tracos(npc), parecidos_com)
			if pior["iguais"] >= limite_de_parecido:
				# Guarda o menos parecido: se nenhum servir, é ele que sai, e o pedido avisa.
				if melhor == null or pior["iguais"] < melhor_pior["iguais"]:
					melhor = npc
					melhor_pior = pior
				continue
		return npc
	if melhor != null:
		sem_jeito.append({"nome": str(melhor.ficha.get("nome", "")), "com": melhor_pior["com"], "iguais": melhor_pior["iguais"], "quais": melhor_pior["quais"]})
		return melhor
	return null


## A receita de onde o sorteio parte, com o que o modelo tem travado.
func _vazia(base: PerfilDeBase, perfil_npc: PerfilDeSorteio, regiao: Regiao, modelo: ReceitaNpc) -> ReceitaNpc:
	var r := ReceitaNpc.new()
	r.usar_base(base)
	r.catalogo = _trabalho["catalogo"]
	r.idade = _trabalho.get("idade", "")
	var da_tela := (Idades.do_projeto() as Idades).achar(r.idade)
	if not da_tela.is_empty():
		# O pedido disse a idade de todos (jovem, adulto ou velho): vale como trava, e o sorteio não a troca.
		r.idade = "" if r.idade == Idades.ADULTO else r.idade
		r.travar(ReceitaNpc.TRAVA_DA_IDADE, true)
	for etiqueta: String in _trabalho.get("etiquetas", []):
		r.por_etiqueta(etiqueta)
	if perfil_npc != null:
		r.perfil = perfil_npc.id
		r.classe = perfil_npc.classe
	if regiao != null:
		r.regiao = regiao.id
	if modelo == null:
		return r
	for chave: String in modelo.travas:
		# Do modelo adulto, a criança só recebe o que é da pessoa; roupa, formas, itens e ofício não.
		if r.e_crianca() and not modelo.e_crianca() and not (chave.begins_with("cor:") and chave != "cor:roupa") and chave != "cabelo":
			continue
		if chave.begins_with("cor:"):
			var alvo := chave.trim_prefix("cor:")
			if modelo.cores.has(alvo):
				r.cores[alvo] = modelo.cores[alvo]
			r.travar(chave, true)
		elif chave == ReceitaNpc.trava_de_ficha("profissao"):
			r.ficha["profissao"] = modelo.ficha.get("profissao", "")
			r.travar(chave, true)
		elif chave == ReceitaNpc.TRAVA_DA_IDADE:
			if not r.e_crianca() and not r.travado(chave):
				r.idade = modelo.idade
			r.travar(chave, true)
		elif chave == ReceitaNpc.TRAVA_DA_ALTURA:
			r.altura = modelo.altura
			r.travar(chave, true)
		elif chave.begins_with("forma:"):
			if modelo.formas.has(chave.trim_prefix("forma:")):
				r.formas[chave.trim_prefix("forma:")] = modelo.formas[chave.trim_prefix("forma:")]
			r.travar(chave, true)
		elif chave == ReceitaNpc.TRAVA_DO_EMBLEMA or chave.begins_with("item:"):
			var campo := chave.trim_prefix("item:")
			var valor: Variant = modelo.valor_sorteavel(campo)
			if valor != null:
				r.por_sorteado(campo, valor)
			r.travar(chave, true)
		elif not chave.begins_with("ficha:") and modelo.base == base.id:
			# Nome e frase travados ficam de fora: num lote, cada um tem os seus.
			if r.e_crianca() and not catalogo(base).serve(modelo.pecas.get(chave, ""), true):
				continue
			if modelo.pecas.has(chave):
				r.pecas[chave] = modelo.pecas[chave]
			r.travar(chave, true)
	return r


## Cada opção é {"peca": encaixe, "ids": outras peças} ou {"cor": alvo, "tons": outras cores}.
func _opcoes_de_mudanca(receita: ReceitaNpc, pecas: CatalogoPecas, perfil_npc: PerfilDeSorteio,
		regiao: Regiao, versao: int) -> Array[Dictionary]:
	var opcoes: Array[Dictionary] = []
	for encaixe: String in pecas.perfil.encaixes:
		if receita.travado(encaixe) or not receita.pecas.has(encaixe):
			continue
		var ids := Sorteador.opcoes_de_peca(pecas, encaixe, perfil_npc,
			maxi(versao, pecas.perfil.infantil_desde_catalogo) if receita.e_crianca() and versao > 0 else versao, receita.e_crianca())
		var outras := PackedStringArray()
		for id: String in ids:
			if id != receita.pecas[encaixe] and pecas.peca(id) != null:
				outras.append(id)
		if not outras.is_empty():
			opcoes.append({"peca": encaixe, "ids": outras})
	for alvo: String in ["cabelo", "roupa"]:
		if not pecas.perfil.alvos_de_cor.has(alvo) or receita.travado(ReceitaNpc.trava_de_cor(alvo)):
			continue
		var tons := PackedColorArray()
		for tom: Color in Sorteador.paleta_de(alvo, pecas.perfil, perfil_npc, regiao, receita.e_crianca()):
			if not receita.cores.has(alvo) or receita.cores[alvo].to_html(false) != tom.to_html(false):
				tons.append(tom)
		if not tons.is_empty():
			opcoes.append({"cor": alvo, "tons": tons})
	return opcoes


func _variar() -> ReceitaNpc:
	var opcoes: Array = _trabalho["opcoes"]
	for tentativa: int in TENTATIVAS:
		var npc: ReceitaNpc = ReceitaNpc.de_dicionario(_trabalho["original"])
		var restantes := opcoes.duplicate()
		for i: int in mini(1 + _rng.randi() % MUDANCAS_POR_VARIACAO, restantes.size()):
			var escolhida: Dictionary = restantes.pop_at(_rng.randi() % restantes.size())
			if escolhida.has("peca"):
				var outras := npc.pecas.duplicate()
				outras.erase(escolhida["peca"])
				var base: PerfilDeBase = _trabalho["base"]
				var ids := Array(escolhida["ids"]).filter(func(id: String) -> bool: return base.combina(id, outras.values()))
				if not ids.is_empty():
					npc.pecas[escolhida["peca"]] = ids[_rng.randi() % ids.size()]
			else:
				var tons: PackedColorArray = escolhida["tons"]
				_pintar(npc, escolhida["cor"], tons[_rng.randi() % tons.size()])
		if not _vistos.has(assinatura(npc)):
			return npc
	return null


## Como no sorteio, a sobrancelha acompanha o cabelo, a não ser que esteja travada.
func _pintar(npc: ReceitaNpc, alvo: String, cor: Color) -> void:
	npc.cores[alvo] = cor
	if alvo == "cabelo" and not npc.travado(ReceitaNpc.trava_de_cor("sobrancelha")):
		npc.cores["sobrancelha"] = cor


func _chave_do_nome(npc: ReceitaNpc) -> String:
	return "%s/%s" % [npc.sexo, npc.ficha.get("nome", "")]


func _nomes_usados(sexo: String) -> int:
	var quantos := 0
	for chave: String in _nomes:
		quantos += int(chave.begins_with(sexo + "/"))
	return quantos


func _quantos_nomes(sexo: String, perfil_npc: PerfilDeSorteio) -> int:
	var banco := Configuracao.carregar_banco_de_ficha()
	var sobrenomes := 1 if perfil_npc == null else maxi(perfil_npc.sobrenomes.size(), 1)
	return (banco.nomes_m if sexo == "m" else banco.nomes_f).size() * sobrenomes
