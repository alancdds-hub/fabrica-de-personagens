@tool
extends RefCounted
## Emblema de guilda (ou de ordem, casa, templo): um desenho de duas cores num lugar fixo da roupa.
## Na receita: "emblema": {"desenho": "lua", "lugar": "peito", "cor_1": "#2c3a6b", "cor_2": "#e8d27a"}. Só "desenho"
## é obrigatório. Os desenhos são dado (emblemas/*.emblemas.json, os do plugin e os do projeto), e os lugares ficam
## na base (PerfilDeBase.lugares_de_emblema).
##
## O emblema é um remendo de malha encostado na roupa, com os ossos e pesos dela: dobra e anda junto, e a peça
## guardada não muda. É feito depois das formas de corpo, então acompanha a roupa que cresceu, e o lugar dele anda
## com o corpo (peito mais alto com mais busto, mais fundo com mais peso).

const Configuracao := preload("configuracao.gd")
const PerfilDeBase := preload("perfil_de_base.gd")
const ReceitaNpc := preload("receita_npc.gd")
const DefinicaoModulo := preload("definicao_modulo.gd")
const Dados := preload("dados.gd")
const Procedencia := preload("procedencia.gd")

const EXTENSAO := ".emblemas.json"
const NOME_DO_NO := "Emblema"
const SHADER := preload("res://addons/Godot-MToon-Shader/mtoon_trans.gdshader")
const LADO_DA_IMAGEM := 512
## Quadros por lado do remendo.
const QUADROS := 12
## Quanto o remendo fica à frente do pano, em metros.
const FOLGA := 0.002
## Salto maior que isto na roupa (casaco aberto) não puxa o emblema para dentro.
const DEGRAU := 0.035
const GUARDADOS := 256

## id -> {"id", "nome", "cor_1", "cor_2", "svg"}
var desenhos: Dictionary[String, Dictionary] = {}
var erros: PackedStringArray = []
var _nomes: Dictionary[String, String] = {}
var _materiais: Dictionary[Array, ShaderMaterial] = {}
## [malha da roupa, lugar] -> remendo, ou null se não há pano ali.
var _remendos: Dictionary[Array, ArrayMesh] = {}


func _init(pastas: Array[String] = [Configuracao.PASTA_EMBLEMAS_DO_PLUGIN, Configuracao.pasta_emblemas()]) -> void:
	for pasta: String in pastas:
		if not DirAccess.dir_exists_absolute(pasta):
			continue
		for arquivo: String in DirAccess.get_files_at(pasta):
			if arquivo.ends_with(EXTENSAO):
				_ler_arquivo(pasta.path_join(arquivo))


func _ler_arquivo(caminho: String) -> void:
	var lido := Dados.de_texto(FileAccess.get_file_as_string(caminho))
	var lista: Variant = lido["dados"].get("emblemas") if lido["dados"] != null else null
	if not lista is Array:
		erros.append("%s: esperava {\"emblemas\": [...]} %s" % [caminho.get_file(), lido["erro"]])
		return
	for d: Variant in lista:
		if not d is Dictionary or str(d.get("id", "")).is_empty() or not d.get("svg") is String:
			erros.append("%s: emblema sem id ou sem svg" % caminho.get_file())
			continue
		var id := str(d["id"])
		desenhos[id] = d
		for nome: String in [id, str(d.get("nome", id))]:
			_nomes[DefinicaoModulo.simplificar(nome)] = id


## O desenho pelo id ou pelo nome, ou {}.
func achar(texto: String) -> Dictionary:
	return desenhos.get(_nomes.get(DefinicaoModulo.simplificar(texto), ""), {})


## A cor que vale: a da receita, senão a do desenho.
func cor(emblema: Dictionary, qual: String) -> Color:
	var pedida := str(emblema.get(qual, ""))
	if not Color.html_is_valid(pedida):
		pedida = str(achar(str(emblema.get("desenho", ""))).get(qual, ""))
	return Color.html(pedida) if Color.html_is_valid(pedida) else Color.WHITE


## O lugar pedido, ou o primeiro da base.
static func lugar_de(emblema: Dictionary, base: PerfilDeBase) -> String:
	var lugar := str(emblema.get("lugar", ""))
	if not lugar.is_empty() or base.lugares_de_emblema.is_empty():
		return lugar
	return base.lugares_de_emblema.keys()[0]


