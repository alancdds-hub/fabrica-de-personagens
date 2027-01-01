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
const Desenhos := preload("res://addons/fabrica_personagens/nucleo/desenhos.gd")
const SorteioDeCamadas := preload("res://addons/fabrica_personagens/nucleo/sorteio_de_camadas.gd")
const CamadasPainel := preload("res://addons/fabrica_personagens/painel/camadas_painel.gd")
const MarcasVivas := preload("res://addons/fabrica_personagens/execucao/marcas_vivas.gd")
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
const Familia := preload("res://addons/fabrica_personagens/nucleo/familia.gd")
const AjusteCabelo := preload("res://addons/fabrica_personagens/nucleo/ajuste_cabelo.gd")
const Resumo := preload("res://testes/resumo_antigo.gd")
const TestesCrianca := preload("res://testes/testes_crianca.gd")
const ValoresModulos := preload("res://addons/fabrica_personagens/nucleo/valores_modulos.gd")

const BLOCOS := 16
## O que o sorteio e as famílias davam no catálogo 10, antes das feições e dos tipos de olho (testes/gerar_resumo_antigo.gd).
## Se isto mudar, a semente antiga dá outra pessoa: não troque o número, ache o que mudou.
const SORTEIOS_DO_10 := "4000 d0ed9a4182333cdbee6192e66624a82d"
const FAMILIAS_DO_10 := "120 47a154e48009dd3b3e6678c429257f67"
## O mesmo para o catálogo 11, antes dos cabelos novos.
const SORTEIOS_DO_11 := "4000 2183c77261584baa2f1277366e875d54"
const FAMILIAS_DO_11 := "120 867eddafb3dac5f7c47751b437447a30"
## O mesmo para o catálogo 12, antes da roupa costurada no corpo próprio.
const SORTEIOS_DO_12 := "4000 64fed81b66de965b46b7c9e81ac438f0"
const FAMILIAS_DO_12 := "120 835e540aead8677c69ea7a93f9731e65"
## O mesmo para o catálogo 13, antes das roupas do povo.
const SORTEIOS_DO_13 := "4000 1621e505736141c912d80684e34a863a"
const FAMILIAS_DO_13 := "120 f9921ee8c6522b78f7b4f9641ef05711"
## O mesmo para o catálogo 14, antes de a roupa nova entrar no sorteio (BP2.5).
const SORTEIOS_DO_14 := "4000 202a66a7a8ec1240ef359c9ae3e8bdbc"
const FAMILIAS_DO_14 := "120 e43fa357b267e145edf30243d686a5c1"
## O mesmo para o catálogo 15, antes da criança (BP2.6).
const SORTEIOS_DO_15 := "4000 7865666009ebf630f098272e0104e9ca"
const FAMILIAS_DO_15 := "120 0f289edfe5474ae1478d483676d08075"
## O mesmo para o catálogo 16, antes dos desenhos do rosto (A20, parte 2).
const SORTEIOS_DO_16 := "4000 c255297eef30efa63199440703a60e6e"
const FAMILIAS_DO_16 := "120 6111c181a22af3613fdf9c39d1615d09"
## O mesmo para o catálogo 17, antes dos rostos, cabelos e roupas da BP2.8.
const SORTEIOS_DO_17 := "4000 0f9752a095639b7bc402f7abf5ab8005"
const FAMILIAS_DO_17 := "120 a27e0b022419e02ffaab2a5ad87eecb9"
## O que entrou no catálogo 18 (BP2.8), por sexo.
const NOVAS_DO_18 := {
	"f": ["rosto_f106", "rosto_f107", "cabelo_f109", "cabelo_f110", "cabelo_f111", "vestido_f52", "vestido_f53", "vestido_f54", "vestido_f55", "vestido_f57",
		"cima_f55", "cima_f57", "cima_f58", "cima_f59", "cabeca_f56", "cabeca_f57", "ombros_f52", "calcado_f103", "calcado_f104", "calcado_f105", "maos_f101", "maos_f102"],
	"m": ["rosto_m107", "rosto_m108", "cabelo_m108", "cabelo_m109", "cabelo_m110", "vestido_m53", "vestido_m54", "vestido_m55",
		"cima_m55", "cima_m57", "cima_m58", "cima_m59", "cabeca_m56", "cabeca_m57", "ombros_m52", "calcado_m103", "calcado_m104", "calcado_m105", "maos_m101", "maos_m102"],
}
## Os 60 moradores de uma cidade (BP2.5): [perfil, classe, quantos]; perfil vazio é quem não tem ofício.
const MORADORES: Array = [["", "", 14], ["campones", "", 12], ["guarda", "", 6], ["artesao", "", 5], ["taverneiro", "", 3],
	["ferreiro", "", 3], ["nobre", "", 3], ["joalheiro", "", 2], ["alquimista", "", 2], ["capanga", "", 2], ["ladrao", "", 2],
	["chama", "fiel", 2], ["mare", "fiel", 2], ["agiota", "", 1], ["heroi", "sacerdote", 1]]
## Teto de triângulos de uma peça costurada, por encaixe (ferramentas/blender/propria/bl_recostura.py).
const TRIANGULOS_DA_COSTURA := {"vestido": 6500, "cima": 6000, "baixo": 4000, "cabeca": 2800, "ombros": 1900}
const TRIANGULOS_DO_POVO := {"calcado": 2600, "faixa": 600, "maos": 2600}
const TRIANGULOS_INFANTIS := {"vestido": 6500, "cima": 5400, "baixo": 4200, "calcado": 3200}
## Orçamento de um cabelo (docs/PLANO_BASE_PROPRIA.md).
const TRIANGULOS_DO_CABELO := 8000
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
	await _testar_criancas()
	await _testar_pedidos()
	await _testar_entrega()
	await _testar_feicoes_e_olhos()
	await _testar_cabelos()
	await _testar_costura()
	await _testar_povo()
	_testar_liberadas()
	await _testar_desenhos_do_rosto()
	await _testar_novas_do_18()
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
		_ok(montador.catalogo.versoes.atual() >= 11, "%s: catálogo 11 ou mais novo" % sexo)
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
			_ok((r.pecas.has("vestido") or r.pecas.has("cima") and r.pecas.has("baixo")) and ["calcado", "rosto", "olhos"].all(
				func(e: String) -> bool: return r.pecas.has(e)), "%s: roupa inteira, rosto e olhos no sorteio: %s" % [sexo, r.pecas])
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

## A trava inteira, com o corpo e as roupas infantis nossos (BP2.6), e o que é só da base própria.
func _testar_criancas() -> void:
	var proprias: Array[PerfilDeBase] = []
	proprias.assign(_bases.filter(func(b: PerfilDeBase) -> bool: return b.entrega))
	if not proprias.all(func(b: PerfilDeBase) -> bool: return _montadores[b.sexo].catalogo.tem_infantis()):
		_ok(false, "falta a criança da base própria (gerar.py --so infantil)")
		return
	var trava := TestesCrianca.new(_raiz)
	await trava.rodar(proprias)
	total += trava.total
	falhas += trava.falhas
	_ok(trava.blocos == TestesCrianca.BLOCOS, "a trava de criança inteira: %d de %d blocos" % [trava.blocos, TestesCrianca.BLOCOS])
	for sexo: String in _montadores:
		var catalogo := _montadores[sexo].catalogo
		var base := _base(sexo)
		var roupas := catalogo.infantis().keys().filter(func(id: String) -> bool: return not base.cabelos_infantis.has(id))
		_ok(roupas.size() == (13 if sexo == "f" else 10), "%s: %d roupas infantis" % [sexo, roupas.size()])
		_ok(catalogo.procedencia_do_corpo(true) == "propria_base", "%s: o corpo infantil é nosso" % sexo)
		for id: String in base.cabelos_infantis:
			_ok(catalogo.peca(id) != null, "%s: o cabelo existe" % id)
			var r := _receita(sexo)
			r.idade = TravaCrianca.IDADE
			r.pecas = {"cabelo": id, "cima": "cima_%s71" % sexo, "baixo": "baixo_%s71" % sexo, "calcado": "calcado_%s71" % sexo}
			var no := _montadores[sexo].montar(r)
			_ok(no != null and _montadores[sexo].avisos.is_empty(), "%s em criança: %s" % [id, _montadores[sexo].avisos])
			if no != null:
				no.free()
		for id: String in roupas:
			var peca := catalogo.peca(id)
			var r := _receita(sexo)
			r.idade = TravaCrianca.IDADE
			r.pecas = {"calcado": "calcado_%s71" % sexo}
			if peca.encaixe != "vestido":
				r.pecas.merge({"cima": "cima_%s71" % sexo, "baixo": "baixo_%s71" % sexo})
			r.pecas[peca.encaixe] = id
			var no := _montadores[sexo].montar(r)
			var triangulos := _triangulos_do_encaixe(no, peca.encaixe) if no != null else 0
			_ok(peca.infantil and triangulos > 0 and triangulos <= TRIANGULOS_INFANTIS[peca.encaixe], "%s: %d triângulos" % [id, triangulos])
			if no != null:
				no.free()
			# No catálogo de antes, nem adulto nem criança a recebiam: a semente antiga não muda.
			_ok(not catalogo.versoes.ids(base.id, peca.encaixe, 15).has(id) and catalogo.versoes.ids(base.id, peca.encaixe, 16).has(id), "%s: entra no catálogo 16" % id)
		# A origem, arquivo por arquivo, e a criança assada para entrega.
		for arquivo: String in roupas + ["corpo_infantil"]:
			var origem := Conferencia.new().conferir_arquivo(catalogo.pasta.path_join(arquivo + ".vrm"))
			_ok(origem.passa and not ", ".join(origem.avisos).contains("EM DÚVIDA"), "%s: a conferência de origem aceita: %s %s" % [arquivo, origem.texto(), origem.avisos])
		await _assar_crianca(sexo)
	# Lote e família saem na base própria.
	var lote := Lote.new()
	var criancas := lote.gerar({"quantidade": 6, "idade": TravaCrianca.IDADE, "semente": 1})
	_ok(criancas.size() == 6 and criancas.all(func(c: ReceitaNpc) -> bool: return c.base.begins_with("propria_") and c.e_crianca()), "lote de crianças na base própria: %s" % lote.erro)
	var pais := [_receita("f"), _receita("m")]
	var filhos := lote.gerar({"quantidade": 3, "idade": TravaCrianca.IDADE, "pais": pais, "semente": 1})
	_ok(filhos.size() == 3 and filhos.all(func(f: ReceitaNpc) -> bool: return f.base.begins_with("propria_") and f.e_crianca()), "filho criança na base dos pais: %s" % lote.erro)
	var crescidos := lote.gerar({"quantidade": 3, "idade": "jovem", "pais": pais, "semente": 1})
	_ok(crescidos.size() == 3 and crescidos.all(func(f: ReceitaNpc) -> bool: return f.base.begins_with("propria_") and not f.e_crianca()), "filhos crescidos saem na base dos pais")
	# O lote salvo antes da BP2.6 continua no boneco em que saiu.
	var de_antes := Lote.new().gerar({"quantidade": 2, "idade": TravaCrianca.IDADE, "semente": 1, "catalogo": 15})
	_ok(de_antes.all(func(c: ReceitaNpc) -> bool: return not c.base.begins_with("propria_") and c.e_crianca()), "lote de crianças do catálogo 15 continua no VRoid")
	blocos += 1


