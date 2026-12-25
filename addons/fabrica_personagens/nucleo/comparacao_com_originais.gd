@tool
extends RefCounted
## As duas comparações que precisam do modelo do VRoid aberto ao lado, e por isso só rodam onde a pasta personagens/ existe:
## superfície do rosto (malha refeita por cima do rosto do VRoid) e pesos (copiados do ponto de pele mais perto). Um resumo
## que servisse para isto guardaria a forma do rosto, e isso não pode ir ao git.

const CarregadorModelo := preload("carregador_modelo.gd")
const CORPOS: Array[String] = ["female/pecas/corpo_careca.vrm", "male/pecas/corpo_careca.vrm"]
const ESQUELETO := "GeneralSkeleton"
const OSSO_DA_CABECA := "Head"
## O que conta como "em cima" do rosto original, em metros.
const PERTO_DO_ROSTO := 0.0005
## Até onde se procura o rosto e a pele do original.
const ALCANCE_DO_ROSTO := 0.02
const ALCANCE_DA_PELE := 0.04
## Diferença, somados todos os ossos, até a qual dois pesos são o mesmo.
const MESMO_PESO := 0.1
## A colisão do Godot ignora triângulo muito pequeno; em centímetros o rosto passa.
const EM_CENTIMETROS := 100.0
const PONTOS_DO_ROSTO := 500
const PONTOS_DO_PESO := 600


class Original:
	extends RefCounted
	var rosto: TriangleMesh
	var caixa: AABB
	var olhos: float
	var olho: Vector3
	var cabeca: Vector3
	var quadril: Vector3
	var pontos: PackedVector3Array = []
	var pesos: Array[Dictionary] = []
	## ponto -> pontos dos triângulos em volta dele, dois a dois
	var vizinhos: Array[PackedInt32Array] = []
	var celulas := {}


var _originais: Array[Original] = []


## Null se os modelos não estão neste computador.
static func abrir(pasta_personagens: String) -> RefCounted:
	var comparacao: RefCounted = new()
	for corpo: String in CORPOS:
		var caminho := pasta_personagens.path_join(corpo)
		if not FileAccess.file_exists(caminho) or not CarregadorModelo.falta_importador().is_empty():
			return null
		var cena := CarregadorModelo.carregar(caminho, false, 64)
		if cena == null:
			return null
		comparacao._originais.append(_original(cena))
		cena.free()
	return comparacao


