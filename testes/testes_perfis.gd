extends RefCounted
## Testes da A18.0, parte 2: perfis só como dado, itens e emblema no sorteio, etiquetas e silhueta.
## Chamado pelo testar.gd, ou sozinho por testar_perfis.gd.

const Apoio := preload("res://testes/apoio.gd")
const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const PerfilDeBase := preload("res://addons/fabrica_personagens/nucleo/perfil_de_base.gd")
const PerfilDeSorteio := preload("res://addons/fabrica_personagens/nucleo/perfil_de_sorteio.gd")
const Regiao := preload("res://addons/fabrica_personagens/nucleo/regiao.gd")
const CatalogoPecas := preload("res://addons/fabrica_personagens/nucleo/catalogo_pecas.gd")
const ReceitaNpc := preload("res://addons/fabrica_personagens/nucleo/receita_npc.gd")
const Sorteador := preload("res://addons/fabrica_personagens/nucleo/sorteador.gd")
const Dna := preload("res://addons/fabrica_personagens/nucleo/dna.gd")
const Itens := preload("res://addons/fabrica_personagens/nucleo/itens.gd")
const Emblemas := preload("res://addons/fabrica_personagens/nucleo/emblemas.gd")
const Etiquetas := preload("res://addons/fabrica_personagens/nucleo/etiquetas.gd")
const Lote := preload("res://addons/fabrica_personagens/nucleo/lote.gd")
const TravaCrianca := preload("res://addons/fabrica_personagens/nucleo/trava_crianca.gd")
const Painel := preload("res://addons/fabrica_personagens/painel/painel_personagens.gd")

const BLOCOS := 7
const PERFIS_ANTIGOS: Array[String] = ["campones", "artesao", "nobre", "guarda", "heroi guerreiro",
	"heroi arqueiro", "heroi mago", "heroi sacerdote"]
## O que os 8 perfis antigos (e o livre) davam em cada versão do catálogo antes desta parte, tirado do código de
## então. Se isto mudar, o NPC salvo só com a semente vira outro: não troque o número, ache o que mudou.
const RESUMOS: Dictionary[int, String] = {
	1: "2160 6d0f44371d545b9fed787286f94cb0e2",
	2: "2160 f62b330a2c70ebcace2ffb4fb6860632",
	3: "2160 2beb61c0b4863953b4382984de5ffd72",
	4: "2160 e5538b55d998e95b1daa87c47174664e",
}
## O que faz cada classe de combate se reconhecer pelo contorno: item sempre presente, ou peça na cabeça.
const MARCA_DA_CLASSE := {
	"guarda": ["lanca"], "heroi guerreiro": ["escudo", "broquel"], "heroi arqueiro": ["arco"],
	"heroi mago": ["cabeca_f52", "cabeca_m52"], "heroi sacerdote": ["baculo"], "heroi necromante": ["foice"],
	"heroi druida": ["galhada"], "heroi assassino": ["laminas_cruzadas"], "heroi monge": ["vara"],
	"heroi invocador": ["circulo_runico"],
}
## Na base própria a túnica do mago sai sem chapéu; ali ele se reconhece pelo cajado, que nenhuma outra classe leva.
const MARCA_DO_MAGO_PROPRIO := "cajado"
const PERFIL_INVENTADO := """[gd_resource type="Resource" load_steps=2 format=3]

[ext_resource type="Script" path="res://addons/fabrica_personagens/nucleo/perfil_de_sorteio.gd" id="1"]

[resource]
script = ExtResource("1")
id = "faroleiro"
nome = "Faroleiro"
ordem = 500
trajes = Array[Dictionary]([{
"encaixes": ["cima", "baixo", "cabeca"],
"peso": 1.0,
"pecas": {
"cima": ["cima_f04", "cima_m04", "cima_f101", "cima_m101"],
"baixo": ["baixo_f02", "baixo_m02", "baixo_f101", "baixo_m101"],
"cabeca": ["cabeca_f54", "cabeca_m54"]
}
}])
itens = Array[Dictionary]([{
"campo": "equipamento/mao_direita",
"pesos": {"lanterna": 1.0}
}])
emblemas = Array[Dictionary]([{
"desenho": "onda",
"lugar": "peito",
"peso": 1.0
}])
paletas = {
"roupa": ["#8fa6cc", "#ffffff"],
"pano": ["#8fa6cc", "#ffffff"]
}
sobrenomes = PackedStringArray("do Farol")
profissoes_f = PackedStringArray("faroleira")
profissoes_m = PackedStringArray("faroleiro")
frases = PackedStringArray("A luz não dorme.")
"""

