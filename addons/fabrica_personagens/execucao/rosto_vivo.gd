@tool
extends Node
## Rosto vivo do NPC: piscar, olhar para um ponto e trocar de expressão. É o ÚNICO arquivo do plugin que o jogo precisa
## para isso, e funciona sozinho: não usa nenhum outro arquivo do plugin, nada do editor e nada do VRoid Studio. Copie
## este arquivo (e o `basicas.expressoes.json`, se quiser as expressões prontas) para o jogo e pronto.
##
## Como usar, com o modelo do NPC já na cena:
##   var rosto := RostoVivo.para(modelo, RostoVivo.ler_expressoes(["res://dados/basicas.expressoes.json"]), semente)
##   rosto.expressao("feliz", 0.7)
##   rosto.olhar_para(jogador.global_position)
##   rosto.parar_de_olhar()
## (troque `RostoVivo` por o nome em que você deu `preload("rosto_vivo.gd")`.)
##
## O modelo tem uma malha com as formas do rosto (as `Fcl_...` do VRoid, ou as que `regras` disser) e ossos `LeftEye`,
## `RightEye` e `Head`. Nada é criado além de um nó filho; as formas e os ossos são os do próprio modelo.
##
## Custo (medido, por NPC e por quadro, em GDScript): parado, 0,6 microssegundo (uma comparação de tempo); piscando, 8;
## olhando para um ponto, 5; trocando de expressão, 14 (só nos poucos quadros da troca). 132 NPCs (12 personagens e 120
## monstros) parados gastam 0,08 ms por quadro; todos olhando ao mesmo tempo, 0,7 ms. O teste mede de novo a cada rodada
## (testes/testes_expressao.gd). `passo_a_cada` deixa o NPC longe da câmera atualizar menos
## vezes, e `ativo = false` o desliga (a expressão fica como está). A medida de cada um está em docs/RECEITA_NPC.md.

const OLHO_ESQUERDO := "LeftEye"
const OLHO_DIREITO := "RightEye"
const CABECA := "Head"
## Como é o rosto do VRoid, o padrão de `regras`. Outra base diz as dela: "piscar" são as formas que fecham os olhos (uma
## para os dois, ou uma por olho); "fecham", as que numa expressão já deixam o olho fechado; "prefixo", o começo do nome de
## todas as formas, se houver; "limite_dos_olhos", até onde eles giram (veja a variável de mesmo nome); "lagrima", onde ela nasce
## quando o osso do olho não o diz (veja _regra_da_lagrima).
const REGRAS_DO_VROID := {"prefixo": "Fcl_", "piscar": ["Fcl_EYE_Close"], "fecham": ["Fcl_EYE_Close", "Fcl_EYE_Joy"]}
## Piscar: tempo para fechar e para abrir, em segundos.
const PISCAR_FECHANDO := 0.07
const PISCAR_ABRINDO := 0.11

## Entre um piscar e outro, em segundos, sorteado a cada vez (por NPC, pela semente: ninguém pisca junto).
var intervalo_de_piscar := Vector2(2.4, 6.8)
## Chance de piscar duas vezes seguidas.
var chance_de_piscar_duas_vezes := 0.18
## Até onde os olhos giram, em graus: x para os lados, y para cima e para baixo.
var limite_dos_olhos := Vector2(26.0, 16.0)
## Quanto da volta a cabeça acompanha (0 a 1) e até onde ela vai, em graus.
var parte_da_cabeca := 0.3
var limite_da_cabeca := Vector2(14.0, 9.0)
## Se o ponto está atrás de quem olha, além deste ângulo, o olhar volta ao centro em vez de torcer o pescoço.
var angulo_maximo_para_olhar := 115.0
## Quanto mais alto, mais rápido o olhar chega ao ponto.
var rapidez_do_olhar := 12.0
## Liga e desliga o NPC todo. Desligado, não gasta nada por quadro.
var ativo := true:
	set(valor):
		ativo = valor
		set_process(valor)
## Atualiza só a cada tantos quadros (1 = todo quadro). Use 3 ou 4 em NPC longe da câmera.
var passo_a_cada := 1
## Desligado, só pisca quem recebe piscar(): o NPC longe da câmera não gasta com isso.
var pisca_sozinho := true
## Quanto tempo gastou o último passo, em microssegundos (para medir).
var ultimo_custo_us := 0

