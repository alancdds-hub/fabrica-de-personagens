extends RefCounted
## Testes da A22.0: a conferência de origem barra o que é do VRoid (puro, alterado de propósito ou com a origem falsificada) e
## deixa passar o que é nosso. Chamado pelo testar.gd, ou sozinho por testar_origem.gd.

const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const PerfilDeBase := preload("res://addons/fabrica_personagens/nucleo/perfil_de_base.gd")
const CatalogoPecas := preload("res://addons/fabrica_personagens/nucleo/catalogo_pecas.gd")
const CarregadorModelo := preload("res://addons/fabrica_personagens/nucleo/carregador_modelo.gd")
const Montador := preload("res://addons/fabrica_personagens/nucleo/montador.gd")
const Sorteador := preload("res://addons/fabrica_personagens/nucleo/sorteador.gd")
const ReceitaNpc := preload("res://addons/fabrica_personagens/nucleo/receita_npc.gd")
const Desenhos := preload("res://addons/fabrica_personagens/nucleo/desenhos.gd")
const Procedencia := preload("res://addons/fabrica_personagens/nucleo/procedencia.gd")
const Conferencia := preload("res://addons/fabrica_personagens/nucleo/conferencia_de_origem.gd")
const ImpressaoDigital := preload("res://addons/fabrica_personagens/nucleo/impressao_digital.gd")
const Entrega := preload("res://addons/fabrica_personagens/nucleo/entrega.gd")

const BLOCOS := 8
const CORPOS := {"vroid_feminino": "female/pecas/corpo_careca.vrm", "vroid_masculino": "male/pecas/corpo_careca.vrm"}
const NOSSAS: Array[String] = ["feminino/cabeca", "feminino/cabeca_formas", "feminino/cabelo_f101", "feminino/cabelo_f102",
	"masculino/cabeca", "masculino/cabeca_formas", "masculino/cabelo_m101",
	"feminino/cabelo_f103", "feminino/cabelo_f104", "feminino/cabelo_f105", "feminino/cabelo_f106", "feminino/cabelo_f107", "feminino/cabelo_f108",
	"masculino/cabelo_m102", "masculino/cabelo_m103", "masculino/cabelo_m104", "masculino/cabelo_m105", "masculino/cabelo_m106", "masculino/cabelo_m107",
	"feminino/cabelo_f109", "feminino/cabelo_f110", "feminino/cabelo_f111", "masculino/cabelo_m108", "masculino/cabelo_m109", "masculino/cabelo_m110"]
const PASTA := "user://teste_origem"

var total := 0
var falhas := 0
var blocos := 0
## conta -> o maior valor que uma malha nossa deu, em parte do limite (1 = barraria).
var folga: Dictionary = {}
var tempos: PackedStringArray = []
var _sem_modelos := false


func rodar(bases: Array[PerfilDeBase]) -> void:
	_sem_modelos = not CarregadorModelo.falta_importador().is_empty() or not FileAccess.file_exists(_pasta().path_join(CORPOS["vroid_feminino"]))
	_testar_dados(bases)
	_testar_nossas(bases)
	_testar_catalogo_proprio()
	_testar_vroid(bases)
	_testar_copias_alteradas()
	_testar_costuradas(bases)
	_testar_cena(bases)
	_testar_entrega(bases)


func _ok(condicao: bool, texto: String) -> void:
	total += 1
	if not condicao:
		falhas += 1
		print("FALHOU: ", texto)


static func _pasta() -> String:
	return Configuracao.pasta_personagens()


## Uma cena nova com as mesmas malhas, a origem falsificada e os nomes limpos: só a comparação pode barrar.
static func _falsificar(cena: Node, com_esqueleto: bool = false) -> Node3D:
	var saida := Node3D.new()
	var n := 0
	for no: MeshInstance3D in cena.find_children("*", "MeshInstance3D", true, false):
		n += 1
		var malha := ArrayMesh.new()
		for s: int in no.mesh.get_surface_count():
			malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, no.mesh.surface_get_arrays(s))
			var material := no.mesh.surface_get_material(s).duplicate() as Material
			material.resource_name = "Nosso_%d" % s
			material.next_pass = null
			malha.surface_set_material(s, material)
		var novo := MeshInstance3D.new()
		novo.name = "Malha_%d" % n
		novo.mesh = malha
		if no.skin != null:
			novo.skin = Skin.new()
			for i: int in no.skin.get_bind_count():
				novo.skin.add_named_bind(_limpo(str(no.skin.get_bind_name(i)), i), no.skin.get_bind_pose(i))
		novo.set_meta(Procedencia.META, Procedencia.etiqueta("falsa_%d" % n, "propria_base"))
		saida.add_child(novo)
	var esqueleto := cena.find_child("GeneralSkeleton", true, false) as Skeleton3D
	if com_esqueleto and esqueleto != null:
		var copia := Skeleton3D.new()
		for i: int in esqueleto.get_bone_count():
			copia.add_bone(_limpo(esqueleto.get_bone_name(i), i))
		for i: int in esqueleto.get_bone_count():
			copia.set_bone_parent(i, esqueleto.get_bone_parent(i))
			copia.set_bone_rest(i, esqueleto.get_bone_rest(i))
		copia.name = "Ossos"
		copia.set_meta(Procedencia.META, Procedencia.etiqueta("ossos_falsos", "propria_base"))
		saida.add_child(copia)
	return saida


