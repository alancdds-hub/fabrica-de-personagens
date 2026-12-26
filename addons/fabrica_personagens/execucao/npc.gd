extends Node3D
## O NPC pronto, como o jogo o usa: a cena que o plugin assou tem este script na raiz e tudo o que é dele dentro (roupa,
## rosto, ossos, molas, itens, camadas, ficha e módulos). O jogo só chama as funções daqui; os nomes e o que elas devolvem
## não mudam quando o plugin mudar a cena por dentro (docs/RECEITA_NPC.md, "NPC assado").
##
##   const Npc := preload("res://addons/fabrica_personagens/execucao/npc.gd")
##   var ana := Npc.por(self, "res://npcs/ana_1f2e/ana.scn", $Praca/Banca.global_transform) as Npc
##   ana.expressao("feliz", 0.7)
##   ana.olhar_para(jogador.global_position)
##   ana.marcar("sujeira", 0.6)
##   ana.vestir("festa")                                   # um dos trajes(), já assado
##   ana.por_item("mao_direita", "espada")
##   print(ana.ficha()["nome"], ana.modulos())
##   ana.salvar_estado("user://npcs")                      # e carregar_estado() depois de pôr de novo
##   ana.usar_animador($AnimationPlayer)                   # quem toca as animações do corpo dele
##
## O que pode dar errado devolve um texto com o porquê ("" = deu certo) e não muda nada. Criança só aceita traje infantil
## completo e item, marca e expressão de criança, venha o pedido de onde vier.
##
## Longe da câmera o NPC para de balançar e de piscar e anima menos vezes por segundo (distancias.json, nesta pasta).

const RostoVivo := preload("rosto_vivo.gd")
const MarcasVivas := preload("marcas_vivas.gd")
const ItensVivos := preload("itens_vivos.gd")

const NOME_DO_MODELO := "Modelo"
const NOME_DAS_MOLAS := "Molas"
const META_DO_NPC := &"npc"
const META_DO_TRAJE := &"traje"
const META_DE_CRIANCA := &"crianca"
const FORMATO_DO_ESTADO := "fabrica_estado"
const ARQUIVO_DAS_DISTANCIAS := "distancias.json"
const METAS_DO_TRAJE: Array[StringName] = [&"camadas_mapa", &"camadas", &"camadas_prontas", META_DO_TRAJE]

## O traje pedido chegou e está no corpo ("" = a roupa de sempre).
signal vestiu(traje: String)

## O que o plugin assou junto com o modelo. O jogo lê pelas funções.
@export_storage var dados: Dictionary = {}

## Desligado, o NPC faz tudo em qualquer distância (cena de conversa, criação de personagem).
var poupar_de_longe := true:
	set(valor):
		poupar_de_longe = valor
		_usar_faixa(-1)

## {"conferir_a_cada", "folga", "faixas"}, de distancias.json. Vale para todos os NPCs; o jogo pode trocar.
static var distancias: Dictionary = {}
## Desenhos e marcas, lidos uma vez por pasta.
static var _desenhos: Dictionary = {}

var _rosto: Node
var _marcas: Node
var _modulos_mudados: Dictionary = {}
var _itens: Dictionary = {}
var _traje := ""
var _traje_pedido := ""
var _arquivo_pedido := ""
var _expressao := ["neutro", 1.0]
var _da_marca := false
var _animador: AnimationMixer
var _faixa := -1
var _passo := 0.0
## Longe, mas ainda com balanço: rosto e molas andam junto com a animação, para o esqueleto só ser refeito uma vez por passo.
var _tudo_no_passo := false
var _acumulado := 0.0
var _falta_o_passo := 0.0
var _falta_conferir := 0.0


## Põe um NPC assado na cena: `cena` é o caminho do .scn ou a PackedScene já carregada. Null se não for um NPC.
static func por(pai: Node, cena: Variant, onde: Transform3D = Transform3D.IDENTITY) -> Node3D:
	var pacote: PackedScene = cena if cena is PackedScene else (load(str(cena)) as PackedScene if ResourceLoader.exists(str(cena)) else null)
	var npc := pacote.instantiate() if pacote != null else null
	if npc == null or npc.get_script() == null or not (npc.get_script() as Script).resource_path.ends_with("/npc.gd"):
		push_warning("Não é um NPC assado: %s" % cena)
		if npc != null:
			npc.free()
		return null
	npc.transform = onde
	pai.add_child(npc)
	return npc


