@tool
extends RefCounted
## Diz se um NPC pronto pode ser entregue: se nada nele veio do VRoid (docs/PLANO_BASE_PROPRIA.md, seção 6).
##
## Primeira barreira, a origem declarada (nucleo/procedencia.gd): toda malha e o esqueleto têm de dizer de onde vieram, e a
## origem tem de servir para entrega. Segunda, a comparação com os originais: as impressões digitais que estão no git
## (nucleo/impressao_digital.gd) e, onde a pasta personagens/ existe, a superfície do rosto e os pesos
## (nucleo/comparacao_com_originais.gd). Uma barreira não dispensa a outra. Quem grava a entrega é nucleo/entrega.gd.

const Configuracao := preload("configuracao.gd")
const CarregadorModelo := preload("carregador_modelo.gd")
const ImpressaoDigital := preload("impressao_digital.gd")
const ComparacaoComOriginais := preload("comparacao_com_originais.gd")
const Procedencia := preload("procedencia.gd")
const PerfilDeBase := preload("perfil_de_base.gd")
const ReceitaNpc := preload("receita_npc.gd")
const Desenhos := preload("desenhos.gd")

const VERSAO_DAS_IMPRESSOES := 1
const ARQUIVO_DAS_IMPRESSOES := "res://addons/fabrica_personagens/origens/vroid.impressoes"
## Marca, na raiz da cena, do boneco de teste: nunca passa.
const META_DE_TESTE := &"fabrica_so_teste"
## Por superfície: que parte dos pedacinhos pode ser igual à de um original, e quantos iguais já não são acaso. Medidos nas
## nossas malhas, que ficam bem abaixo (testes/testes_origem.gd confere).
const LIMITES := {"topologia": 0.1, "uv": 0.005, "forma": 0.02, "peso": 0.05}
const IGUAIS_NO_MINIMO := {"topologia": 4, "uv": 3, "forma": 5, "peso": 4}
const O_QUE_E := {"topologia": "os triângulos se ligam como", "uv": "o recorte da textura (UV) é o mesmo de", "forma": "a forma é a mesma de",
	"peso": "os pesos dos ossos são os mesmos de"}
const LIMITE_DO_ESQUELETO := 0.25
const LIMITE_DA_IMAGEM := 0.25
## Do rosto refeito por cima do original para o rosto nosso que usou o original de molde: acima do limite, não passa; entre a
## dúvida e o limite, passa com aviso, para uma pessoa olhar. 0,4 é ficar em média a uns 0,7 mm do original; 0,6, a uns 0,4 mm.
const LIMITE_DO_ROSTO := 0.6
const DUVIDA_NO_ROSTO := 0.4
const LIMITE_DO_PESO_PERTO := 0.15
const NOMES_PROIBIDOS := "N00_|J_Bip_|J_Sec_|J_Adj_|Fcl_|HairJoint|(?i)vroid|pixiv"


class Resultado:
	extends RefCounted
	var passa := false
	## "peça: por que não passa", uma linha por problema.
	var motivos: PackedStringArray = []
	## O que não deu para conferir, sem barrar.
	var avisos: PackedStringArray = []
	## {"peca", "conta", "valor", "limite"} de cada comparação feita, para calibrar.
	var medidas: Array[Dictionary] = []
	var milissegundos := 0

	func barrar(peca: String, motivo: String) -> void:
		var linha := "%s: %s" % [peca, motivo]
		if not motivos.has(linha):
			motivos.append(linha)

	func texto() -> String:
		return "PASSA" + "".join(Array(avisos).map(func(a: String) -> String: return "\n  aviso: " + a)) if passa else "NÃO PASSA\n  " + "\n  ".join(motivos)


static var _impressoes: Dictionary = {}
static var _originais: Dictionary[String, RefCounted] = {}
static var _nomes: RegEx

## As bases que existem; a receita tem de ser de uma que sirva para entrega.
var bases: Array[PerfilDeBase] = Configuracao.carregar_bases()
var _pasta: String


## "pasta" é onde estão os originais, fora do git. Sem ela a conferência continua, só com as impressões.
func _init(pasta: String = Configuracao.pasta_personagens()) -> void:
	_pasta = pasta
	if _nomes == null:
		_nomes = RegEx.create_from_string(NOMES_PROIBIDOS)