var _expressoes: Dictionary = {}
var _piscam: Array = []
var _fecham: Array = []
var _rosto: MeshInstance3D
var _formas: Dictionary = {}
var _esqueleto: Skeleton3D
var _modelo: Node3D
var _rng := RandomNumberGenerator.new()

var _atual: Dictionary = {}
var _alvo: Dictionary = {}
var _duracao := 0.2
var _expressao_id := "neutro"
var _intensidade := 1.0
var _piscar_fator := 1.0
var _fechado_pela_expressao := 0.0
var _mexendo := false

var _tempo := 0.0
var _proximo_piscar := 0.0
var _piscando := -1.0
var _piscar_de_novo := false
var _piscada := 0.0
var _escrita_do_piscar := 0.0

var _ponto: Variant = null
## Olhar numa direção (graus: para a esquerda do NPC e para baixo), em vez de num ponto.
var _direcao: Variant = null
## O olhar que a própria expressão pede (o triste olha um pouco para baixo), em graus.
var _olhar_da_expressao := Vector2.ZERO
var _olhar := Vector2.ZERO
var _cabeca_olhar := Vector2.ZERO
var _ossos: Dictionary = {}
var _quadro := 0
var _passou := 0.0
var _lagrima: Node3D
## Regras da base para a lágrima: {"material": o da íris, "desce": metros abaixo do meio dela}. Vazio = pelo osso do olho.
var _regra_da_lagrima: Dictionary = {}
var _lagrima_valor := 0.0


## Cria o rosto vivo do modelo e o põe como filho dele. `expressoes` é o dicionário de `ler_expressoes`; `semente` faz o
## piscar de cada NPC ser diferente (e sempre o mesmo para o mesmo NPC); `regras`, como são as formas desta base (vazio = as
## do VRoid). Devolve null se o modelo não tem um rosto assim.
static func para(modelo: Node3D, expressoes: Dictionary = {}, semente: int = 0, regras: Dictionary = {}) -> Node:
	var rosto: Node = new()
	if not rosto.call(&"ligar", modelo, expressoes, semente, regras):
		rosto.free()
		return null
	modelo.add_child(rosto)
	return rosto


## Lê um ou mais `.expressoes.json` (o formato do plugin) e junta tudo num dicionário id -> expressão. Um id repetido
## vale o do último arquivo.
static func ler_expressoes(arquivos: PackedStringArray) -> Dictionary:
	var todas := {}
	for arquivo: String in arquivos:
		var dados: Variant = JSON.parse_string(FileAccess.get_file_as_string(arquivo)) if FileAccess.file_exists(arquivo) else null
		if dados is Dictionary and dados.get("expressoes") is Array:
			for e: Variant in dados["expressoes"]:
				if e is Dictionary and e.get("id") is String:
					todas[e["id"]] = e
	return todas


## Acha a malha do rosto: a que tem as formas que as regras dizem (sem regras, as `Fcl_...` do VRoid).
static func achar_rosto(modelo: Node, regras: Dictionary = {}) -> MeshInstance3D:
	if regras.is_empty():
		regras = REGRAS_DO_VROID
	var prefixo := str(regras.get("prefixo", ""))
	var candidatos := modelo.find_children("*", "MeshInstance3D", true, false)
	for no: Node in candidatos:
		var malha := no as MeshInstance3D
		if not malha.mesh is ArrayMesh or malha.mesh.get_blend_shape_count() == 0:
			continue
		if not prefixo.is_empty() and str(malha.mesh.get_blend_shape_name(0)).begins_with(prefixo):
			return malha
		if prefixo.is_empty() and malha.find_blend_shape_by_name(str(regras.get("piscar", [""])[0])) >= 0:
			return malha
	return null


## Põe os pesos das formas no rosto de uma vez, sem nada vivo (retratos e testes). `pesos`: nome da forma -> 0 a 1.
static func pesos_no_rosto(rosto: MeshInstance3D, pesos: Dictionary) -> void:
	for i: int in rosto.mesh.get_blend_shape_count():
		rosto.set_blend_shape_value(i, clampf(float(pesos.get(str(rosto.mesh.get_blend_shape_name(i)), 0.0)), 0.0, 1.0))