func _ready() -> void:
	if dados.is_empty():
		set_process(false)
		return
	_itens = dados["itens"]["postos"].duplicate()
	var do_rosto: Dictionary = dados["rosto"]
	_expressao = [do_rosto["expressao"], do_rosto["forca"]]
	_ligar_o_rosto()
	# Cada um confere a distância num quadro diferente.
	_falta_conferir = fposmod(get_instance_id() * 0.037, 0.25)


func _process(passou: float) -> void:
	if not _arquivo_pedido.is_empty():
		_ver_se_o_traje_chegou()
	_acumulado += passou
	_falta_o_passo -= passou
	if _falta_o_passo <= 0.0001:
		_falta_o_passo = maxf(_falta_o_passo + _passo, 0.0)
		if _animador != null and _animador.active:
			_animador.advance(_acumulado)
		if _tudo_no_passo:
			if _rosto != null:
				_rosto._process(_acumulado)
			esqueleto().advance(_acumulado)
		_acumulado = 0.0
	_falta_conferir -= passou
	if _falta_conferir <= 0.0:
		_conferir_distancia()


# --- Rosto ---

## Muda a expressão. `forca` de 0 a 1; `transicao`, quanto demora em segundos. Id que o NPC não tem vira neutro.
func expressao(id: String, forca: float = 1.0, transicao: float = 0.2) -> void:
	if not dados["rosto"]["expressoes"].has(id):
		id = "neutro"
	_expressao = [id, forca]
	_da_marca = false
	if _rosto != null:
		_rosto.expressao(id, forca, transicao)


## As expressões deste NPC (criança não tem as de adulto).
func expressoes() -> PackedStringArray:
	return PackedStringArray(dados["rosto"]["expressoes"].keys())


## Pisca agora. Sozinho ele já pisca de tempos em tempos, quando está perto da câmera.
func piscar() -> void:
	if _rosto != null:
		_rosto.piscar()


## Olhos e cabeça seguem o ponto (no espaço do mundo). Chame a cada quadro se o alvo anda.
func olhar_para(ponto: Vector3) -> void:
	if _rosto != null:
		_rosto.olhar_para(ponto)


func parar_de_olhar() -> void:
	if _rosto != null:
		_rosto.parar_de_olhar()


# --- Marcas de estado (cicatriz, sujeira, ferido, caído, luto, festa...) ---

## Põe ou muda uma marca. `opcoes` pode dizer {"lugar": ...}. Devolve por que não deu, ou "".
func marcar(id: String, intensidade: float = 1.0, opcoes: Dictionary = {}) -> String:
	if intensidade <= 0.0:
		tirar_marca(id)
		return ""
	var problema: String = _ligar_as_marcas().marcar(id, intensidade, opcoes) if _tem_marcas() else "este NPC não aceita marcas"
	_cara_da_marca()
	return problema


func tirar_marca(id: String) -> void:
	if _marcas != null:
		_marcas.tirar(id)
		_cara_da_marca()


## As marcas de agora: {"sujeira": {"intensidade": 0.6}, ...}.
func marcas() -> Dictionary:
	return _marcas.estado() if _marcas != null else {}


# --- Roupa ---

## Os trajes assados deste NPC: id -> nome. O "" é a roupa de sempre.
func trajes() -> Dictionary:
	var saida := {"": "Roupa de sempre"}
	for id: String in dados["trajes"]:
		saida[id] = dados["trajes"][id]["nome"]
	return saida


func traje() -> String:
	return _traje


## Troca a roupa, guardando rosto, cabelo, itens, marcas, expressão e a animação que está tocando. O traje é lido em segundo
## plano; o sinal `vestiu` avisa quando está no corpo. Devolve por que não deu, ou "".
func vestir(id: String) -> String:
	if not id.is_empty() and not dados["trajes"].has(id):
		return "este NPC não tem o traje \"%s\"" % id
	_traje_pedido = id
	if id == _traje:
		_arquivo_pedido = ""
		return ""
	var arquivo: String = dados["cena"] if id.is_empty() else dados["trajes"][id]["cena"]
	if not ResourceLoader.exists(arquivo, "PackedScene"):
		_traje_pedido = _traje
		return "falta o arquivo do traje (%s)" % arquivo
	ResourceLoader.load_threaded_request(arquivo, "PackedScene")
	_arquivo_pedido = arquivo
	return ""


