@tool
extends RefCounted
## Receita de um NPC: só texto (ids, cores e números), nenhuma arte.
## Um arquivo .npc.json por personagem. Formato explicado em docs/RECEITA_NPC.md.

const PerfilDeBase := preload("perfil_de_base.gd")
const Dados := preload("dados.gd")
const TravaCrianca := preload("trava_crianca.gd")

const ValoresModulos := preload("valores_modulos.gd")

const TRAVA_DO_EMBLEMA := "emblema"
## Travas que o sorteio respeita: a idade e a altura (as formas usam "forma:" + id).
const TRAVA_DA_IDADE := "idade"
const TRAVA_DA_ALTURA := "altura"
const VERSAO := 1
const EXTENSAO := "npc.json"
## Só vão para o arquivo quando preenchidos, para receita antiga continuar igual.
const CAMPOS_QUE_SOMEM: Array[String] = ["modulos", "parentesco", "emblema", "etiquetas", "sorteados", "guardado", "trajes"]
## Travas do sorteio de postura (A19): o que o sorteio não troca.
const TRAVA_DA_POSE := "pose"
const TRAVA_DA_EXPRESSAO := "expressao"
## O sorteio não troca nenhuma camada (A20).
const TRAVA_DAS_CAMADAS := "camadas"
## Travas do que é da pessoa em qualquer idade; as outras (peças, formas, itens...) ficam com a idade delas.
const TRAVAS_DA_PESSOA: Array[String] = ["cor:pele", "cor:cabelo", "cor:olhos", "cor:sobrancelha", "ficha:nome"]
const FICHA_DA_IDADE: Array[String] = ["profissao", "frase"]
const ETIQUETA_MAXIMA := 60
const ETIQUETAS_MAXIMO := 20
const TIPOS: Array[String] = ["personagem", "monstro"]
## Limites que a receita aceita para a altura; cada base tem os seus (PerfilDeBase.altura).
const ALTURA_MINIMA := 0.5
const ALTURA_MAXIMA := 1.5