func ligar(modelo: Node3D, expressoes: Dictionary, semente: int, regras: Dictionary = {}) -> bool:
	if regras.is_empty():
		regras = REGRAS_DO_VROID
	_modelo = modelo
	_expressoes = expressoes
	_piscam = regras.get("piscar", [])
	_fecham = regras.get("fecham", _piscam)
	_regra_da_lagrima = regras.get("lagrima", {})
	if regras.has("limite_dos_olhos"):
		limite_dos_olhos = Vector2(regras["limite_dos_olhos"][0], regras["limite_dos_olhos"][1])
	_rosto = achar_rosto(modelo, regras)
	var esqueletos := modelo.find_children("*", "Skeleton3D", true, false)
	_esqueleto = esqueletos[0] as Skeleton3D if not esqueletos.is_empty() else null
	if _rosto == null:
		return false
	for i: int in _rosto.mesh.get_blend_shape_count():
		_formas[str(_rosto.mesh.get_blend_shape_name(i))] = i
	if _esqueleto != null:
		for nome: String in [OLHO_ESQUERDO, OLHO_DIREITO, CABECA]:
			var i := _esqueleto.find_bone(nome)
			if i >= 0:
				var pai := _esqueleto.get_bone_parent(i)
				_ossos[nome] = {
					"i": i,
					"base": _esqueleto.get_bone_global_rest(pai).basis.get_rotation_quaternion() if pai >= 0 else Quaternion(),
					"repouso": _esqueleto.get_bone_rest(i).basis.get_rotation_quaternion(),
					"escrito": Quaternion(), "de_fora": _esqueleto.get_bone_rest(i).basis.get_rotation_quaternion(),
				}
	_rng.seed = semente if semente != 0 else hash(modelo.name)
	# Cada NPC começa num ponto diferente do ciclo: nenhum pisca junto.
	_proximo_piscar = _rng.randf_range(0.2, intervalo_de_piscar.y)
	process_priority = 100
	name = "RostoVivo"
	return true


## Troca a expressão (`id` do arquivo de expressões; "neutro" ou id desconhecido limpa o rosto). `intensidade` de 0 a 1;
## `transicao` é quanto demora, em segundos (0 = na hora).
func expressao(id: String, intensidade: float = 1.0, transicao: float = 0.2) -> void:
	_expressao_id = id
	_intensidade = clampf(intensidade, 0.0, 1.0)
	var dados: Dictionary = _expressoes.get(id, {})
	_alvo = {}
	var formas: Dictionary = dados.get("formas", {})
	for nome: String in formas:
		_alvo[nome] = clampf(float(formas[nome]) * _intensidade, 0.0, 1.0)
	_piscar_fator = lerp(1.0, float(dados.get("piscar", 1.0)), _intensidade)
	_fechado_pela_expressao = 0.0
	for nome: String in _fecham:
		_fechado_pela_expressao = maxf(_fechado_pela_expressao, float(_alvo.get(nome, 0.0)))
	_olhar_da_expressao = Vector2(float(dados.get("olhar", [0.0, 0.0])[0]), float(dados.get("olhar", [0.0, 0.0])[1])) * _intensidade
	_duracao = maxf(transicao, 0.0)
	var lagrima := float(dados.get("lagrima", 0.0)) * _intensidade
	_por_lagrima(lagrima)
	_mexendo = true
	if _duracao <= 0.0:
		# O que a expressão de antes mexia e esta não mexe volta a zero.
		for nome: String in _atual:
			if not _alvo.has(nome) and _formas.has(nome) and not nome in _piscam:
				_rosto.set_blend_shape_value(_formas[nome], 0.0)
		_atual = _alvo.duplicate()
		_escrever_expressao()
		_mexendo = false
		olhar_ja()


func id_da_expressao() -> String:
	return _expressao_id


## Põe o olhar onde ele ia chegar, na hora (para retratos e prévias paradas).
func olhar_ja() -> void:
	for i: int in 8:
		_andar_o_olhar(1.0)


## Olhos (e um pouco a cabeça) seguem o ponto, no espaço do mundo.
func olhar_para(ponto_global: Vector3) -> void:
	_ponto = ponto_global


## Olha numa direção em vez de num ponto: `para_a_esquerda` e `para_baixo`, em graus, vistos de quem olha (negativo é
## para o outro lado). O olhar respeita os mesmos limites.
func olhar_na_direcao(para_a_esquerda: float, para_baixo: float) -> void:
	_direcao = Vector2(para_a_esquerda, para_baixo)
	_ponto = null


func parar_de_olhar() -> void:
	_ponto = null
	_direcao = null


## Pisca agora, sem esperar a vez.
func piscar() -> void:
	if _piscando < 0.0:
		_piscando = 0.0


