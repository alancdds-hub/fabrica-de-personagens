@tool
extends RefCounted
## Resume malha, UV, pesos, esqueleto e textura em números que servem para reconhecer uma cópia e não servem para refazer
## o original (docs/ORIGEM_ASSETS.md, "A conferência"). Quem julga é nucleo/conferencia_de_origem.gd.
##
## Cada resumo é um punhado de números de 32 bits, um por pedacinho da malha, sem lugar nem ordem:
##   topologia  como os triângulos se ligam em volta de um ponto. Não muda com escala, deslocamento, pontos tremidos, ordem
##              trocada, UV nem textura. Só olha pontos fora do comum: malha em grade é igual em qualquer modelo;
##   uv         o recorte do triângulo na textura. Não muda se a malha for deformada;
##   forma      as proporções de dois triângulos vizinhos. Não muda com escala, giro, deslocamento nem UV nova;
##   peso       os pesos dos pontos com 3 ossos ou mais.
## De cada 8 pedacinhos só 1 é guardado (sempre o mesmo, escolhido pelo próprio número): sobra para reconhecer uma cópia,
## até recortada, e falta para remontar o que quer que seja.

const TIPOS: Array[String] = ["topologia", "uv", "forma", "peso"]
const AMOSTRA := 8
## Passos em que cada medida é arredondada antes de virar número.
const PASSOS_DA_UV := 4096.0
const PASSOS_DA_FORMA := 8192.0
const PASSOS_DO_PESO := 4096.0
const PASSOS_DO_OSSO := 1000.0
const LADO_DA_IMAGEM := 16
## Quantos pontos fora do comum a volta de um ponto precisa ter para ele dizer alguma coisa (contados com repetição).
const RAROS_POR_PERTO := 12
## Imagem com menos contraste que isto (0 a 1) é lisa, e lisa não diz nada.
const CONTRASTE_MINIMO := 0.03
## Imagem com menos sins que isto é quase vazia: não serve para comparar.
const SINS_NO_MINIMO := 40
const _K1 := 0x2545F4914F6CDD1D
const _K2 := 0x369DEA0F31A53F85
const _K3 := 0x1B873593CC9E2D51


static func misturar(x: int) -> int:
	x = (x ^ (x >> 31)) * _K1
	x = (x ^ (x >> 29)) * _K2
	return x ^ (x >> 32)


