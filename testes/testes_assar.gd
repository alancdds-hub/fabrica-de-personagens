extends RefCounted
## Testes da A22: assar o NPC, o que o jogo chama nele, trajes, itens, estado, criança, estoque, distância, a entrega com a
## cabeça e o cabelo nossos e o pacote do jogo. Chamado pelo testar.gd, ou sozinho por testar_assar.gd. Sem tela: a parte da
## foto e do projeto vazio é ferramentas à mão (docs/FILA.md).

const Apoio := preload("res://testes/apoio.gd")
const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const PerfilDeBase := preload("res://addons/fabrica_personagens/nucleo/perfil_de_base.gd")
const CatalogoPecas := preload("res://addons/fabrica_personagens/nucleo/catalogo_pecas.gd")
const CarregadorModelo := preload("res://addons/fabrica_personagens/nucleo/carregador_modelo.gd")
const ReceitaNpc := preload("res://addons/fabrica_personagens/nucleo/receita_npc.gd")
const EstadoNpc := preload("res://addons/fabrica_personagens/nucleo/estado_npc.gd")
const Montador := preload("res://addons/fabrica_personagens/nucleo/montador.gd")
const Sorteador := preload("res://addons/fabrica_personagens/nucleo/sorteador.gd")
const Lote := preload("res://addons/fabrica_personagens/nucleo/lote.gd")
const Itens := preload("res://addons/fabrica_personagens/nucleo/itens.gd")
const Dados := preload("res://addons/fabrica_personagens/nucleo/dados.gd")
const Desenhos := preload("res://addons/fabrica_personagens/nucleo/desenhos.gd")
const Assador := preload("res://addons/fabrica_personagens/nucleo/assador.gd")
const Entrega := preload("res://addons/fabrica_personagens/nucleo/entrega.gd")
const Conferencia := preload("res://addons/fabrica_personagens/nucleo/conferencia_de_origem.gd")
const Npc := preload("res://addons/fabrica_personagens/execucao/npc.gd")
const Estoque := preload("res://addons/fabrica_personagens/execucao/estoque.gd")
const RostoVivo := preload("res://addons/fabrica_personagens/execucao/rosto_vivo.gd")
const ItensVivos := preload("res://addons/fabrica_personagens/execucao/itens_vivos.gd")
const Painel := preload("res://addons/fabrica_personagens/painel/painel_personagens.gd")

const BLOCOS := 10
## Fora do git (.gitignore: npcs/), e apagada no fim.
const PASTA := "res://npcs/_teste_automatico"
const FORA := "user://teste_assar"
const ID := "npc_de_teste_a22"

var total := 0
var falhas := 0
var blocos := 0
## O que se mediu, para o relatório.
var medidas: PackedStringArray = []
var _raiz: Node
var _bases: Array[PerfilDeBase]
var _montadores := {}
## Os nomes que mudam no boneco de teste (base do VRoid): o fim do arquivo da cena, a pasta comum e o estoque.
var _de_teste: bool
var _fim: String
var _comum: String
var _estoque: String


func _init(raiz: Node = null) -> void:
	_raiz = raiz


func rodar(bases: Array[PerfilDeBase]) -> void:
	_bases = bases
	_de_teste = not bases[0].entrega
	_fim = ".teste.scn" if _de_teste else ".scn"
	_comum = PASTA.path_join(Assador.COMUM_DE_TESTE if _de_teste else Assador.COMUM)
	_estoque = PASTA.path_join(Assador.ESTOQUE_DE_TESTE if _de_teste else Assador.ESTOQUE)
	_apagar(PASTA)
	_apagar(FORA)
	_testar_receita_com_trajes()
	if not CarregadorModelo.falta_importador().is_empty() or not FileAccess.file_exists(CatalogoPecas.new(bases[0], Configuracao.pasta_personagens()).caminho_corpo()):
		print("A22: sem os modelos neste computador, só a parte dos dados foi testada")
		blocos = BLOCOS
		return
	await _testar_assar()
	await _testar_no_jogo()
	await _testar_estado()
	await _testar_crianca()
	await _testar_estoque()
	await _testar_longe()
	await _testar_entrega()
	_testar_pacote()
	await _testar_abas()
	_apagar(PASTA)
	_apagar(FORA)


func _ok(condicao: bool, texto: String) -> void:
	total += 1
	if not condicao:
		falhas += 1
		print("FALHOU: ", texto)


func _apagar(pasta: String) -> void:
	if not DirAccess.dir_exists_absolute(pasta):
		return
	for arquivo: String in DirAccess.get_files_at(pasta):
		DirAccess.remove_absolute(pasta.path_join(arquivo))
	for sub: String in DirAccess.get_directories_at(pasta):
		_apagar(pasta.path_join(sub))
	DirAccess.remove_absolute(pasta)


func _montador(base: PerfilDeBase) -> Montador:
	if not _montadores.has(base.id):
		_montadores[base.id] = Montador.new(CatalogoPecas.new(base, Configuracao.pasta_personagens()))
	return _montadores[base.id]


func _receita(base: PerfilDeBase, semente: int) -> ReceitaNpc:
	var r := ReceitaNpc.new()
	r.usar_base(base)
	if base.entrega:
		r.catalogo = _montador(base).catalogo.versoes.atual()  # Antes do catálogo 10 a base própria não tinha roupa.
	return Sorteador.sortear(r, semente, _montador(base).catalogo)


## Uma receita com tudo o que se assa: forma, tatuagem, item na mão, expressão, módulo e um traje.
func _completa() -> ReceitaNpc:
	var base := _bases[0]
	var r := _receita(base, 11)
	r.id = ID
	r.ficha["nome"] = "Ana Lúcia"
	r.formas = {base.formas.keys()[0]: 0.4}
	if base.entrega:
		r.pecas["cabelo"] = "cabelo_f104"  # Comprido: o que tem molas.
	r.decalques = [{"desenho": "tatuagem_lua"}]
	r.expressao = "feliz"
	r.expressao_forca = 0.6
	r.modulos = {"equipamento": {"versao": 1, "campos": {"mao_direita": "Espada velha do avô"}}, "vida": {"versao": 1, "campos": {"sonho": "ver o mar"}, "livres": {"Medo de": "gatos"}}}
	var outra := _receita(base, 3).pecas.duplicate()
	outra.erase("cabelo")
	r.trajes = {"festa": {"nome": "Roupa de festa", "pecas": outra, "cores": {"roupa": "#cf8378"}}}
	return r


