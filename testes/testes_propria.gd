extends RefCounted
## Testes da BP1.3: a base própria ligada no plugin. Sem os arquivos dela (personagens/propria), só os dados são conferidos.
## Chamado pelo testar.gd, ou sozinho por testar_propria.gd.

const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const PerfilDeBase := preload("res://addons/fabrica_personagens/nucleo/perfil_de_base.gd")
const CatalogoPecas := preload("res://addons/fabrica_personagens/nucleo/catalogo_pecas.gd")
const ReceitaNpc := preload("res://addons/fabrica_personagens/nucleo/receita_npc.gd")
const Montador := preload("res://addons/fabrica_personagens/nucleo/montador.gd")
const Sorteador := preload("res://addons/fabrica_personagens/nucleo/sorteador.gd")
const Lote := preload("res://addons/fabrica_personagens/nucleo/lote.gd")
const Parecido := preload("res://addons/fabrica_personagens/nucleo/parecido.gd")
const Camadas := preload("res://addons/fabrica_personagens/nucleo/camadas.gd")
const Expressoes := preload("res://addons/fabrica_personagens/nucleo/expressoes.gd")
const TravaCrianca := preload("res://addons/fabrica_personagens/nucleo/trava_crianca.gd")
const Conferencia := preload("res://addons/fabrica_personagens/nucleo/conferencia_de_origem.gd")
const Entrega := preload("res://addons/fabrica_personagens/nucleo/entrega.gd")
const Assador := preload("res://addons/fabrica_personagens/nucleo/assador.gd")
const Executor := preload("res://addons/fabrica_personagens/nucleo/executor_de_pedido.gd")
const Pedido := preload("res://addons/fabrica_personagens/nucleo/pedido.gd")
const Vocabulario := preload("res://addons/fabrica_personagens/nucleo/vocabulario.gd")
const Gerador := preload("res://addons/fabrica_personagens/nucleo/gerador_de_pedido.gd")

const BLOCOS := 9
const PASTA := "res://npcs/_teste_propria"
const PECAS := {
	"f": {"rosto": "rosto_f101", "cabelo": "cabelo_f102", "cima": "cima_f101", "baixo": "baixo_f101", "calcado": "calcado_f101"},
	"m": {"rosto": "rosto_m101", "cabelo": "cabelo_m101", "cima": "cima_m101", "baixo": "baixo_m101", "calcado": "calcado_m101"},
}

var total := 0
var falhas := 0
var blocos := 0
var medidas: PackedStringArray = []
var _raiz: Node
var _bases: Array[PerfilDeBase] = []
var _montadores: Dictionary[String, Montador] = {}


func _init(raiz: Node) -> void:
	_raiz = raiz


## Troca a chave dos bonecos de teste durante a rodada, e a devolve como estava.
func rodar() -> void:
	var antes := Configuracao.bonecos_de_teste
	Configuracao.bonecos_de_teste = false
	_bases = Configuracao.carregar_bases()
	_testar_dados()
	if Configuracao.pasta_personagens().is_empty() or _bases.is_empty() or not CatalogoPecas.new(_bases[0], Configuracao.pasta_personagens()).erro.is_empty():
		print("AVISO: sem a base própria gerada (ferramentas/blender/propria/README.md); só os dados foram conferidos")
		blocos = BLOCOS
		Configuracao.bonecos_de_teste = antes
		return
	for base: PerfilDeBase in _bases:
		if base.fonte == "propria":
			_montadores[base.sexo] = Montador.new(CatalogoPecas.new(base, Configuracao.pasta_personagens()))
	_testar_sempre_vestido()
	await _testar_corpo_e_rosto()
	_testar_cores()
	_testar_camadas()
	_testar_sorteio()
	_testar_criancas()
	await _testar_pedidos()
	await _testar_entrega()
	_apagar(PASTA)
	Configuracao.bonecos_de_teste = antes
	await _raiz.get_tree().process_frame


func _ok(condicao: bool, texto: String) -> void:
	total += 1
	if not condicao:
		falhas += 1
		print("FALHOU: ", texto)