## Põe o emblema da receita sobre a roupa. "roupas" são as malhas onde ele pode ficar. Devolve por que não deu, ou "".
## "mover" diz quanto anda um lugar do corpo por causa das formas (o peito de quem engordou ou ganhou busto): o
## emblema fica no mesmo lugar do corpo, e não no mesmo ponto do espaço.
func aplicar(receita: ReceitaNpc, base: PerfilDeBase, roupas: Array[MeshInstance3D], personagem: Node3D,
		mover: Callable = Callable()) -> String:
	if receita.emblema.is_empty():
		return ""
	if achar(str(receita.emblema.get("desenho", ""))).is_empty():
		return "emblema: não conheço o desenho \"%s\"" % receita.emblema.get("desenho", "")
	var lugar := lugar_de(receita.emblema, base)
	if not base.lugares_de_emblema.has(lugar):
		return "emblema: não conheço o lugar \"%s\"; use %s" % [lugar, ", ".join(PackedStringArray(base.lugares_de_emblema.keys()))]
	var onde: Dictionary = base.lugares_de_emblema[lugar]
	if mover.is_valid():
		onde = onde.duplicate()
		onde["centro"] = (onde["centro"] as Vector3) + (mover.call(onde["centro"]) as Vector3)
	var da_frente: MeshInstance3D = null
	var mais_perto := INF
	for roupa: MeshInstance3D in roupas:
		var perto := _distancia(_remendo(roupa.mesh, base, lugar, onde))
		if perto < mais_perto:
			mais_perto = perto
			da_frente = roupa
	if da_frente == null:
		return "emblema: não há roupa neste lugar (%s)" % base.lugares_de_emblema[lugar].get("nome", lugar)
	var no := MeshInstance3D.new()
	no.name = NOME_DO_NO
	no.mesh = _remendo(da_frente.mesh, base, lugar, onde)
	no.skin = da_frente.skin
	# O emblema é um remendo da malha da roupa: vale a origem dela também.
	no.set_meta(Procedencia.META, Procedencia.de(da_frente) + Procedencia.etiqueta("emblema", "propria_desenho"))
	da_frente.get_parent().add_child(no)
	no.owner = personagem
	no.skeleton = no.get_path_to(da_frente.get_parent())
	pintar(personagem, receita)
	return ""


## Só as cores e o desenho; o lugar continua o da montagem.
func pintar(personagem: Node3D, receita: ReceitaNpc) -> void:
	var no := personagem.find_child(NOME_DO_NO, true, false) as MeshInstance3D
	if no != null and not receita.emblema.is_empty():
		no.material_override = _material(receita.emblema)


## A figura pronta, para a prévia do painel e para os testes. null se não houver o desenho.
func imagem(emblema: Dictionary, lado: int = LADO_DA_IMAGEM) -> Image:
	var d := achar(str(emblema.get("desenho", "")))
	if d.is_empty():
		return null
	var svg := "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"100\" height=\"100\" viewBox=\"0 0 100 100\">%s</svg>" % d["svg"]
	for qual: String in ["cor_1", "cor_2"]:
		svg = svg.replace("\"%s\"" % qual, "\"#%s\"" % cor(emblema, qual).to_html(false))
	var figura := Image.new()
	return figura if figura.load_svg_from_string(svg, lado / 100.0) == OK else null


func _material(emblema: Dictionary) -> ShaderMaterial:
	var chave := [str(emblema.get("desenho", "")), cor(emblema, "cor_1"), cor(emblema, "cor_2")]
	if not _materiais.has(chave):
		if _materiais.size() >= GUARDADOS:
			_materiais.clear()
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.resource_name = "Emblema_FIXO"
		var figura := imagem(emblema)
		if figura != null:
			figura.fix_alpha_edges()
			figura.generate_mipmaps()
			var textura := ImageTexture.create_from_image(figura)
			m.set_shader_parameter(&"_MainTex", textura)
			m.set_shader_parameter(&"_ShadeTexture", textura)
		m.set_shader_parameter(&"_Color", Color.WHITE)
		m.set_shader_parameter(&"_ShadeColor", Color(0.7, 0.72, 0.88))
		m.set_shader_parameter(&"_ShadeShift", -0.05)
		m.set_shader_parameter(&"_ShadeToony", 0.95)
		_materiais[chave] = m
	return _materiais[chave]


## Quão perto de quem olha está o remendo; INF se ali não há pano.
static func _distancia(remendo: ArrayMesh) -> float:
	return remendo.get_meta(&"distancia") if remendo != null else INF


func _remendo(roupa: Mesh, base: PerfilDeBase, lugar: String, onde: Dictionary) -> ArrayMesh:
	var chave := [roupa, base.id, lugar, onde["centro"]]
	if not _remendos.has(chave):
		if _remendos.size() >= GUARDADOS:
			_remendos.clear()
		_remendos[chave] = _cortar(roupa, onde)
	return _remendos[chave]


