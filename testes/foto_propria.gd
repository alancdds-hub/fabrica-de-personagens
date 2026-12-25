extends SceneTree
## Fotos da base própria (BP1), direto dos .vrm de personagens/propria/, sem passar pela receita: a ligação é da BP1.3.
## Precisa de tela.
##   godot --path . --script testes/foto_propria.gd -- <saida.png> rostos|expressoes|variacoes|sombra|olhar [f|m]
## As fotos usam o estúdio do plugin (painel/estudio_fotos.gd): a mesma luz, câmera e fundo da prévia.

const EstudioFotos := preload("res://addons/fabrica_personagens/painel/estudio_fotos.gd")
const Carregador := preload("res://addons/fabrica_personagens/nucleo/carregador_modelo.gd")
const RostoVivo := preload("res://addons/fabrica_personagens/execucao/rosto_vivo.gd")
## A pasta das peças prontas; "antes_depois" compara com a versão 1 guardada em propria_rosto_v1 (fora do git).
static var PASTA := "res://personagens/propria/"
const PASTAS := {"f": "feminino/", "m": "masculino/"}
const CABELOS := {"f": "cabelo_f101", "m": "cabelo_m101"}
## Giro e altura da luz, em graus. A primeira é a do estúdio.
const LUZES := {"estudio": Vector2(15, 12), "lado": Vector2(62, 25), "alto": Vector2(-35, 58)}

var _estudio: EstudioFotos
var _sol: DirectionalLight3D
var _legenda: Label


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	await process_frame
	_estudio = EstudioFotos.new()
	root.add_child(_estudio)
	_sol = _estudio.find_children("*", "DirectionalLight3D", true, false)[0]
	_legenda = _estudio._legenda
	var sexos: Array = [args[2]] if args.size() > 2 else ["f", "m"]
	var folha: Image = await call(&"_" + args[1], sexos)
	if folha != null:
		folha.save_png(args[0])
		print("FOTO ", args[0])
	quit()


## A pessoa: cabeça e cabelo no mesmo nó. `tracos` é forma -> valor (usa o arquivo com os traços).
func _pessoa(sexo: String, tracos: Dictionary = {}, cores: Dictionary = {}, com_cabelo := true, cabelo := "") -> Node3D:
	var pasta: String = PASTA + PASTAS[sexo]
	var no := Node3D.new()
	var rosto := Carregador.carregar(pasta + "cabeca.vrm", true)
	no.add_child(rosto)
	if not tracos.is_empty():
		_aplicar_tracos(rosto, Carregador.carregar(pasta + "cabeca_formas.vrm", false), tracos)
	var arquivo: String = pasta + (cabelo if cabelo != "" else CABELOS[sexo]) + ".vrm"
	if com_cabelo and FileAccess.file_exists(arquivo):
		no.add_child(Carregador.carregar(arquivo, false))
	for m: Node in no.find_children("*", "MeshInstance3D", true, false):
		for i: int in m.mesh.get_surface_count():
			_pintar(m, i, cores)
	return no


func _pintar(malha: MeshInstance3D, i: int, cores: Dictionary) -> void:
	var original := malha.mesh.surface_get_material(i) as ShaderMaterial
	if original == null:
		return
	for parte: String in {"_PELE": "pele", "_IRIS": "olhos", "_SOBRANCELHA": "sobrancelha", "Cabelo": "cabelo"}:
		var alvo: String = {"_PELE": "pele", "_IRIS": "olhos", "_SOBRANCELHA": "sobrancelha", "Cabelo": "cabelo"}[parte]
		if original.resource_name.contains(parte) and cores.has(alvo):
			var m := original.duplicate() as ShaderMaterial
			var cor := Color(cores[alvo])
			m.set_shader_parameter(&"_Color", cor)
			m.set_shader_parameter(&"_ShadeColor", sombra_da_pele(cor) if alvo == "pele" else sombra_do_cabelo(cor) if alvo == "cabelo" else cor.darkened(0.1))
			if original.next_pass != null:
				m.next_pass = original.next_pass.duplicate()
				m.next_pass.set_shader_parameter(&"_OutlineColor", Color(cor.r * 0.42, cor.g * 0.30, cor.b * 0.30))
			malha.set_surface_override_material(i, _sem_sombra_projetada(m))
			return
	# Sem cor pedida: o importador entrega a cor do VRM em escala linear, e o MToon espera a da tela. O pintor.gd já escreve certa.
	var certa := original.duplicate() as ShaderMaterial
	for nome: StringName in [&"_Color", &"_ShadeColor"]:
		certa.set_shader_parameter(nome, (original.get_shader_parameter(nome) as Color).linear_to_srgb())
	if original.next_pass != null:
		certa.next_pass = original.next_pass.duplicate()
		certa.next_pass.set_shader_parameter(&"_OutlineColor", (original.next_pass.get_shader_parameter(&"_OutlineColor") as Color).linear_to_srgb())
	malha.set_surface_override_material(i, _sem_sombra_projetada(certa))