static func _limpo(nome: String, i: int) -> String:
	return "Osso_%d" % i if nome.contains("J_") or nome.contains("HairJoint") else nome


## Cada superfície da cena passa por "mudar" (dados -> dados novos).
static func _mudar(cena: Node, mudar: Callable) -> void:
	for no: MeshInstance3D in cena.find_children("*", "MeshInstance3D", true, false):
		var malha := ArrayMesh.new()
		for s: int in no.mesh.get_surface_count():
			malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mudar.call(no.mesh.surface_get_arrays(s)))
			malha.surface_set_material(s, StandardMaterial3D.new())
		no.mesh = malha


func _testar_dados(bases: Array[PerfilDeBase]) -> void:
	var documento := FileAccess.get_file_as_string("res://docs/ORIGEM_ASSETS.md")
	_ok(Procedencia.tabela().size() >= 4, "origens.json lido")
	for origem: String in Procedencia.tabela():
		_ok(documento.contains("`%s`" % origem), "docs/ORIGEM_ASSETS.md tem a linha de %s" % origem)
		var feito_por := "res://" + str(Procedencia.tabela()[origem].get("feito_por", "nada"))
		_ok(Procedencia.tabela()[origem].get("entrega") != true or FileAccess.file_exists(feito_por) or DirAccess.dir_exists_absolute(feito_por),
			"%s diz que programa a faz" % origem)
	for origem: String in ["", "baixada", "vroid", "vroid_derivada"]:
		_ok(not Procedencia.motivo(origem).is_empty(), "a origem \"%s\" não passa" % origem)
	_ok(Procedencia.motivo("propria_base").is_empty(), "a base própria passa")
	# As impressões que vão ao git: só números soltos, em ordem de tamanho (a da malha se perdeu), sem ponto, lista nem nome.
	var lido: Variant = FileAccess.open(Conferencia.ARQUIVO_DAS_IMPRESSOES, FileAccess.READ).get_var()
	var campos: Array = lido.keys()
	campos.sort()
	_ok(campos == ["amostra", "forma", "formato", "formato_versao", "imagem", "modelos", "osso", "peso", "topologia", "uv"], "campos das impressões: %s" % [campos])
	for tipo: String in ImpressaoDigital.TIPOS:
		_ok(lido[tipo] is PackedInt32Array and lido[tipo].size() > 500, "%s: números de 32 bits" % tipo)
		var em_ordem := true
		for i: int in range(1, lido[tipo].size()):
			em_ordem = em_ordem and (lido[tipo][i - 1] & 0xFFFFFFFF) < (lido[tipo][i] & 0xFFFFFFFF)
		_ok(em_ordem, "%s: em ordem de tamanho e sem repetidos, sem dizer que pedaço é vizinho de qual" % tipo)
	_ok(lido["imagem"].all(func(i: Variant) -> bool: return i is PackedByteArray and i.size() == 64), "imagem: 512 sins e nãos")
	_ok(Array(lido["osso"]).all(func(o: String) -> bool: return int(o.get_slice("|", 1)) < 256), "osso: um número de 0 a 255")
	for base: PerfilDeBase in bases:
		_ok(not base.entrega, "%s não serve para entrega" % base.id)
		var catalogo := CatalogoPecas.new(base, _pasta())
		if not catalogo.erro.is_empty():
			continue
		_ok(catalogo.procedencia_do_corpo() == "vroid" and catalogo.procedencia_do_corpo(true) == "vroid_derivada", "%s: os corpos dizem a origem" % base.id)
		for peca: CatalogoPecas.Peca in _pecas(catalogo, func(_p: CatalogoPecas.Peca) -> bool: return true):
			_ok(peca.procedencia == ("vroid_derivada" if _nossa(peca) else "vroid"), "%s diz de onde veio: \"%s\"" % [peca.id, peca.procedencia])
	blocos += 1


## Número de 51 em diante: costurada por nós, sobre o corpo do VRoid.
static func _nossa(peca: CatalogoPecas.Peca) -> bool:
	return int(peca.id.right(2)) > 50


static func _pecas(catalogo: CatalogoPecas, quais: Callable) -> Array[CatalogoPecas.Peca]:
	var lista: Array[CatalogoPecas.Peca] = []
	for encaixe: String in catalogo.perfil.encaixes:
		lista.append_array(catalogo.do_encaixe(encaixe).filter(quais))
	return lista


