@tool
extends RefCounted
## Acha peça atravessando peça num personagem montado: a pele que fura a calça, a calça que fura a bota, a camisa que fura o
## colete. Olha a malha que está na tela (já sem a pele e o pano escondidos), em poses que dobram o pano, e não precisa de tela.
##
##   var conferencia := ConferenciaDeRoupa.new()
##   var r := conferencia.conferir(personagem, receita, montador)   # o personagem na árvore; ele volta à pose em que estava
##   for a in r.a_ver(): print(a.texto())
##
## Como faz: no corpo sem formas e em repouso (braços abertos), que é onde a roupa foi feita, anota que camada tapa cada
## triângulo. Depois, no corpo da receita e em cada pose, o triângulo que está à vista e tem logo atrás dele a camada que o
## tapava a atravessou. A pele com a roupa rente atrás dela conta sempre. Os vizinhos viram um achado só, com área e altura; o menor que os limites é "lasca", que se anota e
## não vira aviso.
##
## Pano que aparece através de pano da mesma cor também não conta: ninguém vê (as lâminas da armadura que correm uma sobre a outra).
##
## Não vê: cabelo sobre a roupa (ele balança), item na mão ou nas costas, transparência da textura, braço ou mão que entra no
## pano por fora, e pano que já nasce furando outro pano no corpo sem formas (isso se confere ao fazer a peça). É aviso, e nunca impede o NPC de sair (docs/RECEITA_NPC.md, "Conferência de roupa").

const PerfilDeBase := preload("perfil_de_base.gd")
const CatalogoPecas := preload("catalogo_pecas.gd")
const ReceitaNpc := preload("receita_npc.gd")
const Montador := preload("montador.gd")
const Formas := preload("formas.gd")
const Itens := preload("itens.gd")
const Emblemas := preload("emblemas.gd")
const Poses := preload("poses.gd")
const Camadas := preload("camadas.gd")
const Procedencia := preload("procedencia.gd")

## As poses que mais dobram o pano. Fora da pasta de poses da aba: ninguém as escolhe para um NPC.
const PASTA_DE_POSES := "res://addons/fabrica_personagens/conferencia"
## A pose em que o NPC fica no jogo, que também é conferida.
const DA_RECEITA := ""
const PELE := "pele"

## Mancha menor que isto, em cm², ou mais baixa que isto, em mm, é lasca. A pose que pouco se vê no jogo pede mancha maior
## ("lasca_cm2", no arquivo dela).
const AREA_DA_LASCA := 1.5
const ALTURA_DA_LASCA := 1.0
## Até onde se procura, em metros: a camada de cima em repouso, e a que ficou para trás na pose.
const PROCURA_EM_REPOUSO := 0.03
const PROCURA_NA_POSE := 0.04
## Duas faces são da mesma parede do corpo se olham para o mesmo lado (cosseno do ângulo).
const MESMO_LADO := 0.3
## A pele com a roupa rente atrás dela, até esta distância, furou, mesmo onde ninguém a tapava em repouso.
const PELE_RENTE := 0.005
## Mais fundo que isto, sair pelo avesso da própria camada é ter atravessado a mão ou a perna, e não o forro.
const FORRO := 0.006
const PASSO := 0.0002
## Os pontos de cada triângulo que se olham: o meio e perto de cada canto.
const AMOSTRAS: Array[Vector3] = [Vector3(0.334, 0.333, 0.333), Vector3(0.76, 0.12, 0.12), Vector3(0.12, 0.76, 0.12), Vector3(0.12, 0.12, 0.76)]
## A partir de quanto se distingue um pano do outro, pelo tom e pela claridade (0 a 1). A claridade pede mais: a textura já
## traz sombra pintada, e o mesmo aço tem partes claras e escuras.
const TOM_DIFERENTE := 0.09
const CLARIDADE_DIFERENTE := 0.3
## A textura é lida reduzida: vale a cor do pano, e não a do fio.
const LADO_DA_COR := 256
## De onde se olha: em volta, e um pouco de baixo até de cima (graus).
const VOLTAS := 12
const ALTURAS: Array[float] = [-10.0, 15.0, 45.0]
const LONGE := 3.0

enum Papel { PELE, ROUPA, OUTRO }