## Quem é este NPC, para sempre: editar, sortear de novo ou renomear o arquivo não muda. Vazio até a
## receita ser salva pela primeira vez. É por ele que o jogo liga o NPC ao estado (nucleo/estado_npc.gd).
var id: String = ""
var tipo: String = "personagem"
var fonte: String = ""
var estilo: String = ""
## Id do PerfilDeBase. O resto da receita não supõe nada sobre a base.
var base: String = ""
var sexo: String = ""
var semente: int = 0
## Versão do catálogo em que a semente vale (nucleo/versoes_catalogo.gd). Receita sem o campo é da 1.
var catalogo: int = 1
var perfil: String = ""
var classe: String = ""
var regiao: String = ""
## "" ou "adulto" = adulto; "jovem" e "velho" mudam formas, cabelo e roupa só na hora de montar (nucleo/idades.gd);
## "crianca" liga a trava de criança (nucleo/trava_crianca.gd). Fora do arquivo enquanto vazio, para receita antiga
## continuar igual.
var idade: String = ""
## Quanto o personagem inteiro é escalado: 1 = como veio do modelo, 1.05 = 5% mais alto. Fora do arquivo enquanto 1.
## Não é forma (não mexe na malha): é a escala do personagem, com o pé no chão. Criança não usa.
var altura: float = 1.0
## Quem são os pais e os filhos, pelo id fixo dos NPCs: {"pais": [ids], "filhos": [ids]}. Só dado
## (nucleo/familia.gd e nucleo/parentesco.gd). Fora do arquivo enquanto vazio.
var parentesco: Dictionary = {}
## encaixe -> id da peça
var pecas: Dictionary[String, String] = {}
## alvo -> cor
var cores: Dictionary[String, Color] = {}
## nome da forma -> valor, de -1 a 1
var formas: Dictionary[String, float] = {}
## As camadas de quem a pessoa é (tatuagem, bordado...), na ordem: a última fica por cima. Cada uma: {"desenho", "lugar",
## "tamanho", "x", "y", "angulo", "cor", "cor_2", "forca", "espelhar", "sobre"}; só "desenho" é obrigatório. "sorteada":
## true marca as que o sorteio pôs, e só essas ele troca. Quem as mostra é nucleo/camadas.gd. Cicatriz, sujeira e o que
## mais muda no jogo são marcas de estado (nucleo/estado_npc.gd), nunca daqui.
var decalques: Array = []
var travas: PackedStringArray = []
var ficha: Dictionary[String, String] = {"nome": "", "profissao": "", "frase": ""}
var animacoes: PackedStringArray = []
## id do módulo -> o que o NPC tem nele (nucleo/valores_modulos.gd). Módulo desconhecido fica como veio.
var modulos: Dictionary = {}
## Emblema na roupa: {"desenho", "lugar", "cor_1", "cor_2"} (nucleo/emblemas.gd). Fora do arquivo enquanto vazio.
var emblema: Dictionary = {}
## Personalidade e fama: ids conhecidos (nucleo/etiquetas.gd), que pesam no sorteio, ou texto livre. Fora do arquivo
## enquanto vazio. A postura (A19) lê daqui.
var etiquetas: PackedStringArray = []
## O que o sorteio pôs em módulos e no emblema: "modulo/campo" -> texto, "emblema" -> o emblema. Só isto ele troca ou
## tira no sorteio seguinte; o que foi escrito à mão fica. Fora do arquivo enquanto vazio.
var sorteados: Dictionary = {}
## A mesma pessoa na outra idade: {"adulto": {...}} numa criança, com as escolhas de adulto (roupa, perfil, formas, itens,
## emblema...), e {"crianca": {...}} num adulto que já foi criança. Só dado: nada daqui é montado, sorteado nem mostrado.
## Quem guarda e traz de volta é nucleo/infancia.gd. Fora do arquivo enquanto vazio.
var guardado: Dictionary = {}
## Outras roupas do mesmo NPC, assadas junto com ele para o jogo trocar (nucleo/assador.gd): id -> {"nome", "pecas", "cores",
## "emblema"}; só "pecas" é obrigatório. O que o traje não diz (corpo, rosto, cabelo, cores da pessoa) é o da receita. Fora
## do arquivo enquanto vazio.
var trajes: Dictionary = {}
## Pose padrão do NPC parado (id em poses/*.poses.json): braços, costas e cabeça (nucleo/poses.gd). Vazio = a pose natural.
## O que muda durante o jogo (a pose do momento, a expressão do momento, para onde olha) é estado, não receita. Fora do
## arquivo enquanto vazia.
var pose: String = ""
## Expressão padrão do NPC (id em expressoes/*.expressoes.json) e a força dela, de 0 a 1. Vazia = neutro. Fora do
## arquivo enquanto vazia.
var expressao: String = ""
var expressao_forca: float = 1.0
## Campos que esta versão não conhece: voltam iguais para o arquivo.
var desconhecidos: Dictionary = {}
## Problemas da última leitura. Vazio = tudo certo.
var avisos: PackedStringArray = []


## A receita é de criança? Então vale a trava: só peça infantil, sem perfil e sem formas de adulto.
func e_crianca() -> bool:
	return idade == TravaCrianca.IDADE


