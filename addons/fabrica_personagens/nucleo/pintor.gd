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

const PerfilDeBase := preload("perfil_de_base.gd")

## Valor que o ponto mais claro da textura em cinza passa a ter.
const BRANCO := 250
## Fração dos pixels opacos ignorada no topo, para um brilho solto não mandar no contraste.
const SOBRA := 0.005
const SOMBRA_PADRAO := Color(0.97, 0.81, 0.86)
## Arrastar o seletor de cor cria uma cópia por tom; passando disto, a guarda é esvaziada.
const COPIAS_GUARDADAS := 4096

var perfil: PerfilDeBase
## Textura original -> a versão em cinza. São grandes, então são feitas uma vez só.
var _cinzas: Dictionary[Texture2D, Texture2D] = {}
## [material original, cor] -> cópia pintada. A cópia não pode morrer junto com a malha: o Godot
## reclama de material nulo quando as duas são apagadas de uma vez.
var _copias: Dictionary = {}


func _init(perfil_: PerfilDeBase) -> void:
	perfil = perfil_


## Serve também num personagem já pintado: cor tirada da receita volta ao original.
func pintar(personagem: Node3D, cores: Dictionary[String, Color]) -> void:
	for no: Node in personagem.find_children("*", "MeshInstance3D", true, false):
		var malha := no as MeshInstance3D
		for i: int in malha.mesh.get_surface_count():
			var original := malha.mesh.surface_get_material(i) as ShaderMaterial
			if original == null:
				continue
			var alvo := perfil.alvo_do_material(original.resource_name)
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
