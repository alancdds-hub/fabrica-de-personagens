@tool
extends RefCounted
## Formas de corpo e rosto: peso, busto, ombros, queixo... Cada forma empurra os pontos do corpo, e as roupas e o
## cabelo vão junto.
##
## Quanto cada ponto anda vem de ferramentas/blender/formas.py, um .json por peça. Os .vrm não têm forma nenhuma:
## o movimento é somado aqui, só quando a receita pede. Com tudo em zero nenhuma malha é tocada, e o NPC pronto
## não carrega formas (o jogo recebe uma malha comum).
## Que formas existem, com nome e limites, é dado da base (PerfilDeBase.formas).

const PerfilDeBase := preload("perfil_de_base.gd")
const ReceitaNpc := preload("receita_npc.gd")
const Idades := preload("idades.gd")

const VERSAO := 1
const MALHAS_GUARDADAS := 64
## Abaixo disto a forma não aparece e não vale refazer a malha.
const MENOR_VALOR := 0.001


## Um pedaço da peça (uma superfície) numa forma: os pontos que andam e quanto mudam a posição e a normal.
class Movimento:
	extends RefCounted
	var quais: PackedInt32Array
	var posicoes: PackedVector3Array
	var normais: PackedVector3Array


## Na peça lida, a chave da superfície com isto na frente traz as correções dela: {expressão: {forma: Movimento}}.
const CORRECOES := "@"

## Caminho -> {"material|pontos": {forma: Movimento}}, ou {} se a peça não tem ou não serve.
var _lidas: Dictionary[String, Dictionary] = {}
## [malha, valores] -> malha com as formas.
var _malhas: Dictionary = {}


## As formas que valem nesta base, já dentro dos limites e sem as zeradas. Nome que a base não tem é ignorado aqui
## e continua guardado na receita. Criança não usa forma de adulto.
## O valor de cada forma é a soma de três coisas, nesta ordem: o ajuste fino da receita, o que os controles de
## conjunto (o peso) pedem a ela, e o que a idade (jovem, velho) acrescenta; no fim, preso aos limites da forma.
## Sem conjunto e com idade adulta, é só o ajuste fino, como sempre foi.
static func valores_de(receita: ReceitaNpc, perfil: PerfilDeBase) -> Dictionary[String, float]:
	var valores: Dictionary[String, float] = {}
	if receita.e_crianca():
		return valores
	var somas: Dictionary[String, float] = {}
	for nome: String in perfil.formas:
		if receita.formas.has(nome):
			var limites := perfil.limites_da_forma(nome)
			somas[nome] = clampf(receita.formas[nome], limites.x, limites.y)
	for conjunto: String in perfil.conjuntos:
		if not receita.formas.has(conjunto):
			continue
		var limites := perfil.limites_do_conjunto(conjunto)
		var valor := clampf(receita.formas[conjunto], limites.x, limites.y)
		if absf(valor) < MENOR_VALOR:
			continue
		var quanto: Dictionary = perfil.conjuntos[conjunto].get("formas", {})
		for nome: String in perfil.formas:
			if quanto.has(nome):
				somas[nome] = somas.get(nome, 0.0) + valor * float(quanto[nome])
	if not receita.idade.is_empty():
		var idades: Idades = Idades.do_projeto()
		var id := idades.id_de(receita.idade)
		if id != Idades.ADULTO:
			var da_idade := idades.formas_de(id, perfil.sexo)
			for nome: String in perfil.formas:
				if da_idade.has(nome):
					somas[nome] = somas.get(nome, 0.0) + da_idade[nome]
	for nome: String in perfil.formas:
		if not somas.has(nome):
			continue
		var limites := perfil.limites_da_forma(nome)
		var valor := clampf(somas[nome], limites.x, limites.y)
		if absf(valor) >= MENOR_VALOR:
			valores[nome] = valor
	return valores