## Assada de verdade (não de teste): sai vestida, sem o item de adulto, e o jogo também não o põe nela.
func _assar_crianca(sexo: String) -> void:
	var r := _receita(sexo)
	r.idade = TravaCrianca.IDADE
	r.id = "0123456789ad" if sexo == "f" else "0123456789ae"
	r.ficha["nome"] = "Prova"
	r.pecas = {"cabelo": _base(sexo).cabelos_infantis[0], "cima": "cima_%s72" % sexo, "baixo": "baixo_%s73" % sexo, "calcado": "calcado_%s72" % sexo}
	r.modulos["equipamento"] = {"versao": 1, "campos": {"mao_direita": "Espada"}}
	var feito := await Assador.new(PASTA).assar(r)
	_ok(feito.passa and not feito.teste, "%s: criança assada e aceita: %s" % [sexo, feito.texto()])
	if feito.passa:
		var npc := (load(feito.cena) as PackedScene).instantiate()
		_raiz.add_child(npc)
		await _raiz.get_tree().process_frame
		_ok(npc.e_crianca() and npc.itens().is_empty() and not npc.por_item("mao_direita", "espada").is_empty(), "%s: sem arma, nem pedida no jogo" % sexo)
		medidas.append("criança %s: %s" % [sexo, _medir(npc)])
		npc.free()
	r.pecas.erase("baixo")
	feito = await Assador.new(PASTA).assar(r)
	_ok(not feito.passa and feito.texto().contains("roupa infantil"), "%s: sem a roupa completa não assa: %s" % [sexo, feito.texto()])
	_apagar(PASTA)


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
	_ok((g.receitas[0].pecas["cima"] == "cima_f101" or g.receitas[0].pecas["baixo"] == "baixo_f56") and g.receitas[0].pecas["cabelo"] in ["cabelo_f104", "cabelo_f106", "cabelo_f108", "cabelo_f109"] and g.avisos.is_empty(), "saia e cabelo comprido existem: %s %s" % [g.receitas[0].pecas, g.avisos])
	g = gerar.call("uma mulher de vestido azul e cabelo de coque")
	_ok(g.avisos.is_empty() and g.receitas[0].pecas.get("vestido", "") == "vestido_f56" and not g.receitas[0].pecas.has("cima") and g.receitas[0].pecas["cabelo"] == "cabelo_f107", "vestido de vila e coque existem: %s %s" % [g.receitas[0].pecas, g.avisos])
	for pedido: Array in [["uma mulher de casaco", "cima", ["cima_f55", "cima_f56"]], ["uma mulher de armadura", "cima", ["cima_f51"]],
			["um homem de avental", "cima", ["cima_m53"]], ["um homem de sapato", "calcado", ["calcado_m102", "calcado_m105"]], ["uma mulher de faixa", "faixa", ["faixa_f101"]],
			["uma mulher de luvas", "maos", ["maos_f101"]], ["um homem de manoplas", "maos", ["maos_m102"]], ["um homem de máscara", "cabeca", ["cabeca_m56", "cabeca_m57"]],
			["uma mulher de uniforme de guarda", "cima", ["cima_f57"]], ["uma mulher de manto de folhas", "ombros", ["ombros_f52"]]]:
		g = gerar.call(pedido[0])
		var vestidas: Dictionary = g.receitas[0].pecas
		_ok(pedido[2].has(vestidas.get(pedido[1], "")) and g.avisos.is_empty() and _sem_par_proibido(g.receitas[0]), "%s: %s %s" % [pedido[0], vestidas, g.avisos])
	g = gerar.call("um homem de vestido")
	_ok(not g.receitas[0].pecas.has("vestido") and g.avisos.size() == 1, "o mais próximo fica na roupa de morador, sem hábito: %s %s" % [g.receitas[0].pecas, g.avisos])
	g = gerar.call("uma mulher de chiquinhas")
	_ok(g.avisos.size() == 1 and g.receitas[0].pecas.has("cabelo"), "penteado que não temos avisa e usa o mais próximo: %s" % [g.avisos])
	g = gerar.call("um homem de cabelo comprido")
	_ok(g.receitas[0].pecas["cabelo"] == "cabelo_m106" and g.avisos.is_empty(), "homem de cabelo comprido: %s" % [g.avisos])
	for pedido: Array in [["uma mulher de trança", "cabelo_f108"], ["uma mulher de rabo de cavalo", "cabelo_f106"], ["uma mulher de cabelo ondulado comprido", "cabelo_f104"],
			["um homem de cabelo raspado", "cabelo_m103"], ["um homem de cabelo bagunçado", "cabelo_m104"], ["um homem de cabelo preso", "cabelo_m107"],
			["uma mulher de duas tranças", "cabelo_f109"], ["um homem calvo", "cabelo_m109"], ["um homem de topete", "cabelo_m110"], ["um homem de cabelo cacheado", "cabelo_m108"]]:
		g = gerar.call(pedido[0])
		_ok(g.receitas[0].pecas.get("cabelo", "") == pedido[1] and g.avisos.is_empty(), "%s: %s %s" % [pedido[0], g.receitas[0].pecas.get("cabelo", ""), g.avisos])
	for frase: String in ["um homem careca", "uma mulher de cabelo raspado"]:
		g = gerar.call(frase)
		_ok(not g.receitas[0].pecas.has("cabelo") and g.receitas[0].travado("cabelo"), "%s: sem cabelo, travado" % frase)
	g = gerar.call("uma mulher de bumbum grande e panturrilhas grossas, 1,80 m")
	_ok(g.receitas[0].formas["corpo_gluteo"] > 0.3 and g.receitas[0].formas["corpo_panturrilhas"] > 0.3 and is_equal_approx(g.receitas[0].altura, 1.12), "formas novas e altura em metros: %s %.2f" % [g.receitas[0].formas, g.receitas[0].altura])
	g = gerar.call("uma mulher com roupa de festa")
	_ok(g.receitas[0].trajes.has("festa") and g.receitas[0].trajes["festa"].has("cores") and g.receitas[0].trajes["festa"]["pecas"].get("vestido", "") == "vestido_f56", "roupa de festa: vestido e sapato, em cores de festa: %s" % [g.receitas[0].trajes])
	g = gerar.call("3 homens de barba cheia ruiva e olheiras, sem maquiagem")
	_ok(g.receitas.size() == 3 and Array(g.avisos).all(func(t: String) -> bool: return t.contains("a idade não foi dita")) and g.receitas.all(func(r: ReceitaNpc) -> bool:
		var pedidos := r.decalques.filter(func(c: Dictionary) -> bool: return not c.get("sorteada", false))
		return pedidos == [{"desenho": "barba_cheia", "lugar": "queixo", "cor": "#a8452a"}, {"desenho": "rugas_olheiras", "lugar": "olhos"}] \
			and r.decalques.filter(func(c: Dictionary) -> bool: return c["desenho"].begins_with("barba") or c["desenho"].begins_with("rugas")).size() == 2), "barba e olheiras pedidas: %s" % [g.avisos])
	g = gerar.call("30 homens altos sem barba")
	_ok(g.receitas.size() == 30 and not g.receitas.any(func(r: ReceitaNpc) -> bool: return r.decalques.any(func(c: Dictionary) -> bool: return c["desenho"].begins_with("barba"))), "sem barba: nenhum dos 30 tem")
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


