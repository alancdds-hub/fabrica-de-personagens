@tool
extends RefCounted
## Prepara o personagem montado para as camadas da receita e as marcas de estado. Quem desenha, no plugin e no jogo, é
## execucao/marcas_vivas.gd; aqui fica o que só dá para saber montando: onde cada ponto do corpo estava em repouso, as medidas
## desta base neste NPC, onde acaba a barra e o punho da roupa e as cores dele.
##
## O personagem sai com dois metadados, que ficam no modelo pronto: `camadas_mapa` (só números e textos) e `camadas` (a lista
## da receita). Nada aqui conhece uma base: tudo vem de PerfilDeBase.dados_das_camadas().

const PerfilDeBase := preload("perfil_de_base.gd")
const ReceitaNpc := preload("receita_npc.gd")
const Desenhos := preload("desenhos.gd")
const MarcasVivas := preload("../execucao/marcas_vivas.gd")

const META_ENCAIXE := MarcasVivas.META_ENCAIXE
const META_MAPA := MarcasVivas.META_MAPA
const META_CAMADAS := MarcasVivas.META_CAMADAS
## Mais que isto numa receita (arquivo escrito à mão) é ignorado.
const CAMADAS_MAXIMO := 12
const COMO_CUSTOM0 := Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
## Em quantos pedaços se mede a volta da barra e do punho.
const PEDACOS := 32
## Manga que passa menos que isto do ombro não tem punho.
const MANGA_MINIMA := 0.05
const GUARDADAS := 128

## [malha, peça de braço, y do limite...] -> medidas da barra e do punho.
static var _medidas: Dictionary = {}
## [malha, superfície] -> cor média (linear) do pano que aparece.
static var _medias: Dictionary = {}


## Uma cópia da malha com a posição de repouso em CUSTOM0, nas superfícies que recebem camada. Feita uma vez, ao ler a peça:
## máscara, formas e o resto copiam o CUSTOM0 junto com os outros dados do ponto.
##
## No rosto, cada feição tem boca, nariz e olhos num lugar: em vez do repouso dela, vai o ponto que faz o mesmo papel no rosto
## padrão (dados "rosto" da base), e um desenho só serve a todas. `de_quem` é o id da peça de rosto; sem medidas dele, o rosto
## fica sem camada.
static func com_repouso(malha: Mesh, perfil: PerfilDeBase, de_quem: String = "") -> Mesh:
	var origem := malha as ArrayMesh
	var materiais: Dictionary = perfil.dados_das_camadas().get("materiais", {})
	if origem == null or materiais.is_empty():
		return malha
	var do_rosto: Dictionary = perfil.dados_das_camadas().get("rosto", {})
	var feicao: Dictionary = do_rosto.get("feicoes", {}).get(de_quem, {})
	var servem: Array[bool] = []
	var de_rosto: Array[bool] = []
	for s: int in origem.get_surface_count():
		var material := origem.surface_get_material(s)
		var parte := MarcasVivas.parte_do_material(material.resource_name, materiais) if material != null else ""
		de_rosto.append(parte == "rosto")
		servem.append(not parte.is_empty() and (parte != "rosto" or not feicao.is_empty()))
	if not servem.has(true):
		return malha
	var nova := ArrayMesh.new()
	nova.resource_name = origem.resource_name
	nova.blend_shape_mode = origem.blend_shape_mode
	for i: int in origem.get_blend_shape_count():
		nova.add_blend_shape(origem.get_blend_shape_name(i))
	for s: int in origem.get_surface_count():
		var partes := origem.surface_get_arrays(s)
		var formato := origem.surface_get_format(s)
		if servem[s]:
			var repouso: PackedVector3Array = partes[Mesh.ARRAY_VERTEX]
			if de_rosto[s]:
				repouso = no_rosto_padrao(repouso, feicao, do_rosto)
			partes[Mesh.ARRAY_CUSTOM0] = repouso.to_byte_array().to_float32_array()
			formato |= Mesh.ARRAY_FORMAT_CUSTOM0 | COMO_CUSTOM0
		var alvos: Array[Array] = []
		if origem.get_blend_shape_count() > 0:
			alvos.assign(origem.surface_get_blend_shape_arrays(s))
		nova.add_surface_from_arrays(origem.surface_get_primitive_type(s), partes, alvos, {}, formato)
		nova.surface_set_material(s, origem.surface_get_material(s))
		nova.surface_set_name(s, origem.surface_get_name(s))
	return nova


