@tool
extends RefCounted
## As molas do cabelo e do pano (as do importador de VRM, em GDScript) viram as do próprio Godot (SpringBoneSimulator3D): o
## jogo não precisa do importador, e o balanço custa menos por quadro. Cada mola continua batendo só nos colisores dela.

const NOME_DO_NO := "Molas"


## Põe as molas de `personagem` no esqueleto e tira as do importador. Devolve o nó, ou null se não há mola.
static func converter(personagem: Node3D, esqueleto: Skeleton3D) -> SpringBoneSimulator3D:
	var antigas: Array = []
	for no: Node in personagem.find_children("*", "", true, false):
		# O nó do Godot diz que tem qualquer propriedade: as molas já trocadas (a prévia da base própria) ficam como estão.
		if not no is SpringBoneSimulator3D and &"spring_bones" in no:
			for mola: Resource in no.get(&"spring_bones"):
				if mola.joint_nodes.size() >= 2 and Array(mola.joint_nodes).all(func(j: String) -> bool: return j.is_empty() or esqueleto.find_bone(j) >= 0):
					antigas.append(mola)
			no.get_parent().remove_child(no)
			no.free()
	# O importador põe nós escondidos no esqueleto quando o personagem entra na árvore.
	for no: Node in esqueleto.get_children(true):
		if no.name.begins_with("VRM_internal"):
			no.free()
	if antigas.is_empty():
		return esqueleto.get_node_or_null(NodePath(NOME_DO_NO)) as SpringBoneSimulator3D
	var molas := SpringBoneSimulator3D.new()
	molas.name = NOME_DO_NO
	esqueleto.add_child(molas)
	molas.setting_count = antigas.size()
	var colisores := {}
	for i: int in antigas.size():
		var m: Resource = antigas[i]
		var juntas := Array(m.joint_nodes).filter(func(j: String) -> bool: return not j.is_empty())
		molas.set_root_bone_name(i, juntas[0])
		molas.set_end_bone_name(i, juntas[-1])
		molas.set_individual_config(i, true)
		if not str(m.center_bone).is_empty():
			molas.set_center_from(i, SpringBoneSimulator3D.CENTER_FROM_BONE)
			molas.set_center_bone_name(i, m.center_bone)
		for j: int in molas.get_joint_count(i):
			molas.set_joint_stiffness(i, j, _da_junta(m.stiffness_force, j, m.stiffness_scale))
			molas.set_joint_drag(i, j, _da_junta(m.drag_force, j, m.drag_force_scale))
			molas.set_joint_gravity(i, j, _da_junta(m.gravity_power, j, m.gravity_scale))
			molas.set_joint_gravity_direction(i, j, m.gravity_dir[j] if j < m.gravity_dir.size() else m.gravity_dir_default)
			molas.set_joint_radius(i, j, _da_junta(m.hit_radius, j, m.hit_radius_scale))
		var dela: Array[NodePath] = []
		for grupo: Resource in m.collider_groups:
			for c: Resource in grupo.colliders:
				var caminho := _colisor(molas, c, colisores)
				if not caminho.is_empty() and not dela.has(caminho):
					dela.append(caminho)
		molas.set_enable_all_child_collisions(i, false)
		molas.set_collision_count(i, dela.size())
		for k: int in dela.size():
			molas.set_collision_path(i, k, dela[k])
	return molas


static func _da_junta(valores: PackedFloat64Array, j: int, vezes: float) -> float:
	return vezes * (1.0 if valores.is_empty() else valores[mini(j, valores.size() - 1)])


## O colisor como filho das molas; o mesmo, vindo de duas peças, é um só.
static func _colisor(molas: SpringBoneSimulator3D, c: Resource, feitos: Dictionary) -> NodePath:
	if str(c.bone).is_empty() or molas.get_skeleton().find_bone(c.bone) < 0:
		return NodePath()
	var chave := [c.bone, c.offset, c.tail if c.is_capsule else c.offset, c.radius]
	if feitos.has(chave):
		return feitos[chave]
	var no: SpringBoneCollision3D
	var eixo: Vector3 = c.tail - c.offset
	if c.is_capsule and not eixo.is_zero_approx():
		var capsula := SpringBoneCollisionCapsule3D.new()
		capsula.radius = c.radius
		capsula.height = eixo.length() + 2.0 * c.radius
		no = capsula
	else:
		var esfera := SpringBoneCollisionSphere3D.new()
		esfera.radius = c.radius
		no = esfera
	no.name = "Colisor_%d" % feitos.size()
	molas.add_child(no)
	no.bone_name = c.bone
	no.position_offset = c.offset
	if no is SpringBoneCollisionCapsule3D:
		var y := eixo.normalized()
		var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.8 else Vector3.UP).normalized()
		no.position_offset = (c.offset + c.tail) * 0.5
		no.rotation_offset = Basis(x, y, x.cross(y)).get_rotation_quaternion()
	feitos[chave] = NodePath(str(no.name))
	return feitos[chave]
