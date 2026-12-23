extends SceneTree
## Testes sem tela do núcleo do plugin.
##   godot --headless --path . --script testes/testar.gd
## Os de modelo precisam da pasta personagens/ e do importador; sem eles, são pulados.

const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const PerfilDeBase := preload("res://addons/fabrica_personagens/nucleo/perfil_de_base.gd")
const CatalogoPecas := preload("res://addons/fabrica_personagens/nucleo/catalogo_pecas.gd")
const ReceitaNpc := preload("res://addons/fabrica_personagens/nucleo/receita_npc.gd")
const CarregadorModelo := preload("res://addons/fabrica_personagens/nucleo/carregador_modelo.gd")
const Montador := preload("res://addons/fabrica_personagens/nucleo/montador.gd")

var _falhas := 0
var _total := 0
var _blocos_terminados := 0


func _initialize() -> void:
	var bases := Configuracao.carregar_bases()
	_testar_receita()
	for perfil: PerfilDeBase in bases:
		_testar_base(perfil)
	# Um erro de script aborta a função sem derrubar o teste; aqui ele aparece.
	_ok(_blocos_terminados == 1 + bases.size(), "algum bloco de teste parou no meio")
	print("RESULTADO: %d verificações, %d falhas" % [_total, _falhas])
	quit(1 if _falhas > 0 else 0)


func _ok(condicao: bool, texto: String) -> void:
	_total += 1
	if not condicao:
		_falhas += 1
		print("FALHOU: ", texto)


func _testar_receita() -> void:
	var bases := Configuracao.carregar_bases()
	_ok(bases.size() == 2, "duas bases do VRoid")
	var perfil := bases[0]
	var r := ReceitaNpc.new()
	r.usar_base(perfil)
	r.semente = 4294967295
	r.vestir("cima", "cima_x", perfil)
	r.vestir("baixo", "baixo_x", perfil)
	r.vestir("calcado", "calcado_x", perfil)
	r.vestir("vestido", "vestido_x", perfil)
	_ok(r.pecas.keys() == ["calcado", "vestido"], "vestido tira cima e baixo: %s" % r.pecas)
	r.vestir("cima", "cima_x", perfil)
	_ok(not r.pecas.has("vestido"), "cima tira o vestido (conflito nos dois sentidos)")
	r.vestir("cima", "", perfil)
	_ok(not r.pecas.has("cima"), "id vazio tira a peça")
	r.cores["cabelo"] = Color("#a03010")
	r.formas["peso"] = 0.25
	r.ficha["nome"] = "Conceição"
	r.travas = ["cabelo"]
	r.desconhecidos = {"do_futuro": {"a": "b"}}
	var caminho := OS.get_temp_dir().path_join("fabrica_teste_%d/npc.npc.json" % OS.get_process_id())
	_ok(r.salvar(caminho) == OK, "salvar")
	_ok(r.salvar(caminho) == OK, "salvar por cima")
	var l: ReceitaNpc = ReceitaNpc.carregar(caminho)
	_ok(l != null and l.para_dicionario() == r.para_dicionario(), "salvar e carregar dá a mesma receita")
	_ok(l != null and l.avisos.is_empty(), "receita boa não gera aviso")
	_ok(not FileAccess.file_exists(caminho + ".novo"), "não sobra arquivo temporário")
	DirAccess.remove_absolute(caminho)
	DirAccess.remove_absolute(caminho.get_base_dir())
	_ok(ReceitaNpc.carregar(caminho) == null, "arquivo que não existe")
	var ruim: ReceitaNpc = ReceitaNpc.de_dicionario({
		"versao": 99, "base": 3, "pecas": ["x"], "cores": {"pele": "azul"}, "formas": {"peso": 7},
		"semente": "abc", "ficha": null,
	})
	_ok(ruim.avisos.size() == 6, "receita torta vira avisos, não erro: %s" % ruim.avisos)
	_ok(ruim.formas["peso"] == 1.0, "forma presa entre -1 e 1")
	_blocos_terminados += 1