func _base(sexo: String) -> PerfilDeBase:
	return _montadores[sexo].catalogo.perfil


func _receita(sexo: String) -> ReceitaNpc:
	var r := ReceitaNpc.new()
	r.usar_base(_base(sexo))
	for encaixe: String in PECAS[sexo]:
		r.pecas[encaixe] = PECAS[sexo][encaixe]
	return r


## Superfície -> material, das malhas à mostra, com o nome do material original.
static func _materiais(personagem: Node3D) -> Dictionary:
	var saida := {}
	for no: MeshInstance3D in personagem.find_children("*", "MeshInstance3D", true, false):
		for s: int in no.mesh.get_surface_count() if no.mesh != null and no.visible else 0:
			saida[no.mesh.surface_get_material(s).resource_name] = no.get_active_material(s)
	return saida


static func _malhas_a_mostra(personagem: Node3D, texto: String) -> int:
	return personagem.find_children("*", "MeshInstance3D", true, false).filter(func(no: MeshInstance3D) -> bool:
		if not no.visible or no.mesh == null:
			return false
		for s: int in no.mesh.get_surface_count():
			if str(no.mesh.surface_get_material(s).resource_name).contains(texto):
				return true
		return false).size()


static func _apagar(dir: String) -> void:
	for sub: String in DirAccess.get_directories_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray():
		_apagar(dir.path_join(sub))
	for arquivo: String in DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(dir.path_join(arquivo)))
	if DirAccess.dir_exists_absolute(dir):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(dir))


# --- Bloco 1: os dados ---

func _testar_dados() -> void:
	_ok(_bases.size() >= 4 and _bases[0].fonte == "propria" and _bases[1].fonte == "propria", "a base própria vem primeiro: %s" % [_bases.map(func(b: PerfilDeBase) -> String: return b.id)])
	for base: PerfilDeBase in _bases:
		_ok(base.entrega == (base.fonte == "propria"), "%s: só a própria serve para entrega" % base.id)
		if base.fonte != "propria":
			continue
		for id: String in base.sorteio_do_corpo:
			_ok(id == "altura" or base.formas.has(id) or base.conjuntos.has(id), "%s: o sorteio conhece %s" % [base.id, id])
		_ok(base.formas.has("corpo_gluteo") and base.formas.has("corpo_panturrilhas"), "%s: bumbum e panturrilhas" % base.id)
		_ok(base.limites_da_altura() == Vector2(0.88, 1.12), "%s: altura de 0,88 a 1,12" % base.id)
		_ok(base.rosto["limite_dos_olhos"] == [17.0, 11.0], "%s: olhar até 17 e 11 graus" % base.id)
	Configuracao.bonecos_de_teste = true
	_ok(Configuracao.carregar_bases().all(func(b: PerfilDeBase) -> bool: return not b.entrega), "--teste só mostra as do VRoid")
	Configuracao.bonecos_de_teste = false
	var versoes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://addons/fabrica_personagens/catalogos/versoes.json"))
	var texto := JSON.stringify(versoes)
	_ok(texto.contains("cima_f101") and texto.contains("rosto_m101"), "o catálogo 10 tem as nossas peças")
	_ok(not texto.contains("treino_"), "roupa de treino não entra no catálogo")
	blocos += 1


# --- Bloco 2: sempre vestido ---

