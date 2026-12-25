@tool
extends RefCounted
## Veste as peças de uma receita no corpo, todas no mesmo esqueleto.
##
## Monta sempre do zero: Skeleton3D não sabe apagar um osso só, e assim tirar uma peça nunca deixa
## resto. As peças lidas ficam guardadas, então trocar de roupa não relê o disco.

const PerfilDeBase := preload("perfil_de_base.gd")
const CatalogoPecas := preload("catalogo_pecas.gd")
const ReceitaNpc := preload("receita_npc.gd")
const CarregadorModelo := preload("carregador_modelo.gd")
const Pintor := preload("pintor.gd")
const MascaraPele := preload("mascara_pele.gd")
const AjusteCabelo := preload("ajuste_cabelo.gd")
const Itens := preload("itens.gd")
const Emblemas := preload("emblemas.gd")
const Formas := preload("formas.gd")
const Idades := preload("idades.gd")

const SCRIPT_MOLAS := "res://addons/vrm/vrm_secondary.gd"


## O que sobra de uma peça depois de lida: malhas, ossos próprios e molas.
class PecaLida:
	extends RefCounted
	## {nome, malha, pele}
	var malhas: Array[Dictionary] = []
	## {nome, pai, repouso}, com o pai sempre antes do filho
	var ossos: Array[Dictionary] = []
	var molas: Array[Resource] = []


var catalogo: CatalogoPecas
var pintor: Pintor
var mascara: MascaraPele
var ajuste_cabelo: AjusteCabelo
var itens: Itens
var emblemas: Emblemas
var formas: Formas
## Acima de zero, as peças são lidas com as texturas reduzidas a este tamanho (para miniaturas). Vale
## para o que ainda não foi lido.
var lado_maximo_textura := 0
## Desligar mostra a pele toda, até a que atravessa a roupa (serve para comparar).
var usar_mascaras := true
## Problemas da última montagem (peça que sumiu, conflito etc.).
var avisos: PackedStringArray = []
var _corpo: Node3D
var _ossos_do_corpo: Dictionary[String, bool] = {}
var _pecas: Dictionary[String, PecaLida] = {}


func _init(catalogo_: CatalogoPecas) -> void:
	catalogo = catalogo_
	pintor = Pintor.new(catalogo.perfil)
	mascara = MascaraPele.new()
	ajuste_cabelo = AjusteCabelo.new()
	itens = Itens.new()
	emblemas = Emblemas.new()
	formas = Formas.new()


func _notification(o_que: int) -> void:
	if o_que == NOTIFICATION_PREDELETE and is_instance_valid(_corpo):
		_corpo.free()