## Tira o rosto vivo de cena: zera as formas e devolve os olhos e a cabeça ao que o modelo tinha.
func desligar() -> void:
	for nome: String in _formas:
		_rosto.set_blend_shape_value(_formas[nome], 0.0)
	_devolver_ossos()
	_por_lagrima(0.0)
	queue_free()


func _process(delta: float) -> void:
	_passou += delta
	_quadro += 1
	if passo_a_cada > 1 and _quadro % passo_a_cada != 0:
		return
	var passou := _passou
	_passou = 0.0
	_tempo += passou
	var comeco := Time.get_ticks_usec()
	var precisa := false
	if _mexendo:
		_andar_ate_a_expressao(passou)
		precisa = true
	if _piscando >= 0.0:
		_piscando += passou
		precisa = true
	elif pisca_sozinho and _tempo >= _proximo_piscar and _piscar_fator > 0.01:
		_piscando = 0.0
		precisa = true
	if precisa:
		_escrever_piscar(passou)
	if _ponto != null or _direcao != null or _olhar_da_expressao != Vector2.ZERO or _olhar != Vector2.ZERO or _cabeca_olhar != Vector2.ZERO:
		_andar_o_olhar(passou)
	ultimo_custo_us = Time.get_ticks_usec() - comeco


func _andar_ate_a_expressao(passou: float) -> void:
	var passo := 1.0 if _duracao <= 0.0 else minf(passou / _duracao, 1.0)
	var chegou := true
	for nome: String in _alvo:
		_atual[nome] = lerpf(float(_atual.get(nome, 0.0)), _alvo[nome], passo)
		if absf(_atual[nome] - _alvo[nome]) > 0.003:
			chegou = false
		else:
			_atual[nome] = _alvo[nome]
	for nome: String in _atual:
		if not _alvo.has(nome):
			_atual[nome] = lerpf(_atual[nome], 0.0, passo)
			if _atual[nome] < 0.003:
				_atual[nome] = 0.0
			else:
				chegou = false
	_escrever_expressao()
	if chegou:
		for nome: String in _atual.keys():
			if not _alvo.has(nome):
				_atual.erase(nome)
		_mexendo = false


func _escrever_expressao() -> void:
	for nome: String in _atual:
		if _formas.has(nome) and not nome in _piscam:
			_rosto.set_blend_shape_value(_formas[nome], _atual[nome])
	_fechar_os_olhos()


## O olho fechado da expressão e o piscar somam sem passar de 1.
func _fechar_os_olhos() -> void:
	for nome: String in _piscam:
		if _formas.has(nome):
			_rosto.set_blend_shape_value(_formas[nome], clampf(float(_atual.get(nome, 0.0)) + _piscada * (1.0 - _fechado_pela_expressao), 0.0, 1.0))


func _escrever_piscar(passou: float) -> void:
	var antes := _piscada
	if _piscando < 0.0:
		_piscada = 0.0
	elif _piscando < PISCAR_FECHANDO:
		_piscada = _piscando / PISCAR_FECHANDO
	elif _piscando < PISCAR_FECHANDO + PISCAR_ABRINDO:
		_piscada = 1.0 - (_piscando - PISCAR_FECHANDO) / PISCAR_ABRINDO
	else:
		_piscada = 0.0
		_piscando = -1.0
		if not _piscar_de_novo and _rng.randf() < chance_de_piscar_duas_vezes:
			_piscar_de_novo = true
			_piscando = 0.0
		else:
			_piscar_de_novo = false
			_proximo_piscar = _tempo + _rng.randf_range(intervalo_de_piscar.x, intervalo_de_piscar.y) / maxf(_piscar_fator, 0.2)
	_piscada *= _piscar_fator
	if not is_equal_approx(antes, _piscada) or passou <= 0.0:
		_fechar_os_olhos()