func _testar_sempre_vestido() -> void:
	for sexo: String in _montadores:
		var montador := _montadores[sexo]
		_ok(montador.catalogo.versoes.atual() == 10, "%s: catálogo 10" % sexo)
		_ok(not montador.catalogo.existia_na_versao(9) and montador.catalogo.existia_na_versao(10), "%s: nos catálogos 1 a 9 ela não existe" % sexo)
		var vazia := ReceitaNpc.new()
		vazia.usar_base(_base(sexo))
		var no := montador.montar(vazia)
		_ok(no != null and _malhas_a_mostra(no, "_CLOTH") >= 2 and _malhas_a_mostra(no, "Propria_Rosto") == 1, "%s: receita sem nada sai vestida e com rosto" % sexo)
		_ok(montador.avisos.size() == 3, "%s: e avisa das três peças: %s" % [sexo, montador.avisos])
		no.free()
		var trocada := _receita(sexo)
		trocada.pecas["cima"] = "cima_que_nao_existe"
		no = montador.montar(trocada)
		_ok(_malhas_a_mostra(no, "_CLOTH") >= 2 and "\n".join(montador.avisos).contains("cima_que_nao_existe"), "%s: peça que não existe vira a da vila, com aviso" % sexo)
		no.free()
		no = montador.montar(_receita(sexo))
		_ok(montador.avisos.is_empty(), "%s: a receita completa não avisa nada: %s" % [sexo, montador.avisos])
		var pele := no.find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool:
			return m.mesh.surface_get_material(0).resource_name.contains("Propria_Corpo"))
		_ok(pele.size() == 1, "%s: um corpo só" % sexo)
		no.free()
	blocos += 1


# --- Bloco 3: formas, rosto e molas ---

func _testar_corpo_e_rosto() -> void:
	for sexo: String in _montadores:
		var montador := _montadores[sexo]
		var base := _base(sexo)
		var lisa := montador.montar(_receita(sexo))
		var antes := _caixas(lisa)
		for forma: String in ["corpo_gluteo", "corpo_panturrilhas", "corpo_quadril", "rosto_nariz", "rosto_orelhas", "rosto_boca"]:
			var r := _receita(sexo)
			r.formas[forma] = 1.0
			var no := montador.montar(r)
			_ok(_caixas(no) != antes, "%s: %s muda a malha" % [sexo, forma])
			no.free()
		for altura: float in [0.88, 1.12]:
			var r := _receita(sexo)
			r.altura = altura
			var no := montador.montar(r)
			_ok(is_equal_approx(no.scale.y * (no.find_child("GeneralSkeleton", true, false) as Node3D).scale.y, altura) or _tem_escala(no, altura), "%s: altura %.2f" % [sexo, altura])
			no.free()
		_raiz.add_child(lisa)
		_ok(lisa.find_children("*", "SpringBoneSimulator3D", true, false).size() == (1 if sexo == "f" else 0), "%s: as molas são as nossas (só o cabelo comprido tem)" % sexo)
		_ok(lisa.find_children("*", "Node", true, false).all(func(n: Node) -> bool:
			return n is SpringBoneSimulator3D or not ("spring_bones" in n) or n.process_mode == Node.PROCESS_MODE_DISABLED), "%s: e as do importador ficam paradas" % sexo)
		# Expressão, piscar e lágrima pelas nossas formas.
		var biblioteca := Expressoes.do_projeto()
		var nomes := Expressoes.formas_do_modelo(lisa, base.rosto)
		_ok(nomes.has("olho_piscar_e") and nomes.has("boca_sorriso"), "%s: o rosto traz as formas dele" % sexo)
		for e: Dictionary in biblioteca.lista():
			_ok(biblioteca.aplicar(lisa, e["id"]), "%s: expressão %s" % [sexo, e["id"]])
		var rosto := lisa.find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool: return m.find_blend_shape_by_name(&"boca_sorriso") >= 0)[0] as MeshInstance3D
		biblioteca.aplicar(lisa, "feliz")
		await _raiz.get_tree().process_frame
		_ok(rosto.get_blend_shape_value(rosto.find_blend_shape_by_name(&"boca_sorriso")) > 0.9, "%s: feliz sorri de verdade" % sexo)
		lisa.free()
		# expressão@traço: com o traço no máximo, a forma da expressão muda junto.
		var torto := _receita(sexo)
		torto.formas["rosto_olhos"] = 1.0
		var com_traco := montador.montar(torto)
		var a := _alvo_do_rosto(montador.montar(_receita(sexo)), &"olho_piscar_e")
		var b := _alvo_do_rosto(com_traco, &"olho_piscar_e")
		var maior := 0.0
		for i: int in mini(a.size(), b.size()):
			maior = maxf(maior, a[i].distance_to(b[i]))
		_ok(a.size() == b.size() and maior > 0.0002, "%s: a correção expressão@traço entra (%.2f mm)" % [sexo, maior * 1000.0])
		com_traco.free()
	blocos += 1


