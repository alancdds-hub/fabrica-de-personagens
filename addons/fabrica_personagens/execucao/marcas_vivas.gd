@tool
extends Node
## Camadas e marcas do NPC: põe sobre a pele e a roupa os desenhos da receita (tatuagem, bordado...) e os do estado
## (cicatriz, sujeira, desgaste, ferido, caído, luto, festa), e troca as marcas durante o jogo. O jogo leva só este arquivo,
## o `camadas.gdshaderinc` (na mesma pasta) e um `.json` com os desenhos e as marcas (Desenhos.para_o_jogo o escreve): nada
## do plugin, nada do editor.
##
## Como usar, com o modelo do NPC já pronto (nele ficam gravados os metadados `camadas_mapa` e `camadas`, que o plugin fez):
##   var marcas := MarcasVivas.para(modelo, MarcasVivas.ler(["res://dados/desenhos_e_marcas.json"]))
##   marcas.marcar("sujeira", 0.6)
##   marcas.marcar("cicatriz", 1.0, {"lugar": "antebraco_d"})
##   marcas.tirar("sujeira")
##   marcas.por_estado(estado["marcas"])      # o pedaço "marcas" do .estado.json, de uma vez
## (troque `MarcasVivas` pelo nome em que você deu `preload("marcas_vivas.gd")`.)
##
## Não há malha nem material a mais: todos os desenhos de uma parte (rosto, pele, roupa) viram UMA textura, lida pelo mesmo
## material que já pintava a parte. Cada ponto do corpo guarda onde estava em repouso (CUSTOM0 da malha), e é por ele que o
## desenho acha o lugar, sem UV: não escorrega com forma, pose nem expressão, e um braço nunca copia o outro.
##
## Este arquivo não conhece base nenhuma. Os lugares, as medidas, que material é de que parte e onde o desenho entra no
## shader estão no mapa (dado do perfil da base). O que ele supõe: repouso em T, de frente para +Z, em metros, com os pés em
## y = 0, e os nomes de osso do humanoide do Godot.
##
## Custo: nada por quadro (este nó não tem _process). Trocar uma marca refaz só a textura da parte que mudou, num fio à
## parte; a medida está em docs/RECEITA_NPC.md. `escala` 0.5 faz texturas com um quarto da memória, para NPC de longe.

signal pintou

const PARTES: Array[String] = ["rosto", "pele", "roupa"]
## Tamanho do papel de cada parte, em pontos (com `escala` 1).
const PAPEL := {"rosto": Vector2i(1024, 768), "pele": Vector2i(1024, 1024), "roupa": Vector2i(1024, 1024)}
## As áreas do papel do corpo e da roupa.
const TRONCO := Rect2(0, 0, 768, 512)
const PERNAS := Rect2(0, 512, 768, 512)
const BRACO_E := Rect2(768, 0, 256, 512)
const BRACO_D := Rect2(768, 512, 256, 512)
## Uma área por perna, abaixo das outras: o papel só cresce quando algum desenho as usa (base que diz "pernas" no mapa).
const PERNA_E := Rect2(0, 1024, 512, 512)
const PERNA_D := Rect2(512, 1024, 512, 512)
const PAPEL_COM_PERNAS := 1536
## Sobra nas beiras das áreas, para uma não manchar a outra vista de longe.
const SOBRA := 3.0

const META_MAPA := &"camadas_mapa"
const META_CAMADAS := &"camadas"
const META_ENCAIXE := &"encaixe"
## No NPC assado, as camadas da receita já estão pintadas: parte -> resumo (md5) do desenho que está no material dela.
const META_PRONTAS := &"camadas_prontas"
const NOME_DO_NO := &"MarcasVivas"
const TEXTURAS_GUARDADAS := 24
const IMAGENS_GUARDADAS := 32
## Ossos que o caído deita, com os nomes do humanoide do Godot (os dedos ficam como estão).
const OSSOS_DO_CORPO: Array[String] = ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head", "LeftShoulder", "RightShoulder",
	"LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm", "LeftHand", "RightHand",
	"LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot"]

static var _shaders: Dictionary = {}
## [desenhos, escala] -> textura pronta, a mesma para NPCs iguais.
static var _texturas: Dictionary = {}
## [imagem, cor] -> a imagem tingida, em base64.
static var _imagens: Dictionary = {}

## 1 = papel inteiro; 0.5 = um quarto da memória.
var escala := 1.0
## Desenha num fio à parte (o jogo não espera). Desligado, a troca aparece na hora em que é pedida.
var em_segundo_plano := true
## Quanto custou a última textura, em microssegundos: "fio" (desenhar) e "jogo" (o que parou o jogo).
var ultimo_custo_us := {"fio": 0, "jogo": 0}
## Problemas da última pintura (desenho ou lugar que ninguém conhece).
var avisos: PackedStringArray = []

## O que `ler` devolveu: {"desenhos": {id: ...}, "marcas": {id: ...}}.
var _dados: Dictionary = {}
var _modelo: Node3D
var _mapa: Dictionary = {}
var _camadas: Array = []
## id da marca -> {"intensidade", "lugar"...}
var _marcas: Dictionary = {}
## parte -> [{"malha", "superficie", "material", "encaixe"}]
var _alvos: Dictionary = {}
var _por_parte: Dictionary = {}
var _prontas: Dictionary = {}
var _tarefas: Array[int] = []
## osso -> [rotação, posição], antes de deitar e deitado.
var _ossos_antes: Dictionary = {}
var _ossos_deitados: Dictionary = {}