## Leva cada ponto de um rosto ao lugar dele no rosto padrão: um cilindro em pé, com o queixo em y = 0. As linhas da feição e
## as do padrão são os mesmos pontos do rosto (queixo, boca, nariz, pálpebras...), de baixo para cima: [altura, quanto para o
## lado]. Entre duas linhas a conta é por meio-termo, e o que passa do lado da cabeça não anda.
static func no_rosto_padrao(pontos: PackedVector3Array, feicao: Dictionary, do_rosto: Dictionary) -> PackedVector3Array:
	var linhas: Array = feicao["linhas"]
	var padrao: Array = do_rosto["padrao"]
	var raio: float = do_rosto["raio"]
	var eixo: float = feicao["eixo"]
	var fim := raio * PI * 0.5
	var ultima := linhas.size() - 1
	var saida := PackedVector3Array()
	saida.resize(pontos.size())
	for n: int in pontos.size():
		var p := pontos[n]
		var i := 0
		while i < ultima - 1 and p.y > float(linhas[i + 1][0]):
			i += 1
		var quanto := (p.y - float(linhas[i][0])) / (float(linhas[i + 1][0]) - float(linhas[i][0]))
		var alto := lerpf(padrao[i][0], padrao[i + 1][0], quanto)
		if quanto < 0.0:
			alto = float(padrao[0][0]) + (p.y - float(linhas[0][0])) * 100.0
		elif quanto > 1.0:
			alto = float(padrao[ultima][0]) + (p.y - float(linhas[ultima][0])) * 100.0
		quanto = clampf(quanto, 0.0, 1.0)
		var dela := lerpf(linhas[i][1], linhas[i + 1][1], quanto)
		var do_padrao := lerpf(padrao[i][1], padrao[i + 1][1], quanto)
		var angulo := atan2(p.x, p.z - eixo)
		var lado := absf(angulo) * raio
		if lado <= dela:
			lado *= do_padrao / dela
		elif lado < fim:
			lado = remap(lado, dela, fim, do_padrao, fim)
		angulo = signf(angulo) * lado / raio
		saida[n] = Vector3(sin(angulo) * raio, alto, cos(angulo) * raio) * 0.01
	return saida


## Grava o mapa e as camadas no personagem e pinta. Serve também num personagem que já estava pintado; as marcas que ele
## mostrava continuam. Devolve os avisos.
static func por(personagem: Node3D, receita: ReceitaNpc, perfil: PerfilDeBase, cores: Dictionary[String, Color]) -> PackedStringArray:
	var antes := personagem.get_node_or_null(NodePath(MarcasVivas.NOME_DO_NO))
	var marcas: Dictionary = antes.estado() if antes != null else {}
	if antes != null:
		antes.marcas_saem()
		personagem.remove_child(antes)
		antes.free()
	var lista := _que_valem(receita)
	if perfil.dados_das_camadas().is_empty():
		return PackedStringArray([] if lista.is_empty() else ["camadas: esta base ainda não aceita camadas"])
	personagem.set_meta(META_MAPA, _mapa_simples(personagem, receita, perfil, cores))
	personagem.set_meta(META_CAMADAS, lista)
	if lista.is_empty() and marcas.is_empty():
		return PackedStringArray()
	return marcar(personagem, marcas, perfil)