static func _tem_escala(no: Node3D, altura: float) -> bool:
	return no.find_children("*", "Node3D", true, false).any(func(n: Node3D) -> bool: return absf(n.scale.y - altura) < 0.001)


static func _caixas(no: Node3D) -> Array:
	return no.find_children("*", "MeshInstance3D", true, false).map(func(m: MeshInstance3D) -> int:
		return hash(m.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]))


static func _alvo_do_rosto(no: Node3D, forma: StringName) -> PackedVector3Array:
	for m: MeshInstance3D in no.find_children("*", "MeshInstance3D", true, false):
		var i := m.find_blend_shape_by_name(forma)
		if i >= 0:
			var saida := PackedVector3Array()
			var relativo: bool = (m.mesh as ArrayMesh).blend_shape_mode == Mesh.BLEND_SHAPE_MODE_RELATIVE
			for s: int in m.mesh.get_surface_count():
				var base: PackedVector3Array = m.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
				var alvo: PackedVector3Array = m.mesh.surface_get_blend_shape_arrays(s)[i][Mesh.ARRAY_VERTEX]
				for v: int in alvo.size():
					saida.append(alvo[v] if relativo else alvo[v] - base[v])
			if no.get_parent() == null:
				no.queue_free()
			return saida
	return PackedVector3Array()


# --- Bloco 4: as cores ---

func _testar_cores() -> void:
	for sexo: String in _montadores:
		var base := _base(sexo)
		for tom: Color in base.paletas["pele"]:
			var r := _receita(sexo)
			r.cores["pele"] = tom
			var no := _montadores[sexo].montar(r)
			var peles: Array = []
			for nome: String in _materiais(no):
				if nome.contains("_PELE"):
					var m := _materiais(no)[nome] as ShaderMaterial
					peles.append([m.get_shader_parameter(&"_Color"), m.get_shader_parameter(&"_ShadeColor")])
					_ok(float(m.get_shader_parameter(&"_ReceiveShadowRate")) == 0.0, "%s: pele sem sombra projetada (%s)" % [sexo, nome])
					var sombra: Color = m.get_shader_parameter(&"_ShadeColor")
					var luz: Color = m.get_shader_parameter(&"_Color")
					_ok(sombra.v < luz.v or not sombra.is_equal_approx(luz), "%s: a sombra sai da cor da pele" % sexo)
			_ok(peles.size() >= 2 and peles.all(func(p: Array) -> bool: return p == peles[0]), "%s: rosto e corpo com a mesma cor e a mesma sombra em %s" % [sexo, tom.to_html(false)])
			no.free()
		var lisa := _materiais(_solta(_montadores[sexo].montar(_receita(sexo))))
		var r := _receita(sexo)
		r.cores["calca"] = Color("#101418")
		var so_a_calca := _materiais(_solta(_montadores[sexo].montar(r)))
		var mudaram := PackedStringArray()
		for nome: String in lisa:
			if lisa[nome].get_shader_parameter(&"pano_para") != so_a_calca[nome].get_shader_parameter(&"pano_para") \
					or lisa[nome].get_shader_parameter(&"_Color") != so_a_calca[nome].get_shader_parameter(&"_Color"):
				mudaram.append(nome)
		_ok(mudaram.size() == 1 and mudaram[0].contains("_CLOTH"), "%s: a cor da calça só muda a calça: %s" % [sexo, mudaram])
	blocos += 1


## O modelo some no fim do quadro; os materiais continuam na mão de quem pediu.
func _solta(no: Node3D) -> Node3D:
	no.queue_free()
	return no


# --- Bloco 5: camadas por perna ---

