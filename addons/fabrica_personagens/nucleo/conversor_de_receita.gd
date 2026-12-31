@tool
extends RefCounted
## Passa uma receita antiga (base do VRoid) para a base própria, que é a que pode ir num jogo.
##
## Ficam iguais: id, nome e ficha, parentesco, perfil, região, idade, etiquetas, módulos, itens, emblema, camadas, pose, expressão
## e semente. As cores da pessoa também, e a que ela não dizia vira a que a textura antiga tinha. As formas vão pelo mesmo nome,
## presas aos limites da base nova. A roupa: peça nossa que já existia (armadura, colete, infantis...) é a mesma; as do VRoid
## viram a nossa mais parecida, pela tabela bases/vroid.conversao.json, com a cor que se via (a da peça vezes a da receita).
##
## Nada se troca calado: cada troca, perda ou ajuste vira aviso em Resultado.avisos. A receita recebida não muda, e a mesma receita
## dá sempre o mesmo resultado. A trava de criança vale aqui como em toda leitura (nucleo/trava_crianca.gd).

const PerfilDeBase := preload("perfil_de_base.gd")
const CatalogoPecas := preload("catalogo_pecas.gd")
const Configuracao := preload("configuracao.gd")
const ReceitaNpc := preload("receita_npc.gd")
const TravaCrianca := preload("trava_crianca.gd")
const Infancia := preload("infancia.gd")
const Cidade := preload("cidade.gd")
const Dados := preload("dados.gd")

const ARQUIVO := "res://addons/fabrica_personagens/bases/vroid.conversao.json"
const FORMATO := "fabrica_conversao"
## Onde fica a receita como era, ao lado da nova. O "_" faz os outros comandos pularem a pasta.
const PASTA_DAS_ANTIGAS := "_antigas"
const DA_PESSOA: Array[String] = ["pele", "cabelo", "olhos", "sobrancelha"]
## A cor única da roupa antiga vira estas na base própria.
const DA_ROUPA: Array[String] = ["roupa", "blusa", "couro", "calca"]
## Duas peças pedindo cores mais longe que isto no mesmo alvo: vale a primeira, com aviso.
const COR_DIFERENTE := 0.2


class Resultado:
	extends RefCounted
	## Null se não deu para converter; o porquê está em `erro`.
	var receita: ReceitaNpc
	var erro := ""
	var avisos: PackedStringArray = []


	func avisar(texto: String) -> void:
		if not avisos.has(texto):
			avisos.append(texto)


## Problema com a tabela. Vazio = tudo certo.
var erro := ""
## Base antiga -> {"para": base nova, "pecas": {id: {"nome", "vira": {encaixe: [ids, a primeira que combinar]}, "cores"}}}
var _tabela: Dictionary = {}
var _bases: Dictionary[String, PerfilDeBase] = {}
var _catalogos: Dictionary[String, CatalogoPecas] = {}


func _init() -> void:
	var lido := Dados.de_texto(FileAccess.get_file_as_string(ARQUIVO))
	var dados: Variant = lido["dados"]
	if dados is Dictionary and dados.get("formato") == FORMATO and dados.get("bases") is Dictionary:
		_tabela = dados["bases"]
	else:
		erro = "não consegui ler a tabela de conversão %s" % ARQUIVO
	for base: PerfilDeBase in Configuracao.carregar_bases():
		_bases[base.id] = base


## A receita é de uma base antiga?
func e_antiga(receita: ReceitaNpc) -> bool:
	return _tabela.has(receita.base)


func converter(receita: ReceitaNpc) -> Resultado:
	var r := Resultado.new()
	r.erro = _o_que_impede(receita)
	if not r.erro.is_empty():
		return r
	for aviso: String in receita.avisos:
		r.avisar("ao ler a receita: " + aviso)
	var de := _bases[receita.base]
	var catalogo := _catalogo(_tabela[receita.base]["para"])
	var para := catalogo.perfil
	var d := receita.para_dicionario()
	var cores: Dictionary = d["cores"]
	for alvo: String in DA_PESSOA:
		if not cores.has(alvo) and de.cor_da_textura.has(alvo):
			cores[alvo] = _hex(de.cor_da_textura[alvo])
	_converter_lado(d, de, catalogo, "", r)
	for lado: Variant in d.get("guardado", {}):
		if d["guardado"][lado] is Dictionary:
			_converter_lado(d["guardado"][lado], de, catalogo, "guardado (%s): " % lado, r)
	d["base"] = para.id
	d["fonte"] = para.fonte
	d["estilo"] = para.estilo
	d["sexo"] = para.sexo
	# A semente antiga não recria mais a pessoa: um sorteio novo sai do catálogo de hoje.
	d["catalogo"] = catalogo.versoes.atual()
	var nova: ReceitaNpc = ReceitaNpc.de_dicionario(d)
	for aviso: String in nova.avisos:
		r.avisar(aviso)
	nova.avisos.clear()
	if nova.e_crianca():
		nova = _completar_crianca(nova, catalogo, r)
	else:
		_avisar_o_que_falta(nova, catalogo, r)
	r.receita = nova
	return r


