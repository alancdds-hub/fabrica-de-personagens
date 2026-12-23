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
const Sorteador := preload("res://addons/fabrica_personagens/nucleo/sorteador.gd")
const PerfilDeSorteio := preload("res://addons/fabrica_personagens/nucleo/perfil_de_sorteio.gd")

var _falhas := 0
var _total := 0
var _blocos_terminados := 0


func _initialize() -> void:
	var bases := Configuracao.carregar_bases()
	_testar_receita()
	for perfil: PerfilDeBase in bases:
		_testar_base(perfil)
		_testar_sorteio(perfil)
		_testar_perfis(perfil)
		_testar_cores(perfil)
		_testar_pele(perfil)
	# Um erro de script aborta a função sem derrubar o teste; aqui ele aparece.
	_ok(_blocos_terminados == 1 + 5 * bases.size(), "algum bloco de teste parou no meio")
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


## Sem a pasta personagens/ ou sem o importador, o bloco é pulado.
func _catalogo_de(perfil: PerfilDeBase) -> CatalogoPecas:
	var catalogo := CatalogoPecas.new(perfil, Configuracao.pasta_personagens())
	if not catalogo.erro.is_empty() or not CarregadorModelo.falta_importador().is_empty():
		return null
	return catalogo


func _testar_sorteio(perfil: PerfilDeBase) -> void:
	var catalogo := _catalogo_de(perfil)
	if catalogo == null:
		_blocos_terminados += 1
		return
	var montador := Montador.new(catalogo)
	var vazia := ReceitaNpc.new()
	vazia.usar_base(perfil)

	var vestida := ReceitaNpc.new()
	vestida.usar_base(perfil)
	vestida.vestir("vestido", "vestido_%s01" % perfil.sexo, perfil)
	vestida.cores["pele"] = Color.RED

	var diferentes := {}
	var trajes := {}
	var erradas: Array[String] = []
	for semente: int in 500:
		var r: ReceitaNpc = Sorteador.sortear(vazia, semente, catalogo)
		diferentes[str(r.pecas) + str(r.cores)] = true
		var texto := "semente %d: %s" % [semente, r.pecas]
		if r.para_dicionario() != Sorteador.sortear(vestida, semente, catalogo).para_dicionario():
			erradas.append("o que não está travado influiu, " + texto)
		for a: String in r.pecas:
			for b: String in r.pecas:
				if a != b and perfil.conflitam(a, b):
					erradas.append("conflito, " + texto)
		var tipo := "conjunto" if r.pecas.has("conjunto") else "vestido" if r.pecas.has("vestido") else "cima+baixo"
		trajes[tipo] = true
		if tipo == "cima+baixo" and not (r.pecas.has("cima") and r.pecas.has("baixo")):
			erradas.append("traje pela metade, " + texto)
		for id: String in r.pecas.values():
			if perfil.fora_do_sorteio.has(id):
				erradas.append("peça fora do sorteio, " + texto)
		if not r.pecas.has("cabelo") or r.pecas.has("calcado") == r.pecas.has("conjunto"):
			erradas.append("cabelo ou calçado errado, " + texto)
		if r.cores.size() != perfil.alvos_de_cor.size() or r.cores["sobrancelha"] != r.cores["cabelo"]:
			erradas.append("cores, " + texto)
		var npc := montador.montar(r)
		if npc == null or not montador.avisos.is_empty():
			erradas.append("aviso %s, %s" % [montador.avisos, texto])
		if npc != null:
			npc.free()
	_ok(erradas.is_empty(), "500 sementes: %d problemas, ex.: %s" % [erradas.size(), erradas.slice(0, 3)])
	_ok(diferentes.size() > 450, "sorteio varia: %d diferentes em 500" % diferentes.size())
	var tipos := 3 if perfil.sexo == "f" else 2  # A base masculina não sorteia vestido.
	_ok(trajes.size() == tipos, "os tipos de traje aparecem: %s" % [trajes.keys()])
	_ok(Sorteador.sortear(vazia, -5, catalogo).semente == 0, "semente negativa vira 0")
	_ok(Sorteador.sortear(vazia, 1 << 40, catalogo).semente == Sorteador.SEMENTE_MAXIMA, "semente grande é presa")

	# Travar o que saiu e sortear a mesma semente de novo não muda o resto.
	var mudaram := 0
	for semente: int in 100:
		var r: ReceitaNpc = Sorteador.sortear(vazia, semente, catalogo)
		for chave: String in [perfil.encaixes[semente % perfil.encaixes.size()], "cabelo", "cor:pele", "cor:cabelo"]:
			r.travar(chave, true)
		var de_novo: ReceitaNpc = Sorteador.sortear(r, semente, catalogo)
		if de_novo.para_dicionario() != r.para_dicionario():
			mudaram += 1
	_ok(mudaram == 0, "travar não muda o resto: %d mudaram" % mudaram)

	var s := perfil.sexo
	var casos: Array[Dictionary] = [
		{"pecas": {"cabelo": "cabelo_%s03" % s}, "travas": ["cabelo"]},
		{"pecas": {"vestido": "vestido_%s02" % s}, "travas": ["vestido"]},
		{"pecas": {"calcado": "calcado_%s03" % s}, "travas": ["calcado"]},
		{"pecas": {"conjunto": "conjunto_%s02" % s}, "travas": ["conjunto"]},
		{"pecas": {"baixo": "baixo_%s02" % s}, "travas": ["baixo"]},
		{"pecas": {}, "travas": ["cabelo", "cima", "calcado"]},
		{"pecas": {}, "travas": ["vestido", "conjunto"]},
		{"pecas": {"cima": "cima_%s01" % s}, "cores": {"cabelo": "#123456"},
			"travas": ["cima", "cor:cabelo", "cor:olhos", "cor:sobrancelha"]},
		{"pecas": {"vestido": "vestido_%s01" % s, "cima": "cima_%s02" % s}, "travas": ["vestido", "cima"]},
	]
	for i: int in casos.size():
		var dados: Dictionary = casos[i].duplicate(true)
		dados["base"] = perfil.id
		var antes: ReceitaNpc = ReceitaNpc.de_dicionario(dados)
		var desrespeitadas := 0
		var brigas := 0
		for semente: int in 100:
			var r: ReceitaNpc = Sorteador.sortear(antes, semente, catalogo)
			for chave: String in antes.travas:
				var alvo := chave.trim_prefix("cor:")
				if chave.begins_with("cor:"):
					if r.cores.get(alvo) != antes.cores.get(alvo):
						desrespeitadas += 1
				elif r.pecas.get(alvo, "") != antes.pecas.get(alvo, ""):
					desrespeitadas += 1
			# O último caso trava duas peças que brigam: a trava vence e o montador avisa.
			for a: String in r.pecas:
				for b: String in r.pecas:
					if a != b and perfil.conflitam(a, b) and not (r.travado(a) and r.travado(b)):
						brigas += 1
		_ok(desrespeitadas == 0, "caso %d: travas respeitadas (%d falhas)" % [i, desrespeitadas])
		_ok(brigas == 0, "caso %d: sem conflito com o sorteado (%d)" % [i, brigas])
	_blocos_terminados += 1