## O mesmo que vestir(), sem esperar outro quadro (para ao pôr o NPC na cena, atrás de uma tela de espera).
func vestir_ja(id: String) -> String:
	var problema := vestir(id)
	if problema.is_empty() and not _arquivo_pedido.is_empty():
		_ver_se_o_traje_chegou(true)
	return problema if not problema.is_empty() or _traje == id else "o traje \"%s\" não serve neste NPC" % id


# --- Itens ---

## Onde este NPC carrega coisas: "mao_direita", "mao_esquerda", "capa" (costas), "cabeca_topo", "acessorio_1" (cintura)...
func lugares_de_item() -> PackedStringArray:
	return PackedStringArray(dados["itens"]["lugares"].keys())


## O que está em cada lugar: lugar -> id do item.
func itens() -> Dictionary:
	return _itens.duplicate()


## Põe um item (o id, ou um texto que fale dele, como nos módulos) no lugar, trocando o que estava lá. O módulo de
## equipamento acompanha, e vai no estado. Devolve por que não deu, ou "".
func por_item(lugar: String, item: String) -> String:
	var lugares: Dictionary = dados["itens"]["lugares"]
	if not lugares.has(lugar):
		return "não conheço o lugar \"%s\"; use %s" % [lugar, ", ".join(lugares_de_item())]
	var id := ItensVivos.achar(item, dados["comum"])
	var malha := ItensVivos.malha(id, dados["comum"]) if not id.is_empty() else null
	if malha == null:
		return "não conheço o item \"%s\"" % item
	if e_crianca() and malha.get_meta(ItensVivos.META).get("infantil", false) != true:
		return "o item \"%s\" não é de criança" % id
	var problema := ItensVivos.por(esqueleto(), dados["itens"], lugar, id, malha)
	if problema.is_empty():
		_itens[lugar] = id
		_escrever_modulo(lugares[lugar]["campo"], item)
		_deitar_de_novo()
	return problema


func tirar_item(lugar: String) -> void:
	if dados["itens"]["lugares"].has(lugar):
		if _itens.erase(lugar):
			ItensVivos.tirar(esqueleto(), dados["itens"], lugar)
			_deitar_de_novo()
		_escrever_modulo(dados["itens"]["lugares"][lugar]["campo"], "")


# --- Quem ele é ---

## Nome, profissão, frase, sexo, idade, perfil, região, etiquetas, parentesco... {"id", "nome", ...}. É o mesmo que está no
## .ficha.json ao lado da cena, sem os módulos.
func ficha() -> Dictionary:
	return dados["ficha"].duplicate(true)


## O id fixo, o mesmo da receita.
func id() -> String:
	return dados["ficha"]["id"]


func e_crianca() -> bool:
	return dados["crianca"]


## Os módulos como estão agora: os da receita com o que mudou no jogo por cima. O formato é o da receita.
func modulos() -> Dictionary:
	var soma: Dictionary = dados["modulos"].duplicate(true)
	for modulo: String in _modulos_mudados:
		if not soma.get(modulo) is Dictionary:
			soma[modulo] = {}
		for parte: String in _modulos_mudados[modulo]:
			var novo: Variant = _modulos_mudados[modulo][parte]
			if novo is Dictionary and soma[modulo].get(parte) is Dictionary:
				soma[modulo][parte].merge(novo.duplicate(true), true)
			elif parte != "versao" or not soma[modulo].has("versao"):
				soma[modulo][parte] = novo.duplicate(true) if novo is Dictionary else novo
	return soma


## Muda um campo de um módulo só neste jogo (vai no estado; a cena fica como está). "" diz que ele perdeu o que tinha.
func mudar_modulo(modulo: String, campo: String, valor: Variant) -> void:
	_escrever_modulo("%s/%s" % [modulo, campo], valor)


## O retrato de uma expressão, ou o da expressão dele. Null se o NPC foi assado sem retratos.
func retrato(id_da_expressao: String = "") -> Texture2D:
	var arquivos: Dictionary = dados["retratos"]
	var arquivo := str(arquivos.get(id_da_expressao, arquivos.get(dados["rosto"]["expressao"], arquivos.get("neutro", ""))))
	return load(arquivo) as Texture2D if ResourceLoader.exists(arquivo, "Texture2D") else null


# --- Estado: o que muda durante o jogo ---

## Tudo o que mudou nele, para o jogo gravar onde quiser: só texto e número, no formato do .estado.json.
func estado() -> Dictionary:
	var e := {"formato": FORMATO_DO_ESTADO, "versao": 1, "npc": id(), "modulos": _modulos_mudados.duplicate(true)}
	var postas := marcas()
	if not postas.is_empty():
		e["marcas"] = postas
	if not _traje_pedido.is_empty():
		e["traje"] = _traje_pedido
	return e


