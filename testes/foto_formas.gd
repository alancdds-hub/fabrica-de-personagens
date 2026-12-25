extends SceneTree
## Folhas das formas de corpo e rosto. Precisa de tela.
##   godot --path . --script testes/foto_formas.gd -- <saida.png> <f|m> corpo|rosto|<forma>[,<forma>]
##     uma linha por forma: no mínimo, em zero e no máximo, de frente e de três-quartos (sem roupa de cima)
##   godot --path . --script testes/foto_formas.gd -- <saida.png> <f|m> roupas <traje> [<traje>...]
##     uma linha por traje (peças separadas por "+"), nos casos de CASOS, parado e andando
##   godot --path . --script testes/foto_formas.gd -- <pasta> <f|m> iguais <antes|depois> [<quantos>]
##     NPCs sorteados sem forma nenhuma, um arquivo por NPC; com "depois", compara pixel a pixel com os de "antes"
##   godot --path . --script testes/foto_formas.gd -- - <f|m> custo
##     tempo e memória de montar os mesmos NPCs em zero e com formas

const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const PerfilDeBase := preload("res://addons/fabrica_personagens/nucleo/perfil_de_base.gd")
const PerfilDeSorteio := preload("res://addons/fabrica_personagens/nucleo/perfil_de_sorteio.gd")
const CatalogoPecas := preload("res://addons/fabrica_personagens/nucleo/catalogo_pecas.gd")
const ReceitaNpc := preload("res://addons/fabrica_personagens/nucleo/receita_npc.gd")
const Sorteador := preload("res://addons/fabrica_personagens/nucleo/sorteador.gd")
const Montador := preload("res://addons/fabrica_personagens/nucleo/montador.gd")
const FotoRoupa := preload("res://testes/foto_roupa.gd")

const TAMANHO := Vector2i(300, 540)
const CASOS := {
	"zero": {},
	"gordo": {"corpo_peso": 1.0, "corpo_barriga": 1.0},
	"curvas": {"corpo_peso": 0.5, "corpo_busto": 1.0, "corpo_quadril": 1.0, "corpo_coxas": 1.0, "corpo_cintura": 0.5},
	"forte": {"corpo_musculo": 1.0, "corpo_ombros": 1.0, "corpo_peito": 1.0, "corpo_cintura": 0.5},
	"magro": {"corpo_peso": -0.6, "corpo_quadril": -0.6, "corpo_busto": -1.0, "corpo_barriga": -0.3},
}

var _janela: SubViewport
var _camera: Camera3D


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_montar_estudio()
	for perfil: PerfilDeBase in Configuracao.carregar_bases():
		if perfil.sexo == args[1]:
			var montador := Montador.new(CatalogoPecas.new(perfil, Configuracao.pasta_personagens()))
			match args[2]:
				"roupas":
					await _folha_de_roupas(montador, args[0], args.slice(3))
				"iguais":
					await _iguais(montador, args[0], args[3] == "depois", int(args[4]) if args.size() > 4 else 24)
				"custo":
					_custo(montador)
				_:
					await _folha_de_formas(montador, args[0], args[2])
	quit()


func _folha_de_formas(montador: Montador, saida: String, quais: String) -> void:
	var perfil := montador.catalogo.perfil
	var linhas: Array[Array] = []
	for forma: String in perfil.get("formas"):
		if forma.begins_with(quais) or quais.split(",").has(forma):
			var fotos: Array[Image] = []
			var limites: Vector2 = perfil.call("limites_da_forma", forma)
			for valor: float in [limites.x, 0.0, limites.y]:
				var r := _receita(perfil, montador.catalogo, "")
				r.formas[forma] = valor
				var vistas: Array[Array] = [[FotoRoupa.SOLTO, 0.0, 0.52, 3.6], [FotoRoupa.SOLTO, 50.0, 0.52, 3.6]]
				if forma.begins_with("rosto_"):
					vistas = [[FotoRoupa.SOLTO, 0.0, 0.925, 0.62], [FotoRoupa.SOLTO, 50.0, 0.925, 0.62]]
				fotos.append_array(await _fotografar(montador.montar(r), perfil, vistas))
			linhas.append(fotos)
			print("LINHA ", forma, " ", limites)
	_salvar(linhas, saida)


