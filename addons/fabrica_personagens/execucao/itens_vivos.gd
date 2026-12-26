extends RefCounted
## Itens nas mãos e nos encaixes do NPC assado, sem o plugin: o que cada item é está gravado na malha dele
## (`<pasta dos NPCs>/_comum/itens/<id>.res`, metadado "item"), e onde ele vai, no próprio NPC. Quem usa é npc.gd.

const META := &"item"
const PASTA := "itens"
const ARQUIVO_DOS_NOMES := "itens/nomes.json"
const COMECO_DO_NO := "Encaixe_"

## pasta comum -> a lista de nomes.json
static var _nomes: Dictionary = {}


## O item de que o texto fala ("Espada velha do avô" é a espada), ou "". Entre dois nomes, vale o mais comprido.
static func achar(texto: String, comum: String) -> String:
	if not _nomes.has(comum):
		var lido: Variant = JSON.parse_string(FileAccess.get_file_as_string(comum.path_join(ARQUIVO_DOS_NOMES)))
		_nomes[comum] = lido["itens"] if lido is Dictionary and lido.get("itens") is Array else []
	var procurado := "_%s_" % simplificar(texto)
	var id := ""
	var tamanho := 0
	for item: Dictionary in _nomes[comum]:
		for nome: String in item["nomes"]:
			if nome.length() > tamanho and procurado.contains("_%s_" % nome):
				tamanho = nome.length()
				id = item["id"]
	return id


## Minúsculas sem acento, com _ no lugar do resto: o mesmo que o plugin faz com os nomes.
static func simplificar(texto: String) -> String:
	const COM := "áàâãäéèêëíìîïóòôõöúùûüçñ"
	const SEM := "aaaaaeeeeiiiiooooouuuucn"
	var saida := ""
	for letra: String in texto.to_lower():
		var i := COM.find(letra)
		var limpa := SEM[i] if i >= 0 else letra
		if (limpa >= "a" and limpa <= "z") or (limpa >= "0" and limpa <= "9"):
			saida += limpa
		elif not saida.is_empty() and not saida.ends_with("_"):
			saida += "_"
	return saida.trim_suffix("_")


## A malha do item, ou null.
static func malha(id: String, comum: String) -> Mesh:
	var caminho := comum.path_join(PASTA).path_join(id + ".res")
	return load(caminho) as Mesh if id == simplificar(id) and ResourceLoader.exists(caminho) else null


## Prende o item no lugar. `dados` é o pedaço "itens" do NPC. Devolve por que não deu, ou "".
static func por(esqueleto: Skeleton3D, dados: Dictionary, lugar: String, id: String, item: Mesh, posar_braco: bool = true) -> String:
	var do_item: Dictionary = item.get_meta(META)
	var pedido: String = dados["lugares"][lugar]["ponto"]
	var ponto: String = do_item.get("ponto_no_lugar_de", {}).get(pedido, pedido)
	if not dados["pontos"].has(ponto):
		return "este NPC não tem o encaixe %s" % ponto
	tirar(esqueleto, dados, lugar, false)
	var preso := BoneAttachment3D.new()
	preso.name = COMECO_DO_NO + lugar
	esqueleto.add_child(preso)
	preso.bone_name = dados["pontos"][ponto]["osso"]
	var no := MeshInstance3D.new()
	no.name = "Item_" + id
	no.mesh = item
	no.set_meta(&"origem", item.get_meta(&"origem", []))
	no.transform = (dados["pontos"][ponto]["transform"] as Transform3D) * (do_item["ajustes"].get(ponto, Transform3D.IDENTITY) as Transform3D)
	preso.add_child(no)
	if posar_braco:
		_posar(esqueleto, dados, pedido, do_item)
	return ""


static func tirar(esqueleto: Skeleton3D, dados: Dictionary, lugar: String, posar_braco: bool = true) -> void:
	var preso := esqueleto.get_node_or_null(NodePath(COMECO_DO_NO + lugar))
	if preso != null:
		esqueleto.remove_child(preso)
		preso.queue_free()
	if posar_braco:
		_posar(esqueleto, dados, dados["lugares"][lugar]["ponto"], {})


## O braço parado de quem segura (ou não) alguma coisa. Uma animação que mexe nesses ossos manda mais que isto.
static func _posar(esqueleto: Skeleton3D, dados: Dictionary, ponto: String, do_item: Dictionary) -> void:
	var mao: Dictionary = dados["maos"].get(ponto, {})
	if mao.is_empty():
		return
	var ossos: Dictionary = mao["bracos"].get(do_item.get("maos", {}).get(ponto, "nada"), {}).duplicate()
	ossos.merge(mao["dedos"]["fechada" if do_item.get("segurar", false) else "aberta"])
	for osso: String in ossos:
		var i := esqueleto.find_bone(osso)
		if i >= 0:
			esqueleto.set_bone_pose_rotation(i, ossos[osso])