## Lê os `.json` de desenhos e de marcas e junta tudo. Um id repetido vale o do último arquivo.
static func ler(arquivos: PackedStringArray) -> Dictionary:
	var dados := {"desenhos": {}, "marcas": {}}
	for arquivo: String in arquivos:
		var lido: Variant = JSON.parse_string(FileAccess.get_file_as_string(arquivo)) if FileAccess.file_exists(arquivo) else null
		for grupo: String in dados if lido is Dictionary else {}:
			var lista: Variant = lido.get(grupo, [])
			for d: Variant in lista if lista is Array else []:
				if d is Dictionary and d.get("id") is String:
					dados[grupo][d["id"]] = d
	return dados


## Liga as marcas a um modelo e põe as camadas da receita gravadas nele. Null se o modelo não tem o mapa das camadas.
static func para(modelo: Node3D, dados: Dictionary, escala_: float = 1.0, segundo_plano: bool = true) -> Node:
	if not modelo.has_meta(META_MAPA):
		return null
	var antigo := modelo.get_node_or_null(NodePath(NOME_DO_NO))
	if antigo != null:
		modelo.remove_child(antigo)
		antigo.free()
	var marcas: Node = new()
	marcas.name = NOME_DO_NO
	marcas.escala = escala_
	marcas.em_segundo_plano = segundo_plano
	marcas.ligar(modelo, dados)
	modelo.add_child(marcas)
	return marcas


func ligar(modelo: Node3D, dados: Dictionary) -> void:
	_modelo = modelo
	_dados = dados
	_mapa = modelo.get_meta(META_MAPA)
	_camadas = modelo.get_meta(META_CAMADAS, [])
	_prontas = modelo.get_meta(META_PRONTAS, {})
	if not _camadas.is_empty():
		pintar()


func _notification(o_que: int) -> void:
	if o_que == NOTIFICATION_PREDELETE:
		for tarefa: int in _tarefas:
			WorkerThreadPool.wait_for_task_completion(tarefa)


## Troca as camadas da receita (quem a pessoa é), na ordem: a última fica por cima.
func por_camadas(lista: Array) -> void:
	_camadas = lista.duplicate(true)
	pintar()


## Põe ou muda uma marca. `intensidade` de 0 (tira) a 1; `opcoes` pode dizer "lugar", entre os que a marca oferece. Devolve
## por que não deu, ou "".
func marcar(id: String, intensidade: float = 1.0, opcoes: Dictionary = {}) -> String:
	var marca: Dictionary = _dados.get("marcas", {}).get(id, {})
	if marca.is_empty():
		return "marca: não conheço \"%s\"" % id
	if not serve(marca, _mapa.get("crianca", false)):
		return "marca: \"%s\" não é de criança" % id
	if intensidade <= 0.0:
		_marcas.erase(id)
	else:
		_por_marca(id, marca, intensidade, opcoes)
	pintar()
	return ""


func tirar(id: String) -> void:
	if _marcas.erase(id):
		pintar()


## Todas as marcas de uma vez, no formato do estado: {"sujeira": 0.6, "cicatriz": {"intensidade": 1, "lugar": "testa"}}. O
## que não se conhece, ou não é de criança, fica de fora.
func por_estado(marcas: Dictionary) -> void:
	_marcas = {}
	for id: Variant in marcas:
		var v: Variant = marcas[id]
		var opcoes: Dictionary = v if v is Dictionary else {}
		var quanto: Variant = opcoes.get("intensidade", 1.0) if v is Dictionary else v
		var marca: Dictionary = _dados.get("marcas", {}).get(str(id), {})
		if (quanto is float or quanto is int) and quanto > 0.0 and not marca.is_empty() and serve(marca, _mapa.get("crianca", false)):
			_por_marca(str(id), marca, quanto, opcoes)
	pintar()


func _por_marca(id: String, marca: Dictionary, intensidade: float, opcoes: Dictionary) -> void:
	# Marcas do mesmo grupo (luto e festa) não valem juntas: a última pedida fica.
	if not str(marca.get("grupo", "")).is_empty():
		for outra: String in _marcas.keys():
			if outra != id and _dados["marcas"][outra].get("grupo", "") == marca["grupo"]:
				_marcas.erase(outra)
	var nova := opcoes.duplicate()
	nova["intensidade"] = clampf(intensidade, 0.0, 1.0)
	_marcas[id] = nova


## Tira todas as marcas sem redesenhar (só levanta quem estava caído): para quem vai trocar os materiais do modelo.
func marcas_saem() -> void:
	_marcas = {}
	_deitar()


## Troca já todos os materiais que podem receber camada pelos que sabem lê-las (nada muda na tela): quem assa o NPC faz isto
## uma vez, e o jogo não precisa preparar shader nenhum na primeira marca.
func preparar_materiais() -> void:
	for parte: String in PARTES:
		_alvos_da(parte)


## O resumo do que está pintado em cada parte, para quem assa o NPC gravar em `camadas_prontas`.
func resumo_das_camadas() -> Dictionary:
	var saida := {}
	for parte: String in _por_parte:
		if not _por_parte[parte].is_empty():
			saida[parte] = str(_por_parte[parte]).md5_text()
	return saida


## As marcas de agora, prontas para gravar no estado.
func estado() -> Dictionary:
	return _marcas.duplicate(true)


## A expressão que as marcas pedem: {"id", "forca"}, ou {} (o ferido faz cara de dor). Quem anima o rosto (rosto_vivo.gd)
## a usa se quiser.
func expressao_pedida() -> Dictionary:
	var saida := {}
	for id: String in _marcas:
		var marca := _da_idade(id)
		if marca.get("expressao") is String:
			saida = {"id": marca["expressao"], "forca": float(marca.get("expressao_forca", 1.0)) * lerpf(0.5, 1.0, _marcas[id]["intensidade"])}
	return saida


