extends "res://testes/foto_propria.gd"
## Fotos do corpo e da roupa da base própria (BP1.2), com as formas e as máscaras de pele lidas pelo código do plugin.
## Precisa de tela.
##   godot --path . --script testes/foto_corpo.gd -- <saida.png> corpo|formas_treino|formas_vila|pessoas|posicoes|maos|pescoco|molde|rosto [f|m]
## Todos aparecem vestidos: com a roupa da vila, ou com camiseta, calça e tênis para as formas aparecerem.

const Formas := preload("res://addons/fabrica_personagens/nucleo/formas.gd")
const Mascaras := preload("res://addons/fabrica_personagens/nucleo/mascara_pele.gd")
const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const CatalogoPecas := preload("res://addons/fabrica_personagens/nucleo/catalogo_pecas.gd")
const ReceitaNpc := preload("res://addons/fabrica_personagens/nucleo/receita_npc.gd")
const Montador := preload("res://addons/fabrica_personagens/nucleo/montador.gd")

const ROUPAS := {
	"f": {"vila": ["cima_f101", "baixo_f101", "calcado_f101"], "treino": ["treino_cima", "treino_baixo", "treino_calcado"]},
	"m": {"vila": ["cima_m101", "baixo_m101", "calcado_m101"], "treino": ["treino_cima", "treino_baixo", "treino_calcado"]},
}
const TONS: Array[String] = ["f7dcc8", "ecc3a0", "b57d56", "6b4330"]
## Seis pessoas de cada sexo, só com as formas, a altura e as cores.
const PESSOAS := {
	"f": [
		["Magra e baixa", 0.92, {"corpo_peso": -0.4, "corpo_busto": -0.8, "corpo_gluteo": -0.6, "corpo_quadril": -0.6, "corpo_coxas": -0.5}, "f7dcc8", "5a3a28", "cabelo_f101"],
		["Atlética", 1.03, {"corpo_musculo": 0.8, "corpo_busto": -0.4, "corpo_gluteo": 0.4, "corpo_ombros": 0.4, "corpo_coxas": 0.4, "corpo_panturrilhas": 0.6}, "b57d56", "2a2024", "cabelo_f101"],
		["Curvilínea", 1.0, {"corpo_busto": 0.8, "corpo_cintura": 0.8, "corpo_quadril": 0.8, "corpo_gluteo": 0.8, "corpo_coxas": 0.5}, "ecc3a0", "8a3b2a", "cabelo_f102"],
		["Gorda", 0.98, {"corpo_peso": 1.0, "corpo_busto": 0.6, "corpo_barriga": 0.4, "corpo_gluteo": 0.4}, "f3d0b4", "c89a5a", "cabelo_f101"],
		["Alta e esguia", 1.09, {"corpo_peso": -0.2, "corpo_busto": -0.3, "corpo_cintura": 0.4, "corpo_ombros": -0.4}, "6b4330", "231a1c", "cabelo_f102"],
		["Larga e forte", 1.0, {"corpo_peso": 0.5, "corpo_musculo": 0.8, "corpo_ombros": 0.8, "corpo_bracos": 0.6, "corpo_cintura": -0.6}, "d9a57e", "6e6460", "cabelo_f101"],
	],
	"m": [
		["Franzino", 0.93, {"corpo_peso": -0.5, "corpo_musculo": -0.4, "corpo_ombros": -0.8, "corpo_peito": -0.8, "corpo_bracos": -0.6}, "f7dcc8", "a8763e", "cabelo_m101"],
		["Atlético", 1.03, {"corpo_musculo": 0.7, "corpo_ombros": 0.5, "corpo_cintura": 0.6, "corpo_peito": 0.4}, "b57d56", "231a1c", "cabelo_m101"],
		["Barrigudo", 0.98, {"corpo_peso": 0.6, "corpo_barriga": 1.0, "corpo_gluteo": 0.3}, "ecc3a0", "6b4a34", "cabelo_m101"],
		["Gordo", 1.0, {"corpo_peso": 1.0, "corpo_barriga": 0.6, "corpo_coxas": 0.4}, "f3d0b4", "c0572e", "cabelo_m101"],
		["Alto e magro", 1.11, {"corpo_peso": -0.4, "corpo_ombros": -0.2}, "6b4330", "2a2024", "cabelo_m101"],
		["Fortão", 1.07, {"corpo_musculo": 1.0, "corpo_ombros": 1.0, "corpo_bracos": 1.0, "corpo_peito": 0.4, "corpo_coxas": 0.6, "corpo_panturrilhas": 0.6}, "d9a57e", "4a4244", "cabelo_m101"],
	],
}
## De onde cada forma se vê melhor.
const VISTA := {"corpo_busto": 65.0, "corpo_peito": 65.0, "corpo_gluteo": 90.0, "corpo_barriga": 75.0, "corpo_panturrilhas": 120.0}

