@tool
extends RefCounted
## Poses de retrato e de parado: braços abaixados e naturais, cabeça e costas com jeito (tímido, firme, cansado...), mãos
## segurando o item que a receita pede. A prévia da aba, as fotos e o retrato automático usam estas poses, e não mais o T.
##
## Cada pose é dado (poses/*.poses.json, as do plugin e as do projeto). Em "ossos", cada osso tem três ângulos em graus,
## no jeito de sempre do plugin: giro nos eixos do osso pai em repouso (x para a esquerda do personagem, y para cima, z
## para a frente), somado ao que o pai já girou. Um nome com "*" na frente vale para os dois lados (o direito é o
## espelho do esquerdo): "*UpperArm": [-6, 0, -76] abaixa os dois braços. Ângulo, nunca posição: serve ao corpo de
## adulto e ao de criança, e a qualquer altura ou peso.
##
## Os pés ficam planos e no chão (o corpo desce o que as pernas abertas subiram) e o salto da peça continua valendo.
## Braço que segura item (espada, cajado, lanterna) é resolvido a partir do item; se o corpo é largo (formas, peso), os
## braços se afastam o suficiente para não atravessá-lo. Formato em docs/RECEITA_NPC.md.

const Configuracao := preload("configuracao.gd")
const Dados := preload("dados.gd")
const PerfilDeBase := preload("perfil_de_base.gd")
const ReceitaNpc := preload("receita_npc.gd")
const Itens := preload("itens.gd")

const EXTENSAO := ".poses.json"
const NATURAL := "natural"
## Sem pose na receita, o NPC fica nesta.
const PADRAO := NATURAL
## Os ossos que uma pose pode ter mexido: voltam ao repouso antes de pôr a pose seguinte. Dedos e olhos ficam de fora.
const OSSOS_DA_POSE: Array[String] = ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head",
	"Shoulder", "UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot", "Toes"]
const LADOS: Array[String] = ["Left", "Right"]
const DEDOS: Array[String] = ["Thumb", "Index", "Middle", "Ring", "Little"]
## Braço com item de mão: quanto o braço se afasta do corpo (graus abaixo da horizontal) e para onde vai o antebraço.
const BRACO_COM_ITEM := 74.0
const RUMO_DO_ANTEBRACO := Vector3(-0.2, 0.35, 0.91)
## Quanto de um osso do braço pode entrar no corpo antes de se afastar mais, em metros.
const TOLERANCIA := 0.004
## O braço de adulto, do ombro ao cotovelo, em metros: os raios que se medem são os dele.
const COMPRIMENTO_DO_BRACO := 0.22
const AFASTAR_PASSO := 3.0
const AFASTAR_MAXIMO := 24.0

static var _do_projeto: RefCounted

## id -> a pose, como está no arquivo.
var poses: Dictionary[String, Dictionary] = {}
## Arquivos que não deu para ler.
var erros: PackedStringArray = []


## Com o mesmo id, vale a pose da pasta do projeto.
func _init(pastas: Array[String] = [Configuracao.PASTA_POSES_DO_PLUGIN, Configuracao.pasta_poses()]) -> void:
	for pasta: String in pastas:
		if not DirAccess.dir_exists_absolute(pasta):
			continue
		for arquivo: String in DirAccess.get_files_at(pasta):
			if arquivo.ends_with(EXTENSAO):
				_ler_arquivo(pasta.path_join(arquivo))


## As do plugin e do projeto, lidas uma vez. "de_novo" relê os arquivos.
static func do_projeto(de_novo: bool = false) -> RefCounted:
	if _do_projeto == null or de_novo:
		_do_projeto = new()
	return _do_projeto


func _ler_arquivo(caminho: String) -> void:
	var lido := Dados.de_texto(FileAccess.get_file_as_string(caminho))
	var d: Dictionary = lido["dados"] if lido["dados"] != null else {}
	if not d.get("poses") is Array:
		erros.append("%s: esperava {\"poses\": [...]} %s" % [caminho.get_file(), lido["erro"]])
		return
	for p: Variant in d["poses"]:
		if not p is Dictionary or not Dados.id_simples(str(p.get("id", "")), 2, 24):
			erros.append("%s: pose sem id válido" % caminho.get_file())
			continue
		if not p.get("ossos", {}) is Dictionary:
			erros.append("%s: %s: esperava \"ossos\" com os três ângulos de cada osso" % [caminho.get_file(), p["id"]])
			continue
		poses[str(p["id"])] = Dados.arrumar(p)