## Criança só recebe marca que diz o que fazer nela ("crianca": {...}).
static func serve(marca: Dictionary, crianca: bool) -> bool:
	return not crianca or marca.get("crianca") is Dictionary


func _da_idade(id: String) -> Dictionary:
	var marca: Dictionary = _dados["marcas"].get(id, {})
	return marca.get("crianca", {}) if _mapa.get("crianca", false) else marca


# --- De camadas e marcas a desenhos no papel ---

## Os desenhos que as marcas de agora pedem, como camadas, na ordem do arquivo das marcas.
func _camadas_das_marcas() -> Array:
	var saida: Array = []
	for id: String in _dados.get("marcas", {}):
		if not _marcas.has(id):
			continue
		var marca := _da_idade(id)
		var quanto := minf(_marcas[id]["intensidade"], float(marca.get("maximo", 1.0)))
		var troca: bool = marca.get("lugares") is Array and _marcas[id].get("lugar") in marca["lugares"]
		for c: Dictionary in marca.get("camadas", []):
			var de := float(c.get("a_partir_de", 0.0))
			if quanto < de:
				continue
			var nova := c.duplicate()
			nova["forca"] = float(c.get("forca", 1.0)) * lerpf(0.45, 1.0, clampf((quanto - de) / maxf(1.0 - de, 0.01), 0.0, 1.0))
			if troca:
				nova["lugar"] = _marcas[id]["lugar"]
			saida.append(nova)
	return saida


## Refaz o que mudou. As partes que ficariam iguais não são tocadas.
func pintar() -> void:
	avisos.clear()
	var papeis := {}
	for c: Variant in _camadas + _camadas_das_marcas():
		var problema := _carimbar(c, papeis) if c is Dictionary else ""
		# A que veio do sorteio e não cabe nesta roupa só não aparece.
		if not problema.is_empty() and not avisos.has(problema) and not c.get("sorteada", false):
			avisos.append(problema)
	for parte: String in PARTES:
		var svg := _montar_svg(parte, papeis.get(parte, {}))
		if not _por_parte.has(parte) and _prontas.has(parte) and svg.md5_text() == _prontas[parte]:
			_por_parte[parte] = svg  # Já veio pintado do arquivo.
		elif svg != _por_parte.get(parte, "") or (_prontas.has(parte) and not _por_parte.has(parte)):
			_por_parte[parte] = svg
			_pedir(parte, svg)
	_pintar_tecido()
	_deitar()


## Acrescenta aos papéis os pedaços de SVG de uma camada. Devolve o que deu errado, ou "".
func _carimbar(c: Dictionary, papeis: Dictionary) -> String:
	var d: Dictionary = _dados.get("desenhos", {}).get(str(c.get("desenho", "")), {})
	if d.is_empty():
		return "camada: não conheço o desenho \"%s\"" % c.get("desenho", "")
	if _mapa.get("crianca", false) and d.get("crianca", false) != true:
		return "camada: o desenho \"%s\" não é de criança" % c["desenho"]
	var id_lugar := lugar_de(c, d, _mapa.get("lugares", {}))
	var lugar: Dictionary = _mapa.get("lugares", {}).get(id_lugar, {})
	if lugar.is_empty():
		return "camada: esta base não tem o lugar \"%s\"" % id_lugar
	var forca := clampf(_numero(c, "forca", 1.0), 0.0, 1.0)
	if forca <= 0.0:
		return ""
	var parte := "rosto"
	if lugar["parte"] != "rosto":
		parte = "roupa" if str(c.get("sobre", d.get("sobre", "pele"))) == "roupa" else "pele"
	var miolo := _miolo(d, c, parte)
	var papel: Dictionary = papeis.get_or_add(parte, {})
	var tamanho := clampf(_numero(c, "tamanho", 1.0), 0.1, 4.0) * float(d.get("tamanho", 1.0))
	var x := _numero(c, "x", 0.0)
	var y := _numero(c, "y", 0.0)
	var giro := _numero(c, "angulo", 0.0)
	# No lado direito do rosto o desenho vira de lado sozinho, a não ser que ele não possa (letra, por exemplo).
	var vira: bool = c.get("espelhar", false) == true
	if lugar.get("espelhar", false) and d.get("espelha", true):
		vira = not vira
	var espelho := -1.0 if vira else 1.0
	if lugar.has("volta"):
		return _em_volta(str(lugar["volta"]), d, miolo, papel, forca, tamanho, y)
	if parte == "rosto":
		# "rosto_por_cm": pontos do papel por centímetro, para o lado e para baixo; "rosto_zero": o ponto 0,0 dos lugares.
		var k := Vector2(_mapa["rosto_por_cm"][0], _mapa["rosto_por_cm"][1])
		var zero := Vector2(_mapa["rosto_zero"][0], _mapa["rosto_zero"][1])
		# O desenho feito para o corpo entra menor no rosto.
		tamanho *= float(d.get("no_rosto", 1.0))
		_por(papel, "tudo", zero + Vector2(float(lugar["x"]) + x, float(lugar["y"]) + y) * k, k * tamanho, espelho, giro, forca, miolo)
		return ""
	var s := float(_mapa.get("escala", 1.0))
	var cm := tamanho * s / 100.0
	var r := float(lugar["raio"]) * s / 100.0
	if lugar.get("perna") is Dictionary and _mapa.has("perna"):
		var perna: Dictionary = lugar["perna"]
		var r_da_perna := float(perna["raio"]) * s / 100.0
		_na_perna(papel, str(perna["qual"]), deg_to_rad(perna["angulo"]) + x * s / 100.0 / r_da_perna,
			float(_mapa["onde"][2]) * (1.0 - float(perna["ao_longo"])) - y * s / 100.0, Vector2(cm / r_da_perna, cm), espelho, giro, forca,
			miolo, _raio_do_desenho(d) * cm)
	if str(lugar["regiao"]) == "tronco":
		_no_tronco(papel, deg_to_rad(lugar["angulo"]) + x * s / 100.0 / r, _altura_no_tronco(lugar["altura"]) - y * s / 100.0,
			Vector2(cm / r, cm), espelho, giro, forca, miolo, _raio_do_desenho(d) * cm)
		return ""
	var area := BRACO_E if lugar["regiao"] == "braco_e" else BRACO_D
	var longe := float(lugar["ao_longo"]) * float(_mapa["ate_o_punho"]) + y * s / 100.0
	var de_lado := deg_to_rad(lugar["angulo"]) + x * s / 100.0 / r
	var comprimento := float(_mapa["braco"][3])
	var px := fposmod(0.5 + de_lado / TAU, 1.0) * area.size.x
	var k_x := cm / r / TAU * area.size.x
	var largura := _raio_do_desenho(d) * k_x
	for salto: float in [0.0, -area.size.x, area.size.x]:
		if px + salto + largura >= 0.0 and px + salto - largura <= area.size.x:
			_por(papel, lugar["regiao"], area.position + Vector2(px + salto, area.size.y * longe / comprimento),
				Vector2(k_x, cm / comprimento * area.size.y), espelho, giro, forca, miolo)
	return ""