## Põe o NPC como o estado diz. O que falta no estado volta a como saiu da fábrica, e o que ele não aceita fica de fora.
## Devolve por que não deu (o estado é de outro NPC, por exemplo), ou "".
func por_estado(e: Dictionary) -> String:
	if e.get("npc") != id():
		return "o estado é de outro NPC (%s)" % e.get("npc", "sem id")
	_modulos_mudados = {}
	var lidos: Variant = e.get("modulos", {})
	for modulo: Variant in lidos if lidos is Dictionary else {}:
		if lidos[modulo] is Dictionary:
			_modulos_mudados[str(modulo)] = lidos[modulo].duplicate(true)
	_arrumar_itens()
	var postas: Variant = e.get("marcas", {})
	if _marcas != null or (postas is Dictionary and not postas.is_empty() and _tem_marcas()):
		_ligar_as_marcas().por_estado(postas if postas is Dictionary else {})
		_cara_da_marca()
	return vestir(str(e.get("traje", "")))


## Grava o estado em `<pasta>/<id>.estado.json`.
func salvar_estado(pasta: String) -> Error:
	DirAccess.make_dir_recursive_absolute(pasta)
	var arquivo := FileAccess.open(pasta.path_join(id() + ".estado.json"), FileAccess.WRITE)
	if arquivo == null:
		return FileAccess.get_open_error()
	arquivo.store_string(JSON.stringify(estado(), "\t", false))
	return OK


## Lê e põe o que salvar_estado() gravou. Devolve por que não deu, ou "" (também quando não há nada gravado).
func carregar_estado(pasta: String) -> String:
	var caminho := pasta.path_join(id() + ".estado.json")
	if not FileAccess.file_exists(caminho):
		return ""
	var lido: Variant = JSON.parse_string(FileAccess.get_file_as_string(caminho))
	return por_estado(_inteiros(lido)) if lido is Dictionary else "não consegui ler %s" % caminho


## O JSON só tem número com vírgula: 3.0 volta a ser 3, como estava ao gravar.
static func _inteiros(valor: Variant) -> Variant:
	if valor is float and valor == floorf(valor) and absf(valor) < 1e15:
		return int(valor)
	if valor is Dictionary:
		for chave: Variant in valor:
			valor[chave] = _inteiros(valor[chave])
	elif valor is Array:
		for i: int in valor.size():
			valor[i] = _inteiros(valor[i])
	return valor


# --- Corpo ---

## O esqueleto, com os ossos do humanoide do Godot. É o mesmo nó o tempo todo, também depois de vestir().
func esqueleto() -> Skeleton3D:
	return get_node(NodePath("%s/%s" % [NOME_DO_MODELO, dados["esqueleto"]])) as Skeleton3D


## Diz quem toca as animações do corpo (AnimationPlayer ou AnimationTree). O NPC passa a dar os passos dele, menos vezes por
## segundo quando está longe. Null devolve o animador a si mesmo.
func usar_animador(animador: AnimationMixer) -> void:
	if _animador != null:
		_animador.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	_animador = animador
	_acumulado = 0.0
	if animador != null:
		animador.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL


# --- Por dentro ---

func _modelo() -> Node3D:
	return get_node(NodePath(NOME_DO_MODELO)) as Node3D


func _ligar_o_rosto() -> void:
	_rosto = RostoVivo.para(_modelo(), dados["rosto"]["expressoes"], dados["semente"], dados["rosto"]["regras"])
	if _rosto != null:
		_rosto.expressao(_expressao[0], _expressao[1], 0.0)
	_usar_faixa(_faixa)


func _tem_marcas() -> bool:
	return _modelo().has_meta(MarcasVivas.META_MAPA)


## O nó das marcas só existe em quem já teve uma.
func _ligar_as_marcas() -> Node:
	if _marcas == null:
		var arquivo: String = dados["comum"].path_join("desenhos_e_marcas.json")
		if not _desenhos.has(arquivo):
			_desenhos[arquivo] = MarcasVivas.ler([arquivo])
		_marcas = MarcasVivas.para(_modelo(), _desenhos[arquivo])
	return _marcas