## Aplica a trava de criança: tira da receita o que criança não pode ter: peça de adulto, perfil, etiquetas, formas,
## emblema, profissão de adulto, o que o perfil sorteou e arma escrita à mão. "infantis" são os ids de peça
## que criança pode vestir (id -> true). Devolve o que tirou, em avisos para mostrar; vazio se
## nada saiu ou se a receita não é de criança. O que sai fica em guardado["adulto"], se ainda não houver nada lá.
func aplicar_trava_de_crianca(infantis: Dictionary) -> PackedStringArray:
	var avisos_da_trava := PackedStringArray()
	if not e_crianca():
		return avisos_da_trava
	var antes := _da_idade()
	var levava := not sorteados.is_empty() or altura != 1.0
	if not emblema.is_empty():
		if emblema != sorteados.get(TRAVA_DO_EMBLEMA):
			avisos_da_trava.append("Criança: tirei o emblema de guilda")
		emblema = {}
	if TravaCrianca.e_profissao_de_adulto(str(ficha.get("profissao", ""))):
		avisos_da_trava.append("Criança: tirei a profissão \"%s\", que é de adulto" % ficha["profissao"])
		ficha["profissao"] = ""
	for encaixe: String in pecas.keys():
		if not infantis.has(pecas[encaixe]):
			avisos_da_trava.append("Criança: tirei %s (%s), que não é peça infantil" % [pecas[encaixe], encaixe])
			pecas.erase(encaixe)
	for traje: Variant in trajes.values():
		var do_traje: Variant = traje.get("pecas") if traje is Dictionary else null
		for encaixe: Variant in do_traje.keys() if do_traje is Dictionary else []:
			if not infantis.has(do_traje[encaixe]):
				avisos_da_trava.append("Criança: tirei %s de um traje, que não é peça infantil" % do_traje[encaixe])
				do_traje.erase(encaixe)
		if traje is Dictionary and traje.erase("emblema"):
			avisos_da_trava.append("Criança: tirei o emblema de guilda de um traje")
	if not perfil.is_empty() or not classe.is_empty():
		avisos_da_trava.append("Criança: tirei o perfil \"%s\", que é de adulto" % " ".join([perfil, classe]).strip_edges())
		perfil = ""
		classe = ""
	if not formas.is_empty():
		avisos_da_trava.append("Criança: tirei as formas, que são de adulto")
		formas.clear()
	altura = 1.0
	if not pose.is_empty() and not TravaCrianca.serve_a_pose(pose):
		avisos_da_trava.append("Criança: tirei a pose \"%s\", que não é de criança" % pose)
		pose = ""
	if not expressao.is_empty() and not TravaCrianca.serve_a_expressao(expressao):
		avisos_da_trava.append("Criança: tirei a expressão \"%s\", que não é de criança" % expressao)
		expressao = ""
		expressao_forca = 1.0
	var de_adulto := decalques.filter(func(c: Variant) -> bool: return not TravaCrianca.serve_a_camada(c))
	if not de_adulto.is_empty():
		if de_adulto.any(func(c: Variant) -> bool: return not (c is Dictionary and c.get("sorteada", false) == true)):
			avisos_da_trava.append("Criança: tirei camadas de adulto (tatuagem, bordado e outras)")
		levava = true
		decalques = decalques.filter(TravaCrianca.serve_a_camada)
	if not etiquetas.is_empty():
		avisos_da_trava.append("Criança: tirei as etiquetas (%s)" % ", ".join(etiquetas))
		etiquetas.clear()
	for campo: String in sorteados.keys():
		tirar_sorteado(campo)
	sorteados.clear()
	for campo: String in TravaCrianca.itens_de_adulto(modulos):
		avisos_da_trava.append("Criança: tirei %s, que é item de adulto" % ValoresModulos.valor(modulos, campo.get_slice("/", 0), campo.get_slice("/", 1)))
		ValoresModulos.tirar_valor(modulos, campo.get_slice("/", 0), campo.get_slice("/", 1))
	if (levava or not avisos_da_trava.is_empty()) and not guardado.has("adulto"):
		antes.erase("idade")
		guardado["adulto"] = antes
	return avisos_da_trava


## Guarda em guardado[lado] ("adulto" ou "crianca") tudo o que é desta idade, e não da pessoa.
func guardar_lado(lado: String) -> void:
	guardado[lado] = _da_idade()


## Põe na receita o que estava em guardado[lado], conferido como um arquivo lido, e o tira de lá. Sem nada guardado, a
## receita fica em branco no que é da idade. Devolve se havia o que trazer. Não mexe no que é da pessoa: base, nome,
## pele, olhos, cabelo (a cor), parentesco e os outros módulos.
func trazer_lado(lado: String) -> bool:
	var havia: bool = guardado.get(lado) is Dictionary
	var d: Dictionary = (guardado[lado] as Dictionary).duplicate(true) if havia else {}
	guardado.erase(lado)
	d["base"] = base
	if lado == TravaCrianca.IDADE:
		d["idade"] = lado
	elif d.get("idade") == TravaCrianca.IDADE:
		d.erase("idade")
	var lida: RefCounted = de_dicionario(d)
	for campo: String in ["pecas", "perfil", "classe", "formas", "altura", "idade", "etiquetas", "emblema", "sorteados", "pose", "trajes"]:
		set(campo, lida.get(campo))
	# As camadas que valem nas duas idades (sardas, por exemplo) e foram postas nesta vêm junto.
	decalques = lida.decalques + decalques.filter(func(c: Variant) -> bool: return TravaCrianca.serve_a_camada(c) and not lida.decalques.has(c))
	if lida.cores.has("roupa"):
		cores["roupa"] = lida.cores["roupa"]
	else:
		cores.erase("roupa")
	for campo: String in FICHA_DA_IDADE:
		ficha[campo] = lida.ficha.get(campo, "")
	var da_pessoa := Array(travas).filter(func(t: String) -> bool: return TRAVAS_DA_PESSOA.has(t))
	travas = PackedStringArray(Array(lida.travas).filter(func(t: String) -> bool: return not TRAVAS_DA_PESSOA.has(t) or da_pessoa.has(t)))
	for trava: String in da_pessoa:
		travar(trava, true)
	for modulo: String in TravaCrianca.modulos_de_item():
		modulos.erase(modulo)
		if lida.modulos.has(modulo):
			modulos[modulo] = lida.modulos[modulo]
	return havia