## O lugar de uma camada: o dela, senão o primeiro do desenho que a base tem.
static func lugar_de(c: Dictionary, d: Dictionary, lugares: Dictionary) -> String:
	if not str(c.get("lugar", "")).is_empty():
		return str(c["lugar"])
	for lugar: Variant in d.get("lugares", []):
		if lugares.has(str(lugar)):
			return str(lugar)
	return ""


static func _numero(d: Dictionary, campo: String, padrao: float) -> float:
	var v: Variant = d.get(campo, padrao)
	return float(v) if (v is int or v is float) and is_finite(v) else padrao


## Até onde o desenho chega a partir do centro, em centímetros (com folga para o giro).
static func _raio_do_desenho(d: Dictionary) -> float:
	var tela: Array = d.get("tela", [-5, -5, 10, 10])
	return maxf(absf(float(tela[0])), absf(float(tela[0]) + float(tela[2]))) + maxf(absf(float(tela[1])), absf(float(tela[1]) + float(tela[3])))


func _altura_no_tronco(fracao: float) -> float:
	return lerpf(_mapa["quadril"], _mapa["pescoco"], fracao)


## Um desenho no tronco ou nas pernas: pode ficar metade em cada área, e dar a volta. `por_cm`: radianos e metros por
## centímetro do desenho.
func _no_tronco(papel: Dictionary, angulo: float, alto: float, por_cm: Vector2, espelho: float, giro: float, forca: float,
		miolo: String, raio: float) -> void:
	var topo := float(_mapa["onde"][1])
	var meio := float(_mapa["onde"][2])
	var px := fposmod(angulo / TAU + 0.25, 1.0) * TRONCO.size.x
	var k_x := por_cm.x / TAU * TRONCO.size.x
	var largura := raio / maxf(por_cm.y, 0.00001) * k_x
	for salto: float in [0.0, -TRONCO.size.x, TRONCO.size.x]:
		if px + salto + largura < 0.0 or px + salto - largura > TRONCO.size.x:
			continue
		if alto + raio > meio:
			var k := TRONCO.size.y / (topo - meio)
			_por(papel, "tronco", Vector2(px + salto, (topo - alto) * k), Vector2(k_x, por_cm.y * k), espelho, giro, forca, miolo)
		if alto - raio < meio:
			var k := PERNAS.size.y / meio
			_por(papel, "pernas", Vector2(px + salto, PERNAS.position.y + (meio - alto) * k), Vector2(k_x, por_cm.y * k), espelho, giro, forca, miolo)


## Um desenho numa perna só ("e" ou "d"), que dá a volta nela. `angulo` 0 = a frente; `alto` = metros a partir do chão.
func _na_perna(papel: Dictionary, qual: String, angulo: float, alto: float, por_cm: Vector2, espelho: float, giro: float, forca: float,
		miolo: String, raio: float) -> void:
	var area := PERNA_E if qual == "e" else PERNA_D
	var meio := float(_mapa["onde"][2])
	var px := fposmod(angulo / TAU + 0.5, 1.0) * area.size.x
	var k_x := por_cm.x / TAU * area.size.x
	var k := area.size.y / meio
	var largura := raio / maxf(por_cm.y, 0.00001) * k_x
	for salto: float in [0.0, -area.size.x, area.size.x]:
		if px + salto + largura >= 0.0 and px + salto - largura <= area.size.x:
			_por(papel, "perna_" + qual, area.position + Vector2(px + salto, (meio - alto) * k), Vector2(k_x, por_cm.y * k), espelho, giro,
				forca, miolo)