## Uma grade quadrada, jogada sobre a roupa como uma sombra: cada ponto para no pano e copia os pesos dele.
static func _cortar(roupa: Mesh, lugar: Dictionary) -> ArrayMesh:
	var rumo: Vector3 = lugar["olhar"].normalized()
	var acima: Vector3 = lugar["acima"].normalized()
	var direita := rumo.cross(acima)
	var tamanho: float = lugar["tamanho"]
	var origem: Vector3 = lugar["centro"] - rumo * 0.5
	# Só os triângulos que podem estar no caminho.
	var faces := PackedVector3Array()
	var donos: Array[Vector4i] = []
	var superficies: Array[Array] = []
	var alcance := tamanho * 0.75
	for s: int in roupa.get_surface_count():
		var partes := roupa.surface_get_arrays(s)
		superficies.append(partes)
		var pontos: PackedVector3Array = partes[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = partes[Mesh.ARRAY_INDEX]
		for i: int in range(0, indices.size(), 3):
			var a := pontos[indices[i]] - origem
			var b := pontos[indices[i + 1]] - origem
			var c := pontos[indices[i + 2]] - origem
			if maxf(a.dot(direita), maxf(b.dot(direita), c.dot(direita))) < -alcance \
					or minf(a.dot(direita), minf(b.dot(direita), c.dot(direita))) > alcance \
					or maxf(a.dot(acima), maxf(b.dot(acima), c.dot(acima))) < -alcance \
					or minf(a.dot(acima), minf(b.dot(acima), c.dot(acima))) > alcance:
				continue
			faces.append_array([a + origem, b + origem, c + origem])
			donos.append(Vector4i(s, indices[i], indices[i + 1], indices[i + 2]))
	if faces.is_empty():
		return null
	var alvo := TriangleMesh.new()
	alvo.create_from_faces(faces)
	var no_meio := alvo.intersect_ray(origem, rumo)
	if no_meio.is_empty():
		return null
	var fundo: float = (no_meio["position"] - origem).dot(rumo)

	var lado := QUADROS + 1
	var achados: Array[Dictionary] = []
	for i: int in lado * lado:
		var u := (i % lado) / float(QUADROS)
		var v := (i / lado) / float(QUADROS)
		var de := origem + direita * (u - 0.5) * tamanho + acima * (0.5 - v) * tamanho
		var toque := alvo.intersect_ray(de, rumo)
		if not toque.is_empty() and absf((toque["position"] - de).dot(rumo) - fundo) > DEGRAU:
			toque = {}
		if not toque.is_empty():
			toque.merge(_do_pano(superficies, donos[toque["face_index"]], toque["position"]))
		toque["de"] = de
		toque["uv"] = Vector2(u, v)
		achados.append(toque)

	var st := SurfaceTool.new()
	st.set_skin_weight_count(SurfaceTool.SKIN_4_WEIGHTS)
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in achados.size():
		var ponto := achados[i]
		var pano := ponto if ponto.has("pesos") else _vizinho(achados, i, lado)
		var altura: float = (pano["position"] - pano["de"]).dot(rumo)
		st.set_uv(ponto["uv"])
		st.set_normal(pano["normal_do_pano"])
		st.set_bones(pano["ossos"])
		st.set_weights(pano["pesos"])
		st.add_vertex(ponto["de"] + rumo * (altura - FOLGA) + pano["normal_do_pano"] * FOLGA * 0.5)
	for y: int in QUADROS:
		for x: int in QUADROS:
			var a := y * lado + x
			for indice: int in [a, a + 1, a + lado + 1, a, a + lado + 1, a + lado]:
				st.add_index(indice)
	st.generate_tangents()
	var malha := st.commit()
	malha.set_meta(&"distancia", fundo)
	return malha


## Normal, ossos e pesos do pano no ponto tocado, misturando os três cantos do triângulo.
static func _do_pano(superficies: Array[Array], dono: Vector4i, onde: Vector3) -> Dictionary:
	var partes := superficies[dono.x]
	var pontos: PackedVector3Array = partes[Mesh.ARRAY_VERTEX]
	var normais: PackedVector3Array = partes[Mesh.ARRAY_NORMAL]
	var por_ponto: int = partes[Mesh.ARRAY_BONES].size() / pontos.size()
	var mistura := Geometry3D.get_triangle_barycentric_coords(onde, pontos[dono.y], pontos[dono.z], pontos[dono.w])
	var normal := Vector3.ZERO
	var somas: Dictionary[int, float] = {}
	for canto: int in 3:
		var v: int = dono[canto + 1]
		normal += normais[v] * mistura[canto]
		for j: int in por_ponto:
			var osso: int = partes[Mesh.ARRAY_BONES][v * por_ponto + j]
			somas[osso] = somas.get(osso, 0.0) + partes[Mesh.ARRAY_WEIGHTS][v * por_ponto + j] * mistura[canto]
	var ordem := somas.keys()
	ordem.sort_custom(func(a: int, b: int) -> bool: return somas[a] > somas[b])
	var ossos := PackedInt32Array([0, 0, 0, 0])
	var pesos := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var soma := 0.0
	for i: int in mini(4, ordem.size()):
		ossos[i] = ordem[i]
		pesos[i] = maxf(somas[ordem[i]], 0.0)
		soma += pesos[i]
	for i: int in 4:
		pesos[i] /= maxf(soma, 0.0001)
	return {"normal_do_pano": normal.normalized(), "ossos": ossos, "pesos": pesos}


static func _vizinho(achados: Array[Dictionary], i: int, lado: int) -> Dictionary:
	var melhor: Dictionary = {}
	var menor := INF
	for j: int in achados.size():
		var d := Vector2(i % lado, i / lado).distance_squared_to(Vector2(j % lado, j / lado))
		if d < menor and achados[j].has("pesos"):
			menor = d
			melhor = achados[j]
	return melhor