func _passa_a_nossa(r: Conferencia.Resultado, nome: String) -> void:
	_ok(r.passa and r.avisos.is_empty(), "%s é malha nossa e passa: %s %s" % [nome, r.texto(), r.avisos])
	for m: Dictionary in r.medidas:
		var parte: float = m["valor"] / m["limite"] if m["conta"] != "imagem" else (1.0 - m["valor"]) / (1.0 - m["limite"])
		folga[m["conta"]] = maxf(folga.get(m["conta"], 0.0), snappedf(parte, 0.01))


func _testar_nossas(bases: Array[PerfilDeBase]) -> void:
	if not _sem_modelos:
		var conferencia := Conferencia.new()
		for nossa: String in NOSSAS:
			var caminho := _pasta().path_join("propria/%s.vrm" % nossa)
			if not FileAccess.file_exists(caminho):
				continue
			var r := conferencia.conferir_arquivo(caminho)
			_passa_a_nossa(r, nossa)
			tempos.append("%s %d ms" % [nossa.get_file(), r.milissegundos])
			if nossa == "feminino/cabeca":
				r = Conferencia.new("user://nao_existe").conferir_arquivo(caminho)
				_ok(r.passa and r.avisos.size() == 1, "sem a pasta do VRoid a nossa passa, com aviso: %s %s" % [r.texto(), r.avisos])
		for base: PerfilDeBase in bases:
			var catalogo := CatalogoPecas.new(base, _pasta())
			# Falso positivo: a malha das nossas roupas é nossa. Sem o esqueleto e os pesos do VRoid, ela passa.
			for peca: CatalogoPecas.Peca in _pecas(catalogo, _nossa):
				var cena := CarregadorModelo.carregar(peca.caminho, false)
				var limpa := _falsificar(cena)
				for no: MeshInstance3D in limpa.get_children():
					no.skin = null
				_passa_a_nossa(conferencia.conferir(limpa), peca.id)
				limpa.free()
				cena.free()
		var itens := Montador.new(CatalogoPecas.new(bases[0], _pasta())).itens
		for item: String in itens.itens:
			if itens.itens[item].has("partes"):
				var no := MeshInstance3D.new()
				no.mesh = itens.malha_de(itens.itens[item])
				no.set_meta(Procedencia.META, Procedencia.etiqueta(item, "propria_desenho"))
				_passa_a_nossa(conferencia.conferir(no), item)
				no.free()
	blocos += 1


## Toda peça do catálogo da base própria passa na conferência. A lista NOSSAS só tem rostos e cabelos: um capuz costurado
## ficou barrado sem nenhum teste ver (BP2.8).
func _testar_catalogo_proprio() -> void:
	if not _sem_modelos:
		var conferencia := Conferencia.new()
		# Estes testes rodam com os bonecos ligados, e assim as bases próprias não aparecem na lista.
		var antes := Configuracao.bonecos_de_teste
		Configuracao.bonecos_de_teste = false
		var proprias := Configuracao.carregar_bases().filter(func(b: PerfilDeBase) -> bool: return b.fonte == "propria")
		Configuracao.bonecos_de_teste = antes
		_ok(proprias.size() == 2, "as duas bases próprias são conferidas, e não %d" % proprias.size())
		for base: PerfilDeBase in proprias:
			var catalogo := CatalogoPecas.new(base, _pasta())
			if not catalogo.erro.is_empty():
				print("AVISO: origem das peças de %s pulada. %s" % [base.id, catalogo.erro])
				continue
			# Os olhos são só imagem, sem modelo para abrir.
			var pecas := _pecas(catalogo, func(p: CatalogoPecas.Peca) -> bool: return p.encaixe != "olhos")
			_ok(not pecas.is_empty(), "%s tem peças para conferir" % base.id)
			for peca: CatalogoPecas.Peca in pecas:
				var cena := CarregadorModelo.carregar(peca.caminho, false)
				_ok(cena != null, "%s abre" % peca.id)
				if cena == null:
					continue
				Procedencia.marcar(cena, peca.id, peca.procedencia)
				_passa_a_nossa(conferencia.conferir(cena), peca.id)
				cena.free()
	blocos += 1


func _testar_vroid(bases: Array[PerfilDeBase]) -> void:
	if not _sem_modelos:
		var conferencia := Conferencia.new("user://nao_existe")
		for base: PerfilDeBase in bases:
			var catalogo := CatalogoPecas.new(base, _pasta())
			var caminhos: Array[String] = [catalogo.caminho_corpo(), catalogo.caminho_corpo_infantil()]
			for peca: CatalogoPecas.Peca in _pecas(catalogo, func(p: CatalogoPecas.Peca) -> bool: return not _nossa(p)):
				caminhos.append(peca.caminho)
			for caminho: String in caminhos:
				var cena := CarregadorModelo.carregar(caminho, false)
				var falsa := _falsificar(cena)
				_ok(not conferencia.conferir(falsa).passa, "%s é do VRoid e não passa, nem com origem e nomes falsos, nem sem a pasta dos originais" % caminho.get_file())
				falsa.free()
				cena.free()
	blocos += 1