## As poses na ordem da tela. Para criança, só as que servem a ela.
func lista(para_crianca: bool = false) -> Array[Dictionary]:
	var saida: Array[Dictionary] = []
	for id: String in poses:
		if not para_crianca or serve_a_crianca(id):
			saida.append(poses[id])
	saida.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("ordem", 100)) < int(b.get("ordem", 100)) if a.get("ordem") != b.get("ordem") else str(a["id"]) < str(b["id"]))
	return saida


func achar(id: String) -> Dictionary:
	return poses.get(id, {})


func conhece(id: String) -> bool:
	return poses.has(id)


## Criança usa as poses comuns de criança: todas, menos as que o arquivo marca com "crianca": false.
func serve_a_crianca(id: String) -> bool:
	return poses.has(id) and poses[id].get("crianca", true) != false


func nome_de(id: String, sexo: String) -> String:
	var p := achar(id)
	return str(p.get("nome_f", p.get("nome", id))) if sexo == "f" else str(p.get("nome", id))


## A pose que vale para a receita: a dela, ou a padrão se ela não diz, ninguém a conhece ou criança não a usa.
func id_de(receita: ReceitaNpc) -> String:
	if conhece(receita.pose) and (not receita.e_crianca() or serve_a_crianca(receita.pose)):
		return receita.pose
	return PADRAO if conhece(PADRAO) else ""


## Põe a pose da receita (ou `id`, se vier) no personagem montado. Os itens de mão da receita pedem braços próprios.
## Devolve o que fez: {"pose", "afastou": graus a mais nos braços para não atravessar o corpo}. O personagem precisa estar na
## árvore: fora dela o Godot não atualiza as posições dos ossos, e o pé e os braços não podem ser conferidos.
func aplicar(personagem: Node3D, receita: ReceitaNpc, perfil: PerfilDeBase, itens: Itens, id: String = "") -> Dictionary:
	var esqueleto := personagem.find_child(perfil.nome_esqueleto, true, false) as Skeleton3D
	if esqueleto == null:
		return {}
	if not esqueleto.is_inside_tree():
		push_warning("Poses.aplicar: ponha o personagem na árvore antes de posar (os ossos só se atualizam lá).")
	var escolhida := id if not id.is_empty() else id_de(receita)
	var pose := achar(escolhida)
	var afastou := 0.0
	liberar_ossos(esqueleto)
	var mostrados: Dictionary = itens.mostrados(receita, perfil) if itens != null else {}
	for passo: int in int(AFASTAR_MAXIMO / AFASTAR_PASSO) + 1:
		liberar_ossos(esqueleto)
		_pose_nos_ossos(esqueleto, pose, afastou)
		_curvar_dedos(esqueleto, perfil, pose, mostrados, itens)
		_bracos_com_item(esqueleto, perfil, pose, mostrados, itens, afastou)
		_pes_no_chao(esqueleto)
		# O corpo largo (formas, peso) pede mais folga; no corpo de sempre isto nem é medido.
		if receita.formas.is_empty() and receita.idade != "velho" and not receita.e_crianca() and mostrados.is_empty():
			break
		if folga_dos_bracos(personagem, esqueleto, perfil) >= -TOLERANCIA or afastou >= AFASTAR_MAXIMO:
			break
		afastou += AFASTAR_PASSO
	personagem.set_meta(&"pose", escolhida)
	return {"pose": escolhida, "afastou": afastou}


## Volta os ossos da pose ao repouso (o T), sem mexer nos dedos que seguram item nem nos olhos.
static func liberar_ossos(esqueleto: Skeleton3D) -> void:
	for i: int in esqueleto.get_bone_count():
		var nome := esqueleto.get_bone_name(i)
		for base: String in OSSOS_DA_POSE:
			if nome == base or nome == "Left" + base or nome == "Right" + base:
				esqueleto.reset_bone_pose(i)


## Giro em graus nos eixos do osso pai em repouso.
static func girar(esqueleto: Skeleton3D, osso: String, graus: Vector3) -> void:
	var i := esqueleto.find_bone(osso)
	if i < 0:
		return
	var giro := Quaternion.from_euler(graus * (PI / 180.0))
	var pai := esqueleto.get_bone_parent(i)
	var base := esqueleto.get_bone_global_rest(pai).basis.get_rotation_quaternion() if pai >= 0 else Quaternion()
	esqueleto.set_bone_pose_rotation(i, base.inverse() * giro * base * esqueleto.get_bone_rest(i).basis.get_rotation_quaternion())