func _testar_base(perfil: PerfilDeBase) -> void:
	var catalogo := CatalogoPecas.new(perfil, Configuracao.pasta_personagens())
	if not catalogo.erro.is_empty() or not CarregadorModelo.falta_importador().is_empty():
		print("PULADO %s: %s %s" % [perfil.id, catalogo.erro, CarregadorModelo.falta_importador()])
		_blocos_terminados += 1
		return
	print("%s: %d peças" % [perfil.id, catalogo.total()])
	var montador := Montador.new(catalogo)
	var r := ReceitaNpc.new()
	r.usar_base(perfil)
	var nu := montador.montar(r)
	_ok(nu != null, "corpo sozinho abre")
	var ossos_corpo: int = _esqueleto(nu).get_bone_count()
	_ok(is_zero_approx(_esqueleto(nu).position.y), "descalço fica no chão")
	nu.free()

	var conferidas := 0
	for encaixe: String in perfil.encaixes:
		for peca: CatalogoPecas.Peca in catalogo.do_encaixe(encaixe):
			_ok(FileAccess.file_exists(peca.caminho), "arquivo de %s" % peca.id)
			_ok(FileAccess.file_exists(peca.caminho_previa), "prévia de %s" % peca.id)
			r.pecas.clear()
			r.vestir(encaixe, peca.id, perfil)
			_conferir(montador, r, peca.id, peca.salto_mm)
			conferidas += 1
	_ok(conferidas == catalogo.total(), "todas as peças conferidas")

	# Peças com ossos de mesmo nome, juntas.
	r.pecas.clear()
	for encaixe: String in ["cabelo", "cima", "baixo", "calcado"]:
		r.vestir(encaixe, catalogo.do_encaixe(encaixe)[3].id, perfil)
	_conferir(montador, r, "traje completo", catalogo.peca(r.pecas["calcado"]).salto_mm)

	r.pecas = {"cima": "nao_existe", "chapeu": "x"}
	var com_aviso := montador.montar(r)
	_ok(com_aviso != null and montador.avisos.size() == 2, "peça e encaixe errados viram aviso")
	_ok(_esqueleto(com_aviso).get_bone_count() == ossos_corpo, "nada sobra da roupa anterior")
	com_aviso.free()
	_blocos_terminados += 1


func _conferir(montador: Montador, r: ReceitaNpc, nome: String, salto_mm: float) -> void:
	var npc := montador.montar(r)
	_ok(npc != null and montador.avisos.is_empty(), "%s montou sem aviso: %s" % [nome, montador.avisos])
	if npc == null:
		return
	var esqueleto := _esqueleto(npc)
	_ok(is_equal_approx(esqueleto.position.y, salto_mm / 1000.0), "%s: altura do salto" % nome)
	for no: Node in esqueleto.get_children():
		var malha := no as MeshInstance3D
		if malha == null:
			continue
		_ok(malha.get_node_or_null(malha.skeleton) == esqueleto, "%s: %s no esqueleto comum" % [nome, malha.name])
		for i: int in malha.mesh.get_surface_count():
			var material := malha.mesh.surface_get_material(i) as ShaderMaterial
			_ok(material != null and material.shader.resource_path.get_file().begins_with("mtoon"),
				"%s: material %d é MToon" % [nome, i])
		var soltos := 0
		for i: int in malha.skin.get_bind_count():
			if esqueleto.find_bone(malha.skin.get_bind_name(i)) < 0:
				soltos += 1
		_ok(soltos == 0, "%s: %d ossos da pele fora do esqueleto" % [nome, soltos])
	var secundario := npc.get_node_or_null(^"secondary")
	var molas: Variant = secundario.get(&"spring_bones") if secundario != null else null
	if molas != null:
		for mola: Resource in molas:
			for junta: String in mola.joint_nodes:
				_ok(junta.is_empty() or esqueleto.find_bone(junta) >= 0, "%s: junta %s" % [nome, junta])
	npc.free()


func _esqueleto(npc: Node3D) -> Skeleton3D:
	return npc.get_node(^"%GeneralSkeleton") as Skeleton3D