## Corpo, cabelo e roupa do VRoid, com origem e nomes falsos e outra textura, mudados de cada jeito.
func _testar_copias_alteradas() -> void:
	if not _sem_modelos:
		var conferencia := Conferencia.new()
		var sorte := RandomNumberGenerator.new()
		var jeitos := {
			"em outra escala, girada e deslocada": func(d: Array) -> Array:
				var t := Transform3D(Basis(Vector3.UP, 0.7).scaled(Vector3.ONE * 1.37), Vector3(0.4, -1.1, 2.0))
				d[Mesh.ARRAY_VERTEX] = t * (d[Mesh.ARRAY_VERTEX] as PackedVector3Array)
				return d,
			"com pontos tremidos 2 mm": func(d: Array) -> Array:
				var pontos: PackedVector3Array = d[Mesh.ARRAY_VERTEX]
				for i: int in pontos.size():
					pontos[i] += Vector3(sorte.randf_range(-1, 1), sorte.randf_range(-1, 1), sorte.randf_range(-1, 1)) * 0.002
				d[Mesh.ARRAY_VERTEX] = pontos
				return d,
			"com a ordem dos pontos e dos triângulos trocada": func(d: Array) -> Array: return _embaralhar(d, sorte),
			"recortada (só um terço)": func(d: Array) -> Array:
				var indices: PackedInt32Array = d[Mesh.ARRAY_INDEX]
				d[Mesh.ARRAY_INDEX] = indices.slice(0, maxi(1, indices.size() / 9) * 3)
				return d,
			"com UV nova": func(d: Array) -> Array:
				var uvs := PackedVector2Array()
				for p: Vector3 in d[Mesh.ARRAY_VERTEX]:
					uvs.append(Vector2(p.x, p.y))
				d[Mesh.ARRAY_TEX_UV] = uvs
				return d,
		}
		for arquivo: String in ["female/pecas/corpo_careca", "male/pecas/corpo_careca", "female/pecas/cabelo/cabelo_f06", "male/pecas/cabelo/cabelo_m03",
				"male/pecas/conjunto/conjunto_m02", "female/pecas/cima/cima_f03", "female/pecas/calcado/calcado_f01"]:
			var cena := CarregadorModelo.carregar(_pasta().path_join(arquivo + ".vrm"), false)
			for jeito: String in jeitos:
				sorte.seed = 7
				var falsa := _falsificar(cena)
				_mudar(falsa, jeitos[jeito])
				_ok(not conferencia.conferir(falsa).passa, "%s %s, com outra textura, não passa" % [arquivo.get_file(), jeito])
				falsa.free()
			cena.free()
		_testar_imagens_alteradas(conferencia)
		_testar_rosto_refeito(conferencia)
		_testar_rosto_com_molde(conferencia)
	blocos += 1


static func _embaralhar(d: Array, sorte: RandomNumberGenerator) -> Array:
	var quantos: int = d[Mesh.ARRAY_VERTEX].size()
	var ordem := range(quantos)
	for i: int in range(quantos - 1, 0, -1):
		var j := sorte.randi_range(0, i)
		var troca: int = ordem[i]
		ordem[i] = ordem[j]
		ordem[j] = troca
	var novo: Array = d.duplicate()
	for campo: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
		if d[campo] == null:
			continue
		var velho: Variant = d[campo]
		var lista: Variant = velho.duplicate()
		var por: int = velho.size() / quantos
		for i: int in quantos:
			for k: int in por:
				lista[ordem[i] * por + k] = velho[i * por + k]
		novo[campo] = lista
	var indices: PackedInt32Array = d[Mesh.ARRAY_INDEX]
	var trocados := PackedInt32Array()
	# De trás para a frente, e cada triângulo começa por outro ponto.
	for t: int in range(indices.size() - 3, -1, -3):
		trocados.append_array([ordem[indices[t + 1]], ordem[indices[t + 2]], ordem[indices[t]]])
	novo[Mesh.ARRAY_INDEX] = trocados
	return novo