## O rosto não recebe sombra projetada: a do cabelo e a dele mesmo chegam pontilhadas. Fica só a borda da luz, limpa.
static func _sem_sombra_projetada(m: ShaderMaterial) -> ShaderMaterial:
	if m.resource_name.begins_with("Propria_Rosto") or m.resource_name.begins_with("Propria_Olhos"):
		m.set_shader_parameter(&"_ReceiveShadowRate", 0.0)
	return m


## A mesma conta de medidas.py: a sombra nasce da cor da pele. Vai para o pintor.gd na BP1.3.
static func sombra_da_pele(cor: Color) -> Color:
	var h := cor.h if cor.h <= 0.5 else cor.h - 1.0
	var claro := clampf((cor.v - 0.35) / 0.6, 0.0, 1.0)
	return Color.from_hsv(fposmod(h - 0.018 * claro, 1.0), minf(1.0, cor.s * 1.30 + 0.09 * claro), cor.v * (0.68 + 0.16 * claro))


static func sombra_do_cabelo(cor: Color) -> Color:
	return Color(cor.r * 0.70, cor.g * 0.64, cor.b * 0.72)


## Soma os traços na malha do rosto, e corrige as expressões que dependem do traço ("olho_piscar_e@rosto_olhos").
func _aplicar_tracos(rosto: Node3D, com_formas: Node3D, tracos: Dictionary) -> void:
	var alvo := rosto.find_child("Face", true, false) as MeshInstance3D
	var fonte := com_formas.find_child("Face", true, false) as MeshInstance3D
	var de := fonte.mesh as ArrayMesh
	var para := alvo.mesh as ArrayMesh
	var nova := ArrayMesh.new()
	nova.blend_shape_mode = para.blend_shape_mode
	for i: int in para.get_blend_shape_count():
		nova.add_blend_shape(para.get_blend_shape_name(i))
	var nomes := {}
	for i: int in de.get_blend_shape_count():
		nomes[str(de.get_blend_shape_name(i))] = i
	var relativo := para.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_RELATIVE
	for s: int in para.get_surface_count():
		var partes := para.surface_get_arrays(s)
		var formas := para.surface_get_blend_shape_arrays(s)
		var todas := de.surface_get_blend_shape_arrays(s)
		var base_de: PackedVector3Array = de.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		var v: PackedVector3Array = partes[Mesh.ARRAY_VERTEX].duplicate()
		var soma := PackedVector3Array()
		soma.resize(v.size())
		var delta := func(indice: int) -> PackedVector3Array:
			var d: PackedVector3Array = todas[indice][Mesh.ARRAY_VERTEX].duplicate()
			if de.blend_shape_mode != Mesh.BLEND_SHAPE_MODE_RELATIVE:
				for k: int in d.size():
					d[k] -= base_de[k]
			return d
		for t: String in tracos:
			var d: PackedVector3Array = delta.call(nomes[t])
			for k: int in v.size():
				soma[k] += d[k] * float(tracos[t])
		for k: int in v.size():
			v[k] += soma[k]
		partes[Mesh.ARRAY_VERTEX] = v
		for i: int in formas.size():
			var f: PackedVector3Array = formas[i][Mesh.ARRAY_VERTEX].duplicate()
			if not relativo:
				for k: int in f.size():
					f[k] += soma[k]
			for t: String in tracos:
				var chave := "%s@%s" % [para.get_blend_shape_name(i), t]
				if nomes.has(chave):
					var d: PackedVector3Array = delta.call(nomes[chave])
					for k: int in f.size():
						f[k] += d[k] * float(tracos[t])
			formas[i][Mesh.ARRAY_VERTEX] = f
		nova.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, partes, formas, {}, para.surface_get_format(s))
		nova.surface_set_material(s, para.surface_get_material(s))
	alvo.mesh = nova
	com_formas.free()


