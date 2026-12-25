@tool
extends RefCounted
## Os itens que aparecem na prévia: espada, escudo, mochila... Quem diz o item é um campo de texto de um módulo
## do NPC; quais campos, e em que ponto do corpo cada um vai, está na base (PerfilDeBase.campos_com_item e
## pontos_de_encaixe). Cada item é dado (itens/*.itens.json, os do plugin e os do projeto), feito de formas
## simples. Capuz, chapéu e elmo são peças do catálogo. Texto que não fala de item conhecido continua só dado.
##
## O item é desenhado de pé, em metros: a origem é onde a mão segura (ou onde encosta no corpo), +Y é a ponta
## e +Z a frente (o fio da lâmina, a face do escudo). Formato em docs/RECEITA_NPC.md.

const Configuracao := preload("configuracao.gd")
const PerfilDeBase := preload("perfil_de_base.gd")
const ReceitaNpc := preload("receita_npc.gd")
const DefinicaoModulo := preload("definicao_modulo.gd")
const ValoresModulos := preload("valores_modulos.gd")
const Dados := preload("dados.gd")

const EXTENSAO := ".itens.json"
const LADO_DIREITO := "_direita"
const Procedencia := preload("procedencia.gd")
const SHADER := preload("res://addons/Godot-MToon-Shader/mtoon.gdshader")
const SHADER_CONTORNO := preload("res://addons/Godot-MToon-Shader/mtoon_outline.gdshader")

## id -> o item, como está no arquivo.
var itens: Dictionary[String, Dictionary] = {}
## Arquivos que não deu para ler.
var erros: PackedStringArray = []
## Nome procurado ("espada_longa") -> id do item.
var _nomes: Dictionary[String, String] = {}
var _malhas: Dictionary[String, ArrayMesh] = {}
var _materiais: Dictionary[Color, ShaderMaterial] = {}


## Com o mesmo id, vale o item da pasta do projeto.
func _init(pastas: Array[String] = [Configuracao.PASTA_ITENS_DO_PLUGIN, Configuracao.pasta_itens()]) -> void:
	for pasta: String in pastas:
		if not DirAccess.dir_exists_absolute(pasta):
			continue
		for arquivo: String in DirAccess.get_files_at(pasta):
			if arquivo.ends_with(EXTENSAO):
				_ler_arquivo(pasta.path_join(arquivo))


func _ler_arquivo(caminho: String) -> void:
	var lido := Dados.de_texto(FileAccess.get_file_as_string(caminho))
	var lista: Variant = lido["dados"].get("itens") if lido["dados"] != null else null
	if not lista is Array:
		erros.append("%s: esperava {\"itens\": [...]} %s" % [caminho.get_file(), lido["erro"]])
		return
	for item: Variant in lista:
		if not item is Dictionary or str(item.get("id", "")).is_empty():
			erros.append("%s: item sem id" % caminho.get_file())
			continue
		var id := str(item["id"])
		itens[id] = item
		for nome: String in [id, str(item.get("nome", id))] + Array(item.get("nomes", [])):
			_nomes[DefinicaoModulo.simplificar(nome)] = id


## O item de que o texto fala, ou {}: "Espada", "espada" e "Espada velha do avô" são a espada. Entre dois
## nomes, vale o mais comprido.
func achar(texto: String) -> Dictionary:
	var procurado := "_%s_" % DefinicaoModulo.simplificar(texto)
	var melhor := ""
	for nome: String in _nomes:
		if nome.length() > melhor.length() and procurado.contains("_%s_" % nome):
			melhor = nome
	return itens[_nomes[melhor]] if not melhor.is_empty() else {}


## Que itens a receita mostra: "modulo/campo" -> id. Se muda, monta-se de novo; escrever outra coisa no campo, não.
func mostrados(receita: ReceitaNpc, base: PerfilDeBase) -> Dictionary[String, String]:
	var ids: Dictionary[String, String] = {}
	var usados := _usados(receita, base)
	for campo: String in usados:
		ids[campo] = str(usados[campo]["id"])
	return ids


## As peças a vestir: as da receita, mais capuz, elmo ou chapéu dos módulos quando o encaixe está livre.
func pecas_de(receita: ReceitaNpc, base: PerfilDeBase) -> Dictionary[String, String]:
	var pecas := receita.pecas.duplicate()
	for item: Dictionary in _usados(receita, base).values():
		var peca: Variant = item.get("peca", {}).get(base.id)
		var encaixe := str(item.get("encaixe", ""))
		if peca is String and base.encaixes.has(encaixe) and not pecas.has(encaixe):
			pecas[encaixe] = peca
	return pecas