## tipo -> {número: true}; "osso" idem; "imagem" é a lista. Vazio se o arquivo falta ou é de outra versão.
static func impressoes() -> Dictionary:
	if _impressoes.is_empty() and FileAccess.file_exists(ARQUIVO_DAS_IMPRESSOES):
		var lido: Variant = FileAccess.open(ARQUIVO_DAS_IMPRESSOES, FileAccess.READ).get_var()
		if lido is Dictionary and lido.get("formato_versao") == VERSAO_DAS_IMPRESSOES and lido.get("amostra") == ImpressaoDigital.AMOSTRA:
			for tipo: String in ImpressaoDigital.TIPOS + ["osso"]:
				var conjunto := {}
				for numero: Variant in lido[tipo]:
					conjunto[numero & 0xFFFFFFFF if numero is int else numero] = true
				_impressoes[tipo] = conjunto
			_impressoes["imagem"] = lido["imagem"]
	return _impressoes


## Confere um arquivo: .scn ou .tscn (a origem está dentro) ou um modelo .vrm ou .glb (a origem está na ficha .json ao lado).
func conferir_arquivo(caminho: String, receita: ReceitaNpc = null) -> Resultado:
	var cena: Node = null
	if caminho.get_extension() in ["scn", "tscn"]:
		var pacote := ResourceLoader.load(caminho, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE_DEEP) as PackedScene if ResourceLoader.exists(caminho) else null
		cena = pacote.instantiate() if pacote != null else null
	elif caminho.get_extension() in ["vrm", "glb", "gltf"]:
		cena = CarregadorModelo.carregar(caminho, true)
		if cena != null:
			var ficha := caminho.get_basename() + ".json"
			var dados: Variant = JSON.parse_string(FileAccess.get_file_as_string(ficha)) if FileAccess.file_exists(ficha) else null
			Procedencia.marcar(cena, caminho.get_file().get_basename(), str(dados.get("procedencia", "")) if dados is Dictionary else "")
	if cena == null:
		var falha := Resultado.new()
		falha.barrar(caminho.get_file(), "não consegui abrir para conferir")
		return falha
	var resultado := conferir(cena, receita)
	cena.free()
	return resultado


func conferir(personagem: Node, receita: ReceitaNpc = null) -> Resultado:
	var inicio := Time.get_ticks_msec()
	var r := Resultado.new()
	if personagem.has_meta(META_DE_TESTE):
		r.barrar("cena", "é um boneco de teste (%s)" % personagem.get_meta(META_DE_TESTE))
	if receita != null:
		_conferir_receita(receita, r)
	if impressoes().is_empty():
		r.barrar("conferência", "faltam as impressões do VRoid (%s); rode ferramentas/godot/impressoes_vroid.gd" % ARQUIVO_DAS_IMPRESSOES.get_file())
	var originais := _abrir_originais()
	if originais == null:
		r.avisos.append("sem os modelos do VRoid neste computador, não conferi se o rosto foi refeito por cima do deles nem os pesos copiados com mudança")
	var vistos := {}
	var malhas := 0
	for no: Node in [personagem] + personagem.find_children("*", "", true, false):
		malhas += _conferir_no(no, personagem, originais, vistos, r)
	if malhas == 0:
		r.barrar("cena", "não tem malha nenhuma")
	r.passa = r.motivos.is_empty()
	r.milissegundos = Time.get_ticks_msec() - inicio
	return r


func _abrir_originais() -> RefCounted:
	if not _originais.has(_pasta):
		_originais[_pasta] = ComparacaoComOriginais.abrir(_pasta)
	return _originais[_pasta]