## Guarda o arquivo como era em _antigas/, ao lado, e grava a receita nova no lugar dele. Devolve {"erro", "copia"}; com erro, o
## arquivo de antes continua no lugar.
static func gravar(nova: ReceitaNpc, caminho: String) -> Dictionary:
	if not FileAccess.file_exists(caminho):
		return {"erro": "não existe %s" % caminho, "copia": ""}
	var pasta := caminho.get_base_dir().path_join(PASTA_DAS_ANTIGAS)
	var err := DirAccess.make_dir_recursive_absolute(pasta)
	if err != OK:
		return {"erro": "não consegui criar %s: %s" % [pasta, error_string(err)], "copia": ""}
	var nome := caminho.get_file().trim_suffix("." + ReceitaNpc.EXTENSAO)
	var copia := pasta.path_join("%s.%s" % [nome, ReceitaNpc.EXTENSAO])
	var numero := 2
	while FileAccess.file_exists(copia):
		copia = pasta.path_join("%s_%d.%s" % [nome, numero, ReceitaNpc.EXTENSAO])
		numero += 1
	err = DirAccess.copy_absolute(caminho, copia)
	if err != OK or FileAccess.get_file_as_bytes(copia) != FileAccess.get_file_as_bytes(caminho):
		return {"erro": "não consegui guardar a receita antiga em %s" % copia, "copia": ""}
	err = nova.salvar(caminho)
	if err != OK:
		return {"erro": "não consegui gravar %s: %s" % [caminho, error_string(err)], "copia": copia}
	return {"erro": "", "copia": copia}


## Refaz os traços do NPC nas cidades em que ele mora, para o pedido continuar evitando parecidos. Devolve {"cidades": nomes das
## que mudaram, "erro"}.
static func atualizar_cidades(nova: ReceitaNpc, pasta_das_cidades: String) -> Dictionary:
	var mudaram := PackedStringArray()
	for resumo: Dictionary in Cidade.resumo_das_cidades(pasta_das_cidades):
		var cidade: Cidade = Cidade.abrir(resumo["id"], pasta_das_cidades)
		for morador: Dictionary in cidade.moradores:
			if not nova.id.is_empty() and morador.get("id", "") == nova.id:
				cidade.acrescentar(nova, str(morador.get("receita", "")))
				if cidade.salvar() != OK:
					return {"cidades": mudaram, "erro": "não consegui gravar %s" % cidade.caminho()}
				mudaram.append(cidade.nome)
				break
	return {"cidades": mudaram, "erro": ""}


func _o_que_impede(receita: ReceitaNpc) -> String:
	if not erro.is_empty():
		return erro
	if not e_antiga(receita):
		return "a base \"%s\" não é uma base antiga" % receita.base
	var para: String = _tabela[receita.base]["para"]
	for id: String in [receita.base, para]:
		if not _bases.has(id):
			return "a base \"%s\" não está instalada" % id
	return _catalogo(para).erro


func _catalogo(id: String) -> CatalogoPecas:
	if not _catalogos.has(id):
		_catalogos[id] = CatalogoPecas.new(_bases[id], Configuracao.pasta_personagens())
	return _catalogos[id]