## Giro absoluto: o osso termina com esta orientação nos eixos do personagem, qualquer que seja a do pai.
static func girar_no_mundo(esqueleto: Skeleton3D, osso: String, giro: Quaternion) -> void:
	var i := esqueleto.find_bone(osso)
	if i < 0:
		return
	var pai := esqueleto.get_bone_global_pose(esqueleto.get_bone_parent(i)).basis.get_rotation_quaternion()
	esqueleto.set_bone_pose_rotation(i, pai.inverse() * giro * esqueleto.get_bone_global_rest(i).basis.get_rotation_quaternion())


## Os três ângulos do osso na pose, ou null. Nome com "*" é dos dois lados; o direito é o espelho do esquerdo.
static func _angulos(pose: Dictionary, osso: String) -> Variant:
	var ossos: Dictionary = pose.get("ossos", {})
	if ossos.has(osso):
		return _vetor(ossos[osso])
	for lado: String in LADOS:
		if osso.begins_with(lado) and ossos.has("*" + osso.trim_prefix(lado)):
			var v := _vetor(ossos["*" + osso.trim_prefix(lado)])
			return v if lado == "Left" else Vector3(v.x, -v.y, -v.z)
	return null


static func _vetor(lista: Variant) -> Vector3:
	return Vector3(float(lista[0]), float(lista[1]), float(lista[2])) if lista is Array and lista.size() == 3 else Vector3.ZERO


func _pose_nos_ossos(esqueleto: Skeleton3D, pose: Dictionary, afastar: float) -> void:
	for i: int in esqueleto.get_bone_count():
		var nome := esqueleto.get_bone_name(i)
		var angulos: Variant = _angulos(pose, nome)
		if angulos == null:
			continue
		var v: Vector3 = angulos
		# Mais folga: o braço se abre um pouco mais (o giro em z é o que o afasta do corpo).
		if afastar > 0.0 and nome.ends_with("UpperArm"):
			v.z += afastar if nome.begins_with("Left") else -afastar
		girar(esqueleto, nome, v)


## A mão vazia fica um pouco fechada, como a de quem está parado. A que segura item já foi fechada pelo montador.
func _curvar_dedos(esqueleto: Skeleton3D, perfil: PerfilDeBase, pose: Dictionary, mostrados: Dictionary, itens: Itens) -> void:
	var quanto := float(pose.get("dedos", 0.3))
	for lado: String in LADOS:
		var ponto := "mao_direita" if lado == "Right" else "mao_esquerda"
		if _item_na_mao(mostrados, itens, ponto).get("segurar", true) and not _item_na_mao(mostrados, itens, ponto).is_empty() \
				and not _item_na_mao(mostrados, itens, ponto).has("ponto_no_lugar_de"):
			continue
		var dedos: Dictionary = perfil.dedos_ao_segurar.get(ponto, {})
		for osso: String in dedos:
			var i := esqueleto.find_bone(osso)
			if i < 0:
				continue
			var giro := Quaternion.from_euler(dedos[osso] * quanto * (PI / 180.0))
			var pai := esqueleto.get_bone_global_rest(esqueleto.get_bone_parent(i)).basis.get_rotation_quaternion()
			esqueleto.set_bone_pose_rotation(i, pai.inverse() * giro * pai * esqueleto.get_bone_rest(i).basis.get_rotation_quaternion())


func _item_na_mao(mostrados: Dictionary, itens: Itens, ponto: String) -> Dictionary:
	if itens == null:
		return {}
	# O campo é "<módulo>/<ponto>"; este arquivo não sabe o nome do módulo.
	for campo: String in mostrados:
		if campo.ends_with("/" + ponto):
			return itens.itens.get(mostrados[campo], {})
	return {}