## O quanto o rosto está feliz ou bravo, por uma forma que essa expressão põe em 1.
func _valor(rosto: MeshInstance3D, expressao: String) -> float:
	var formas := {"feliz": "Fcl_ALL_Fun", "bravo": "Fcl_ALL_Angry"} if _de_teste else {"feliz": "boca_sorriso", "bravo": "olho_bravo"}
	return rosto.get_blend_shape_value(rosto.find_blend_shape_by_name(formas[expressao]))


func _arquivos(pasta: String) -> Dictionary:
	var saida := {}
	for arquivo: String in Assador._arquivos_de(pasta):
		saida[arquivo] = FileAccess.get_md5(arquivo)
	return saida


func _quadros(quantos: int) -> void:
	for i: int in quantos:
		await _raiz.get_tree().process_frame


# --- Blocos ---

func _testar_receita_com_trajes() -> void:
	var d := {"versao": 1, "base": _bases[0].id, "trajes": {"festa": {"pecas": {"vestido": "vestido_f01"}, "cores": {"roupa": "#112233"}},
		"Com Espaço": {"pecas": {"cima": "x"}}, "sem_pecas": {"nome": "nada"}}}
	var r: ReceitaNpc = ReceitaNpc.de_dicionario(d)
	_ok(r.trajes.keys() == ["festa"] and r.avisos.size() == 2, "traje certo entra, os errados viram aviso: %s" % [r.avisos])
	_ok(ReceitaNpc.de_dicionario(r.para_dicionario()).trajes == r.trajes, "os trajes vão e voltam do arquivo")
	r.trajes = {}
	_ok(not r.para_dicionario().has("trajes"), "sem traje o campo nem aparece: receita antiga continua igual")
	r = ReceitaNpc.de_dicionario({"versao": 1, "base": _bases[0].id, "idade": "crianca",
		"trajes": {"festa": {"pecas": {"vestido": "vestido_f01"}, "emblema": {"desenho": "lua"}}}})
	_ok(r.trajes["festa"]["pecas"].is_empty() and not r.trajes["festa"].has("emblema") and r.guardado.has("adulto"), "criança: peça de adulto e emblema saem do traje também: %s" % [r.trajes])
	blocos += 1


func _testar_assar() -> void:
	var assador := Assador.new(PASTA)
	var receita := _completa()
	var antes := receita.para_dicionario()
	var sem_id := _receita(_bases[0], 5)
	sem_id.id = ""
	var r := await assador.assar(sem_id, {"montador": _montador(_bases[0])})
	_ok(not r.passa and r.motivos[0].contains("salva"), "receita sem id não assa, e o motivo diz o que fazer: %s" % r.texto())
	if _de_teste:
		r = await assador.assar(receita, {"montador": _montador(_bases[0]), "teste": false})
		_ok(not r.passa and Array(r.motivos).any(func(m: String) -> bool: return m.contains("VRoid")), "NPC do VRoid não sai como entrega: %s" % r.texto())
	_ok(_arquivos(PASTA).is_empty(), "o que não passou não deixou arquivo: %s" % [_arquivos(PASTA).keys()])
	r = await assador.assar(receita, {"montador": _montador(_bases[0])})
	_ok(r.passa and r.teste == _de_teste and r.cena == _cena_da_ana(), "a base própria sai para entrega, e a do VRoid como boneco de teste: %s" % r.texto())
	_ok(receita.para_dicionario() == antes, "a receita de quem pediu não muda")
	_ok(r.trajes == PackedStringArray(["festa"]), "o traje saiu junto: %s" % [r.avisos])
	if not r.passa:
		return
	medidas.append("assar com um traje: %d ms" % r.milissegundos)
	var primeiros := _arquivos(PASTA)
	var bytes := 0
	for arquivo: String in primeiros:
		bytes += FileAccess.get_size(arquivo)
	medidas.append("primeiro NPC com um traje: %.1f MB em %d arquivos; a cena, %d KB" % [bytes / 1048576.0, primeiros.size(), FileAccess.get_size(r.cena) / 1024])
	var dir := r.cena.get_base_dir()
	_ok(Entrega.o_que_falta_no_jogo(r.cena, _comum).is_empty(), "a cena só aponta para o que o jogo recebe")
	for usado: String in Entrega.usados_por(r.cena):
		_ok(usado.begins_with(PASTA) or usado.begins_with(Entrega.MTOON) or usado == Entrega.EXECUCAO + "npc.gd", "dependência da cena: %s" % usado)
	_ok(Conferencia.new().conferir_arquivo(r.cena).passa != _de_teste, "o arquivo diz se é de teste, e a conferência só deixa passar o de entrega")
	var ficha: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("ana_lucia.ficha.json")))
	_ok(ficha is Dictionary and ficha["id"] == ID and ficha["modulos"]["vida"]["campos"]["sonho"] == "ver o mar" and ficha.has("so_teste") == _de_teste, "a ficha está ao lado, com os módulos")
	_ok(ReceitaNpc.carregar(dir.path_join("ana_lucia.npc.json")).para_dicionario() == antes, "a receita está ao lado, igual")

	# Assar de novo, do zero e por cima, dá os mesmos arquivos.
	r = await assador.assar(receita, {"montador": _montador(_bases[0])})
	_ok(_arquivos(PASTA) == primeiros, "assar por cima dá os mesmos arquivos")
	_apagar(PASTA)
	r = await Assador.new(PASTA).assar(ReceitaNpc.de_dicionario(antes), {"montador": Montador.new(_montador(_bases[0]).catalogo)})
	var de_novo := _arquivos(PASTA)
	_ok(de_novo == primeiros, "assar do zero dá os mesmos arquivos: %s" % [primeiros.keys().filter(func(a: String) -> bool: return primeiros[a] != de_novo.get(a))])

	# Outra receita do mesmo NPC cai no mesmo caminho; quem usa a cena continua achando, pelo caminho e pelo UID.
	DirAccess.make_dir_recursive_absolute(FORA)
	var outra: ReceitaNpc = ReceitaNpc.de_dicionario(antes)
	outra.ficha["nome"] = "Beatriz"
	outra.cores["cabelo"] = Color("a8452a")
	outra.trajes = {}
	var cena := r.cena
	r = await assador.assar(outra, {"montador": _montador(_bases[0])})
	# Fora do editor o Godot não conta o UID de um arquivo; pôr nele o UID que ele já tem não muda nada.
	DirAccess.copy_absolute(cena, FORA.path_join("uid.scn"))
	ResourceSaver.set_uid(FORA.path_join("uid.scn"), Entrega.uid_de(cena))
	_ok(r.passa and r.cena == cena and FileAccess.get_md5(FORA.path_join("uid.scn")) == FileAccess.get_md5(cena), "mudar a receita e o nome mantém o caminho e o UID")
	_ok(FileAccess.get_md5(cena) != primeiros[cena] and not FileAccess.file_exists(dir.path_join("trajes/festa" + _fim)), "a cena é a nova, e o traje que saiu da receita foi embora")
	_ok(Assador.ler_estoque(_estoque).size() == 1, "o estoque tem uma linha só dele")
	var sobras := assador.limpar_sobras()
	_ok(sobras > 0 and Entrega.o_que_falta_no_jogo(cena, _comum).is_empty() and assador.limpar_sobras() == 0, "limpar tira só o que ninguém usa (%d)" % sobras)
	r = await assador.assar(receita, {"montador": _montador(_bases[0])})
	_ok(r.passa and FileAccess.get_md5(cena) == primeiros[cena], "voltar à receita de antes volta à cena de antes")
	blocos += 1