func _expressao(pessoa: Node3D, pesos: Dictionary) -> void:
	var rosto := pessoa.find_child("Face", true, false) as MeshInstance3D
	for i: int in rosto.mesh.get_blend_shape_count():
		rosto.set_blend_shape_value(i, float(pesos.get(str(rosto.mesh.get_blend_shape_name(i)), 0.0)))


func _olhos(pessoa: Node3D, lados: float, baixo: float) -> void:
	for esqueleto: Skeleton3D in pessoa.find_children("*", "Skeleton3D", true, false):
		for nome: String in ["LeftEye", "RightEye"]:
			var i := esqueleto.find_bone(nome)
			if i >= 0:
				var giro := Quaternion.from_euler(Vector3(deg_to_rad(baixo), deg_to_rad(lados), 0.0))
				esqueleto.set_bone_pose_rotation(i, esqueleto.get_bone_rest(i).basis.get_rotation_quaternion() * giro)


func _luz(nome: String, sombras := false) -> void:
	var g: Vector2 = LUZES[nome]
	_sol.rotation_degrees = Vector3(-g.y, g.x, 0.0)
	_sol.shadow_enabled = sombras


func _foto(pessoa: Node3D, tamanho: Vector2i, giro: float, alto := 0.0, campo := 0.34, texto := "", alvo_y := 0.075) -> Image:
	_estudio._janela.size = tamanho
	_estudio._camera.fov = 20.0
	_legenda.text = texto
	_legenda.position = Vector2(0.0, tamanho.y - 30.0)
	_legenda.size = Vector2(tamanho.x, 28.0)
	_estudio._chao.visible = false
	_estudio.mostrar(pessoa)
	var esqueleto := pessoa.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var queixo := esqueleto.get_bone_global_rest(esqueleto.find_bone("Head")).origin.y - 0.016
	_estudio._alvo = Vector3(0.0, queixo + alvo_y, 0.012)
	_estudio._distancia = campo * 0.5 / tan(deg_to_rad(10.0))
	_estudio._giro = deg_to_rad(giro)
	_estudio._inclinacao = -deg_to_rad(alto)
	_estudio._mover_camera()
	var foto: Image = await _estudio.fotografar()
	foto.convert(Image.FORMAT_RGB8)
	return foto


func _juntar(fotos: Array[Image], colunas: int) -> Image:
	var t := fotos[0].get_size()
	var folha := Image.create_empty(t.x * colunas, t.y * ceili(float(fotos.size()) / colunas), false, Image.FORMAT_RGB8)
	folha.fill(Color(0.23, 0.25, 0.29))
	for i: int in fotos.size():
		folha.blit_rect(fotos[i], Rect2i(Vector2i.ZERO, t), Vector2i(i % colunas * t.x, i / colunas * t.y))
	return folha


