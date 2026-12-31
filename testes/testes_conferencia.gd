extends RefCounted
## Testes da A22.3: a conferência de roupa acha o furo que se faz de propósito, não acusa a roupa da vila, não muda o NPC que
## confere e avisa sem impedir de assar. Chamado pelo testar.gd, ou sozinho por testar_conferencia.gd. Sem tela: das fotos, só
## a folha é conferida aqui.

const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const PerfilDeBase := preload("res://addons/fabrica_personagens/nucleo/perfil_de_base.gd")
const CatalogoPecas := preload("res://addons/fabrica_personagens/nucleo/catalogo_pecas.gd")
const ReceitaNpc := preload("res://addons/fabrica_personagens/nucleo/receita_npc.gd")
const Montador := preload("res://addons/fabrica_personagens/nucleo/montador.gd")
const Infancia := preload("res://addons/fabrica_personagens/nucleo/infancia.gd")
const Camadas := preload("res://addons/fabrica_personagens/nucleo/camadas.gd")
const Poses := preload("res://addons/fabrica_personagens/nucleo/poses.gd")
const Assador := preload("res://addons/fabrica_personagens/nucleo/assador.gd")
const Conferencia := preload("res://addons/fabrica_personagens/nucleo/conferencia_de_roupa.gd")
const Executor := preload("res://addons/fabrica_personagens/nucleo/executor_de_pedido.gd")
const Fotos := preload("res://addons/fabrica_personagens/painel/fotos_da_conferencia.gd")
const AssarPainel := preload("res://addons/fabrica_personagens/painel/assar_painel.gd")

const BLOCOS := 6
const PASTA := "res://npcs/_teste_conferencia"
const ID := "npc_de_teste_a223"
const VILA := {"f": ["rosto_f102", "cabelo_f103", "cima_f101", "baixo_f101", "calcado_f101"],
	"m": ["rosto_m102", "cabelo_m103", "cima_m101", "baixo_m101", "calcado_m101"]}

var total := 0
var falhas := 0
var blocos := 0
var _raiz: Node
var _montadores: Dictionary[String, Montador] = {}


func _init(raiz: Node = null) -> void:
	_raiz = raiz


## A suíte inteira roda com os bonecos de teste, que escondem a base própria: aqui a chave sai, e volta como estava.
func rodar() -> void:
	var antes := Configuracao.bonecos_de_teste
	Configuracao.bonecos_de_teste = false
	await _rodar()
	Configuracao.bonecos_de_teste = antes


func _rodar() -> void:
	for base: PerfilDeBase in Configuracao.carregar_bases():
		if base.fonte == "propria":
			_montadores[base.sexo] = Montador.new(CatalogoPecas.new(base, Configuracao.pasta_personagens()))
	_testar_dados()
	if _montadores.size() < 2 or not FileAccess.file_exists(_montadores["f"].catalogo.caminho_corpo()):
		print("AVISO: sem a base própria gerada (ferramentas/blender/propria/README.md); da A22.3, só os dados foram conferidos")
		blocos = BLOCOS
		return
	await _testar_vila()
	await _testar_furo()
	await _testar_nada_muda()
	await _testar_crianca()
	await _testar_assar()


func _ok(condicao: bool, texto: String) -> void:
	total += 1
	if not condicao:
		falhas += 1
		print("FALHOU: ", texto)


func _receita(sexo: String) -> ReceitaNpc:
	var r := ReceitaNpc.new()
	r.usar_base(_montadores[sexo].catalogo.perfil)
	for id: String in VILA[sexo]:
		r.pecas[id.get_slice("_", 0)] = id
	r.cores["pele"] = Color("ecc3a0")
	r.cores["roupa"] = Color("#8a2f2f")
	r.cores["calca"] = Color("#2f3f7a")
	return r