## Prende os itens no personagem e fecha a mão que segura alguma coisa.
## `mover` diz quanto anda um lugar do corpo por causa das formas (corpo mais largo leva a bainha junto).
func encaixar(receita: ReceitaNpc, base: PerfilDeBase, esqueleto: Skeleton3D, personagem: Node3D,
		mover: Callable = Callable()) -> void:
	var usados := _usados(receita, base)
	for campo: String in usados:
		var item: Dictionary = usados[campo]
		if not item.has("partes"):
			continue
		var pedido: String = base.campos_com_item[campo]
		var ponto := str(item.get("ponto_no_lugar_de", {}).get(pedido, pedido))
		if not base.pontos_de_encaixe.has(ponto) or esqueleto.find_bone(base.pontos_de_encaixe[ponto]["osso"]) < 0:
			continue
		var preso := BoneAttachment3D.new()
		preso.name = "Encaixe_%s" % campo.get_slice("/", 1)
		esqueleto.add_child(preso)
		preso.owner = personagem
		preso.bone_name = base.pontos_de_encaixe[ponto]["osso"]
		var malha := MeshInstance3D.new()
		malha.name = "Item_%s" % item["id"]
		malha.mesh = malha_de(item)
		malha.set_meta(Procedencia.META, Procedencia.etiqueta("item %s" % item["id"], "propria_desenho"))
		var lugar := no_osso(base, esqueleto, ponto)
		if mover.is_valid():
			var repouso := esqueleto.get_bone_global_rest(esqueleto.find_bone(preso.bone_name))
			lugar.origin += repouso.basis.inverse() * (mover.call(repouso * lugar.origin) as Vector3)
		malha.transform = lugar * _ajuste(item, ponto)
		preso.add_child(malha)
		malha.owner = personagem
		if item.get("segurar", true):
			fechar_mao(base, esqueleto, pedido)


## Onde fica o ponto, visto do osso dele: é o transform de quem for filho de um BoneAttachment3D nesse osso.
## O jogo usa isto (ou os números da base) para prender os modelos dele.
static func no_osso(base: PerfilDeBase, esqueleto: Skeleton3D, ponto: String) -> Transform3D:
	var dados: Dictionary = base.pontos_de_encaixe[ponto]
	var repouso := esqueleto.get_bone_global_rest(esqueleto.find_bone(dados["osso"]))
	var acima: Vector3 = dados["acima"].normalized()
	var frente: Vector3 = dados["frente"].normalized()
	return repouso.affine_inverse() * Transform3D(Basis(acima.cross(frente), acima, frente), repouso.origin + dados["posicao"])


static func fechar_mao(base: PerfilDeBase, esqueleto: Skeleton3D, ponto: String) -> void:
	var dedos: Dictionary = base.dedos_ao_segurar.get(ponto, {})
	for osso: String in dedos:
		var i := esqueleto.find_bone(osso)
		if i < 0:
			continue
		var giro := Quaternion.from_euler(dedos[osso] * PI / 180.0)
		var pai := esqueleto.get_bone_global_rest(esqueleto.get_bone_parent(i)).basis.get_rotation_quaternion()
		esqueleto.set_bone_pose_rotation(i,
			pai.inverse() * giro * pai * esqueleto.get_bone_rest(i).basis.get_rotation_quaternion())


## campo -> item, só dos campos que têm lugar nesta base. Criança só leva item marcado como infantil.
func _usados(receita: ReceitaNpc, base: PerfilDeBase) -> Dictionary[String, Dictionary]:
	var usados: Dictionary[String, Dictionary] = {}
	for campo: String in base.campos_com_item:
		var texto: Variant = ValoresModulos.valor(receita.modulos, campo.get_slice("/", 0), campo.get_slice("/", 1))
		var item := achar(texto) if texto is String and not texto.is_empty() else {}
		if not item.is_empty() and (not receita.e_crianca() or item.get("infantil", false) == true):
			usados[campo] = item
	return usados


## Como o item fica neste ponto (a espada na cintura aponta para baixo). O lado direito, quando o arquivo não
## diz nada dele, é o esquerdo no espelho.
static func _ajuste(item: Dictionary, ponto: String) -> Transform3D:
	var ajustes: Dictionary = item.get("ajustes", {})
	if ajustes.has(ponto):
		return _transformacao(ajustes[ponto])
	var esquerdo := ponto.trim_suffix(LADO_DIREITO)
	if esquerdo == ponto or not ajustes.has(esquerdo):
		return Transform3D.IDENTITY
	var t := _transformacao(ajustes[esquerdo])
	var espelho := Basis.from_scale(Vector3(-1, 1, 1))
	return Transform3D(espelho * t.basis * espelho, espelho * t.origin)


static func _transformacao(d: Dictionary) -> Transform3D:
	return Transform3D(Basis.from_euler(_vetor(d.get("giro", [0, 0, 0])) * PI / 180.0), _vetor(d.get("posicao", [0, 0, 0])))