# --- Bloco 10: feições e tipos de olho (BP2.1) ---

func _testar_feicoes_e_olhos() -> void:
	var todas := Configuracao.carregar_bases()
	_ok(Resumo.sorteios(todas, 10) == SORTEIOS_DO_10, "os sorteios do catálogo 10 mudaram")
	_ok(Resumo.familias(todas, 10) == FAMILIAS_DO_10, "as famílias do catálogo 10 mudaram")
	for sexo: String in _montadores:
		var montador := _montadores[sexo]
		var catalogo := montador.catalogo
		var antes := Sorteador.ids_do_sorteio(catalogo, "rosto", 10)
		var agora := Sorteador.ids_do_sorteio(catalogo, "rosto", 0)
		_ok(antes == PackedStringArray(["rosto_%s101" % sexo]), "%s: no catálogo 10 só há o rosto de antes: %s" % [sexo, antes])
		_ok(agora.size() == 7 and agora.has("rosto_m101") == false, "%s: 7 feições no sorteio de hoje: %s" % [sexo, agora])
		_ok(catalogo.do_encaixe("rosto").size() == (7 if sexo == "f" else 8), "%s: e o rosto de antes segue no painel" % sexo)
		_ok(not catalogo.tem_encaixe("olhos", 10) and Sorteador.ids_do_sorteio(catalogo, "olhos", 0).size() == 4, "%s: 4 tipos de olho, que não havia no 10" % sexo)
		# Sem o tipo de olho, a receita de antes fica com a malha e a íris de antes.
		var velha := montador.montar(_receita(sexo))
		var malha_velha := _rosto_de(velha)
		_ok(not malha_velha.has_meta(Montador.Pintor.META_TEXTURAS), "%s: receita sem olhos não troca nada" % sexo)
		var iris_velha: Texture2D = _materiais(velha)["Propria_Olhos_IRIS"].get_shader_parameter(&"_MainTex")
		var vistos := {}
		for feicao: String in agora:
			for olho: String in Sorteador.ids_do_sorteio(catalogo, "olhos", 0):
				var r := _receita(sexo)
				r.pecas["rosto"] = feicao
				r.pecas["olhos"] = olho
				var no := montador.montar(r)
				var malha := _rosto_de(no)
				_ok(montador.avisos.is_empty() and malha != null, "%s com %s monta sem aviso: %s" % [feicao, olho, montador.avisos])
				vistos[hash(malha.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])] = true
				_ok(_materiais(no)["Propria_Olhos_IRIS"].get_shader_parameter(&"_MainTex") != iris_velha, "%s: a íris é a do tipo de olho" % olho)
				_ok(_nomes_de_forma(malha) == _nomes_de_forma(malha_velha), "%s com %s: as mesmas formas de expressão do rosto de antes" % [feicao, olho])
				no.free()
		_ok(vistos.size() == agora.size() * 4, "%s: cada par de feição e olho é um rosto diferente (%d)" % [sexo, vistos.size()])
		velha.free()
		# Todo rosto tem a forma de cada tipo de olho.
		for peca: CatalogoPecas.Peca in catalogo.do_encaixe("rosto"):
			var formas: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(peca.caminho_formas))
			var texto := JSON.stringify(formas)
			for olho: CatalogoPecas.Peca in catalogo.do_encaixe("olhos"):
				_ok(texto.contains('"%s"' % olho.forma), "%s tem a forma %s" % [peca.id, olho.forma])
		# O traje troca a roupa, não a pessoa.
		var vestida := _receita(sexo)
		vestida.pecas["rosto"] = agora[2]
		vestida.pecas["olhos"] = "olhos_%s103" % sexo
		vestida.trajes = {"festa": {"pecas": {"cima": PECAS[sexo]["cima"]}, "cores": {}}}
		var de_festa := Assador.receita_do_traje(vestida, "festa", _base(sexo))
		_ok(de_festa.pecas["rosto"] == agora[2] and de_festa.pecas["olhos"] == "olhos_%s103" % sexo, "%s: o traje guarda feição e olhos: %s" % [sexo, de_festa.pecas])
	# Filhos puxam o tipo de olho de um dos pais, no catálogo de hoje.
	var pais := [_receita("f"), _receita("m")]
	pais[0].pecas["olhos"] = "olhos_f103"
	pais[1].pecas["olhos"] = "olhos_m104"
	var irmaos := Lote.new().gerar({"quantidade": 8, "idade": "jovem", "pais": pais, "semente": 9})
	_ok(irmaos.size() == 8 and irmaos.all(func(f: ReceitaNpc) -> bool: return str(f.pecas["olhos"]).right(3) in ["103", "104"]), "filhos com os olhos de um dos pais: %s" % [irmaos.map(func(f: ReceitaNpc) -> String: return f.pecas.get("olhos", ""))])
	# Um NPC com feição e olho novos também é assado e aceito.
	_apagar(PASTA)
	for sexo: String in _montadores:
		var r := _receita(sexo)
		r.id = "0123456789ad" if sexo == "f" else "0123456789ae"
		r.pecas["rosto"] = "rosto_%s103" % sexo
		r.pecas["olhos"] = "olhos_%s103" % sexo
		var feito := await Assador.new(PASTA).assar(r)
		_ok(feito.passa, "%s: feição e olho novos passam na entrega: %s" % [sexo, feito.texto()])
	blocos += 1


# --- Bloco 11: cabelos (BP2.2) ---

func _testar_cabelos() -> void:
	var todas := Configuracao.carregar_bases()
	_ok(Resumo.sorteios(todas, 11) == SORTEIOS_DO_11, "os sorteios do catálogo 11 mudaram")
	_ok(Resumo.familias(todas, 11) == FAMILIAS_DO_11, "as famílias do catálogo 11 mudaram")
	var antigos := {"f": ["cabelo_f101", "cabelo_f102"], "m": ["cabelo_m101"]}
	for sexo: String in _montadores:
		var montador := _montadores[sexo]
		var catalogo := montador.catalogo
		var agora := Sorteador.ids_do_sorteio(catalogo, "cabelo", 0)
		_ok(agora.size() == 9 and not Array(agora).any(func(id: String) -> bool: return antigos[sexo].has(id)), "%s: 9 cabelos no sorteio: %s" % [sexo, agora])
		_ok(Array(Sorteador.ids_do_sorteio(catalogo, "cabelo", 11)) == antigos[sexo], "%s: no catálogo 11, só os de antes" % sexo)
		_ok(catalogo.do_encaixe("cabelo").size() == 9 + antigos[sexo].size(), "%s: e os de antes seguem no painel" % sexo)
		_ok(catalogo.peca("rosto_%s101" % sexo).largura.is_empty() and catalogo.peca("rosto_%s103" % sexo).largura.get("rosto_macas", 0.0) > 0.3, "%s: a feição diz quanto alarga o rosto" % sexo)
		# O rosto mais largo que a receita consegue: a feição marcante com o traço no máximo.
		var sem := _pele(sexo, "rosto_%s101" % sexo, {})
		var largo := _pele(sexo, "rosto_%s103" % sexo, {"rosto_macas": 1.0})
		for id: String in antigos[sexo]:
			_ok(_pontos_de(sexo, id, "rosto_%s101" % sexo, {}) == _pontos_de(sexo, id, "rosto_%s103" % sexo, {"rosto_macas": 1.0}), "%s: cabelo de antes não se mexe" % id)
		for id: String in agora:
			var perto := _pontos_de(sexo, id, "rosto_%s101" % sexo, {})
			var aberto := _pontos_de(sexo, id, "rosto_%s103" % sexo, {"rosto_macas": 1.0})
			_ok(montador.avisos.is_empty(), "%s: monta sem aviso: %s" % [id, montador.avisos])
			_ok(perto != aberto, "%s: acompanha o rosto" % id)
			_ok(_pontos_de(sexo, id, "rosto_%s103" % sexo, {}) != perto, "%s: acompanha a feição mesmo sem traço na receita" % id)
			var entrou := _quanto_entrou(perto, aberto, sem, largo)
			_ok(entrou < 0.0012, "%s: a mecha do lado entra %.1f mm na pele do rosto largo" % [id, entrou * 1000.0])
			_testar_chapeu(id, sexo)
		var de_antes := _pontos_de(sexo, antigos[sexo][0], "rosto_%s101" % sexo, {})
		var entrava := _quanto_entrou(de_antes, de_antes, sem, largo)
		_ok(entrava > 0.003, "%s: a conta acima pega o cabelo que não acompanha (%.1f mm)" % [sexo, entrava * 1000.0])
		medidas.append("%s: no rosto mais largo, o cabelo de antes entrava %.1f mm na pele" % [sexo, entrava * 1000.0])
	# Com molas, feição larga e altura diferente, passa na entrega.
	_apagar(PASTA)
	for id: String in ["cabelo_f104", "cabelo_f106", "cabelo_f108", "cabelo_m103", "cabelo_m106", "cabelo_m107", "cabelo_f109", "cabelo_f111", "cabelo_m109"]:
		var sexo := id[7]
		var r := _receita(sexo)
		r.id = "012345678" + ("f" if sexo == "f" else "e") + id.right(2)
		r.altura = 0.95
		r.pecas["cabelo"] = id
		r.pecas["rosto"] = "rosto_%s103" % sexo
		var feito := await Assador.new(PASTA).assar(r)
		_ok(feito.passa, "%s passa na entrega: %s" % [id, feito.texto()])
	blocos += 1