func _testar_perfis(perfil: PerfilDeBase) -> void:
	var catalogo := _catalogo_de(perfil)
	if catalogo == null:
		_blocos_terminados += 1
		return
	var montador := Montador.new(catalogo)
	var perfis := Configuracao.carregar_perfis_de_sorteio()
	_ok(perfis.size() == 8, "camponês, artesão, nobre, guarda e quatro heróis: %d" % perfis.size())
	var s := perfil.sexo
	for perfil_npc: PerfilDeSorteio in perfis:
		var nome := "%s/%s" % [perfil.id, perfil_npc.nome]
		# Todo id escrito no perfil existe (nas bases em que está) e pode ser sorteado.
		var permitidas: Dictionary[String, Array] = {}
		var listas: Array[Dictionary] = [perfil_npc.pecas]
		for traje: Dictionary in perfil_npc.trajes:
			listas.append(traje["pecas"])
		for lista: Dictionary in listas:
			for encaixe: String in lista:
				for id: String in lista[encaixe]:
					if not id.substr(id.length() - 3).begins_with(s):
						continue
					var peca := catalogo.peca(id)
					_ok(peca != null and peca.encaixe == encaixe, "%s: %s não existe em %s" % [nome, id, encaixe])
					_ok(not perfil.fora_do_sorteio.has(id), "%s: %s está fora do sorteio" % [nome, id])
					if not permitidas.has(encaixe):
						permitidas[encaixe] = []
					permitidas[encaixe].append(id)
		# A base precisa de um traje de duas partes em cada perfil, senão travar "cima" o deixaria sem baixo.
		var trajes := Sorteador._trajes(catalogo, perfil_npc)
		var duas_partes := trajes.any(func(t: Dictionary) -> bool: return t["encaixes"].has("cima"))
		_ok(duas_partes and trajes.all(func(t: Dictionary) -> bool:
			return t["ids"].values().all(func(ids: PackedStringArray) -> bool: return not ids.is_empty())),
			"%s: trajes completos" % nome)

		var vazia := ReceitaNpc.new()
		vazia.usar_base(perfil)
		var erradas: Array[String] = []
		var diferentes := {}
		for semente: int in 300:
			var r: ReceitaNpc = Sorteador.sortear(vazia, semente, catalogo, perfil_npc)
			var texto := "semente %d: %s" % [semente, r.pecas]
			diferentes[str(r.pecas) + str(r.cores)] = true
			for encaixe: String in r.pecas:
				if not permitidas.get(encaixe, []).has(r.pecas[encaixe]):
					erradas.append("peça de fora do perfil, " + texto)
			if not r.pecas.has("cabelo") or r.pecas.has("calcado") == r.pecas.has("conjunto"):
				erradas.append("cabelo ou calçado errado, " + texto)
			if not (r.pecas.has("conjunto") or r.pecas.has("vestido") or (r.pecas.has("cima") and r.pecas.has("baixo"))):
				erradas.append("traje pela metade, " + texto)
			for alvo: String in ["roupa", "cabelo"]:
				if not perfil_npc.paletas[alvo].has(r.cores[alvo]):
					erradas.append("cor de %s fora do perfil, %s" % [alvo, texto])
			if r.cores["sobrancelha"] != r.cores["cabelo"]:
				erradas.append("sobrancelha, " + texto)
			if r.para_dicionario() != Sorteador.sortear(vazia, semente, catalogo, perfil_npc).para_dicionario():
				erradas.append("semente não repete, " + texto)
			if semente < 40:
				var npc := montador.montar(r)
				if npc == null or not montador.avisos.is_empty():
					erradas.append("aviso %s, %s" % [montador.avisos, texto])
				if npc != null:
					npc.free()
		_ok(erradas.is_empty(), "%s: %d problemas, ex.: %s" % [nome, erradas.size(), erradas.slice(0, 3)])
		_ok(diferentes.size() > 100, "%s varia: %d diferentes em 300" % [nome, diferentes.size()])
		var mudaram := 0
		for semente: int in 100:
			var r: ReceitaNpc = Sorteador.sortear(vazia, semente, catalogo, perfil_npc)
			for chave: String in [perfil.encaixes[semente % perfil.encaixes.size()], "cabelo", "cor:cabelo"]:
				r.travar(chave, true)
			mudaram += int(Sorteador.sortear(r, semente, catalogo, perfil_npc).para_dicionario() != r.para_dicionario())
		_ok(mudaram == 0, "%s: travar não muda o resto: %d mudaram" % [nome, mudaram])

		# Travas, inclusive de peça que o perfil não usa: a trava vence e o resto continua vestido.
		for caso: Dictionary in [
				{"pecas": {"cima": "cima_%s02" % s}, "travas": ["cima"]},
				{"pecas": {"baixo": "baixo_%s04" % s}, "travas": ["baixo", "cor:roupa"]},
				{"pecas": {"cabelo": "cabelo_%s09" % s, "calcado": "calcado_%s04" % s}, "travas": ["cabelo", "calcado"]},
				{"pecas": {"conjunto": "conjunto_%s06" % s}, "travas": ["conjunto", "cor:cabelo"]},
				{"pecas": {"vestido": "vestido_%s02" % s}, "travas": ["vestido"]}]:
			var antes: ReceitaNpc = ReceitaNpc.de_dicionario({"base": perfil.id, "pecas": caso["pecas"],
				"cores": {"roupa": "#123456", "cabelo": "#654321"}, "travas": caso["travas"]})
			var ruins := 0
			for semente: int in 50:
				var r: ReceitaNpc = Sorteador.sortear(antes, semente, catalogo, perfil_npc)
				for chave: String in antes.travas:
					var alvo := chave.trim_prefix("cor:")
					if chave.begins_with("cor:"):
						ruins += int(r.cores.get(alvo) != antes.cores.get(alvo))
					else:
						ruins += int(r.pecas.get(alvo, "") != antes.pecas.get(alvo, ""))
				for a: String in r.pecas:
					for b: String in r.pecas:
						ruins += int(a != b and perfil.conflitam(a, b))
				if r.pecas.has("cima") != r.pecas.has("baixo"):
					ruins += 1
			_ok(ruins == 0, "%s com %s: %d problemas" % [nome, caso["travas"], ruins])
	_blocos_terminados += 1