const LUGARES_NO_AVISO := 3
const LUGARES := {
	"Hips": "quadril", "Spine": "barriga", "Chest": "peito", "UpperChest": "peito", "Neck": "pescoço", "Head": "cabeça",
	"Shoulder": "ombro", "UpperArm": "braço", "LowerArm": "antebraço", "Hand": "mão", "UpperLeg": "coxa", "LowerLeg": "canela",
	"Foot": "pé", "Toes": "ponta do pé",
}


class Achado:
	extends RefCounted
	## Id da pose, ou "" para a da receita.
	var pose := ""
	var nome_da_pose := ""
	## Id da peça que aparece e da que devia tapá-la; "pele" para o corpo.
	var de := ""
	var por := ""
	var nome_de := ""
	var nome_por := ""
	var lugar := ""
	var cm2 := 0.0
	var mm := 0.0
	var lasca := false
	## Um ponto da mancha e de que lado se vê, no espaço do esqueleto, já na pose.
	var centro := Vector3.ZERO
	var rumo := Vector3.BACK

	func quem() -> String:
		return "%s aparece através de %s" % [nome_de, nome_por] if de != por else "%s: uma camada aparece através da outra" % nome_de

	func texto() -> String:
		return "%s, %s (%s): %.1f cm², até %.0f mm para fora" % [quem(), lugar, nome_da_pose, cm2, maxf(mm, 1.0)]


class Resultado:
	extends RefCounted
	## Do maior para o menor, com as lascas.
	var achados: Array[Achado] = []
	var milissegundos := 0

	func a_ver() -> Array[Achado]:
		return achados.filter(func(a: Achado) -> bool: return not a.lasca)

	func lascas() -> int:
		return achados.size() - a_ver().size()

	## Uma linha para cada par de peças, com os lugares e as poses.
	func avisos() -> PackedStringArray:
		var pares := {}
		for a: Achado in a_ver():
			var quem := a.quem()
			if not pares.has(quem):
				pares[quem] = {"cm2": a.cm2, "lugares": {}}
			var lugares: Dictionary = pares[quem]["lugares"]
			if not lugares.has(a.lugar):
				lugares[a.lugar] = {}
			lugares[a.lugar][a.nome_da_pose] = true
		var linhas := PackedStringArray()
		for quem: String in pares:
			var lugares: Dictionary = pares[quem]["lugares"]
			var partes := PackedStringArray()
			for lugar: String in lugares.keys().slice(0, LUGARES_NO_AVISO):
				partes.append("%s (%s)" % [lugar, ", ".join(PackedStringArray(lugares[lugar].keys()))])
			if lugares.size() > LUGARES_NO_AVISO:
				partes.append("e mais %d" % (lugares.size() - LUGARES_NO_AVISO))
			linhas.append("roupa: %s, até %.0f cm²: %s" % [quem, pares[quem]["cm2"], "; ".join(partes)])
		return linhas


## Uma superfície de uma malha, com o que é preciso para dobrá-la com os ossos.
class Parte:
	extends RefCounted
	var pontos: PackedVector3Array
	var ossos: PackedInt32Array
	var pesos: PackedFloat32Array
	## Posição do osso da pele (Skin) -> osso do esqueleto, ou -1.
	var osso_de: PackedInt32Array
	var binds: Array[Transform3D] = []
	var comeco := 0
	var uvs: PackedVector2Array = []
	var material: Material


var _poses := Poses.new([PASTA_DE_POSES])
var _olhares: PackedVector3Array = []

# O personagem de agora: pontos, triângulos (de três em três) e a camada de cada triângulo.
var _partes: Array[Parte] = []
var _pontos: PackedVector3Array = []
var _triangulos: PackedInt32Array = []
var _camada: PackedInt32Array = []
var _parte_de: PackedInt32Array = []
var _soldado: PackedInt32Array = []
## Camada -> o papel e o id da peça dela.
var _papel: PackedInt32Array = []
var _peca: PackedStringArray = []
## (triângulo, amostra, camada que tapa esse ponto em repouso) -> true, e só os triângulos.
var _tapado: Dictionary[Vector3i, bool] = {}
var _de_baixo: Dictionary[int, bool] = {}
var _normais: PackedVector3Array = []
## Textura -> a imagem reduzida, ou null.
var _cores: Dictionary[Texture2D, Image] = {}
var _malha: TriangleMesh