static func _vetor(lista: Variant) -> Vector3:
	return Vector3(lista[0], lista[1], lista[2]) if lista is Array and lista.size() == 3 else Vector3.ZERO


## Uma superfície por cor.
func malha_de(item: Dictionary) -> ArrayMesh:
	var id := str(item["id"])
	if _malhas.has(id):
		return _malhas[id]
	var por_cor: Dictionary[Color, SurfaceTool] = {}
	for parte: Dictionary in item["partes"]:
		var cor := Color(str(parte.get("cor", "808080")))
		if not por_cor.has(cor):
			por_cor[cor] = SurfaceTool.new()
			por_cor[cor].begin(Mesh.PRIMITIVE_TRIANGLES)
		var forma := _forma(parte)
		var vezes := maxi(int(parte.get("repete", 1)), 1)
		for i: int in vezes:
			var volta := Transform3D(Basis(Vector3.UP, TAU * i / vezes), Vector3.ZERO)
			por_cor[cor].append_from(forma, 0, volta * _transformacao(parte))
	var malha := ArrayMesh.new()
	for cor: Color in por_cor:
		por_cor[cor].commit(malha)
		malha.surface_set_material(malha.get_surface_count() - 1, _material(cor))
	_malhas[id] = malha
	return malha


static func _forma(parte: Dictionary) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match str(parte.get("forma", "caixa")):
		"torno":
			_torno(st, parte)
		"tubo":
			_tubo(st, parte)
		"casca":
			_casca(st, parte)
		"chapa":
			_chapa(st, parte)
		_:
			var caixa := BoxMesh.new()
			caixa.size = _vetor(parte.get("tamanho", [0.1, 0.1, 0.1]))
			st.append_from(caixa, 0, Transform3D.IDENTITY)
			return st.commit()
	st.generate_normals()
	st.index()  # A caixa já vem com índice, e juntar os dois tipos perde os que não têm.
	return st.commit()


## "secoes": [[altura, largura em z, espessura em x], ...], de baixo para cima; "lados": 4 dá um losango (lâmina),
## 16 um redondo. "anel" liga a última seção à primeira, sem tampas (coroa, aro).
static func _torno(st: SurfaceTool, parte: Dictionary) -> void:
	var lados := int(parte.get("lados", 16))
	var aneis: Array[PackedVector3Array] = []
	for secao: Array in parte["secoes"]:
		var anel := PackedVector3Array()
		var x: float = secao[2] if secao.size() > 2 else secao[1]
		for i: int in lados:
			anel.append(Vector3(sin(TAU * i / lados) * x * 0.5, secao[0], cos(TAU * i / lados) * float(secao[1]) * 0.5))
		aneis.append(anel)
	_costurar(st, aneis, parte.get("anel", false) == true, lados <= 8)


## "pontos": [[x, y, z], ...]; "raio" e, se afina, "raio_da_ponta".
static func _tubo(st: SurfaceTool, parte: Dictionary) -> void:
	var pontos: Array = Array(parte["pontos"]).map(_vetor)
	var aneis: Array[PackedVector3Array] = []
	var lado := Vector3.ZERO
	for i: int in pontos.size():
		var rumo: Vector3 = (pontos[mini(i + 1, pontos.size() - 1)] - pontos[maxi(i - 1, 0)]).normalized()
		lado = (lado - rumo * lado.dot(rumo)).normalized() if lado != Vector3.ZERO else rumo.cross(
			Vector3.RIGHT if absf(rumo.x) < 0.8 else Vector3.UP).normalized()
		var raio := lerpf(parte["raio"], parte.get("raio_da_ponta", parte["raio"]), i / maxf(pontos.size() - 1, 1))
		var anel := PackedVector3Array()
		for j: int in 8:
			anel.append(pontos[i] + lado.rotated(rumo, TAU * j / 8.0) * raio)
		aneis.append(anel)
	_costurar(st, aneis, false, false)