# --- Bloco 12: roupa costurada no corpo próprio (BP2.3) ---

func _testar_costura() -> void:
	var todas := Configuracao.carregar_bases()
	_ok(Resumo.sorteios(todas, 12) == SORTEIOS_DO_12, "os sorteios do catálogo 12 mudaram")
	_ok(Resumo.familias(todas, 12) == FAMILIAS_DO_12, "as famílias do catálogo 12 mudaram")
	var lista: Array = JSON.parse_string(FileAccess.get_file_as_string("res://ferramentas/blender/pecas_proprias.json"))["pecas"]
	var nossas: Array = lista.filter(func(p: Dictionary) -> bool: return not p.get("infantil", false)).map(func(p: Dictionary) -> String: return p["nome"])
	_ok(nossas.size() == 51, "são 51 peças de adulto para costurar (%d)" % nossas.size())
	for sexo: String in _montadores:
		var montador := _montadores[sexo]
		var catalogo := montador.catalogo
		var base := _base(sexo)
		var pele_toda := _faces_do_corpo(catalogo)
		for id: String in nossas.filter(func(n: String) -> bool: return n.get_slice("_", 1).begins_with(sexo)):
			var encaixe := id.get_slice("_", 0)
			var peca := catalogo.peca(id)
			if peca == null:
				_ok(false, "%s: %s não está no catálogo" % [sexo, id])
				continue
			_ok(peca.encaixe == encaixe and peca.procedencia == "propria_costura" and (int(base.desde_catalogo.get(id, 0)) == 15 or NOVAS_DO_18[sexo].has(id)), "%s: no encaixe %s, com origem de costura e no sorteio do 15 ou do 18 em diante" % [id, encaixe])
			var r := _vestida(sexo, [id])
			var no := montador.montar(r)
			_ok(montador.avisos.is_empty(), "%s: monta sem aviso: %s" % [id, montador.avisos])
			var triangulos := _triangulos_do_encaixe(no, encaixe)
			_ok(triangulos > 0 and triangulos <= TRIANGULOS_DA_COSTURA[encaixe], "%s: %d triângulos" % [id, triangulos])
			if encaixe == "vestido":
				_ok(_triangulos_do_encaixe(no, "cima") == 0 and _triangulos_do_encaixe(no, "baixo") == 0, "%s: não leva a roupa da vila por baixo" % id)
				_ok(_triangulos_do_corpo(montador, r) < pele_toda, "%s: esconde a pele que cobre" % id)
			no.free()
			if encaixe in ["cima", "vestido", "baixo"]:
				var larga := _vestida(sexo, [id])
				larga.formas.assign({"corpo_quadril": 1.0, "corpo_coxas": 1.0})
				_ok(_pontos_do_encaixe(montador, larga, encaixe) != _pontos_do_encaixe(montador, r, encaixe), "%s: acompanha o corpo" % id)
		# Chapéu e elmo vão com a cabeça: o corpo largo não entorta a aba.
		var com_aba := _vestida(sexo, ["cabeca_%s54" % sexo])
		var com_aba_larga := _vestida(sexo, ["cabeca_%s54" % sexo])
		com_aba_larga.formas.assign({"corpo_ombros": 1.0, "corpo_peso": 1.0})
		_ok(_pontos_do_encaixe(montador, com_aba_larga, "cabeca") == _pontos_do_encaixe(montador, com_aba, "cabeca"), "%s: o chapéu não anda com o corpo" % sexo)
		# Peça de cabeça ajeita o cabelo por baixo.
		var com_chapeu := _vestida(sexo, ["cabeca_%s52" % sexo])
		var no := montador.montar(com_chapeu)
		var sem := montador.montar(_vestida(sexo, []))
		_ok(_cabelo_de(no).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] != _cabelo_de(sem).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX], "%s: o chapéu aperta o cabelo" % sexo)
		no.free()
		sem.free()
		# A cor da receita pega o pano e não o resto.
		var pintada := _vestida(sexo, ["cima_%s52" % sexo])
		pintada.cores["blusa"] = Color("#a02020")
		no = montador.montar(pintada)
		var material := _materiais(no)["Propria_cima_%s52_CLOTH" % sexo] as ShaderMaterial
		_ok(material.get_shader_parameter(&"pano_quantas") != null and int(material.get_shader_parameter(&"pano_quantas")) > 0, "%s: a camisa de linho aceita cor no pano" % sexo)
		no.free()
		# O chapéu escolhido como item veste a peça costurada.
		var item := _receita(sexo)
		ValoresModulos.escrever(item.modulos, "equipamento", "cabeca_topo", "chapeu_de_palha")
		no = montador.montar(item)
		_ok(_triangulos_do_encaixe(no, "cabeca") > 0, "%s: o item chapéu de palha aparece: %s" % [sexo, montador.avisos])
		no.free()
	_testar_pano_coberto()
	var sorteados := Lote.new().gerar({"quantidade": 60, "semente": 12, "catalogo": 14})
	_ok(sorteados.all(func(r: ReceitaNpc) -> bool: return not r.pecas.values().any(func(id: Variant) -> bool: return nossas.has(id))), "nenhuma costurada sai no sorteio do catálogo 14")
	# A armadura inteira e o hábito passam na conferência de origem.
	_apagar(PASTA)
	var conjuntos := {"f": ["cima_f51", "baixo_f51", "ombros_f51", "cabeca_f53"], "m": ["vestido_m51", "cabeca_m51"]}
	for sexo: String in _montadores:
		var r := _vestida(sexo, conjuntos[sexo])
		r.id = "0123456789ba" if sexo == "f" else "0123456789bb"
		var solto := _montadores[sexo].montar(r)
		medidas.append("%s, costurada: %s" % [sexo, _medir(solto)])
		solto.free()
		var feito := await Assador.new(PASTA).assar(r)
		_ok(feito.passa, "%s: %s passa na entrega: %s" % [sexo, conjuntos[sexo], feito.texto()])
	blocos += 1


## A21: a calça não é desenhada onde a camisa a tapa, e a das grevas (duas malhas) e a da criança ficam inteiras.
func _testar_pano_coberto() -> void:
	for sexo: String in _montadores:
		var montador := _montadores[sexo]
		var calca := "baixo_%s101" % sexo
		var pasta := montador.catalogo.peca(calca).caminho_mascara.get_base_dir()
		for cima: String in ["cima_%s101" % sexo, "cima_%s52" % sexo, "cima_%s56" % sexo]:
			_ok(FileAccess.file_exists(pasta.path_join("%s__sob__%s.json" % [calca, cima])), "%s: falta a máscara dela sob %s" % [calca, cima])
			var r := _vestida(sexo, [calca, cima])
			var com := _triangulos_da_peca(montador, r, "baixo")
			montador.usar_mascaras = false
			var inteira := _triangulos_da_peca(montador, r, "baixo")
			montador.usar_mascaras = true
			_ok(com > inteira / 2 and com < inteira, "%s sob %s: %d de %d triângulos" % [calca, cima, com, inteira])
			_ok(montador.avisos.is_empty(), "%s sob %s: %s" % [calca, cima, montador.avisos])
		for arquivo: String in DirAccess.get_files_at(pasta):
			_ok(not arquivo.contains("__sob__") or not arquivo.contains("_%s7" % sexo), "%s: roupa de criança não perde pano" % arquivo)


static func _triangulos_da_peca(montador: Montador, r: ReceitaNpc, encaixe: String) -> int:
	var no := montador.montar(r)
	var quantos := _triangulos_do_encaixe(no, encaixe)
	no.free()
	return quantos


# --- Bloco 13: roupas do povo (BP2.4) ---