func _por(cena: String) -> Npc:
	return Npc.por(_raiz, ResourceLoader.load(cena, "PackedScene", ResourceLoader.CACHE_MODE_REPLACE)) as Npc


func _cena_da_ana() -> String:
	return PASTA.path_join("ana_lucia_%s/ana_lucia%s" % [ID, _fim])


func _testar_no_jogo() -> void:
	_ok(Npc.por(_raiz, "res://nao_existe.scn") == null, "caminho errado: sem NPC e sem erro")
	var inicio := Time.get_ticks_usec()
	var ana := _por(_cena_da_ana())
	medidas.append("ler do disco e pôr na cena, sem fio e sem tela: %.0f ms" % ((Time.get_ticks_usec() - inicio) / 1000.0))
	inicio = Time.get_ticks_usec()
	var outra := Npc.por(_raiz, _cena_da_ana()) as Npc
	medidas.append("pôr mais um igual (já lido): %.1f ms" % ((Time.get_ticks_usec() - inicio) / 1000.0))
	outra.free()
	_ok(ana.ficha()["nome"] == "Ana Lúcia" and ana.id() == ID and not ana.e_crianca(), "a ficha")
	_ok(ana.modulos()["vida"]["livres"]["Medo de"] == "gatos", "os módulos vêm inteiros")
	ana.ficha()["nome"] = "x"
	ana.modulos()["vida"]["campos"].clear()
	_ok(ana.ficha()["nome"] == "Ana Lúcia" and ana.modulos()["vida"]["campos"]["sonho"] == "ver o mar", "ler não deixa estragar")
	var com_script := ana.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n.get_script() != null)
	_ok(com_script.size() == 1 and com_script[0].name == "RostoVivo", "nada no NPC tem script além do rosto e da raiz: %s" % [com_script])

	# Igual ao montado na aba: ossos, repouso, pose e o tanto de malhas.
	var receita := _completa()
	var montador := _montador(_bases[0])
	var montado := montador.montar(receita)
	_raiz.add_child(montado)
	Assador.Poses.do_projeto().aplicar(montado, receita, _bases[0], montador.itens)
	var a := montado.find_child("GeneralSkeleton", true, false) as Skeleton3D
	var b := ana.esqueleto()
	var iguais := a.get_bone_count() == b.get_bone_count()
	for i: int in a.get_bone_count() if iguais else 0:
		if a.get_bone_name(i) != b.get_bone_name(i) or not a.get_bone_rest(i).is_equal_approx(b.get_bone_rest(i)) or not a.get_bone_pose(i).is_equal_approx(b.get_bone_pose(i)):
			if not a.get_bone_name(i) in ["Head", "LeftEye", "RightEye"]:
				iguais = false
				print("  osso diferente: ", a.get_bone_name(i))
	_ok(iguais, "os ossos, o repouso e a pose são os da aba")
	_ok(is_equal_approx(montado.scale.y, b.get_parent().scale.y) and a.position.is_equal_approx(b.position), "a altura e o salto também")
	_ok(montado.find_children("*", "MeshInstance3D", true, false).size() == ana.find_children("*", "MeshInstance3D", true, false).size(), "as mesmas malhas")
	# Na base própria a prévia já usa as molas do Godot; na do VRoid, as do importador.
	var molas_da_aba: int = montado.get_node(^"secondary").spring_bones.size() if _de_teste else (a.get_node(^"Molas") as SpringBoneSimulator3D).setting_count
	_ok(molas_da_aba > 0 and b.get_node(^"Molas").setting_count == molas_da_aba, "todas as molas vieram")

	# Rosto.
	var rosto := RostoVivo.achar_rosto(ana, _bases[0].rosto)
	_ok(rosto.mesh.get_blend_shape_count() < 40 and is_equal_approx(_valor(rosto, "feliz"), 0.6), "só as formas usadas, já na expressão da receita (%d formas)" % rosto.mesh.get_blend_shape_count())
	ana.expressao("bravo", 1.0, 0.0)
	_ok(is_equal_approx(_valor(rosto, "bravo"), 1.0), "troca de expressão")
	ana.expressao("não existe", 1.0, 0.0)
	_ok(is_zero_approx(_valor(rosto, "bravo")), "expressão que não existe é o neutro")
	_ok(ana.expressoes().size() == 8, "as 8 expressões")
	ana.piscar()
	await _quadros(2)
	ana.olhar_para(ana.global_position + Vector3(3, 1.4, 1))
	await _quadros(20)
	var olho := b.get_bone_pose_rotation(b.find_bone("LeftEye"))
	_ok(not olho.is_equal_approx(b.get_bone_rest(b.find_bone("LeftEye")).basis.get_rotation_quaternion()), "os olhos seguem o ponto")
	ana.parar_de_olhar()

	# Marcas: com as camadas da receita já pintadas, sem pintar de novo.
	var roupa := ana.find_children("*", "MeshInstance3D", true, false).filter(func(m: Node) -> bool: return m.has_meta(&"encaixe") and m.get_meta(&"encaixe") != "cabelo")[0] as MeshInstance3D
	_ok((roupa.get_active_material(0) as ShaderMaterial).shader.resource_path.begins_with(PASTA), "o shader que lê camadas já vem pronto, de arquivo")
	var pele := b.get_node(^"Body" if _de_teste else ^"Corpo") as MeshInstance3D
	var pintada: Variant = (pele.get_active_material(0) as ShaderMaterial).get_shader_parameter(&"camada_textura")
	_ok(pintada is Texture2D and str(pintada.resource_path).begins_with(PASTA), "a tatuagem já vem pintada")
	_ok(ana.marcar("não existe").contains("não conheço"), "marca que não existe diz por quê")
	_ok(ana.marcar("sujeira", 0.6).is_empty() and ana.marcas().has("sujeira"), "marca posta")
	var marcas := ana.get_node(^"Modelo/MarcasVivas")
	for i: int in 200:
		if marcas.pronto():
			break
		await _quadros(1)
	await _quadros(2)
	_ok((pele.get_active_material(0) as ShaderMaterial).get_shader_parameter(&"camada_textura") != pintada, "a sujeira entra na pele junto da tatuagem")
	ana.tirar_marca("sujeira")
	_ok(ana.marcas().is_empty(), "marca tirada")
	_ok(ana.marcar("ferido", 1.0).is_empty(), "ferido")
	ana.marcar("caido", 1.0)
	_ok(not (b.get_node(^"Molas") as SkeletonModifier3D).active, "caído, as molas param")
	ana.tirar_marca("caido")
	ana.tirar_marca("ferido")
	_ok((b.get_node(^"Molas") as SkeletonModifier3D).active, "de pé, as molas voltam")

	# Itens: o plugin e o jogo entendem os mesmos textos.
	var itens := Itens.new()
	var divergem := PackedStringArray()
	for id: String in itens.itens:
		for texto: String in [id, "um " + str(itens.itens[id].get("nome", id)) + " do avô"]:
			var achado := itens.achar(texto)
			var esperado := str(achado["id"]) if achado.has("partes") else ""
			var no_jogo := ItensVivos.achar(texto, _comum)
			if esperado != no_jogo and achado.has("partes"):
				divergem.append("%s: %s / %s" % [texto, esperado, no_jogo])
	_ok(divergem.is_empty(), "o texto do item dá o mesmo item no plugin e no jogo: %s" % divergem)
	_ok(ana.itens() == {"mao_direita": "espada"} and b.has_node(^"Encaixe_mao_direita/Item_espada"), "a espada já vem na mão: %s" % [ana.itens()])
	var braco := b.get_bone_pose_rotation(b.find_bone("RightLowerArm"))
	ana.tirar_item("mao_direita")
	_ok(not b.has_node(^"Encaixe_mao_direita") and not braco.is_equal_approx(b.get_bone_pose_rotation(b.find_bone("RightLowerArm"))), "sem a espada, o braço desce")
	_ok(ana.modulos()["equipamento"]["campos"]["mao_direita"] == "", "e o módulo diz que ele perdeu")
	_ok(ana.por_item("mao_direita", "Espada velha do avô").is_empty() and braco.is_equal_approx(b.get_bone_pose_rotation(b.find_bone("RightLowerArm"))), "pondo de novo, o braço volta ao lugar que o plugin deu")
	var na_aba := a.get_node(^"Encaixe_mao_direita/Item_espada") as MeshInstance3D
	var no_npc := b.get_node(^"Encaixe_mao_direita/Item_espada") as MeshInstance3D
	_ok(na_aba.transform.is_equal_approx(no_npc.transform), "a espada fica no mesmo lugar da mão que na aba")
	_ok(ana.por_item("capa", "mochila").is_empty() and ana.por_item("mao_esquerda", "escudo").is_empty() and b.has_node(^"Encaixe_mao_esquerda/Item_escudo"), "mochila nas costas e escudo no braço")
	_ok(ana.por_item("nariz", "espada").contains("não conheço o lugar") and ana.por_item("capa", "trono").contains("não conheço o item"), "pedido errado diz por quê")

	# Trajes.
	_ok(ana.trajes() == {"": "Roupa de sempre", "festa": "Roupa de festa"} and ana.vestir("praia").contains("não tem"), "os trajes que existem")
	var humanoides := range(50).map(func(i: int) -> String: return b.get_bone_name(i))
	ana.expressao("feliz", 0.5, 0.0)
	ana.marcar("sujeira", 0.4)
	b.set_bone_pose_rotation(b.find_bone("Spine"), Quaternion(Vector3.UP, 0.3))
	var malhas_antes := ana.find_children("*", "MeshInstance3D", true, false).size()
	var vestiu := []
	ana.vestiu.connect(func(t: String) -> void: vestiu.append(t))
	inicio = Time.get_ticks_usec()
	_ok(ana.vestir("festa").is_empty(), "pediu o traje")
	for i: int in 2000:
		if not vestiu.is_empty():
			break
		await _quadros(1)
	medidas.append("vestir outro traje: %.0f ms até aparecer" % ((Time.get_ticks_usec() - inicio) / 1000.0))
	_ok(vestiu == ["festa"] and ana.traje() == "festa", "o traje chegou")
	_ok(ana.esqueleto() == b and range(50).map(func(i: int) -> String: return b.get_bone_name(i)) == humanoides, "o esqueleto é o mesmo nó, com os ossos do corpo no lugar")
	_ok(b.get_bone_pose_rotation(b.find_bone("Spine")).is_equal_approx(Quaternion(Vector3.UP, 0.3)), "a pose do momento fica")
	_ok(ana.itens().size() == 3 and b.has_node(^"Encaixe_mao_direita/Item_espada") and ana.marcas().has("sujeira"), "os itens e as marcas ficam")
	rosto = RostoVivo.achar_rosto(ana, _bases[0].rosto)
	_ok(is_equal_approx(_valor(rosto, "feliz"), 0.5), "a expressão fica")
	var vestida := montador.montar(Assador.receita_do_traje(receita, "festa", _bases[0]))
	var da_aba := vestida.find_child("GeneralSkeleton", true, false) as Skeleton3D
	var nomes := func(s: Skeleton3D) -> Array:
		var lista := s.get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D).map(func(n: Node) -> String: return str(n.name))
		lista.sort()
		return lista
	_ok(nomes.call(da_aba) == nomes.call(b) and da_aba.get_bone_count() == b.get_bone_count(), "a roupa é a do traje, sem sobra da outra: %s / %s" % [nomes.call(da_aba), nomes.call(b)])
	_ok(b.get_children().filter(func(n: Node) -> bool: return n is SpringBoneSimulator3D).size() == 1, "um nó de molas só")
	vestida.free()
	_ok(ana.vestir_ja("").is_empty() and ana.traje().is_empty() and ana.find_children("*", "MeshInstance3D", true, false).size() == malhas_antes, "a roupa de sempre volta, na hora")
	_ok(ana.retrato() == null, "sem retratos assados, retrato() é null")
	montado.free()
	ana.free()
	blocos += 1