## Troca em `d`, no formato do arquivo, o que é da base: peças, cores da roupa, trajes, travas, formas e altura. Serve à receita e
## a cada lado do `guardado`; `onde` vai na frente dos avisos.
func _converter_lado(d: Dictionary, de: PerfilDeBase, catalogo: CatalogoPecas, onde: String, r: Resultado) -> void:
	var infantil: bool = d.get("idade", "") == TravaCrianca.IDADE or onde.contains(TravaCrianca.IDADE)
	var guardado := not onde.is_empty()
	var antigas: Dictionary = d["pecas"] if d.get("pecas") is Dictionary else {}
	var cores: Dictionary = d["cores"] if d.get("cores") is Dictionary else {}
	var tinta := _tinta(cores, Color.WHITE)
	var feito := _vestir(antigas, de, catalogo, infantil, onde, r)
	var pecas: Dictionary = feito["pecas"]
	if not infantil and (not guardado or not antigas.is_empty()):
		for encaixe: String in [catalogo.perfil.encaixe_do_rosto, catalogo.perfil.encaixe_dos_olhos]:
			var inicial: String = catalogo.perfil.pecas_iniciais.get(encaixe, "")
			if not inicial.is_empty():
				pecas[encaixe] = inicial
				r.avisar("%s: na base antiga vinha no corpo; entrou %s" % [catalogo.perfil.rotulo(encaixe), _nome(catalogo, inicial)])
	if not guardado:
		cores.erase("roupa")
		_pintar(cores, feito["cores"], tinta)
	elif cores.has("roupa") and feito["cores"].has("roupa"):
		# Do outro lado só volta a cor "roupa" (ReceitaNpc.trazer_lado).
		cores["roupa"] = _hex(feito["cores"]["roupa"] * tinta)
	if not pecas.is_empty() or d.has("pecas"):
		d["pecas"] = pecas
	var trajes: Dictionary = d["trajes"] if d.get("trajes") is Dictionary else {}
	for id: Variant in trajes:
		if trajes[id] is Dictionary and trajes[id].get("pecas") is Dictionary:
			var do_traje: Dictionary = trajes[id]
			var vestido := _vestir(do_traje["pecas"], de, catalogo, infantil, "%straje %s: " % [onde, id], r)
			var cores_do_traje: Dictionary = do_traje["cores"] if do_traje.get("cores") is Dictionary else {}
			var tinta_do_traje := _tinta(cores_do_traje, tinta)
			cores_do_traje.erase("roupa")
			_pintar(cores_do_traje, vestido["cores"], tinta_do_traje)
			do_traje["pecas"] = vestido["pecas"]
			do_traje["cores"] = cores_do_traje
	if d.get("travas") is Array:
		d["travas"] = _travas(d["travas"], antigas, catalogo.perfil)
	_limitar_corpo(d, de, catalogo.perfil, onde, r)


## {"pecas": encaixe -> id na base nova, "cores": alvo -> a cor que a peça tinha, antes da tinta da receita}.
func _vestir(antigas: Dictionary, de: PerfilDeBase, catalogo: CatalogoPecas, infantil: bool, onde: String, r: Resultado) -> Dictionary:
	var para := catalogo.perfil
	var tabela: Dictionary = _tabela[de.id]["pecas"]
	var novas := {}
	var cores: Dictionary[String, Color] = {}
	# Na ordem da base: a parte de cima vem antes, e a de baixo é a que se ajeita a ela.
	var encaixes := Array(de.encaixes).filter(func(e: String) -> bool: return antigas.has(e))
	encaixes.append_array(antigas.keys().filter(func(e: Variant) -> bool: return not encaixes.has(e)))
	for encaixe: Variant in encaixes:
		var id := str(antigas[encaixe])
		var igual := catalogo.peca(id)
		if igual != null and igual.encaixe == encaixe and catalogo.serve(id, infantil):
			novas[encaixe] = id
			for zona: Dictionary in igual.zonas:
				_guardar_cor(cores, str(zona["alvo"]), Color.html(str(zona["de"])), onde + _nome(catalogo, id), r)
			continue
		var linha: Dictionary = tabela.get(id, {})
		var entraram := PackedStringArray()
		for destino: String in linha.get("vira", {}):
			var escolhida := _escolher(linha["vira"][destino], destino, novas, catalogo, infantil)
			if not escolhida.is_empty():
				novas[destino] = escolhida
				entraram.append(_nome(catalogo, escolhida))
				if not para.combina(escolhida, novas.values()):
					r.avisar("%s%s pode atravessar o resto da roupa: confira na foto" % [onde, _nome(catalogo, escolhida)])
		var antiga := "%s (%s)" % [linha["nome"], id] if linha.has("nome") else id
		if entraram.is_empty():
			r.avisar("%s%s: %s não tem par na base própria e saiu" % [onde, de.rotulo(str(encaixe)), antiga])
			continue
		r.avisar("%s%s: no lugar de %s entrou %s" % [onde, de.rotulo(str(encaixe)), antiga, " + ".join(entraram)])
		for alvo: String in linha.get("cores", {}):
			_guardar_cor(cores, alvo, Color.html(linha["cores"][alvo]), onde + " + ".join(entraram), r)
	return {"pecas": novas, "cores": cores}


## A primeira das candidatas que existe, serve a esta idade e vai bem com o que já está vestido; se nenhuma vai bem, a primeira que
## serve. "" se não há, ou se o lugar já está ocupado.
func _escolher(candidatas: Array, encaixe: String, vestidas: Dictionary, catalogo: CatalogoPecas, infantil: bool) -> String:
	if vestidas.keys().any(func(outro: String) -> bool: return outro == encaixe or catalogo.perfil.conflitam(encaixe, outro)):
		return ""
	var servem: Array[String] = []
	for id: String in candidatas:
		if infantil and encaixe == catalogo.perfil.encaixe_do_cabelo:
			id = Infancia.cabelo_de_crianca(id, catalogo)
		var peca := catalogo.peca(id)
		if peca != null and peca.encaixe == encaixe and catalogo.serve(id, infantil):
			servem.append(id)
	for id: String in servem:
		if catalogo.perfil.combina(id, vestidas.values()):
			return id
	return "" if servem.is_empty() else servem[0]


