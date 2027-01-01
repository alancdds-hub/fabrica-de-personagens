extends SceneTree
## Folhas da base própria montada pelo plugin (BP1.3): tudo sai de receitas, sorteio, montador, poses e camadas de verdade.
## Precisa de tela.
##   godot --path . --script testes/foto_base_propria.gd -- <saida.png> pessoas|expressoes|poses|peles|camadas|marcas|mechas|comparacao|feicoes|olhos|pares|antes_depois|expressoes_dos_olhos|
##     cabelos|cabelos_antes|largura|chapeus|cabelos_corpo|costura|costura_perto|povo|povo_perto|trajes|encaixe|encaixe_perto|moradores|criancas|criancas_rosto|criancas_poses|criancas_cabelos|oficios|oficios_perto|
##     barbas|barbas_feicoes|rugas|maquiagem|sardas|cicatrizes|rosto_nas_expressoes|velhos [f|m] [semente]

const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const PerfilDeBase := preload("res://addons/fabrica_personagens/nucleo/perfil_de_base.gd")
const CatalogoPecas := preload("res://addons/fabrica_personagens/nucleo/catalogo_pecas.gd")
const ReceitaNpc := preload("res://addons/fabrica_personagens/nucleo/receita_npc.gd")
const Montador := preload("res://addons/fabrica_personagens/nucleo/montador.gd")
const Lote := preload("res://addons/fabrica_personagens/nucleo/lote.gd")
const Sorteador := preload("res://addons/fabrica_personagens/nucleo/sorteador.gd")
const Parecido := preload("res://addons/fabrica_personagens/nucleo/parecido.gd")
const Camadas := preload("res://addons/fabrica_personagens/nucleo/camadas.gd")
const Expressoes := preload("res://addons/fabrica_personagens/nucleo/expressoes.gd")
const ValoresModulos := preload("res://addons/fabrica_personagens/nucleo/valores_modulos.gd")
const Conferencia := preload("res://addons/fabrica_personagens/nucleo/conferencia_de_origem.gd")
const TestesPropria := preload("res://testes/testes_propria.gd")
const FotoCorpo := preload("res://testes/foto_corpo.gd")
const EstudioFotos := preload("res://addons/fabrica_personagens/painel/estudio_fotos.gd")

const TONS: Array[String] = ["f7dcc8", "ecc3a0", "b57d56", "6b4330"]
const EXPRESSOES: Array[String] = ["neutro", "feliz", "triste", "cansado", "assustado", "chorando", "rindo", "bravo"]
## Nome -> cor e força do sol, cor e força da luz ambiente, altura do sol em graus.
const LUZES := {
	"dia": ["fff8ee", 0.95, "dfe8f5", 0.35, 45.0],
	"tarde": ["ffb070", 0.9, "c89a90", 0.38, 14.0],
	"noite": ["8fa8e0", 0.5, "5a6a9a", 0.45, 50.0],
}
## [legenda, módulos, pose]
const POSES: Array = [
	["natural", {}, "natural"], ["firme, espada e escudo", {"mao_direita": "espada", "mao_esquerda": "escudo"}, "firme"],
	["altivo, cajado", {"mao_direita": "cajado"}, "altivo"], ["cansado, bengala", {"mao_direita": "bengala"}, "cansado"],
	["livro e vela", {"mao_direita": "vela", "mao_esquerda": "livro"}, "relaxado"], ["recatado, jarro", {"mao_esquerda": "jarro"}, "recatado"],
	["machado, mochila, bolsa", {"mao_direita": "machado", "capa": "mochila", "acessorio_1": "bolsa_de_moedas"}, "natural"],
	["tímido, caneca e coroa", {"mao_direita": "caneca", "cabeca_topo": "coroa"}, "timido"],
]
const CAMADAS: Array = [
	["lua no antebraço", [{"desenho": "tatuagem_lua", "lugar": "antebraco_e"}], "braco"],
	["ramo no pescoço", [{"desenho": "tatuagem_ramo", "lugar": "pescoco", "tamanho": 0.7}], "cima"],
	["flores na barra", [{"desenho": "bordado_flores"}], "corpo"],
	["grega: barra e punho", [{"desenho": "bordado_grega"}, {"desenho": "bordado_grega", "lugar": "punhos"}], "corpo"],
	["sol só na coxa esquerda", [{"desenho": "tatuagem_sol", "lugar": "coxa_e", "sobre": "roupa", "cor": "#f0d060"}], "pernas"],
	["lua só na canela direita", [{"desenho": "tatuagem_lua", "lugar": "canela_d", "sobre": "roupa", "cor": "#f0d060"}], "pernas"],
]
const MARCAS: Array = [["sem marca", {}, "corpo"], ["sujeira 0,5", {"sujeira": 0.5}, "corpo"], ["sujeira 1", {"sujeira": 1.0}, "corpo"],
	["sujeira 1, pernas", {"sujeira": 1.0}, "pernas"], ["ferido", {"ferido": 1.0}, "corpo"], ["cicatriz", {"cicatriz": 1.0, "cicatriz_costurada": 1.0}, "braco"],
	["desgaste", {"desgaste": 1.0}, "corpo"], ["luto", {"luto": 1.0}, "corpo"], ["festa", {"festa": 1.0}, "corpo"], ["caído", {"caido": 1.0}, "corpo"]]

## [legenda, peças]: como as roupas da BP2.4 se combinam. O que não está aqui é o da vila.
const TRAJES_DO_POVO := {
	"f": [
		["vila, faixa e sapato", ["faixa_f101", "calcado_f102"]],
		["saia longa e colete", ["baixo_f56", "cima_f52", "calcado_f102"]],
		["saia longa e avental", ["baixo_f56", "cima_f53", "calcado_f102"]],
		["vestido de vila", ["vestido_f56", "calcado_f102"]],
		["casaco", ["cima_f56", "calcado_f102"]],
		["casaco e saia longa", ["cima_f56", "baixo_f56", "calcado_f102"]],
	],
	"m": [
		["vila, faixa e sapato", ["faixa_m101", "calcado_m102"]],
		["casaco e sapato", ["cima_m56", "calcado_m102"]],
		["casaco e bota", ["cima_m56"]],
	],
}