func _testar_estado() -> void:
	var ana := _por(_cena_da_ana())
	_ok(ana.estado() == {"formato": "fabrica_estado", "versao": 1, "npc": ID, "modulos": {}}, "nada mudou: estado vazio")
	ana.marcar("cicatriz", 1.0, {"lugar": "testa"})
	ana.tirar_item("mao_direita")
	ana.por_item("acessorio_1", "adaga")
	ana.mudar_modulo("vida", "sonho", "voltar para casa")
	ana.vestir_ja("festa")
	_ok(ana.salvar_estado(FORA) == OK, "estado gravado")
	var gravado := ana.estado()
	var do_plugin := EstadoNpc.carregar(FORA, ID) as EstadoNpc
	_ok(do_plugin != null and do_plugin.avisos.is_empty() and Dados.arrumar(do_plugin.para_dicionario()) == Dados.arrumar(gravado), "o plugin lê o estado do jogo, e o devolve igual: %s" % [[do_plugin.avisos, do_plugin.para_dicionario(), Dados.arrumar(gravado)] if do_plugin != null else null])
	_ok(ana.modulos() == do_plugin.modulos_atuais(_completa()), "os módulos de agora são os mesmos que o plugin calcula")
	ana.free()
	ana = _por(_cena_da_ana())
	_ok(ana.modulos()["vida"]["campos"]["sonho"] == "ver o mar", "outro NPC nasce como saiu da fábrica")
	_ok(ana.carregar_estado(FORA).is_empty(), "estado lido")
	for i: int in 2000:
		if ana.traje() == "festa":
			break
		await _quadros(1)
	_ok(ana.itens() == {"acessorio_1": "adaga"} and ana.marcas()["cicatriz"]["lugar"] == "testa" and ana.traje() == "festa" and Dados.arrumar(ana.estado()) == Dados.arrumar(gravado), "ele volta como estava: %s" % [ana.estado()])
	_ok(ana.por_estado({"npc": "outro_npc_qualquer"}).contains("outro NPC"), "estado de outro NPC não entra")
	_ok(ana.por_estado({"npc": ID}).is_empty() and ana.itens() == {"mao_direita": "espada"} and ana.marcas().is_empty(), "estado vazio: volta à receita")
	_ok(ana.por_estado({"npc": ID, "modulos": 3, "marcas": [1], "traje": "nenhum"}).contains("não tem o traje"), "estado estragado não derruba o jogo")
	ana.free()
	blocos += 1