func _init() -> void:
	for altura: float in ALTURAS:
		for i: int in VOLTAS:
			_olhares.append(Vector3.BACK.rotated(Vector3.RIGHT, -deg_to_rad(altura)).rotated(Vector3.UP, TAU * i / VOLTAS))


## As poses em que se confere: a da receita e as de aperto que servem à idade.
func poses_de(receita: ReceitaNpc) -> PackedStringArray:
	var ids := PackedStringArray([DA_RECEITA])
	for p: Dictionary in _poses.lista(receita.e_crianca()):
		ids.append(str(p["id"]))
	return ids


func nome_da_pose(id: String) -> String:
	return "parado" if id == DA_RECEITA else str(_poses.achar(id).get("nome", id)).to_lower()


## Põe o personagem numa das poses de poses_de(). Ele precisa estar na árvore.
func posar(personagem: Node3D, receita: ReceitaNpc, perfil: PerfilDeBase, itens: Itens, id: String) -> void:
	if id == DA_RECEITA:
		(Poses.do_projeto() as Poses).aplicar(personagem, receita, perfil, itens)
	else:
		_poses.aplicar(personagem, receita, perfil, null, id)


## O personagem montado (Montador.montar), na árvore e antes de virar modelo do jogo.
func conferir(personagem: Node3D, receita: ReceitaNpc, montador: Montador) -> Resultado:
	var perfil := montador.catalogo.perfil
	var comeco := Time.get_ticks_msec()
	var r := Resultado.new()
	var esqueleto := personagem.find_child(perfil.nome_esqueleto, true, false) as Skeleton3D
	if esqueleto == null or not esqueleto.is_inside_tree():
		push_warning("ConferenciaDeRoupa: o personagem precisa estar na árvore, com o esqueleto da base.")
		return r
	# Posição, giro e tamanho separados: passar por Transform3D arredonda, e o NPC gravado mudaria.
	var lugares := PackedVector3Array()
	var giros: Array[Quaternion] = []
	var tamanhos := PackedVector3Array()
	for i: int in esqueleto.get_bone_count():
		lugares.append(esqueleto.get_bone_pose_position(i))
		giros.append(esqueleto.get_bone_pose_rotation(i))
		tamanhos.append(esqueleto.get_bone_pose_scale(i))
	var pose_de_antes: Variant = personagem.get_meta(&"pose") if personagem.has_meta(&"pose") else null

	_ler(esqueleto, perfil)
	_ver_em_repouso(esqueleto, receita, montador)
	if _papel.has(Papel.ROUPA):
		for id: String in poses_de(receita):
			esqueleto.reset_bone_poses()
			for i: int in giros.size():  # Os dedos que seguram item vêm do montador.
				esqueleto.set_bone_pose_rotation(i, giros[i])
			posar(personagem, receita, perfil, montador.itens, id)
			_dobrar(esqueleto)
			r.achados.append_array(_procurar(esqueleto, id))
	for a: Achado in r.achados:
		a.nome_de = _nome(montador.catalogo, a.de)
		a.nome_por = _nome(montador.catalogo, a.por)
	r.achados.sort_custom(func(a: Achado, b: Achado) -> bool: return a.cm2 > b.cm2)

	for i: int in giros.size():
		esqueleto.set_bone_pose_position(i, lugares[i])
		esqueleto.set_bone_pose_rotation(i, giros[i])
		esqueleto.set_bone_pose_scale(i, tamanhos[i])
	esqueleto.force_update_all_bone_transforms()
	personagem.set_meta(&"pose", pose_de_antes)  # null tira a marca
	_esquecer()
	r.milissegundos = Time.get_ticks_msec() - comeco
	return r


