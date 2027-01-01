@tool
extends RefCounted
## Idades do NPC: jovem, adulto e velho, da mesma receita. A receita guarda só `idade` ("" ou "adulto" = como foi
## feito; "jovem"; "velho"; "crianca" é outra coisa e tem a trava própria). O que cada idade muda não é gravado na
## receita: é somado na hora de montar, por cima do que a pessoa tem. Por isso trocar a idade mantém a pessoa
## reconhecível (mesmas peças, cores e formas dela) e voltar a Adulto traz de volta exatamente o que era.
##
## O que cada idade muda é dado (idades/*.idades.json, as do plugin e as do projeto): quanto anda cada forma, a
## altura, o quanto o cabelo e a sobrancelha vão ao grisalho ou ao branco e o quão sóbrias ficam a pele e a roupa.
## Formato em docs/RECEITA_NPC.md.

const Configuracao := preload("configuracao.gd")
const Dados := preload("dados.gd")
const PerfilDeBase := preload("perfil_de_base.gd")
const PerfilDeSorteio := preload("perfil_de_sorteio.gd")

const EXTENSAO := ".idades.json"
const ADULTO := "adulto"
const JOVEM := "jovem"
## Sem a idade pedida no arquivo, o NPC é adulto.
const PADRAO := ADULTO

static var _do_projeto: RefCounted

## id -> a idade, como está no arquivo.
var idades: Dictionary[String, Dictionary] = {}
## Arquivos que não deu para ler.
var erros: PackedStringArray = []


## Com o mesmo id, vale a idade da pasta do projeto.
func _init(pastas: Array[String] = [Configuracao.PASTA_IDADES_DO_PLUGIN, Configuracao.pasta_idades()]) -> void:
	for pasta: String in pastas:
		if not DirAccess.dir_exists_absolute(pasta):
			continue
		for arquivo: String in DirAccess.get_files_at(pasta):
			if arquivo.ends_with(EXTENSAO):
				_ler_arquivo(pasta.path_join(arquivo))


## As do plugin e do projeto, lidas uma vez. "de_novo" relê os arquivos.
static func do_projeto(de_novo: bool = false) -> RefCounted:
	if _do_projeto == null or de_novo:
		_do_projeto = new()
	return _do_projeto


func _ler_arquivo(caminho: String) -> void:
	var lido := Dados.de_texto(FileAccess.get_file_as_string(caminho))
	var d: Dictionary = lido["dados"] if lido["dados"] != null else {}
	if not d.get("idades") is Array:
		erros.append("%s: esperava {\"idades\": [...]} %s" % [caminho.get_file(), lido["erro"]])
		return
	for e: Variant in d["idades"]:
		if e is Dictionary and Dados.id_simples(str(e.get("id", "")), 2, 24):
			idades[str(e["id"])] = e
		else:
			erros.append("%s: idade sem id válido" % caminho.get_file())


## As idades que a tela oferece, da mais nova à mais velha (a adulta inclusive).
func lista() -> Array[Dictionary]:
	var saida: Array[Dictionary] = []
	for id: String in idades:
		saida.append(idades[id])
	saida.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("ordem", 0)) < int(b.get("ordem", 0)) if a.get("ordem") != b.get("ordem") else str(a["id"]) < str(b["id"]))
	return saida


## A idade conhecida pelo id, ou {}.
func achar(id: String) -> Dictionary:
	return idades.get(id, {})


## O id que vale para a receita: "adulto" quando está vazio, é criança ou é uma idade que ninguém conhece.
func id_de(idade: String) -> String:
	return idade if idades.has(idade) else ADULTO


func nome_de(id: String, sexo: String) -> String:
	var d := achar(id)
	var nome := str(d.get("nome", id.capitalize()))
	return str(d.get("nome_f", nome)) if sexo == "f" else nome


## Quanto esta idade soma em cada forma, para o sexo dado. Não está na receita: o montador soma na hora.
func formas_de(id: String, sexo: String) -> Dictionary[String, float]:
	var saida: Dictionary[String, float] = {}
	var d := achar(id)
	for chave: String in ["formas", "formas_" + sexo]:
		var lidas: Variant = d.get(chave)
		if lidas is Dictionary:
			for nome: Variant in lidas:
				if lidas[nome] is int or lidas[nome] is float:
					saida[str(nome)] = saida.get(str(nome), 0.0) + float(lidas[nome])
	return saida


## Por quanto a altura da pessoa é multiplicada nesta idade (1 = igual).
func altura_de(id: String) -> float:
	var valor: Variant = achar(id).get("altura", 1.0)
	return clampf(float(valor), 0.5, 1.5) if valor is int or valor is float else 1.0