func _testar_crianca() -> void:
	var lote := Lote.new()
	lote.iniciar({"quantidade": 1, "semente": 5, "sexo": "f", "perfil": "", "classe": "", "regiao": "", "etiquetas": [], "idade": "crianca"})
	var bia := lote.proximo()
	if bia == null:
		_ok(false, "o lote dá uma criança: %s" % lote.erro)
		return
	bia.id = "crianca_teste_a22"
	bia.ficha["nome"] = "Bia"
	bia.modulos["equipamento"] = {"versao": 1, "campos": {"mao_direita": "Espada", "capa": "Mochila"}}
	var infantil := bia.pecas.duplicate()
	infantil.erase("cabelo")
	bia.trajes = {"domingo": {"pecas": infantil, "cores": {"roupa": "#8fa6cc"}}, "adulto": {"pecas": _completa().pecas}, "faltando": {"pecas": {infantil.keys()[0]: infantil.values()[0]}}}
	var r := await Assador.new(PASTA).assar(bia, {"montador": _montador(_bases[0])})
	_ok(r.passa and r.trajes == PackedStringArray(["domingo"]), "criança: só o traje infantil completo é assado: %s" % r.texto())
	if not r.passa:
		return
	var npc := _por(r.cena)
	_ok(npc.e_crianca() and npc.itens() == {"capa": "mochila"} and not npc.modulos().get("equipamento", {}).get("campos", {}).has("mao_direita"), "a espada não sai na criança; a mochila sai")
	_ok(npc.por_item("mao_direita", "espada").contains("não é de criança") and npc.itens().size() == 1, "o jogo não põe arma na mão dela")
	_ok(npc.por_item("mao_direita", "livro").is_empty(), "um livro pode")
	_ok(npc.marcar("cicatriz", 1.0).contains("não é de criança") and npc.marcar("sujeira", 0.5).is_empty(), "nem marca de adulto")
	_ok(npc.vestir("adulto").contains("não tem"), "nem traje de adulto")
	npc.por_estado({"npc": bia.id, "modulos": {"equipamento": {"versao": 1, "campos": {"mao_direita": "Machado"}}}, "marcas": {"cicatriz": 1.0}})
	_ok(npc.itens() == {"capa": "mochila"} and npc.marcas().is_empty(), "nem por um estado editado à mão: %s" % [npc.itens()])
	# A roupa de um adulto posta no lugar do arquivo dela não entra.
	npc.dados["trajes"]["domingo"]["cena"] = _cena_da_ana()
	_ok(not npc.vestir_ja("domingo").is_empty() and npc.traje().is_empty(), "arquivo trocado por roupa de adulto não veste")
	npc.free()
	npc = _por(r.cena)
	_ok(npc.vestir_ja("domingo").is_empty() and npc.traje() == "domingo", "o traje dela veste")
	npc.free()
	# Receita de criança sem roupa completa não assa nem de teste.
	var sem := ReceitaNpc.de_dicionario(bia.para_dicionario()) as ReceitaNpc
	sem.id = "crianca_teste_b22"
	sem.pecas = {"cabelo": sem.pecas.get("cabelo", "")}
	r = await Assador.new(PASTA).assar(sem, {"montador": _montador(_bases[0])})
	_ok(not r.passa and r.texto().contains("roupa infantil"), "sem a roupa infantil completa não sai nada: %s" % r.texto())
	blocos += 1