func _testar_camadas() -> void:
	for sexo: String in _montadores:
		var r := _receita(sexo)
		r.decalques = [{"desenho": "tatuagem_sol", "lugar": "coxa_e", "sobre": "roupa", "cor": "#f0d060"}]
		var no := _montadores[sexo].montar(r)
		_ok("\n".join(_montadores[sexo].avisos).is_empty(), "%s: desenho numa coxa só, sem aviso: %s" % [sexo, _montadores[sexo].avisos])
		no.free()
		var dados := _base(sexo).dados_das_camadas()
		_ok(dados.has("pernas"), "%s: a base separa as pernas" % sexo)
		var marcado := _montadores[sexo].montar(_receita(sexo))
		_ok(Camadas.marcar(marcado, {"sujeira": 1.0, "cicatriz": 1.0, "ferido": 1.0}, _base(sexo)).is_empty(), "%s: marcas do jogo entram" % sexo)
		marcado.free()
	blocos += 1


# --- Bloco 6: sorteio, perfis e variedade ---

func _testar_sorteio() -> void:
	for sexo: String in _montadores:
		var base := _base(sexo)
		var lote := Lote.new()
		var lista := lote.gerar({"quantidade": 40, "sexo": sexo, "semente": 77})
		_ok(lista.size() == 40 and lista.all(func(r: ReceitaNpc) -> bool: return r.base == base.id), "%s: o lote usa a base própria" % sexo)
		for r: ReceitaNpc in lista:
			var soma := {}
			for id: String in base.formas:
				soma[id] = float(r.formas.get(id, 0.0))
				for conjunto: String in base.conjuntos:
					soma[id] += float(r.formas.get(conjunto, 0.0)) * float(base.conjuntos[conjunto]["formas"].get(id, 0.0))
			for id: String in base.formas:
				_ok(float(soma[id]) <= base.teto_no_sorteio(id, soma) + 0.011, "%s: %s dentro do limite de soma (%.2f)" % [sexo, id, soma[id]])
			_ok(r.altura >= 0.88 and r.altura <= 1.12 and not r.e_crianca(), "%s: altura e idade de adulto" % sexo)
			_ok(["cima", "baixo", "calcado", "rosto"].all(func(e: String) -> bool: return r.pecas.has(e)), "%s: roupa inteira no sorteio" % sexo)
		var de_novo := Lote.new().gerar({"quantidade": 40, "sexo": sexo, "semente": 77})
		_ok(range(40).all(func(i: int) -> bool: return Lote.assinatura(lista[i]) == Lote.assinatura(de_novo[i])), "%s: a mesma semente dá a mesma gente" % sexo)
		# A mão continua livre: o que a pessoa pôs não é segurado.
		var solta := _receita(sexo)
		solta.formas["corpo_musculo"] = 1.0
		solta.formas["corpo_barriga"] = 1.0
		_ok(solta.formas["corpo_barriga"] == 1.0, "%s: limite só no sorteio" % sexo)
	for perfil: Variant in Configuracao.carregar_perfis_de_sorteio():
		var lote := Lote.new()
		var um := lote.gerar({"quantidade": 1, "semente": 5, "perfil": perfil.id, "classe": perfil.classe})
		_ok(um.size() == 1 and um[0].base.begins_with("propria_"), "perfil %s %s sai na base própria: %s" % [perfil.id, perfil.classe, lote.erro])
	# No catálogo 9 a base própria não existe: o lote de antes não muda de base.
	var velho := Lote.new().gerar({"quantidade": 4, "semente": 5, "catalogo": 9})
	_ok(velho.all(func(r: ReceitaNpc) -> bool: return not r.base.begins_with("propria_")), "lote do catálogo 9 continua no VRoid")
	blocos += 1


# --- Bloco 7: crianças ---

