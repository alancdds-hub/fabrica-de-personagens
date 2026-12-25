extends SceneTree
## Folhas da A19. Precisa de tela.
##   godot --path . --script testes/foto_expressoes.gd -- <saida.png> expressoes [semente]
##       as 8 expressões em homem, mulher, idoso e criança (retrato padrão, uma pessoa por linha)
##   godot --path . --script testes/foto_expressoes.gd -- <saida.png> poses [semente]
##       as poses em corpo inteiro, em linhas de pessoas (adulto, velho, criança) e depois com itens nas mãos
##   godot --path . --script testes/foto_expressoes.gd -- <saida.png> enquadramento [semente]
##       o retrato automático de gente de todos os tamanhos, com e sem chapéu, lado a lado, com a grade do quadro

const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const PerfilDeBase := preload("res://addons/fabrica_personagens/nucleo/perfil_de_base.gd")
const CatalogoPecas := preload("res://addons/fabrica_personagens/nucleo/catalogo_pecas.gd")
const ReceitaNpc := preload("res://addons/fabrica_personagens/nucleo/receita_npc.gd")
const Sorteador := preload("res://addons/fabrica_personagens/nucleo/sorteador.gd")
const Montador := preload("res://addons/fabrica_personagens/nucleo/montador.gd")
const Infancia := preload("res://addons/fabrica_personagens/nucleo/infancia.gd")
const ValoresModulos := preload("res://addons/fabrica_personagens/nucleo/valores_modulos.gd")
const Expressoes := preload("res://addons/fabrica_personagens/nucleo/expressoes.gd")
const Poses := preload("res://addons/fabrica_personagens/nucleo/poses.gd")
const EstudioFotos := preload("res://addons/fabrica_personagens/painel/estudio_fotos.gd")

const CELULA_ROSTO := Vector2i(256, 320)
const CELULA_CORPO := Vector2i(240, 440)

var _estudio: EstudioFotos
var _montadores: Dictionary[String, Montador] = {}
var _bases: Dictionary[String, PerfilDeBase] = {}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	await process_frame
	_estudio = EstudioFotos.new()
	root.add_child(_estudio)
	for base: PerfilDeBase in Configuracao.carregar_bases():
		_bases[base.sexo] = base
		_montadores[base.sexo] = Montador.new(CatalogoPecas.new(base, Configuracao.pasta_personagens()))
	var semente := int(args[2]) if args.size() > 2 else 40
	var folha: Image
	match args[1]:
		"expressoes":
			folha = await _folha_de_expressoes(semente)
		"rostos":
			folha = await _folha_de_rostos(semente, args[3] if args.size() > 3 else "f")
		"poses":
			folha = await _folha_de_poses(semente, args.slice(3))
		"enquadramento":
			folha = await _folha_de_enquadramento(semente)
	if folha != null:
		folha.save_png(args[0])
		print("FOTO ", args[0])
	quit()


func _sorteio(sexo: String, semente: int, perfil_id: String = "", classe: String = "") -> ReceitaNpc:
	var montador := _montadores[sexo]
	var r := ReceitaNpc.new()
	r.usar_base(_bases[sexo])
	r.catalogo = montador.catalogo.versoes.atual()
	var perfil_npc: Variant = null
	for p in Configuracao.carregar_perfis_de_sorteio():
		if p.id == perfil_id and p.classe == classe:
			perfil_npc = p
	if perfil_npc != null:
		r.perfil = perfil_id
		r.classe = classe
	return Sorteador.sortear(r, semente, montador.catalogo, perfil_npc)


func _crianca(sexo: String, semente: int) -> ReceitaNpc:
	return Infancia.virar_crianca(_sorteio(sexo, semente), _montadores[sexo].catalogo)


func _com_item(r: ReceitaNpc, campos: Dictionary) -> ReceitaNpc:
	for campo: String in campos:
		ValoresModulos.escrever(r.modulos, "equipamento", campo, campos[campo])
	return r


func _folha_de_expressoes(semente: int) -> Image:
	var velho := _sorteio("m", semente + 3)
	velho.idade = "velho"
	var pessoas: Array[ReceitaNpc] = [_sorteio("m", semente), _sorteio("f", semente + 1), velho, _crianca("f", semente + 2)]
	var lista := (Expressoes.do_projeto() as Expressoes).lista()
	var folha := Image.create_empty(CELULA_ROSTO.x * lista.size(), CELULA_ROSTO.y * pessoas.size(), false, Image.FORMAT_RGBA8)
	folha.fill(Color(0.86, 0.87, 0.89))
	for y: int in pessoas.size():
		var r := pessoas[y]
		for x: int in lista.size():
			var id: String = lista[x]["id"]
			var montador := _montadores[r.sexo]
			var personagem := montador.montar(r)
			var foto: Image = await _estudio.foto_retrato_padrao(personagem, _bases[r.sexo], r, montador.itens, id, 1.0, EstudioFotos.RETRATO_PADRAO, id.capitalize())
			foto.resize(CELULA_ROSTO.x, CELULA_ROSTO.y, Image.INTERPOLATE_LANCZOS)
			folha.blend_rect(foto, Rect2i(Vector2i.ZERO, CELULA_ROSTO), Vector2i(x * CELULA_ROSTO.x, y * CELULA_ROSTO.y))
	_estudio.limpar()
	return folha


