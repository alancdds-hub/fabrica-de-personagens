@tool
extends RefCounted
## Ajeita o cabelo por baixo de chapéu, capuz e elmo: o que ficaria para fora é apertado para dentro, e o
## que o capuz cobre some. Vale para qualquer penteado, porque a peça só diz o espaço que tem por dentro
## (campo "cabelo" do .json dela, feito em ferramentas/blender/bl_moldes_cabeca.py):
##   "centro" e "raios": o ovo de dentro da peça;
##   "plano" [ponto, normal]: só mexe no cabelo deste lado (acima da aba, atrás da boca do capuz);
##   "acima" [ponto, normal]: opcional; um segundo plano, que vale junto com o primeiro (testeira do elmo);
##   "some" [ponto, normal]: opcional; deste lado, e também do lado do plano, o cabelo não aparece.
## O cabelo original não é alterado: sai uma malha nova.

const MALHAS_GUARDADAS := 24
## Quanto antes do plano o cabelo começa a se curvar para entrar.
const CURVA := 0.03
## Parte do raio em que o cabelo começa a ser apertado: mais para dentro está o couro cabeludo.
const COURO := 0.93
const LIMITE := 0.99

## [malha do cabelo, ajuste] -> malha ajeitada.
var _malhas: Dictionary = {}


static func serve(ajuste: Dictionary) -> bool:
	return ajuste.get("centro") is Array and ajuste.get("raios") is Array and ajuste.get("plano") is Array


## osso_cabeca: número da cabeça na pele (Skin) desta malha, ou -1. O fio apertado passa a seguir só a cabeça,
## senão a mola dele o balançaria para fora do chapéu.
func aplicar(cabelo: Mesh, ajuste: Dictionary, osso_cabeca: int) -> Mesh:
	if not serve(ajuste) or cabelo.get_surface_count() == 0:
		return cabelo
	var chave := [cabelo, ajuste]
	if not _malhas.has(chave):
		if _malhas.size() >= MALHAS_GUARDADAS:
			_malhas.clear()
		_malhas[chave] = _ajeitar(cabelo, ajuste, osso_cabeca)
	return _malhas[chave]


func _ajeitar(cabelo: Mesh, ajuste: Dictionary, osso_cabeca: int) -> Mesh:
	var centro := _vetor(ajuste["centro"])
	var raios := _vetor(ajuste["raios"])
	var ponto := _vetor(ajuste["plano"][0])
	var normal := _vetor(ajuste["plano"][1]).normalized()
	var tem_acima: bool = ajuste.get("acima") is Array
	var ponto_acima := _vetor(ajuste["acima"][0]) if tem_acima else Vector3.ZERO
	var normal_acima := _vetor(ajuste["acima"][1]).normalized() if tem_acima else Vector3.ZERO
	var tem_some: bool = ajuste.get("some") is Array
	var ponto_some := _vetor(ajuste["some"][0]) if tem_some else Vector3.ZERO
	var normal_some := _vetor(ajuste["some"][1]).normalized() if tem_some else Vector3.ZERO
	var nova := ArrayMesh.new()
	nova.resource_name = cabelo.resource_name
	for s: int in cabelo.get_surface_count():
		var partes := cabelo.surface_get_arrays(s)
		var pontos: PackedVector3Array = partes[Mesh.ARRAY_VERTEX]
		var ossos: PackedInt32Array = partes[Mesh.ARRAY_BONES]
		var pesos: PackedFloat32Array = partes[Mesh.ARRAY_WEIGHTS]
		var por_ponto := ossos.size() / maxi(pontos.size(), 1)
		var sumidos := PackedByteArray()
		sumidos.resize(pontos.size())
		for i: int in pontos.size():
			var p := pontos[i]
			var lado := (p - ponto).dot(normal)
			if tem_acima:
				lado = maxf(lado, (p - ponto_acima).dot(normal_acima))
			if lado <= -CURVA:
				continue
			if tem_some and lado > 0.0 and (p - ponto_some).dot(normal_some) > 0.0:
				sumidos[i] = 1
			var d := ((p - centro) / raios).length()
			if d <= COURO:
				continue
			var perto := COURO + (LIMITE - COURO) * (1.0 - exp(-(d - COURO) / (LIMITE - COURO)))
			var quanto := smoothstep(-CURVA, 0.0, lado)
			pontos[i] = p.lerp(centro + (p - centro) * (perto / d), quanto)
			if quanto > 0.5 and osso_cabeca >= 0 and por_ponto > 0:
				for j: int in por_ponto:
					ossos[i * por_ponto + j] = osso_cabeca
					pesos[i * por_ponto + j] = 1.0 if j == 0 else 0.0
		partes[Mesh.ARRAY_VERTEX] = pontos
		if por_ponto > 0:
			partes[Mesh.ARRAY_BONES] = ossos
			partes[Mesh.ARRAY_WEIGHTS] = pesos
		var indices: PackedInt32Array = partes[Mesh.ARRAY_INDEX]
		var restam := PackedInt32Array()
		for i: int in range(0, indices.size(), 3):
			if sumidos[indices[i]] + sumidos[indices[i + 1]] + sumidos[indices[i + 2]] == 0:
				restam.append(indices[i])
				restam.append(indices[i + 1])
				restam.append(indices[i + 2])
		if restam.is_empty():
			continue
		partes[Mesh.ARRAY_INDEX] = restam
		nova.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, partes, [], {}, cabelo.surface_get_format(s))
		nova.surface_set_material(nova.get_surface_count() - 1, cabelo.surface_get_material(s))
	return nova


static func _vetor(lista: Array) -> Vector3:
	return Vector3(lista[0], lista[1], lista[2])
