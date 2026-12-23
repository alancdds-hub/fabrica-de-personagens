@tool
extends RefCounted
## Lê um .vrm direto do disco, sem passar pela importação do Godot.
##
## O MToon depende da ordem das extensões. Fora do editor, o Godot tem uma extensão interna que
## transforma as malhas de importação em MeshInstance3D; se as do godot-vrm entram depois dela, a
## troca de material chega tarde e sobra StandardMaterial3D. Por isso entram com prioridade, de trás
## para frente (cada uma vai para o começo da fila).

const PASTA_VRM := "res://addons/vrm/1.0/"
const EXTENSOES: Array[String] = [
	"VRMC_vrm",
	"VRMC_node_constraint",
	"VRMC_springBone",
	"VRMC_materials_hdr_emissiveMultiplier",
	"VRMC_materials_mtoon",
]
const SHADER_MTOON := "res://addons/Godot-MToon-Shader/mtoon.gdshader"
const IMPORTAR_BINDS_POR_NOME := 16  # EditorSceneFormatImporter.IMPORT_USE_NAMED_SKIN_BINDS


## Tira as expressões do rosto do VRM de uma peça: ela não tem rosto e cada uma viraria um aviso.
class SemExpressoes:
	extends GLTFDocumentExtension

	func _import_preflight(state: GLTFState, _extensoes: PackedStringArray) -> Error:
		var vrm: Variant = state.json.get("extensions", {}).get("VRMC_vrm")
		if vrm is Dictionary:
			vrm.erase("expressions")
		return ERR_SKIP


## Reduz cada textura enquanto o arquivo é lido, antes de ela chegar à placa. Para miniaturas: com as
## texturas inteiras, ler todas as peças de uma base passa de 1,4 GB.
class TexturasPequenas:
	extends GLTFDocumentExtension

	var lado_maximo := 512

	func _import_preflight(_estado: GLTFState, _extensoes: PackedStringArray) -> Error:
		return OK

	## Devolver OK com a imagem vazia deixa o Godot ler do jeito dele.
	func _parse_image_data(_estado: GLTFState, dados: PackedByteArray, mime: String, imagem: Image) -> Error:
		if mime == "image/png":
			imagem.load_png_from_buffer(dados)
		elif mime == "image/jpeg":
			imagem.load_jpg_from_buffer(dados)
		while not imagem.is_empty() and maxi(imagem.get_width(), imagem.get_height()) > lado_maximo:
			imagem.shrink_x2()
		return OK


## Texto vazio se o importador está no lugar; senão, o que fazer.
static func falta_importador() -> String:
	if ResourceLoader.exists(PASTA_VRM + "VRMC_vrm.gd") and ResourceLoader.exists(SHADER_MTOON):
		return ""
	return "Falta o importador godot-vrm: rode ferramentas/godot/instalar_importador.ps1"


## Devolve a cena do modelo (fora da árvore) ou null. Com "lado_maximo" acima de zero, nenhuma textura
## passa desse tamanho.
static func carregar(caminho: String, com_expressoes: bool, lado_maximo: int = 0) -> Node3D:
	if not FileAccess.file_exists(caminho):
		push_warning("Modelo não encontrado: %s" % caminho)
		return null
	var registradas: Array[GLTFDocumentExtension] = []
	if caminho.get_extension() == "vrm":
		var falta := falta_importador()
		if not falta.is_empty():
			push_error(falta)
			return null
		registradas = _registrar_vrm(com_expressoes)
	if lado_maximo > 0:
		var pequenas := TexturasPequenas.new()
		pequenas.lado_maximo = lado_maximo
		GLTFDocument.register_gltf_document_extension(pequenas, true)
		registradas.append(pequenas)

	var documento := GLTFDocument.new()
	var estado := GLTFState.new()
	estado.handle_binary_image = GLTFState.HANDLE_BINARY_EMBED_AS_UNCOMPRESSED
	var cena: Node3D = null
	var err := documento.append_from_file(caminho, estado, IMPORTAR_BINDS_POR_NOME)
	if err == OK:
		cena = documento.generate_scene(estado) as Node3D
	for extensao: GLTFDocumentExtension in registradas:
		GLTFDocument.unregister_gltf_document_extension(extensao)
	if cena == null:
		push_warning("Não consegui abrir %s (%s)" % [caminho, error_string(err)])
		return null
	_converter_malhas(cena)
	return cena


static func _registrar_vrm(com_expressoes: bool) -> Array[GLTFDocumentExtension]:
	var lista: Array[GLTFDocumentExtension] = []
	if not _vrm_ativo_no_editor():
		for i: int in range(EXTENSOES.size() - 1, -1, -1):
			lista.append(load(PASTA_VRM + EXTENSOES[i] + ".gd").new())
	if not com_expressoes:
		lista.append(SemExpressoes.new())
	for extensao: GLTFDocumentExtension in lista:
		GLTFDocument.register_gltf_document_extension(extensao, true)
	return lista


## No editor o plugin "vrm" já deixa as extensões registradas; repetir processaria tudo duas vezes.
static func _vrm_ativo_no_editor() -> bool:
	if not Engine.is_editor_hint():
		return false
	return Engine.get_singleton(&"EditorInterface").is_plugin_enabled("vrm")


## Dentro do editor o Godot devolve malhas de importação, que não aparecem na tela.
static func _converter_malhas(no: Node) -> void:
	for filho: Node in no.get_children():
		_converter_malhas(filho)
	var origem := no as ImporterMeshInstance3D
	if origem == null:
		return
	var malha := MeshInstance3D.new()
	var nome := origem.name
	if origem.mesh != null:
		malha.mesh = origem.mesh.get_mesh()
	malha.skin = origem.skin
	malha.skeleton = origem.skeleton_path
	malha.transform = origem.transform
	origem.replace_by(malha)
	malha.name = nome
	malha.layers = origem.layer_mask
	malha.cast_shadow = origem.cast_shadow
	origem.free()