func _testar_imagens_alteradas(conferencia: Conferencia) -> void:
	for arquivo: String in ["female/pecas/corpo_careca", "male/pecas/cabelo/cabelo_m03", "male/pecas/conjunto/conjunto_m02"]:
		var cena := CarregadorModelo.carregar(_pasta().path_join(arquivo + ".vrm"), false)
		var recursos: Array[Resource] = []
		for no: Node in cena.find_children("*", "MeshInstance3D", true, false):
			ImpressaoDigital.juntar_recursos(no, recursos, {})
		var testadas := 0
		for textura: Resource in recursos:
			if not textura is Texture2D or not _diz_algo(textura.get_image()):
				continue
			testadas += 1
			for jeito: String in ["reduzida", "em cinza", "de outra cor", "espelhada", "em JPG"]:
				var r := Conferencia.Resultado.new()
				conferencia._conferir_imagem(ImageTexture.create_from_image(_alterar(textura.get_image(), jeito)), "imagem", r)
				_ok(not r.motivos.is_empty(), "%s: textura %s do VRoid (%s) não passa (diferença %.2f)" % [arquivo.get_file(), jeito, textura.get_size(), r.medidas[0]["valor"]])
		_ok(testadas > 0, "%s tem textura para testar" % arquivo.get_file())
		cena.free()


## Nem lisa, nem quase vazia: comparada com ela mesma, bate.
static func _diz_algo(imagem: Image) -> bool:
	var impressao := ImpressaoDigital.da_imagem(imagem)
	return not impressao.is_empty() and ImpressaoDigital.diferenca(impressao[0], impressao[0]) == 0.0


static func _alterar(origem: Image, jeito: String) -> Image:
	var imagem := origem.duplicate() as Image
	imagem.clear_mipmaps()
	imagem.convert(Image.FORMAT_RGBA8)
	match jeito:
		"reduzida":
			imagem.resize(imagem.get_width() / 4, imagem.get_height() / 4, Image.INTERPOLATE_BILINEAR)
		"em cinza":
			imagem.convert(Image.FORMAT_LA8)
		"de outra cor":
			imagem.resize(imagem.get_width() / 4, imagem.get_height() / 4, Image.INTERPOLATE_BILINEAR)
			for y: int in imagem.get_height():
				for x: int in imagem.get_width():
					imagem.set_pixel(x, y, imagem.get_pixel(x, y) * Color(0.5, 0.75, 0.9))
		"espelhada":
			imagem.flip_x()
		"em JPG":
			if imagem.detect_alpha() == Image.ALPHA_NONE:
				imagem.load_jpg_from_buffer(imagem.save_jpg_to_buffer(0.6))
	return imagem


## Malha nova, com outros pontos, triângulos e UV, assentada sobre o rosto do VRoid, em outro tamanho e lugar.
func _testar_rosto_refeito(conferencia: Conferencia) -> void:
	for original: RefCounted in conferencia._abrir_originais()._originais:
		var pontos := PackedVector3Array()
		var normais := PackedVector3Array()
		var ossos := PackedInt32Array()
		var pesos := PackedFloat32Array()
		var indices := PackedInt32Array()
		var caixa: AABB = original.caixa
		var numero := {}
		for l: int in 60:
			for c: int in 60:
				var direcao := Vector3(sin((c - 30) * 0.045), 0.0, cos((c - 30) * 0.045))
				var de := Vector3(caixa.get_center().x, caixa.position.y + caixa.size.y * (l + 0.5) / 60.0, caixa.get_center().z - 0.02)
				var bate: Dictionary = original.rosto.intersect_segment((de + direcao * 0.3) * 100.0, de * 100.0)
				if bate.is_empty():
					continue
				numero[Vector2i(l, c)] = pontos.size()
				var n: Vector3 = bate["normal"]
				pontos.append((bate["position"] as Vector3) / 100.0 * 1.21 + Vector3(0.1, -0.3, 0.05))
				normais.append(n if n.dot(direcao) > 0 else -n)
				ossos.append_array([0, 0, 0, 0])
				pesos.append_array([1.0, 0.0, 0.0, 0.0])
		for a: Vector2i in numero:
			var b := a + Vector2i(1, 0)
			var c := a + Vector2i(0, 1)
			var d := a + Vector2i(1, 1)
			if numero.has(b) and numero.has(c) and numero.has(d):
				indices.append_array([numero[a], numero[b], numero[c], numero[c], numero[b], numero[d]])
		var dados := []
		dados.resize(Mesh.ARRAY_MAX)
		dados[Mesh.ARRAY_VERTEX] = pontos
		dados[Mesh.ARRAY_NORMAL] = normais
		dados[Mesh.ARRAY_BONES] = ossos
		dados[Mesh.ARRAY_WEIGHTS] = pesos
		dados[Mesh.ARRAY_INDEX] = indices
		var no := MeshInstance3D.new()
		var malha := ArrayMesh.new()
		malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, dados)
		no.mesh = malha
		no.skin = Skin.new()
		no.skin.add_named_bind("Head", Transform3D.IDENTITY)
		no.set_meta(Procedencia.META, Procedencia.etiqueta("rosto_refeito", "propria_base"))
		var r := conferencia.conferir(no)
		_ok(pontos.size() > 500 and not r.passa and r.motivos[0].contains("superfície"), "rosto refeito por cima do VRoid não passa: %s %s" % [r.texto(), r.medidas])
		no.free()