## O mesmo para as peças da BP2.8, nos conjuntos em que os perfis as usam.
const TRAJES_DOS_OFICIOS := {
	"f": [
		["maga", ["vestido_f52", "cabeca_f52"]], ["necromante", ["vestido_f53", "cabeca_f51"]], ["Chama", ["vestido_f54", "ombros_f51"]],
		["Maré", ["vestido_f55"]], ["nobre", ["vestido_f57", "calcado_f105"]], ["agiota", ["cima_f55", "baixo_f56", "calcado_f105"]],
		["guarda", ["cima_f57", "cabeca_f53"]], ["monja", ["cima_f58"]], ["alquimista", ["cima_f59", "baixo_f56", "maos_f101"]],
		["ladra", ["cima_f52", "cabeca_f56", "calcado_f103"]], ["assassina", ["cima_f54", "cabeca_f57", "calcado_f103", "maos_f101"]],
		["druida", ["cima_f52", "baixo_f56", "ombros_f52"]], ["druida de hábito", ["vestido_f51", "ombros_f52"]],
		["guerreira", ["cima_f51", "baixo_f51", "calcado_f104", "maos_f102"]],
	],
	"m": [
		["necromante", ["vestido_m53", "cabeca_m51"]], ["Chama", ["vestido_m54", "ombros_m51"]], ["Maré", ["vestido_m55"]],
		["nobre", ["cima_m56", "calcado_m105"]], ["agiota", ["cima_m55", "calcado_m105"]], ["guarda", ["cima_m57", "cabeca_m53"]], ["monge", ["cima_m58"]],
		["alquimista", ["cima_m59", "maos_m101"]], ["ladrão", ["cima_m52", "cabeca_m56", "calcado_m103"]],
		["assassino", ["cima_m54", "cabeca_m57", "calcado_m103", "maos_m101"]], ["druida", ["cima_m52", "ombros_m52"]],
		["druida de hábito", ["vestido_m51", "ombros_m52"]], ["guerreiro", ["cima_m51", "baixo_m51", "calcado_m104", "maos_m102"]],
	],
}

var _estudio: EstudioFotos
var _bases: Dictionary[String, PerfilDeBase] = {}
var _montadores: Dictionary[String, Montador] = {}
var _semente := 3
## Recebe o personagem montado, antes da foto.
var _mudar_pronto := Callable()
## Nome de uma pose de personagens/propria/poses.json, no lugar da pose da receita: "passo", "sentado"...
var _corpo_em := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	await process_frame
	_estudio = EstudioFotos.new()
	root.add_child(_estudio)
	for base: PerfilDeBase in Configuracao.carregar_bases():
		if base.fonte == "propria":
			_bases[base.sexo] = base
			_montadores[base.sexo] = Montador.new(CatalogoPecas.new(base, Configuracao.pasta_personagens()))
	var sexos: Array = [args[2]] if args.size() > 2 and args[2] in ["f", "m"] else ["f", "m"]
	if args.size() > 3:
		_semente = int(args[3])
	var folha: Image = await call(&"_" + args[1], sexos)
	folha.save_png(args[0])
	print("FOTO ", args[0])
	quit()


## Os NPCs que o lote sorteia, como na aba.
func _sorteados(sexo: String, quantos: int, perfil := "") -> Array[ReceitaNpc]:
	var lote := Lote.new()
	var lista := lote.gerar({"quantidade": quantos, "sexo": sexo, "semente": _semente + (0 if sexo == "f" else 40), "perfil": perfil})
	print(sexo, ": ", lista.map(func(r: ReceitaNpc) -> String: return "%s %s %.2f %s" % [r.base, r.pecas.get("cabelo", ""), r.altura, r.idade]))
	return lista


## `jeito`: corpo, cima, rosto, braco, pernas, costas. `luz`: um dos nomes de LUZES, ou "" (a do estúdio).
func _foto(r: ReceitaNpc, jeito := "corpo", legenda := "", celula := Vector2i(360, 640), marcas: Dictionary = {}, giro := 0.3) -> Image:
	var montador := _montadores[r.sexo]
	var personagem := montador.montar(r)
	for aviso: String in montador.avisos:
		print("  ", legenda, ": ", aviso)
	if not marcas.is_empty():
		for aviso: String in Camadas.marcar(personagem, marcas, _bases[r.sexo]):
			print("  ", legenda, ": ", aviso)
	if _mudar_pronto.is_valid():
		_mudar_pronto.call(personagem)
	_estudio._preparar(personagem, _bases[r.sexo], celula * 2, 25.0, "", r, montador.itens)
	if not _corpo_em.is_empty():
		var poses: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Configuracao.pasta_personagens().path_join("propria/poses.json")))
		FotoCorpo.por_angulos(personagem, poses[_corpo_em])
	_estudio._legenda.text = legenda
	_estudio._legenda.add_theme_font_size_override(&"font_size", 32)
	_estudio._legenda.position = Vector2(0.0, celula.y * 2 - 56.0)
	_estudio._legenda.size = Vector2(celula.x * 2, 50.0)
	var esqueleto := personagem.find_child("GeneralSkeleton", true, false) as Skeleton3D
	var cabeca := _estudio._ponto_posado(personagem, esqueleto, "Head")
	var meia := 1.02
	_estudio._alvo = Vector3(0.0, 0.92, 0.0)
	_estudio._inclinacao = -0.04
	_estudio._giro = giro
	match jeito:
		"rosto":
			_estudio._alvo = cabeca + Vector3(0.0, 0.07, 0.0)
			meia = 0.19
		"cima":
			_estudio._alvo = cabeca - Vector3(0.0, 0.08, 0.0)
			meia = 0.32
		"braco":
			_estudio._alvo = Vector3(0.0, cabeca.y - 0.38, 0.0)
			meia = 0.42
			_estudio._giro = 1.1
		"pernas":
			_estudio._alvo = Vector3(0.0, 0.42, 0.0)
			meia = 0.5
		"costas":
			_estudio._giro = PI - 0.3
		"quadril":
			_estudio._alvo = _estudio._ponto_posado(personagem, esqueleto, "Hips") + Vector3(0.0, -0.06, 0.0)
			_estudio._inclinacao = -0.35
			meia = 0.36
		"corpo_de_crianca", "costas_de_crianca":
			_estudio._alvo = Vector3(0.0, 0.62, 0.0)
			meia = 0.72
			if jeito.begins_with("costas"):
				_estudio._giro = PI - 0.3
	if marcas.has("caido"):
		_estudio._alvo = Vector3(0.0, 0.1, 0.0)
		_estudio._inclinacao = -0.9
	_estudio._distancia = meia / tan(deg_to_rad(12.5))
	_estudio._mover_camera()
	var foto: Image = await _estudio._foto_rgb()
	foto.resize(celula.x, celula.y, Image.INTERPOLATE_LANCZOS)
	return foto