## Quanto os olhos e a cabeça têm de girar para o ponto, e o passo até lá.
func _andar_o_olhar(passou: float) -> void:
	if _esqueleto == null or not _ossos.has(CABECA):
		return
	var alvo_olhos := _olhar_da_expressao
	var alvo_cabeca := Vector2.ZERO
	if _ponto != null or _direcao != null:
		var ang := _angulos_para(_ponto) if _ponto != null else Vector2(deg_to_rad(_direcao.x), deg_to_rad(_direcao.y))
		if ang != Vector2(INF, INF):
			var limite_cabeca := Vector2(deg_to_rad(limite_da_cabeca.x), deg_to_rad(limite_da_cabeca.y))
			alvo_cabeca = Vector2(clampf(ang.x * parte_da_cabeca, -limite_cabeca.x, limite_cabeca.x),
				clampf(ang.y * parte_da_cabeca, -limite_cabeca.y, limite_cabeca.y))
			alvo_olhos = Vector2(clampf(rad_to_deg(ang.x) - rad_to_deg(alvo_cabeca.x), -limite_dos_olhos.x, limite_dos_olhos.x),
				clampf(rad_to_deg(ang.y) - rad_to_deg(alvo_cabeca.y), -limite_dos_olhos.y, limite_dos_olhos.y))
			alvo_cabeca = Vector2(rad_to_deg(alvo_cabeca.x), rad_to_deg(alvo_cabeca.y))
	var passo := 1.0 - exp(-rapidez_do_olhar * passou)
	_olhar = _olhar.lerp(alvo_olhos, passo)
	_cabeca_olhar = _cabeca_olhar.lerp(alvo_cabeca, passo * 0.6)
	var terminou := _ponto == null and _direcao == null and _olhar_da_expressao == Vector2.ZERO and _olhar.length() < 0.05 and _cabeca_olhar.length() < 0.05
	if terminou:
		_olhar = Vector2.ZERO
		_cabeca_olhar = Vector2.ZERO
	_escrever_osso(CABECA, Vector3(_cabeca_olhar.y, _cabeca_olhar.x, 0.0), terminou)
	for nome: String in [OLHO_ESQUERDO, OLHO_DIREITO]:
		_escrever_osso(nome, Vector3(_olhar.y, _olhar.x, 0.0), terminou)


## Ângulos (em radianos: x para a esquerda do NPC, y para baixo) do ponto visto da cabeça, ou INF se está atrás demais.
func _angulos_para(ponto: Vector3) -> Vector2:
	var cabeca: Dictionary = _ossos[CABECA]
	var i: int = cabeca["i"]
	var pai := _esqueleto.get_bone_parent(i)
	# A cabeça "sem o giro do olhar": a pose que o modelo tinha, e não a que este nó escreveu.
	var local := Transform3D(Basis(cabeca["de_fora"]), _esqueleto.get_bone_rest(i).origin)
	var da_pai := _esqueleto.get_bone_global_pose(pai) if pai >= 0 else Transform3D.IDENTITY
	var daqui := _esqueleto.global_transform * da_pai * local
	var d := daqui.affine_inverse() * (ponto - Vector3.ZERO)
	# O ponto dos olhos, um pouco acima e à frente do osso da cabeça (em metros do modelo).
	d -= Vector3(0.0, 0.075, 0.04) * (1.0 / maxf(_esqueleto.global_transform.basis.get_scale().y, 0.01))
	if d.length() < 0.05:
		return Vector2.ZERO
	var atras := rad_to_deg(Vector3(0.0, 0.0, 1.0).angle_to(d.normalized()))
	if atras > angulo_maximo_para_olhar:
		return Vector2(INF, INF)
	return Vector2(atan2(d.x, d.z), atan2(-d.y, Vector2(d.x, d.z).length()))


## Põe o giro (em graus, x e y: para baixo e para a esquerda) em cima da pose que o osso tem (a do modelo, ou a de uma
## animação), sem acumular de um quadro para o outro.
func _escrever_osso(nome: String, graus: Vector3, devolver: bool) -> void:
	if not _ossos.has(nome):
		return
	var dados: Dictionary = _ossos[nome]
	var i: int = dados["i"]
	var agora := _esqueleto.get_bone_pose_rotation(i)
	# Se o osso não está como este nó o deixou, alguém (uma animação) mexeu nele: essa é a pose de partida.
	if not agora.is_equal_approx(dados["escrito"]):
		dados["de_fora"] = agora
	var base: Quaternion = dados["base"]
	var giro := Quaternion.from_euler(graus * (PI / 180.0))
	var nova: Quaternion = dados["de_fora"] if devolver else base.inverse() * giro * base * dados["de_fora"]
	dados["escrito"] = nova
	_esqueleto.set_bone_pose_rotation(i, nova)


func _devolver_ossos() -> void:
	for nome: String in _ossos:
		var dados: Dictionary = _ossos[nome]
		_esqueleto.set_bone_pose_rotation(dados["i"], dados["de_fora"])