## A nossa malha do rosto levada até a forma do original: encostada nele não passa; com a forma mudada, passa. É a régua da
## BP1.1 com o VRoid de molde.
func _testar_rosto_com_molde(conferencia: Conferencia) -> void:
	for i: int in 2:
		var caminho := _pasta().path_join("propria/%s/cabeca.vrm" % ["feminino", "masculino"][i])
		if not FileAccess.file_exists(caminho):
			continue
		var original: RefCounted = conferencia._abrir_originais()._originais[i]
		var cena := CarregadorModelo.carregar(caminho, false)
		var esqueleto := cena.find_child("GeneralSkeleton", true, false) as Skeleton3D
		var no := cena.find_child("Face", true, false) as MeshInstance3D
		var dados := no.mesh.surface_get_arrays(0)
		var pontos: PackedVector3Array = dados[Mesh.ARRAY_VERTEX]
		var normais: PackedVector3Array = dados[Mesh.ARRAY_NORMAL]
		# Olhos no lugar dos olhos e do mesmo tamanho; depois cada ponto anda pela normal até o original.
		var olho := esqueleto.get_bone_global_rest(esqueleto.find_bone("LeftEye")).origin
		var escala: float = original.olhos / (olho.x * 2.0)
		var anda: Vector3 = Vector3(0.0, original.olho.y, original.olho.z) - Vector3(0.0, olho.y, olho.z) * escala
		for mudanca: float in [0.0, 3.0]:
			var novos := pontos.duplicate()
			for v: int in pontos.size():
				var p := pontos[v] * escala + anda
				var falta: float = conferencia._abrir_originais()._distancia(original.rosto, p, normais[v], 0.03)
				novos[v] = p if falta == INF else p + normais[v] * (falta + mudanca * 0.001 * sin(p.x * 90.0) * cos(p.y * 70.0))
			dados[Mesh.ARRAY_VERTEX] = novos
			var parte: float = conferencia._abrir_originais().rosto(dados, no.skin, esqueleto)
			if mudanca == 0.0:
				_ok(parte > Conferencia.LIMITE_DO_ROSTO, "%s com o rosto encostado no do VRoid não passa (%.2f)" % [caminho.get_file(), parte])
			else:
				_ok(parte < Conferencia.DUVIDA_NO_ROSTO, "%s com o VRoid de molde e a forma mudada até 3 mm passa (%.2f)" % [caminho.get_file(), parte])
			tempos.append("rosto com molde, mudado até %.0f mm: %.2f" % [mudanca, parte])
		cena.free()


## Peças 51 em diante com a origem falsificada: o esqueleto entrega, e nas roupas do corpo os pesos copiados da pele também.
func _testar_costuradas(bases: Array[PerfilDeBase]) -> void:
	if not _sem_modelos:
		var conferencia := Conferencia.new()
		for base: PerfilDeBase in bases:
			for peca: CatalogoPecas.Peca in _pecas(CatalogoPecas.new(base, _pasta()), _nossa):
				var cena := CarregadorModelo.carregar(peca.caminho, false)
				Procedencia.marcar(cena, peca.id, peca.procedencia)
				var r := conferencia.conferir(cena)
				_ok(not r.passa and r.motivos.has("%s: %s" % [peca.id, Procedencia.motivo("vroid_derivada")]), "%s não passa: a origem diz que é derivada" % peca.id)
				var falsa := _falsificar(cena, true)
				r = conferencia.conferir(falsa)
				_ok(Array(r.motivos).any(func(m: String) -> bool: return m.contains("esqueleto")), "%s com origem falsa: o esqueleto é o do VRoid (%s)" % [peca.id, r.texto()])
				if peca.encaixe in ["cima", "baixo", "vestido"] and not peca.infantil:
					_ok(Array(r.motivos).any(func(m: String) -> bool: return m.contains("copiados da pele")), "%s com origem falsa: os pesos vêm da pele do VRoid (%s)" % [peca.id, r.texto()])
				falsa.free()
				cena.free()
	blocos += 1


static func _caixa() -> MeshInstance3D:
	var no := MeshInstance3D.new()
	no.name = "Caixa"
	var malha := ArrayMesh.new()
	malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, BoxMesh.new().get_mesh_arrays())
	no.mesh = malha
	no.set_meta(Procedencia.META, Procedencia.etiqueta("caixa", "propria_desenho"))
	return no


static func _base_nossa(conferencia: Conferencia) -> ReceitaNpc:
	var nossa := PerfilDeBase.new()
	nossa.id = "propria_de_teste"
	nossa.entrega = true
	conferencia.bases.append(nossa)
	var receita := ReceitaNpc.new()
	receita.base = nossa.id
	return receita