func _testar_criancas() -> void:
	for sexo: String in _montadores:
		var r := _receita(sexo)
		r.idade = TravaCrianca.IDADE
		var no := _montadores[sexo].montar(r)
		_ok(no == null, "%s: criança na base própria não é montada" % sexo)
		_ok(TravaCrianca.explicacao(_base(sexo)).contains("BP2.6"), "%s: e o aviso diz quando vem" % sexo)
	var so_as_nossas := Lote.new()
	so_as_nossas.bases.assign(so_as_nossas.bases.filter(func(b: PerfilDeBase) -> bool: return b.entrega))
	_ok(so_as_nossas.gerar({"quantidade": 2, "idade": TravaCrianca.IDADE, "semente": 1}).is_empty() and not so_as_nossas.erro.is_empty(), "lote de crianças só com a base própria: recusado")
	var pais := [_receita("f"), _receita("m")]
	var lote := Lote.new()
	_ok(lote.gerar({"quantidade": 2, "idade": TravaCrianca.IDADE, "pais": pais, "semente": 1}).is_empty() and lote.erro == Lote.SEM_CRIANCA_PROPRIA, "filho criança de pais da base própria: recusado com motivo")
	var crescidos := lote.gerar({"quantidade": 3, "idade": "jovem", "pais": pais, "semente": 1})
	_ok(crescidos.size() == 3 and crescidos.all(func(f: ReceitaNpc) -> bool: return f.base.begins_with("propria_") and not f.e_crianca()), "filhos crescidos saem na base dos pais")
	var no_vroid := Lote.new().gerar({"quantidade": 2, "idade": TravaCrianca.IDADE, "semente": 1})
	_ok(no_vroid.all(func(c: ReceitaNpc) -> bool: return not c.base.begins_with("propria_") and c.e_crianca()), "criança de lote continua só no boneco do VRoid")
	blocos += 1


# --- Bloco 8: pedidos ---

func _testar_pedidos() -> void:
	var voc := Vocabulario.new()
	var gerar := func(frase: String) -> Gerador:
		var gerador := Gerador.new(voc)
		gerador.gerar(Pedido.de_frase(frase, voc), {"semente": 3})
		return gerador
	var g: Gerador = gerar.call("uma mulher de calça preta, botas pretas, camisa branca e colete vermelho")
	var npc: ReceitaNpc = g.receitas[0]
	_ok(npc.cores["calca"].to_html(false) == "2a282c" and npc.cores["couro"].to_html(false) == "2a282c" and npc.cores["roupa"].to_html(false) == "8f2f2e", "cada peça com a sua cor: %s" % [npc.cores])
	_ok(not "\n".join(g.avisos).contains("uma só"), "sem o aviso de cor única: %s" % [g.avisos])
	g = gerar.call("uma mulher de saia azul e cabelo comprido")
	_ok(g.receitas[0].pecas["cima"] == "cima_f101" and g.receitas[0].pecas["cabelo"] == "cabelo_f102" and g.avisos.is_empty(), "saia e cabelo comprido existem: %s" % [g.avisos])
	g = gerar.call("uma mulher de vestido azul e cabelo de coque")
	_ok(g.avisos.size() == 2 and g.receitas[0].pecas.has("cima") and g.receitas[0].pecas.has("cabelo"), "o que não temos avisa e usa o mais próximo: %s" % [g.avisos])
	g = gerar.call("um homem de cabelo comprido")
	_ok(g.receitas[0].pecas["cabelo"] == "cabelo_m101" and "\n".join(g.avisos).contains("mais próximo"), "homem de cabelo comprido: %s" % [g.avisos])
	g = gerar.call("uma mulher de bumbum grande e panturrilhas grossas, 1,80 m")
	_ok(g.receitas[0].formas["corpo_gluteo"] > 0.3 and g.receitas[0].formas["corpo_panturrilhas"] > 0.3 and is_equal_approx(g.receitas[0].altura, 1.12), "formas novas e altura em metros: %s %.2f" % [g.receitas[0].formas, g.receitas[0].altura])
	g = gerar.call("uma mulher com roupa de festa")
	_ok(g.receitas[0].trajes.has("festa") and g.receitas[0].trajes["festa"].has("cores"), "roupa de festa: a mesma em outras cores")
	var saida: Dictionary = await Executor.new().executar(PackedStringArray(["2 crianças de cabelo loiro e corpo forte", "--so-mostrar"]))
	_ok(saida["codigo"] != 0, "descrever criança continua recusado")
	blocos += 1