## Só as camadas da receita mudaram: o que já está pintado e as marcas ficam. Devolve os avisos.
static func trocar(personagem: Node3D, receita: ReceitaNpc, perfil: PerfilDeBase) -> PackedStringArray:
	if personagem == null or not personagem.has_meta(META_MAPA):
		return PackedStringArray()
	var lista := _que_valem(receita)
	personagem.set_meta(META_CAMADAS, lista)
	var no := personagem.get_node_or_null(NodePath(MarcasVivas.NOME_DO_NO))
	if no == null:
		return marcar(personagem, {}, perfil)
	no.por_camadas(lista)
	return no.avisos


static func _que_valem(receita: ReceitaNpc) -> Array:
	return receita.decalques.filter(func(c: Variant) -> bool: return c is Dictionary and c.has("desenho")).slice(0, CAMADAS_MAXIMO)


## Mostra as marcas de estado (o conjunto inteiro; {} tira todas) no personagem montado. Nada vai para a receita. Devolve os
## avisos.
static func marcar(personagem: Node3D, marcas: Dictionary, perfil: PerfilDeBase) -> PackedStringArray:
	var no := personagem.get_node_or_null(NodePath(MarcasVivas.NOME_DO_NO))
	if no == null:
		if not personagem.has_meta(META_MAPA) or (marcas.is_empty() and personagem.get_meta(META_CAMADAS, []).is_empty()):
			return PackedStringArray()
		preparar_para_o_jogo(personagem, perfil)
		no = MarcasVivas.para(personagem, (Desenhos.do_projeto() as Desenhos).dados, 1.0, false)
	if not (marcas.is_empty() and no.estado().is_empty()):
		no.por_estado(marcas)
	return no.avisos


## Completa o mapa com o que demora mais a medir (barra, punho e brilho da roupa), que só quem tem camada ou marca precisa. O
## NPC que vai para o jogo passa por aqui, para o jogo poder pôr qualquer marca nele.
static func preparar_para_o_jogo(personagem: Node3D, perfil: PerfilDeBase) -> void:
	var mapa: Dictionary = personagem.get_meta(META_MAPA)
	if mapa.has("brilho"):
		return
	var dados := perfil.dados_das_camadas()
	var roupas: Array[MeshInstance3D] = []
	var brilho := {}
	var soma := Vector3.ZERO
	var quantas := 0
	for no: Node in personagem.find_children("*", "MeshInstance3D", true, false):
		var malha := no as MeshInstance3D
		if not malha.has_meta(META_ENCAIXE):
			continue
		roupas.append(malha)
		for s: int in malha.mesh.get_surface_count():
			if MarcasVivas.parte_da_superficie(malha.mesh, s, dados["materiais"]) != "roupa":
				continue
			var media := _cor_media(malha, s, dados.get("material", {}))
			brilho[malha.mesh.surface_get_material(s).resource_name] = snappedf(maxf(Color(media.x, media.y, media.z).get_luminance(), 0.01), 0.001)
			soma += media
			quantas += 1
	mapa["brilho"] = brilho
	if quantas > 0:
		soma /= quantas
		mapa["cores"]["roupa"] = "#" + Color(soma.x, soma.y, soma.z).linear_to_srgb().to_html(false)
	mapa["barra"] = []
	for encaixe: String in dados.get("barra_de", []):
		for malha: MeshInstance3D in roupas:
			if (mapa["barra"] as Array).is_empty() and malha.get_meta(META_ENCAIXE) == encaixe:
				var medida := _medir(malha.mesh, mapa)
				mapa["barra"] = medida["barra"]
				mapa["raio_da_barra"] = medida["raio_da_barra"]
	mapa["punho_e"] = []
	mapa["punho_d"] = []
	for encaixe: String in dados.get("punho_de", []):
		for malha: MeshInstance3D in roupas:
			if (mapa["punho_e"] as Array).is_empty() and malha.get_meta(META_ENCAIXE) == encaixe:
				var medida := _medir(malha.mesh, mapa)
				for campo: String in ["punho_e", "punho_d", "raio_do_punho"]:
					mapa[campo] = medida[campo]


