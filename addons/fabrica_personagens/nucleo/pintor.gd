@tool
extends RefCounted
## Aplica as cores da receita num personagem montado.
##
## Nunca mexe no material original: ele é compartilhado com as peças guardadas pelo montador. A cópia
## entra como material de cima da superfície, e o contorno (next_pass) também é copiado.
##
## A cor do VRoid está dentro da textura e o _Color do MToon só multiplica, então castanho não vira
## loiro. No modo "cinza" a textura vira cinza clareada até o ponto mais claro ficar quase branco, e
## a cor entra por cima. No modo "multiplicar" a textura fica e só leva tinta.
##
## Base com pintura "direta" (PerfilDeBase.pintura): a cor pedida é a própria cor de luz do material, a de sombra e a do contorno
## saem dela por conta (as mesmas de ferramentas/blender/propria/medidas.py), e a roupa recebe uma cor por pedaço (`zonas`).

const PerfilDeBase := preload("perfil_de_base.gd")
const MarcasVivas := preload("../execucao/marcas_vivas.gd")

const DIRETA := "direta"
## Na malha: nome do material -> id da peça cuja textura entra no lugar da dele (o tipo de olho). Quem guarda é guardar_textura().
const META_TEXTURAS := &"texturas_trocadas"
## Quantos pedaços de cor uma peça pode ter: o tamanho das listas em camadas.gdshaderinc.
const ZONAS_MAXIMO := 6

## Valor que o ponto mais claro da textura em cinza passa a ter.
const BRANCO := 250
## Fração dos pixels opacos ignorada no topo, para um brilho solto não mandar no contraste.
const SOBRA := 0.005
const SOMBRA_PADRAO := Color(0.97, 0.81, 0.86)
## Arrastar o seletor de cor cria uma cópia por tom; passando disto, a guarda é esvaziada.
const COPIAS_GUARDADAS := 4096

var perfil: PerfilDeBase
## Nome do material -> os pedaços de cor da peça (`zonas` do catálogo). Quem lê a peça preenche.
var zonas: Dictionary[String, Array] = {}
## Id da peça -> a textura que ela traz.
var _texturas: Dictionary[String, Texture2D] = {}
## [material original, id da peça] -> cópia com a textura trocada, que daí em diante vale como original.
var _com_textura: Dictionary = {}
## Textura original -> a versão em cinza. São grandes, então são feitas uma vez só.
var _cinzas: Dictionary[Texture2D, Texture2D] = {}
## [material original, cor] -> cópia pintada. A cópia não pode morrer junto com a malha: o Godot
## reclama de material nulo quando as duas são apagadas de uma vez.
var _copias: Dictionary = {}


func _init(perfil_: PerfilDeBase) -> void:
	perfil = perfil_


## Lê a textura de uma peça sem malha, uma vez só. Devolve false se o arquivo não abre.
func guardar_textura(id: String, caminho: String, lado_maximo: int = 0) -> bool:
	if _texturas.has(id):
		return true
	var imagem := Image.new()
	if not FileAccess.file_exists(caminho) or imagem.load_png_from_buffer(FileAccess.get_file_as_bytes(caminho)) != OK:
		return false
	while lado_maximo > 0 and maxi(imagem.get_width(), imagem.get_height()) > lado_maximo:
		imagem.shrink_x2()
	imagem.generate_mipmaps()
	_texturas[id] = ImageTexture.create_from_image(imagem)
	return true


func _trocar_textura(original: ShaderMaterial, id: String) -> ShaderMaterial:
	if not _texturas.has(id):
		return original
	var chave := [original, id]
	if not _com_textura.has(chave):
		var copia := original.duplicate() as ShaderMaterial
		copia.set_shader_parameter(&"_MainTex", _texturas[id])
		copia.set_shader_parameter(&"_ShadeTexture", _texturas[id])
		_com_textura[chave] = copia
	return _com_textura[chave]


## Serve também num personagem já pintado: cor tirada da receita volta ao original.
func pintar(personagem: Node3D, cores: Dictionary[String, Color]) -> void:
	for no: Node in personagem.find_children("*", "MeshInstance3D", true, false):
		var malha := no as MeshInstance3D
		var trocadas: Dictionary = malha.get_meta(META_TEXTURAS, {})
		for i: int in malha.mesh.get_surface_count():
			var original := malha.mesh.surface_get_material(i) as ShaderMaterial
			if original == null:
				continue
			if trocadas.has(original.resource_name):
				original = _trocar_textura(original, trocadas[original.resource_name])
			var alvo := perfil.alvo_do_material(original.resource_name)
			if perfil.pintura == DIRETA:
				malha.set_surface_override_material(i, _direta_guardada(original, alvo, cores))
				continue
			var novo: ShaderMaterial = null
			if cores.has(alvo):
				novo = _copia_guardada(original, alvo, cores[alvo])
			malha.set_surface_override_material(i, novo)