static var _catalogos: Dictionary[String, CatalogoPecas] = {}

var total := 0
var falhas := 0
var blocos := 0
var _raiz: Node


func _init(raiz: Node) -> void:
	_raiz = raiz


func rodar(bases: Array[PerfilDeBase]) -> void:
	await Apoio.com_os_bonecos(_testar_sementes_antigas)
	_testar_dados_dos_perfis(bases)
	_testar_perfil_inventado(bases)
	_testar_itens_no_sorteio(bases)
	_testar_etiquetas(bases)
	_testar_crianca(bases)
	_testar_painel(bases)


func _ok(condicao: bool, texto: String) -> void:
	total += 1
	if not condicao:
		falhas += 1
		print("FALHOU: ", texto)


func _testar_sementes_antigas(bases: Array[PerfilDeBase]) -> void:
	for versao: int in RESUMOS:
		var resumo := resumo_da_versao(bases, versao)
		_ok(resumo == RESUMOS[versao], "as sementes do catálogo %d mudaram (%s)" % [versao, resumo])
	blocos += 1


## O que os 8 perfis de antes (e o livre) dão numa versão do catálogo: a receita inteira e o DNA, com e sem região,
## com travas, e com módulos e emblema escritos à mão.
static func resumo_da_versao(bases: Array[PerfilDeBase], versao: int) -> String:
	var perfis: Array[PerfilDeSorteio] = [null]
	for nome: String in PERFIS_ANTIGOS:
		perfis.append(perfil_chamado(nome))
	var regioes := Configuracao.carregar_regioes()
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	var n := 0
	for base: PerfilDeBase in bases:
		var catalogo := CatalogoPecas.new(base, "res://pasta_que_nao_existe")
		for p: PerfilDeSorteio in perfis:
			for semente: int in 120:
				var r := ReceitaNpc.new()
				r.usar_base(base)
				r.catalogo = versao
				if p != null:
					r.perfil = p.id
					r.classe = p.classe
				if semente % 3 == 1:
					r.modulos = {"equipamento": {"versao": 1, "campos": {"mao_direita": "Espada do avô", "botas": "Botas"}}}
					r.emblema = {"desenho": "lua", "lugar": "costas"}
				if semente % 5 == 2:
					r.pecas["cabelo"] = "cabelo_%s05" % base.sexo
					r.travar("cabelo", true)
				var regiao: Regiao = regioes[semente % 3] if semente % 2 == 0 else null
				var s := Sorteador.sortear(r, semente * 7919, catalogo, p, regiao)
				ctx.update((JSON.stringify(s.para_dicionario(), "", true) + Dna.codificar(s, bases)).to_utf8_buffer())
				n += 1
	return "%d %s" % [n, ctx.finish().hex_encode()]


## "heroi mago" -> o perfil, ou null.
static func perfil_chamado(nome: String) -> PerfilDeSorteio:
	for p: PerfilDeSorteio in Configuracao.carregar_perfis_de_sorteio():
		if " ".join([p.id, p.classe]).strip_edges() == nome:
			return p
	return null


static func _sorteado(base: PerfilDeBase, p: PerfilDeSorteio, semente: int, etiquetas: Array = []) -> ReceitaNpc:
	return Sorteador.sortear(_vazia(base, p, etiquetas), semente, _catalogo(base), p)


static func _vazia(base: PerfilDeBase, p: PerfilDeSorteio, etiquetas: Array = []) -> ReceitaNpc:
	var r := ReceitaNpc.new()
	r.usar_base(base)
	r.catalogo = _catalogo(base).versoes.atual()
	if p != null:
		r.perfil = p.id
		r.classe = p.classe
	for texto: String in etiquetas:
		r.por_etiqueta(texto)
	return r


static func _catalogo(base: PerfilDeBase) -> CatalogoPecas:
	if not _catalogos.has(base.id):
		_catalogos[base.id] = CatalogoPecas.new(base, "res://pasta_que_nao_existe")
	return _catalogos[base.id]


static func _na_mao(r: ReceitaNpc, campo: String = "mao_direita") -> String:
	var valor: Variant = r.valor_sorteavel("equipamento/" + campo)
	return "" if valor == null else str(valor)