## O que tapa o quê, no corpo sem formas. Montar esse corpo não pode mudar o que o montador diz do personagem de verdade.
func _ver_em_repouso(esqueleto: Skeleton3D, receita: ReceitaNpc, montador: Montador) -> void:
	esqueleto.reset_bone_poses()
	var no_corpo := _partes
	var liso: Node3D = null
	if not Formas.valores_de(receita, montador.catalogo.perfil).is_empty():
		var sem_formas: ReceitaNpc = ReceitaNpc.de_dicionario(receita.para_dicionario())
		sem_formas.formas.clear()
		sem_formas.idade = ""
		sem_formas.decalques = []
		var avisos := montador.avisos.duplicate()
		var mover := montador.mover_ponto
		liso = montador.montar(sem_formas)
		montador.avisos = avisos
		montador.mover_ponto = mover
	if liso != null:
		var pontos_por_parte := _partes.map(func(p: Parte) -> int: return p.pontos.size())
		var triangulos := _triangulos.duplicate()
		_ler(liso.find_child(montador.catalogo.perfil.nome_esqueleto, true, false) as Skeleton3D, montador.catalogo.perfil)
		if _triangulos != triangulos or _partes.map(func(p: Parte) -> int: return p.pontos.size()) != pontos_por_parte:
			# Não é a mesma malha: vale o repouso do próprio personagem.
			_ler(esqueleto, montador.catalogo.perfil)
			no_corpo = _partes
	_dobrar(esqueleto)
	_soldar_e_separar()
	_ver_quem_tapa()
	_partes = no_corpo
	if liso != null:
		liso.free()


static func _nome(catalogo: CatalogoPecas, id: String) -> String:
	var peca := catalogo.peca(id)
	return "%s (%s)" % [peca.rotulo, id] if peca != null and not peca.rotulo.is_empty() else id


func _esquecer() -> void:
	_partes = []
	_pontos.clear()
	_triangulos.clear()
	_camada.clear()
	_parte_de.clear()
	_cores.clear()
	_soldado.clear()
	_papel.clear()
	_peca.clear()
	_tapado.clear()
	_de_baixo.clear()
	_normais.clear()
	_malha = null


# --- A malha ---

func _ler(esqueleto: Skeleton3D, perfil: PerfilDeBase) -> void:
	_esquecer()
	for no: Node in esqueleto.get_children():
		var malha := no as MeshInstance3D
		# O emblema é um remendo da própria roupa, colado nela.
		if malha == null or malha.mesh == null or malha.skin == null or no.name == Emblemas.NOME_DO_NO:
			continue
		var encaixe := str(malha.get_meta(Camadas.META_ENCAIXE, ""))
		var papel := Papel.ROUPA
		if encaixe.is_empty():
			# O corpo do VRoid traz o rosto junto, com as formas da expressão.
			papel = Papel.OUTRO if malha.mesh is ArrayMesh and malha.mesh.get_blend_shape_count() > 0 else Papel.PELE
		elif encaixe in [perfil.encaixe_do_cabelo, perfil.encaixe_do_rosto, perfil.encaixe_dos_olhos]:
			papel = Papel.OUTRO
		var origem := Procedencia.de(malha)
		var peca := PELE if papel == Papel.PELE else str(origem[0]["peca"]) if not origem.is_empty() else encaixe
		for s: int in malha.mesh.get_surface_count():
			_ler_superficie(esqueleto, malha, s, papel, peca)


func _ler_superficie(esqueleto: Skeleton3D, malha: MeshInstance3D, s: int, papel: Papel, peca: String) -> void:
	var listas := malha.mesh.surface_get_arrays(s)
	if listas[Mesh.ARRAY_BONES] == null or listas[Mesh.ARRAY_INDEX] == null:
		return
	var parte := Parte.new()
	parte.pontos = listas[Mesh.ARRAY_VERTEX]
	parte.ossos = PackedInt32Array(listas[Mesh.ARRAY_BONES])
	parte.pesos = PackedFloat32Array(listas[Mesh.ARRAY_WEIGHTS])
	parte.comeco = _pontos.size()
	if listas[Mesh.ARRAY_TEX_UV] != null:
		parte.uvs = listas[Mesh.ARRAY_TEX_UV]
	parte.material = malha.get_active_material(s)
	for k: int in malha.skin.get_bind_count():
		var nome := str(malha.skin.get_bind_name(k))
		parte.osso_de.append(esqueleto.find_bone(nome) if not nome.is_empty() else malha.skin.get_bind_bone(k))
		parte.binds.append(malha.skin.get_bind_pose(k))
	_partes.append(parte)
	_pontos.append_array(parte.pontos)
	# Uma camada por superfície, por enquanto: _soldar_e_separar() a divide nos pedaços soltos.
	var camada := _papel.size()
	_papel.append(papel)
	_peca.append(peca)
	var indices: PackedInt32Array = listas[Mesh.ARRAY_INDEX]
	for i: int in indices:
		_triangulos.append(parte.comeco + i)
	for i: int in indices.size() / 3:
		_camada.append(camada)
		_parte_de.append(_partes.size() - 1)