func _juntar(fotos: Array[Image], colunas: int) -> Image:
	var t := fotos[0].get_size()
	var folha := Image.create_empty(t.x * colunas, t.y * ceili(float(fotos.size()) / colunas), false, Image.FORMAT_RGB8)
	for i: int in fotos.size():
		folha.blit_rect(fotos[i], Rect2i(Vector2i.ZERO, t), Vector2i(i % colunas * t.x, i / colunas * t.y))
	return folha


func _luz(nome: String) -> void:
	var l: Array = LUZES[nome]
	var sol: DirectionalLight3D = _estudio.find_children("*", "DirectionalLight3D", true, false)[0]
	sol.light_color = Color(l[0])
	sol.light_energy = l[1]
	sol.rotation_degrees = Vector3(-l[4], 40.0, 0.0)
	sol.shadow_enabled = true
	var ambiente: Environment = _estudio.find_children("*", "WorldEnvironment", true, false)[0].environment
	ambiente.ambient_light_color = Color(l[2])
	ambiente.ambient_light_energy = l[3]


func _pessoas(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	for sexo: String in sexos:
		for r: ReceitaNpc in _sorteados(sexo, 8):
			fotos.append(await _foto(r, "corpo", r.ficha.get("nome", "")))
	return _juntar(fotos, 8)


func _rostos(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	for sexo: String in sexos:
		for r: ReceitaNpc in _sorteados(sexo, 8):
			r.expressao = ""
			fotos.append(await _foto(r, "rosto", r.ficha.get("nome", ""), Vector2i(360, 400)))
	return _juntar(fotos, 8)


func _expressoes(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	for sexo: String in sexos:
		var r := _sorteados(sexo, 2)[1]
		for id: String in EXPRESSOES:
			r.expressao = id
			fotos.append(await _foto(r, "rosto", id, Vector2i(360, 400), {}, 0.2))
	return _juntar(fotos, 8)


func _poses(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	for sexo: String in sexos:
		var pessoas := _sorteados(sexo, POSES.size())
		for i: int in POSES.size():
			var r := pessoas[i]
			for campo: String in POSES[i][1]:
				ValoresModulos.escrever(r.modulos, "equipamento", campo, POSES[i][1][campo])
			r.pose = POSES[i][2]
			fotos.append(await _foto(r, "corpo", POSES[i][0]))
	return _juntar(fotos, 8)


func _peles(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	for luz: String in LUZES:
		_luz(luz)
		for sexo: String in sexos:
			var r := _sorteados(sexo, 1)[0]
			r.expressao = ""
			for tom: String in TONS:
				r.cores["pele"] = Color(tom)
				fotos.append(await _foto(r, "cima", "%s, %s" % [luz, tom], Vector2i(360, 440), {}, 0.45))
	return _juntar(fotos, 4 * sexos.size())


func _camadas(sexos: Array) -> Image:
	return await _fotos_de(CAMADAS, sexos, func(r: ReceitaNpc, coluna: Array) -> void: r.decalques = coluna[1])


func _marcas(sexos: Array) -> Image:
	return await _fotos_de(MARCAS, sexos, func(_r: ReceitaNpc, _coluna: Array) -> void: pass)


func _fotos_de(colunas: Array, sexos: Array, mudar: Callable) -> Image:
	var fotos: Array[Image] = []
	for sexo: String in sexos:
		var r := _sorteados(sexo, 2)[1]
		r.pose = "natural"
		for coluna: Array in colunas:
			r.decalques = []
			mudar.call(r, coluna)
			fotos.append(await _foto(r, coluna[2], coluna[0], Vector2i(360, 640), coluna[1] if coluna[1] is Dictionary else {}))
	return _juntar(fotos, colunas.size())


## Receita sempre igual, com a roupa da vila: só o rosto e os olhos mudam. `olhos` vazio = o olho que veio no rosto (NPC antigo).
func _modelo(sexo: String, rosto: String, olhos: String, pele := "ecc3a0") -> ReceitaNpc:
	var r := ReceitaNpc.new()
	r.usar_base(_bases[sexo])
	r.pecas.merge(_bases[sexo].pecas_fixas, true)
	r.pecas["cabelo"] = "cabelo_%s101" % sexo
	r.pecas["rosto"] = rosto
	if not olhos.is_empty():
		r.pecas["olhos"] = olhos
	r.cores["pele"] = Color(pele)
	r.cores["cabelo"] = Color("5a3a28")
	r.cores["olhos"] = Color("4a7a9a")
	return r


func _ids(sexo: String, encaixe: String) -> PackedStringArray:
	return Sorteador.ids_do_sorteio(_montadores[sexo].catalogo, encaixe, 0)


func _rotulo(sexo: String, id: String) -> String:
	return _montadores[sexo].catalogo.peca(id).rotulo


## Uma linha por feição: de frente, 3/4 dos dois lados, perfil e a pele mais escura.
func _feicoes(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	for sexo: String in sexos:
		for id: String in _ids(sexo, "rosto"):
			for giro: float in [0.0, 0.42, 0.75, -0.75, PI / 2.0]:
				fotos.append(await _foto(_modelo(sexo, id, "olhos_%s101" % sexo), "rosto", _rotulo(sexo, id) if giro == 0.0 else "%d°" % roundi(rad_to_deg(giro)), Vector2i(360, 400), {}, giro))
			fotos.append(await _foto(_modelo(sexo, id, "olhos_%s101" % sexo, TONS[3]), "rosto", "pele escura", Vector2i(360, 400), {}, 0.42))
	return _juntar(fotos, 6)


## Uma linha por tipo de olho, no rosto da primeira feição; a primeira linha é o olho de antes.
func _olhos(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	for sexo: String in sexos:
		for id: String in PackedStringArray([""]) + _ids(sexo, "olhos"):
			for giro: float in [0.0, 0.42, 0.75, -0.75, PI / 2.0]:
				fotos.append(await _foto(_modelo(sexo, _ids(sexo, "rosto")[0], id), "rosto", ("o de antes" if id.is_empty() else _rotulo(sexo, id)) if giro == 0.0 else "%d°" % roundi(rad_to_deg(giro)), Vector2i(360, 400), {}, giro))
	return _juntar(fotos, 5)


## Todas as feições com todos os olhos.
func _pares(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	for sexo: String in sexos:
		for olho: String in _ids(sexo, "olhos"):
			for id: String in _ids(sexo, "rosto"):
				fotos.append(await _foto(_modelo(sexo, id, olho), "rosto", "%s, %s" % [_rotulo(sexo, id), _rotulo(sexo, olho).to_lower()], Vector2i(360, 400), {}, 0.3))
	return _juntar(fotos, 5)


## Em cima, o rosto e o olho de antes; embaixo, os de agora.
func _antes_depois(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	for sexo: String in sexos:
		for agora: bool in [false, true]:
			for giro: float in [0.0, 0.42, 0.66, 0.85, -0.66]:
				fotos.append(await _foto(_modelo(sexo, _ids(sexo, "rosto")[0] if agora else "rosto_%s101" % sexo, "olhos_%s101" % sexo if agora else ""), "rosto", "%s, %d°" % ["agora" if agora else "antes", roundi(rad_to_deg(giro))], Vector2i(360, 400), {}, giro))
	return _juntar(fotos, 5)


## Cada tipo de olho numa feição diferente, com as expressões que mais mexem nele.
func _expressoes_dos_olhos(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	for sexo: String in sexos:
		var olhos := _ids(sexo, "olhos")
		for i: int in olhos.size():
			for id: String in EXPRESSOES:
				var r := _modelo(sexo, _ids(sexo, "rosto")[i + 1], olhos[i])
				r.expressao = id
				fotos.append(await _foto(r, "rosto", "%s, %s" % [_rotulo(sexo, olhos[i]).to_lower(), id], Vector2i(360, 400), {}, 0.3))
	return _juntar(fotos, 8)


func _com_cabelo(sexo: String, id: String, rosto := "") -> ReceitaNpc:
	var r := _modelo(sexo, rosto if not rosto.is_empty() else _ids(sexo, "rosto")[0], "olhos_%s101" % sexo)
	r.pecas["cabelo"] = id
	return r


## Uma linha por cabelo do sorteio: frente, 3/4, perfil, costas e o alto da cabeça.
func _cabelos(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	for sexo: String in sexos:
		for id: String in _ids(sexo, "cabelo"):
			fotos.append_array(await _voltas(sexo, id))
	return _juntar(fotos, 5)


## Os cabelos que saíram do sorteio, para comparar.
func _cabelos_antes(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	for sexo: String in sexos:
		for id: String in ["cabelo_f101", "cabelo_f102"] if sexo == "f" else ["cabelo_m101"]:
			fotos.append_array(await _voltas(sexo, id))
	return _juntar(fotos, 5)


func _voltas(sexo: String, id: String) -> Array[Image]:
	var fotos: Array[Image] = []
	for giro: float in [0.0, 0.6, PI / 2.0, PI - 0.35, PI]:
		fotos.append(await _foto(_com_cabelo(sexo, id), "cima", _rotulo(sexo, id) if giro == 0.0 else "%d°" % roundi(rad_to_deg(giro)), Vector2i(360, 420), {}, giro))
	return fotos


## O rosto mais largo que se consegue. Em cima o cabelo de antes, que não acompanha; embaixo os de agora.
func _largura(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	for sexo: String in sexos:
		for id: String in PackedStringArray(["cabelo_%s101" % sexo]) + _ids(sexo, "cabelo"):
			for giro: float in [0.0, 0.7]:
				var r := _com_cabelo(sexo, id, "rosto_%s103" % sexo)
				r.formas["rosto_macas"] = 1.0
				fotos.append(await _foto(r, "rosto", _rotulo(sexo, id), Vector2i(300, 340), {}, giro))
	return _juntar(fotos, 7 if sexos.size() == 1 else 14)


## Cada cabelo com um chapéu e um capuz de prova, só para ver o cabelo por baixo (as peças de cabeça da base ainda vão ser feitas).
func _chapeus(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	for sexo: String in sexos:
		for qual: String in ["chapeu", "capuz"]:
			var ajuste := TestesPropria.chapeu_de_prova(qual, sexo)
			_mudar_pronto = func(no: Node3D) -> void: _por_chapeu(no, qual, ajuste)
			for id: String in _ids(sexo, "cabelo"):
				for giro: float in [0.5, PI - 0.6]:
					fotos.append(await _foto(_com_cabelo(sexo, id), "cima", _rotulo(sexo, id), Vector2i(260, 320), {}, giro))
	_mudar_pronto = Callable()
	return _juntar(fotos, 12)


func _por_chapeu(no: Node3D, qual: String, ajuste: Dictionary) -> void:
	var esqueleto := no.find_child("GeneralSkeleton", true, false) as Skeleton3D
	var cabelo := TestesPropria._cabelo_de(no)
	cabelo.mesh = Montador.AjusteCabelo.new().aplicar(cabelo.mesh, ajuste, Montador._na_pele(cabelo.skin, "Head"))
	var centro := Montador.AjusteCabelo._vetor(ajuste["centro"])
	var raios := Montador.AjusteCabelo._vetor(ajuste["raios"]) * 1.03
	var ponto := Montador.AjusteCabelo._vetor(ajuste["plano"][0])
	var normal := Montador.AjusteCabelo._vetor(ajuste["plano"][1]).normalized()
	var bola := SphereMesh.new()
	bola.radius = 1.0
	bola.height = 2.0
	var de := bola.get_mesh_arrays()
	var ferramenta := SurfaceTool.new()
	ferramenta.begin(Mesh.PRIMITIVE_TRIANGLES)
	var indices: PackedInt32Array = de[Mesh.ARRAY_INDEX]
	for i: int in range(0, indices.size(), 3):
		var tres: Array[Vector3] = []
		for k: int in 3:
			tres.append(centro + (de[Mesh.ARRAY_VERTEX] as PackedVector3Array)[indices[i + k]] * raios)
		if tres.all(func(p: Vector3) -> bool: return (p - ponto).dot(normal) > 0.0 and p.y > centro.y - 0.115):
			for p: Vector3 in tres:
				ferramenta.set_normal(((p - centro) / raios).normalized())
				ferramenta.add_vertex(p)
	var pecas: Array[Mesh] = [ferramenta.commit()]
	if qual == "chapeu":
		var aba := CylinderMesh.new()
		aba.top_radius = 0.17
		aba.bottom_radius = 0.17
		aba.height = 0.004
		pecas.append(aba)
	var pano := StandardMaterial3D.new()
	pano.albedo_color = Color("6b5a3f")
	pano.cull_mode = BaseMaterial3D.CULL_DISABLED
	var preso := BoneAttachment3D.new()
	esqueleto.add_child(preso)
	preso.bone_name = "Head"
	for i: int in pecas.size():
		var malha := MeshInstance3D.new()
		malha.mesh = pecas[i]
		malha.material_override = pano
		preso.add_child(malha)
		malha.transform = esqueleto.get_bone_global_rest(esqueleto.find_bone("Head")).affine_inverse() * Transform3D(Basis.IDENTITY, ponto if i == 1 else Vector3.ZERO)


## A roupa costurada (51 a 55), quatro fotos por peça (frente, 3/4, costas e o corpo largo), e no fim o conjunto de armadura de cada sexo.
func _costura(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	for sexo: String in sexos:
		for id: String in _costuradas(sexo):
			var alto := id.begins_with("cabeca") or id.begins_with("ombros")
			var r := _com_peca(sexo, PackedStringArray([id]))
			for giro: float in [0.0, 0.75, PI - 0.35]:
				fotos.append(await _foto(r, "cima" if alto else "corpo", _rotulo(sexo, id) if giro == 0.0 else "%d°" % roundi(rad_to_deg(giro)), Vector2i(300, 500), {}, giro))
			r.formas.merge(_largo(sexo), true)
			fotos.append(await _foto(r, "cima" if alto else "corpo", "corpo largo", Vector2i(300, 500), {}, 0.55))
	for sexo: String in sexos:
		var armadura := PackedStringArray(["cima_%s51" % sexo, "baixo_%s51" % sexo, "ombros_%s51" % sexo, "cabeca_%s53" % sexo])
		for largo: bool in [false, true]:
			var r := _com_peca(sexo, armadura)
			if largo:
				r.formas.merge(_largo(sexo), true)
			for giro: float in [0.0, 0.75, PI / 2.0, PI - 0.35]:
				fotos.append(await _foto(r, "corpo", "armadura" + (", corpo largo" if largo else ""), Vector2i(300, 500), {}, giro))
	return _juntar(fotos, 8)


func _largo(sexo: String) -> Dictionary:
	return {"corpo_busto" if sexo == "f" else "corpo_peito": 1.0, "corpo_quadril": 1.0, "corpo_coxas": 1.0, "corpo_peso": 0.8, "corpo_ombros": 0.8}


## De perto, do busto para cima e do quadril para baixo: onde as camadas costumam se atravessar.
func _costura_perto(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	for sexo: String in sexos:
		for id: String in _costuradas(sexo):
			if id.begins_with("cabeca"):
				continue
			var r := _com_peca(sexo, PackedStringArray([id]))
			var baixo := id.begins_with("baixo")
			for giro: float in [0.45, PI - 0.6]:
				fotos.append(await _foto(r, "pernas" if baixo else "cima", _rotulo(sexo, id), Vector2i(400, 460), {}, giro))
	return _juntar(fotos, 6)


## Os trajes do povo (BP2.4): frente, 3/4, costas, corpo largo, andando e sentado.
func _povo(sexos: Array) -> Image:
	return await _de_corpo_inteiro(sexos, TRAJES_DO_POVO)


func _povo_perto(sexos: Array) -> Image:
	return await _de_perto(sexos, TRAJES_DO_POVO)


## Os dos ofícios (BP2.8), do mesmo jeito.
func _oficios(sexos: Array) -> Image:
	return await _de_corpo_inteiro(sexos, TRAJES_DOS_OFICIOS)


func _oficios_perto(sexos: Array) -> Image:
	return await _de_perto(sexos, TRAJES_DOS_OFICIOS)


func _de_corpo_inteiro(sexos: Array, trajes: Dictionary) -> Image:
	var fotos: Array[Image] = []
	for sexo: String in sexos:
		for traje: Array in trajes[sexo]:
			var r := _com_peca(sexo, PackedStringArray(traje[1]))
			for giro: float in [0.0, 0.75, PI - 0.35]:
				fotos.append(await _foto(r, "corpo", traje[0], Vector2i(300, 500), {}, giro))
			for pose: String in ["passo", "sentado"]:
				_corpo_em = pose
				fotos.append(await _foto(r, "corpo", pose, Vector2i(300, 500), {}, 0.9))
			_corpo_em = ""
			r.formas.merge(_largo(sexo), true)
			fotos.append(await _foto(r, "corpo", "corpo largo", Vector2i(300, 500), {}, 0.55))
	return _juntar(fotos, 6)


func _de_perto(sexos: Array, trajes: Dictionary) -> Image:
	var fotos: Array[Image] = []
	for sexo: String in sexos:
		for traje: Array in trajes[sexo]:
			var r := _com_peca(sexo, PackedStringArray(traje[1]))
			for vista: Array in [["cima", 0.35], ["cima", PI - 0.5], ["pernas", 0.35], ["pernas", PI - 0.5]]:
				fotos.append(await _foto(r, vista[0], traje[0], Vector2i(400, 460), {}, vista[1]))
	return _juntar(fotos, 4)


## Cada roupa que o sorteio pode dar (quem não tem ofício e cada perfil), uma vez: frente, 3/4 e perfil, com o nome de um
## perfil que a usa.
func _trajes(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	for sexo: String in sexos:
		for traje: Array in _trajes_do_sorteio(sexo):
			for giro: float in [0.0, 0.75, PI / 2.0]:
				fotos.append(await _foto(traje[1], "corpo", traje[0] if giro == 0.0 else "%d°" % roundi(rad_to_deg(giro)), Vector2i(300, 500), {}, giro))
	return _juntar(fotos, 9)


## [nome de um perfil que a usa, receita com o corpo padrão] de cada roupa diferente que o sorteio pode dar.
func _trajes_do_sorteio(sexo: String) -> Array:
	var trajes := []
	var vistas := {}
	var perfis: Array = [null]
	perfis.append_array(Configuracao.carregar_perfis_de_sorteio())
	for perfil_npc: Variant in perfis:
		for semente: int in 120:
			var r := ReceitaNpc.new()
			r.usar_base(_bases[sexo])
			r.catalogo = _montadores[sexo].catalogo.versoes.atual()
			var s := Sorteador.sortear(r, semente * 131 + 7, _montadores[sexo].catalogo, perfil_npc)
			var chave := str(TestesPropria._roupa_de(s))
			if vistas.has(chave):
				continue
			vistas[chave] = true
			s.formas.clear()
			s.altura = 1.0
			s.idade = ""
			s.expressao = ""
			s.pose = "natural"
			s.decalques = []
			var nome: String = "morador" if perfil_npc == null else perfil_npc.nome
			print(sexo, " ", trajes.size(), " ", nome, ": ", chave)
			trajes.append([nome, s])
	return trajes


## [legenda, formas (vazio = corpo padrão), pose de poses.json ("" = natural), enquadramento, giro]: onde uma roupa costuma furar a outra.
const APERTOS: Array = [
	["largo", "largo", "", "corpo", 0.45], ["largo, costas", "largo", "", "corpo", PI - 0.45],
	["gordo, passo", {"peso_geral": 1.0}, "passo", "corpo", 0.7], ["gordo, passo, costas", {"peso_geral": 1.0}, "passo", "corpo", PI + 0.7],
	["sentado", {}, "sentado", "corpo", 0.8], ["forte, braços para cima", {"corpo_musculo": 1.0, "corpo_ombros": 1.0}, "bracos_cima", "corpo", 0.4],
]


const APERTOS_PERTO: Array = [
	["sentado", {}, "sentado", "quadril", 0.5], ["sentado, costas", {}, "sentado", "quadril", PI - 0.6],
	["gordo, sentado", {"peso_geral": 1.0}, "sentado", "quadril", 0.5], ["passo", {}, "passo", "quadril", 0.6],
	["gordo, passo, costas", {"peso_geral": 1.0}, "passo", "quadril", PI + 0.6], ["largo", "largo", "", "cima", 0.4],
	["forte, costas", {"corpo_musculo": 1.0, "corpo_ombros": 1.0}, "passo", "cima", PI - 0.5],
]


## Encaixe de roupa (A21): uma linha por roupa do sorteio, com os corpos do extremo e as poses que mais dobram o pano.
## `semente` escolhe a página: 1 = as dez primeiras roupas, 2 = as dez seguintes...; sem ela, todas.
func _encaixe(sexos: Array) -> Image:
	return await _apertos(sexos, APERTOS, Vector2i(330, 560))


## O mesmo, de perto: colo, quadril e ombros.
func _encaixe_perto(sexos: Array) -> Image:
	return await _apertos(sexos, APERTOS_PERTO, Vector2i(400, 400))


func _apertos(sexos: Array, apertos: Array, celula: Vector2i) -> Image:
	var fotos: Array[Image] = []
	var pagina := _semente if OS.get_cmdline_user_args().size() > 3 else 0
	for sexo: String in sexos:
		var trajes := _trajes_do_sorteio(sexo)
		for traje: Array in trajes if pagina == 0 else trajes.slice(pagina * 10 - 10, pagina * 10):
			for aperto: Array in apertos:
				var r: ReceitaNpc = traje[1]
				r.formas.clear()
				r.formas.merge(_largo(sexo) if aperto[1] is String else aperto[1])
				_corpo_em = aperto[2]
				fotos.append(await _foto(r, aperto[3], traje[0] + ", " + aperto[0], celula, {}, aperto[4]))
	_corpo_em = ""
	return _juntar(fotos, apertos.size())


## Os 60 moradores de testes_propria.gd (MORADORES), com o ofício na legenda.
func _moradores(_sexos: Array) -> Image:
	var fotos: Array[Image] = []
	var lote := Lote.new()
	var gente := TestesPropria.moradores(lote, _semente)
	for r: ReceitaNpc in gente:
		var oficio := " ".join([r.perfil, r.classe]).strip_edges()
		fotos.append(await _foto(r, "corpo", "%s%s" % [r.ficha.get("nome", "").get_slice(" ", 0), "" if oficio.is_empty() else ", " + oficio], Vector2i(300, 500)))
	var tracos := gente.map(func(r: ReceitaNpc) -> Dictionary: return Parecido.tracos(r))
	print("MORADORES ", gente.size(), ", pares parecidos: ", Parecido.pares_parecidos(tracos), ", sem jeito: ", lote.sem_jeito)
	return _juntar(fotos, 10)


func _costuradas(sexo: String) -> Array:
	return _bases[sexo].desde_catalogo.keys().filter(func(id: String) -> bool:
		var peca := _montadores[sexo].catalogo.peca(id)
		return peca != null and peca.procedencia == "propria_costura")


func _com_peca(sexo: String, ids: PackedStringArray) -> ReceitaNpc:
	var r := _com_cabelo(sexo, "cabelo_%s103" % sexo)
	r.pose = "natural"
	for id: String in ids:
		var encaixe := id.get_slice("_", 0)
		r.pecas[encaixe] = id
		if encaixe == "vestido":
			r.pecas.erase("cima")
			r.pecas.erase("baixo")
	return r


## De corpo inteiro, de frente e de costas, os cabelos que balançam, depois de as molas andarem um segundo; busto e ombros no máximo.
func _cabelos_corpo(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	for sexo: String in sexos:
		for id: String in ["cabelo_f104", "cabelo_f106", "cabelo_f108"] if sexo == "f" else ["cabelo_m106", "cabelo_m107"]:
			for formas: Dictionary in [{}, {"corpo_busto": 1.0, "corpo_ombros": 1.0}]:
				for giro: float in [0.35, 1.2, PI - 0.4]:
					var r := _com_cabelo(sexo, id)
					r.formas.merge(formas, true)
					await _foto(r, "cima", _rotulo(sexo, id) + (", corpo largo" if not formas.is_empty() else ""), Vector2i(360, 480), {}, giro)
					_estudio._alvo.y -= 0.12
					_estudio._distancia *= 1.35
					_estudio._mover_camera()
					for q: int in 70:
						await process_frame
					var foto: Image = await _estudio._foto_rgb()
					foto.resize(360, 480, Image.INTERPOLATE_LANCZOS)
					fotos.append(foto)
	return _juntar(fotos, 6)


## O cabelo comprido com a pessoa baixa, média e alta, depois de as molas andarem um segundo.
## Folha de entrega: o boneco do VRoid e o nosso, lado a lado, com o que a conferência de origem mediu em cada um.
func _comparacao(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	var conferencia := Conferencia.new()
	for jeito: String in ["corpo", "rosto"]:
		for sexo: String in sexos:
			for fonte: String in ["vroid", "propria"]:
				var r: ReceitaNpc = Lote.new().gerar({"quantidade": 1, "sexo": sexo, "semente": _semente, "catalogo": 9 if fonte == "vroid" else 0})[0]
				var guardados := [_bases[sexo], _montadores[sexo]]
				for base: PerfilDeBase in Configuracao.carregar_bases():
					if base.id == r.base:
						_bases[sexo] = base
						_montadores[sexo] = Montador.new(CatalogoPecas.new(base, Configuracao.pasta_personagens()))
				if jeito == "corpo":
					var no := _montadores[sexo].montar(r)
					var veredito := conferencia.conferir(no, r)
					var maior := {}
					for m: Dictionary in veredito.medidas:
						maior[m["conta"]] = minf(maior.get(m["conta"], 1.0), m["valor"]) if m["conta"] == "imagem" else maxf(maior.get(m["conta"], 0.0), m["valor"])
					print("ORIGEM ", r.base, ": passa=", veredito.passa, " o mais parecido em cada conta (imagem é distância: menor é mais parecida): ", maior)
					no.free()
				fotos.append(await _foto(r, jeito, ("boneco do VRoid" if fonte == "vroid" else "base própria"), Vector2i(360, 640) if jeito == "corpo" else Vector2i(360, 400), {}, 0.0))
				_bases[sexo] = guardados[0]
				_montadores[sexo] = guardados[1]
	var folha := Image.create_empty(360 * sexos.size() * 2, 1040, false, Image.FORMAT_RGB8)
	for i: int in fotos.size():
		var n := sexos.size() * 2
		folha.blit_rect(fotos[i], Rect2i(Vector2i.ZERO, fotos[i].get_size()), Vector2i(i % n * 360, i / n * 640))
	return folha


func _mechas(_sexos: Array) -> Image:
	var fotos: Array[Image] = []
	var r := _sorteados("f", 1)[0]
	r.pecas["cabelo"] = "cabelo_f102"
	for altura: float in [0.88, 1.0, 1.12]:
		r.altura = altura
		for lado: float in [0.3, PI - 0.4]:
			await _foto(r, "corpo", "altura %.2f" % altura, Vector2i(360, 640), {}, lado)
			for q: int in 70:
				await process_frame
			var foto: Image = await _estudio._foto_rgb()
			foto.resize(360, 640, Image.INTERPOLATE_LANCZOS)
			fotos.append(foto)
	return _juntar(fotos, 6)


## As roupas infantis, cada peça pelo menos uma vez: [legenda, números de cima, baixo e calçado] ou, com vestido, [legenda, vestido, calçado].
const ROUPAS_DE_CRIANCA: Array = [
	["camiseta e bermuda", {"cima": 71, "baixo": 71, "calcado": 71}], ["listrada e bermuda", {"cima": 72, "baixo": 72, "calcado": 72}],
	["camisa e calça", {"cima": 73, "baixo": 73, "calcado": 71}], ["casaco e remendo", {"cima": 74, "baixo": 74, "calcado": 72}],
	["vestido com faixa", {"vestido": 71, "calcado": 71}], ["vestido florido", {"vestido": 72, "calcado": 72}],
	["vestido comprido", {"vestido": 73, "calcado": 71}],
]


## Criança sempre pela receita, com a roupa inteira: sem ela o montador não monta.
func _crianca(sexo: String, roupa: Dictionary, qual := 0) -> ReceitaNpc:
	var base := _bases[sexo]
	var r := ReceitaNpc.new()
	r.usar_base(base)
	r.idade = "crianca"
	r.pecas.clear()
	for encaixe: String in roupa:
		r.pecas[encaixe] = "%s_%s%d" % [encaixe, sexo, roupa[encaixe]]
	r.pecas["cabelo"] = base.cabelos_infantis[qual % base.cabelos_infantis.size()]
	r.cores["pele"] = Color(TONS[qual % TONS.size()])
	r.cores["cabelo"] = base.paletas_infantis["cabelo"][(qual * 3 + 1) % base.paletas_infantis["cabelo"].size()]
	r.cores["sobrancelha"] = r.cores["cabelo"].darkened(0.2)
	r.cores["roupa"] = base.paletas_infantis["roupa"][(qual * 3 + 4) % base.paletas_infantis["roupa"].size()]
	r.cores["olhos"] = base.paletas["olhos"][qual % base.paletas["olhos"].size()]
	return r


func _roupas_de(sexo: String) -> Array:
	return ROUPAS_DE_CRIANCA.filter(func(x: Array) -> bool: return sexo == "f" or not x[1].has("vestido"))


## Frente e costas de cada roupa.
func _criancas(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	for sexo: String in sexos:
		var roupas := _roupas_de(sexo)
		for jeito: String in ["corpo_de_crianca", "costas_de_crianca"]:
			for i: int in roupas.size():
				fotos.append(await _foto(_crianca(sexo, roupas[i][1], i), jeito, roupas[i][0], Vector2i(300, 480)))
	return _juntar(fotos, _roupas_de(sexos[0]).size())


func _criancas_rosto(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	for sexo: String in sexos:
		var r := _crianca(sexo, _roupas_de(sexo)[0][1])
		for giro: float in [0.0, 0.7, 1.57]:
			fotos.append(await _foto(r, "rosto", "", Vector2i(360, 400), {}, giro))
		for id: String in ["feliz", "triste", "assustado", "chorando", "rindo"]:
			r.expressao = id
			fotos.append(await _foto(r, "rosto", id, Vector2i(360, 400), {}, 0.2))
	return _juntar(fotos, 8)


## As poses de conferência, onde o pano costuma furar.
func _criancas_poses(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	for sexo: String in sexos:
		var roupas := _roupas_de(sexo)
		for pose: String in ["passo", "sentado", "bracos_cima"]:
			_corpo_em = pose
			for i: int in roupas.size():
				fotos.append(await _foto(_crianca(sexo, roupas[i][1], i), "corpo_de_crianca", pose, Vector2i(300, 480), {}, 0.7))
	_corpo_em = ""
	return _juntar(fotos, _roupas_de(sexos[0]).size())


func _criancas_cabelos(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	for sexo: String in sexos:
		for id: String in _bases[sexo].cabelos_infantis:
			var r := _crianca(sexo, _roupas_de(sexo)[0][1])
			r.pecas["cabelo"] = id
			for giro: float in [0.0, 0.8, 1.57, PI]:
				fotos.append(await _foto(r, "rosto", id, Vector2i(300, 340), {}, giro))
	return _juntar(fotos, 8)


# --- A20 parte 2: as camadas do rosto ---

func _com_camadas(sexo: String, rosto: String, camadas: Array, pele := "ecc3a0", cabelo := "5a3a28") -> ReceitaNpc:
	var r := _modelo(sexo, rosto, "olhos_%s101" % sexo, pele)
	r.cores["cabelo"] = Color(cabelo)
	# Penteado curto ou preso, para o rosto aparecer.
	r.pecas["cabelo"] = "cabelo_%s103" % sexo
	r.decalques = camadas
	return r


func _desenhos_do_tipo(tipo: String) -> Array:
	return (Camadas.Desenhos.do_projeto() as Camadas.Desenhos).lista(tipo)


## Uma linha por desenho: de frente, 3/4, perfil, pele escura de cabelo preto e outra feição.
func _linhas_de(tipo: String, sexo: String, outra: String) -> Array[Image]:
	var fotos: Array[Image] = []
	for d: Dictionary in _desenhos_do_tipo(tipo):
		var camadas := [{"desenho": d["id"]}]
		var padrao := "rosto_%s102" % sexo
		for giro: float in [0.0, 0.6, PI / 2.0]:
			fotos.append(await _foto(_com_camadas(sexo, padrao, camadas), "rosto", d["nome"] if giro == 0.0 else "%d°" % roundi(rad_to_deg(giro)), Vector2i(360, 400), {}, giro))
		fotos.append(await _foto(_com_camadas(sexo, padrao, camadas, TONS[3], "1c1614"), "rosto", "pele escura", Vector2i(360, 400), {}, 0.35))
		fotos.append(await _foto(_com_camadas(sexo, outra, camadas, TONS[0], "c89a50"), "rosto", _rotulo(sexo, outra), Vector2i(360, 400), {}, 0.35))
	return fotos


func _barbas(_sexos: Array) -> Image:
	return _juntar(await _linhas_de("barba", "m", "rosto_m105"), 5)


## Cada barba em todas as feições: onde a boca ou o queixo mudam de lugar, a barba tem de ir junto.
func _barbas_feicoes(_sexos: Array) -> Image:
	var fotos: Array[Image] = []
	for d: Dictionary in _desenhos_do_tipo("barba"):
		for id: String in _ids("m", "rosto"):
			fotos.append(await _foto(_com_camadas("m", id, [{"desenho": d["id"]}]), "rosto", "%s, %s" % [_rotulo("m", id), d["nome"].to_lower()], Vector2i(300, 340), {}, 0.25))
	return _juntar(fotos, _ids("m", "rosto").size())


func _rugas(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	for sexo: String in sexos:
		fotos.append_array(await _linhas_de("rugas", sexo, "rosto_%s105" % sexo))
	return _juntar(fotos, 5)


func _maquiagem(_sexos: Array) -> Image:
	return _juntar(await _linhas_de("maquiagem", "f", "rosto_f103"), 5)


## Sardas e pintas em adulto, e as mesmas na criança.
func _sardas(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	for sexo: String in sexos:
		var crianca := _crianca(sexo, _roupas_de(sexo)[0][1])
		for tipo: String in ["sardas", "pintas"]:
			for d: Dictionary in _desenhos_do_tipo(tipo):
				fotos.append(await _foto(_com_camadas(sexo, "rosto_%s102" % sexo, [{"desenho": d["id"]}]), "rosto", d["nome"], Vector2i(360, 400), {}, 0.2))
				fotos.append(await _foto(_com_camadas(sexo, "rosto_%s103" % sexo, [{"desenho": d["id"]}], TONS[3], "1c1614"), "rosto", "pele escura", Vector2i(360, 400), {}, 0.2))
				crianca.decalques = [{"desenho": d["id"]}]
				fotos.append(await _foto(crianca, "rosto", "criança", Vector2i(360, 400), {}, 0.2))
	return _juntar(fotos, 6)


## As marcas do jogo no rosto: cicatriz em cada lugar e o choro.
func _cicatrizes(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	for sexo: String in sexos:
		var r := _com_camadas(sexo, "rosto_%s102" % sexo, [])
		for lugar: String in ["bochecha_e", "bochecha_d", "sobrancelha_e", "testa", "nariz", "queixo"]:
			fotos.append(await _foto(r, "rosto", lugar, Vector2i(360, 400), {"cicatriz": {"intensidade": 1.0, "lugar": lugar}}, 0.2))
		fotos.append(await _foto(r, "rosto", "com pontos", Vector2i(360, 400), {"cicatriz_costurada": {"intensidade": 1.0, "lugar": "bochecha_e"}}, 0.2))
		fotos.append(await _foto(r, "rosto", "choro", Vector2i(360, 400), {"choro": 1.0}, 0.2))
	return _juntar(fotos, 8)


## O desenho anda com o rosto: barba cheia e maquiagem de festa com rugas em todas as expressões.
func _rosto_nas_expressoes(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	for sexo: String in sexos:
		var r := _com_camadas(sexo, "rosto_%s102" % sexo, [{"desenho": "rugas_de_idade"}, {"desenho": "barba_curta" if sexo == "m" else "maquiagem_de_festa"}])
		for id: String in EXPRESSOES:
			r.expressao = id
			fotos.append(await _foto(r, "rosto", id, Vector2i(360, 400), {}, 0.2))
	return _juntar(fotos, 8)


## Gente sorteada, como na aba, com a idade velha: é quem mais ganha com a etapa.
func _velhos(sexos: Array) -> Image:
	var fotos: Array[Image] = []
	for sexo: String in sexos:
		for r: ReceitaNpc in Lote.new().gerar({"quantidade": 8, "sexo": sexo, "semente": _semente, "idade": "velho"}):
			r.expressao = ""
			print(r.idade, " ", r.decalques.map(func(c: Dictionary) -> String: return c["desenho"]))
			fotos.append(await _foto(r, "rosto", r.ficha.get("nome", ""), Vector2i(360, 400)))
	return _juntar(fotos, 8)