func _folha_de_roupas(montador: Montador, saida: String, trajes: PackedStringArray) -> void:
	var linhas: Array[Array] = []
	for traje: String in trajes:
		var fotos: Array[Image] = []
		for caso: String in CASOS:
			var r := _receita(montador.catalogo.perfil, montador.catalogo, traje)
			for forma: String in CASOS[caso]:
				r.formas[forma] = CASOS[caso][forma]
			var vistas: Array[Array] = [[FotoRoupa.SOLTO, 30.0, 0.52, 3.6]]
			if caso != "zero":
				vistas.append([FotoRoupa.ANDANDO, 160.0 if caso == "gordo" else -30.0, 0.52, 3.6])
			fotos.append_array(await _fotografar(montador.montar(r), montador.catalogo.perfil, vistas))
			for aviso: String in montador.avisos:
				print("AVISO ", aviso)
		linhas.append(fotos)
	_salvar(linhas, saida)


## Prova de que, sem forma, nada mudou: as mesmas sementes dão a mesma foto, ponto por ponto.
func _iguais(montador: Montador, pasta: String, comparar: bool, quantos: int) -> void:
	var perfis: Array[PerfilDeSorteio] = Configuracao.carregar_perfis_de_sorteio()
	var diferentes := 0
	for n: int in quantos:
		var r := ReceitaNpc.new()
		r.usar_base(montador.catalogo.perfil)
		r.catalogo = montador.catalogo.versoes.atual()
		r = Sorteador.sortear(r, 4000 + n * 7919, montador.catalogo, perfis[n % perfis.size()])
		if n % 3 == 0:
			for forma: String in ["corpo_peso", "corpo_busto", "rosto_fino", "peso"]:
				r.formas[forma] = 0.0
		var foto := (await _fotografar(montador.montar(r), montador.catalogo.perfil, [[FotoRoupa.ANDANDO, 25.0, 0.52, 3.6]]))[0]
		var arquivo := pasta.path_join("%s_%02d.png" % [montador.catalogo.perfil.sexo, n])
		if not comparar:
			foto.save_png(arquivo)
			continue
		var antes := Image.load_from_file(arquivo)
		antes.convert(Image.FORMAT_RGB8)
		var mudou := 0
		var a := antes.get_data()
		var b := foto.get_data()
		for i: int in a.size():
			mudou += int(a[i] != b[i])
		diferentes += int(mudou > 0)
		print("%s: %d de %d números diferentes" % [arquivo.get_file(), mudou, a.size()])
	print("IGUAIS: %d de %d fotos" % [quantos - diferentes, quantos] if comparar else "SALVAS: %d" % quantos)


## Montar já com as peças lidas, que é o que o slider faz: em zero, com um valor novo e com um valor repetido.
func _custo(montador: Montador) -> void:
	var perfis: Array[PerfilDeSorteio] = Configuracao.carregar_perfis_de_sorteio()
	var receitas: Array[ReceitaNpc] = []
	for n: int in 8:
		var r := ReceitaNpc.new()
		r.usar_base(montador.catalogo.perfil)
		r.catalogo = montador.catalogo.versoes.atual()
		receitas.append(Sorteador.sortear(r, 4000 + n * 7919, montador.catalogo, perfis[n % perfis.size()]))
	_medir(montador, receitas, "lendo as peças, em zero", 0.0)
	_medir(montador, receitas, "em zero", 0.0)
	_medir(montador, receitas, "lendo as formas", 0.7)
	_medir(montador, receitas, "valor novo", 0.8)
	_medir(montador, receitas, "valor repetido", 0.8)