## Desenho repetido em volta da roupa: na barra (que segue o pano), nos punhos, na frente ou perto do chão.
func _em_volta(volta: String, d: Dictionary, miolo: String, papel: Dictionary, forca: float, tamanho: float, y: float) -> String:
	var s := float(_mapa.get("escala", 1.0))
	var cm := tamanho * s / 100.0
	var passo_do_desenho := float(d.get("passo", 6.0))
	var folga := float(d.get("folga", 2.0)) * cm - y * s / 100.0
	var raio := _raio_do_desenho(d) * cm
	var barra: Array = _mapa.get("barra", [])
	if volta == "frente":
		if barra.is_empty():
			return "camada: esta roupa não tem frente para a faixa"
		var de := _altura_no_tronco(0.93)
		var ate := _no_giro(barra, 0.0) + folga
		var quantos := maxi(int((de - ate) / (passo_do_desenho * cm)), 1)
		for i: int in quantos:
			_no_tronco(papel, 0.0, de - (i + 0.5) * (de - ate) / quantos, Vector2(cm / (0.11 * s), cm), 1.0, 90.0, forca, miolo, raio)
		return ""
	if volta == "punhos":
		var achou := false
		for lado: String in ["braco_e", "braco_d"]:
			var pontas: Array = _mapa.get("punho_" + lado.right(1), [])
			if pontas.is_empty():
				continue
			achou = true
			var area := BRACO_E if lado == "braco_e" else BRACO_D
			var por_metro := area.size.y / float(_mapa["braco"][3])
			var n := maxi(roundi(TAU * float(_mapa.get("raio_do_punho", 0.05)) / (passo_do_desenho * cm)), 4)
			for i: int in n:
				var fracao := (i + 0.5) / n
				_por(papel, lado, area.position + Vector2(fracao * area.size.x, (_no_giro(pontas, fracao) - folga) * por_metro),
					Vector2(area.size.x / n / passo_do_desenho, cm * por_metro), 1.0, 0.0, forca, miolo)
		return "" if achou else "camada: esta roupa não tem punho para o desenho"
	if volta == "barra" and barra.is_empty():
		return "camada: esta roupa não tem barra para o desenho"
	var r := float(_mapa.get("raio_da_barra", 0.18)) if volta == "barra" else 0.16 * s
	var n := maxi(roundi(TAU * r / (passo_do_desenho * cm)), 4)
	for i: int in n:
		var fracao := (i + 0.5) / n
		var alto := folga + (_no_giro(barra, fracao) if volta == "barra" else 0.0)
		_no_tronco(papel, fracao * TAU, alto, Vector2(TAU / n / passo_do_desenho, cm), -1.0 if i % 2 == 1 and d.get("alterna", false) else 1.0,
			0.0, forca, miolo, raio)
	if volta == "chao" and _mapa.has("perna"):
		# Cada perna tem o anel dela.
		var r_da_perna := float(_mapa.get("raio_da_perna", 0.055)) * s
		var na_perna := maxi(roundi(TAU * r_da_perna / (passo_do_desenho * cm)), 4)
		for qual: String in ["e", "d"]:
			for i: int in na_perna:
				_na_perna(papel, qual, (i + 0.5) / na_perna * TAU, folga, Vector2(TAU / na_perna / passo_do_desenho, cm),
					-1.0 if i % 2 == 1 and d.get("alterna", false) else 1.0, 0.0, forca, miolo, raio)
	return ""


## O valor de uma lista de medidas em volta do corpo, na fração da volta, com meio-termo entre duas medidas.
static func _no_giro(medidas: Array, fracao: float) -> float:
	var ponto := fposmod(fracao, 1.0) * medidas.size()
	var i := int(ponto)
	return lerpf(medidas[i % medidas.size()], medidas[(i + 1) % medidas.size()], ponto - i)


## O giro é feito em centímetros, antes de esticar: o desenho girado não entorta.
static func _por(papel: Dictionary, area: String, onde: Vector2, por_cm: Vector2, espelho: float, giro: float, forca: float,
		miolo: String) -> void:
	papel[area] = str(papel.get(area, "")) + "<g transform=\"translate(%.2f,%.2f) scale(%.4f,%.4f) rotate(%.2f)\" opacity=\"%.3f\">%s</g>" % [
		onde.x, onde.y, por_cm.x * espelho, por_cm.y, giro * espelho, forca, miolo]


## O desenho com as cores da camada.
func _miolo(d: Dictionary, c: Dictionary, parte: String) -> String:
	var cores := {}
	for qual: String in ["cor_1", "cor_2"]:
		var pedida := str(c.get("cor" if qual == "cor_1" else "cor_2", ""))
		cores[qual] = Color.html(pedida) if Color.html_is_valid(pedida) else cor_automatica(d.get(qual, "#ffffff"), parte)
	if d.has("svg"):
		var texto := str(d["svg"])
		for qual: String in cores:
			texto = texto.replace("\"%s\"" % qual, "\"#%s\"" % (cores[qual] as Color).to_html(false))
		return texto
	var tela: Array = d.get("tela", [-5, -5, 10, 10])
	return "<image x=\"%s\" y=\"%s\" width=\"%s\" height=\"%s\" xlink:href=\"data:image/png;base64,%s\"/>" % [tela[0], tela[1], tela[2], tela[3],
		_tingida(str(d.get("png", "")), cores["cor_1"] if d.get("tingir", false) else Color.WHITE)]


## A cor que o desenho usa quando a camada não diz: uma fixa ("#rrggbb"), a do cabelo ("cabelo", ou mais escura:
## "cabelo_medio" e "cabelo_escuro"), ou um par [sobre claro, sobre escuro], misturado pelo tom da pele (ou do tecido) deste
## NPC. É o que faz o mesmo desenho se ler em qualquer pele.
func cor_automatica(regra: Variant, parte: String) -> Color:
	var cores: Dictionary = _mapa.get("cores", {})
	if regra is Array and regra.size() == 2:
		var fundo := Color.html(str(cores.get("roupa" if parte == "roupa" else "pele", "#c8a080")))
		var claro := clampf((fundo.get_luminance() - 0.36) / 0.12, 0.0, 1.0)
		return Color.html(str(regra[1])).lerp(Color.html(str(regra[0])), claro)
	if str(regra).begins_with("cabelo"):
		var cor := Color.html(str(cores.get("cabelo", "#4a3024")))
		return cor.darkened({"cabelo_medio": 0.2, "cabelo_escuro": 0.42}.get(str(regra), 0.0))
	return Color.html(str(regra)) if Color.html_is_valid(str(regra)) else Color.WHITE