static func _original(cena: Node3D) -> Original:
	var o := Original.new()
	var esqueleto := cena.find_child(ESQUELETO, true, false) as Skeleton3D
	o.cabeca = esqueleto.get_bone_global_rest(esqueleto.find_bone(OSSO_DA_CABECA)).origin
	o.olho = esqueleto.get_bone_global_rest(esqueleto.find_bone("LeftEye")).origin
	o.olhos = _distancia_dos_olhos(esqueleto)
	o.quadril = esqueleto.get_bone_global_rest(esqueleto.find_bone("Hips")).origin
	for no: MeshInstance3D in cena.find_children("*", "MeshInstance3D", true, false):
		for s: int in no.mesh.get_surface_count():
			var dados := no.mesh.surface_get_arrays(s)
			var pontos: PackedVector3Array = dados[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = dados[Mesh.ARRAY_INDEX]
			var material := no.mesh.surface_get_material(s).resource_name
			if material.contains("_Face_00_SKIN"):
				var faces := PackedVector3Array()
				for i: int in indices:
					faces.append(pontos[i] * EM_CENTIMETROS)
				o.rosto = TriangleMesh.new()
				o.rosto.create_from_faces(faces)
				o.caixa = _caixa(pontos)
			elif material.contains("_Body_00_SKIN"):
				var de := o.pontos.size()
				o.pontos.append_array(pontos)
				o.pesos.append_array(pesos_de(dados, no.skin))
				o.vizinhos.resize(o.pontos.size())
				for t: int in range(0, indices.size(), 3):
					for k: int in 3:
						o.vizinhos[de + indices[t + k]].append_array([de + indices[t + (k + 1) % 3], de + indices[t + (k + 2) % 3]])
	for i: int in o.pontos.size():
		var celula := Vector3i((o.pontos[i] / ALCANCE_DA_PELE).floor())
		if not o.celulas.has(celula):
			o.celulas[celula] = PackedInt32Array()
		o.celulas[celula].append(i)
	return o


static func _caixa(pontos: PackedVector3Array) -> AABB:
	var caixa := AABB(pontos[0], Vector3.ZERO)
	for p: Vector3 in pontos:
		caixa = caixa.expand(p)
	return caixa


## Por ponto, {osso: peso}.
static func pesos_de(dados: Array, pele: Skin) -> Array[Dictionary]:
	var saida: Array[Dictionary] = []
	var quantos: int = (dados[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	saida.resize(quantos)
	if dados[Mesh.ARRAY_BONES] == null or pele == null:
		return saida
	var ossos: PackedInt32Array = dados[Mesh.ARRAY_BONES]
	var valores: PackedFloat32Array = dados[Mesh.ARRAY_WEIGHTS]
	var por_ponto := ossos.size() / quantos
	for v: int in quantos:
		var pesos := {}
		for k: int in por_ponto:
			var w := valores[v * por_ponto + k]
			if w > 0.002:
				var nome := str(pele.get_bind_name(ossos[v * por_ponto + k]))
				pesos[nome] = pesos.get(nome, 0.0) + w
		saida[v] = pesos
	return saida


## Quanto da malha está em cima do rosto de um dos originais, depois de igualar lugar e tamanho (0 a 1). Só contam os
## pontos presos à cabeça que têm o rosto original por perto: cabelo e nuca não diluem a conta.
func rosto(dados: Array, pele: Skin, esqueleto: Skeleton3D = null) -> float:
	var pontos: PackedVector3Array = dados[Mesh.ARRAY_VERTEX]
	if dados[Mesh.ARRAY_NORMAL] == null or pontos.size() < 100:
		return 0.0
	var normais: PackedVector3Array = dados[Mesh.ARRAY_NORMAL]
	var pesos := pesos_de(dados, pele)
	var da_cabeca := PackedInt32Array()
	for v: int in pontos.size():
		if float(pesos[v].get(OSSO_DA_CABECA, 0.0)) > 0.5:
			da_cabeca.append(v)
	if da_cabeca.size() < 100:
		return 0.0
	var ps := PackedVector3Array()
	var ns := PackedVector3Array()
	var todos := PackedVector3Array()
	for i: int in da_cabeca:
		todos.append(pontos[i])
	var passo := maxi(1, da_cabeca.size() / PONTOS_DO_ROSTO)
	for i: int in range(0, da_cabeca.size(), passo):
		ps.append(pontos[da_cabeca[i]])
		ns.append(normais[da_cabeca[i]])
	var caixa := _caixa(todos)
	if caixa.size.x < 1e-4 or caixa.size.y < 1e-4:
		return 0.0
	# Meio do rosto, e o ponto mais à frente. A malha pode trazer nuca e pescoço: a altura certa é procurada, não medida.
	var de := Vector3(caixa.get_center().x, caixa.position.y, caixa.end.z)
	var olhos := _distancia_dos_olhos(esqueleto)
	var melhor := 0.0
	for o: Original in _originais:
		var escalas := PackedFloat32Array()
		for palpite: float in [1.0, o.caixa.size.x / caixa.size.x, o.olhos / olhos if olhos > 0.0 else 1.0]:
			for vezes: float in [0.92, 1.0, 1.08]:
				if not Array(escalas).any(func(ja: float) -> bool: return absf(ja / (palpite * vezes) - 1.0) < 0.03):
					escalas.append(palpite * vezes)
		var palpites: Array[Array] = []
		for escala: float in escalas:
			var baixo := o.caixa.position.y - maxf(caixa.size.y * escala - o.caixa.size.y, 0.0) - 0.03
			var alto := o.caixa.position.y + maxf(o.caixa.size.y - caixa.size.y * escala, 0.0) + 0.03
			for y: int in range(0, ceili((alto - baixo) / 0.012) + 1):
				var anda := Vector3(o.caixa.get_center().x, baixo + y * 0.012, o.caixa.end.z) - de * escala
				palpites.append([_quantos_perto(o, ps, ns, escala, anda, 0.004, maxi(1, ps.size() / 80)), escala, anda])
		# Dos muitos palpites, os que já nascem perto são encaixados, e os que chegam mais perto vão até o fim.
		var chegadas: Array[Array] = []
		for palpite: Array in _melhores(palpites, 8):
			var chegou := _encaixar(o, ps, ns, palpite[1], palpite[2], 8, 4, 0.015, 0.004)
			chegadas.append([_quantos_perto(o, ps, ns, chegou[0], chegou[1], 0.001, 2), chegou[0], chegou[1]])
		for chegada: Array in _melhores(chegadas, 3):
			var fim := _encaixar(o, ps, ns, chegada[1], chegada[2], 12, 2, 0.005, 0.001)
			melhor = maxf(melhor, _quantos_perto(o, ps, ns, fim[0], fim[1], PERTO_DO_ROSTO))
	return melhor


static func _melhores(lista: Array[Array], quantos: int) -> Array[Array]:
	lista.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	return lista.slice(0, quantos)


static func _distancia_dos_olhos(esqueleto: Skeleton3D) -> float:
	if esqueleto == null or esqueleto.find_bone("LeftEye") < 0 or esqueleto.find_bone("RightEye") < 0:
		return 0.0
	return esqueleto.get_bone_global_rest(esqueleto.find_bone("LeftEye")).origin.distance_to(esqueleto.get_bone_global_rest(esqueleto.find_bone("RightEye")).origin)


## Leva a malha até o rosto original, aos poucos. Devolve [tamanho, deslocamento].
func _encaixar(o: Original, ps: PackedVector3Array, ns: PackedVector3Array, escala: float, anda: Vector3, voltas: int, passo: int, de: float, ate: float) -> Array:
	for volta: int in voltas:
		var alcance := lerpf(de, ate, volta / (voltas - 1.0))
		# Mínimos quadrados: que passo (x, y, z e tamanho) leva cada ponto até a superfície, pela normal dele.
		var a: Array[PackedFloat64Array] = []
		for i: int in 4:
			a.append(PackedFloat64Array([0, 0, 0, 0, 0]))
		var usados := 0
		for i: int in range(0, ps.size(), passo):
			var d := _distancia(o.rosto, ps[i] * escala + anda, ns[i], alcance)
			if d == INF:
				continue
			usados += 1
			var linha := [ns[i].x, ns[i].y, ns[i].z, ns[i].dot(ps[i] - ps[0]), d]
			for l: int in 4:
				for c: int in 5:
					a[l][c] += linha[l] * linha[c]
		var x := _resolver(a) if usados >= 20 else PackedFloat64Array()
		if x.is_empty() or absf(x[3]) > escala * 0.5:
			break
		anda += Vector3(x[0], x[1], x[2]) - ps[0] * x[3]
		escala += x[3]
	return [escala, anda]


## Dos pontos que têm o rosto original por perto, que parte está a menos de "perto" dele.
func _quantos_perto(o: Original, ps: PackedVector3Array, ns: PackedVector3Array, escala: float, anda: Vector3, perto: float, passo: int = 1) -> float:
	var encostam := 0
	var alcancados := 0
	for i: int in range(0, ps.size(), passo):
		var d := _distancia(o.rosto, ps[i] * escala + anda, ns[i], ALCANCE_DO_ROSTO)
		if d != INF:
			alcancados += 1
			encostam += 1 if absf(d) <= perto else 0
	# Um pedacinho que encosta por acaso não é um rosto.
	return float(encostam) / alcancados if alcancados * passo >= maxi(ps.size() / 5, 40) else 0.0


## Quanto o ponto tem de andar pela normal até a superfície (negativo = para dentro), ou INF se não há superfície perto.
static func _distancia(superficie: TriangleMesh, p: Vector3, n: Vector3, alcance: float) -> float:
	var melhor := INF
	for lado: float in [1.0, -1.0]:
		var bate := superficie.intersect_segment((p - n * lado * 1e-5) * EM_CENTIMETROS, (p + n * lado * alcance) * EM_CENTIMETROS)
		if not bate.is_empty():
			var d := (bate["position"] as Vector3 / EM_CENTIMETROS - p).dot(n)
			if absf(d) < absf(melhor):
				melhor = d
	return melhor


static func _resolver(a: Array[PackedFloat64Array]) -> PackedFloat64Array:
	for i: int in 4:
		a[i][i] += 1e-9
	for i: int in 4:
		var maior := i
		for l: int in range(i + 1, 4):
			if absf(a[l][i]) > absf(a[maior][i]):
				maior = l
		if absf(a[maior][i]) < 1e-12:
			return PackedFloat64Array()
		var troca := a[i]
		a[i] = a[maior]
		a[maior] = troca
		for l: int in 4:
			if l != i:
				var f := a[l][i] / a[i][i]
				for c: int in range(i, 5):
					a[l][c] -= f * a[i][c]
	return PackedFloat64Array([a[0][4] / a[0][0], a[1][4] / a[1][1], a[2][4] / a[2][2], a[3][4] / a[3][3]])


## De 0 a 1: dos pontos presos a dois ossos ou mais, quantos têm os mesmos pesos da pele do original no ponto mais perto.
func pesos(dados: Array, pele: Skin, esqueleto: Skeleton3D) -> float:
	var pontos: PackedVector3Array = dados[Mesh.ARRAY_VERTEX]
	var cabeca := esqueleto.find_bone(OSSO_DA_CABECA) if esqueleto != null else -1
	var quadril := esqueleto.find_bone("Hips") if esqueleto != null else -1
	if cabeca < 0 or quadril < 0:
		return 0.0
	var ponto_da_cabeca := esqueleto.get_bone_global_rest(cabeca).origin
	var ponto_do_quadril := esqueleto.get_bone_global_rest(quadril).origin
	var meus := pesos_de(dados, pele)
	var servem := PackedInt32Array()
	for v: int in pontos.size():
		var maior := 0.0
		for w: float in meus[v].values():
			maior = maxf(maior, w)
		if maior > 0.0 and maior < 0.9:
			servem.append(v)
	if servem.size() < 60:
		return 0.0
	var passo := maxi(1, servem.size() / PONTOS_DO_PESO)
	var melhor := 0.0
	for o: Original in _originais:
		var escala := (o.cabeca - o.quadril).length() / maxf((ponto_da_cabeca - ponto_do_quadril).length(), 1e-4)
		var iguais := 0
		var ao_todo := 0
		for i: int in range(0, servem.size(), passo):
			var v := servem[i]
			ao_todo += 1
			var deles := _peso_perto(o, (pontos[v] - ponto_do_quadril) * escala + o.quadril)
			if deles.is_empty():
				continue
			var fora := 0.0
			for osso: String in deles:
				fora += absf(deles[osso] - float(meus[v].get(osso, 0.0)))
			for osso: String in meus[v]:
				if not deles.has(osso):
					fora += meus[v][osso]
			iguais += 1 if fora <= MESMO_PESO else 0
		melhor = maxf(melhor, float(iguais) / ao_todo)
	return melhor


## Os pesos no lugar da pele mais perto, misturados dentro do triângulo. Vazio se não há pele perto.
static func _peso_perto(o: Original, p: Vector3) -> Dictionary:
	var centro := Vector3i((p / ALCANCE_DA_PELE).floor())
	var perto := -1
	var menor := ALCANCE_DA_PELE * ALCANCE_DA_PELE
	for x: int in range(-1, 2):
		for y: int in range(-1, 2):
			for z: int in range(-1, 2):
				for i: int in o.celulas.get(centro + Vector3i(x, y, z), PackedInt32Array()):
					var d := p.distance_squared_to(o.pontos[i])
					if d < menor:
						menor = d
						perto = i
	if perto < 0:
		return {}
	var melhor := [perto, perto, perto, Vector3(1, 0, 0)]
	var a := o.pontos[perto]
	var vizinhos := o.vizinhos[perto]
	for k: int in range(0, vizinhos.size(), 2):
		var b := o.pontos[vizinhos[k]]
		var c := o.pontos[vizinhos[k + 1]]
		var bar := Geometry3D.get_triangle_barycentric_coords(p, a, b, c).clamp(Vector3.ZERO, Vector3.ONE)
		bar /= maxf(bar.x + bar.y + bar.z, 1e-9)
		var d := p.distance_squared_to(a * bar.x + b * bar.y + c * bar.z)
		if d < menor:
			menor = d
			melhor = [perto, vizinhos[k], vizinhos[k + 1], bar]
	var saida := {}
	for k: int in 3:
		var pesos := o.pesos[melhor[k]]
		for osso: String in pesos:
			saida[osso] = saida.get(osso, 0.0) + pesos[osso] * (melhor[3] as Vector3)[k]
	return saida