func _no_palco(r: ReceitaNpc) -> Node3D:
	var personagem := _montadores[r.sexo].montar(r)
	if personagem != null:
		_raiz.add_child(personagem)
		await _raiz.get_tree().process_frame
	return personagem


## Empurra para fora a malha do encaixe (ou a pele, ""), como faria uma peça malfeita.
func _inchar(personagem: Node3D, encaixe: String, metros: float) -> void:
	for no: MeshInstance3D in personagem.find_children("*", "MeshInstance3D", true, false):
		if no.skin == null or str(no.get_meta(Camadas.META_ENCAIXE, "")) != encaixe or no.mesh.get_blend_shape_count() > 0:
			continue
		var nova := ArrayMesh.new()
		for s: int in no.mesh.get_surface_count():
			var listas := no.mesh.surface_get_arrays(s)
			var pontos: PackedVector3Array = listas[Mesh.ARRAY_VERTEX]
			for i: int in pontos.size():
				pontos[i] += listas[Mesh.ARRAY_NORMAL][i] * metros
			listas[Mesh.ARRAY_VERTEX] = pontos
			nova.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, listas, [], {}, no.mesh.surface_get_format(s))
			nova.surface_set_material(s, no.mesh.surface_get_material(s))
		no.mesh = nova


# --- Blocos ---

func _testar_dados() -> void:
	var c := Conferencia.new()
	var r := ReceitaNpc.new()
	_ok(Array(c.poses_de(r)) == ["", "passo", "sentado", "bracos_cima"], "confere parado e nas três poses de aperto: %s" % [c.poses_de(r)])
	_ok(c._poses.erros.is_empty(), "o arquivo das poses de aperto está certo: %s" % [c._poses.erros])
	for id: String in ["passo", "sentado", "bracos_cima"]:
		_ok(not (Poses.do_projeto() as Poses).conhece(id), "%s não aparece entre as poses da aba" % id)
	var r_vazio := Conferencia.Resultado.new()
	for dados: Array in [[9.0, "coxa", "sentado", false], [5.0, "coxa", "andando", false], [4.0, "pé", "andando", false], [0.2, "mão", "parado", true]]:
		var a := Conferencia.Achado.new()
		a.de = "baixo_x"
		a.por = "cima_x"
		a.nome_de = "Calça"
		a.nome_por = "Túnica"
		a.cm2 = dados[0]
		a.lugar = dados[1]
		a.nome_da_pose = dados[2]
		a.lasca = dados[3]
		r_vazio.achados.append(a)
	_ok(Array(r_vazio.avisos()) == ["roupa: Calça aparece através de Túnica, até 9 cm²: coxa (sentado, andando); pé (andando)"],
		"um aviso por par de peças, com lugares e poses, sem a lasca: %s" % [r_vazio.avisos()])
	_ok(r_vazio.lascas() == 1, "a lasca fica anotada")
	var tiras: Array[Image] = []
	for i: int in Fotos.POR_FOLHA + 1:
		tiras.append(Image.create_empty(60, 10, false, Image.FORMAT_RGB8))
	var folhas := Fotos.folhas(tiras)
	_ok(folhas.size() == 2 and folhas[0].get_size() == Vector2i(120, 100) and folhas[1].get_size() == Vector2i(60, 10),
		"20 tiras por folha, em duas colunas: %s" % [folhas.map(func(f: Image) -> Vector2i: return f.get_size())])
	var opcoes := Executor.new()._ler_argumentos(PackedStringArray(["1 guarda", "--sem-conferir"]))
	_ok(opcoes["sem_conferir"] == true and str(opcoes.get("erro", "")).is_empty(), "o pedido aceita --sem-conferir")
	blocos += 1