## Braços que seguram item: o item de pé na mão, ou pendurado do braço solto (lanterna, bolsa, balança).
func _bracos_com_item(esqueleto: Skeleton3D, perfil: PerfilDeBase, pose: Dictionary, mostrados: Dictionary,
		itens: Itens, afastar: float) -> void:
	var abertura := float(pose.get("braco_com_item", BRACO_COM_ITEM)) - afastar
	for lado: Array in [["Right", "mao_direita", 1.0], ["Left", "mao_esquerda", -1.0]]:
		var s: float = lado[2]
		var item := _item_na_mao(mostrados, itens, lado[1])
		if item.is_empty():
			continue
		if item.has("ponto_no_lugar_de"):
			# Escudo: preso ao antebraço, que vem um pouco à frente.
			girar_no_mundo(esqueleto, lado[0] + "UpperArm", Quaternion(Vector3.BACK, deg_to_rad(abertura * s)))
			girar_no_mundo(esqueleto, lado[0] + "LowerArm", Quaternion(Vector3.BACK, deg_to_rad(74.0 * s)) * Quaternion(Vector3.RIGHT, deg_to_rad(-22.0)))
			continue
		girar_no_mundo(esqueleto, lado[0] + "UpperArm", Quaternion(Vector3.BACK, deg_to_rad(abertura * s)))
		if item.get("ajustes", {}).has(lado[1]):
			girar_no_mundo(esqueleto, lado[0] + "LowerArm", Quaternion(Vector3.BACK, deg_to_rad(90.0 * s)))
			continue
		# Em repouso o item aponta para a frente (Z); aqui ele aponta para cima.
		var rumo := Vector3(RUMO_DO_ANTEBRACO.x * s, RUMO_DO_ANTEBRACO.y, RUMO_DO_ANTEBRACO.z).normalized()
		var do_braco := Vector3(-s, 0, 0)
		var acima := (Vector3.UP - rumo * rumo.y).normalized()
		var giro := Basis(rumo, acima, rumo.cross(acima)) \
			* Basis(do_braco, Vector3.BACK, do_braco.cross(Vector3.BACK)).inverse()
		girar_no_mundo(esqueleto, lado[0] + "LowerArm", giro.get_rotation_quaternion())
		girar_no_mundo(esqueleto, lado[0] + "Hand", giro.get_rotation_quaternion())
	esqueleto.force_update_all_bone_transforms()


## Os pés planos como no repouso, e o corpo desce o que as pernas abertas ou dobradas fizeram os pés subir.
func _pes_no_chao(esqueleto: Skeleton3D) -> void:
	esqueleto.force_update_all_bone_transforms()
	var hips := esqueleto.find_bone("Hips")
	for lado: String in LADOS:
		var i := esqueleto.find_bone(lado + "Foot")
		if i >= 0:
			girar_no_mundo(esqueleto, lado + "Foot", Quaternion.IDENTITY)
	esqueleto.force_update_all_bone_transforms()
	var sobe := INF
	for osso: String in ["LeftFoot", "RightFoot", "LeftToes", "RightToes"]:
		var i := esqueleto.find_bone(osso)
		if i >= 0:
			sobe = minf(sobe, esqueleto.get_bone_global_pose(i).origin.y - esqueleto.get_bone_global_rest(i).origin.y)
	if hips >= 0 and is_finite(sobe) and absf(sobe) > 0.0001:
		esqueleto.set_bone_pose_position(hips, esqueleto.get_bone_pose_position(hips) - Vector3(0.0, sobe, 0.0))
		esqueleto.force_update_all_bone_transforms()


## Quanto os braços (ombro, cotovelo, mão) estão fora do corpo, em metros: negativo é quanto entram. Mede contra a pele e
## a roupa do tronco e das pernas, com a pose de agora.
static func folga_dos_bracos(personagem: Node3D, esqueleto: Skeleton3D, perfil: PerfilDeBase) -> float:
	var segmentos := _segmentos_dos_bracos(esqueleto, perfil.folga_do_ombro)
	if segmentos.is_empty():
		return 0.0
	var pontos := pontos_do_tronco(personagem, esqueleto, segmentos)
	var pior := INF
	for s: Array in segmentos:
		var a: Vector3 = s[0]
		var b: Vector3 = s[1]
		var raio: float = s[2]
		for k: int in 7:
			var p := a.lerp(b, k / 6.0)
			var menor := INF
			for q: Vector3 in pontos:
				menor = minf(menor, p.distance_squared_to(q))
			pior = minf(pior, sqrt(menor) - raio)
	return pior if is_finite(pior) else 0.0