## Cada perfil só cita o que existe, tem ficha variada, e a classe de combate tem uma marca só dela.
func _testar_dados_dos_perfis(bases: Array[PerfilDeBase]) -> void:
	var perfis := Configuracao.carregar_perfis_de_sorteio()
	var chaves := perfis.map(func(p: PerfilDeSorteio) -> String: return " ".join([p.id, p.classe]).strip_edges())
	for nome: String in PERFIS_ANTIGOS + ["heroi necromante", "heroi druida", "heroi assassino", "heroi monge",
			"heroi invocador", "ladrao", "agiota", "capanga", "ferreiro", "alquimista", "joalheiro", "taverneiro",
			"chama fiel", "chama lider", "mare fiel", "mare lider"]:
		_ok(chaves.count(nome) == 1, "há um perfil %s" % nome)
	var itens := Itens.new()
	var emblemas := Emblemas.new()
	_ok(itens.erros.is_empty() and emblemas.erros.is_empty(), "arquivos de itens e emblemas: %s %s" % [itens.erros, emblemas.erros])
	var frases := {}
	for p: PerfilDeSorteio in perfis:
		for pedido: Dictionary in p.itens:
			_ok(bases.all(func(b: PerfilDeBase) -> bool: return b.campos_com_item.has(pedido["campo"])),
				"%s: campo %s" % [p.nome, pedido["campo"]])
			for id: String in pedido["pesos"]:
				_ok(id.is_empty() or itens.itens.has(id), "%s: item %s existe" % [p.nome, id])
		for e: Dictionary in p.emblemas:
			_ok(str(e["desenho"]).is_empty() or (emblemas.desenhos.has(e["desenho"])
				and bases.all(func(b: PerfilDeBase) -> bool: return b.lugares_de_emblema.has(e["lugar"]))),
				"%s: emblema %s" % [p.nome, e])
		if PERFIS_ANTIGOS.has(" ".join([p.id, p.classe]).strip_edges()):
			_ok(p.itens.all(func(i: Dictionary) -> bool: return i.get("desde_catalogo", 0) >= 5), "%s: itens só desde o catálogo 5" % p.nome)
			continue
		_ok(p.sobrenomes.size() >= 10 and p.paleta("roupa", []).size() >= 4 and p.paleta("cabelo", []).size() >= 4,
			"%s: sobrenomes e paletas próprios" % p.nome)
		for frase: String in p.frases:
			_ok(not frases.has(frase), "frase repetida em %s: %s" % [p.nome, frase])
			frases[frase] = true
	for religiao: String in ["chama", "mare"]:
		_ok(perfis.filter(func(p: PerfilDeSorteio) -> bool: return p.id == religiao).all(func(p: PerfilDeSorteio) -> bool:
			return not p.emblemas.is_empty()), "%s: fiel e líder com emblema" % religiao)

	# A marca de cada classe sai sempre, e não sai nas outras.
	for base: PerfilDeBase in bases:
		var marcas := MARCA_DA_CLASSE.duplicate(true)
		if base.entrega:
			marcas["heroi mago"].append(MARCA_DO_MAGO_PROPRIO)
		for nome: String in marcas:
			var p := perfil_chamado(nome)
			var sem_marca := 0
			var de_outra := {}
			for semente: int in 60:
				var r := _sorteado(base, p, semente * 31)
				var leva := r.pecas.values() + r.sorteados.values()
				sem_marca += int(not marcas[nome].any(func(id: String) -> bool: return leva.has(id)))
				for outra: String in marcas:
					if outra != nome and marcas[outra].any(func(id: String) -> bool: return leva.has(id)):
						de_outra[outra] = true
			_ok(sem_marca == 0 and de_outra.is_empty(), "%s/%s: a silhueta é só dela (%d sem marca, com a de %s)" % [
				base.id, nome, sem_marca, de_outra.keys()])
	blocos += 1