func _copia_guardada(original: ShaderMaterial, alvo: String, cor: Color) -> ShaderMaterial:
	var chave := [original, cor]
	if not _copias.has(chave):
		if _copias.size() >= COPIAS_GUARDADAS:
			_copias.clear()
		_copias[chave] = _copia(original, alvo, cor)
	return _copias[chave]


func _copia(original: ShaderMaterial, alvo: String, cor: Color) -> ShaderMaterial:
	var copia := original.duplicate() as ShaderMaterial
	_tingir(copia, alvo, cor)
	var contorno := original.next_pass as ShaderMaterial
	if contorno != null:
		var copia_contorno := contorno.duplicate() as ShaderMaterial
		_tingir(copia_contorno, alvo, cor)
		copia.next_pass = copia_contorno
	return copia


## A cor de sombra da pele: mais quente e mais viva que a de luz, e nas peles escuras cai menos.
static func sombra_da_pele(cor: Color) -> Color:
	var h := cor.h if cor.h <= 0.5 else cor.h - 1.0
	var claro := clampf((cor.v - 0.35) / 0.6, 0.0, 1.0)
	return Color.from_hsv(fposmod(h - 0.018 * claro, 1.0), minf(1.0, cor.s * 1.30 + 0.09 * claro), cor.v * (0.68 + 0.16 * claro))


static func sombra_do_cabelo(cor: Color) -> Color:
	return Color(cor.r * 0.70, cor.g * 0.64, cor.b * 0.72)


func _direta_guardada(original: ShaderMaterial, alvo: String, cores: Dictionary[String, Color]) -> ShaderMaterial:
	var pedacos: Array = zonas.get(original.resource_name, [])
	var usadas: Array[Color] = []
	if pedacos.is_empty():
		if cores.has(alvo):
			usadas.append(cores[alvo])
			if alvo == "sobrancelha":
				usadas.append(cores.get("cabelo", Color.TRANSPARENT))
	else:
		for z: Dictionary in pedacos:
			usadas.append(cores.get(str(z["alvo"]), Color.TRANSPARENT))
	var chave := [original, usadas]
	if not _copias.has(chave):
		if _copias.size() >= COPIAS_GUARDADAS:
			_copias.clear()
		_copias[chave] = _direta(original, alvo, usadas, pedacos)
	return _copias[chave]


func _direta(original: ShaderMaterial, alvo: String, cores: Array[Color], pedacos: Array) -> ShaderMaterial:
	var m: ShaderMaterial = null
	if not pedacos.is_empty():
		m = MarcasVivas.com_camadas(original, perfil.dados_das_camadas().get("shader", {}))
	if m == null:
		m = original.duplicate() as ShaderMaterial
	if original.next_pass != null:
		m.next_pass = original.next_pass.duplicate()
	if perfil.sem_sombra_projetada.size() > 0 and Array(perfil.sem_sombra_projetada).any(
			func(parte: String) -> bool: return original.resource_name.contains(parte)):
		m.set_shader_parameter(&"_ReceiveShadowRate", 0.0)
	var contorno := m.next_pass as ShaderMaterial
	if pedacos.is_empty() and not cores.is_empty():
		var cor := cores[0]
		# A sobrancelha que só acompanha o cabelo é um pouco mais escura que ele.
		if alvo == "sobrancelha" and cores[1] == cor:
			cor = cor.darkened(0.2)
		m.set_shader_parameter(&"_Color", cor)
		m.set_shader_parameter(&"_ShadeColor", sombra_da_pele(cor) if alvo == "pele" else sombra_do_cabelo(cor) if alvo == "cabelo"
			else cor.darkened(0.1))
		if contorno != null:
			contorno.set_shader_parameter(&"_OutlineColor", Color(cor.r * 0.42, cor.g * 0.30, cor.b * 0.30))
		return m
	# O importador entrega a cor do arquivo na escala linear, e o MToon espera a da tela.
	for par: Array in [[m, &"_Color"], [m, &"_ShadeColor"], [contorno, &"_OutlineColor"]]:
		var valor: Variant = par[0].get_shader_parameter(par[1]) if par[0] != null else null
		if valor is Color:
			par[0].set_shader_parameter(par[1], valor.linear_to_srgb())
	var onde := PackedVector4Array()
	var de := PackedColorArray()
	var para := PackedColorArray()
	for i: int in mini(pedacos.size(), ZONAS_MAXIMO):
		if cores[i] != Color.TRANSPARENT:
			var uv: Array = pedacos[i]["uv"]
			onde.append(Vector4(uv[0], uv[1], uv[2], uv[3]))
			de.append(Color.html(str(pedacos[i]["de"])))
			para.append(cores[i])
	if not onde.is_empty():
		m.set_shader_parameter(&"pano_quantas", onde.size())
		onde.resize(ZONAS_MAXIMO)
		de.resize(ZONAS_MAXIMO)
		para.resize(ZONAS_MAXIMO)
		m.set_shader_parameter(&"pano_onde", onde)
		m.set_shader_parameter(&"pano_de", de)
		m.set_shader_parameter(&"pano_para", para)
	return m