func _conferir_receita(receita: ReceitaNpc, r: Resultado) -> void:
	var base: PerfilDeBase = null
	for b: PerfilDeBase in bases:
		if b.id == receita.base:
			base = b
	if base == null:
		r.barrar("receita", "a base \"%s\" não existe" % receita.base)
	elif not base.entrega:
		r.barrar("receita", "a base \"%s\" não serve para entrega" % base.id)
	for camada: Variant in receita.decalques:
		var id := str(camada.get("desenho", "")) if camada is Dictionary else ""
		var desenho: Dictionary = Desenhos.do_projeto().dados["desenhos"].get(id, {})
		if desenho.get("do_projeto", false) and str(desenho.get("origem", "")).strip_edges().is_empty():
			r.barrar("desenho %s" % id, "não diz de onde veio; escreva \"origem\" em %s.json, ao lado do PNG" % id)


## Confere o que o nó mostra e o que ele guarda (uma malha de troca numa variável também vai na entrega). Devolve quantas malhas.
func _conferir_no(no: Node, raiz: Node, originais: RefCounted, vistos: Dictionary, r: Resultado) -> int:
	var declaradas := Procedencia.de(no)
	var peca := _nome_de(declaradas, "nó %s" % no.name)
	_conferir_nome(str(no.name), peca, "o nó", r)
	if no is GeometryInstance3D and not no is MeshInstance3D and not no is Label3D:
		r.barrar(peca, "é um %s, que a conferência não sabe ler; use MeshInstance3D" % no.get_class())
	if no is Skeleton3D:
		_conferir_origem(declaradas, peca, r)
		_conferir_esqueleto(no, peca, r)
	if no is MeshInstance3D and no.mesh != null and vistos.has(no.mesh):
		_conferir_origem(declaradas if not declaradas.is_empty() else Procedencia.de(no.mesh), peca, r)  # Malha repetida: já comparada.
	var achados: Array[Resource] = []
	ImpressaoDigital.juntar_recursos(no, achados, vistos)
	var malhas := 0
	for recurso: Resource in achados:
		_conferir_nome(recurso.resource_name, peca, recurso.get_class(), r)
		if recurso is Mesh:
			malhas += 1
			# A etiqueta do nó vale para a malha que ele mostra; malha guardada para depois traz a dela.
			var da_malha := declaradas if not declaradas.is_empty() and no is MeshInstance3D and no.mesh == recurso else Procedencia.de(recurso)
			var nome := _nome_de(da_malha, "malha em %s" % raiz.get_path_to(no))
			_conferir_origem(da_malha, nome, r)
			var pele: Skin = no.skin if no is MeshInstance3D else null
			_conferir_malha(recurso, pele, _esqueleto_de(no, raiz), nome, originais, r)
		elif recurso is Texture2D:
			_conferir_imagem(recurso, peca, r)
		elif recurso is Skin:
			for i: int in recurso.get_bind_count():
				_conferir_nome(str(recurso.get_bind_name(i)), peca, "o osso", r)
	return malhas


static func _nome_de(declaradas: Array, senao: String) -> String:
	var nomes := PackedStringArray()
	for d: Variant in declaradas:
		if d is Dictionary and not str(d.get("peca", "")).is_empty():
			nomes.append(str(d["peca"]))
	return " + ".join(nomes) if not nomes.is_empty() else senao


static func _esqueleto_de(no: Node, raiz: Node) -> Skeleton3D:
	var acima := no
	while acima != null:
		if acima is Skeleton3D:
			return acima
		acima = acima.get_parent()
	var achados := raiz.find_children("*", "Skeleton3D", true, false)
	return achados[0] if not achados.is_empty() else null


func _conferir_origem(declaradas: Array, peca: String, r: Resultado) -> void:
	if declaradas.is_empty():
		r.barrar(peca, Procedencia.motivo(""))
	for d: Variant in declaradas:
		var origem := str(d.get("origem", "")) if d is Dictionary else ""
		var motivo := Procedencia.motivo(origem)
		if not motivo.is_empty():
			r.barrar(str(d.get("peca", peca)) if d is Dictionary else peca, motivo)


func _conferir_nome(nome: String, peca: String, do_que: String, r: Resultado) -> void:
	var achado := _nomes.search(nome)
	if achado != null:
		r.barrar(peca, "tem nome do VRoid (%s \"%s\")" % [do_que, nome])