## O que muda com a idade da pessoa, no formato do arquivo e sem o que está vazio.
func _da_idade() -> Dictionary:
	var d := para_dicionario()
	var saida := {}
	for campo: String in ["pecas", "perfil", "classe", "formas", "altura", "idade", "etiquetas", "emblema", "sorteados", "pose", "travas", "decalques", "trajes"]:
		if d.has(campo) and not (d[campo] is String and d[campo].is_empty()) and not (
				(d[campo] is Dictionary or d[campo] is Array) and d[campo].is_empty()):
			saida[campo] = d[campo]
	if d["cores"].has("roupa"):
		saida["cores"] = {"roupa": d["cores"]["roupa"]}
	var da_ficha := {}
	for campo: String in FICHA_DA_IDADE:
		if not str(ficha.get(campo, "")).is_empty():
			da_ficha[campo] = ficha[campo]
	if not da_ficha.is_empty():
		saida["ficha"] = da_ficha
	var itens := {}
	for modulo: String in TravaCrianca.modulos_de_item():
		if modulos.has(modulo):
			itens[modulo] = modulos[modulo].duplicate(true) if modulos[modulo] is Dictionary else modulos[modulo]
	if not itens.is_empty():
		saida["modulos"] = itens
	return saida


## O que está agora num campo que o sorteio pode preencher: "modulo/campo" ou "emblema". Null se vazio.
func valor_sorteavel(campo: String) -> Variant:
	if campo == TRAVA_DO_EMBLEMA:
		return null if emblema.is_empty() else emblema
	var valor: Variant = ValoresModulos.valor(modulos, campo.get_slice("/", 0), campo.get_slice("/", 1))
	return null if valor is String and valor.is_empty() else valor


## Tira o que o sorteio tinha posto no campo; se alguém já escreveu outra coisa ali, ela fica. O módulo que ficar
## sem nada sai também.
func tirar_sorteado(campo: String) -> void:
	var agora: Variant = valor_sorteavel(campo)
	if agora != null and typeof(agora) == typeof(sorteados.get(campo)) and agora == sorteados[campo]:
		if campo == TRAVA_DO_EMBLEMA:
			emblema = {}
		else:
			var modulo := campo.get_slice("/", 0)
			ValoresModulos.tirar_valor(modulos, modulo, campo.get_slice("/", 1))
			if modulos[modulo]["campos"].is_empty() and ValoresModulos.livres(modulos, modulo).is_empty():
				modulos.erase(modulo)
	sorteados.erase(campo)


## Põe num campo vazio o que o sorteio tirou, e anota que foi ele.
func por_sorteado(campo: String, valor: Variant) -> void:
	if campo == TRAVA_DO_EMBLEMA:
		emblema = valor.duplicate(true)
	elif not ValoresModulos.escrever(modulos, campo.get_slice("/", 0), campo.get_slice("/", 1), valor).is_empty():
		return
	sorteados[campo] = valor.duplicate(true) if valor is Dictionary else valor


func usar_base(perfil_base: PerfilDeBase) -> void:
	base = perfil_base.id
	fonte = perfil_base.fonte
	estilo = perfil_base.estilo
	sexo = perfil_base.sexo