## A primeira conferência da BP1.1: rosto careca, 3 luzes (e a do lado com sombra projetada) por 4 tons de pele.
func _sombra(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	for sexo: String in sexos:
		for tom: String in ["f7dcc8", "ecc3a0", "b57d56", "6b4330"]:
			var p := _pessoa(sexo, {}, {"pele": tom}, false)
			for l: String in LUZES:
				_luz(l)
				for g: float in [0.0, 40.0]:
					fotos.append(await _foto(p, Vector2i(300, 340), g, 0.0, 0.30, l if g == 0.0 else ""))
	return _juntar(fotos, 6)


func _dado(arquivo: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://ferramentas/blender/propria/" + arquivo))


## Cinco ângulos nas três luzes (a do lado com sombra projetada), e de cima.
func _rostos(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	for sexo: String in sexos:
		var p := _pessoa(sexo)
		for l: String in LUZES:
			_luz(l, l != "estudio")
			for g: Vector2 in [Vector2(0, 0), Vector2(-40, 0), Vector2(40, 0), Vector2(90, 0), Vector2(180, 0), Vector2(20, 45)]:
				fotos.append(await _foto(p, Vector2i(400, 420), g.x, g.y, 0.36, {"estudio": "luz do estúdio", "lado": "luz de lado", "alto": "luz do alto"}[l] if g == Vector2.ZERO else ""))
	return _juntar(fotos, 6)


## Os três cabelos em oito ângulos.
func _cabelos(_sexos: Array) -> Image:
	var fotos: Array[Image] = []
	_luz("estudio")
	for c: Array in [["f", "cabelo_f101"], ["f", "cabelo_f102"], ["m", "cabelo_m101"]]:
		var p := _pessoa(c[0], {}, {}, true, c[1])
		for i: int in 8:
			var comprido: bool = c[1] == "cabelo_f102"
			fotos.append(await _foto(p, Vector2i(300, 340), i * 45.0, 12.0 if i % 2 == 1 else 0.0, 0.52 if comprido else 0.36, c[1] if i == 0 else "", 0.0 if comprido else 0.075))
	return _juntar(fotos, 8)


## As oito expressões, de frente e três quartos.
func _expressoes(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	_luz("estudio")
	for sexo: String in sexos:
		var p := _pessoa(sexo)
		for g: float in [0.0, 35.0]:
			for e: Dictionary in _dado("expressoes.json")["expressoes"]:
				_expressao(p, e["formas"])
				var olhar: Array = e.get("olhar", [0.0, 0.0])
				_olhos(p, olhar[0], olhar[1])
				var gotas := _lagrimas(p) if e.has("lagrima") else null
				fotos.append(await _foto(p, Vector2i(300, 330), g, 0.0, 0.30, e["nome"] if g == 0.0 else "", 0.07))
				if gotas != null:
					gotas.free()
	return _juntar(fotos, 8)


## Gotas como as do plugin (execucao/rosto_vivo.gd), sob cada olho.
func _lagrimas(pessoa: Node3D) -> Node3D:
	var rosto := pessoa.find_child("Face", true, false) as MeshInstance3D
	var esqueleto := pessoa.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var no := Node3D.new()
	esqueleto.add_child(no)
	for nome: String in ["LeftEye", "RightEye"]:
		var olho := esqueleto.get_bone_global_rest(esqueleto.find_bone(nome)).origin
		var frente := 0.0
		var lado := 0.0345 * signf(olho.x)          # sob a íris: o osso do olho fica bem atrás e mais para dentro
		for p: Vector3 in rosto.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			if absf(p.x - lado) < 0.012 and absf(p.y - olho.y + 0.034) < 0.012:
				frente = maxf(frente, p.z)
		var gota := MeshInstance3D.new()
		gota.mesh = RostoVivo._malha_da_lagrima()
		gota.position = Vector3(lado, olho.y - 0.034, frente + 0.002)
		no.add_child(gota)
	return no


## Seis rostos por sexo, do bonito ao feio: frente, três quartos, e piscando (prova das correções).
func _variacoes(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	_luz("estudio")
	for sexo: String in sexos:
		var frente: Array[Image] = []
		var lado: Array[Image] = []
		for r: Dictionary in _dado("rostos.json")[sexo]:
			var cores := {"pele": r["pele"], "olhos": r["olhos"], "cabelo": r["cabelo"], "sobrancelha": Color(r["cabelo"]).darkened(0.25).to_html(false)}
			var p := _pessoa(sexo, r["tracos"], cores, true, r["penteado"])
			frente.append(await _foto(p, Vector2i(380, 400), 0.0, 0.0, 0.34, r["nome"]))
			lado.append(await _foto(p, Vector2i(380, 400), 40.0, 0.0, 0.34))
		fotos.append_array(frente)
		fotos.append_array(lado)
	return _juntar(fotos, 6)


## Cada traço em -1 e +1, e o piscar por cima.
func _tracos(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	_luz("estudio")
	for sexo: String in sexos:
		for t: String in JSON.parse_string(FileAccess.get_file_as_string(PASTA + PASTAS[sexo] + "cabeca_formas.json"))["tracos"]:
			for v: float in [-1.0, 1.0]:
				var p := _pessoa(sexo, {t: v}, {}, false)
				fotos.append(await _foto(p, Vector2i(220, 250), 0.0 if t != "rosto_macas" else 35.0, 0.0, 0.27, "%s %+d" % [t.trim_prefix("rosto_"), v], 0.065))
				_expressao(p, {"olho_piscar_e": 1.0, "olho_piscar_d": 1.0})
				fotos.append(await _foto(p, Vector2i(220, 250), 0.0, 0.0, 0.27, "", 0.065))
	return _juntar(fotos, 8)


## Os olhos: no limite do olhar, piscando e a 3 m.
func _olhar(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	_luz("estudio")
	for sexo: String in sexos:
		var p := _pessoa(sexo)
		var limite: Array = JSON.parse_string(FileAccess.get_file_as_string(PASTA + PASTAS[sexo] + "cabeca.json"))["limite_do_olhar"]
		for q: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1), Vector2(1, 1), Vector2(-1, -1)]:
			var o := q * Vector2(limite[0], limite[1])
			_olhos(p, o.x, o.y)
			for g: float in [0.0, 40.0]:
				fotos.append(await _foto(p, Vector2i(400, 220), g, 0.0, 0.16, "%d, %d" % [o.x, o.y] if g == 0.0 else "", 0.09))
		_olhos(p, 0, 0)
		for q: float in [0.5, 1.0]:
			_expressao(p, {"olho_piscar_e": q, "olho_piscar_d": q})
			for g: float in [0.0, 40.0]:
				fotos.append(await _foto(p, Vector2i(400, 220), g, 0.0, 0.16, "piscar %d%%" % (q * 100) if g == 0.0 else "", 0.09))
	return _juntar(fotos, 6)


## Versão 1 (etiqueta rosto-v1) em cima e a nova embaixo: frente, três quartos, perfil, costas e a silhueta do perfil em preto.
func _antes_depois(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	_luz("estudio")
	for sexo: String in sexos:
		for c: String in {"f": ["cabelo_f101", "cabelo_f102"], "m": ["cabelo_m101"]}[sexo]:
			for vez: String in ["propria_rosto_v1", "propria"]:
				PASTA = "res://personagens/%s/" % vez
				var p := _pessoa(sexo, {}, {}, true, c)
				# o pescoço da nova fica mais à frente do osso: centra pela cabeça, para a comparação ser justa
				p.position.z = 0.0 if vez == "propria_rosto_v1" else 0.013
				for v: float in [0.0, 38.0, 90.0, 180.0]:
					fotos.append(await _foto(p, Vector2i(560, 600), v, 0.0, 0.46, ("VERSÃO 1" if vez == "propria_rosto_v1" else "NOVA") if v == 0.0 else "", 0.03))
				fotos.append(await _silhueta(p, Vector2i(560, 600)))
	return _juntar(fotos, 5)


## O perfil todo em preto, sem cabelo: se em preto não parecer um rosto bonito, não está pronto.
func _silhueta(pessoa: Node3D, tamanho: Vector2i) -> Image:
	var preto := StandardMaterial3D.new()
	preto.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	preto.albedo_color = Color.BLACK
	for m: MeshInstance3D in pessoa.find_children("*", "MeshInstance3D", true, false):
		m.visible = m.name != "Hair"
		for i: int in m.mesh.get_surface_count():
			m.set_surface_override_material(i, preto)
	return await _foto(pessoa, tamanho, 90.0, 0.0, 0.46, "", 0.03)


## Folha para aprovar: os três cabelos grandes, em seis vistas.
func _folha(_sexos: Array) -> Image:
	var fotos: Array[Image] = []
	_luz("estudio")
	for c: Array in [["f", "cabelo_f101", "Chanel com franja de lado"], ["f", "cabelo_f102", "Comprido solto"], ["m", "cabelo_m101", "Curto de lado"]]:
		var p := _pessoa(c[0], {}, {}, true, c[1])
		for g: float in [0.0, 38.0, 90.0, 145.0, 180.0, -38.0]:
			fotos.append(await _foto(p, Vector2i(520, 600), g, 0.0, 0.54 if c[1] == "cabelo_f102" else 0.46, c[2] if g == 0.0 else "", -0.005 if c[1] == "cabelo_f102" else 0.03))
	return _juntar(fotos, 6)