func _conferir_esqueleto(esqueleto: Skeleton3D, peca: String, r: Resultado) -> void:
	for i: int in esqueleto.get_bone_count():
		_conferir_nome(esqueleto.get_bone_name(i), peca, "o osso", r)
	var ossos := ImpressaoDigital.do_esqueleto(esqueleto)
	var iguais := 0
	for osso: String in ossos:
		iguais += 1 if impressoes().get("osso", {}).has(osso) else 0
	var parte := float(iguais) / maxi(ossos.size(), 1)
	r.medidas.append({"peca": peca, "conta": "esqueleto", "valor": parte, "limite": LIMITE_DO_ESQUELETO})
	if iguais >= 4 and parte > LIMITE_DO_ESQUELETO:
		r.barrar(peca, "o esqueleto é o do VRoid (%d de %d ossos no mesmo lugar)" % [iguais, ossos.size()])


func _conferir_malha(malha: Mesh, pele: Skin, esqueleto: Skeleton3D, peca: String, originais: RefCounted, r: Resultado) -> void:
	for s: int in malha.get_surface_count():
		if malha is ArrayMesh and (malha as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var dados := malha.surface_get_arrays(s)
		var partes := ImpressaoDigital.da_superficie(dados, pele, esqueleto)
		for tipo: String in ImpressaoDigital.TIPOS:
			var numeros: PackedInt64Array = partes[tipo]
			var conhecidos: Dictionary = impressoes().get(tipo, {})
			var iguais := 0
			for numero: int in numeros:
				iguais += 1 if conhecidos.has(numero) else 0
			var parte := float(iguais) / maxi(numeros.size(), 1)
			r.medidas.append({"peca": peca, "conta": tipo, "valor": parte, "limite": LIMITES[tipo], "iguais": iguais, "de": numeros.size()})
			if iguais >= IGUAIS_NO_MINIMO[tipo] and parte > LIMITES[tipo]:
				r.barrar(peca, "%s um modelo do VRoid (%s)" % [O_QUE_E[tipo], _por_cento(parte)])
		if originais == null:
			continue
		var rosto: float = originais.rosto(dados, pele, esqueleto)
		var pesos: float = originais.pesos(dados, pele, esqueleto)
		r.medidas.append({"peca": peca, "conta": "rosto", "valor": rosto, "limite": LIMITE_DO_ROSTO})
		r.medidas.append({"peca": peca, "conta": "peso_perto", "valor": pesos, "limite": LIMITE_DO_PESO_PERTO})
		if rosto > LIMITE_DO_ROSTO:
			r.barrar(peca, "a superfície é a do rosto do VRoid (%s dos pontos a menos de 0,5 mm)" % _por_cento(rosto))
		elif rosto > DUVIDA_NO_ROSTO:
			r.avisos.append("%s: EM DÚVIDA, a superfície está muito perto da do rosto do VRoid (%s dos pontos a menos de 0,5 mm; %s não passa)" % [
				peca, _por_cento(rosto), _por_cento(LIMITE_DO_ROSTO)])
		if pesos > LIMITE_DO_PESO_PERTO:
			r.barrar(peca, "os pesos dos ossos foram copiados da pele do VRoid (%s dos pontos)" % _por_cento(pesos))
	if malha is ArrayMesh:
		for i: int in (malha as ArrayMesh).get_blend_shape_count():
			_conferir_nome(str((malha as ArrayMesh).get_blend_shape_name(i)), peca, "a forma", r)


func _conferir_imagem(textura: Texture2D, peca: String, r: Resultado) -> void:
	var menor := 1.0
	for minha: PackedByteArray in ImpressaoDigital.da_imagem(textura.get_image(), true):
		for dela: PackedByteArray in impressoes().get("imagem", []):
			menor = minf(menor, ImpressaoDigital.diferenca(minha, dela))
	r.medidas.append({"peca": peca, "conta": "imagem", "valor": menor, "limite": LIMITE_DA_IMAGEM})
	if menor < LIMITE_DA_IMAGEM:
		r.barrar(peca, "uma textura é a mesma de um modelo do VRoid, ou quase (%s igual)" % _por_cento(1.0 - menor))


static func _por_cento(parte: float) -> String:
	return "%s%%" % ("%.1f" % (parte * 100.0)).replace(".", ",")