## Que idades têm os filhos de alguém desta idade: id da idade do filho -> peso. Sem "gera", o filho tem a mesma idade
## (ou a de adulto, se a idade dos pais não existe): filho nunca é mais velho que os pais.
func gera_de(id: String) -> Dictionary:
	var lida: Variant = achar(id).get("gera")
	var tabela := {}
	if lida is Dictionary:
		for filho: Variant in lida:
			if idades.has(str(filho)) and (lida[filho] is int or lida[filho] is float) and float(lida[filho]) > 0.0:
				tabela[str(filho)] = float(lida[filho])
	return tabela if not tabela.is_empty() else {id if idades.has(id) else ADULTO: 1.0}


## Onde a idade fica na fila, da mais nova (1) à mais velha; idade que não existe vale como adulta.
func ordem_de(id: String) -> int:
	return int(achar(id_de(id)).get("ordem", 0))


## O peso de cada idade no sorteio, para o perfil dado: o do arquivo, trocado pelo do perfil onde ele diz.
func pesos_do_sorteio(perfil_npc: PerfilDeSorteio) -> Dictionary[String, float]:
	var pesos: Dictionary[String, float] = {}
	for d: Dictionary in lista():
		var id := str(d["id"])
		var peso: Variant = d.get("peso", 0.0)
		pesos[id] = maxf(float(peso), 0.0) if peso is int or peso is float else 0.0
		if perfil_npc != null and perfil_npc.idades.has(id):
			pesos[id] = maxf(float(perfil_npc.idades[id]), 0.0)
	return pesos


## As cores com que a pessoa aparece nesta idade: as da receita, mexidas só no que a idade pede (cabelo e
## sobrancelha grisalhos, pele e roupa mais sóbrias). Adulto devolve a mesma lista, sem tocar em nada.
func cores_da(cores: Dictionary[String, Color], idade: String, semente: int, perfil: PerfilDeBase) -> Dictionary[String, Color]:
	var id := id_de(idade)
	var d := achar(id)
	if id == ADULTO or d.is_empty():
		return cores
	var saida: Dictionary[String, Color] = cores.duplicate()
	var cabelo: Variant = d.get("cabelo")
	var grisalho: Dictionary = _jeito_do_cabelo(cabelo, semente) if cabelo is Array else {}
	if not grisalho.is_empty():
		for alvo: String in ["cabelo", "sobrancelha"]:
			if not perfil.alvos_de_cor.has(alvo):
				continue
			var quanto := float(grisalho["mistura"])
			if alvo == "sobrancelha" and d.get("sobrancelha") is Dictionary:
				quanto = clampf(float(d["sobrancelha"].get("mistura", quanto)), 0.0, 1.0)
			saida[alvo] = _origem(cores, alvo, perfil).lerp(grisalho["cor"], quanto)
	for alvo: String in ["pele", "roupa"]:
		var ajuste: Variant = d.get(alvo)
		if not ajuste is Dictionary or not perfil.alvos_de_cor.has(alvo):
			continue
		if alvo == "roupa" and not cores.has(alvo) and Color.html_is_valid(str(ajuste.get("sem_cor", ""))):
			saida[alvo] = Color.html(str(ajuste["sem_cor"]))
			continue
		var origem := _origem(cores, alvo, perfil)
		saida[alvo] = Color.from_hsv(origem.h, clampf(origem.s * float(ajuste.get("saturacao", 1.0)), 0.0, 1.0),
			clampf(origem.v * float(ajuste.get("valor", 1.0)), 0.0, 1.0), origem.a)
	return saida


## Entre os jeitos de envelhecer o cabelo (grisalho, branco), o desta semente: sempre o mesmo para a mesma pessoa.
func _jeito_do_cabelo(jeitos: Array, semente: int) -> Dictionary:
	var validos: Array[Dictionary] = []
	var total := 0.0
	for jeito: Variant in jeitos:
		if jeito is Dictionary and Color.html_is_valid(str(jeito.get("para", ""))):
			validos.append({"cor": Color.html(str(jeito["para"])), "mistura": clampf(float(jeito.get("mistura", 0.8)), 0.0, 1.0),
				"peso": maxf(float(jeito.get("peso", 1.0)), 0.0)})
			total += validos.back()["peso"]
	if validos.is_empty() or total <= 0.0:
		return {}
	var numero := ("%d cabelo_da_idade" % semente).md5_buffer().decode_u32(0)
	var ponto := numero / 4294967296.0 * total
	for jeito: Dictionary in validos:
		ponto -= jeito["peso"]
		if ponto < 0.0:
			return jeito
	return validos.back()


static func _origem(cores: Dictionary[String, Color], alvo: String, perfil: PerfilDeBase) -> Color:
	if cores.has(alvo):
		return cores[alvo]
	# A sobrancelha sem cor própria acompanha o cabelo, como no sorteio.
	if alvo == "sobrancelha" and cores.has("cabelo"):
		return cores["cabelo"]
	return perfil.cor_da_textura.get(alvo, Color.WHITE)