## Leva os pontos para onde os ossos estão agora, no espaço do esqueleto, e refaz as faces.
func _dobrar(esqueleto: Skeleton3D) -> void:
	esqueleto.force_update_all_bone_transforms()
	for parte: Parte in _partes:
		var mover: Array[Transform3D] = []
		for k: int in parte.binds.size():
			mover.append(esqueleto.get_bone_global_pose(parte.osso_de[k]) * parte.binds[k] if parte.osso_de[k] >= 0 else Transform3D.IDENTITY)
		var por_ponto := parte.ossos.size() / parte.pontos.size()
		for v: int in parte.pontos.size():
			var de := parte.pontos[v]
			var posto := Vector3.ZERO
			for j: int in range(v * por_ponto, v * por_ponto + por_ponto):
				if parte.pesos[j] > 0.0:
					posto += (mover[parte.ossos[j]] * de) * parte.pesos[j]
			_pontos[parte.comeco + v] = posto
	var faces := PackedVector3Array()
	faces.resize(_triangulos.size())
	for i: int in _triangulos.size():
		faces[i] = _pontos[_triangulos[i]]
	_normais.resize(_camada.size())
	for t: int in _camada.size():
		# A frente do triângulo, no Godot, é a do sentido do relógio.
		_normais[t] = (faces[t * 3 + 2] - faces[t * 3]).cross(faces[t * 3 + 1] - faces[t * 3]).normalized()
	_malha = TriangleMesh.new()
	_malha.create_from_faces(faces)


## Junta os pontos repetidos nas costuras da textura e dá uma camada a cada pedaço solto de cada superfície: a camisa e o
## colete da mesma peça são camadas diferentes.
func _soldar_e_separar() -> void:
	_soldado.resize(_pontos.size())
	var pai := PackedInt32Array()
	pai.resize(_pontos.size())
	for parte: Parte in _partes:
		var vistos: Dictionary[Vector3i, int] = {}
		for v: int in range(parte.comeco, parte.comeco + parte.pontos.size()):
			var onde := Vector3i((_pontos[v] * 20000.0).round())
			if not vistos.has(onde):
				vistos[onde] = v
			_soldado[v] = vistos[onde]
			pai[v] = v
	for t: int in _camada.size():
		var a := _raiz(pai, _soldado[_triangulos[t * 3]])
		for k: int in [1, 2]:
			pai[_raiz(pai, _soldado[_triangulos[t * 3 + k]])] = a
	var novas: Dictionary[int, int] = {}
	var papel := PackedInt32Array()
	var peca := PackedStringArray()
	for t: int in _camada.size():
		var raiz := _raiz(pai, _soldado[_triangulos[t * 3]])
		if not novas.has(raiz):
			novas[raiz] = papel.size()
			papel.append(_papel[_camada[t]])
			peca.append(_peca[_camada[t]])
		_camada[t] = novas[raiz]
	_papel = papel
	_peca = peca


static func _raiz(pai: PackedInt32Array, i: int) -> int:
	while pai[i] != i:
		i = pai[i]
	return i


# --- As contas ---

func _amostra(t: int, i: int) -> Vector3:
	return _pontos[_triangulos[t * 3]] * AMOSTRAS[i].x + _pontos[_triangulos[t * 3 + 1]] * AMOSTRAS[i].y + _pontos[_triangulos[t * 3 + 2]] * AMOSTRAS[i].z


func _ver_quem_tapa() -> void:
	for t: int in _camada.size():
		if _papel[_camada[t]] == Papel.OUTRO:
			continue
		var n := _normais[t]
		for i: int in AMOSTRAS.size():
			var de := _amostra(t, i)
			var ate := de + n * PROCURA_EM_REPOUSO
			de += n * PASSO
			for passo: int in 6:
				var achou := _malha.intersect_segment(de, ate)
				if achou.is_empty():
					break
				var outro: int = achou["face_index"]
				if _papel[_camada[outro]] == Papel.ROUPA and _camada[outro] != _camada[t] and _normais[outro].dot(n) > MESMO_LADO:
					_tapado[Vector3i(t, i, _camada[outro])] = true
					_de_baixo[t] = true
				de = achou["position"] + n * PASSO