## O sapato e a faixa saem de roupa.py; a saia longa, o vestido, o casaco e o avental já passaram um a um no bloco 12.
func _testar_povo() -> void:
	var todas := Configuracao.carregar_bases()
	_ok(Resumo.sorteios(todas, 13) == SORTEIOS_DO_13, "os sorteios do catálogo 13 mudaram")
	_ok(Resumo.familias(todas, 13) == FAMILIAS_DO_13, "as famílias do catálogo 13 mudaram")
	var trajes := {
		"f": [["faixa_f101", "calcado_f102"], ["baixo_f56", "cima_f52", "calcado_f102"], ["baixo_f56", "cima_f53", "calcado_f102"],
			["vestido_f56", "faixa_f101", "calcado_f102"], ["cima_f56", "baixo_f56", "calcado_f102"]],
		"m": [["faixa_m101", "calcado_m102"], ["cima_m56", "calcado_m102"]],
	}
	_apagar(PASTA)
	for sexo: String in _montadores:
		var montador := _montadores[sexo]
		var base := _base(sexo)
		for id: String in ["calcado_%s102" % sexo, "faixa_%s101" % sexo]:
			var encaixe := id.get_slice("_", 0)
			var peca := montador.catalogo.peca(id)
			_ok(peca != null and peca.encaixe == encaixe and base.encaixes.has(encaixe) and int(base.desde_catalogo.get(id, 0)) == 15, "%s: no encaixe %s e no sorteio do 15 em diante" % [id, encaixe])
			if peca == null:
				continue
			var no := montador.montar(_vestida(sexo, [id]))
			var triangulos := _triangulos_do_encaixe(no, encaixe)
			_ok(triangulos > 0 and triangulos <= TRIANGULOS_DO_POVO[encaixe], "%s: %d triângulos" % [id, triangulos])
			no.free()
			var larga := _vestida(sexo, [id])
			larga.formas.assign({"corpo_quadril": 1.0, "corpo_peso": 1.0, "corpo_panturrilhas": 1.0})
			_ok(_pontos_do_encaixe(montador, larga, encaixe) != _pontos_do_encaixe(montador, _vestida(sexo, [id]), encaixe), "%s: acompanha o corpo" % id)
		# Cada peça nova aceita a cor da sua zona.
		var com_cor := {"calcado_%s102" % sexo: "couro", "faixa_%s101" % sexo: "calca", "cima_%s56" % sexo: "roupa"}
		if sexo == "f":
			com_cor.merge({"baixo_f56": "calca", "vestido_f56": "roupa", "cima_f53": "roupa"})
		for id: String in com_cor:
			var pintada := _vestida(sexo, [id])
			pintada.cores[com_cor[id]] = Color("#2050a0")
			var no := montador.montar(pintada)
			var material := _materiais(no).get("Propria_%s_CLOTH" % id) as ShaderMaterial
			var quantas: Variant = material.get_shader_parameter(&"pano_quantas") if material != null else null
			_ok(quantas != null and int(quantas) > 0, "%s: aceita a cor de %s" % [id, com_cor[id]])
			no.free()
		for i: int in trajes[sexo].size():
			var traje: Array = trajes[sexo][i]
			var r := _vestida(sexo, traje)
			r.id = "0123456789%s%d" % ["c" if sexo == "f" else "d", i]
			var no := montador.montar(r)
			_ok(montador.avisos.is_empty(), "%s monta sem aviso: %s" % [traje, montador.avisos])
			if i == trajes[sexo].size() - 1:
				medidas.append("%s, povo: %s" % [sexo, _medir(no)])
			no.free()
			var feito := await Assador.new(PASTA).assar(r)
			_ok(feito.passa, "%s passa na entrega: %s" % [traje, feito.texto()])
	blocos += 1


# --- Bloco 14: a roupa nova no sorteio (BP2.5) ---

func _testar_liberadas() -> void:
	var todas := Configuracao.carregar_bases()
	_ok(Resumo.sorteios(todas, 14) == SORTEIOS_DO_14, "os sorteios do catálogo 14 mudaram")
	_ok(Resumo.familias(todas, 14) == FAMILIAS_DO_14, "as famílias do catálogo 14 mudaram")
	_ok(Resumo.sorteios(todas, 15) == SORTEIOS_DO_15, "os sorteios do catálogo 15 mudaram")
	_ok(Resumo.familias(todas, 15) == FAMILIAS_DO_15, "as famílias do catálogo 15 mudaram")
	var perfis := Configuracao.carregar_perfis_de_sorteio()
	for sexo: String in _montadores:
		var montador := _montadores[sexo]
		var catalogo := montador.catalogo
		var base := _base(sexo)
		_ok(base.fora_do_sorteio.is_empty() and catalogo.versoes.atual() >= 15, "%s: nada reservado, catálogo 15" % sexo)
		for id: String in base.desde_catalogo:
			var peca := catalogo.peca(id)
			_ok(peca != null and not Sorteador.ids_do_sorteio(catalogo, peca.encaixe, 14).has(id)
				and Sorteador.ids_do_sorteio(catalogo, peca.encaixe, 0).has(id), "%s: no sorteio do 15 em diante" % id)
		for id: String in base.nao_combinam:
			_ok(catalogo.peca(id) != null and base.nao_combinam[id].all(func(outra: String) -> bool: return catalogo.peca(outra) != null), "%s: os pares proibidos existem" % id)
		# Todo perfil (e quem não tem ofício) sai vestido por inteiro, sem par proibido, e cada roupa diferente monta sem aviso.
		var roupas := {}
		var usadas := {}
		for perfil_npc: Variant in [null] + Array(perfis):
			var do_perfil := {}
			for semente: int in 60:
				var r := ReceitaNpc.new()
				r.usar_base(base)
				r.catalogo = catalogo.versoes.atual()
				var s := Sorteador.sortear(r, semente * 131 + 7, catalogo, perfil_npc)
				var roupa := _roupa_de(s)
				do_perfil[str(roupa)] = true
				roupas[str(roupa)] = s
				for id: String in roupa.values():
					usadas[id] = true
				var inteira := roupa.has("vestido") != (roupa.has("cima") and roupa.has("baixo")) and roupa.has("calcado")
				_ok(inteira and _sem_par_proibido(s), "%s %s: roupa inteira e sem par proibido: %s" % [sexo, perfil_npc.id if perfil_npc != null else "livre", roupa])
			_ok(do_perfil.size() >= 2, "%s %s: mais de uma roupa (%d)" % [sexo, perfil_npc.id if perfil_npc != null else "livre", do_perfil.size()])
		for chave: String in roupas:
			var no := montador.montar(roupas[chave])
			_ok(no != null and montador.avisos.is_empty(), "%s: monta sem aviso: %s %s" % [sexo, chave, montador.avisos])
			if no != null:
				no.free()
		for id: String in base.desde_catalogo:
			_ok(usadas.has(id), "%s: algum perfil usa" % id)
		# Traje escrito com id errado sumiria calado: todo id dos trajes próprios do sexo existe, no encaixe certo.
		for perfil_npc: Variant in perfis:
			for traje: Dictionary in perfil_npc.trajes:
				if traje.get("fonte", "") != "propria":
					continue
				for encaixe: String in traje["pecas"]:
					for id: String in traje["pecas"][encaixe]:
						if id.get_slice("_", 1).begins_with(sexo):
							var peca := catalogo.peca(id)
							_ok(peca != null and peca.encaixe == encaixe and traje["encaixes"].has(encaixe), "%s: traje pede %s em %s" % [perfil_npc.id, id, encaixe])
		# Peça travada que nenhum traje do perfil aceita: o resto vem da roupa de morador, sem par proibido.
		if sexo == "f":
			var guarda: Variant = perfis.filter(func(p: Variant) -> bool: return p.id == "guarda")[0]
			for semente: int in 20:
				var r := ReceitaNpc.new()
				r.usar_base(base)
				r.catalogo = catalogo.versoes.atual()
				r.pecas["baixo"] = "baixo_f56"
				r.travar("baixo", true)
				var s := Sorteador.sortear(r, semente, catalogo, guarda)
				_ok(s.pecas["baixo"] == "baixo_f56" and s.pecas.has("cima") and _sem_par_proibido(s), "guarda de saia longa travada: %s" % [s.pecas])
		# Variações não vestem armadura em morador nem juntam par proibido.
		var lote := Lote.new()
		var original := lote.gerar({"quantidade": 1, "sexo": sexo, "semente": 4})[0]
		original.pecas["cima"] = "cima_%s52" % sexo
		original.pecas["baixo"] = "baixo_f56" if sexo == "f" else "baixo_m101"
		original.pecas.erase("vestido")
		original.pecas.erase("faixa")
		_ok(lote.iniciar_variacoes(original, 60, 9), "%s: varia: %s" % [sexo, lote.erro])
		var npc := lote.proximo()
		while npc != null:
			_ok(_sem_par_proibido(npc) and not npc.pecas.values().any(func(id: String) -> bool: return id.right(2) in ["51", "54", "57"] or id == "calcado_%s104" % sexo), "%s: variação de morador: %s" % [sexo, npc.pecas])
			npc = lote.proximo()
	# 60 moradores, sem dois parecidos.
	var lote := Lote.new()
	var gente := moradores(lote, 2)
	var tracos := gente.map(func(r: ReceitaNpc) -> Dictionary: return Parecido.tracos(r))
	var pares := Parecido.pares_parecidos(tracos)
	_ok(gente.size() == 60 and lote.sem_jeito.is_empty() and pares.is_empty(), "60 moradores sem dois parecidos: %d, %s" % [gente.size(), pares])
	_ok(gente.all(func(r: ReceitaNpc) -> bool: return r.base.begins_with("propria_") and _sem_par_proibido(r)), "os 60 na base própria, sem par proibido")
	var vistas := {}
	for r: ReceitaNpc in gente:
		vistas[str(r.sexo, _roupa_de(r))] = true
	medidas.append("60 moradores: %d roupas diferentes" % vistas.size())
	blocos += 1


## Os 60 de MORADORES, com o lote evitando parecidos, como o pedido faz. Usado também por foto_base_propria.gd.
static func moradores(lote: Lote, semente: int) -> Array[ReceitaNpc]:
	lote.conhecer([])
	var lista: Array[ReceitaNpc] = []
	for i: int in MORADORES.size():
		var grupo: Array = MORADORES[i]
		lista.append_array(lote.gerar({"quantidade": grupo[2], "perfil": grupo[0], "classe": grupo[1], "semente": semente * 100 + i}))
	return lista