## tipo -> números da malha inteira (com repetidos: a conta de quantos batem é por pedacinho). "pele" pode ser null.
static func da_malha(malha: Mesh, pele: Skin = null, esqueleto: Skeleton3D = null, amostra: int = AMOSTRA) -> Dictionary:
	var saida := {}
	for tipo: String in TIPOS:
		saida[tipo] = PackedInt64Array()
	if malha == null:
		return saida
	for s: int in malha.get_surface_count():
		if malha is ArrayMesh and (malha as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var partes := da_superficie(malha.surface_get_arrays(s), pele, esqueleto, amostra)
		for tipo: String in TIPOS:
			# PackedArray dentro de Dictionary é cópia: junta e devolve.
			var junta: PackedInt64Array = saida[tipo]
			junta.append_array(partes[tipo])
			saida[tipo] = junta
	return saida


static func da_superficie(dados: Array, pele: Skin, esqueleto: Skeleton3D, amostra: int = AMOSTRA) -> Dictionary:
	var pontos: PackedVector3Array = dados[Mesh.ARRAY_VERTEX]
	var indices := PackedInt32Array()
	if dados[Mesh.ARRAY_INDEX] != null:
		indices = dados[Mesh.ARRAY_INDEX]
	if indices.is_empty():
		indices = _soldar(pontos)
	var uvs := PackedVector2Array()
	if dados[Mesh.ARRAY_TEX_UV] != null:
		uvs = dados[Mesh.ARRAY_TEX_UV]
	return {
		"topologia": _topologia(indices, pontos.size(), amostra),
		"uv": _uv(indices, uvs, amostra),
		"forma": _forma(indices, pontos, amostra),
		"peso": _peso(dados, pontos.size(), pele, esqueleto, amostra),
	}


## Malha sem índice: cada ponto repetido no mesmo lugar é o mesmo ponto.
static func _soldar(pontos: PackedVector3Array) -> PackedInt32Array:
	var de := {}
	var indices := PackedInt32Array()
	indices.resize(pontos.size())
	for i: int in pontos.size():
		if not de.has(pontos[i]):
			de[pontos[i]] = i
		indices[i] = de[pontos[i]]
	return indices


static func _topologia(indices: PackedInt32Array, quantos: int, amostra: int) -> PackedInt64Array:
	var rotulo := PackedInt64Array()
	rotulo.resize(quantos)
	for v: int in indices:
		rotulo[v] += 1
	# Fora do comum: ponto que não é de grade (6 triângulos), nem de beira (3), nem de canto (1 ou 2).
	var raro := PackedInt32Array()
	raro.resize(quantos)
	for v: int in quantos:
		var n := rotulo[v]
		raro[v] = 0 if n == 6 or n <= 4 else 1
		rotulo[v] = misturar(n + 77)
	for volta: int in 3:
		var soma := PackedInt64Array()
		soma.resize(quantos)
		var raros := raro.duplicate()
		for t: int in range(0, indices.size() - 2, 3):
			var a := indices[t]
			var b := indices[t + 1]
			var c := indices[t + 2]
			var la := rotulo[a]
			var lb := rotulo[b]
			var lc := rotulo[c]
			var p := (lb * lc) ^ ((lb + lc) * _K3)
			soma[a] += (p ^ (p >> 29)) * _K1
			p = (la * lc) ^ ((la + lc) * _K3)
			soma[b] += (p ^ (p >> 29)) * _K1
			p = (la * lb) ^ ((la + lb) * _K3)
			soma[c] += (p ^ (p >> 29)) * _K1
			if volta < 2:
				raros[a] = mini(raros[a] + raro[b] + raro[c], 1000)
				raros[b] = mini(raros[b] + raro[a] + raro[c], 1000)
				raros[c] = mini(raros[c] + raro[a] + raro[b], 1000)
		raro = raros
		for v: int in quantos:
			rotulo[v] = misturar(rotulo[v] * _K3 + soma[v])
	var saida := PackedInt64Array()
	for v: int in quantos:
		if raro[v] >= RAROS_POR_PERTO:
			var h := rotulo[v] & 0xFFFFFFFF
			if h % amostra == 0:
				saida.append(h)
	return saida


static func _uv(indices: PackedInt32Array, uvs: PackedVector2Array, amostra: int) -> PackedInt64Array:
	var saida := PackedInt64Array()
	if uvs.is_empty():
		return saida
	var xs := PackedInt32Array()
	var ys := PackedInt32Array()
	var chaves := PackedInt64Array()
	xs.resize(uvs.size())
	ys.resize(uvs.size())
	chaves.resize(uvs.size())
	for i: int in uvs.size():
		xs[i] = roundi(uvs[i].x * PASSOS_DA_UV)
		ys[i] = roundi(uvs[i].y * PASSOS_DA_UV)
		chaves[i] = misturar(xs[i] * 1000003 + ys[i])
	for t: int in range(0, indices.size() - 2, 3):
		var a := indices[t]
		var b := indices[t + 1]
		var c := indices[t + 2]
		var h := misturar(chaves[a] + chaves[b] + chaves[c]) & 0xFFFFFFFF
		if h % amostra != 0:
			continue
		# Triângulo que quase não ocupa textura não diz de onde veio.
		if absi((xs[b] - xs[a]) * (ys[c] - ys[a]) - (xs[c] - xs[a]) * (ys[b] - ys[a])) >= 8:
			saida.append(h)
	return saida


static func _forma(indices: PackedInt32Array, pontos: PackedVector3Array, amostra: int) -> PackedInt64Array:
	var saida := PackedInt64Array()
	var quantos := pontos.size()
	var aberta := {}
	for t: int in range(0, indices.size() - 2, 3):
		for k: int in 3:
			var p := indices[t + k]
			var q := indices[t + (k + 1) % 3]
			var r := indices[t + (k + 2) % 3]
			var chave := p * quantos + q if p < q else q * quantos + p
			if not aberta.has(chave):
				aberta[chave] = r
				continue
			var s: int = aberta[chave]
			if s < 0:
				continue
			aberta[chave] = -1
			var a := pontos[p]
			var b := pontos[q]
			var c := pontos[r]
			var d := pontos[s]
			var ab := a.distance_to(b)
			var cd := c.distance_to(d)
			var ac := a.distance_to(c)
			var bc := b.distance_to(c)
			var ad := a.distance_to(d)
			var bd := b.distance_to(d)
			var soma := ab + cd + ac + bc + ad + bd
			if soma < 1e-6:
				continue
			var passo := PASSOS_DA_FORMA / soma
			# A soma não depende de qual ponta da aresta veio primeiro, nem de qual triângulo.
			var h := misturar(misturar(roundi(ac * passo) * 4099) + misturar(roundi(bc * passo) * 4099) + misturar(roundi(ad * passo) * 4099)
				+ misturar(roundi(bd * passo) * 4099) + roundi(ab * passo) * 1000003 + roundi(cd * passo) * 7919) & 0xFFFFFFFF
			if h % amostra == 0:
				saida.append(h)
	return saida


static func _peso(dados: Array, quantos: int, pele: Skin, esqueleto: Skeleton3D, amostra: int) -> PackedInt64Array:
	var saida := PackedInt64Array()
	if pele == null or dados[Mesh.ARRAY_BONES] == null or dados[Mesh.ARRAY_WEIGHTS] == null:
		return saida
	var ossos: PackedInt32Array = dados[Mesh.ARRAY_BONES]
	var pesos: PackedFloat32Array = dados[Mesh.ARRAY_WEIGHTS]
	if ossos.is_empty():
		return saida
	var por_ponto := ossos.size() / quantos
	var nomes := PackedInt64Array()
	for i: int in pele.get_bind_count():
		var nome := str(pele.get_bind_name(i))
		if nome.is_empty() and esqueleto != null and pele.get_bind_bone(i) >= 0:
			nome = esqueleto.get_bone_name(pele.get_bind_bone(i))
		nomes.append(misturar(nome.hash()))
	for v: int in quantos:
		var h := 0
		var ativos := 0
		for k: int in por_ponto:
			var w := roundi(pesos[v * por_ponto + k] * PASSOS_DO_PESO)
			if w > 8:
				ativos += 1
				var osso := ossos[v * por_ponto + k]
				h += misturar((nomes[osso] if osso < nomes.size() else osso) + w * _K3)
		if ativos >= 3:
			h = misturar(h) & 0xFFFFFFFF
			if h % amostra == 0:
				saida.append(h)
	return saida


## Um número de 0 a 255 por osso do humanoide ("osso|número"): a posição em relação ao pai, na escala da altura. Com só 256
## valores, muitos lugares dão o mesmo número: um osso sozinho não diz nada, e o conjunto inteiro diz.
static func do_esqueleto(esqueleto: Skeleton3D) -> PackedStringArray:
	var saida := PackedStringArray()
	var quadril := esqueleto.find_bone("Hips")
	var cabeca := esqueleto.find_bone("Head")
	if quadril < 0 or cabeca < 0:
		return saida
	var altura := esqueleto.get_bone_global_rest(quadril).origin.distance_to(esqueleto.get_bone_global_rest(cabeca).origin)
	if altura < 1e-4:
		return saida
	var humanoide := SkeletonProfileHumanoid.new()
	for i: int in humanoide.bone_size:
		var osso := esqueleto.find_bone(humanoide.get_bone_name(i))
		if osso < 0 or osso == quadril or esqueleto.get_bone_parent(osso) < 0:
			continue
		var de: Vector3 = (esqueleto.get_bone_global_rest(osso).origin - esqueleto.get_bone_global_rest(esqueleto.get_bone_parent(osso)).origin) / altura
		if de.length() < 0.001:
			continue
		var h := misturar(roundi(de.x * PASSOS_DO_OSSO) * 1000003 + roundi(de.y * PASSOS_DO_OSSO) * 7919 + roundi(de.z * PASSOS_DO_OSSO))
		saida.append("%s|%d" % [humanoide.get_bone_name(i), h & 0xFF])
	return saida


## A imagem em cinza, reduzida a 17 por 17, vira 512 sins e nãos ("este ponto é mais claro que o do lado? E que o de baixo?"). Não muda com
## tamanho, brilho nem cor. Devolve a do desenho e, se o desenho é liso, a da transparência; vazio se as duas são lisas.
## "viradas" devolve também espelhada e de cabeça para baixo.
static func da_imagem(origem: Image, viradas: bool = false) -> Array[PackedByteArray]:
	var saida: Array[PackedByteArray] = []
	if origem == null or origem.is_empty() or origem.get_width() < 8 or origem.get_height() < 8:
		return saida
	var imagem := origem
	if imagem.is_compressed():
		imagem = imagem.duplicate() as Image
		if imagem.decompress() != OK:
			return saida
	var pequena := Image.create_from_data(imagem.get_width(), imagem.get_height(), imagem.has_mipmaps(), imagem.get_format(), imagem.get_data())
	pequena.clear_mipmaps()
	pequena.convert(Image.FORMAT_RGBA8)
	while mini(pequena.get_width(), pequena.get_height()) >= 128:
		pequena.shrink_x2()
	pequena.resize(LADO_DA_IMAGEM + 1, LADO_DA_IMAGEM + 1, Image.INTERPOLATE_BILINEAR if mini(pequena.get_width(), pequena.get_height()) < 34 else Image.INTERPOLATE_TRILINEAR)
	var lado := LADO_DA_IMAGEM + 1
	var tons := [PackedFloat32Array(), PackedFloat32Array()]
	for y: int in lado:
		for x: int in lado:
			var cor := pequena.get_pixel(x, y)
			tons[0].append(cor.get_luminance() * cor.a)
			tons[1].append(cor.a)
	for tom: PackedFloat32Array in tons:
		var ordenado := tom.duplicate()
		ordenado.sort()
		var contraste := ordenado[ordenado.size() - 6] - ordenado[5]
		if contraste < CONTRASTE_MINIMO:
			continue
		for vira: int in 4 if viradas else 1:
			saida.append(_sins_e_naos(tom, lado, (vira & 1) != 0, (vira & 2) != 0, contraste))
		break
	return saida


static func _sins_e_naos(tom: PackedFloat32Array, lado: int, espelhar: bool, inverter: bool, contraste: float) -> PackedByteArray:
	var bits := PackedByteArray()
	bits.resize(LADO_DA_IMAGEM * LADO_DA_IMAGEM / 4)
	var n := 0
	# A folga segue o contraste, para a cópia mais clara ou mais escura dar os mesmos bits.
	var folga := contraste * 0.02
	for y: int in LADO_DA_IMAGEM:
		var linha := (lado - 1 - y if inverter else y) * lado
		var linha_de_baixo := (lado - 2 - y if inverter else y + 1) * lado
		for x: int in LADO_DA_IMAGEM:
			var coluna := lado - 1 - x if espelhar else x
			var aqui := tom[linha + coluna]
			if aqui > tom[linha + (coluna - 1 if espelhar else coluna + 1)] + folga:
				bits[n >> 3] |= 1 << (n & 7)
			if aqui > tom[linha_de_baixo + coluna] + folga:
				bits[(n + 1) >> 3] |= 1 << ((n + 1) & 7)
			n += 2
	return bits


## De 0 (a mesma imagem) a 1 (nada em comum): dos sins que uma ou outra tem, quantos não são das duas.
static func diferenca(a: PackedByteArray, b: PackedByteArray) -> float:
	var fora := 0
	var ao_todo := 0
	for i: int in range(0, a.size(), 8):
		var x := a.decode_s64(i)
		var y := b.decode_s64(i)
		fora += _uns(x ^ y)
		ao_todo += _uns(x | y)
	return 1.0 if ao_todo < SINS_NO_MINIMO else float(fora) / ao_todo


static func _uns(x: int) -> int:
	x -= (x >> 1) & 0x5555555555555555
	x = (x & 0x3333333333333333) + ((x >> 2) & 0x3333333333333333)
	x = (x + (x >> 4)) & 0x0F0F0F0F0F0F0F0F
	return ((x * 0x0101010101010101) >> 56) & 0xFF


## As malhas, imagens, materiais e peles que um objeto usa ou guarda, em qualquer profundidade e uma vez só: propriedades,
## parâmetros de shader, metadados, listas e dicionários.
static func juntar_recursos(de: Object, achados: Array[Resource], vistos: Dictionary) -> void:
	if de is Mesh:
		for s: int in (de as Mesh).get_surface_count():
			_juntar_valor((de as Mesh).surface_get_material(s), achados, vistos)
		return
	if de is Texture2D or de is Skin or de is Script or de is Shader:
		return
	for campo: Dictionary in de.get_property_list():
		if int(campo["type"]) in [TYPE_OBJECT, TYPE_ARRAY, TYPE_DICTIONARY] and int(campo["usage"]) & PROPERTY_USAGE_STORAGE:
			_juntar_valor(de.get(campo["name"]), achados, vistos)
	for nome: StringName in de.get_meta_list():
		_juntar_valor(de.get_meta(nome), achados, vistos)


static func _juntar_valor(valor: Variant, achados: Array[Resource], vistos: Dictionary) -> void:
	if valor is Resource:
		if not vistos.has(valor):
			vistos[valor] = true
			achados.append(valor)
			juntar_recursos(valor, achados, vistos)
	elif valor is Array or valor is Dictionary:
		for item: Variant in valor if valor is Array else valor.values():
			if item is Object or item is Array or item is Dictionary:
				_juntar_valor(item, achados, vistos)