## O que a cena guarda e declara, sem depender dos modelos.
func _testar_cena(bases: Array[PerfilDeBase]) -> void:
	var conferencia := Conferencia.new()
	var raiz := Node3D.new()
	_ok(not conferencia.conferir(raiz).passa, "cena sem malha não passa")
	var caixa := _caixa()
	raiz.add_child(caixa)
	_ok(conferencia.conferir(raiz).passa, "caixa nossa passa: %s" % conferencia.conferir(raiz).texto())
	caixa.remove_meta(Procedencia.META)
	var r := conferencia.conferir(raiz)
	_ok(not r.passa and r.motivos[0].contains("Caixa") and r.motivos[0].contains("não diz de onde veio"), "sem origem não passa: %s" % r.texto())
	caixa.set_meta(Procedencia.META, Procedencia.etiqueta("caixa", "internet"))
	_ok(not conferencia.conferir(raiz).passa, "origem desconhecida não passa")
	caixa.set_meta(Procedencia.META, Procedencia.etiqueta("corpo", "propria_base") + Procedencia.etiqueta("cima_f03", "vroid"))
	r = conferencia.conferir(raiz)
	_ok(not r.passa and r.motivos[0].begins_with("cima_f03:"), "malha que junta peças: basta uma do VRoid, e o motivo diz qual: %s" % r.texto())
	caixa.set_meta(Procedencia.META, Procedencia.etiqueta("caixa", "propria_desenho"))
	var guardada := _caixa()
	raiz.set_meta(&"roupas_de_troca", {"bota": [guardada.mesh]})
	_ok(not conferencia.conferir(raiz).passa, "malha guardada para trocar depois também precisa de origem")
	guardada.mesh.set_meta(Procedencia.META, Procedencia.etiqueta("bota", "propria_desenho"))
	_ok(conferencia.conferir(raiz).passa, "a origem pode estar na própria malha")
	raiz.remove_meta(&"roupas_de_troca")
	caixa.set_meta(&"outra", guardada.mesh)
	guardada.mesh.remove_meta(Procedencia.META)
	_ok(not conferencia.conferir(raiz).passa, "malha guardada num nó com origem também precisa da dela")
	caixa.remove_meta(&"outra")
	var repetida := MeshInstance3D.new()
	repetida.mesh = caixa.mesh
	raiz.add_child(repetida)
	_ok(not conferencia.conferir(raiz).passa, "malha repetida num nó sem origem não passa")
	repetida.free()
	guardada.free()
	var varias := MultiMeshInstance3D.new()
	raiz.add_child(varias)
	_ok(not conferencia.conferir(raiz).passa, "o que a conferência não sabe ler não passa")
	varias.free()
	caixa.name = "J_Sec_L_Bust1"
	_ok(not conferencia.conferir(raiz).passa, "nome do VRoid não passa")
	caixa.name = "Caixa"
	var receita := _base_nossa(conferencia)
	_ok(conferencia.conferir(raiz, receita).passa, "receita de base nossa passa: %s" % conferencia.conferir(raiz, receita).texto())
	receita.base = bases[0].id
	_ok(not conferencia.conferir(raiz, receita).passa, "receita de base do VRoid não passa")
	receita.base = "outra"
	_ok(not conferencia.conferir(raiz, receita).passa, "receita de base que não existe não passa")
	receita.base = "propria_de_teste"
	# PNG da pessoa sem origem escrita.
	var desenhos: Dictionary = Desenhos.do_projeto().dados["desenhos"]
	desenhos["png_de_teste"] = {"id": "png_de_teste", "do_projeto": true, "origem": ""}
	receita.decalques = [{"desenho": "png_de_teste"}]
	_ok(not conferencia.conferir(raiz, receita).passa, "PNG da pessoa sem origem não passa")
	desenhos["png_de_teste"]["origem"] = "desenho do dono"
	_ok(conferencia.conferir(raiz, receita).passa, "PNG da pessoa com origem passa")
	desenhos.erase("png_de_teste")
	raiz.free()
	blocos += 1