func _procurar(esqueleto: Skeleton3D, pose: String) -> Array[Achado]:
	# Triângulo furado -> [camada que devia tapar, altura, que parte dele aparece, um ponto que aparece, de onde se vê].
	var furados: Dictionary[int, Array] = {}
	for t: int in _camada.size():
		if not _de_baixo.has(t) and _papel[_camada[t]] != Papel.PELE:
			continue
		for i: int in AMOSTRAS.size():
			var ponto := _amostra(t, i)
			var atras := _o_que_ficou_atras(t, i)
			if atras.is_empty() or not _se_distingue(t, atras[2]):
				continue
			var olhar := _visto_de(ponto, _normais[t])
			if olhar == Vector3.ZERO:
				continue
			if not furados.has(t):
				furados[t] = [atras[0], 0.0, 0.0, ponto, olhar]
			furados[t][1] = maxf(furados[t][1], atras[1])
			furados[t][2] += 1.0 / AMOSTRAS.size()
	var achados: Array[Achado] = []
	for mancha: Array in _manchas(furados):
		achados.append(_achado(esqueleto, pose, mancha, furados))
	return achados


## A camada que devia estar por cima deste triângulo e está logo atrás desta amostra dele, a quantos metros e em que triângulo. [] se não há.
func _o_que_ficou_atras(t: int, i: int) -> Array:
	var n := _normais[t]
	var meio := _amostra(t, i)
	var de := meio - n * PASSO
	var ate := meio - n * PROCURA_NA_POSE
	for passo: int in 8:
		var achou := _malha.intersect_segment(de, ate)
		if achou.is_empty():
			return []
		var outro: int = achou["face_index"]
		var lado := _normais[outro].dot(n)
		var fundo: float = meio.distance_to(achou["position"])
		var rente := fundo < PELE_RENTE and _papel[_camada[t]] == Papel.PELE and _papel[_camada[outro]] == Papel.ROUPA
		if lado > MESMO_LADO and (rente or _tapado.has(Vector3i(t, i, _camada[outro]))):
			return [_camada[outro], fundo, outro]
		if lado < -MESMO_LADO and _camada[outro] == _camada[t] and fundo > FORRO:
			return []
		de = achou["position"] - n * PASSO
	return []


## De onde alguém de fora vê melhor este ponto, ou Vector3.ZERO se ninguém o vê.
func _visto_de(ponto: Vector3, n: Vector3) -> Vector3:
	var melhor := Vector3.ZERO
	var frente := MESMO_LADO
	for olhar: Vector3 in _olhares:
		if olhar.dot(n) > frente and _malha.intersect_segment(ponto + n * PASSO, ponto + olhar * LONGE).is_empty():
			melhor = olhar
			frente = olhar.dot(n)
	return melhor


## A pele sempre se distingue da roupa; pano com pano, só se as cores são diferentes (ou se não dá para saber).
func _se_distingue(t: int, outro: int) -> bool:
	if _papel[_camada[t]] == Papel.PELE:
		return true
	var a: Variant = _cor(t)
	var b: Variant = _cor(outro)
	if a == null or b == null:
		return true
	var claridade: float = (a.r + a.g + a.b - b.r - b.g - b.b) / 3.0
	var tom := Vector3(a.r - b.r - claridade, a.g - b.g - claridade, a.b - b.b - claridade)
	return tom.length() > TOM_DIFERENTE or absf(claridade) > CLARIDADE_DIFERENTE