## Devolve o personagem pronto (fora da árvore) ou null se nem o corpo abriu.
func montar(receita: ReceitaNpc) -> Node3D:
	avisos.clear()
	if not _garantir_corpo():
		avisos.append("Não consegui abrir o corpo: %s" % catalogo.caminho_corpo())
		return null
	var personagem := _corpo.duplicate() as Node3D
	personagem.name = "Personagem"
	# duplicate() perde o dono dos nós, e com ele os nomes únicos (%GeneralSkeleton).
	for no: Node in personagem.find_children("*", "", true, false):
		no.owner = personagem
	var esqueleto := _esqueleto_de(personagem)
	var pecas := itens.pecas_de(receita, catalogo.perfil)
	var molas: Array[Resource] = _molas_de(personagem)
	var salto_mm := 0.0
	var vestidos: Array[String] = []
	var mascaras: Array[String] = []
	var cabelos: Array[MeshInstance3D] = []
	var chapeus: Array[Dictionary] = []
	var roupas: Array[MeshInstance3D] = []
	var valores := Formas.valores_de(receita, catalogo.perfil)

	for encaixe: String in catalogo.perfil.encaixes:
		if not pecas.has(encaixe):
			continue
		var id := pecas[encaixe]
		var info := catalogo.para_vestir(encaixe, id)
		if info == null:
			avisos.append("%s: a peça %s não existe nesta base" % [encaixe, id])
			continue
		if receita.e_crianca() and not info.infantil:
			# Última guarda da regra do dono: criança nunca veste peça de adulto, venha a receita de onde vier.
			avisos.append("%s: %s não é peça infantil e criança só veste peça infantil; ficou de fora" % [encaixe, info.id])
			continue
		var briga := ""
		for outro: String in vestidos:
			if catalogo.perfil.conflitam(encaixe, outro):
				briga = outro
		if not briga.is_empty():
			avisos.append("%s: não combina com %s, ficou de fora" % [encaixe, briga])
			continue
		var peca := _ler_peca(info)
		if peca == null:
			avisos.append("%s: não consegui abrir %s" % [encaixe, info.id])
			continue
		var malhas := _vestir(peca, encaixe, esqueleto, personagem, molas)
		for malha: MeshInstance3D in malhas:
			malha.mesh = formas.aplicar(malha.mesh, info.caminho_formas, valores)
		if encaixe == catalogo.perfil.encaixe_do_cabelo:
			cabelos = malhas
		else:
			roupas.append_array(malhas)
		if AjusteCabelo.serve(info.cabelo):
			chapeus.append(info.cabelo)
		if info.id != id:
			avisos.append("%s: a peça %s saiu do catálogo; no lugar vai %s (a receita continua guardando %s)" % [
				encaixe, id, info.id, id])
		vestidos.append(encaixe)
		mascaras.append(info.caminho_mascara)
		salto_mm = maxf(salto_mm, info.salto_mm)

	for encaixe: String in receita.pecas:
		if not catalogo.perfil.encaixes.has(encaixe):
			avisos.append("%s: encaixe desconhecido nesta base" % encaixe)

	for cabelo: MeshInstance3D in cabelos:
		for chapeu: Dictionary in chapeus:
			cabelo.mesh = ajuste_cabelo.aplicar(cabelo.mesh, chapeu, _na_pele(cabelo.skin, catalogo.perfil.osso_cabeca))
	if usar_mascaras:
		_esconder_pele(esqueleto, mascaras)
	var mover_ponto := _deformar_corpo(esqueleto, valores)
	_por_molas(personagem, molas)
	pintor.pintar(personagem, cores_da(receita))
	itens.encaixar(receita, catalogo.perfil, esqueleto, personagem, mover_ponto)
	var sem_emblema := emblemas.aplicar(receita, catalogo.perfil, roupas, personagem, mover_ponto)
	if not sem_emblema.is_empty():
		avisos.append(sem_emblema)
	# Levanta o esqueleto, e não a raiz: quem usa o personagem continua pondo a raiz no chão.
	esqueleto.position.y += salto_mm / 1000.0
	personagem.set_meta(&"salto_mm", salto_mm)
	ajustar_altura(personagem, receita)
	return personagem


## As cores com que o NPC aparece: as da receita, e na idade velha o cabelo grisalho e a roupa mais sóbria (a receita
## continua guardando as de adulto).
func cores_da(receita: ReceitaNpc) -> Dictionary[String, Color]:
	return (Idades.do_projeto() as Idades).cores_da(receita.cores, receita.idade, receita.semente, catalogo.perfil)


## Põe a altura da receita no personagem já montado (barato: só a escala). A raiz é escalada com os pés no chão
## (o personagem nasce com o pé em y = 0), e o salto, que está no esqueleto, cresce junto com o resto: bota com
## salto de 3 cm num NPC 5% mais alto tem 3,15 cm, e o pé continua tocando o chão. O jogo que põe a raiz no chão não
## precisa saber da escala.
func ajustar_altura(personagem: Node3D, receita: ReceitaNpc) -> void:
	var escala := Formas.escala_de(receita, catalogo.perfil)
	personagem.scale = Vector3.ONE * escala
	personagem.set_meta(&"escala", escala)