var _formas := Formas.new()
var _mascaras := Mascaras.new()
var _poses: Dictionary


func _initialize() -> void:
	super()
	await process_frame
	var ambiente: Environment = _estudio.find_children("*", "WorldEnvironment", true, false)[0].environment
	ambiente.background_color = Color(0.80, 0.83, 0.87)      # fundo claro: a silhueta escura aparece


func _pasta(sexo: String) -> String:
	return PASTA + PASTAS[sexo]


## A pessoa inteira. `cores` como em `_pessoa`; `valores` são as formas.
func _vestida(sexo: String, roupa: String, pose := "natural", valores: Dictionary = {}, cores: Dictionary = {}, cabelo := "") -> Node3D:
	var certos: Dictionary[String, float] = {}
	certos.assign(valores)
	var pasta := _pasta(sexo)
	var no := _pessoa(sexo, {}, cores, true, cabelo)
	var cabeleira: String = cabelo if cabelo != "" else CABELOS[sexo]
	var fios := no.find_child("Hair", true, false) as MeshInstance3D
	if FileAccess.file_exists(pasta + "_formas/%s.json" % cabeleira):
		fios.mesh = _formas.aplicar(fios.mesh, pasta + "_formas/%s.json" % cabeleira, certos)
	var mascaras: Array[String] = []
	for peca: String in ROUPAS[sexo][roupa]:
		mascaras.append(pasta + "_mascaras/%s.json" % peca)
	for peca: String in ["corpo"] + ROUPAS[sexo][roupa]:
		var modelo := Carregador.carregar(pasta + peca + ".vrm", false)
		no.add_child(modelo)
		var malha := modelo.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		malha.mesh = _formas.aplicar(malha.mesh, pasta + "_formas/%s.json" % peca, certos)
		if peca == "corpo":
			malha.mesh = _mascaras.aplicar(malha.mesh, mascaras)
		_pintar(malha, 0, cores)
		if peca == "corpo":     # como o rosto: a pele não recebe sombra projetada, para não haver degrau na emenda
			(malha.get_surface_override_material(0) as ShaderMaterial).set_shader_parameter(&"_ReceiveShadowRate", 0.0)
	_posar(no, pose)
	_parar_molas(no)
	return no


## Foto parada: o cabelo comprido fica como foi modelado (com escala na pessoa, as molas do importador jogam os fios para cima).
func _parar_molas(no: Node3D) -> void:
	for mola: Node in no.find_children("secondary", "", true, false):
		mola.get_parent().remove_child(mola)
		mola.free()


## Completa a última linha com o fundo claro.
func _completar(fotos: Array[Image], colunas: int) -> Image:
	while fotos.size() % colunas != 0:
		var vazia := Image.create_empty(fotos[0].get_width(), fotos[0].get_height(), false, Image.FORMAT_RGB8)
		vazia.fill(fotos[0].get_pixel(2, 2))
		fotos.append(vazia)
	return _juntar(fotos, colunas)


## As poses de ferramentas/blender/propria/poses.py: giro nos eixos da pessoa, somado ao do osso de cima. Os pés vão ao chão.
func _posar(no: Node3D, pose: String) -> void:
	if _poses.is_empty():
		_poses = JSON.parse_string(FileAccess.get_file_as_string(PASTA + "poses.json"))
		# a natural sem mexer a cabeça nem o tronco: serve para comparar o rosto ponto a ponto
		_poses["so_os_bracos"] = {}
		for osso: String in _poses["natural"]:
			if osso.contains("Arm"):
				_poses["so_os_bracos"][osso] = _poses["natural"][osso]
	no.set_meta(&"pose", pose)
	por_angulos(no, _poses[pose])


static func por_angulos(no: Node3D, angulos: Dictionary) -> void:
	var desce := INF
	for esqueleto: Skeleton3D in no.find_children("*", "Skeleton3D", true, false):
		esqueleto.reset_bone_poses()
		for osso: String in angulos:
			var i := esqueleto.find_bone(osso)
			if i < 0:
				continue
			var g: Array = angulos[osso]
			var giro := Quaternion(Vector3.UP, deg_to_rad(g[1])) * Quaternion(Vector3.RIGHT, deg_to_rad(g[0])) * Quaternion(Vector3.BACK, deg_to_rad(g[2]))
			var rep := esqueleto.get_bone_global_rest(i).basis.get_rotation_quaternion()
			esqueleto.set_bone_pose_rotation(i, esqueleto.get_bone_rest(i).basis.get_rotation_quaternion() * rep.inverse() * giro * rep)
		for osso: String in ["LeftFoot", "RightFoot", "LeftToes", "RightToes"]:
			var i := esqueleto.find_bone(osso)
			desce = minf(desce, esqueleto.get_bone_global_pose(i).origin.y - esqueleto.get_bone_global_rest(i).origin.y)
	no.position.y = -desce * no.scale.y