## Perfil novo é só um arquivo na pasta do projeto: aparece na lista, no sorteio, no lote e na ficha, sem código.
func _testar_perfil_inventado(bases: Array[PerfilDeBase]) -> void:
	var pasta := OS.get_temp_dir().path_join("fabrica_perfis_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(pasta)
	var arquivo := FileAccess.open(pasta.path_join("faroleiro.tres"), FileAccess.WRITE)
	arquivo.store_string(PERFIL_INVENTADO)
	arquivo.close()
	var antes: Variant = ProjectSettings.get_setting(Configuracao.PASTA_PERFIS_DO_PROJETO, null)
	var quantos := Configuracao.carregar_perfis_de_sorteio().size()
	ProjectSettings.set_setting(Configuracao.PASTA_PERFIS_DO_PROJETO, pasta)

	var p := perfil_chamado("faroleiro")
	_ok(p != null and Configuracao.carregar_perfis_de_sorteio().size() == quantos + 1
		and Configuracao.carregar_perfis_de_sorteio()[-1] == p, "o perfil do projeto entra na lista, no lugar da ordem dele")
	if p != null:
		for base: PerfilDeBase in bases:
			for semente: int in 10:
				var r := _sorteado(base, p, semente)
				_ok(r.pecas["cabeca"] == "cabeca_%s54" % base.sexo and _na_mao(r) == "lanterna"
					and r.emblema.get("desenho") == "onda" and r.cores["roupa"].to_html(false) in ["8fa6cc", "ffffff"]
					and r.ficha["nome"].ends_with(" do Farol") and r.ficha["profissao"].begins_with("faroleir")
					and r.ficha["frase"] == "A luz não dorme.", "%s: sorteio do perfil inventado: %s" % [base.id, r.para_dicionario()])
		var npcs := Lote.new().gerar({"quantidade": 6, "semente": 5, "sexo": "", "perfil": "faroleiro"})
		_ok(npcs.size() == 6 and npcs.all(func(r: ReceitaNpc) -> bool:
			return r.perfil == "faroleiro" and _na_mao(r) == "lanterna" and r.emblema.get("desenho") == "onda"),
			"lote do perfil inventado: %d" % npcs.size())
		var painel := Painel.new()
		painel.arquivo_historico = pasta.path_join("historico.json")
		painel.arquivo_favoritos = pasta.path_join("favoritos.json")
		_raiz.add_child(painel)
		painel.ao_abrir()
		var na_lista := false
		for i: int in painel._lista_perfis.item_count:
			na_lista = na_lista or painel._lista_perfis.get_item_text(i) == "Faroleiro"
		painel.escolher_perfil("faroleiro")
		painel.sortear_com(9)
		_ok(na_lista and painel._lista_perfis.text == "Faroleiro" and _na_mao(painel.receita) == "lanterna"
			and painel._linhas_ficha["frase"]["texto"].text == "A luz não dorme.", "o perfil inventado na aba")
		painel.free()
	if antes == null:
		ProjectSettings.clear(Configuracao.PASTA_PERFIS_DO_PROJETO)
	else:
		ProjectSettings.set_setting(Configuracao.PASTA_PERFIS_DO_PROJETO, antes)
	for nome: String in DirAccess.get_files_at(pasta):
		DirAccess.remove_absolute(pasta.path_join(nome))
	DirAccess.remove_absolute(pasta)
	_ok(perfil_chamado("faroleiro") == null, "sem o arquivo, o perfil some")
	blocos += 1


## O item e o emblema ficam na receita, só trocam o que o sorteio pôs, e cada campo tem a sua trava.
func _testar_itens_no_sorteio(bases: Array[PerfilDeBase]) -> void:
	var guerreiro := perfil_chamado("heroi guerreiro")
	var campones := perfil_chamado("campones")
	var fiel := perfil_chamado("chama fiel")
	for base: PerfilDeBase in bases:
		var catalogo := _catalogo(base)
		var r := _sorteado(base, guerreiro, 3)
		_ok(not _na_mao(r).is_empty() and not _na_mao(r, "mao_esquerda").is_empty() and r.sorteados.size() == 2, "o guerreiro sai armado")
		var lida := ReceitaNpc.de_dicionario(JSON.parse_string(JSON.stringify(r.para_dicionario())))
		_ok(JSON.stringify(lida.para_dicionario(), "", true) == JSON.stringify(r.para_dicionario(), "", true) and lida.avisos.is_empty(), "ida e volta no arquivo")
		var do_dna: ReceitaNpc = Dna.decodificar(Dna.codificar(r, bases), bases)["receita"]
		_ok(do_dna.modulos == r.modulos and do_dna.sorteados == r.sorteados, "ida e volta no DNA: %s" % [do_dna.para_dicionario()])

		# Trava por campo: um fica, o outro muda, e o resto sai como sairia.
		var mudou := {}
		for semente: int in 40:
			var travada := ReceitaNpc.de_dicionario(r.para_dicionario())
			travada.travar(ReceitaNpc.trava_de_item("equipamento/mao_direita"), true)
			var nova := Sorteador.sortear(travada, semente, catalogo, guerreiro)
			var livre := _sorteado(base, guerreiro, semente)
			mudou[_na_mao(nova, "mao_esquerda")] = true
			if _na_mao(nova) != _na_mao(r) or _na_mao(nova, "mao_esquerda") != _na_mao(livre, "mao_esquerda") \
					or nova.pecas != livre.pecas or nova.cores != livre.cores or nova.ficha != livre.ficha:
				_ok(false, "travar um item não muda o resto: semente %d" % semente)
		_ok(mudou.size() == 2, "o campo solto continua mudando: %s" % [mudou.keys()])

		# Trocar de perfil leva embora só o que o sorteio pôs.
		var virou := ReceitaNpc.de_dicionario(r.para_dicionario())
		virou.modulos["equipamento"]["campos"]["mao_esquerda"] = "Escudo do avô"
		var livre := Sorteador.sortear(virou, 8, catalogo, null)
		_ok(_na_mao(livre).is_empty() and _na_mao(livre, "mao_esquerda") == "Escudo do avô" and livre.sorteados.is_empty(),
			"sem perfil, o item sorteado sai e o escrito à mão fica: %s" % [livre.modulos])
		var de_mao := Sorteador.sortear(virou, 8, catalogo, guerreiro)
		_ok(_na_mao(de_mao, "mao_esquerda") == "Escudo do avô", "o perfil não troca o que foi escrito à mão")
		_ok(not Sorteador.sortear(r, 8, catalogo, null).para_dicionario().has("modulos"), "o módulo que só tinha item sorteado sai junto")
		var maos := {}
		for semente: int in 80:
			var c := Sorteador.sortear(r, semente, catalogo, campones)
			maos[_na_mao(c)] = true
			_ok(c.para_dicionario() == Sorteador.sortear(_vazia(base, guerreiro), semente, catalogo, campones).para_dicionario(),
				"o que veio antes não influi no sorteio")
		_ok(maos.size() == 2 and maos.has(""), "camponês: às vezes de forcado: %s" % [maos.keys()])

		# Emblema: sai na religião, com trava, e o escrito à mão fica.
		var lugares := {}
		for semente: int in 60:
			var f := _sorteado(base, fiel, semente)
			lugares[f.emblema.get("lugar", "")] = true
			_ok(not f.emblema.has("peso") and f.sorteados.get("emblema", {}) == f.emblema, "emblema sorteado: %s" % [f.emblema])
		_ok(lugares.size() == 3, "chama no peito, no centro ou sem: %s" % [lugares.keys()])
		var com := _sorteado(base, perfil_chamado("chama lider"), 1)
		com.travar(ReceitaNpc.TRAVA_DO_EMBLEMA, true)
		_ok(Sorteador.sortear(com, 2, catalogo, null).emblema == com.emblema, "emblema travado fica")
		com.travar(ReceitaNpc.TRAVA_DO_EMBLEMA, false)
		_ok(Sorteador.sortear(com, 2, catalogo, null).emblema.is_empty(), "solto, sai com o perfil")
		com.emblema["cor_1"] = "#112233"
		_ok(Sorteador.sortear(com, 2, catalogo, perfil_chamado("mare lider")).emblema == com.emblema, "emblema mexido à mão fica")

		# Época: no catálogo 4 os perfis antigos ainda não têm item, e os novos têm.
		var antiga := _vazia(base, guerreiro)
		antiga.catalogo = 4
		_ok(Sorteador.sortear(antiga, 3, catalogo, guerreiro).sorteados.is_empty(), "guerreiro do catálogo 4 sem item")

		# No lote, a trava do modelo vale para todos, das duas bases.
		var modelo := _sorteado(base, guerreiro, 3)
		modelo.travar(ReceitaNpc.trava_de_item("equipamento/mao_direita"), true)
		modelo.emblema = {"desenho": "lua", "lugar": "costas"}
		modelo.travar(ReceitaNpc.TRAVA_DO_EMBLEMA, true)
		var npcs := Lote.new().gerar({"quantidade": 8, "semente": 2, "sexo": "", "perfil": "taverneiro", "modelo": modelo})
		_ok(npcs.size() == 8 and npcs.all(func(n: ReceitaNpc) -> bool:
			return _na_mao(n) == _na_mao(modelo) and n.emblema == modelo.emblema), "lote com item e emblema travados")
	blocos += 1


## Etiqueta conhecida pesa em roupa, cor e item sem obrigar; texto livre só fica anotado.
func _testar_etiquetas(bases: Array[PerfilDeBase]) -> void:
	var conhecidas := Etiquetas.do_projeto(true) as Etiquetas
	_ok(conhecidas.erros.is_empty() and conhecidas.etiquetas.size() >= 8, "etiquetas lidas: %s" % [conhecidas.erros])
	var ids := {"": true}
	ids.merge(Itens.new().itens)
	# As etiquetas citam peças das duas fontes.
	var com_bonecos := Configuracao.bonecos_de_teste
	Configuracao.bonecos_de_teste = false
	var todas := Configuracao.carregar_bases()
	Configuracao.bonecos_de_teste = com_bonecos
	for base: PerfilDeBase in todas:
		for encaixe: String in base.encaixes:
			for id: String in _catalogo(base).ids_da_versao(encaixe, _catalogo(base).versoes.atual()):
				ids[id] = true
	for id: String in conhecidas._estilos:
		_ok(ids.has(id), "estilo cita %s, que existe" % id)
	for id: String in conhecidas.etiquetas:
		var e: Dictionary = conhecidas.etiquetas[id]
		var estilos: Variant = conhecidas._estilos.values().reduce(func(a: Array, b: PackedStringArray) -> Array: return a + Array(b), [])
		_ok(e.get("estilos", {}).keys().all(func(estilo: String) -> bool: return estilos.has(estilo)) and not str(e.get("dica", "")).is_empty(),
			"etiqueta %s: estilos e dica" % id)
	_ok(conhecidas.achar("Vaidosa")["id"] == "vaidoso" and conhecidas.achar("TEMIDO")["id"] == "temido"
		and conhecidas.achar("Rainha do Queijo").is_empty(), "achar pelo nome, nos dois sexos")
	_ok(Etiquetas.separar(" vaidosa, , Rainha do Queijo,") == PackedStringArray(["vaidosa", "Rainha do Queijo"]), "separar por vírgula")

	var nobre := perfil_chamado("nobre")
	var campones := perfil_chamado("campones")
	var guerreiro := perfil_chamado("heroi guerreiro")
	for base: PerfilDeBase in bases:
		# Texto livre não muda nada.
		for semente: int in 30:
			var sem := _sorteado(base, nobre, semente).para_dicionario()
			var com := _sorteado(base, nobre, semente, ["Rainha do Queijo"]).para_dicionario()
			_ok(com["etiquetas"] == ["Rainha do Queijo"], "a etiqueta livre fica na receita")
			com.erase("etiquetas")
			_ok(com == sem, "etiqueta livre não muda o sorteio")
		# As conhecidas pesam: conta quanto de cada jeito sai em 400 sementes.
		var conta := func(p: PerfilDeSorteio, textos: Array, serve: Callable) -> int:
			var n := 0
			for semente: int in 400:
				n += int(serve.call(_sorteado(base, p, semente, textos)))
			return n
		var viva := func(r: ReceitaNpc) -> bool: return Etiquetas.jeitos_da_cor(r.cores["roupa"]).has("viva")
		var escura := func(r: ReceitaNpc) -> bool: return Etiquetas.jeitos_da_cor(r.cores["roupa"]).has("escura")
		var solto := func(r: ReceitaNpc) -> bool: return Etiquetas.do_projeto()._estilos.get(r.pecas["cabelo"], PackedStringArray()).has("desalinhado")
		var na_mao := func(r: ReceitaNpc) -> bool: return not _na_mao(r).is_empty()
		for caso: Array in [["vaidosa", null, viva, 1], ["desleixado", null, solto, 1], ["discreta", null, viva, -1],
				["temida", null if base.entrega else perfil_chamado("capanga"), escura, 1], ["humilde", campones, na_mao, -1]]:
			var antes: int = conta.call(caso[1], [], caso[2])
			var depois: int = conta.call(caso[1], [caso[0]], caso[2])
			if antes == 0:
				continue
			_ok((depois - antes) * int(caso[3]) > 12 and depois < 400 and depois > 0,
				"%s: %s pesa sem obrigar: %d -> %d de 400" % [base.id, caso[0], antes, depois])
		# E o traje continua o do perfil.
		for semente: int in 60:
			var r := _sorteado(base, guerreiro, semente, ["vaidoso", "famoso", "humilde"])
			_ok(r.etiquetas.size() == 3 and not _na_mao(r).is_empty()
				and guerreiro.trajes.any(func(t: Dictionary) -> bool: return t["encaixes"].all(func(e: String) -> bool:
					return t["pecas"][e].has(r.pecas.get(e, "")))), "etiqueta não tira do perfil: %s" % [r.pecas])
		var com := _sorteado(base, nobre, 5, ["vaidosa", "Rainha do Queijo"])
		var do_dna: ReceitaNpc = Dna.decodificar(Dna.codificar(com, bases), bases)["receita"]
		_ok(do_dna.etiquetas == com.etiquetas, "etiquetas no DNA")
	var npcs := Lote.new().gerar({"quantidade": 4, "semente": 1, "sexo": "", "perfil": "", "etiquetas": ["humilde", "Dona do moinho"]})
	_ok(npcs.size() == 4 and npcs.all(func(r: ReceitaNpc) -> bool:
		return r.etiquetas == PackedStringArray(["humilde", "Dona do moinho"])), "etiquetas no lote")
	var estranha := ReceitaNpc.de_dicionario({"etiquetas": ["  a  ", 3, "a", "x".repeat(200)]})
	_ok(estranha.etiquetas == PackedStringArray(["a", "x".repeat(60)]) and not estranha.avisos.is_empty(), "etiqueta torta avisa e não quebra")
	blocos += 1


## Criança não recebe perfil, etiqueta, item sorteado nem arma, por nenhum caminho.
func _testar_crianca(bases: Array[PerfilDeBase]) -> void:
	for base: PerfilDeBase in bases:
		var adulto := _sorteado(base, perfil_chamado("chama lider"), 4, ["temida"])
		var d := adulto.para_dicionario()
		d["idade"] = "crianca"
		d["modulos"]["equipamento"]["campos"]["acessorio_1"] = "Adaga enferrujada"
		d["modulos"]["equipamento"]["campos"]["mao_esquerda"] = "Lanterna velha"
		d["modulos"]["equipamento"]["campos"]["botas"] = "Botas"
		var limpa := func(r: ReceitaNpc) -> bool:
			return r.e_crianca() and r.perfil.is_empty() and r.classe.is_empty() and r.etiquetas.is_empty() and r.sorteados.is_empty() \
				and TravaCrianca.itens_de_adulto(r.modulos).is_empty() and _na_mao(r).is_empty() and _na_mao(r, "acessorio_1").is_empty()
		var lida := ReceitaNpc.de_dicionario(d)
		_ok(limpa.call(lida) and _na_mao(lida, "mao_esquerda") == "Lanterna velha"
			and lida.modulos["equipamento"]["campos"]["botas"] == "Botas", "arquivo: %s" % [lida.para_dicionario()])
		_ok(", ".join(lida.avisos).contains("Adaga enferrujada") and ", ".join(lida.avisos).contains("temida"), "e avisa: %s" % [lida.avisos])
		for nome: String in ["heroi assassino", "capanga", "chama lider"]:
			var p := perfil_chamado(nome)
			var pronta := ReceitaNpc.de_dicionario(adulto.para_dicionario())
			pronta.idade = TravaCrianca.IDADE
			_ok(limpa.call(Sorteador.sortear(pronta, 7, _catalogo(base), p)), "sorteio com o perfil %s" % nome)
		var no_dna := ReceitaNpc.de_dicionario(adulto.para_dicionario())
		no_dna.idade = TravaCrianca.IDADE
		_ok(limpa.call(Dna.decodificar(Dna.codificar(no_dna, bases), bases)["receita"]), "DNA")
	blocos += 1


## A aba: menu e texto das etiquetas, cadeado do emblema e de cada item, tudo com Ctrl+Z.
func _testar_painel(bases: Array[PerfilDeBase]) -> void:
	var pasta := OS.get_temp_dir().path_join("fabrica_painel_perfis_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(pasta)
	var painel := Painel.new()
	painel.arquivo_historico = pasta.path_join("historico.json")
	painel.arquivo_favoritos = pasta.path_join("favoritos.json")
	var desfazer: Variant = load("res://testes/testar.gd").DesfazerFalso.new()
	painel.undo = desfazer
	_raiz.add_child(painel)
	painel.ao_abrir()
	_ok(painel._lista_perfis.item_count == Configuracao.carregar_perfis_de_sorteio().size() + 1, "todos os perfis na lista")
	painel.escolher_perfil("chama", "lider")
	painel.sortear_com(12)
	_ok(painel._lista_perfis.text == "Chama: líder" and painel.receita.emblema["desenho"] == "chama"
		and painel._lista_emblemas.text == "Chama" and _na_mao(painel.receita) == "cajado_de_fogo", "a líder da Chama na aba")

	# Etiquetas.
	var campo: LineEdit = painel._campo_etiquetas
	campo.text = "Rainha do Queijo, "
	campo.text_changed.emit(campo.text)
	_ok(painel.receita.etiquetas == PackedStringArray(["Rainha do Queijo"]) and campo.text == "Rainha do Queijo, "
		and painel._texto_etiquetas.text.contains("Só anotado"), "etiqueta livre digitada; a vírgula fica")
	var popup: PopupMenu = painel._menu_etiquetas.get_popup()
	var i_vaidoso: int = range(popup.item_count).filter(func(i: int) -> bool: return popup.get_item_metadata(i) == "vaidoso")[0]
	var esperado := "Vaidosa" if painel._perfil.sexo == "f" else "Vaidoso"
	popup.index_pressed.emit(i_vaidoso)
	_ok(painel.receita.etiquetas == PackedStringArray(["Rainha do Queijo", esperado]) and popup.is_item_checked(i_vaidoso)
		and campo.text == "Rainha do Queijo, " + esperado and painel._texto_etiquetas.text.contains("cor viva"), "etiqueta do menu: %s" % campo.text)
	desfazer.desfazer()
	_ok(painel.receita.etiquetas.is_empty() and campo.text.is_empty() and not popup.is_item_checked(i_vaidoso), "Ctrl+Z tira as etiquetas")
	desfazer.refazer()
	popup.index_pressed.emit(i_vaidoso)
	_ok(painel.receita.etiquetas == PackedStringArray(["Rainha do Queijo"]), "o menu também tira")

	# Cadeados.
	painel._trava_emblema.toggled.emit(true)
	_ok(painel.receita.travado("emblema"), "cadeado do emblema")
	var cadeado := func(id: String) -> Button:
		return painel.modulos_npc.controle("equipamento", id).get_parent().get_child(0) as Button
	_ok(cadeado.call("mao_direita") is Button and painel.modulos_npc.controle("equipamento", "botas").get_parent().get_child(0) is LineEdit,
		"cadeado só nos campos que o perfil sorteia")
	(cadeado.call("mao_direita") as Button).toggled.emit(true)
	_ok(painel.receita.travado("item:equipamento/mao_direita") and (cadeado.call("mao_direita") as Button).button_pressed, "cadeado do item")
	painel.escolher_perfil("mare", "lider")
	painel.sortear_com(13)
	_ok(painel.receita.emblema["desenho"] == "chama" and _na_mao(painel.receita) == "cajado_de_fogo" and _na_mao(painel.receita, "capa") == "concha",
		"travados ficam, o resto muda")
	desfazer.desfazer()
	desfazer.desfazer()
	desfazer.desfazer()
	_ok(not painel.receita.travado("item:equipamento/mao_direita") and painel.receita.travado("emblema")
		and not (cadeado.call("mao_direita") as Button).button_pressed, "Ctrl+Z destrava")

	# Criança: campo desligado.
	painel.escrever_etiquetas("temida")
	painel.marcar_crianca(true)
	_ok(painel.receita.e_crianca() and painel.receita.etiquetas.is_empty() and not campo.editable and painel._menu_etiquetas.disabled
		and painel.receita.sorteados.is_empty(), "criança na aba")
	painel.escrever_etiquetas("temida")
	painel.preencher_modulo("equipamento", "mao_direita", "Espada")
	_ok(painel.receita.etiquetas.is_empty() and _na_mao(painel.receita).is_empty(), "nem à mão")
	painel.free()
	for nome: String in DirAccess.get_files_at(pasta):
		DirAccess.remove_absolute(pasta.path_join(nome))
	DirAccess.remove_absolute(pasta)
	blocos += 1