## Uma pessoa, as expressões grandes (4 por linha).
func _folha_de_rostos(semente: int, quem: String) -> Image:
	var r := _crianca("f", semente) if quem == "c" else _sorteio(quem, semente)
	var lista := (Expressoes.do_projeto() as Expressoes).lista()
	var folha := Image.create_empty(512 * 4, 640 * 2, false, Image.FORMAT_RGBA8)
	folha.fill(Color(0.86, 0.87, 0.89))
	for x: int in lista.size():
		var montador := _montadores[r.sexo]
		var personagem := montador.montar(r)
		var foto: Image = await _estudio.foto_retrato_padrao(personagem, _bases[r.sexo], r, montador.itens, lista[x]["id"], 1.0, EstudioFotos.RETRATO_PADRAO, lista[x]["id"])
		folha.blend_rect(foto, Rect2i(Vector2i.ZERO, foto.get_size()), Vector2i(x % 4 * 512, x / 4 * 640))
	_estudio.limpar()
	return folha


## Opções: "cima" (recorta o tronco, em tamanho natural) e "a:b" (só as linhas de a até b).
func _folha_de_poses(semente: int, opcoes: PackedStringArray = PackedStringArray()) -> Image:
	var ids: Array[String] = []
	for p in (Poses.do_projeto() as Poses).lista():
		ids.append(p["id"])
	var linhas: Array[ReceitaNpc] = []
	var velha := _sorteio("f", semente + 1)
	velha.idade = "velho"
	var gordo := _sorteio("m", semente + 9)
	gordo.formas = {"peso_geral": 0.9}
	linhas.append_array([_sorteio("m", semente), _sorteio("f", semente + 1), velha, gordo, _crianca("m", semente + 2)])
	linhas.append(_com_item(_sorteio("m", semente + 4, "heroi", "guerreiro"), {"mao_direita": "espada", "mao_esquerda": "escudo"}))
	linhas.append(_com_item(_sorteio("f", semente + 5, "heroi", "mago"), {"mao_direita": "cajado", "acessorio_1": "livro"}))
	linhas.append(_com_item(_sorteio("m", semente + 6), {"mao_direita": "lanterna", "mao_esquerda": "bolsa_de_moedas", "acessorio_1": "espada"}))
	linhas.append(_com_item(_sorteio("f", semente + 7, "heroi", "arqueiro"), {"mao_direita": "arco", "acessorio_1": "adaga"}))
	var cima := opcoes.has("cima")
	var celula := Vector2i(360, 400) if cima else CELULA_CORPO
	for o: String in opcoes:
		if o.contains(":"):
			linhas = linhas.slice(int(o.get_slice(":", 0)), int(o.get_slice(":", 1)))
	var folha := Image.create_empty(celula.x * ids.size(), celula.y * linhas.size(), false, Image.FORMAT_RGBA8)
	folha.fill(Color(0.86, 0.87, 0.89))
	for y: int in linhas.size():
		var r := linhas[y]
		for x: int in ids.size():
			r.pose = ids[x]
			var montador := _montadores[r.sexo]
			var personagem := montador.montar(r)
			if personagem == null:
				print("SEM FOTO ", montador.avisos)
				continue
			var foto: Image = await _estudio.foto_corpo(personagem, _bases[r.sexo], ids[x], r, montador.itens)
			foto.convert(Image.FORMAT_RGBA8)
			if cima:
				foto = foto.get_region(Rect2i(0, 10, celula.x, celula.y))
			else:
				foto.resize(celula.x, celula.y, Image.INTERPOLATE_LANCZOS)
			folha.blit_rect(foto, Rect2i(Vector2i.ZERO, celula), Vector2i(x * celula.x, y * celula.y))
	_estudio.limpar()
	return folha


## Retrato automático de gente de todos os tamanhos: criança, baixa, adulta, alta, com chapéu alto, com capuz.
func _folha_de_enquadramento(semente: int) -> Image:
	var gente: Array[ReceitaNpc] = []
	gente.append(_crianca("m", semente))
	var baixa := _sorteio("f", semente + 1)
	baixa.altura = 0.9
	gente.append(baixa)
	gente.append(_sorteio("m", semente + 2))
	var alto := _sorteio("m", semente + 3)
	alto.altura = 1.1
	gente.append(alto)
	gente.append(_com_item(_sorteio("f", semente + 4), {"cabeca_topo": "chapeu_de_mago"}))
	gente.append(_com_item(_sorteio("m", semente + 5), {"cabeca_topo": "elmo"}))
	gente.append(_com_item(_sorteio("f", semente + 6), {"cabeca_topo": "capuz"}))
	gente.append(_com_item(_sorteio("m", semente + 7), {"cabeca_topo": "coroa"}))
	var celula := Vector2i(256, 320)
	var folha := Image.create_empty(celula.x * gente.size(), celula.y, false, Image.FORMAT_RGBA8)
	folha.fill(Color(0.86, 0.87, 0.89))
	for x: int in gente.size():
		var r := gente[x]
		var montador := _montadores[r.sexo]
		var personagem := montador.montar(r)
		var foto: Image = await _estudio.foto_retrato_padrao(personagem, _bases[r.sexo], r, montador.itens)
		foto.resize(celula.x, celula.y, Image.INTERPOLATE_LANCZOS)
		# Linhas-guia: o meio do quadro e a linha dos olhos.
		for px: int in celula.x:
			foto.set_pixel(px, celula.y / 2, Color(1, 0, 0, 0.5))
			foto.set_pixel(px, int(celula.y * (0.5 - EstudioFotos.RETRATO_OLHOS * 0.0)), Color(1, 0, 0, 0.5))
		folha.blend_rect(foto, Rect2i(Vector2i.ZERO, celula), Vector2i(x * celula.x, 0))
	_estudio.limpar()
	return folha