static func _roupa_de(r: ReceitaNpc) -> Dictionary:
	var roupa := {}
	for encaixe: String in ["cima", "baixo", "vestido", "calcado", "cabeca", "ombros", "faixa", "maos"]:
		if r.pecas.has(encaixe):
			roupa[encaixe] = r.pecas[encaixe]
	return roupa


# --- Bloco 15: os desenhos do rosto (A20, parte 2) ---

## Quantos pontos pintados há no papel do rosto, no todo ou numa área em cm (x para a esquerda da pessoa, y acima do queixo).
static func _pintados(marcas: MarcasVivas, area: Rect2 = Rect2()) -> int:
	var svg: String = marcas._por_parte.get("rosto", "")
	if svg.is_empty():
		return 0
	var imagem := MarcasVivas.desenhar(svg, 1.0)
	imagem.clear_mipmaps()
	if area.has_area():
		var k := Vector2(marcas._mapa["rosto_por_cm"][0], marcas._mapa["rosto_por_cm"][1])
		var zero := Vector2(marcas._mapa["rosto_zero"][0], marcas._mapa["rosto_zero"][1])
		imagem = imagem.get_region(Rect2i(Rect2(zero + Vector2(area.position.x, -area.end.y) * k, area.size * k)))
	var bytes := imagem.get_data()
	var n := 0
	for i: int in range(3, bytes.size(), 4):
		n += int(bytes[i] > 8)
	return n


static func _marcas_de(npc: Node3D) -> MarcasVivas:
	return npc.get_node_or_null(NodePath(MarcasVivas.NOME_DO_NO)) as MarcasVivas


func _testar_desenhos_do_rosto() -> void:
	var todas := Configuracao.carregar_bases()
	_ok(Resumo.sorteios(todas, 16) == SORTEIOS_DO_16, "os sorteios do catálogo 16 mudaram")
	_ok(Resumo.familias(todas, 16) == FAMILIAS_DO_16, "as famílias do catálogo 16 mudaram")
	var desenhos: Desenhos = Desenhos.do_projeto()
	var do_rosto: Array = desenhos.lista().filter(func(d: Dictionary) -> bool: return d["tipo"] in SorteioDeCamadas.TIPO_DESDE)
	_ok(do_rosto.size() >= 20, "%d desenhos do rosto" % do_rosto.size())
	for sexo: String in _montadores:
		var montador := _montadores[sexo]
		var base := _base(sexo)
		var dados := base.dados_das_camadas()
		var lugares: Dictionary = dados["lugares"]
		var feicoes: Dictionary = dados["rosto"]["feicoes"]
		# Todo rosto do catálogo e o da criança têm medidas: feição nova pede medir_papel_do_rosto.py.
		for id: String in Array(montador.catalogo.versoes.ids(base.id, "rosto", montador.catalogo.versoes.atual())) + ["corpo_infantil_" + sexo]:
			_ok(feicoes.has(id) and feicoes[id]["linhas"].size() == dados["rosto"]["padrao"].size(), "%s tem as medidas do papel do rosto" % id)
			if feicoes.has(id):
				var alturas: Array = feicoes[id]["linhas"].map(func(l: Array) -> float: return l[0])
				_ok(range(1, alturas.size()).all(func(i: int) -> bool: return alturas[i] > alturas[i - 1]), "%s: as linhas sobem do queixo à testa" % id)
				# O ponto medido na feição cai no mesmo ponto do rosto padrão.
				for i: int in alturas.size():
					var angulo: float = float(feicoes[id]["linhas"][i][1]) / float(dados["rosto"]["raio"])
					var ponto := Vector3(sin(angulo) * 0.08, alturas[i], float(feicoes[id]["eixo"]) + cos(angulo) * 0.08)
					var foi := Camadas.no_rosto_padrao(PackedVector3Array([ponto]), feicoes[id], dados["rosto"])[0]
					var lado := atan2(foi.x, foi.z) * float(dados["rosto"]["raio"])
					_ok(absf(foi.y * 100.0 - float(dados["rosto"]["padrao"][i][0])) < 0.01 and absf(lado - float(dados["rosto"]["padrao"][i][1])) < 0.02, "%s: a linha %d cai na do padrão" % [id, i])
		for d: Dictionary in do_rosto:
			_ok(d["lugares"].all(func(l: String) -> bool: return lugares.has(l) and lugares[l]["parte"] == "rosto" and Desenhos.combina(d, l, lugares))
				and not Desenhos.combina(d, "braco_e", lugares), "%s: só nos lugares do rosto" % d["id"])
		_ok(not Desenhos.combina(desenhos.desenho("bordado_estrela"), "testa", lugares) and Desenhos.combina(desenhos.desenho("tatuagem_lua"), "testa", lugares), "bordado não vai no rosto; tatuagem vai")
		# Cada desenho pinta o rosto, e só ele, sem malha nem material a mais.
		var liso := montador.montar(_receita(sexo))
		var malhas := liso.find_children("*", "MeshInstance3D", true, false).size()
		liso.free()
		var r := _receita(sexo)
		r.decalques = [{"desenho": "barba_cheia", "lugar": "queixo"}]
		var npc := montador.montar(r)
		var marcas := _marcas_de(npc)
		_ok(npc.find_children("*", "MeshInstance3D", true, false).size() == malhas and montador.avisos.is_empty(), "%s: barba sem malha a mais: %s" % [sexo, montador.avisos])
		_ok(_pintados(marcas, Rect2(-3, 0, 6, 2)) > 2000 and _pintados(marcas, Rect2(-7, 8, 14, 5)) == 0 and marcas._por_parte.get("pele", "").is_empty(), "%s: a barba fica no queixo, longe dos olhos e fora do corpo" % sexo)
		for d: Dictionary in do_rosto:
			marcas.por_camadas([{"desenho": d["id"], "lugar": d["lugares"][0]}])
			_ok(marcas.avisos.is_empty() and _pintados(marcas) > 8, "%s %s: aparece (%d pontos)" % [sexo, d["id"], _pintados(marcas)])
		marcas.por_camadas([])
		_ok(_pintados(marcas) == 0, "%s: sem camada, o rosto fica limpo" % sexo)
		for id: String in ["cicatriz", "cicatriz_costurada"]:
			for lugar: String in desenhos.marca(id)["lugares"]:
				_ok(marcas.marcar(id, 1.0, {"lugar": lugar}).is_empty() and marcas.avisos.is_empty() and (_pintados(marcas) > 20) == (lugares[lugar]["parte"] == "rosto"), "%s: %s em %s" % [sexo, id, lugar])
				marcas.tirar(id)
		_ok(marcas.marcar("choro").is_empty() and marcas.avisos.is_empty() and _pintados(marcas) > 100 and marcas.expressao_pedida().size() > 0, "%s: o choro molha o rosto e pede a expressão" % sexo)
		npc.free()
		_testar_rosto_de_crianca(sexo, desenhos)
		_testar_sorteio_do_rosto(sexo, desenhos)
		await _testar_aba_do_rosto(sexo)
	await _assar_com_barba()
	blocos += 1


## Criança: só sardas e pintas, em todos os caminhos.
func _testar_rosto_de_crianca(sexo: String, desenhos: Desenhos) -> void:
	var r := _receita(sexo)
	r.idade = TravaCrianca.IDADE
	r.pecas = {"cabelo": _base(sexo).cabelos_infantis[0], "cima": "cima_%s71" % sexo, "baixo": "baixo_%s71" % sexo, "calcado": "calcado_%s71" % sexo}
	var npc := _montadores[sexo].montar(r)
	Camadas.preparar_para_o_jogo(npc, _base(sexo))
	var marcas := MarcasVivas.para(npc, desenhos.dados, 1.0, false) as MarcasVivas
	for d: Dictionary in desenhos.lista():
		var camada := {"desenho": d["id"], "lugar": d["lugares"][0]}
		var pode: bool = d["tipo"] in ["sardas", "pintas"]
		_ok(TravaCrianca.serve_a_camada(camada) == pode, "%s em criança: %s" % [d["id"], pode])
		var receita := ReceitaNpc.de_dicionario(r.para_dicionario().merged({"decalques": [camada]}, true)) as ReceitaNpc
		receita.aplicar_trava_de_crianca(_montadores[sexo].catalogo.infantis())
		_ok(receita.decalques.size() == int(pode), "%s na receita de criança: %s" % [d["id"], pode])
		marcas.por_camadas([camada])
		_ok((_pintados(marcas) > 8) == pode and marcas.avisos.is_empty() == pode, "%s no jogo, em criança: %s" % [d["id"], pode])
	marcas.por_camadas([])
	for id: String in ["cicatriz", "cicatriz_costurada", "choro"]:
		_ok(not marcas.marcar(id, 1.0, {"lugar": "bochecha_e"}).is_empty() and _pintados(marcas) == 0, "criança não recebe %s no rosto" % id)
	npc.free()
	for semente: int in 60:
		_ok(Sorteador.sortear(r, semente, _montadores[sexo].catalogo).decalques.is_empty(), "%s: criança não sorteia desenho do rosto" % sexo)