## Veste a peça e tira as que não combinam com ela. Id vazio tira a peça do encaixe.
func vestir(encaixe: String, id: String, perfil_base: PerfilDeBase) -> void:
	if id.is_empty():
		pecas.erase(encaixe)
		return
	for outro: String in pecas.keys():
		if perfil_base.conflitam(encaixe, outro):
			pecas.erase(outro)
	pecas[encaixe] = id


## Nome da trava de uma cor. Peças usam só o nome do encaixe, e "cabelo" é peça e também cor.
static func trava_de_cor(alvo: String) -> String:
	return "cor:" + alvo


## Nome da trava de um campo da ficha.
static func trava_de_ficha(campo: String) -> String:
	return "ficha:" + campo


## Nome da trava de um item: "item:equipamento/mao_direita".
static func trava_de_item(campo: String) -> String:
	return campo if campo == TRAVA_DO_EMBLEMA else "item:" + campo


## Nome da trava de uma forma, de um conjunto (peso_geral): "forma:corpo_peso".
static func trava_de_forma(id: String) -> String:
	return "forma:" + id


func travado(chave: String) -> bool:
	return travas.has(chave)


func travar(chave: String, ligada: bool) -> void:
	var i := travas.find(chave)
	if ligada and i < 0:
		travas.append(chave)
	elif not ligada and i >= 0:
		travas.remove_at(i)


## Acrescenta uma etiqueta, conhecida ou livre, sem repetir.
func por_etiqueta(texto: String) -> void:
	texto = texto.strip_edges().replace("\n", " ").left(ETIQUETA_MAXIMA)
	if not texto.is_empty() and not etiquetas.has(texto) and etiquetas.size() < ETIQUETAS_MAXIMO:
		etiquetas.append(texto)


## Um id que ninguém tem. Não usa a semente: dois NPCs iguais são dois NPCs.
static func novo_id() -> String:
	return "npc_" + Crypto.new().generate_random_bytes(8).hex_encode()


## O id vira nome de arquivo no estado, por isso é simples e não pode ser curto como "con".
static func id_valido(texto: String) -> bool:
	return Dados.id_simples(texto, 8, 64, "_-")


## O id gravado num arquivo de receita, ou "" se não houver.
static func id_do_arquivo(caminho: String) -> String:
	var lida: RefCounted = de_texto(FileAccess.get_file_as_string(caminho))["receita"] if FileAccess.file_exists(caminho) else null
	return lida.id if lida != null else ""


func para_dicionario() -> Dictionary:
	var cores_texto := {}
	for alvo: String in cores:
		cores_texto[alvo] = "#" + cores[alvo].to_html(cores[alvo].a < 1.0)
	var d := {"versao": VERSAO}
	if not id.is_empty():
		d["id"] = id
	d.merge({
		"tipo": tipo,
		"fonte": fonte,
		"estilo": estilo,
		"base": base,
		"sexo": sexo,
		"semente": semente,
		"catalogo": catalogo,
		"perfil": perfil,
		"classe": classe,
		"regiao": regiao,
		"pecas": pecas.duplicate(),
		"cores": cores_texto,
		"formas": formas.duplicate(),
		"decalques": decalques.duplicate(true),
		"travas": Array(travas),
		"ficha": ficha.duplicate(),
		"animacoes": Array(animacoes),
	})
	if not idade.is_empty():
		d["idade"] = idade
	if altura != 1.0:
		d["altura"] = altura
	if not parentesco.is_empty():
		d["parentesco"] = parentesco.duplicate(true)
	if not modulos.is_empty():
		d["modulos"] = modulos.duplicate(true)
	if not emblema.is_empty():
		d["emblema"] = emblema.duplicate(true)
	if not etiquetas.is_empty():
		d["etiquetas"] = Array(etiquetas)
	if not sorteados.is_empty():
		d["sorteados"] = sorteados.duplicate(true)
	if not guardado.is_empty():
		d["guardado"] = guardado.duplicate(true)
	if not trajes.is_empty():
		d["trajes"] = trajes.duplicate(true)
	if not pose.is_empty():
		d["pose"] = pose
	if not expressao.is_empty():
		d["expressao"] = expressao
		if expressao_forca != 1.0:
			d["expressao_forca"] = expressao_forca
	d.merge(desconhecidos.duplicate(true))
	return d


