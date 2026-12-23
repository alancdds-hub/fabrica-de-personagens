@tool
extends RefCounted
## Tira da malha do corpo a pele que a roupa vestida tapa, para ela não atravessar o tecido.
##
## As máscaras vêm de ferramentas/blender/mascaras.py. Cada uma diz, para cada ponto de pele, em quais
## de 64 direções a peça o tapa. Juntando as peças com OU, uma completa a outra (blusa + saia), e some
## a face que ficou tapada por todos os lados. Calçado de salto também muda a pele de lugar: arqueia o
## pé, como no VRoid.

const VERSAO := 1
const TAPADO := -1  # Os 64 bits ligados.
const MALHAS_GUARDADAS := 64


class Mascara:
	extends RefCounted
	var tapado: PackedInt64Array
	var movidos: PackedInt32Array
	var posicoes: PackedFloat32Array
	var normais: PackedFloat32Array


## Caminho -> máscara lida, ou null se a peça não tem (cabelo) ou se o arquivo não serve.
var _lidas: Dictionary[String, Mascara] = {}
## [malha do corpo, caminhos] -> malha sem a pele escondida.
var _malhas: Dictionary = {}


## Devolve uma malha nova, ou a própria `corpo` se nenhuma peça esconde pele.
func aplicar(corpo: Mesh, caminhos: Array[String]) -> Mesh:
	var usadas: Array[Mascara] = []
	var chave: Array = [corpo]
	for caminho: String in caminhos:
		var mascara := _ler(caminho)
		if mascara == null:
			continue
		if mascara.tapado.size() != corpo.surface_get_array_len(0):
			push_warning("%s é de outro corpo: rode ferramentas/blender/mascaras.py --refazer" % caminho)
			continue
		usadas.append(mascara)
		chave.append(caminho)
	if usadas.is_empty():
		return corpo
	if not _malhas.has(chave):
		if _malhas.size() >= MALHAS_GUARDADAS:
			_malhas.clear()
		_malhas[chave] = _recortar(corpo, usadas)
	return _malhas[chave]


func _ler(caminho: String) -> Mascara:
	if _lidas.has(caminho):
		return _lidas[caminho]
	var mascara: Mascara = null
	if FileAccess.file_exists(caminho):
		var dados: Variant = JSON.parse_string(FileAccess.get_file_as_string(caminho))
		if dados is Dictionary and int(dados.get("versao", 0)) == VERSAO:
			mascara = Mascara.new()
			mascara.tapado = Marshalls.base64_to_raw(dados["tapado"]).to_int64_array()
			mascara.movidos = Marshalls.base64_to_raw(dados["movidos"]).to_int32_array()
			mascara.posicoes = Marshalls.base64_to_raw(dados["posicoes"]).to_float32_array()
			mascara.normais = Marshalls.base64_to_raw(dados["normais"]).to_float32_array()
		else:
			push_warning("Máscara ilegível ou de outra versão: %s (rode mascaras.py --refazer)" % caminho)
	_lidas[caminho] = mascara
	return mascara


func _recortar(corpo: Mesh, mascaras: Array[Mascara]) -> Mesh:
	var partes := corpo.surface_get_arrays(0)
	var pontos: PackedVector3Array = partes[Mesh.ARRAY_VERTEX]
	var normais: PackedVector3Array = partes[Mesh.ARRAY_NORMAL]
	var tapado := mascaras[0].tapado.duplicate()
	for m: int in mascaras.size():
		var mascara := mascaras[m]
		if m > 0:
			for i: int in tapado.size():
				tapado[i] |= mascara.tapado[i]
		for i: int in mascara.movidos.size():
			var ponto := mascara.movidos[i]
			pontos[ponto] = _vetor(mascara.posicoes, i)
			normais[ponto] = _vetor(mascara.normais, i)
	partes[Mesh.ARRAY_VERTEX] = pontos
	partes[Mesh.ARRAY_NORMAL] = normais

	var indices: PackedInt32Array = partes[Mesh.ARRAY_INDEX]
	var restam := PackedInt32Array()
	for i: int in range(0, indices.size(), 3):
		if (tapado[indices[i]] & tapado[indices[i + 1]] & tapado[indices[i + 2]]) != TAPADO:
			restam.append(indices[i])
			restam.append(indices[i + 1])
			restam.append(indices[i + 2])
	var malha := ArrayMesh.new()
	if restam.is_empty():
		return malha
	partes[Mesh.ARRAY_INDEX] = restam
	var origem := corpo as ArrayMesh
	var formas: Array[Array] = []
	if origem != null and origem.get_blend_shape_count() > 0:
		malha.blend_shape_mode = origem.blend_shape_mode
		for i: int in origem.get_blend_shape_count():
			malha.add_blend_shape(origem.get_blend_shape_name(i))
		formas.assign(origem.surface_get_blend_shape_arrays(0))
	malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, partes, formas, {}, corpo.surface_get_format(0))
	malha.surface_set_material(0, corpo.surface_get_material(0))
	malha.resource_name = corpo.resource_name
	return malha


func _vetor(numeros: PackedFloat32Array, i: int) -> Vector3:
	return Vector3(numeros[i * 3], numeros[i * 3 + 1], numeros[i * 3 + 2])