## O PNG do desenho (que já vem em base64: este arquivo não abre imagem nenhuma) com a cor da camada multiplicada.
static func _tingida(png: String, cor: Color) -> String:
	if cor == Color.WHITE:
		return png
	var chave := [png, cor]
	if not _imagens.has(chave):
		var imagem := Image.new()
		if imagem.load_png_from_buffer(Marshalls.base64_to_raw(png)) != OK:
			return png
		imagem.convert(Image.FORMAT_RGBA8)
		var bytes := imagem.get_data()
		for i: int in range(0, bytes.size(), 4):
			bytes[i] = int(bytes[i] * cor.r)
			bytes[i + 1] = int(bytes[i + 1] * cor.g)
			bytes[i + 2] = int(bytes[i + 2] * cor.b)
		imagem = Image.create_from_data(imagem.get_width(), imagem.get_height(), false, Image.FORMAT_RGBA8, bytes)
		if _imagens.size() >= IMAGENS_GUARDADAS:
			_imagens.clear()
		_imagens[chave] = Marshalls.raw_to_base64(imagem.save_png_to_buffer())
	return _imagens[chave]


static func _montar_svg(parte: String, papel: Dictionary) -> String:
	if papel.is_empty():
		return ""
	var t: Vector2i = PAPEL[parte]
	if papel.has("perna_e") or papel.has("perna_d"):
		t.y = PAPEL_COM_PERNAS
	var texto := "<svg xmlns=\"http://www.w3.org/2000/svg\" xmlns:xlink=\"http://www.w3.org/1999/xlink\" width=\"%d\" height=\"%d\" viewBox=\"0 0 %d %d\">" % [
		t.x, t.y, t.x, t.y]
	if papel.has("tudo"):
		return texto + papel["tudo"] + "</svg>"
	var areas := {"tronco": TRONCO, "pernas": PERNAS, "braco_e": BRACO_E, "braco_d": BRACO_D, "perna_e": PERNA_E, "perna_d": PERNA_D}
	for area: String in areas:
		if papel.has(area):
			var r: Rect2 = areas[area]
			if area.begins_with("braco"):
				r = r.grow_individual(-SOBRA, -SOBRA, 0.0, -SOBRA)
			elif area.begins_with("perna_"):
				r = r.grow_individual(-SOBRA if area == "perna_d" else 0.0, -SOBRA, -SOBRA if area == "perna_e" else 0.0, 0.0)
			else:
				# Entre o tronco e as pernas não há sobra: o desenho continua de um para o outro.
				r = r.grow_individual(0.0, 0.0, -SOBRA, 0.0)
			texto += "<defs><clipPath id=\"%s\"><rect x=\"%s\" y=\"%s\" width=\"%s\" height=\"%s\"/></clipPath></defs><g clip-path=\"url(#%s)\">%s</g>" % [
				area, r.position.x, r.position.y, r.size.x, r.size.y, area, papel[area]]
	return texto + "</svg>"


# --- Do papel à textura ---

func _pedir(parte: String, svg: String) -> void:
	if svg.is_empty():
		_usar(parte, null)
		return
	var chave := [svg, escala]
	if _texturas.has(chave):
		_usar(parte, _texturas[chave])
		return
	if not em_segundo_plano:
		var comeco := Time.get_ticks_usec()
		_chegou(parte, svg, desenhar(svg, escala), Time.get_ticks_usec() - comeco)
		return
	var sobram: Array[int] = []
	for tarefa: int in _tarefas:
		if WorkerThreadPool.is_task_completed(tarefa):
			WorkerThreadPool.wait_for_task_completion(tarefa)
		else:
			sobram.append(tarefa)
	_tarefas = sobram
	_tarefas.append(WorkerThreadPool.add_task(_desenhar_no_fio.bind(parte, svg, escala)))


func _desenhar_no_fio(parte: String, svg: String, escala_: float) -> void:
	var comeco := Time.get_ticks_usec()
	var imagem := desenhar(svg, escala_)
	_chegou.call_deferred(parte, svg, imagem, Time.get_ticks_usec() - comeco)


## O papel pronto para a placa de vídeo: cor já multiplicada pela transparência e versões menores para ver de longe.
static func desenhar(svg: String, escala_: float) -> Image:
	var imagem := Image.new()
	if imagem.load_svg_from_string(svg, escala_) != OK:
		return null
	imagem.convert(Image.FORMAT_RGBA8)
	imagem.premultiply_alpha()
	imagem.generate_mipmaps()
	return imagem


func _chegou(parte: String, svg: String, imagem: Image, custo: int) -> void:
	# Quem pediu outra coisa nesse meio-tempo já tem o desenho novo a caminho.
	if _por_parte.get(parte) != svg or not is_instance_valid(_modelo):
		return
	var comeco := Time.get_ticks_usec()
	var textura: ImageTexture = ImageTexture.create_from_image(imagem) if imagem != null else null
	if textura != null:
		if _texturas.size() >= TEXTURAS_GUARDADAS:
			_texturas.clear()
		_texturas[[svg, escala]] = textura
	_usar(parte, textura)
	ultimo_custo_us = {"fio": custo, "jogo": Time.get_ticks_usec() - comeco}
	pintou.emit()


## Já desenhou tudo o que foi pedido?
func pronto() -> bool:
	return _tarefas.all(func(t: int) -> bool: return WorkerThreadPool.is_task_completed(t))