## O ferido faz cara de dor; ao tirar a marca, volta a expressão de antes.
func _cara_da_marca() -> void:
	_usar_faixa(_faixa)  # Quem se levanta longe da câmera continua sem balançar.
	if _rosto == null or _marcas == null:
		return
	var pedida: Dictionary = _marcas.expressao_pedida()
	if not pedida.is_empty() and dados["rosto"]["expressoes"].has(pedida["id"]):
		_da_marca = true
		_rosto.expressao(pedida["id"], pedida["forca"])
	elif _da_marca:
		_da_marca = false
		_rosto.expressao(_expressao[0], _expressao[1])


func _deitar_de_novo() -> void:
	if _marcas != null:
		_marcas.deitar_de_novo()


func _escrever_modulo(caminho: String, valor: Variant) -> void:
	var modulo := caminho.get_slice("/", 0)
	if not _modulos_mudados.has(modulo):
		_modulos_mudados[modulo] = {"versao": int(dados["modulos"].get(modulo, {}).get("versao", 1)), "campos": {}}
	_modulos_mudados[modulo].get_or_add("campos", {})[caminho.get_slice("/", 1)] = valor


## Os itens no corpo ficam como os módulos dizem.
func _arrumar_itens() -> void:
	var agora := modulos()
	for lugar: String in dados["itens"]["lugares"]:
		var campo: String = dados["itens"]["lugares"][lugar]["campo"]
		var texto: Variant = agora.get(campo.get_slice("/", 0), {}).get("campos", {}).get(campo.get_slice("/", 1))
		var id_do_item := ItensVivos.achar(texto, dados["comum"]) if texto is String and not texto.is_empty() else ""
		var malha := ItensVivos.malha(id_do_item, dados["comum"]) if not id_do_item.is_empty() else null
		if malha != null and e_crianca() and malha.get_meta(ItensVivos.META).get("infantil", false) != true:
			malha = null
		if malha == null:
			if _itens.erase(lugar):
				ItensVivos.tirar(esqueleto(), dados["itens"], lugar)
		elif _itens.get(lugar) != id_do_item and ItensVivos.por(esqueleto(), dados["itens"], lugar, id_do_item, malha).is_empty():
			_itens[lugar] = id_do_item


func _ver_se_o_traje_chegou(esperar: bool = false) -> void:
	var situacao := ResourceLoader.load_threaded_get_status(_arquivo_pedido)
	if situacao == ResourceLoader.THREAD_LOAD_IN_PROGRESS and not esperar:
		return
	var pacote := ResourceLoader.load_threaded_get(_arquivo_pedido) as PackedScene
	_arquivo_pedido = ""
	var cena := pacote.instantiate() if pacote != null else null
	var novo := (cena.get_node_or_null(NodePath(NOME_DO_MODELO)) if cena != null and not cena.has_meta(META_DO_TRAJE) else cena) as Node3D
	# A roupa é deste NPC, e a de criança é a infantil completa que o plugin conferiu ao assar.
	if novo == null or novo.get_meta(META_DO_NPC, "") != id() or novo.get_meta(META_DE_CRIANCA, not e_crianca()) != e_crianca():
		push_warning("O traje \"%s\" não serve em %s" % [_traje_pedido, id()])
		_traje_pedido = _traje
	else:
		_trocar_a_roupa(novo)
		_traje = _traje_pedido
	if cena != null:
		cena.free()
	vestiu.emit(_traje)