## [início, fim, raio] do braço, do antebraço e da mão, no espaço do esqueleto, de cada lado.
static func _segmentos_dos_bracos(esqueleto: Skeleton3D, desde: float = 0.25) -> Array[Array]:
	var saida: Array[Array] = []
	for lado: String in LADOS:
		var ombro := esqueleto.find_bone(lado + "UpperArm")
		var cotovelo := esqueleto.find_bone(lado + "LowerArm")
		var mao := esqueleto.find_bone(lado + "Hand")
		if ombro < 0 or cotovelo < 0 or mao < 0:
			continue
		var po := esqueleto.get_bone_global_pose(ombro)
		var pc := esqueleto.get_bone_global_pose(cotovelo)
		var pm := esqueleto.get_bone_global_pose(mao)
		var ponta := pm.origin + (pm.origin - pc.origin).normalized() * 0.09
		# Braço fino (criança) pede menos folga: o raio acompanha o comprimento do braço.
		var f := clampf(po.origin.distance_to(pc.origin) / COMPRIMENTO_DO_BRACO, 0.6, 1.0)
		saida.append([po.origin.lerp(pc.origin, desde), pc.origin, 0.034 * f])
		saida.append([pc.origin, pm.origin, 0.032 * f])
		saida.append([pm.origin, ponta, 0.026 * f])
	return saida


## Pontos (no espaço do esqueleto, com a pose de agora) da pele e da roupa que os braços não deviam atravessar: tudo o que
## não é braço, cabeça nem cabelo, perto de onde os braços estão.
static func pontos_do_tronco(personagem: Node3D, esqueleto: Skeleton3D, segmentos: Array[Array]) -> PackedVector3Array:
	var minimo := Vector3(INF, INF, INF)
	var maximo := Vector3(-INF, -INF, -INF)
	for s: Array in segmentos:
		for p: Vector3 in [s[0], s[1]]:
			minimo = minimo.min(p)
			maximo = maximo.max(p)
	minimo -= Vector3(0.12, 0.1, 0.12)
	maximo += Vector3(0.12, 0.1, 0.12)
	var pontos := PackedVector3Array()
	for no: Node in esqueleto.get_children():
		var malha := no as MeshInstance3D
		if malha == null or not malha.mesh is ArrayMesh or malha.skin == null or no.name == &"Face" or malha.mesh.get_blend_shape_count() > 0:
			continue
		var pele: Skin = malha.skin
		var indices: Array[int] = []
		var binds: Array[Transform3D] = []
		var do_braco: Array[bool] = []
		for k: int in pele.get_bind_count():
			var osso := esqueleto.find_bone(str(pele.get_bind_name(k))) if str(pele.get_bind_name(k)) != "" else pele.get_bind_bone(k)
			indices.append(osso)
			binds.append(pele.get_bind_pose(k))
			var nome := esqueleto.get_bone_name(osso) if osso >= 0 else ""
			do_braco.append(osso < 0 or "Arm" in nome or "Hand" in nome or "Shoulder" in nome or "Head" in nome or "Neck" in nome
				or "Index" in nome or "Thumb" in nome or "Middle" in nome or "Ring" in nome or "Little" in nome
				or "cabelo" in nome.to_lower() or "Hair" in nome or "Eye" in nome)
		for s: int in malha.mesh.get_surface_count():
			var arrays := malha.mesh.surface_get_arrays(s)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var ossos: PackedInt32Array = arrays[Mesh.ARRAY_BONES] if arrays[Mesh.ARRAY_BONES] != null else PackedInt32Array()
			var pesos: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS] if arrays[Mesh.ARRAY_WEIGHTS] != null else PackedFloat32Array()
			if ossos.is_empty() or vertices.is_empty():
				continue
			var por_vertice := ossos.size() / vertices.size()
			for v: int in range(0, vertices.size(), 3):
				var maior := 0
				for j: int in por_vertice:
					if pesos[v * por_vertice + j] > pesos[v * por_vertice + maior]:
						maior = j
				var k := ossos[v * por_vertice + maior]
				if k >= do_braco.size() or do_braco[k]:
					continue
				var posto := Vector3.ZERO
				for j: int in por_vertice:
					var peso := pesos[v * por_vertice + j]
					var kk := ossos[v * por_vertice + j]
					if peso > 0.0 and kk < indices.size() and indices[kk] >= 0:
						posto += (esqueleto.get_bone_global_pose(indices[kk]) * binds[kk] * vertices[v]) * peso
				if posto.x >= minimo.x and posto.x <= maximo.x and posto.y >= minimo.y and posto.y <= maximo.y \
						and posto.z >= minimo.z and posto.z <= maximo.z:
					pontos.append(posto)
	return pontos