## Moderado, cada tipo em quem o usa, e nada disso antes do catálogo 17.
func _testar_sorteio_do_rosto(sexo: String, desenhos: Desenhos) -> void:
	var catalogo := _montadores[sexo].catalogo
	var contar := func(idade: String, versao: int) -> Dictionary:
		var contas := {"rugas": 0, "sardas": 0, "pintas": 0, "maquiagem": 0, "barba": 0, "muitos": 0}
		for semente: int in 300:
			var r := ReceitaNpc.new()
			r.usar_base(_base(sexo))
			r.catalogo = versao
			r.idade = idade
			r.travar(ReceitaNpc.TRAVA_DA_IDADE, true)
			var tipos: Array = Sorteador.sortear(r, semente, catalogo).decalques.map(func(c: Dictionary) -> String: return desenhos.desenho(c["desenho"])["tipo"])
			for tipo: String in contas:
				contas[tipo] += tipos.count(tipo)
			contas["muitos"] += int(tipos.filter(func(t: String) -> bool: return contas.has(t)).size() > 3)
		return contas
	var adulto: Dictionary = contar.call("", 17)
	var velho: Dictionary = contar.call("velho", 17)
	_ok(contar.call("", 16).values().all(func(n: int) -> bool: return n == 0), "%s: catálogo 16 não sorteia nada no rosto" % sexo)
	_ok(adulto["barba"] == 0 and velho["barba"] == 0 if sexo == "f" else adulto["barba"] > 80 and adulto["barba"] < 190, "%s: barba só em homem, em perto de metade: %s" % [sexo, adulto])
	_ok(adulto["maquiagem"] == 0 if sexo == "m" else adulto["maquiagem"] > 45 and adulto["maquiagem"] < 130, "%s: maquiagem só em mulher, em menos da metade: %s" % [sexo, adulto])
	_ok(adulto["sardas"] < 60 and adulto["pintas"] < 60 and adulto["rugas"] < 40 and adulto["sardas"] > 8 and adulto["pintas"] > 8, "%s: sardas, pintas e rugas são poucas: %s" % [sexo, adulto])
	_ok(velho["rugas"] > 200, "%s: velho quase sempre tem rugas: %s" % [sexo, velho])
	_ok(adulto["muitos"] <= 6, "%s: rosto carregado é raro: %s" % [sexo, adulto])


## A aba: os tipos do rosto aparecem, e cada desenho só oferece os lugares dele.
func _testar_aba_do_rosto(sexo: String) -> void:
	var aba := CamadasPainel.new()
	_raiz.add_child(aba)
	var lugares: Dictionary = _base(sexo).dados_das_camadas()["lugares"]
	aba.montar(lugares, func(_b: Button, _l: bool) -> void: pass)
	var r := _receita(sexo)
	r.decalques = [{"desenho": "barba_cheia", "lugar": "queixo"}]
	aba.atualizar(r)
	var c := aba.controles()
	var ligados := func() -> Array:
		return range(c["lugar"].item_count).filter(func(i: int) -> bool: return not c["lugar"].is_item_disabled(i)).map(func(i: int) -> String: return c["lugar"].get_item_metadata(i))
	_ok(c["tipo"].item_count == 7 and c["marcas"].get_child_count() == 10, "%s: 7 tipos de camada e 9 marcas na aba" % sexo)
	_ok(ligados.call() == ["queixo"], "%s: a barba só oferece o lugar dela: %s" % [sexo, ligados.call()])
	r.decalques = [{"desenho": "bordado_estrela", "lugar": "peito_e"}]
	aba.atualizar(r)
	_ok(ligados.call().has("costas") and not ligados.call().has("testa"), "%s: o bordado não oferece o rosto" % sexo)
	r.idade = TravaCrianca.IDADE
	r.decalques = []
	aba.atualizar(r)
	_ok(c["tipo"].item_count == 2 and not c["por"].disabled, "%s: criança escolhe só sardas e pintas" % sexo)
	aba.free()
	await _raiz.get_tree().process_frame


## O NPC assado leva a barba e a cicatriz do estado, e passa na entrega.
func _assar_com_barba() -> void:
	var r := _receita("m")
	r.id = "0123456789af"
	r.ficha["nome"] = "Prova"
	r.decalques = [{"desenho": "rugas_de_idade", "lugar": "rosto_todo"}, {"desenho": "barba_cheia", "lugar": "queixo"}]
	var feito := await Assador.new(PASTA).assar(r)
	_ok(feito.passa and not feito.teste, "homem de barba assado e aceito: %s" % feito.texto())
	if feito.passa:
		var npc := (load(feito.cena) as PackedScene).instantiate()
		_raiz.add_child(npc)
		await _raiz.get_tree().process_frame
		var com_rosto := 0
		for no: MeshInstance3D in npc.find_children("*", "MeshInstance3D", true, false):
			for s: int in no.mesh.get_surface_count() if no.mesh != null else 0:
				var material := no.get_active_material(s) as ShaderMaterial
				com_rosto += int(material != null and material.resource_name == "Propria_Rosto_PELE" and material.get_shader_parameter(&"camada_textura") != null)
		_ok(com_rosto > 0, "a barba está pintada no NPC assado")
		medidas.append("homem de barba e rugas: %s" % _medir(npc))
		npc.free()
	_apagar(PASTA)


# --- Bloco 16: mais rostos, cabelos e roupas (BP2.8) ---

func _testar_novas_do_18() -> void:
	var todas := Configuracao.carregar_bases()
	_ok(Resumo.sorteios(todas, 17) == SORTEIOS_DO_17, "os sorteios do catálogo 17 mudaram")
	_ok(Resumo.familias(todas, 17) == FAMILIAS_DO_17, "as famílias do catálogo 17 mudaram")
	var perfis := Configuracao.carregar_perfis_de_sorteio()
	var trajes := {
		"f": [["cima_f51", "baixo_f51", "calcado_f104", "maos_f102"], ["cima_f54", "calcado_f103", "maos_f101", "cabeca_f57"], ["vestido_f57", "calcado_f105"], ["vestido_f52", "cabeca_f52"]],
		"m": [["cima_m57", "cabeca_m53"], ["vestido_m53", "cabeca_m51"], ["cima_m52", "ombros_m52", "cabeca_m56"], ["cima_m59", "maos_m101"]],
	}
	_apagar(PASTA)
	for sexo: String in _montadores:
		var montador := _montadores[sexo]
		var catalogo := montador.catalogo
		var base := _base(sexo)
		var usadas := {}
		for perfil_npc: Variant in perfis:
			for semente: int in 60:
				var r := ReceitaNpc.new()
				r.usar_base(base)
				r.catalogo = catalogo.versoes.atual()
				var s := Sorteador.sortear(r, semente * 131 + 7, catalogo, perfil_npc)
				for id: String in s.pecas.values():
					usadas[id] = true
				_ok(not (s.idade == "jovem" and base.cabelos_fora_do_jovem.has(s.pecas.get("cabelo", ""))), "%s %s: jovem calvo na semente %d" % [sexo, perfil_npc.id, s.semente])
				_ok(s.pecas.has("vestido") or (s.pecas.has("cima") and s.pecas.has("baixo")), "%s %s: roupa pela metade na semente %d: %s" % [sexo, perfil_npc.id, s.semente, s.pecas])
				_ok(not Sorteador.PANOS.any(func(a: String) -> bool: return s.cores.has(a) and Sorteador.parece_pele(s.cores[a], s.cores["pele"])),
					"%s %s: pano da cor da pele na semente %d" % [sexo, perfil_npc.id, s.semente])
		for id: String in NOVAS_DO_18[sexo]:
			var peca := catalogo.peca(id)
			var encaixe := id.get_slice("_", 0)
			_ok(peca != null and peca.encaixe == encaixe and base.encaixes.has(encaixe), "%s: está no catálogo, no encaixe %s" % [id, encaixe])
			_ok(not catalogo.versoes.ids(base.id, encaixe, 17).has(id) and catalogo.versoes.ids(base.id, encaixe, 18).has(id), "%s: entra no catálogo 18" % id)
			_ok(usadas.has(id), "%s: algum perfil usa" % id)
			if peca == null or not TRIANGULOS_DO_POVO.has(encaixe):
				continue
			var no := montador.montar(_vestida(sexo, [id]))
			var triangulos := _triangulos_do_encaixe(no, encaixe)
			_ok(montador.avisos.is_empty() and triangulos > 0 and triangulos <= TRIANGULOS_DO_POVO[encaixe], "%s: %d triângulos, avisos %s" % [id, triangulos, montador.avisos])
			no.free()
		for i: int in trajes[sexo].size():
			var r := _vestida(sexo, trajes[sexo][i])
			r.id = "0123456789%s%d" % ["8" if sexo == "f" else "9", i]
			var no := montador.montar(r)
			_ok(montador.avisos.is_empty(), "%s monta sem aviso: %s" % [trajes[sexo][i], montador.avisos])
			medidas.append("%s, %s: %s" % [sexo, trajes[sexo][i], _medir(no)])
			no.free()
			var feito := await Assador.new(PASTA).assar(r)
			_ok(feito.passa, "%s passa na entrega: %s" % [trajes[sexo][i], feito.texto()])
	blocos += 1