## Os ossos do corpo são os mesmos em todos os trajes, na mesma ordem; mudam os da roupa, que vêm depois. Por isso o nó do
## esqueleto fica, com a pose e as animações, e só troca de conteúdo.
func _trocar_a_roupa(novo: Node3D) -> void:
	var modelo := _modelo()
	var meu := esqueleto()
	var dele := novo.get_node(NodePath(str(dados["esqueleto"]))) as Skeleton3D
	var postas := marcas()
	if _marcas != null:
		_marcas.marcas_saem()
		modelo.remove_child(_marcas)
		_marcas.free()
		_marcas = null
	var olhar: Array = [_rosto.get(&"_ponto"), _rosto.get(&"_direcao")] if _rosto != null else []
	if _rosto != null:
		_rosto.call(&"_devolver_ossos")
		modelo.remove_child(_rosto)
		_rosto.free()
	# Só os ossos que não mudam guardam a pose: duas roupas podem ter ossos de mesmo nome em lugares diferentes.
	var poses := {}
	for i: int in meu.get_bone_count():
		poses[[meu.get_bone_name(i), meu.get_bone_rest(i)]] = [meu.get_bone_pose_position(i), meu.get_bone_pose_rotation(i), meu.get_bone_pose_scale(i)]
	for no: Node in meu.get_children():
		if no.has_meta(META_DO_TRAJE) or no.name == &"Lagrimas":
			meu.remove_child(no)
			no.free()
	meu.clear_bones()
	for i: int in dele.get_bone_count():
		meu.add_bone(dele.get_bone_name(i))
	for i: int in dele.get_bone_count():
		meu.set_bone_parent(i, dele.get_bone_parent(i))
		meu.set_bone_rest(i, dele.get_bone_rest(i))
		var pose: Array = poses.get([dele.get_bone_name(i), dele.get_bone_rest(i)], [dele.get_bone_pose_position(i), dele.get_bone_pose_rotation(i), dele.get_bone_pose_scale(i)])
		meu.set_bone_pose_position(i, pose[0])
		meu.set_bone_pose_rotation(i, pose[1])
		meu.set_bone_pose_scale(i, pose[2])
	meu.transform = dele.transform
	for no: Node in dele.get_children():
		if no.has_meta(META_DO_TRAJE):
			no.owner = null
			dele.remove_child(no)
			meu.add_child(no)
	# O osso de cada item é procurado de novo.
	for no: Node in meu.get_children():
		if no is BoneAttachment3D:
			no.bone_name = no.bone_name
	for meta: StringName in METAS_DO_TRAJE:
		modelo.set_meta(meta, novo.get_meta(meta) if novo.has_meta(meta) else null)
	_ligar_o_rosto()
	if _rosto != null and olhar[0] != null:
		_rosto.olhar_para(olhar[0])
	elif _rosto != null and olhar[1] != null:
		_rosto.olhar_na_direcao(olhar[1].x, olhar[1].y)
	if not postas.is_empty():
		_ligar_as_marcas().por_estado(postas)
		_cara_da_marca()


static func _ler_distancias() -> Dictionary:
	if distancias.is_empty():
		var eu: Node = new()
		var caminho := (eu.get_script() as Script).resource_path.get_base_dir().path_join(ARQUIVO_DAS_DISTANCIAS)
		eu.free()
		var lido: Variant = JSON.parse_string(FileAccess.get_file_as_string(caminho)) if FileAccess.file_exists(caminho) else null
		distancias = lido if lido is Dictionary and lido.get("faixas") is Array else {"faixas": [{}]}
	return distancias


func _conferir_distancia() -> void:
	var regras := _ler_distancias()
	_falta_conferir = float(regras.get("conferir_a_cada", 0.25))
	if not poupar_de_longe:
		return
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera == null:
		return
	var distancia := camera.global_position.distance_to(global_position)
	var faixas: Array = regras["faixas"]
	var folga := float(regras.get("folga", 0.0))
	var nova := faixas.size() - 1
	for i: int in faixas.size():
		# Sair da faixa de agora pede passar um pouco da divisa: quem anda em cima dela não fica trocando.
		var ate := float(faixas[i].get("ate", INF)) + (folga if i == _faixa else 0.0)
		if distancia <= ate:
			nova = i
			break
	if nova != _faixa:
		_usar_faixa(nova)


## -1 = tudo ligado.
func _usar_faixa(faixa: int) -> void:
	_faixa = faixa
	if dados.is_empty() or not has_node(NodePath(NOME_DO_MODELO)):
		return
	var regra: Dictionary = _ler_distancias()["faixas"][faixa] if faixa >= 0 else {}
	var por_segundo := float(regra.get("animacoes_por_segundo", 0.0))
	_passo = 1.0 / por_segundo if por_segundo > 0.0 else 0.0
	# Cada um dá o passo num quadro diferente, para não pesar tudo no mesmo.
	_falta_o_passo = _passo * fposmod(get_instance_id() * 0.618034, 1.0)
	var molas := esqueleto().get_node_or_null(NodePath(NOME_DAS_MOLAS)) as SkeletonModifier3D
	var caido: bool = _marcas != null and not _marcas.get(&"_ossos_antes").is_empty()
	if molas != null:
		molas.active = regra.get("balanco", true) and not caido
	_tudo_no_passo = _passo > 0.0 and molas != null and molas.active
	esqueleto().modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL if _tudo_no_passo else Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_IDLE
	if _rosto != null:
		_rosto.pisca_sozinho = regra.get("piscar", true)
		_rosto.passo_a_cada = 1 if por_segundo <= 0.0 or _tudo_no_passo else maxi(int(60.0 / por_segundo), 1)
		_rosto.set_process(not _tudo_no_passo)