func _tingir(material: ShaderMaterial, alvo: String, cor: Color) -> void:
	var tinta := cor
	if str(perfil.modo_de_cor.get(alvo, "multiplicar")) == "cinza":
		var textura := material.get_shader_parameter(&"_MainTex") as Texture2D
		if textura != null:
			var sombra := material.get_shader_parameter(&"_ShadeTexture") as Texture2D
			material.set_shader_parameter(&"_MainTex", _cinza(textura))
			if sombra != null:
				material.set_shader_parameter(&"_ShadeTexture", _cinza(sombra))
		_tingir_brilho(material, cor)
	else:
		var base: Color = perfil.cor_da_textura.get(alvo, Color.WHITE)
		tinta = Color(cor.r / maxf(base.r, 0.01), cor.g / maxf(base.g, 0.01), cor.b / maxf(base.b, 0.01))
	_multiplicar(material, &"_Color", Color.WHITE, tinta)
	_multiplicar(material, &"_ShadeColor", SOMBRA_PADRAO, tinta)


func _multiplicar(material: ShaderMaterial, parametro: StringName, padrao: Color, tinta: Color) -> void:
	var valor: Variant = material.get_shader_parameter(parametro)
	var antes: Color = valor if valor is Color else padrao
	material.set_shader_parameter(parametro, Color(antes.r * tinta.r, antes.g * tinta.g, antes.b * tinta.b, antes.a))


## O reflexo do cabelo é uma luz própria na cor do cabelo original; sem isto ficaria alaranjado.
func _tingir_brilho(material: ShaderMaterial, cor: Color) -> void:
	var valor: Variant = material.get_shader_parameter(&"_EmissionColor")
	if not valor is Color:
		return
	var forca: float = maxf(valor.r, maxf(valor.g, valor.b))
	if forca <= 0.0:
		return
	var brilho := cor.lerp(Color.WHITE, 0.1) * (forca * 0.7)
	brilho.a = valor.a
	material.set_shader_parameter(&"_EmissionColor", brilho)


func _cinza(textura: Texture2D) -> Texture2D:
	if _cinzas.has(textura):
		return _cinzas[textura]
	var imagem := textura.get_image().duplicate() as Image
	if imagem.is_compressed():
		imagem.decompress()
	imagem.clear_mipmaps()
	imagem.convert(Image.FORMAT_LA8)
	var dados := imagem.get_data()

	var contagem := PackedInt32Array()
	contagem.resize(256)
	var opacos := 0
	for i: int in range(0, dados.size(), 2):
		if dados[i + 1] >= 128:
			contagem[dados[i]] += 1
			opacos += 1
	var claro := 255
	var acima := 0
	while claro > 1:
		acima += contagem[claro]
		if acima > opacos * SOBRA:
			break
		claro -= 1

	var tabela := PackedByteArray()
	tabela.resize(256)
	for v: int in 256:
		tabela[v] = mini(roundi(v * float(BRANCO) / claro), 255)
	for i: int in range(0, dados.size(), 2):
		dados[i] = tabela[dados[i]]

	var cinza := Image.create_from_data(imagem.get_width(), imagem.get_height(), false, Image.FORMAT_LA8, dados)
	# Volta para RGBA8: o shader lê a textura como sRGB, e isso não vale para cinza de um canal.
	cinza.convert(Image.FORMAT_RGBA8)
	if textura.get_image().has_mipmaps():
		cinza.generate_mipmaps()
	var pronta := ImageTexture.create_from_image(cinza)
	_cinzas[textura] = pronta
	return pronta