## Lágrimas (só no chorando): duas gotas pequenas sob os olhos. A malha e o material são um só para todos os NPCs.
func _por_lagrima(quanto: float) -> void:
	_lagrima_valor = quanto
	if quanto <= 0.01:
		if _lagrima != null:
			_lagrima.visible = false
		return
	if _lagrima == null:
		_lagrima = _criar_lagrima()
	if _lagrima != null:
		_lagrima.visible = true
		_lagrima.scale = Vector3.ONE * clampf(0.6 + 0.4 * quanto, 0.6, 1.0)


func _criar_lagrima() -> Node3D:
	if _esqueleto == null or not _ossos.has(CABECA) or not _ossos.has(OLHO_ESQUERDO):
		return null
	var prender := BoneAttachment3D.new()
	prender.name = "Lagrimas"
	_esqueleto.add_child(prender)
	prender.bone_name = CABECA
	var cabeca_repouso := _esqueleto.get_bone_global_rest(_ossos[CABECA]["i"])
	for lado: String in [OLHO_ESQUERDO, OLHO_DIREITO]:
		var olho := _esqueleto.get_bone_global_rest(_ossos[lado]["i"]).origin
		var desce := 0.038
		if _regra_da_lagrima.has("material"):
			# Nesta base o osso não diz onde o olho aparece: quem diz é a íris.
			var iris := _centro_do_material(str(_regra_da_lagrima["material"]), signf(olho.x))
			if iris != Vector3.INF:
				olho = Vector3(iris.x, iris.y, olho.z)
				desce = float(_regra_da_lagrima.get("desce", 0.022)) + 0.0205
		var frente := _frente_do_rosto(olho)
		var gota := MeshInstance3D.new()
		gota.mesh = _malha_da_lagrima()
		gota.set_meta(&"origem", [{"peca": "lágrima", "origem": "propria_desenho"}])
		gota.position = cabeca_repouso.affine_inverse() * Vector3(olho.x * 1.04, olho.y - desce, frente + 0.004)
		prender.add_child(gota)
	return prender


## O meio dos pontos do material, no lado `lado` do rosto (1 = x positivo). INF se o rosto não tem esse material.
func _centro_do_material(nome: String, lado: float) -> Vector3:
	var caixa := AABB()
	var achou := false
	for s: int in _rosto.mesh.get_surface_count():
		var material := _rosto.get_active_material(s)
		if material == null or not material.resource_name.contains(nome):
			continue
		for p: Vector3 in _rosto.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
			if p.x * lado > 0.0:
				caixa = caixa.expand(p) if achou else AABB(p, Vector3.ZERO)
				achou = true
	return caixa.get_center() if achou else Vector3.INF


## O quanto o rosto chega à frente, perto da face (para a gota ficar sobre a pele e não dentro dela).
func _frente_do_rosto(olho: Vector3) -> float:
	var frente := olho.z + 0.05
	var ab := _rosto.mesh
	for s: int in ab.get_surface_count():
		var pontos: PackedVector3Array = ab.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		for p: Vector3 in pontos:
			if absf(p.x - olho.x) < 0.012 and p.y < olho.y - 0.012 and p.y > olho.y - 0.06 and p.z > olho.z + 0.02:
				frente = maxf(frente, p.z)
	return frente


static var _malha_gota: ArrayMesh


static func _malha_da_lagrima() -> ArrayMesh:
	if _malha_gota != null:
		return _malha_gota
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Uma gota achatada: círculo embaixo e ponta em cima.
	var aneis := [[0.0, 0.0], [0.004, 0.0035], [0.0085, 0.0058], [0.0135, 0.0055], [0.018, 0.0035], [0.0205, 0.0]]
	var lados := 10
	var perfil: Array[PackedVector3Array] = []
	for a: Array in aneis:
		var anel := PackedVector3Array()
		for j: int in lados:
			var t := TAU * j / lados
			anel.append(Vector3(cos(t) * float(a[1]), float(a[0]) * -1.0 + 0.0205, sin(t) * float(a[1]) * 0.55))
		perfil.append(anel)
	for i: int in perfil.size() - 1:
		for j: int in lados:
			var a := perfil[i][j]
			var b := perfil[i][(j + 1) % lados]
			var c := perfil[i + 1][(j + 1) % lados]
			var d := perfil[i + 1][j]
			for p: Vector3 in [a, c, b, a, d, c]:
				st.add_vertex(p)
	st.generate_normals()
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.62, 0.84, 0.98, 0.92)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_malha_gota = st.commit()
	_malha_gota.surface_set_material(0, material)
	return _malha_gota