## O que sai direto do esqueleto e da receita.
static func _mapa_simples(personagem: Node3D, receita: ReceitaNpc, perfil: PerfilDeBase, cores: Dictionary[String, Color]) -> Dictionary:
	var dados := perfil.dados_das_camadas()
	var medidas: Dictionary = dados["medidas"]
	var esqueleto := personagem.find_child(perfil.nome_esqueleto, true, false) as Skeleton3D
	var onde := {}
	for parte: String in dados["ossos"]:
		var i := esqueleto.find_bone(str(dados["ossos"][parte]))
		onde[parte] = esqueleto.get_bone_global_rest(i).origin if i >= 0 else Vector3.ZERO
	var escala: float = onde["pescoco"].y / float(medidas["pescoco_do_padrao"])
	var ombro: Vector3 = onde["ombro"]
	var punho := absf(onde["mao"].x) - absf(ombro.x)
	var cores_em_texto := {}
	for alvo: String in ["pele", "cabelo"]:
		var cor: Color = cores.get(alvo, perfil.cor_da_textura.get(alvo, Color.WHITE))
		cores_em_texto[alvo] = "#" + cor.to_html(false)
	var mapa := {
		"versao": 1,
		"crianca": receita.e_crianca(),
		"semente": receita.semente,
		"esqueleto": perfil.nome_esqueleto,
		"escala": escala,
		"materiais": dados["materiais"],
		"shader": dados.get("shader", {}),
		"lugares": dados["lugares"],
		"quadril": onde["quadril"].y,
		"pescoco": onde["pescoco"].y,
		"onde": [float(medidas["eixo_do_tronco"]) * escala, onde["cabeca"].y, onde["quadril"].y, ombro.y - float(medidas["manga_desce"]) * escala],
		"braco": [absf(ombro.x), ombro.y, ombro.z, punho + float(medidas["alem_do_punho"]) * escala],
		"ate_o_punho": punho,
		"cores": cores_em_texto,
	}
	if dados.get("pernas") is Dictionary:
		mapa["perna"] = [absf(onde["coxa"].x), onde["coxa"].z, absf(onde["pe"].x), 1.0]
		mapa["perna_em"] = dados["pernas"].get("encaixes", [])
		mapa["raio_da_perna"] = float(dados["pernas"].get("raio", 0.055))
	if dados.get("rosto") is Dictionary:
		var r: Dictionary = dados["rosto"]
		var papel := Vector2(MarcasVivas.PAPEL["rosto"])
		# O papel do rosto é sempre o do rosto padrão (veja no_rosto_padrao); o 0,0 dos lugares é a ponta do queixo.
		mapa["rosto"] = [0.0, float(r["topo"]) / 100.0, float(r["altura"]) / 100.0, float(r["meio_angulo"])]
		mapa["rosto_por_cm"] = [papel.x / (2.0 * float(r["meio_angulo"]) * float(r["raio"])), papel.y / float(r["altura"])]
		mapa["rosto_zero"] = [papel.x * 0.5, papel.y * float(r["topo"]) / float(r["altura"])]
	# Décimo de milímetro basta, e o mapa sai igual depois de gravado no arquivo do modelo.
	for campo: String in ["escala", "quadril", "pescoco", "ate_o_punho"]:
		mapa[campo] = snappedf(mapa[campo], 0.0001)
	for campo: String in ["onde", "braco", "perna"] if mapa.has("perna") else ["onde", "braco"]:
		mapa[campo] = mapa[campo].map(func(v: float) -> float: return snappedf(v, 0.0001))
	return mapa


## O ponto é do braço? A mesma conta do camadas.gdshaderinc.
static func no_braco(p: Vector3, mapa: Dictionary) -> bool:
	var braco: Array = mapa["braco"]
	return p.y > mapa["onde"][3] and absf(p.x) - float(braco[0]) > maxf((float(braco[1]) - p.y) * 0.35, 0.0)


