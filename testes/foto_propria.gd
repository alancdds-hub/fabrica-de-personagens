extends SceneTree
## Fotos da base própria (BP1), direto dos .vrm de personagens/propria/, sem passar pela receita: a ligação é da BP1.3.
## Precisa de tela.
##   godot --path . --script testes/foto_propria.gd -- <saida.png> rostos|expressoes|variacoes|sombra|olhar [f|m]
## As fotos usam o estúdio do plugin (painel/estudio_fotos.gd): a mesma luz, câmera e fundo da prévia.

const EstudioFotos := preload("res://addons/fabrica_personagens/painel/estudio_fotos.gd")
const Carregador := preload("res://addons/fabrica_personagens/nucleo/carregador_modelo.gd")
const PASTA := "res://personagens/propria/"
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
			malha.set_surface_override_material(i, m)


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
	var face := pessoa.find_child("Face", true, false) as MeshInstance3D
	var caixa := face.get_aabb()
	_estudio._alvo = Vector3(0.0, caixa.end.y - 0.227 + alvo_y, 0.012)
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