func _testar_cores(perfil: PerfilDeBase) -> void:
	var catalogo := _catalogo_de(perfil)
	if catalogo == null:
		_blocos_terminados += 1
		return
	var montador := Montador.new(catalogo)

	# Toda superfície de peça recebe a cor esperada.
	var erradas: Array[String] = []
	for encaixe: String in perfil.encaixes:
		var alvo_certo := "cabelo" if encaixe == "cabelo" else "roupa"
		for peca: CatalogoPecas.Peca in catalogo.do_encaixe(encaixe):
			var lida := montador._ler_peca(peca)
			for dados: Dictionary in lida.malhas:
				var malha: Mesh = dados["malha"]
				for i: int in malha.get_surface_count():
					var nome := malha.surface_get_material(i).resource_name
					if perfil.alvo_do_material(nome) != alvo_certo:
						erradas.append("%s: %s" % [peca.id, nome])
	_ok(erradas.is_empty(), "materiais sem o alvo certo: %s" % [erradas.slice(0, 5)])

	var s := perfil.sexo
	var sem_cor := ReceitaNpc.new()
	sem_cor.usar_base(perfil)
	sem_cor.vestir("cabelo", "cabelo_%s05" % s, perfil)
	sem_cor.vestir("cima", "cima_%s01" % s, perfil)
	var pintada: ReceitaNpc = ReceitaNpc.de_dicionario(sem_cor.para_dicionario())
	pintada.cores = {"pele": Color("7f5439"), "cabelo": Color("f0ddab"), "olhos": Color("4f86c6"),
		"sobrancelha": Color("f0ddab"), "roupa": Color("cf8378")}
	pintada.travas = ["cabelo", "cor:cabelo"]

	var caminho := OS.get_temp_dir().path_join("fabrica_teste_%d_cores.npc.json" % OS.get_process_id())
	_ok(pintada.salvar(caminho) == OK, "salvar com cores")
	var lida_de_volta: ReceitaNpc = ReceitaNpc.carregar(caminho)
	_ok(lida_de_volta != null and lida_de_volta.para_dicionario() == pintada.para_dicionario(),
		"receita com cores e travas volta igual")
	DirAccess.remove_absolute(caminho)

	var antes := montador.montar(sem_cor)
	var originais := _parametros(antes)
	antes.free()

	var npc := montador.montar(pintada)
	var pintados := {}
	for no: Node in _esqueleto(npc).get_children():
		var malha := no as MeshInstance3D
		if malha == null:
			continue
		for i: int in malha.mesh.get_surface_count():
			var original := malha.mesh.surface_get_material(i) as ShaderMaterial
			var alvo := perfil.alvo_do_material(original.resource_name)
			var copia := malha.get_surface_override_material(i) as ShaderMaterial
			_ok((copia != null) == (not alvo.is_empty()), "cópia só onde há cor: %s" % original.resource_name)
			if copia == null:
				continue
			pintados[alvo] = true
			_ok(copia != original and (original.next_pass == null or copia.next_pass != original.next_pass),
				"material e contorno são cópias")
			if perfil.modo_de_cor[alvo] == "cinza":
				var textura := copia.get_shader_parameter(&"_MainTex") as Texture2D
				_ok(textura != original.get_shader_parameter(&"_MainTex"), "%s: textura em cinza" % alvo)
				_ok(textura == copia.get_shader_parameter(&"_ShadeTexture"), "%s: sombra trocada junto" % alvo)
				var maximo := _mais_claro(textura)
				_ok(maximo > 0.9, "%s: cinza clareada até %.2f" % [alvo, maximo])
	_ok(pintados.size() == perfil.alvos_de_cor.size(), "todos os alvos pintados: %s" % [pintados.keys()])

	var depois := montador.montar(sem_cor)
	_ok(_parametros(depois) == originais, "pintar um NPC não muda o próximo")
	depois.free()
	montador.pintor.pintar(npc, sem_cor.cores)
	_ok(_parametros(npc) == originais, "tirar as cores volta ao original")
	npc.free()
	_blocos_terminados += 1