## Onde o pano acaba embaixo (em volta do corpo) e nas mangas (em volta do braço), pela posição de repouso.
static func _medir(malha: Mesh, mapa: Dictionary) -> Dictionary:
	var chave := [malha, mapa["onde"], mapa["braco"]]
	if _medidas.has(chave):
		return _medidas[chave]
	var eixo_z: float = mapa["onde"][0]
	var braco: Array = mapa["braco"]
	var barra: Array = []
	var raios: Array = []
	var pontas := {"e": [], "d": []}
	for lista: Array in [barra, raios, pontas["e"], pontas["d"]]:
		lista.resize(PEDACOS)
	var raio_do_punho := 0.0
	var do_punho := 0
	for s: int in malha.get_surface_count():
		if malha.surface_get_format(s) & Mesh.ARRAY_FORMAT_CUSTOM0 == 0:
			continue
		var repouso: PackedFloat32Array = malha.surface_get_arrays(s)[Mesh.ARRAY_CUSTOM0]
		for i: int in range(0, repouso.size(), 3):
			var p := Vector3(repouso[i], repouso[i + 1], repouso[i + 2])
			if no_braco(p, mapa):
				var lado := "e" if p.x > 0.0 else "d"
				var giro := atan2(p.z - float(braco[2]), p.y - float(braco[1])) / TAU
				var k := posmod(int((0.5 - signf(p.x) * giro) * PEDACOS), PEDACOS)
				var longe := absf(p.x) - float(braco[0])
				if pontas[lado][k] == null or longe > pontas[lado][k]:
					pontas[lado][k] = longe
			else:
				var k := posmod(int(fposmod(atan2(p.x, p.z - eixo_z) / TAU, 1.0) * PEDACOS), PEDACOS)
				if barra[k] == null or p.y < barra[k]:
					barra[k] = p.y
					raios[k] = Vector2(p.x, p.z - eixo_z).length()
	var saida := {"barra": _fechar(barra, -1.0, 1, 2), "raio_da_barra": 0.0, "punho_e": _fechar(pontas["e"], 1.0, 4, 4), "punho_d": _fechar(pontas["d"], 1.0, 4, 4), "raio_do_punho": 0.05}
	var validos := raios.filter(func(r: Variant) -> bool: return r != null)
	if not validos.is_empty():
		saida["raio_da_barra"] = snappedf(validos.reduce(func(a: float, b: float) -> float: return a + b, 0.0) / validos.size(), 0.001)
	for lado: String in ["punho_e", "punho_d"]:
		if not saida[lado].is_empty() and saida[lado].max() < MANGA_MINIMA * float(mapa["escala"]):
			saida[lado] = []
	# O raio do punho: o dos pontos perto da ponta da manga.
	if not saida["punho_e"].is_empty():
		var ponta: float = saida["punho_e"].max()
		for s: int in malha.get_surface_count():
			if malha.surface_get_format(s) & Mesh.ARRAY_FORMAT_CUSTOM0 == 0:
				continue
			var repouso: PackedFloat32Array = malha.surface_get_arrays(s)[Mesh.ARRAY_CUSTOM0]
			for i: int in range(0, repouso.size(), 3):
				if repouso[i] - float(braco[0]) > ponta - 0.03 and repouso[i + 1] > mapa["onde"][3]:
					raio_do_punho += Vector2(repouso[i + 1] - float(braco[1]), repouso[i + 2] - float(braco[2])).length()
					do_punho += 1
		if do_punho > 0:
			saida["raio_do_punho"] = snappedf(clampf(raio_do_punho / do_punho, 0.03, 0.2), 0.001)
	if _medidas.size() >= GUARDADAS:
		_medidas.clear()
	_medidas[chave] = saida
	return saida


## Uma linha lisa que passa pela ponta do pano: em cada pedaço vale o vizinho mais na ponta (`para_fora` 1 = o maior, -1 = o
## menor), a até `perto` pedaços, e depois a média de `media` para cada lado. Vazio se a volta não fecha.
static func _fechar(medidas: Array, para_fora: float, perto: int, media: int) -> Array:
	var cheios := medidas.filter(func(v: Variant) -> bool: return v != null).size()
	if cheios < PEDACOS / 3:
		return []
	var pontas: Array = []
	for i: int in PEDACOS:
		var melhor: Variant = null
		var ate := perto
		while melhor == null:
			for salto: int in range(-ate, ate + 1):
				var v: Variant = medidas[posmod(i + salto, PEDACOS)]
				if v != null and (melhor == null or v * para_fora > melhor * para_fora):
					melhor = v
			ate += 1
		pontas.append(melhor)
	var lisa: Array = []
	for i: int in PEDACOS:
		var soma := 0.0
		for salto: int in range(-media, media + 1):
			soma += pontas[posmod(i + salto, PEDACOS)]
		lisa.append(snappedf(soma / (media * 2 + 1), 0.001))
	return lisa