## Põe a textura nos materiais da parte, trocando-os (uma vez só) pelos que sabem ler camadas.
func _usar(parte: String, textura: Texture2D) -> void:
	if textura == null and not _alvos.has(parte) and not _prontas.has(parte):
		return
	for alvo: Dictionary in _alvos_da(parte):
		var m: ShaderMaterial = alvo["material"]
		m.set_shader_parameter(&"camada_parte", 0.0 if textura == null else (1.0 if parte == "rosto" else 2.0))
		m.set_shader_parameter(&"camada_textura", textura)
		if textura != null and parte != "rosto" and _mapa.has("perna"):
			m.set_shader_parameter(&"camada_alto", 1024.0 * textura.get_height() / maxf(textura.get_width(), 1.0))


func _alvos_da(parte: String) -> Array:
	if _alvos.has(parte):
		return _alvos[parte]
	var lista: Array = []
	for no: Node in _modelo.find_children("*", "MeshInstance3D", true, false):
		var malha := no as MeshInstance3D
		for i: int in malha.mesh.get_surface_count() if malha.mesh != null else 0:
			if parte_da_superficie(malha.mesh, i, _mapa.get("materiais", {})) != parte:
				continue
			var m := com_camadas(malha.get_active_material(i) as ShaderMaterial, _mapa.get("shader", {}))
			if m == null:
				continue
			m.set_shader_parameter(&"camada_onde", _quatro(_mapa["rosto" if parte == "rosto" else "onde"]))
			m.set_shader_parameter(&"camada_braco", _quatro(_mapa["braco"]))
			if parte != "rosto" and _mapa.has("perna") and (parte == "pele" or str(malha.get_meta(META_ENCAIXE, "")) in _mapa.get("perna_em", [])):
				m.set_shader_parameter(&"camada_perna", _quatro(_mapa["perna"]))
			malha.set_surface_override_material(i, m)
			lista.append({"malha": malha, "superficie": i, "material": m, "encaixe": str(malha.get_meta(META_ENCAIXE, ""))})
	_alvos[parte] = lista
	return lista


static func _quatro(v: Array) -> Vector4:
	return Vector4(v[0], v[1], v[2], v[3])


## A que parte a superfície pertence: "rosto", "pele", "roupa" ou "" (cabelo, olhos, itens: camada nenhuma encosta neles).
## `materiais`: parte -> pedaços do nome do material que são dela.
static func parte_da_superficie(malha: Mesh, i: int, materiais: Dictionary) -> String:
	var com_repouso: bool = malha is ArrayMesh and malha.surface_get_format(i) & Mesh.ARRAY_FORMAT_CUSTOM0 != 0
	var material := malha.surface_get_material(i)
	return parte_do_material(material.resource_name, materiais) if com_repouso and material != null else ""


static func parte_do_material(nome: String, materiais: Dictionary) -> String:
	for parte: String in PARTES:
		for pedaco: Variant in materiais.get(parte, []):
			if str(pedaco) in nome:
				return parte
	return ""


## Uma cópia do material que também lê camadas, com tudo o que o original tem (cor, contorno). Null se não há como.
static func com_camadas(de: ShaderMaterial, adaptador: Dictionary = {}) -> ShaderMaterial:
	var shader := shader_com_camadas(de.shader, adaptador) if de != null else null
	if shader == null:
		return null
	var m := de.duplicate() as ShaderMaterial
	m.shader = shader
	return m


## Um shader que já inclui o camadas.gdshaderinc serve como está. Os outros precisam do adaptador da base: uma lista de
## {"depois_de": linha do shader, "por": o que entra depois dela} (ou "antes_de"). Cada shader é feito uma vez só, e o
## arquivo original não muda.
static func shader_com_camadas(original: Shader, adaptador: Dictionary = {}) -> Shader:
	if original == null:
		return null
	if "camadas.gdshaderinc" in original.code:
		return original
	var chave := [original, adaptador]
	if not _shaders.has(chave):
		_shaders[chave] = _adaptar(original, adaptador)
	return _shaders[chave]


static func _adaptar(original: Shader, adaptador: Dictionary) -> Shader:
	if not adaptador.get("trocas") is Array:
		return null
	var codigo := original.code
	# O miolo do shader pode estar num arquivo incluído: entra inteiro, para dar para mexer.
	var inicio := codigo.find("#include \"")
	if inicio >= 0:
		var fim := codigo.find("\"", inicio + 10)
		var caminho := codigo.substr(inicio + 10, fim - inicio - 10)
		if caminho.is_relative_path():
			caminho = original.resource_path.get_base_dir().path_join(caminho).simplify_path()
		var incluido := load(caminho) as ShaderInclude if ResourceLoader.exists(caminho, "ShaderInclude") else null
		if incluido == null:
			return null
		codigo = codigo.substr(0, inicio) + incluido.code + codigo.substr(fim + 1)
	codigo = codigo.replace("\r\n", "\n")
	var pasta := _esta_pasta()
	for troca: Dictionary in adaptador["trocas"]:
		var onde := str(troca.get("depois_de", troca.get("antes_de", "")))
		var por := str(troca.get("por", "")).replace("camadas.gdshaderinc", pasta.path_join("camadas.gdshaderinc"))
		if onde.is_empty() or codigo.count(onde) != 1:
			push_warning("marcas_vivas: o shader %s é outro, e o adaptador da base não serve nele" % original.resource_path)
			return null
		codigo = codigo.replace(onde, onde + "\n" + por if troca.has("depois_de") else por + "\n" + onde)
	var novo := Shader.new()
	novo.code = codigo
	return novo


static func _esta_pasta() -> String:
	# Um objeto deste arquivo diz onde ele está, no plugin ou no jogo.
	var eu: Node = new()
	var pasta: String = (eu.get_script() as Script).resource_path.get_base_dir()
	eu.free()
	return pasta