## Quanto o personagem inteiro é escalado: a altura da receita vezes a da idade, presa aos limites da base. Criança
## e receita sem altura dão 1. Não é forma: não mexe em malha nenhuma.
static func escala_de(receita: ReceitaNpc, perfil: PerfilDeBase) -> float:
	if receita.e_crianca():
		return 1.0
	var escala := receita.altura
	if not receita.idade.is_empty():
		var idades: Idades = Idades.do_projeto()
		escala *= idades.altura_de(idades.id_de(receita.idade))
	var limites := perfil.limites_da_altura()
	return snappedf(clampf(escala, limites.x, limites.y), 0.0001)


## Devolve uma malha nova, ou a própria `malha` se nada nela muda.
func aplicar(malha: Mesh, caminho: String, valores: Dictionary[String, float]) -> Mesh:
	if valores.is_empty() or malha == null:
		return malha
	var peca := _ler(caminho)
	if peca.is_empty():
		return malha
	var chave := [malha, valores]
	if not _malhas.has(chave):
		if _malhas.size() >= MALHAS_GUARDADAS:
			_malhas.clear()
		_malhas[chave] = _deformar(malha, peca, valores, caminho)
	return _malhas[chave]


## Quanto anda um lugar do corpo em repouso, para o item preso ali não entrar no corpo que engordou.
func deslocamento(lugar: Vector3, corpo: Mesh, caminho: String, valores: Dictionary[String, float]) -> Vector3:
	var andou := Vector3.ZERO
	if valores.is_empty() or corpo == null or corpo.get_surface_count() == 0:
		return andou
	var pontos: PackedVector3Array = corpo.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var perto := -1
	var menor := INF
	for i: int in pontos.size():
		var d := pontos[i].distance_squared_to(lugar)
		if d < menor:
			menor = d
			perto = i
	var formas: Dictionary = _ler(caminho).get(_chave(corpo, 0), {})
	for nome: String in valores:
		var movimento: Movimento = formas.get(nome)
		var i := movimento.quais.find(perto) if movimento != null else -1
		if i >= 0:
			andou += movimento.posicoes[i] * valores[nome]
	return andou


static func _chave(malha: Mesh, superficie: int) -> String:
	return "%s|%d" % [malha.surface_get_material(superficie).resource_name, malha.surface_get_array_len(superficie)]


func _ler(caminho: String) -> Dictionary:
	if _lidas.has(caminho):
		return _lidas[caminho]
	var peca := {}
	var dados: Variant = JSON.parse_string(FileAccess.get_file_as_string(caminho)) if FileAccess.file_exists(caminho) else null
	if dados is Dictionary and int(dados.get("versao", 0)) == VERSAO and dados.get("superficies") is Dictionary:
		for chave: String in dados["superficies"]:
			var formas := {}
			for nome: String in dados["superficies"][chave]:
				formas[nome] = _desempacotar(int(dados["superficies"][chave][nome][0]), dados["superficies"][chave][nome][1])
			peca[chave] = formas
			# Quanto uma expressão anda a mais quando a forma está ligada (olho grande que pisca): só o rosto tem.
			var correcoes := {}
			var dela: Dictionary = dados.get("correcoes", {}).get(chave, {})
			for expressao: String in dela:
				correcoes[expressao] = {}
				for nome: String in dela[expressao]:
					correcoes[expressao][nome] = _desempacotar(int(dela[expressao][nome][0]), dela[expressao][nome][1])
			if not correcoes.is_empty():
				peca[CORRECOES + chave] = correcoes
	else:
		push_warning("Sem as formas de %s: rode ferramentas/blender/formas.py copiar" % caminho.get_file().get_basename())
	_lidas[caminho] = peca
	return peca


func _desempacotar(quantos: int, texto: String) -> Movimento:
	var cru := Marshalls.base64_to_raw(texto).decompress(quantos * 28, FileAccess.COMPRESSION_DEFLATE)
	var movimento := Movimento.new()
	movimento.quais = cru.slice(0, quantos * 4).to_int32_array()
	movimento.posicoes = cru.slice(quantos * 4, quantos * 16).to_vector3_array()
	movimento.normais = cru.slice(quantos * 16).to_vector3_array()
	return movimento