## A cor no meio do triângulo, ou null se o material não a diz.
func _cor(t: int) -> Variant:
	var parte := _partes[_parte_de[t]]
	var material := parte.material as ShaderMaterial
	var textura := material.get_shader_parameter(&"_MainTex") as Texture2D if material != null else null
	if textura == null or parte.uvs.is_empty():
		return null
	if not _cores.has(textura):
		var imagem := textura.get_image()
		if imagem != null:
			# Sem tela, o Godot devolve a imagem da própria textura: mexer nela mudaria o NPC que vai ser gravado.
			imagem = imagem.duplicate() as Image
		if imagem != null and (not imagem.is_compressed() or imagem.decompress() == OK):
			imagem.resize(LADO_DA_COR, LADO_DA_COR, Image.INTERPOLATE_BILINEAR)
		else:
			imagem = null
		_cores[textura] = imagem
	if _cores[textura] == null:
		return null
	var uv := Vector2.ZERO
	for k: int in 3:
		uv += parte.uvs[_triangulos[t * 3 + k] - parte.comeco] / 3.0
	var cor := _cores[textura].get_pixel(posmod(floori(uv.x * LADO_DA_COR), LADO_DA_COR), posmod(floori(uv.y * LADO_DA_COR), LADO_DA_COR))
	var tinta: Variant = material.get_shader_parameter(&"_Color")
	return cor * tinta if tinta is Color else cor


## Os triângulos furados que se encostam, da mesma camada e pela mesma camada.
func _manchas(furados: Dictionary[int, Array]) -> Array[Array]:
	var no_ponto: Dictionary[int, Array] = {}
	for t: int in furados:
		for k: int in 3:
			var v := _soldado[_triangulos[t * 3 + k]]
			if not no_ponto.has(v):
				no_ponto[v] = []
			no_ponto[v].append(t)
	var manchas: Array[Array] = []
	var vistos: Dictionary[int, bool] = {}
	for primeiro: int in furados:
		if vistos.has(primeiro):
			continue
		vistos[primeiro] = true
		var mancha: Array[int] = [primeiro]
		var i := 0
		while i < mancha.size():
			for k: int in 3:
				for vizinho: int in no_ponto[_soldado[_triangulos[mancha[i] * 3 + k]]]:
					if not vistos.has(vizinho) and furados[vizinho][0] == furados[primeiro][0]:
						vistos[vizinho] = true
						mancha.append(vizinho)
			i += 1
		manchas.append(mancha)
	return manchas


func _achado(esqueleto: Skeleton3D, pose: String, mancha: Array, furados: Dictionary[int, Array]) -> Achado:
	var a := Achado.new()
	a.pose = pose
	a.nome_da_pose = nome_da_pose(pose)
	a.de = _peca[_camada[mancha[0]]]
	a.por = _peca[furados[mancha[0]][0]]
	var area := 0.0
	var maior := 0.0
	for t: int in mancha:
		var p := _pontos[_triangulos[t * 3]]
		var dela := (_pontos[_triangulos[t * 3 + 1]] - p).cross(_pontos[_triangulos[t * 3 + 2]] - p).length() * 0.5 * float(furados[t][2])
		area += dela
		a.mm = maxf(a.mm, float(furados[t][1]) * 1000.0)
		if dela > maior:
			maior = dela
			a.centro = furados[t][3]
			a.rumo = furados[t][4]
			a.lugar = _lugar(esqueleto, _triangulos[t * 3], _normais[t])
	a.cm2 = area * 10000.0
	a.lasca = a.cm2 < float(_poses.achar(pose).get("lasca_cm2", AREA_DA_LASCA)) or a.mm < ALTURA_DA_LASCA
	return a


## "coxa esquerda", "peito, de costas"...: pelo osso que mais puxa o ponto.
func _lugar(esqueleto: Skeleton3D, ponto: int, n: Vector3) -> String:
	for parte: Parte in _partes:
		var v := ponto - parte.comeco
		if v < 0 or v >= parte.pontos.size():
			continue
		var por_ponto := parte.ossos.size() / parte.pontos.size()
		var maior := v * por_ponto
		for j: int in range(maior, maior + por_ponto):
			if parte.pesos[j] > parte.pesos[maior]:
				maior = j
		var osso := parte.osso_de[parte.ossos[maior]]
		# Osso de pano ou de busto: vale o primeiro pai que tem nome de lugar.
		while osso >= 0:
			var nome := esqueleto.get_bone_name(osso)
			var lado := " do lado esquerdo" if nome.begins_with("Left") else " do lado direito" if nome.begins_with("Right") else ""
			var lugar: String = LUGARES.get(nome.trim_prefix("Left").trim_prefix("Right"), "")
			if not lugar.is_empty():
				return lugar + lado + (", atrás" if n.z < -0.5 else "")
			osso = esqueleto.get_bone_parent(osso)
	return "corpo"