# --- Roupa de ocasião e queda ---

## Luto e festa: cada peça ganha uma cor do conjunto, guardando a trama e as sombras do tecido.
func _pintar_tecido() -> void:
	var conjunto := {}
	var quanto := 1.0
	for id: String in _marcas:
		var marca := _da_idade(id)
		if marca.get("tecido") is Dictionary:
			conjunto = marca["tecido"]
			quanto = _marcas[id]["intensidade"]
	if conjunto.is_empty() and not _alvos.has("roupa"):
		return
	for alvo: Dictionary in _alvos_da("roupa"):
		var cor := Color(0, 0, 0, 0)
		var opcoes: Array = conjunto.get(alvo["encaixe"], conjunto.get("*", []))
		if not opcoes.is_empty():
			# A mesma pessoa usa sempre a mesma cor da lista.
			cor = Color.html(str(opcoes[int(_mapa.get("semente", 0)) % opcoes.size()]))
			cor.a = clampf(float(conjunto.get("forca", 0.9)) * lerpf(0.6, 1.0, quanto), 0.0, 1.0)
		var m: ShaderMaterial = alvo["material"]
		m.set_shader_parameter(&"camada_tecido", cor)
		var original := (alvo["malha"] as MeshInstance3D).mesh.surface_get_material(alvo["superficie"])
		m.set_shader_parameter(&"camada_brilho", float(_mapa.get("brilho", {}).get(original.resource_name, 0.35)))


## Quem posou o corpo de novo (ou tocou uma animação) chama isto para o caído continuar no chão.
func deitar_de_novo() -> void:
	var antes := _ossos_antes
	_ossos_antes = {}
	_deitar(antes)


## Caído: deita o corpo numa pose parada (só ângulos de osso, que estão na marca). Ao tirar, os ossos voltam a como estavam.
## `antes`: como estava cada osso em que ninguém mexeu desde a última vez que ele foi deitado.
func _deitar(antes: Dictionary = {}) -> void:
	var pose := {}
	for id: String in _marcas:
		var marca := _da_idade(id)
		if marca.get("pose") is Dictionary:
			pose = marca["pose"]
	var esqueleto := _modelo.find_child(str(_mapa.get("esqueleto", "")), true, false) as Skeleton3D
	if esqueleto == null or pose.is_empty() == _ossos_antes.is_empty():
		return
	if pose.is_empty():
		for i: int in _ossos_antes:
			esqueleto.set_bone_pose_rotation(i, _ossos_antes[i][0])
			esqueleto.set_bone_pose_position(i, _ossos_antes[i][1])
		_ossos_antes = {}
		_parar_molas(false)
		return
	for nome: String in OSSOS_DO_CORPO:
		var i := esqueleto.find_bone(nome)
		if i < 0:
			continue
		var agora := [esqueleto.get_bone_pose_rotation(i), esqueleto.get_bone_pose_position(i)]
		_ossos_antes[i] = antes[i] if antes.has(i) and agora == _ossos_deitados.get(i) else agora
		esqueleto.reset_bone_pose(i)
		var angulos: Variant = pose.get("ossos", {}).get(nome)
		if angulos is Array and angulos.size() == 3:
			# Giro nos eixos do osso pai em repouso, como nas poses do plugin.
			var pai := esqueleto.get_bone_parent(i)
			var base := esqueleto.get_bone_global_rest(pai).basis.get_rotation_quaternion() if pai >= 0 else Quaternion()
			esqueleto.set_bone_pose_rotation(i, base.inverse() * Quaternion.from_euler(Vector3(angulos[0], angulos[1], angulos[2]) * (PI / 180.0))
				* base * esqueleto.get_bone_rest(i).basis.get_rotation_quaternion())
	var quadril := esqueleto.find_bone("Hips")
	if quadril >= 0:
		var repouso := esqueleto.get_bone_global_rest(quadril).origin
		# O esqueleto pode estar levantado pelo salto: quem está deitado não usa o salto.
		var no_chao := Vector3(repouso.x, float(pose.get("altura", 0.1)) * float(_mapa.get("escala", 1.0)) - esqueleto.position.y, repouso.z)
		var pai := esqueleto.get_bone_parent(quadril)
		esqueleto.set_bone_pose_position(quadril, esqueleto.get_bone_global_rest(pai).affine_inverse() * no_chao if pai >= 0 else no_chao)
	for i: int in _ossos_antes:
		_ossos_deitados[i] = [esqueleto.get_bone_pose_rotation(i), esqueleto.get_bone_pose_position(i)]
	_parar_molas(true)
	# As molas podem nascer só quando o modelo entra na cena.
	_parar_molas.call_deferred(true)


## Deitado, as molas (saia, cabelo) puxariam o pano para dentro do chão: ficam paradas, e o pano fica como está em repouso.
func _parar_molas(parar: bool) -> void:
	if not is_instance_valid(_modelo) or parar == _ossos_antes.is_empty():
		return
	var esqueleto := _modelo.find_child(str(_mapa.get("esqueleto", "")), true, false) as Skeleton3D
	for no: Node in esqueleto.get_children(true):
		if no is SkeletonModifier3D:
			no.active = not parar
	for no: Node in _modelo.get_children():
		if &"spring_bones" in no:
			no.process_mode = Node.PROCESS_MODE_DISABLED if parar else Node.PROCESS_MODE_INHERIT
	if parar:
		for i: int in esqueleto.get_bone_count():
			var nome := esqueleto.get_bone_name(i)
			if not _ossos_antes.has(i) and not nome.begins_with("Left") and not nome.begins_with("Right"):
				esqueleto.reset_bone_pose(i)
