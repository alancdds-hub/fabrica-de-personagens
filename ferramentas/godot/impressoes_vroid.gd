extends SceneTree
## Calcula as impressões digitais de tudo o que veio do VRoid (nucleo/impressao_digital.gd) e grava só os números em
## addons/fabrica_personagens/origens/vroid.impressoes, que vai para o git. Rode de novo se entrar arquivo novo do VRoid na
## pasta personagens/ (uns 3 minutos, sem janela):
##   godot --headless --path . --script ferramentas/godot/impressoes_vroid.gd
##
## Entram os .vrm exportados do VRoid Studio e as peças separadas deles. As que nós fazemos (origem "propria" no .json) não
## entram: a malha delas é nossa, e continua valendo quando forem costuradas de novo no corpo próprio.

const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const ImpressaoDigital := preload("res://addons/fabrica_personagens/nucleo/impressao_digital.gd")
const Conferencia := preload("res://addons/fabrica_personagens/nucleo/conferencia_de_origem.gd")
const CarregadorModelo := preload("res://addons/fabrica_personagens/nucleo/carregador_modelo.gd")
const PASTAS: Array[String] = ["female", "male"]


func _initialize() -> void:
	await process_frame
	var juntos := {"osso": {}}
	for tipo: String in ImpressaoDigital.TIPOS:
		juntos[tipo] = {}
	var imagens: Array[PackedByteArray] = []
	var lidos := 0
	for sexo: String in PASTAS:
		for caminho: String in _modelos(Configuracao.pasta_personagens().path_join(sexo)):
			var cena := _carregar(caminho)
			if cena == null:
				print("PULADO: ", caminho)
				continue
			lidos += 1
			var esqueleto := cena.find_child("GeneralSkeleton", true, false) as Skeleton3D
			if esqueleto != null:
				for osso: String in ImpressaoDigital.do_esqueleto(esqueleto):
					juntos["osso"][osso] = true
			for no: MeshInstance3D in cena.find_children("*", "MeshInstance3D", true, false):
				var partes := ImpressaoDigital.da_malha(no.mesh, no.skin, esqueleto)
				for tipo: String in ImpressaoDigital.TIPOS:
					for numero: int in partes[tipo]:
						juntos[tipo][numero] = true
				var recursos: Array[Resource] = []
				ImpressaoDigital.juntar_recursos(no.mesh, recursos, {})
				for recurso: Resource in recursos:
					for impressao: PackedByteArray in ImpressaoDigital.da_imagem(recurso.get_image()) if recurso is Texture2D else []:
						if not imagens.has(impressao):
							imagens.append(impressao)
			cena.free()
	if lidos == 0:
		print("Nenhum modelo do VRoid em %s; nada mudou" % Configuracao.pasta_personagens())
		quit(1)
		return
	var saida := {"formato": "fabrica_impressoes", "formato_versao": Conferencia.VERSAO_DAS_IMPRESSOES, "amostra": ImpressaoDigital.AMOSTRA, "modelos": lidos}
	for tipo: String in ImpressaoDigital.TIPOS:
		var numeros := PackedInt64Array(juntos[tipo].keys())
		numeros.sort()  # A ordem do modelo não fica: ela diria que pedaço é vizinho de qual.
		var curtos := PackedInt32Array()
		for numero: int in numeros:
			curtos.append(numero)
		saida[tipo] = curtos
	var ossos := PackedStringArray(juntos["osso"].keys())
	ossos.sort()
	saida["osso"] = ossos
	imagens.sort()
	saida["imagem"] = imagens
	var arquivo := FileAccess.open(Conferencia.ARQUIVO_DAS_IMPRESSOES, FileAccess.WRITE)
	arquivo.store_var(saida)
	arquivo.close()
	print("IMPRESSÕES de %d modelos: %s; %d imagens; %d bytes" % [lidos,
		", ".join(ImpressaoDigital.TIPOS.map(func(t: String) -> String: return "%s %d" % [t, saida[t].size()])), imagens.size(),
		FileAccess.get_file_as_bytes(Conferencia.ARQUIVO_DAS_IMPRESSOES).size()])
	quit()


## Alguns .vrm do VRoid têm um esqueleto que o Godot recusa. Destes entram a malha, a UV e as imagens, sem os pesos.
func _carregar(caminho: String) -> Node3D:
	var cena := CarregadorModelo.carregar(caminho, false)
	if cena != null:
		return cena
	var bytes := FileAccess.get_file_as_bytes(caminho)
	var fim := 20 + bytes.decode_u32(12)
	var json: Dictionary = JSON.parse_string(bytes.slice(20, fim).get_string_from_utf8())
	json.erase("skins")
	json.erase("extensionsRequired")
	for no: Dictionary in json["nodes"]:
		no.erase("skin")
	var texto := JSON.stringify(json).to_utf8_buffer()
	while texto.size() % 4 != 0:
		texto.append(32)
	var novo := bytes.slice(0, 20)
	novo.encode_u32(8, 20 + texto.size() + bytes.size() - fim)
	novo.encode_u32(12, texto.size())
	novo.append_array(texto)
	novo.append_array(bytes.slice(fim))
	var documento := GLTFDocument.new()
	var estado := GLTFState.new()
	estado.handle_binary_image = GLTFState.HANDLE_BINARY_EMBED_AS_UNCOMPRESSED
	if documento.append_from_buffer(novo, "", estado) != OK:
		return null
	cena = documento.generate_scene(estado) as Node3D
	CarregadorModelo._converter_malhas(cena)
	print("SEM PESOS: ", caminho.get_file())
	return cena


func _modelos(pasta: String) -> PackedStringArray:
	var lista := PackedStringArray()
	for arquivo: String in DirAccess.get_files_at(pasta):
		var caminho := pasta.path_join(arquivo)
		if arquivo.get_extension() == "vrm" and not _feito_por_nos(caminho):
			lista.append(caminho)
	for outra: String in DirAccess.get_directories_at(pasta):
		if not outra.begins_with("_"):
			lista.append_array(_modelos(pasta.path_join(outra)))
	return lista


## O corpo infantil ("ajustada") é o do VRoid alisado: entra.
func _feito_por_nos(caminho: String) -> bool:
	var ficha := caminho.get_basename() + ".json"
	var dados: Variant = JSON.parse_string(FileAccess.get_file_as_string(ficha)) if FileAccess.file_exists(ficha) else null
	return dados is Dictionary and dados.get("origem") == "propria"