func _testar_entrega(bases: Array[PerfilDeBase]) -> void:
	var destino := PASTA.path_join("npc.scn")
	_limpar()
	var conferencia := Conferencia.new()
	var receita := _base_nossa(conferencia)
	var npc := Node3D.new()
	npc.add_child(_caixa())
	_ok(not Entrega.gravar(npc, null, destino, conferencia).passa, "sem receita não grava")
	_ok(not Entrega.gravar(npc, receita, PASTA.path_join("npc.teste.scn"), conferencia).passa, "entrega não usa o nome de arquivo de teste")
	var r := Entrega.gravar(npc, receita, destino, conferencia)
	_ok(r.passa and FileAccess.file_exists(destino), "NPC nosso é gravado: %s" % r.texto())
	_ok(conferencia.conferir_arquivo(destino, receita).passa, "o arquivo gravado passa sozinho")
	var antes := FileAccess.get_md5(destino)
	npc.get_child(0).set_meta(Procedencia.META, Procedencia.etiqueta("cima_f03", "vroid"))
	r = Entrega.gravar(npc, receita, destino, conferencia)
	_ok(not r.passa and FileAccess.get_md5(destino) == antes and DirAccess.get_files_at(PASTA).size() == 1, "NPC com peça do VRoid não é gravado, e o arquivo de antes fica: %s" % r.texto())
	# O boneco de teste: marcado por dentro, mesmo com outro nome de arquivo e mesmo sem peça do VRoid.
	npc.get_child(0).set_meta(Procedencia.META, Procedencia.etiqueta("caixa", "propria_desenho"))
	var de_teste := Entrega.gravar_teste(npc, receita, destino)
	_ok(de_teste.ends_with(".teste.scn") and FileAccess.file_exists(de_teste), "o de teste tem outro nome: %s" % de_teste)
	_ok(FileAccess.get_md5(destino) == antes and not npc.has_meta(Conferencia.META_DE_TESTE), "o de teste não troca a entrega nem marca o personagem aberto")
	var disfarcado := PASTA.path_join("disfarcado.scn")
	DirAccess.copy_absolute(ProjectSettings.globalize_path(de_teste), ProjectSettings.globalize_path(disfarcado))
	r = conferencia.conferir_arquivo(disfarcado, receita)
	_ok(not r.passa and r.motivos[0].contains("boneco de teste"), "o arquivo de teste diz que é de teste, com qualquer nome: %s" % r.texto())
	var aberto := (ResourceLoader.load(de_teste, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene).instantiate() as Node3D
	_ok(not Entrega.gravar(aberto, receita, PASTA.path_join("outro.scn"), conferencia).passa, "boneco de teste reaberto não vira entrega")
	aberto.free()
	npc.free()
	if not _sem_modelos:
		# O NPC do VRoid montado pelo plugin: não sai como entrega e sai como teste.
		for perfil: PerfilDeBase in bases:
			var montador := Montador.new(CatalogoPecas.new(perfil, _pasta()))
			var sorteada := ReceitaNpc.new()
			sorteada.usar_base(perfil)
			sorteada = Sorteador.sortear(sorteada, 11, montador.catalogo)
			var montado := montador.montar(sorteada)
			for no: MeshInstance3D in montado.find_children("*", "MeshInstance3D", true, false):
				_ok(not Procedencia.de(no).is_empty(), "%s sai do montador com a origem" % no.name)
			var arquivo := PASTA.path_join("vroid.scn")
			r = Entrega.gravar(montado, sorteada, arquivo)
			_ok(not r.passa and not FileAccess.file_exists(arquivo), "%s não é entregue" % perfil.id)
			_ok(r.motivos.has("corpo_careca: é do VRoid Studio"), "o motivo diz a peça: %s" % r.texto())
			tempos.append("NPC vestido de %s %d ms" % [perfil.id, r.milissegundos])
			de_teste = Entrega.gravar_teste(montado, sorteada, arquivo)
			_ok(not de_teste.is_empty() and not conferencia.conferir_arquivo(de_teste).passa, "%s sai como teste, e a conferência o reprova" % perfil.id)
			montado.free()
		_testar_nosso_npc(conferencia, receita)
	_limpar()
	blocos += 1


## Cabeça e cabelo próprios na mesma cena, gravados e conferidos do jeito que a A22 vai fazer.
func _testar_nosso_npc(conferencia: Conferencia, receita: ReceitaNpc) -> void:
	for par: Array in [["feminino/cabeca", "feminino/cabelo_f102"], ["masculino/cabeca", "masculino/cabelo_m101"]]:
		var npc := Node3D.new()
		for parte: String in par:
			var caminho := _pasta().path_join("propria/%s.vrm" % parte)
			if not FileAccess.file_exists(caminho):
				npc.free()
				return
			var cena := CarregadorModelo.carregar(caminho, true)
			Procedencia.marcar(cena, parte.get_file(), "propria_base")
			npc.add_child(cena)
		var inicio := Time.get_ticks_msec()
		var r := Entrega.gravar(npc, receita, PASTA.path_join("nosso.scn"), conferencia)
		_ok(r.passa, "cabeça e cabelo nossos saem para entrega: %s" % r.texto())
		tempos.append("%s e cabelo: conferir %d ms, gravar com as duas conferências %d ms" % [par[0], r.milissegundos, Time.get_ticks_msec() - inicio])
		npc.free()


static func _limpar() -> void:
	if DirAccess.dir_exists_absolute(PASTA):
		for arquivo: String in DirAccess.get_files_at(PASTA):
			DirAccess.remove_absolute(PASTA.path_join(arquivo))
		DirAccess.remove_absolute(PASTA)