func _foto_corpo(pessoa: Node3D, tamanho: Vector2i, giro: float, campo: float, alvo: Vector3, texto := "", alto := 0.0) -> Image:
	_estudio._janela.size = tamanho
	_estudio._camera.fov = 20.0
	_legenda.text = texto
	_legenda.add_theme_font_size_override(&"font_size", 30)
	_legenda.position = Vector2(0.0, tamanho.y - 46.0)
	_legenda.size = Vector2(tamanho.x, 44.0)
	_estudio._chao.visible = false
	if _estudio.personagem() != pessoa:
		_estudio.mostrar(pessoa)
		_posar(pessoa, pessoa.get_meta(&"pose", "natural"))      # entrar na cena devolve os ossos ao repouso
	_estudio._alvo = alvo
	_estudio._distancia = campo * 0.5 / tan(deg_to_rad(10.0))
	_estudio._giro = deg_to_rad(giro)
	_estudio._inclinacao = -deg_to_rad(alto)
	_estudio._mover_camera()
	var foto: Image = await _estudio.fotografar()
	foto.convert(Image.FORMAT_RGB8)
	return foto


## Onde o osso está, já posado.
func _osso(no: Node3D, nome: String) -> Vector3:
	var e := no.find_child("Corpo", true, false).get_parent() as Skeleton3D
	return no.transform * e.get_bone_global_pose(e.find_bone(nome)).origin


## A principal: vestidos, de frente, três quartos, lado, costas.
func _corpo(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	_luz("estudio")
	for sexo: String in sexos:
		var p := _vestida(sexo, "vila")
		for g: float in [0.0, 38.0, 90.0, 180.0]:
			fotos.append(await _foto_corpo(p, Vector2i(620, 1180), g, 1.94, Vector3(0, 0.90, 0)))
	return _juntar(fotos, 4)


## Cada forma no mínimo, no meio e no máximo; duas por linha.
func _formas_do_corpo(sexos: Array, roupa: String) -> Image:
	var fotos: Array[Image] = []
	_luz("estudio")
	for sexo: String in sexos:
		var lista: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_pasta(sexo) + "corpo.json"))["formas"]
		for forma: String in lista:
			for q: String in ["minimo", "", "maximo"]:
				var p := _vestida(sexo, roupa, "natural", {forma: lista[forma][q]} if q != "" else {})
				var texto: String = "%s: %s" % [lista[forma]["nome"], lista[forma]["menos"]] if q == "minimo" else "meio" if q == "" else lista[forma]["mais"]
				fotos.append(await _foto_corpo(p, Vector2i(400, 760), VISTA.get(forma, 0.0), 2.10, Vector3(0, 0.84, 0), texto))
	return _completar(fotos, 6)


func _formas_treino(sexos: Array) -> Image:
	return await _formas_do_corpo(sexos, "treino")


func _formas_vila(sexos: Array) -> Image:
	return await _formas_do_corpo(sexos, "vila")