func _deformar(malha: Mesh, peca: Dictionary, valores: Dictionary[String, float], caminho: String) -> Mesh:
	var origem := malha as ArrayMesh
	var nova := ArrayMesh.new()
	var mudou := false
	# As expressões do rosto (piscar, boca...) continuam na malha, e andam junto com ela.
	var expressoes := origem.get_blend_shape_count() if origem != null else 0
	if expressoes > 0:
		nova.blend_shape_mode = origem.blend_shape_mode
		for i: int in expressoes:
			nova.add_blend_shape(origem.get_blend_shape_name(i))
	for s: int in malha.get_surface_count():
		var partes := malha.surface_get_arrays(s)
		var alvos: Array[Array] = []
		if expressoes > 0:
			alvos.assign(origem.surface_get_blend_shape_arrays(s))
		var chave := _chave(malha, s)
		if not peca.has(chave):
			push_warning("As formas de %s são de outra versão da peça: rode ferramentas/blender/formas.py copiar" % [
				caminho.get_file().get_basename()])
			return malha
		var movimentos: Dictionary = peca[chave]
		# Cópias: sem o duplicate, mexer nelas mudaria também as de `partes`, que servem de "antes" no rosto.
		var posicoes := (partes[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
		var normais := (partes[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
		var mexidos := {}
		for nome: String in valores:
			var movimento: Movimento = movimentos.get(nome)
			if movimento == null:
				continue
			mudou = true
			var valor := valores[nome]
			var quais := movimento.quais
			var andar := movimento.posicoes
			var girar := movimento.normais
			for i: int in quais.size():
				posicoes[quais[i]] += andar[i] * valor
				normais[quais[i]] += girar[i] * valor
			if expressoes > 0:
				for i: int in quais.size():
					mexidos[quais[i]] = true
		if not mexidos.is_empty() and origem.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_NORMALIZED:
			_levar_expressoes(alvos, mexidos.keys(), partes[Mesh.ARRAY_VERTEX], partes[Mesh.ARRAY_NORMAL], posicoes, normais)
		if expressoes > 0 and peca.has(CORRECOES + chave):
			_corrigir_expressoes(origem, alvos, peca[CORRECOES + chave], valores)
		for i: int in normais.size():
			normais[i] = normais[i].normalized()
		partes[Mesh.ARRAY_VERTEX] = posicoes
		partes[Mesh.ARRAY_NORMAL] = normais
		nova.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, partes, alvos, {}, malha.surface_get_format(s))
		nova.surface_set_material(s, malha.surface_get_material(s))
	if not mudou:
		return malha
	nova.resource_name = malha.resource_name
	return nova


static func _corrigir_expressoes(origem: ArrayMesh, alvos: Array[Array], correcoes: Dictionary, valores: Dictionary[String, float]) -> void:
	for i: int in alvos.size():
		var dela: Dictionary = correcoes.get(str(origem.get_blend_shape_name(i)), {})
		for nome: String in dela:
			if not valores.has(nome):
				continue
			var movimento: Movimento = dela[nome]
			var posicoes: PackedVector3Array = alvos[i][Mesh.ARRAY_VERTEX]
			for k: int in movimento.quais.size():
				posicoes[movimento.quais[k]] += movimento.posicoes[k] * valores[nome]
			alvos[i][Mesh.ARRAY_VERTEX] = posicoes


## No modo NORMALIZED cada expressão guarda o rosto inteiro no fim do movimento, e não a diferença: ela precisa
## andar o mesmo tanto que o rosto parado.
static func _levar_expressoes(alvos: Array[Array], mexidos: Array, antes: PackedVector3Array, normais_antes: PackedVector3Array,
		depois: PackedVector3Array, normais_depois: PackedVector3Array) -> void:
	for alvo: Array in alvos:
		var posicoes: PackedVector3Array = alvo[Mesh.ARRAY_VERTEX]
		var normais: PackedVector3Array = alvo[Mesh.ARRAY_NORMAL]
		for i: int in mexidos:
			posicoes[i] += depois[i] - antes[i]
			normais[i] = (normais[i] + normais_depois[i] - normais_antes[i]).normalized()
		alvo[Mesh.ARRAY_VERTEX] = posicoes
		alvo[Mesh.ARRAY_NORMAL] = normais