## A pele tapada some, a que aparece fica, e tirar a roupa traz tudo de volta.
func _testar_pele(perfil: PerfilDeBase) -> void:
	var catalogo := _catalogo_de(perfil)
	if catalogo == null:
		_blocos_terminados += 1
		return
	var montador := Montador.new(catalogo)
	var r := ReceitaNpc.new()
	r.usar_base(perfil)
	var nua := _malha_da_pele(montador, r)
	var inteira: int = _faces(nua)
	var sozinhas: Dictionary[String, int] = {}
	var sem_efeito: Array[String] = []
	for encaixe: String in perfil.encaixes:
		for peca: CatalogoPecas.Peca in catalogo.do_encaixe(encaixe):
			if encaixe == "cabelo":
				continue
			_ok(FileAccess.file_exists(peca.caminho_mascara), "máscara de %s (rode mascaras.py)" % peca.id)
			r.pecas.clear()
			r.vestir(encaixe, peca.id, perfil)
			var malha := _malha_da_pele(montador, r)
			sozinhas[peca.id] = _faces(malha)
			if sozinhas[peca.id] >= inteira or sozinhas[peca.id] == 0:
				sem_efeito.append(peca.id)
			_ok(malha.surface_get_material(0) == nua.surface_get_material(0), "%s: pele com o mesmo material" % peca.id)
	_ok(sem_efeito.is_empty(), "toda roupa esconde pele, e nenhuma esconde tudo: %s" % [sem_efeito])

	r.pecas.clear()
	for encaixe: String in ["cima", "baixo", "calcado"]:
		r.vestir(encaixe, catalogo.do_encaixe(encaixe)[1].id, perfil)
	var junto: int = _faces(_malha_da_pele(montador, r))
	for id: String in r.pecas.values():
		_ok(junto < sozinhas[id], "o traje esconde mais que %s sozinha" % id)
	_ok(_malha_da_pele(montador, r) == _malha_da_pele(montador, r), "o mesmo traje reusa a malha")

	r.vestir("baixo", "", perfil)
	r.vestir("calcado", "", perfil)
	_ok(_faces(_malha_da_pele(montador, r)) == sozinhas[r.pecas["cima"]],
		"tirar calça e calçado traz as pernas de volta")
	r.pecas.clear()
	var depois := _malha_da_pele(montador, r)
	_ok(depois == nua and _faces(depois) == inteira, "sem roupa a pele volta inteira")

	var caminhos: Array[String] = ["res://nao_existe.json"]
	_ok(montador.mascara.aplicar(nua, caminhos) == nua, "peça sem máscara deixa a pele inteira")
	_blocos_terminados += 1