## A roupa aprovada, no corpo em que foi feita, não pode ser acusada: aviso à toa ensina a ignorar aviso.
func _testar_vila() -> void:
	var c := Conferencia.new()
	for sexo: String in ["f", "m"]:
		var r := _receita(sexo)
		var no := await _no_palco(r)
		var achou := c.conferir(no, r, _montadores[sexo])
		var fora := achou.a_ver().filter(func(a: Conferencia.Achado) -> bool: return a.pose != "sentado")
		_ok(fora.is_empty(), "%s: a roupa da vila passa parada, andando e de braços para cima: %s" % [sexo, achou.avisos()])
		no.free()
	blocos += 1


func _testar_furo() -> void:
	var c := Conferencia.new()
	for sexo: String in ["f", "m"]:
		var r := _receita(sexo)
		# Com uma forma, por menor que seja, o repouso é o de outro corpo, com as peças inteiras.
		r.formas = {"peso_geral": 0.02}
		var montador := _montadores[sexo]
		var no := await _no_palco(r)
		_inchar(no, "baixo", 0.015)
		var achou := c.conferir(no, r, montador).a_ver()
		_ok(achou.any(func(a: Conferencia.Achado) -> bool: return a.de == r.pecas["baixo"] and a.pose == ""),
			"%s: a calça inchada fura o que está por cima dela: %s" % [sexo, achou.map(func(a: Conferencia.Achado) -> String: return a.texto())])
		no.free()

		# Sem as máscaras a pele inteira está lá, e inchada ela fura a roupa toda.
		montador.usar_mascaras = false
		r.formas.clear()
		no = await _no_palco(r)
		_inchar(no, "", 0.012)
		achou = c.conferir(no, r, montador).a_ver()
		var da_pele := achou.filter(func(a: Conferencia.Achado) -> bool: return a.de == Conferencia.PELE)
		_ok(da_pele.size() > 3 and da_pele[0].cm2 > 50.0, "%s: a pele inchada fura a roupa: %d achados" % [sexo, da_pele.size()])
		_ok(da_pele.all(func(a: Conferencia.Achado) -> bool: return a.mm > 0.0 and not a.lugar.is_empty() and a.rumo.is_normalized()),
			"%s: todo achado diz o lugar, a altura e de onde se vê" % sexo)
		_ok(range(1, achou.size()).all(func(i: int) -> bool: return achou[i - 1].cm2 >= achou[i].cm2), "%s: do maior para o menor" % sexo)
		montador.usar_mascaras = true
		no.free()
	blocos += 1


func _testar_nada_muda() -> void:
	var c := Conferencia.new()
	var r := _receita("m")
	r.formas = {"peso_geral": 0.8}
	r.modulos = {"equipamento": {"versao": 1, "campos": {"mao_direita": "espada"}}}
	r.pecas["ombros"] = "nao_existe"
	var montador := _montadores["m"]
	var no := await _no_palco(r)
	var esqueleto := no.find_child(montador.catalogo.perfil.nome_esqueleto, true, false) as Skeleton3D
	var pose := func() -> Array: return range(esqueleto.get_bone_count()).map(func(i: int) -> Transform3D: return esqueleto.get_bone_pose(i))
	var antes: Array = pose.call()
	var avisos := montador.avisos.duplicate()
	var mover: Callable = montador.mover_ponto
	var metas := no.get_meta_list()
	var primeira := c.conferir(no, r, montador)
	_ok(not avisos.is_empty() and montador.avisos == avisos, "os avisos do montador continuam os do NPC")
	_ok(mover.is_valid() and montador.mover_ponto == mover, "o lugar dos itens continua o do corpo do NPC")
	_ok(no.get_meta_list() == metas, "nenhuma marca a mais no personagem")
	var depois: Array = pose.call()
	_ok(range(antes.size()).all(func(i: int) -> bool: return antes[i] == depois[i]), "os ossos voltam para onde estavam")
	var segunda := c.conferir(no, r, montador)
	var textos := func(x: Conferencia.Resultado) -> Array: return x.achados.map(func(a: Conferencia.Achado) -> String: return a.texto())
	_ok(textos.call(primeira) == textos.call(segunda), "conferir de novo dá o mesmo")
	no.free()
	blocos += 1