## Passar de uma receita à outra pede montar de novo? Se não, basta pintar.
func muda(antes: ReceitaNpc, depois: ReceitaNpc) -> bool:
	return antes.base != depois.base or antes.pecas != depois.pecas or antes.idade != depois.idade \
		or Formas.valores_de(antes, catalogo.perfil) != Formas.valores_de(depois, catalogo.perfil) \
		or antes.emblema.is_empty() != depois.emblema.is_empty() \
		or Emblemas.lugar_de(antes.emblema, catalogo.perfil) != Emblemas.lugar_de(depois.emblema, catalogo.perfil) \
		or itens.mostrados(antes, catalogo.perfil) != itens.mostrados(depois, catalogo.perfil)


## Só as cores (e o desenho do emblema), num personagem já montado com esta roupa.
func repintar(personagem: Node3D, receita: ReceitaNpc) -> void:
	pintor.pintar(personagem, cores_da(receita))
	emblemas.pintar(personagem, receita)


## Lê do disco, no máximo, um modelo que a receita pede e ainda não foi lido. Devolve true se leu: quem
## não pode travar a tela chama até dar false, esperando um quadro entre as chamadas, e depois monta.
func preparar_um(receita: ReceitaNpc) -> bool:
	if _corpo == null:
		return _garantir_corpo()
	var pecas := itens.pecas_de(receita, catalogo.perfil)
	for encaixe: String in pecas:
		var info := catalogo.para_vestir(encaixe, pecas[encaixe])
		if info != null and not _pecas.has(info.id):
			return _ler_peca(info) != null
	return false


## Troca só a malha deste personagem; a do corpo guardado continua inteira.
func _esconder_pele(esqueleto: Skeleton3D, mascaras: Array[String]) -> void:
	var pele := _pele_do_corpo(esqueleto)
	if pele != null:
		pele.mesh = mascara.aplicar(pele.mesh, mascaras)


## Põe as formas da receita na pele e no rosto. Devolve quem diz quanto anda um lugar do corpo (para os itens),
## ou um Callable vazio se a receita não tem forma.
func _deformar_corpo(esqueleto: Skeleton3D, valores: Dictionary[String, float]) -> Callable:
	if valores.is_empty():
		return Callable()
	for no: Node in _esqueleto_de(_corpo).get_children():
		if not no is MeshInstance3D:
			continue
		var malha := esqueleto.get_node(NodePath(no.name)) as MeshInstance3D
		malha.mesh = formas.aplicar(malha.mesh, catalogo.caminho_formas_do_corpo(), valores)
	var pele := _pele_do_corpo(_esqueleto_de(_corpo))
	return formas.deslocamento.bind(pele.mesh if pele != null else null, catalogo.caminho_formas_do_corpo(), valores)


func _pele_do_corpo(esqueleto: Skeleton3D) -> MeshInstance3D:
	for no: Node in esqueleto.get_children():
		var malha := no as MeshInstance3D
		if malha != null and malha.mesh.get_surface_count() == 1 \
				and malha.mesh.surface_get_material(0).resource_name.contains(catalogo.perfil.material_pele_do_corpo):
			return malha
	return null


func _garantir_corpo() -> bool:
	if _corpo != null:
		return true
	var cena := CarregadorModelo.carregar(catalogo.caminho_corpo(), true, lado_maximo_textura)
	if cena == null:
		return false
	var esqueleto := _esqueleto_de(cena)
	if esqueleto == null:
		cena.free()
		return false
	_corpo = cena
	for i: int in esqueleto.get_bone_count():
		_ossos_do_corpo[esqueleto.get_bone_name(i)] = true
	return true


func _ler_peca(info: CatalogoPecas.Peca) -> PecaLida:
	if _pecas.has(info.id):
		return _pecas[info.id]
	var cena := CarregadorModelo.carregar(info.caminho, false, lado_maximo_textura)
	if cena == null:
		return null
	var esqueleto := _esqueleto_de(cena)
	if esqueleto == null:
		cena.free()
		return null
	var peca := PecaLida.new()
	var fila := Array(esqueleto.get_parentless_bones())
	while not fila.is_empty():
		var i: int = fila.pop_front()
		fila.append_array(esqueleto.get_bone_children(i))
		var nome := esqueleto.get_bone_name(i)
		if not _ossos_do_corpo.has(nome):
			var pai := esqueleto.get_bone_parent(i)
			peca.ossos.append({
				"nome": nome,
				"pai": esqueleto.get_bone_name(pai) if pai >= 0 else "",
				"repouso": esqueleto.get_bone_rest(i),
			})
	for no: Node in esqueleto.get_children():
		if no is MeshInstance3D:
			peca.malhas.append({"nome": str(no.name), "malha": no.mesh, "pele": no.skin})
	peca.molas = _molas_de(cena)
	cena.free()
	_pecas[info.id] = peca
	return peca