func _medir(montador: Montador, receitas: Array[ReceitaNpc], nome: String, valor: float) -> void:
	var tela := Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED)
	var memoria := OS.get_static_memory_usage()
	var inicio := Time.get_ticks_usec()
	for r: ReceitaNpc in receitas:
		for forma: String in ["corpo_peso", "corpo_quadril", "rosto_fino"]:
			r.formas[forma] = valor
		montador.montar(r).free()
	print("CUSTO %-26s %7.1f ms por NPC | memória %+6.1f MB | malhas na placa %+6.1f MB" % [nome,
		(Time.get_ticks_usec() - inicio) / 1000.0 / receitas.size(), (OS.get_static_memory_usage() - memoria) / 1048576.0,
		(Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) - tela) / 1048576.0])


func _receita(perfil: PerfilDeBase, catalogo: CatalogoPecas, texto: String) -> ReceitaNpc:
	var receita := ReceitaNpc.new()
	receita.usar_base(perfil)
	for id: String in texto.split("+", false):
		receita.vestir(catalogo.peca(id).encaixe, id, perfil)
	return receita


func _salvar(linhas: Array[Array], saida: String) -> void:
	var colunas := 0
	for fotos: Array in linhas:
		colunas = maxi(colunas, fotos.size())
	var folha := Image.create_empty(TAMANHO.x * colunas, TAMANHO.y * linhas.size(), false, Image.FORMAT_RGB8)
	for i: int in linhas.size():
		for j: int in linhas[i].size():
			folha.blit_rect(linhas[i][j], Rect2i(Vector2i.ZERO, TAMANHO), Vector2i(TAMANHO.x * j, TAMANHO.y * i))
	folha.save_png(saida)
	print("FOTO ", saida)


func _montar_estudio() -> void:
	_janela = SubViewport.new()
	_janela.size = TAMANHO
	_janela.own_world_3d = true
	_janela.msaa_3d = Viewport.MSAA_8X
	_janela.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_janela)
	var ambiente := Environment.new()
	ambiente.background_mode = Environment.BG_COLOR
	ambiente.background_color = Color(0.23, 0.25, 0.29)
	ambiente.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambiente.ambient_light_color = Color.WHITE
	ambiente.ambient_light_energy = 0.35
	var mundo := WorldEnvironment.new()
	mundo.environment = ambiente
	_janela.add_child(mundo)
	_camera = Camera3D.new()
	_camera.fov = 30.0
	_camera.near = 0.05
	_janela.add_child(_camera)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-14.0, 22.0, 0.0)
	sol.light_energy = 0.9
	_camera.add_child(sol)


func _fotografar(modelo: Node3D, perfil: PerfilDeBase, vistas: Array[Array]) -> Array[Image]:
	var fotos: Array[Image] = []
	var molas := modelo.get_node_or_null(^"secondary")
	if molas != null:
		molas.free()
	_janela.add_child(modelo)
	var esqueleto := modelo.find_child(perfil.nome_esqueleto, true, false) as Skeleton3D
	var altura := esqueleto.get_bone_global_rest(esqueleto.find_bone(perfil.osso_cabeca)).origin.y + 0.2
	await process_frame
	for vista: Array in vistas:
		FotoRoupa.posar(esqueleto, vista[0])
		var direcao := Vector3(0, 0.06, 1).normalized().rotated(Vector3.UP, deg_to_rad(vista[1]))
		_camera.position = Vector3(0, altura * float(vista[2]), 0) + direcao * float(vista[3])
		_camera.basis = Basis.looking_at(-direcao)
		for i: int in 3:
			await RenderingServer.frame_post_draw
		var foto := _janela.get_texture().get_image()
		foto.convert(Image.FORMAT_RGB8)
		fotos.append(foto)
	modelo.queue_free()
	return fotos