## Aceita receita incompleta ou editada à mão: o que vier errado vira aviso e fica no padrão.
static func de_dicionario(d: Dictionary) -> RefCounted:
	var r: RefCounted = new()
	r._ler(d)
	return r


func _ler(d: Dictionary) -> void:
	var versao: Variant = d.get("versao", VERSAO)
	if not (versao is int or versao is float):
		avisos.append("versao: esperava número")
	elif int(versao) > VERSAO:
		avisos.append("receita da versão %d, mais nova que o plugin (%d)" % [int(versao), VERSAO])
	for campo: String in ["tipo", "fonte", "estilo", "base", "sexo", "perfil", "classe", "regiao", "idade", "pose", "expressao"]:
		if d.has(campo):
			if d[campo] is String:
				set(campo, d[campo])
			else:
				avisos.append("%s: esperava texto" % campo)
	if not TIPOS.has(tipo):
		avisos.append("tipo desconhecido: %s" % tipo)
	if base.is_empty():
		avisos.append("base: falta dizer qual base usar")
	var valor_semente: Variant = d.get("semente", 0)
	if valor_semente is int or valor_semente is float:
		semente = int(valor_semente)
	else:
		avisos.append("semente: esperava número")

	var valor_catalogo: Variant = d.get("catalogo", 1)
	if (valor_catalogo is int or valor_catalogo is float) and valor_catalogo >= 1 and valor_catalogo <= 1000000:
		catalogo = int(valor_catalogo)
	else:
		avisos.append("catalogo: esperava um número a partir de 1")
	if d.get("id", "") is String and (d.get("id", "") == "" or id_valido(d["id"])):
		id = d.get("id", "")
	else:
		avisos.append("id: esperava de 8 a 64 letras minúsculas sem acento, números, _ ou -; ao salvar, ganha outro")

	var lidas: Dictionary = _pegar(d, "pecas", TYPE_DICTIONARY, {})
	for encaixe: Variant in lidas:
		if lidas[encaixe] is String and not lidas[encaixe].is_empty():
			pecas[str(encaixe)] = lidas[encaixe]
		elif lidas[encaixe] != null and not lidas[encaixe] is String:
			avisos.append("pecas.%s: esperava o id da peça" % encaixe)
	var lidas_cores: Dictionary = _pegar(d, "cores", TYPE_DICTIONARY, {})
	for alvo: Variant in lidas_cores:
		if lidas_cores[alvo] is String and Color.html_is_valid(lidas_cores[alvo]):
			cores[str(alvo)] = Color.html(lidas_cores[alvo])
		else:
			avisos.append("cores.%s: esperava #rrggbb" % alvo)
	var lidas_formas: Dictionary = _pegar(d, "formas", TYPE_DICTIONARY, {})
	for nome: Variant in lidas_formas:
		if lidas_formas[nome] is int or lidas_formas[nome] is float:
			formas[str(nome)] = clampf(lidas_formas[nome], -1.0, 1.0)
		else:
			avisos.append("formas.%s: esperava número de -1 a 1" % nome)
	var valor_altura: Variant = d.get("altura", 1.0)
	if valor_altura is int or valor_altura is float:
		altura = clampf(valor_altura, ALTURA_MINIMA, ALTURA_MAXIMA)
	else:
		avisos.append("altura: esperava um número perto de 1")
	var valor_forca: Variant = d.get("expressao_forca", 1.0)
	if valor_forca is int or valor_forca is float:
		expressao_forca = clampf(valor_forca, 0.0, 1.0)
	else:
		avisos.append("expressao_forca: esperava um número de 0 a 1")
	var lida_ficha: Dictionary = _pegar(d, "ficha", TYPE_DICTIONARY, {})
	for campo: Variant in lida_ficha:
		ficha[str(campo)] = str(lida_ficha[campo])
	decalques = Dados.arrumar(_pegar(d, "decalques", TYPE_ARRAY, []))
	for item: Variant in _pegar(d, "travas", TYPE_ARRAY, []):
		travas.append(str(item))
	for item: Variant in _pegar(d, "animacoes", TYPE_ARRAY, []):
		animacoes.append(str(item))
	modulos = Dados.arrumar(_pegar(d, "modulos", TYPE_DICTIONARY, {}))
	emblema = Dados.arrumar(_pegar(d, "emblema", TYPE_DICTIONARY, {}))
	for item: Variant in _pegar(d, "etiquetas", TYPE_ARRAY, []):
		if item is String:
			por_etiqueta(item)
		else:
			avisos.append("etiquetas: esperava textos")
	sorteados = Dados.arrumar(_pegar(d, "sorteados", TYPE_DICTIONARY, {}))
	_ler_parentesco(_pegar(d, "parentesco", TYPE_DICTIONARY, {}))
	guardado = Dados.arrumar(_pegar(d, "guardado", TYPE_DICTIONARY, {}))
	_ler_trajes(_pegar(d, "trajes", TYPE_DICTIONARY, {}))
	if e_crianca():
		avisos.append_array(aplicar_trava_de_crianca(TravaCrianca.infantis_da_base(base)))

	var conhecidos := para_dicionario()
	for campo: Variant in d:
		var vazio_conhecido: bool = campo in CAMPOS_QUE_SOMEM and (d[campo] == null or (d[campo] is Dictionary or d[campo] is Array) and d[campo].is_empty())
		if not conhecidos.has(campo) and campo not in ["id", "idade", "altura", "pose", "expressao", "expressao_forca"] and not vazio_conhecido:
			desconhecidos[campo] = d[campo]