## A cor média do pano, em valores lineares, já com a tinta da receita: lida em alguns pontos da própria malha.
static func _cor_media(malha: MeshInstance3D, s: int, nomes: Dictionary) -> Vector3:
	var original := malha.mesh.surface_get_material(s) as ShaderMaterial
	var agora := malha.get_active_material(s) as ShaderMaterial
	if original == null or agora == null:
		return Vector3.ONE * 0.4
	var textura := original.get_shader_parameter(str(nomes.get("textura", ""))) as Texture2D
	# O pano que troca de cor por pedaço tem outra média.
	var para: Variant = agora.get_shader_parameter(&"pano_para")
	var quantas := int(agora.get_shader_parameter(&"pano_quantas")) if para is PackedColorArray else 0
	var chave: Variant = [textura, para] if quantas > 0 else textura
	if not _medias.has(chave):
		var media := Vector3.ONE
		var imagem: Image = textura.get_image() if textura != null else null
		if imagem != null and not imagem.is_empty():
			if imagem.is_compressed():
				imagem = imagem.duplicate()
				imagem.decompress()
			var uvs: PackedVector2Array = malha.mesh.surface_get_arrays(s)[Mesh.ARRAY_TEX_UV]
			var soma := Vector3.ZERO
			var n := 0
			for i: int in range(0, uvs.size(), maxi(uvs.size() / 200, 1)):
				var cor := imagem.get_pixel(int(fposmod(uvs[i].x, 1.0) * (imagem.get_width() - 1)), int(fposmod(uvs[i].y, 1.0) * (imagem.get_height() - 1)))
				if cor.a > 0.5:
					if quantas > 0:
						cor = _pano_na_cor(cor, uvs[i], agora, quantas)
					cor = cor.srgb_to_linear()
					soma += Vector3(cor.r, cor.g, cor.b)
					n += 1
			media = soma / n if n > 0 else media
		if _medias.size() >= GUARDADAS:
			_medias.clear()
		_medias[chave] = media
	var tinta: Variant = agora.get_shader_parameter(str(nomes.get("cor", "")))
	var linear: Color = (tinta as Color).srgb_to_linear() if tinta is Color else Color.WHITE
	return (_medias[chave] as Vector3) * Vector3(linear.r, linear.g, linear.b)


## A mesma conta de pano_na_cor (camadas.gdshaderinc), com cores da tela.
static func _pano_na_cor(cor: Color, uv: Vector2, material: ShaderMaterial, quantas: int) -> Color:
	var onde: PackedVector4Array = material.get_shader_parameter(&"pano_onde")
	var de: PackedColorArray = material.get_shader_parameter(&"pano_de")
	var para: PackedColorArray = material.get_shader_parameter(&"pano_para")
	var s := Vector3(cor.r, cor.g, cor.b)
	var saida := cor
	for i: int in quantas:
		if uv.x < onde[i].x or uv.y < onde[i].y or uv.x > onde[i].z or uv.y > onde[i].w:
			continue
		var d := Vector3(de[i].r, de[i].g, de[i].b)
		var k := s.dot(d) / maxf(d.length_squared(), 0.001)
		var quanto := (1.0 - smoothstep(0.09, 0.16, (s - d * k).length() / maxf(s.length(), 0.02))) * (1.0 - smoothstep(1.75, 2.3, k))
		saida = saida.lerp(Color(para[i].r * k, para[i].g * k, para[i].b * k), quanto)
	return saida