func _testar_estoque() -> void:
	var estoque := Estoque.abrir(_estoque) as Estoque
	_raiz.add_child(estoque)
	_ok(estoque.npcs.size() == 2, "o estoque lê os dois NPCs")
	_ok(estoque.disponiveis({"idade": "crianca"}) == PackedStringArray(["crianca_teste_a22"]) and estoque.disponiveis({"idade": ["adulto", "velho"], "sexo": "f"}) == PackedStringArray([ID]), "filtra por idade e sexo")
	_ok(estoque.disponiveis({"etiquetas": ["famoso"]}).is_empty() and estoque.escolher({"perfil": "inexistente"}, 1).is_empty(), "sem ninguém assim, vazio")
	# Muitos falsos, para o sorteio.
	for i: int in 30:
		estoque.npcs["falso_%02d" % i] = {"id": "falso_%02d" % i, "perfil": "guarda", "cena": "res://nada.scn", "etiquetas": ["leal"] if i % 2 == 0 else []}
	var primeira: Array = range(30).map(func(i: int) -> String: return estoque.escolher({"perfil": "guarda"}, 100 + i))
	var unicos := {}
	for id: String in primeira:
		unicos[id] = true
	_ok(unicos.size() == 30 and estoque.escolher({"perfil": "guarda"}, 7).is_empty(), "sem repetir: 30 pedidos, 30 NPCs, e depois ninguém")
	for id: String in primeira:
		estoque.devolver(id)
	_ok(range(30).map(func(i: int) -> String: return estoque.escolher({"perfil": "guarda"}, 100 + i)) == primeira, "a mesma semente dá os mesmos, na mesma ordem")
	var chegaram := {}
	estoque.chegou.connect(func(id: String, npc: Node3D) -> void: chegaram[id] = npc)
	_ok(estoque.pedir({"idade": "adulto"}, 3) == ID and estoque.em_uso().has(ID), "pediu um adulto")
	estoque.pedir_este("falso_03")
	var pior := 0
	for i: int in 3000:
		if chegaram.size() == 2:
			break
		var t := Time.get_ticks_usec()
		await _quadros(1)
		pior = maxi(pior, Time.get_ticks_usec() - t)
	medidas.append("estoque: o quadro mais longo enquanto carrega, sem tela: %.1f ms" % (pior / 1000.0))
	_ok(chegaram.get(ID) is Npc and chegaram.has("falso_03") and chegaram["falso_03"] == null, "o NPC chega em segundo plano, e o que não existe chega vazio: %s" % [chegaram])
	if chegaram.get(ID) != null:
		var t := Time.get_ticks_usec()
		_raiz.add_child(chegaram[ID])
		medidas.append("estoque: pôr na árvore o que chegou: %.1f ms" % ((Time.get_ticks_usec() - t) / 1000.0))
		chegaram[ID].free()
	_ok(estoque.disponiveis({"idade": "adulto"}).is_empty(), "em uso, não volta a aparecer")
	estoque.free()
	blocos += 1


func _testar_longe() -> void:
	var camera := Camera3D.new()
	_raiz.add_child(camera)
	camera.make_current()
	var ana := _por(_cena_da_ana())
	var tocador := AnimationPlayer.new()
	var biblioteca := AnimationLibrary.new()
	var animacao := Animation.new()
	animacao.length = 1.0
	animacao.loop_mode = Animation.LOOP_LINEAR
	var trilha := animacao.add_track(Animation.TYPE_ROTATION_3D)
	animacao.track_set_path(trilha, ^"Modelo/GeneralSkeleton:Spine")
	animacao.rotation_track_insert_key(trilha, 0.0, Quaternion())
	animacao.rotation_track_insert_key(trilha, 0.5, Quaternion(Vector3.UP, 1.0))
	biblioteca.add_animation(&"andar", animacao)
	tocador.add_animation_library(&"", biblioteca)
	ana.add_child(tocador)
	ana.usar_animador(tocador)
	tocador.play(&"andar")
	var molas := ana.esqueleto().get_node(^"Molas") as SkeletonModifier3D
	var faixas: Array = Npc._ler_distancias()["faixas"]
	var andou := func(metros: float) -> int:
		ana.position = Vector3(0, 0, -metros)
		ana._conferir_distancia()
		var antes := -1.0
		var vezes := 0
		for i: int in 60:
			ana._process(1.0 / 60.0)
			if tocador.current_animation_position != antes:
				vezes += 1
				antes = tocador.current_animation_position
		return vezes
	ana.set_process(false)
	var perto: int = andou.call(2.0)
	_ok(perto == 60 and molas.active and ana._rosto.pisca_sozinho, "perto: todo quadro, com balanço (%d)" % perto)
	var meio: int = andou.call(float(faixas[1]["ate"]) - 2.0)
	_ok(absi(meio - int(faixas[1]["animacoes_por_segundo"])) <= 1 and molas.active and not ana._rosto.is_processing() and ana.esqueleto().modifier_callback_mode_process == Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL,
		"no meio: %d por segundo, com o balanço e o rosto no mesmo passo" % meio)
	var longe: int = andou.call(float(faixas[2]["ate"]) - 2.0)
	_ok(absi(longe - int(faixas[2]["animacoes_por_segundo"])) <= 1 and not molas.active and not ana._rosto.pisca_sozinho, "longe: %d animações por segundo, sem balanço nem piscar" % longe)
	ana.poupar_de_longe = false
	_ok(andou.call(100.0) == 60 and molas.active and ana._rosto.is_processing() and ana.esqueleto().modifier_callback_mode_process == Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_IDLE, "poupar_de_longe desligado: faz tudo em qualquer distância")
	ana.poupar_de_longe = true
	andou.call(100.0)
	_ok(not molas.active, "e volta a poupar")
	ana.vestir_ja("festa")
	_ok(not (ana.esqueleto().get_node(^"Molas") as SkeletonModifier3D).active, "o traje novo, de longe, também não balança")
	ana.usar_animador(null)
	_ok(tocador.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE, "o animador volta a andar sozinho")
	ana.free()
	camera.free()
	blocos += 1