## Chapa abaulada (escudo): "linhas": [[altura, largura], ...] de baixo para cima, "curva" (quanto o meio salta
## para a frente) e "espessura".
static func _casca(st: SurfaceTool, parte: Dictionary) -> void:
	const COLUNAS := 8
	var curva: float = parte.get("curva", 0.0)
	var grossura := Vector3(0, 0, float(parte.get("espessura", 0.01)))
	var frente: Array[PackedVector3Array] = []
	for linha: Array in parte["linhas"]:
		var fila := PackedVector3Array()
		for j: int in COLUNAS + 1:
			var x := (j / float(COLUNAS) - 0.5) * float(linha[1])
			fila.append(Vector3(x, linha[0], -curva * pow(x / 0.25, 2)))
		frente.append(fila)
	st.set_smooth_group(0)
	for i: int in frente.size() - 1:
		for j: int in COLUNAS:
			_quadro(st, frente[i][j], frente[i][j + 1], frente[i + 1][j + 1], frente[i + 1][j])
	st.set_smooth_group(1)
	for i: int in frente.size() - 1:
		for j: int in COLUNAS:
			_quadro(st, frente[i][j + 1] - grossura, frente[i][j] - grossura, frente[i + 1][j] - grossura, frente[i + 1][j + 1] - grossura)
	st.set_smooth_group(2)
	var borda := PackedVector3Array(frente[0])
	for i: int in range(1, frente.size()):
		borda.append(frente[i][COLUNAS])
	for j: int in range(COLUNAS - 1, -1, -1):
		borda.append(frente[-1][j])
	for i: int in range(frente.size() - 2, 0, -1):
		borda.append(frente[i][0])
	for i: int in borda.size():
		var b := borda[(i + 1) % borda.size()]
		_quadro(st, borda[i] - grossura, b - grossura, b, borda[i])


## Contorno recortado: "contorno": [[z, y], ...] e "espessura" (em x).
static func _chapa(st: SurfaceTool, parte: Dictionary) -> void:
	var meia := Vector3(float(parte.get("espessura", 0.01)) * 0.5, 0, 0)
	var contorno := PackedVector2Array()
	for ponto: Array in parte["contorno"]:
		contorno.append(Vector2(ponto[0], ponto[1]))
	if Geometry2D.is_polygon_clockwise(contorno):
		contorno.reverse()
	var pontos := Array(contorno).map(func(p: Vector2) -> Vector3: return Vector3(0, p.y, p.x))
	st.set_smooth_group(-1)
	var cantos := Geometry2D.triangulate_polygon(contorno)
	for i: int in range(0, cantos.size(), 3):
		var t := [pontos[cantos[i]], pontos[cantos[i + 1]], pontos[cantos[i + 2]]]
		if (t[1] - t[0]).cross(t[2] - t[0]).x < 0.0:
			t.reverse()
		_triangulo(st, t[0] + meia, t[1] + meia, t[2] + meia)
		_triangulo(st, t[2] - meia, t[1] - meia, t[0] - meia)
	for i: int in pontos.size():
		var a: Vector3 = pontos[i]
		var b: Vector3 = pontos[(i + 1) % pontos.size()]
		_quadro(st, a + meia, b + meia, b - meia, a - meia)


static func _costurar(st: SurfaceTool, aneis: Array[PackedVector3Array], fechado: bool, facetado: bool) -> void:
	st.set_smooth_group(-1 if facetado else 0)
	var n := aneis[0].size()
	for i: int in aneis.size() if fechado else aneis.size() - 1:
		var a := aneis[i]
		var b := aneis[(i + 1) % aneis.size()]
		for j: int in n:
			_quadro(st, a[j], a[(j + 1) % n], b[(j + 1) % n], b[j])
	if fechado:
		return
	st.set_smooth_group(1)
	for j: int in range(1, n - 1):
		_triangulo(st, aneis[0][0], aneis[0][j + 1], aneis[0][j])
		_triangulo(st, aneis[-1][0], aneis[-1][j], aneis[-1][j + 1])


## Cantos no sentido contrário ao do relógio, vistos de fora.
static func _quadro(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_triangulo(st, a, b, c)
	_triangulo(st, a, c, d)


static func _triangulo(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	if (b - a).cross(c - a).length_squared() < 1e-14:
		return
	for ponto: Vector3 in [a, c, b]:
		st.add_vertex(ponto)


## O mesmo jeito das roupas do VRoid: duas sombras chapadas e contorno fino.
func _material(cor: Color) -> ShaderMaterial:
	if not _materiais.has(cor):
		var partes: Array[ShaderMaterial] = []
		for shader: Shader in [SHADER, SHADER_CONTORNO]:
			var m := ShaderMaterial.new()
			m.shader = shader
			m.resource_name = "Item_%s_FIXO" % cor.to_html(false)
			m.set_shader_parameter(&"_Color", cor)
			m.set_shader_parameter(&"_ShadeColor", Color(cor.r * 0.62, cor.g * 0.62, cor.b * 0.74))
			m.set_shader_parameter(&"_ShadeShift", -0.05)
			m.set_shader_parameter(&"_ShadeToony", 0.95)
			m.set_shader_parameter(&"_OutlineWidthMode", 1.0)
			m.set_shader_parameter(&"_OutlineWidth", 0.08)
			m.set_shader_parameter(&"_OutlineColorMode", 1.0)
			m.set_shader_parameter(&"_OutlineColor", Color(0.06, 0.02, 0.03))
			partes.append(m)
		partes[0].next_pass = partes[1]
		_materiais[cor] = partes[0]
	return _materiais[cor]