func _faces(malha: Mesh) -> int:
	return (malha as ArrayMesh).surface_get_array_index_len(0) / 3


func _malha_da_pele(montador: Montador, r: ReceitaNpc) -> Mesh:
	var npc := montador.montar(r)
	var malha: Mesh = null
	for no: Node in _esqueleto(npc).get_children():
		var item := no as MeshInstance3D
		if item != null and item.mesh.surface_get_material(0).resource_name.contains(
				montador.catalogo.perfil.material_pele_do_corpo):
			malha = item.mesh
	npc.free()
	return malha


## Os parâmetros de cor que cada superfície mostra, contando o material de cima.
func _parametros(npc: Node3D) -> Array:
	var lista := []
	for no: Node in _esqueleto(npc).get_children():
		var malha := no as MeshInstance3D
		if malha == null:
			continue
		for i: int in malha.mesh.get_surface_count():
			var material := malha.get_active_material(i) as ShaderMaterial
			while material != null:
				for nome: StringName in [&"_MainTex", &"_ShadeTexture", &"_Color", &"_ShadeColor", &"_EmissionColor"]:
					lista.append(material.get_shader_parameter(nome))
				material = material.next_pass as ShaderMaterial
	return lista


func _mais_claro(textura: Texture2D) -> float:
	var imagem := textura.get_image().duplicate() as Image
	imagem.resize(128, 128, Image.INTERPOLATE_NEAREST)
	var maximo := 0.0
	for y: int in 128:
		for x: int in 128:
			var c := imagem.get_pixel(x, y)
			if c.a >= 0.5:
				maximo = maxf(maximo, c.r)
	return maximo