func _testar_crianca() -> void:
	var c := Conferencia.new()
	for sexo: String in ["f", "m"]:
		var montador := _montadores[sexo]
		var r := _receita(sexo)
		r.catalogo = montador.catalogo.versoes.atual()
		r = Infancia.virar_crianca(r, montador.catalogo)
		var no := await _no_palco(r)
		_ok(no != null, "%s: a criança monta, com a roupa infantil completa: %s" % [sexo, montador.avisos])
		if no == null:
			continue
		var achou := c.conferir(no, r, montador)
		_ok(achou.milissegundos > 0 and achou.a_ver().all(func(a: Conferencia.Achado) -> bool: return a.pose == "sentado" or a.pose == "bracos_cima"),
			"%s: a criança passa parada e andando: %s" % [sexo, achou.avisos()])
		no.free()
	blocos += 1


func _testar_assar() -> void:
	_apagar(PASTA)
	var r := _receita("m")
	r.id = ID
	r.ficha["nome"] = "Beto"
	r.formas = {"peso_geral": 1.0}
	r.trajes = {"armadura": {"nome": "Armadura", "pecas": {"cima": "cima_m51", "baixo": "baixo_m101", "calcado": "calcado_m101"}}}
	var com := Assador.new(PASTA)
	com.pasta_da_conferencia = PASTA.path_join("fotos")
	var feito := await com.assar(r)
	_ok(feito.passa, "NPC com aviso de roupa sai do mesmo jeito: %s" % feito.texto())
	_ok(not feito.roupa.is_empty() and Array(feito.roupa).any(func(a: String) -> bool: return a.begins_with("traje armadura: roupa: ")),
		"o aviso diz de que traje é: %s" % [feito.roupa])
	_ok(feito.texto().contains("aviso: " + feito.roupa[0]) and feito.fotos.is_empty(), "o texto traz o aviso, e sem tela não há foto")
	_ok(AssarPainel.resumo([feito], 1, PASTA).contains("Roupa atravessando em 1"), "a aba também diz: %s" % AssarPainel.resumo([feito], 1, PASTA))
	_ok(com.gravar_folhas().is_empty() and not DirAccess.dir_exists_absolute(com.pasta_da_conferencia), "sem foto não há folha")
	var arquivos := func() -> Dictionary:
		var lista := {}
		for arquivo: String in Assador._arquivos_de(PASTA):
			lista[arquivo] = FileAccess.get_md5(arquivo)
		return lista
	var conferido: Dictionary = arquivos.call()
	_apagar(PASTA)
	var sem := await Assador.new(PASTA).assar(r, {"conferir_roupa": false})
	_ok(sem.passa and sem.roupa.is_empty(), "com conferir_roupa = false não procura")
	_ok(arquivos.call() == conferido and not conferido.is_empty(), "conferir não muda nem um byte do que é gravado")
	var so_conferir := await Assador.new(PASTA).conferir_roupa(r)
	_ok(so_conferir.passa and so_conferir.roupa == feito.roupa and so_conferir.cena.is_empty(), "conferir sem assar acha o mesmo")
	_ok(arquivos.call() == conferido, "e não grava nada")
	_ok(Assador._conferir_a_roupa(false, {}) and not Assador._conferir_a_roupa(true, {}), "entrega é conferida; boneco de teste, só se pedirem")
	_apagar(PASTA)
	blocos += 1


func _apagar(pasta: String) -> void:
	if not DirAccess.dir_exists_absolute(pasta):
		return
	for arquivo: String in DirAccess.get_files_at(pasta):
		DirAccess.remove_absolute(pasta.path_join(arquivo))
	for sub: String in DirAccess.get_directories_at(pasta):
		_apagar(pasta.path_join(sub))
	DirAccess.remove_absolute(pasta)
