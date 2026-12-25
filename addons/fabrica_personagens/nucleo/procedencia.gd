@tool
extends RefCounted
## De onde vem cada parte de um personagem. A lista de origens, e quais servem para entrega, é dado: origens/origens.json,
## com uma linha para cada uma em docs/ORIGEM_ASSETS.md. A peça diz a sua no campo "procedencia" do catálogo; o montador a
## escreve em cada malha e no esqueleto, e ela fica gravada na cena. Sem origem, ou com uma que a lista não tem, não passa.

const ARQUIVO := "../origens/origens.json"
## Metadado da malha (nó ou recurso) e do esqueleto: lista de {"peca", "origem"}. É lista porque uma malha pode juntar peças.
const META := &"origem"

static var _tabela: Dictionary = {}


static func tabela() -> Dictionary:
	if _tabela.is_empty():
		var caminho := (preload("procedencia.gd") as Script).resource_path.get_base_dir().path_join(ARQUIVO).simplify_path()
		var lido: Variant = JSON.parse_string(FileAccess.get_file_as_string(caminho)) if FileAccess.file_exists(caminho) else null
		if lido is Dictionary and lido.get("origens") is Dictionary:
			_tabela = lido["origens"]
		else:
			push_error("Não consegui ler %s: nada passa para entrega" % caminho)
	return _tabela


## "" se a origem serve para entrega; senão, por que não.
static func motivo(origem: String) -> String:
	if origem.is_empty():
		return "não diz de onde veio"
	if not tabela().get(origem) is Dictionary:
		return "tem uma origem que não está em origens.json (\"%s\")" % origem
	if tabela()[origem].get("entrega") != true:
		return str(tabela()[origem].get("motivo", "não serve para entrega"))
	return ""


static func etiqueta(peca: String, origem: String) -> Array:
	return [{"peca": peca, "origem": origem}]


static func de(objeto: Object) -> Array:
	var lista: Variant = objeto.get_meta(META) if objeto != null and objeto.has_meta(META) else []
	return lista if lista is Array else []


## Escreve a origem em todas as malhas e no esqueleto de um modelo.
static func marcar(modelo: Node, peca: String, origem: String) -> void:
	for no: Node in [modelo] + modelo.find_children("*", "", true, false):
		if no is GeometryInstance3D or no is Skeleton3D:
			no.set_meta(META, etiqueta(peca, origem))