func _guardar_cor(cores: Dictionary[String, Color], alvo: String, cor: Color, peca: String, r: Resultado) -> void:
	if not cores.has(alvo):
		cores[alvo] = cor
	elif Vector3(cor.r - cores[alvo].r, cor.g - cores[alvo].g, cor.b - cores[alvo].b).length() > COR_DIFERENTE:
		r.avisar("%s fica da mesma cor do resto (\"%s\"): na base própria as duas dividem a cor" % [peca, alvo])


## A cor antiga era uma tinta por cima da textura de todas as peças.
static func _tinta(cores: Dictionary, padrao: Color) -> Color:
	var texto: Variant = cores.get("roupa")
	return Color.html(texto) if texto is String and Color.html_is_valid(texto) else padrao


static func _pintar(cores: Dictionary, das_pecas: Dictionary[String, Color], tinta: Color) -> void:
	for alvo: String in das_pecas:
		cores[alvo] = _hex(das_pecas[alvo] * tinta)


static func _hex(cor: Color) -> String:
	return "#" + cor.to_html(false)


## Trava de encaixe que não existe mais vai para os encaixes que a peça dele ocupa agora; a da cor da roupa, para todas as cores dela.
func _travas(antigas: Array, pecas: Dictionary, para: PerfilDeBase) -> Array:
	var novas := []
	for trava: Variant in antigas:
		var viram: Array = [trava]
		if trava == ReceitaNpc.trava_de_cor("roupa"):
			viram = DA_ROUPA.map(ReceitaNpc.trava_de_cor)
		else:
			for base: Dictionary in _tabela.values():
				var linha: Dictionary = base["pecas"].get(pecas.get(trava, ""), {})
				if not linha.is_empty() and not para.encaixes.has(str(trava)):
					viram = linha["vira"].keys()
		for nova: Variant in viram:
			if not novas.has(nova):
				novas.append(nova)
	return novas


func _limitar_corpo(d: Dictionary, de: PerfilDeBase, para: PerfilDeBase, onde: String, r: Resultado) -> void:
	var formas: Dictionary = d["formas"] if d.get("formas") is Dictionary else {}
	for id: String in formas:
		var conjunto := para.conjuntos.has(id)
		if not conjunto and not para.formas.has(id):
			if de.formas.has(id) or de.conjuntos.has(id):
				r.avisar("%sa forma \"%s\" não existe na base própria: fica na receita, sem efeito" % [onde, id])
			continue
		var limites := para.limites_do_conjunto(id) if conjunto else para.limites_da_forma(id)
		var preso := clampf(float(formas[id]), limites.x, limites.y)
		if not is_equal_approx(preso, float(formas[id])):
			r.avisar("%s%s foi de %.2f para %.2f, o limite da base própria" % [onde,
				(para.conjuntos if conjunto else para.formas)[id].get("nome", id), formas[id], preso])
			formas[id] = preso
	if d.has("altura"):
		var limites := para.limites_da_altura()
		var presa := clampf(float(d["altura"]), limites.x, limites.y)
		if not is_equal_approx(presa, float(d["altura"])):
			r.avisar("%saltura foi de %.2f para %.2f, o limite da base própria" % [onde, d["altura"], presa])
			d["altura"] = presa


func _completar_crianca(nova: ReceitaNpc, catalogo: CatalogoPecas, r: Resultado) -> ReceitaNpc:
	var completa := Infancia.completar(nova, catalogo)
	for encaixe: String in completa.pecas:
		if completa.pecas[encaixe] != nova.pecas.get(encaixe, ""):
			r.avisar("%s: faltava para a roupa infantil ficar completa; entrou %s" % [
				catalogo.perfil.rotulo(encaixe), _nome(catalogo, completa.pecas[encaixe])])
	return completa


## O que o montador vai pôr sozinho, porque ninguém aparece sem roupa na base própria (PerfilDeBase.pecas_fixas).
func _avisar_o_que_falta(nova: ReceitaNpc, catalogo: CatalogoPecas, r: Resultado) -> void:
	for encaixe: String in catalogo.perfil.pecas_fixas:
		if not nova.pecas.has(encaixe) and not nova.pecas.keys().any(catalogo.perfil.conflitam.bind(encaixe)):
			r.avisar("%s: a receita antiga não tinha; aparece com %s" % [
				catalogo.perfil.rotulo(encaixe), _nome(catalogo, catalogo.perfil.pecas_fixas[encaixe])])


static func _nome(catalogo: CatalogoPecas, id: String) -> String:
	var peca := catalogo.peca(id)
	return "%s (%s)" % [peca.rotulo, id] if peca != null and not peca.rotulo.is_empty() else id