## Uma base nossa de mentira, com a cabeça e o cabelo de verdade: o caminho inteiro da entrega, sem afrouxar nada.
func _base_nossa() -> PerfilDeBase:
	var origem := Configuracao.pasta_personagens().path_join("propria/feminino")
	DirAccess.make_dir_recursive_absolute(FORA.path_join("personagens"))
	for arquivo: String in ["cabeca.vrm", "cabelo_f101.vrm", "cabelo_f102.vrm"]:
		if DirAccess.copy_absolute(origem.path_join(arquivo), FORA.path_join("personagens").path_join(arquivo)) != OK:
			return null
	Dados.gravar(FORA.path_join("personagens/catalogo.json"), {"pecas": [
		{"nome": "cabeca", "tipo": "corpo", "procedencia": "propria_base"},
		{"nome": "cabelo_f101", "tipo": "cabelo", "procedencia": "propria_base"}, {"nome": "cabelo_f102", "tipo": "cabelo", "procedencia": "propria_base"}]})
	var base := PerfilDeBase.new()
	base.id = "propria_de_teste"
	base.entrega = true
	base.pasta = "personagens"
	base.arquivo_corpo = "cabeca.vrm"
	base.formato_peca = "{nome}.vrm"
	base.encaixes = PackedStringArray(["cabelo"])
	base.campos_com_item = _bases[0].campos_com_item
	base.pontos_de_encaixe = _bases[0].pontos_de_encaixe
	base.dedos_ao_segurar = _bases[0].dedos_ao_segurar
	base.rosto = {"piscar": ["olho_piscar_e", "olho_piscar_d"], "fecham": ["olho_piscar_e", "olho_piscar_d", "olho_sorrindo"],
		"limite_dos_olhos": [17.0, 11.0], "expressoes": "res://ferramentas/blender/propria/expressoes.json"}
	return base


func _testar_entrega() -> void:
	var base := _base_nossa()
	if base == null:
		print("A22: sem a cabeça própria neste computador, a entrega não foi testada")
		blocos += 1
		return
	var assador := Assador.new(PASTA)
	assador.bases.append(base)
	var montador := Montador.new(CatalogoPecas.new(base, FORA))
	var receita := ReceitaNpc.new()
	receita.usar_base(base)
	receita.id = "nossa_teste_a22"
	receita.ficha["nome"] = "Clara"
	receita.pecas["cabelo"] = "cabelo_f102"
	receita.expressao = "triste"
	receita.trajes = {"cabelo_preso": {"pecas": {"cabelo": "cabelo_f101"}}}
	var r := await assador.assar(receita, {"montador": montador})
	_ok(r.passa and not r.teste and r.cena.ends_with("/clara.scn"), "a base nossa, só com entrega = true, sai como entrega: %s" % r.texto())
	if not r.passa:
		return
	medidas.append("entrega nossa (cabeça e cabelo, com um traje) conferida e gravada: %d ms" % r.milissegundos)
	_ok(assador.conferencia.conferir_arquivo(r.cena, receita).passa, "o arquivo entregue passa sozinho na conferência")
	_ok(Entrega.usados_por(r.cena).size() > 3 and not Array(Entrega.usados_por(r.cena)).any(func(u: String) -> bool: return u.contains("teste/") or u.contains("vrm")), "a entrega não aponta para nada de teste nem do importador")
	var clara := _por(r.cena)
	var rosto := RostoVivo.achar_rosto(clara, base.rosto)
	_ok(rosto != null and is_equal_approx(rosto.get_blend_shape_value(rosto.find_blend_shape_by_name("sobrancelha_triste")), 1.0), "a expressão da receita, nas formas da nossa base")
	_ok(clara._rosto.limite_dos_olhos == Vector2(17, 11), "com o limite do olhar dela")
	clara.expressao("neutro", 1.0, 0.0)
	clara._rosto._piscando = 0.07
	clara._rosto._escrever_piscar(0.0)
	_ok(rosto.get_blend_shape_value(rosto.find_blend_shape_by_name("olho_piscar_e")) > 0.9 and rosto.get_blend_shape_value(rosto.find_blend_shape_by_name("olho_piscar_d")) > 0.9, "pisca com os dois olhos, uma forma para cada")
	_ok(clara.vestir_ja("cabelo_preso").is_empty() and clara.marcar("sujeira").contains("não aceita marcas"), "troca de traje; e base sem camadas diz que não aceita marca")
	clara.free()
	# Uma peça do VRoid no meio: nada muda no disco.
	var antes := _arquivos(PASTA)
	var catalogo := FORA.path_join("personagens/catalogo.json")
	Dados.gravar(catalogo, {"pecas": [{"nome": "cabeca", "tipo": "corpo", "procedencia": "propria_base"}, {"nome": "cabelo_f101", "tipo": "cabelo", "procedencia": "vroid"},
		{"nome": "cabelo_f102", "tipo": "cabelo", "procedencia": "propria_base"}]})
	r = await assador.assar(receita, {"montador": Montador.new(CatalogoPecas.new(base, FORA))})
	_ok(not r.passa and r.texto().contains("traje cabelo_preso") and _arquivos(PASTA) == antes, "peça do VRoid só num traje: não sai nada, e o que havia fica como estava: %s" % r.texto())
	# O arquivo já gravado é conferido também no que ele aponta.
	var intruso := Node3D.new()
	var malha := MeshInstance3D.new()
	malha.mesh = BoxMesh.new()
	malha.set_meta(&"origem", [{"peca": "caixa", "origem": "propria_desenho"}])
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = "shader_type spatial;"
	DirAccess.make_dir_recursive_absolute(PASTA.path_join("fora"))
	ResourceSaver.save(material.shader, PASTA.path_join("fora/meu.gdshader"))
	material.shader = load(PASTA.path_join("fora/meu.gdshader"))
	malha.material_override = material
	malha.set_meta(&"de_onde", "C:/coisas/minhas.png")
	intruso.add_child(malha)
	var gravado := Entrega.gravar(intruso, receita, PASTA.path_join("intruso.scn"), assador.conferencia, PASTA.path_join("_comum"))
	_ok(not gravado.passa and gravado.texto().contains("meu.gdshader") and gravado.texto().contains("C:/coisas") and not FileAccess.file_exists(PASTA.path_join("intruso.scn")), "cena que aponta para fora, ou guarda caminho do PC, não sai: %s" % gravado.texto())
	intruso.free()
	_apagar(PASTA.path_join("fora"))
	blocos += 1