## Seis pessoas bem diferentes, de frente e de três quartos.
func _pessoas(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	_luz("estudio")
	for sexo: String in sexos:
		for g: float in [0.0, 50.0]:
			for q: Array in PESSOAS[sexo]:
				var p := _vestida(sexo, "vila", "natural", q[2], {"pele": q[3], "cabelo": q[4], "sobrancelha": Color(q[4]).darkened(0.25).to_html(false)}, q[5])
				p.scale = Vector3.ONE * float(q[1])
				_posar(p, "natural")
				fotos.append(await _foto_corpo(p, Vector2i(460, 960), g, 2.30, Vector3(0, 0.94, 0), q[0] if g == 0.0 else ""))
	return _juntar(fotos, 6)


func _espada(no: Node3D) -> void:
	var e := no.find_child("Corpo", true, false).get_parent() as Skeleton3D
	var preso := BoneAttachment3D.new()
	e.add_child(preso)
	preso.bone_name = "RightHand"
	var palma: float = absf(e.get_bone_global_rest(e.find_bone("RightMiddleProximal")).origin.x - e.get_bone_global_rest(e.find_bone("RightHand")).origin.x)
	var espada := Node3D.new()
	var lugar := e.get_bone_global_rest(e.find_bone("RightHand"))
	# no repouso a mão direita aponta para -x, com a palma para baixo: o cabo passa na frente dela, de trás para a frente
	espada.transform = lugar.affine_inverse() * Transform3D(Basis.IDENTITY, lugar.origin + Vector3(-palma * 0.93, -palma * 0.30, 0.0))
	preso.add_child(espada)
	for q: Array in [[Vector3(0.022, 0.022, 0.17), 0.0, "5a3a28"], [Vector3(0.035, 0.16, 0.022), 0.095, "c9a24a"], [Vector3(0.010, 0.045, 0.78), 0.49, "dfe4ea"], [Vector3(0.034, 0.034, 0.034), -0.095, "c9a24a"]]:
		var m := MeshInstance3D.new()
		var caixa := BoxMesh.new()
		caixa.size = q[0]
		m.mesh = caixa
		var cor := StandardMaterial3D.new()
		cor.albedo_color = Color(q[2])
		cor.roughness = 0.6
		m.material_override = cor
		m.position.z = q[1]
		espada.add_child(m)


func _banco(no: Node3D) -> void:
	var m := MeshInstance3D.new()
	var caixa := BoxMesh.new()
	var alto := _osso(no, "Hips").y - 0.115
	caixa.size = Vector3(0.46, alto, 0.36)
	m.mesh = caixa
	var cor := StandardMaterial3D.new()
	cor.albedo_color = Color("9a7a58")
	m.material_override = cor
	m.position = Vector3(0, alto * 0.5 - no.position.y, -0.06)
	no.add_child(m)


func _posicoes(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	_luz("estudio")
	for sexo: String in sexos:
		var linhas: Array = [[], []]
		for q: Array in [["natural", "parado"], ["passo", "andando"], ["sentado", "sentado"], ["bracos_cima", "braços para cima"], ["mao_na_cintura", "mão na cintura"], ["espada", "segurando a espada"]]:
			var p := _vestida(sexo, "vila", q[0])
			if q[0] == "espada":
				_espada(p)
			if q[0] == "sentado":
				_banco(p)
			linhas[0].append(await _foto_corpo(p, Vector2i(520, 1000), 30.0 if q[0] != "bracos_cima" else 0.0, 2.40, Vector3(0, 1.00, 0), q[1]))
			linhas[1].append(await _foto_corpo(p, Vector2i(520, 1000), -90.0 if q[0] in ["mao_na_cintura", "espada"] else 90.0 if q[0] != "mao_na_cintura" else 0.0, 2.40, Vector3(0, 1.00, 0.08)))
		fotos.append_array(linhas[0])
		fotos.append_array(linhas[1])
	return _juntar(fotos, 6)


## As mãos de perto: soltas, fechadas e com o cabo da espada.
func _maos(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	_luz("estudio")
	for sexo: String in sexos:
		var campo := 0.26 if sexo == "f" else 0.30
		for q: Array in [["natural", "LeftMiddleProximal", [90.0, 0.0, -40.0]], ["espada", "RightMiddleProximal", [-90.0, 0.0, 70.0]]]:
			var p := _vestida(sexo, "vila", q[0])
			if q[0] == "espada":
				_espada(p)
			_estudio.mostrar(p)
			_posar(p, q[0])
			for g: float in q[2]:
				fotos.append(await _foto_corpo(p, Vector2i(520, 520), g, campo, _osso(p, q[1])))
	return _juntar(fotos, 6)


## A emenda do pescoço em quatro tons de pele, com a luz do estúdio e com a do lado.
func _pescoco(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	for sexo: String in sexos:
		for l: String in ["estudio", "lado"]:
			_luz(l, l == "lado")
			for tom: String in TONS:
				var p := _vestida(sexo, "vila" if sexo == "m" else "treino", "natural", {}, {"pele": tom})
				p.find_child("Hair", true, false).visible = false
				for g: float in [15.0, 120.0]:
					fotos.append(await _foto_corpo(p, Vector2i(400, 400), g, 0.26, _osso(p, "Neck") + Vector3(0, 0.0, 0.01)))
	return _juntar(fotos, 8)


## O que o VRoid veste na comparação: camiseta, calça e sapato, como a nossa roupa de treino.
const ROUPA_DO_MOLDE := {
	"f": {"cima": "cima_f05", "baixo": "baixo_f02", "calcado": "calcado_f03", "cabelo": "cabelo_f11"},
	"m": {"cima": "cima_m05", "baixo": "baixo_m02", "calcado": "calcado_m03", "cabelo": "cabelo_m02"},
}


## Conferência interna: o nosso ao lado do VRoid que serviu de molde de medidas, os dois vestidos do mesmo jeito.
func _molde(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	_luz("estudio")
	for sexo: String in sexos:
		var nosso := _vestida(sexo, "treino")
		var dele: Node3D
		for base: Resource in Configuracao.carregar_bases():
			if base.sexo == sexo:
				var catalogo := CatalogoPecas.new(base, Configuracao.pasta_personagens())
				var r := ReceitaNpc.new()
				r.usar_base(base)
				r.catalogo = catalogo.versoes.atual()
				for encaixe: String in ROUPA_DO_MOLDE[sexo]:
					r.vestir(encaixe, ROUPA_DO_MOLDE[sexo][encaixe], base)
				dele = Montador.new(catalogo).montar(r)
		_posar(dele, "natural")
		_parar_molas(dele)
		var pares: Array = [[], []]
		for q: Array in [[0, nosso, "nosso"], [1, dele, "VRoid"]]:
			for g: float in [0.0, 38.0, 90.0, 180.0]:
				pares[q[0]].append(await _foto_corpo(q[1], Vector2i(420, 900), g, 2.06, Vector3(0, 0.86, 0), q[2] if g == 0.0 else ""))
		for i: int in 4:
			fotos.append(pares[0][i])
			fotos.append(pares[1][i])
	return _juntar(fotos, 8)


## O rosto aprovado (propria_rosto_v2) em cima e o de agora embaixo, na mesma pose. Conta os pontos de cor que mudaram do queixo para cima.
func _rosto(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	_luz("estudio")
	for sexo: String in sexos:
		var linhas: Array = [[], []]
		for g: float in [0.0, 38.0, 90.0, 180.0]:
			for vez: int in 2:
				PASTA = "res://personagens/propria_rosto_v2/" if vez == 0 else "res://personagens/propria/"
				var p := _pessoa(sexo) if vez == 0 else _vestida(sexo, "vila", "so_os_bracos")
				if vez == 1:
					_estudio.mostrar(p)
					_posar(p, "so_os_bracos")
				linhas[vez].append(await _foto(p, Vector2i(520, 520), g, 0.0, 0.34, ""))
			var a: Image = linhas[0][-1]
			var b: Image = linhas[1][-1]
			# o queixo fica a 0,075 m do alvo: a conta vai do alto até ele
			var ate := int(520 * (0.5 + 0.070 / 0.34))
			var muda := 0
			for y: int in ate:
				for x: int in 520:
					var ca := a.get_pixel(x, y)
					var cb := b.get_pixel(x, y)
					if maxf(absf(ca.r - cb.r), maxf(absf(ca.g - cb.g), absf(ca.b - cb.b))) > 0.02:
						muda += 1
			print("ROSTO %s giro %d: %d de %d pontos mudaram do queixo para cima" % [sexo, g, muda, ate * 520])
		fotos.append_array(linhas[0])
		fotos.append_array(linhas[1])
	return _juntar(fotos, 4)


## As correções da BP1.3 (pescoço da mulher, botas, gibão): o corpo aprovado (propria_corpo_v1) à esquerda e o de agora à direita.
func _correcoes(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	_luz("estudio")
	for sexo: String in sexos:
		for perto: Array in [[1.94, 0.90], [0.62, 1.40 if sexo == "f" else 1.50], [0.50, 0.16]]:
			for vez: int in 2:
				PASTA = "res://personagens/propria_corpo_v1/" if vez == 0 else "res://personagens/propria/"
				_poses = {}
				var p := _vestida(sexo, "vila")
				for g: float in [0.0, 38.0, 90.0, 180.0]:
					fotos.append(await _foto_corpo(p, Vector2i(400, 780) if perto[0] > 1.0 else Vector2i(400, 400), g, perto[0], Vector3(0, perto[1], 0),
						("antes" if vez == 0 else "depois") if g == 0.0 and perto[0] > 1.0 else ""))
	# as linhas têm alturas diferentes: junta cada tipo e empilha
	var linhas: Array[Image] = []
	for i: int in range(0, fotos.size(), 8):
		linhas.append(_juntar(fotos.slice(i, i + 8), 8))
	var alto := 0
	for l: Image in linhas:
		alto += l.get_height()
	var folha := Image.create_empty(linhas[0].get_width(), alto, false, Image.FORMAT_RGB8)
	var y := 0
	for l: Image in linhas:
		l.convert(Image.FORMAT_RGB8)
		folha.blit_rect(l, Rect2i(Vector2i.ZERO, l.get_size()), Vector2i(0, y))
		y += l.get_height()
	return folha