# --- Bloco 9: a entrega ---

func _testar_entrega() -> void:
	_apagar(PASTA)
	for sexo: String in _montadores:
		var r := _receita(sexo)
		r.id = "0123456789ab" if sexo == "f" else "0123456789ac"
		r.ficha["nome"] = "Prova"
		r.altura = 1.05
		r.formas = {"peso_geral": 0.3, "rosto_nariz": 0.5}
		r.decalques = [{"desenho": "tatuagem_lua", "lugar": "antebraco_e"}]
		var solto := _montadores[sexo].montar(r)
		DirAccess.make_dir_recursive_absolute(PASTA)
		var gravado := Entrega.gravar(solto, r, PASTA.path_join("direto_%s.scn" % sexo))
		_ok(gravado.passa, "%s: Entrega.gravar aceita o NPC inteiro: %s" % [sexo, gravado.texto()])
		solto.free()
		var assador := Assador.new(PASTA)
		var feito := await assador.assar(r)
		_ok(feito.passa and not feito.teste and feito.cena.ends_with(".scn") and not feito.cena.ends_with(".teste.scn"), "%s: assado e aceito: %s" % [sexo, feito.texto()])
		if not feito.passa:
			continue
		_ok(Entrega.o_que_falta_no_jogo(feito.cena, PASTA.path_join("_comum")).is_empty(), "%s: a cena só aponta para o que o jogo recebe" % sexo)
		var cena := (load(feito.cena) as PackedScene).instantiate() as Node3D
		_raiz.add_child(cena)
		await _raiz.get_tree().process_frame
		_ok(cena.find_children("*", "MeshInstance3D", true, false).size() >= 4 and cena.find_children("*", "Skeleton3D", true, false).size() == 1, "%s: a cena abre com corpo, rosto e roupa" % sexo)
		_ok(cena.has_method("expressao") or cena.has_method("carregar_estado"), "%s: com a parte viva do jogo" % sexo)
		medidas.append("%s: %s" % [sexo, _medir(cena)])
		cena.free()
	# O do VRoid continua recusado, mesmo com a base própria instalada.
	for base: PerfilDeBase in Configuracao.carregar_bases():
		if base.entrega or not CatalogoPecas.new(base, Configuracao.pasta_personagens()).erro.is_empty():
			continue
		var do_vroid := Lote.new().gerar({"quantidade": 1, "sexo": base.sexo, "semente": 3, "catalogo": 9})[0]
		var no := Montador.new(CatalogoPecas.new(base, Configuracao.pasta_personagens())).montar(do_vroid)
		medidas.append("%s: %s" % [base.id, _medir(no)])
		_ok(not Entrega.gravar(no, do_vroid, PASTA.path_join("vroid_%s.scn" % base.sexo)).passa and not FileAccess.file_exists(PASTA.path_join("vroid_%s.scn" % base.sexo)), "%s: recusado na entrega" % base.id)
		no.free()
	blocos += 1


static func _medir(no: Node3D) -> String:
	var triangulos := 0
	var superficies := 0
	var materiais := {}
	for m: MeshInstance3D in no.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null or not m.visible:
			continue
		for s: int in m.mesh.get_surface_count():
			superficies += 1
			materiais[m.get_active_material(s)] = true
			var indices := (m.mesh as ArrayMesh).surface_get_array_index_len(s)
			triangulos += (indices if indices > 0 else (m.mesh as ArrayMesh).surface_get_array_len(s)) / 3
	var esqueletos := no.find_children("*", "Skeleton3D", true, false)
	var molas := no.find_children("*", "SpringBoneSimulator3D", true, false)
	return "%d triângulos, %d superfícies, %d materiais, %d ossos, %d molas" % [triangulos, superficies, materiais.size(),
		(esqueletos[0] as Skeleton3D).get_bone_count() if not esqueletos.is_empty() else 0, molas[0].setting_count if not molas.is_empty() else 0]