func _sem_par_proibido(r: ReceitaNpc) -> bool:
	var base := _base(r.sexo)
	var ids := r.pecas.values()
	return ids.all(func(id: String) -> bool: return base.combina(id, ids))


## A receita completa com estas peças costuradas; o vestido toma o lugar da parte de cima e de baixo.
func _vestida(sexo: String, ids: Array) -> ReceitaNpc:
	var r := _receita(sexo)
	for id: String in ids:
		r.pecas[id.get_slice("_", 0)] = id
		if id.begins_with("vestido"):
			r.pecas.erase("cima")
			r.pecas.erase("baixo")
	return r


static func _malhas_do_encaixe(no: Node3D, encaixe: String) -> Array:
	return no.find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool:
		return m.visible and m.mesh != null and m.get_meta(Camadas.META_ENCAIXE, "") == encaixe)


static func _triangulos_do_encaixe(no: Node3D, encaixe: String) -> int:
	var total_de_triangulos := 0
	for m: MeshInstance3D in _malhas_do_encaixe(no, encaixe):
		for s: int in m.mesh.get_surface_count():
			total_de_triangulos += (m.mesh as ArrayMesh).surface_get_array_index_len(s) / 3
	return total_de_triangulos


## Triângulos do corpo inteiro, como o catálogo diz.
static func _faces_do_corpo(catalogo: CatalogoPecas) -> int:
	var dados: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(catalogo.pasta.path_join("catalogo.json")))
	for item: Dictionary in dados["pecas"]:
		if item["tipo"] == "corpo":
			return int(item["malhas"].values()[0]["faces"])
	return 0


## Triângulos de pele que ficaram: a máscara apaga os tapados.
static func _triangulos_do_corpo(montador: Montador, r: ReceitaNpc) -> int:
	var no := montador.montar(r)
	var quantos := 0
	for m: MeshInstance3D in no.find_children("*", "MeshInstance3D", true, false):
		if m.mesh != null and m.mesh.surface_get_material(0).resource_name.contains("Propria_Corpo"):
			quantos = (m.mesh as ArrayMesh).surface_get_array_index_len(0) / 3
	no.free()
	return quantos


static func _pontos_do_encaixe(montador: Montador, r: ReceitaNpc, encaixe: String) -> PackedVector3Array:
	var no := montador.montar(r)
	var pontos := PackedVector3Array()
	for m: MeshInstance3D in _malhas_do_encaixe(no, encaixe):
		for s: int in m.mesh.get_surface_count():
			pontos.append_array(m.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX])
	no.free()
	return pontos


## Os pontos do cabelo `id` numa receita com esta feição e estes traços.
func _pontos_de(sexo: String, id: String, rosto: String, formas: Dictionary) -> PackedVector3Array:
	var r := _receita(sexo)
	r.pecas["rosto"] = rosto
	r.pecas["cabelo"] = id
	r.formas.assign(formas)
	var no := _montadores[sexo].montar(r)
	var pontos: PackedVector3Array = _cabelo_de(no).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	no.free()
	return pontos


## Quanto, no pior ponto dos lados da cabeça, o cabelo que estava por fora da pele passou para dentro dela quando o rosto alargou
## (metros). As duas peles podem ter os pontos em outra ordem.
static func _quanto_entrou(cabelo: PackedVector3Array, cabelo_largo: PackedVector3Array, pele: Array, pele_larga: Array) -> float:
	var topo := -INF
	for p: Vector3 in pele[0]:
		topo = maxf(topo, p.y)
	var pior := 0.0
	for i: int in cabelo.size():
		var p := cabelo[i]
		if absf(p.x) > 0.045 and p.y > topo - 0.19 and p.y < topo - 0.06 and _fora_da_pele(p, pele) >= 0.0:
			pior = maxf(pior, -_fora_da_pele(cabelo_largo[i], pele_larga))
	return pior


## Distância até o plano do ponto de pele mais perto: negativa por dentro, INF a mais de 1,2 cm.
static func _fora_da_pele(p: Vector3, pele: Array) -> float:
	var pontos: PackedVector3Array = pele[0]
	var perto := -1
	var menor := 0.012 * 0.012
	for j: int in pontos.size():
		var d := p.distance_squared_to(pontos[j])
		if d < menor:
			menor = d
			perto = j
	return (p - pontos[perto]).dot(pele[1][perto]) if perto >= 0 else INF


## [pontos, normais da superfície] da pele do rosto. As normais gravadas na malha são de luz, alisadas de propósito.
func _pele(sexo: String, rosto: String, formas: Dictionary) -> Array:
	var r := _receita(sexo)
	r.pecas["rosto"] = rosto
	r.formas.assign(formas)
	var no := _montadores[sexo].montar(r)
	var partes := _rosto_de(no).mesh.surface_get_arrays(0)
	no.free()
	var pontos: PackedVector3Array = partes[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = partes[Mesh.ARRAY_INDEX]
	var normais := PackedVector3Array()
	normais.resize(pontos.size())
	for i: int in range(0, indices.size(), 3):
		# No Godot a face da frente é a que gira no sentido do relógio.
		var n := (pontos[indices[i + 2]] - pontos[indices[i]]).cross(pontos[indices[i + 1]] - pontos[indices[i]])
		for k: int in 3:
			normais[indices[i + k]] += n
	for i: int in normais.size():
		normais[i] = normais[i].normalized()
	return [pontos, normais]


## Chapéu e capuz de prova, no tamanho da cabeça da base: o cabelo cabe dentro deles e o resto do penteado não se mexe.
func _testar_chapeu(id: String, sexo: String) -> void:
	var r := _receita(sexo)
	r.pecas["cabelo"] = id
	var no := _montadores[sexo].montar(r)
	var cabelo := _cabelo_de(no)
	var antes: PackedVector3Array = cabelo.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var faces := (cabelo.mesh as ArrayMesh).surface_get_array_index_len(0) / 3
	_ok(faces <= TRIANGULOS_DO_CABELO, "%s: %d triângulos" % [id, faces])
	for qual: String in ["chapeu", "capuz"]:
		var ajuste := chapeu_de_prova(qual, sexo)
		var malha := AjusteCabelo.new().aplicar(cabelo.mesh, ajuste, 0)
		_ok(malha != cabelo.mesh and malha.get_surface_count() == 1, "%s: aceita %s" % [id, qual])
		var depois: PackedVector3Array = malha.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var usados := {}
		for i: int in malha.surface_get_arrays(0)[Mesh.ARRAY_INDEX]:
			usados[i] = true
		var centro := Vector3(ajuste["centro"][0], ajuste["centro"][1], ajuste["centro"][2])
		var raios := Vector3(ajuste["raios"][0], ajuste["raios"][1], ajuste["raios"][2])
		var ponto := Vector3(ajuste["plano"][0][0], ajuste["plano"][0][1], ajuste["plano"][0][2])
		var normal := Vector3(ajuste["plano"][1][0], ajuste["plano"][1][1], ajuste["plano"][1][2]).normalized()
		var fora := 0
		var mexidos := 0
		for i: int in usados:
			var lado := (antes[i] - ponto).dot(normal)
			fora += int(lado > 0.0 and ((depois[i] - centro) / raios).length() > 1.0)
			mexidos += int(lado < -0.031 and depois[i] != antes[i])
		_ok(fora == 0 and mexidos == 0, "%s com %s: %d pontos para fora, %d mexidos à toa" % [id, qual, fora, mexidos])
		_ok(usados.size() > antes.size() / 12, "%s com %s: ainda se vê cabelo" % [id, qual])
	no.free()


## O espaço por dentro de um chapéu de copa redonda e de um capuz, em metros. Também usado nas fotos (testes/foto_base_propria.gd).
static func chapeu_de_prova(qual: String, sexo: String) -> Dictionary:
	var meio := 1.397 + 0.134 if sexo == "f" else 1.54 + 0.134
	if qual == "chapeu":
		return {"centro": [0.0, meio, -0.002], "raios": [0.094, 0.098, 0.112], "plano": [[0.0, meio + 0.012, 0.0], [0.0, 1.0, 0.0]]}
	return {"centro": [0.0, meio - 0.02, -0.012], "raios": [0.106, 0.125, 0.122], "plano": [[0.0, meio, 0.045], [0.0, 0.25, -1.0]],
		"some": [[0.0, meio - 0.13, 0.0], [0.0, -1.0, 0.0]]}


static func _cabelo_de(no: Node3D) -> MeshInstance3D:
	for m: MeshInstance3D in no.find_children("*", "MeshInstance3D", true, false):
		if m.get_meta(Camadas.META_ENCAIXE, "") == "cabelo":
			return m
	return null


static func _rosto_de(no: Node3D) -> MeshInstance3D:
	for m: MeshInstance3D in no.find_children("*", "MeshInstance3D", true, false):
		if m.find_blend_shape_by_name(&"boca_sorriso") >= 0:
			return m
	return null


static func _nomes_de_forma(malha: MeshInstance3D) -> Array:
	return range(malha.mesh.get_blend_shape_count()).map(func(i: int) -> StringName: return (malha.mesh as ArrayMesh).get_blend_shape_name(i))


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