func _vestir(peca: PecaLida, encaixe: String, esqueleto: Skeleton3D, personagem: Node3D,
		molas: Array[Resource]) -> Array[MeshInstance3D]:
	# O VRoid repete os nomes dos ossos de saia e casaco entre as peças. O encaixe na frente do nome
	# impede que uma peça mexa no osso da outra.
	var nomes: Dictionary[String, String] = {}
	for osso: Dictionary in peca.ossos:
		var nome := "%s_%s" % [encaixe, osso["nome"]]
		nomes[osso["nome"]] = nome
		var i := esqueleto.add_bone(nome)
		var pai: String = osso["pai"]
		if not pai.is_empty():
			esqueleto.set_bone_parent(i, esqueleto.find_bone(nomes.get(pai, pai)))
		esqueleto.set_bone_rest(i, osso["repouso"])
		esqueleto.reset_bone_pose(i)

	var malhas: Array[MeshInstance3D] = []
	for dados: Dictionary in peca.malhas:
		var malha := MeshInstance3D.new()
		malha.name = dados["nome"]
		malha.mesh = dados["malha"]
		malha.skin = _renomear_pele(dados["pele"], nomes)
		esqueleto.add_child(malha, true)
		malha.owner = personagem
		malha.skeleton = malha.get_path_to(esqueleto)
		malhas.append(malha)

	for mola: Resource in peca.molas:
		var copia := mola.duplicate()
		var juntas: PackedStringArray = copia.joint_nodes
		for i: int in juntas.size():
			juntas[i] = nomes.get(juntas[i], juntas[i])
		copia.joint_nodes = juntas
		copia.center_bone = nomes.get(copia.center_bone, copia.center_bone)
		molas.append(copia)
	return malhas


## Número do osso dentro da pele (Skin), ou -1.
static func _na_pele(pele: Skin, osso: String) -> int:
	for i: int in pele.get_bind_count() if pele != null else 0:
		if str(pele.get_bind_name(i)) == osso:
			return i
	return -1


func _renomear_pele(pele: Skin, nomes: Dictionary[String, String]) -> Skin:
	if pele == null or nomes.is_empty():
		return pele
	var copia := pele.duplicate() as Skin
	for i: int in copia.get_bind_count():
		var nome := str(copia.get_bind_name(i))
		if nomes.has(nome):
			copia.set_bind_name(i, nomes[nome])
	return copia


func _esqueleto_de(cena: Node) -> Skeleton3D:
	return cena.find_child(catalogo.perfil.nome_esqueleto, true, false) as Skeleton3D


func _molas_de(cena: Node) -> Array[Resource]:
	var lista: Array[Resource] = []
	var no := cena.get_node_or_null(^"secondary")
	if no != null and no.get(&"spring_bones") != null:
		for mola: Resource in no.get(&"spring_bones"):
			lista.append(mola)
	return lista


## Um nó de molas só, com as do corpo e as de todas as peças.
func _por_molas(personagem: Node3D, molas: Array[Resource]) -> void:
	if molas.is_empty():
		return
	var no := personagem.get_node_or_null(^"secondary")
	if no == null:
		no = Node3D.new()
		no.name = "secondary"
		personagem.add_child(no)
		no.owner = personagem
	if no.get(&"spring_bones") == null:
		# Corpo sem molas próprias (caso do masculino): o importador não põe o script.
		no.set_script(load(SCRIPT_MOLAS))
		no.set(&"skeleton", no.get_path_to(_esqueleto_de(personagem)))
	var tipadas: Array = no.get(&"spring_bones").duplicate()
	tipadas.assign(molas)
	no.set(&"spring_bones", tipadas)