func _testar_pacote() -> void:
	var assador := Assador.new(PASTA)
	var jogo := FORA.path_join("jogo")
	_ok(not assador.pacote(jogo, PackedStringArray(["quem_nao_existe"]))["erro"].is_empty(), "pacote com NPC que não existe diz que não há")
	var levado := assador.pacote(jogo)
	_ok(levado["erro"].is_empty(), "pacote de entrega: %s" % levado["erro"])
	if not levado["erro"].is_empty():
		return
	var arquivos := Array(Assador._arquivos_de(jogo)).map(func(a: String) -> String: return a.trim_prefix(jogo + "/"))
	var demais := arquivos.filter(func(a: String) -> bool:
		return not (a.begins_with("addons/fabrica_personagens/execucao/") or a.begins_with("addons/Godot-MToon-Shader/") or a == "addons/vrm/LICENSE" or a.begins_with(PASTA.trim_prefix("res://") + "/")))
	_ok(demais.is_empty(), "nada além do que o jogo recebe: %s" % [demais])
	_ok(not arquivos.any(func(a: String) -> bool: return a.contains("teste.") and not a.contains("teste_a22")) and not arquivos.any(func(a: String) -> bool: return a.contains("_comum_teste")), "nenhum boneco de teste vai na entrega")
	_ok(not arquivos.any(func(a: String) -> bool: return a.contains("Shader/plugin") or a.contains("inspector")), "do MToon, só os shaders usados")
	var creditos := FileAccess.get_file_as_string(jogo.path_join(PASTA.trim_prefix("res://")).path_join("CREDITOS.txt"))
	_ok(creditos.contains("Masataka SUMI") and creditos.contains("V-Sekai") and creditos.contains("VRM Consortium") and creditos.contains("AS IS"), "os créditos têm as duas licenças")
	for script: String in arquivos.filter(func(a: String) -> bool: return a.ends_with(".gd")):
		var texto := FileAccess.get_file_as_string(jogo.path_join(script))
		_ok(not texto.contains("preload(\"..") and not texto.contains("Editor"), "%s não usa nada do plugin nem do editor" % script)
	medidas.append("pacote da nossa: %d arquivos, %.1f MB" % [levado["arquivos"], levado["bytes"] / 1048576.0])
	levado = assador.pacote(FORA.path_join("jogo_de_teste"), PackedStringArray([ID]), _de_teste)
	_ok(levado["erro"].is_empty() and Array(Assador._arquivos_de(FORA.path_join("jogo_de_teste"))).any(func(a: String) -> bool: return a.ends_with("SO_TESTE.txt")) == _de_teste, "só o pacote de teste sai marcado: %s" % levado["erro"])
	var segundo := assador.pacote(FORA.path_join("jogo_de_teste"), PackedStringArray(["crianca_teste_a22"]), _de_teste)
	_ok(segundo["erro"].is_empty() and Assador.ler_estoque(FORA.path_join("jogo_de_teste").path_join(_estoque.trim_prefix("res://"))).size() == 2, "levar mais um NPC não tira do jogo o que já estava lá")
	medidas.append("pacote de um NPC: %d arquivos, %.1f MB" % [levado["arquivos"], levado["bytes"] / 1048576.0])
	blocos += 1


## Os botões "Assar" das abas NPC e Lote.
func _testar_abas() -> void:
	var painel := Painel.new()
	painel.arquivo_historico = FORA.path_join("historico.json")
	painel.arquivo_favoritos = FORA.path_join("favoritos.json")
	_raiz.add_child(painel)
	painel.ao_abrir()
	painel.assar.pasta_npcs = PASTA.path_join("aba")
	painel.lote.assar.pasta_npcs = PASTA.path_join("aba")
	painel.lote.pasta_receitas = FORA.path_join("receitas")
	# A 21 dá, na base própria, um NPC que a conferência de origem barra por engano (docs/DUVIDAS_DEV.md, pergunta 65).
	painel.sortear_com(22)
	var arquivo := FORA.path_join("da_aba.npc.json")
	_ok(await painel.assar_npc() == null and painel._assar_ao_salvar and painel._situacao.text.contains("Salve"), "NPC sem arquivo: pede para salvar antes")
	painel._dialogo_salvar.canceled.emit()
	painel.salvar_receita(arquivo)
	await _quadros(3)
	_ok(not painel.assar.assando(), "desistiu de salvar: salvar depois não assa")
	painel._dialogo_salvar.hide()
	painel.assar_npc()
	_ok(painel.assar.assando() and painel.assar.visible and painel._botao_assar.disabled, "assando, com a barra à vista")
	var feito: Array = await painel.assar.terminou
	await _quadros(1)
	_ok(feito.size() == 1 and feito[0].passa and FileAccess.file_exists(feito[0].cena) and not painel.assar.visible and not painel._botao_assar.disabled, "o NPC da tela saiu: %s" % feito[0].texto())
	_ok(painel._situacao.text.contains("boneco de teste") == _de_teste, "e a aba diz se é só de teste: %s" % painel._situacao.text)
	painel.pintar("cabelo", Color("a8452a"))
	var de_novo: RefCounted = await painel.assar_npc()
	_ok(de_novo != null and de_novo.get(&"cena") == feito[0].cena and not painel.tem_mudancas() and ReceitaNpc.carregar(arquivo).cores["cabelo"] == Color("a8452a"), "mudou e assou: a receita é gravada, e a cena é a mesma")
	painel.assar_npc()
	painel.assar.cancelar()
	feito = await painel.assar.terminou
	await _quadros(1)
	_ok(feito[0].cancelou and painel.assar.ultimo_aviso.is_empty() and painel._situacao.text.contains("cancelado") and FileAccess.file_exists(de_novo.get(&"cena")), "cancelar no meio não estraga o que havia nem abre aviso: %s" % painel._situacao.text)

	var aba := painel.lote
	aba._quantidade.value = 3
	aba._semente.text = "7"
	aba.gerar()
	await aba.terminou
	_ok((await aba.assar_marcados()).is_empty() and aba._situacao.text.contains("marcar"), "sem marcados, diz o que fazer")
	aba.marcar(0, true)
	aba.marcar(2, true)
	# Um dos dois não passa: a janela diz por quê, e o outro sai.
	aba.salvar_marcados()
	var ruim := ReceitaNpc.carregar(aba.itens()[2]["caminho"]) as ReceitaNpc
	ruim.base = "base_que_nao_existe"
	ruim.salvar(aba.itens()[2]["caminho"])
	feito = await aba.assar_marcados()
	_ok(feito.size() == 2 and feito[0].passa and not feito[1].passa and aba.assar.ultimo_aviso.contains("base_que_nao_existe"), "os marcados do lote: o que passa sai, o que não passa é explicado: %s" % aba.assar.ultimo_aviso)
	_ok(aba._situacao.text.contains("1 não passou") and not aba.gerando() and not aba._botao_assar.disabled, "a situação resume: %s" % aba._situacao.text)
	aba.assar_marcados()
	aba.assar.cancelar()
	feito = await aba.assar.terminou
	await _quadros(1)
	_ok(feito.size() == 1 and feito[0].cancelou and aba._situacao.text.contains("cancelado"), "cancelar para o lote")
	painel.free()
	blocos += 1