func _ler_trajes(lidos: Dictionary) -> void:
	for id_do_traje: Variant in lidos:
		var traje: Variant = Dados.arrumar(lidos[id_do_traje])
		if not Dados.id_simples(str(id_do_traje), 2, 40):
			avisos.append("trajes.%s: o id só pode ter letras minúsculas sem acento, números e _" % id_do_traje)
		elif not traje is Dictionary or not traje.get("pecas") is Dictionary or traje["pecas"].is_empty():
			avisos.append("trajes.%s: esperava as peças dele em \"pecas\"" % id_do_traje)
		else:
			trajes[str(id_do_traje)] = traje


## Pais e filhos: listas de ids de NPC. Id mal escrito vira aviso e fica de fora; o resto volta igual.
func _ler_parentesco(lido: Dictionary) -> void:
	parentesco = Dados.arrumar(lido)
	for lado: String in ["pais", "filhos"]:
		if not parentesco.has(lado):
			continue
		var ids: Array = []
		var valor: Variant = parentesco[lado]
		if valor is Array:
			for id: Variant in valor:
				if id is String and id_valido(id):
					if not ids.has(id):
						ids.append(id)
				else:
					avisos.append("parentesco.%s: id de NPC inválido: %s" % [lado, str(id).left(40)])
		else:
			avisos.append("parentesco.%s: esperava uma lista de ids" % lado)
		if ids.is_empty():
			parentesco.erase(lado)
		else:
			parentesco[lado] = ids


func _pegar(d: Dictionary, campo: String, tipo_esperado: int, padrao: Variant) -> Variant:
	if not d.has(campo) or d[campo] == null:
		return padrao
	if typeof(d[campo]) == tipo_esperado:
		return d[campo]
	avisos.append("%s: formato inesperado" % campo)
	return padrao


## Sem id, a receita ganha um aqui: o do arquivo que está sendo trocado, se ele tiver, ou um novo.
func salvar(caminho: String) -> Error:
	var antes := id
	if id.is_empty():
		id = id_do_arquivo(caminho)
	if id.is_empty():
		id = novo_id()
	var err := Dados.gravar(caminho, para_dicionario())
	if err != OK:
		id = antes
	return err


## Devolve null se o arquivo não existir ou não for uma receita.
static func carregar(caminho: String) -> RefCounted:
	if not FileAccess.file_exists(caminho):
		return null
	var lida := de_texto(FileAccess.get_file_as_string(caminho))
	if lida["receita"] == null:
		push_warning("Receita ilegível: %s (%s)" % [caminho, lida["erro"]])
	return lida["receita"]


## {"receita", "erro"}: a receita escrita no texto, ou null e o porquê (JSON cortado, por exemplo).
static func de_texto(texto: String) -> Dictionary:
	var lido := Dados.de_texto(texto)
	if lido["dados"] == null:
		return {"receita": null, "erro": lido["erro"]}
	return {"receita": de_dicionario(lido["dados"]), "erro": ""}
