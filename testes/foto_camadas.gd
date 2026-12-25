extends SceneTree
## Folhas da A20. Precisa de tela.
##   godot --path . --script testes/foto_camadas.gd -- <saida.png> camadas|marcas [semente] [a:b]
## camadas: tatuagens e bordados; marcas: luto, festa, cicatriz, desgaste, ferido, sujeira e caído. Uma linha por pessoa
## (pele clara, média, escura e, nas marcas, criança); "a:b" faz só as colunas de a até b.

const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const PerfilDeBase := preload("res://addons/fabrica_personagens/nucleo/perfil_de_base.gd")
const CatalogoPecas := preload("res://addons/fabrica_personagens/nucleo/catalogo_pecas.gd")
const ReceitaNpc := preload("res://addons/fabrica_personagens/nucleo/receita_npc.gd")
const Sorteador := preload("res://addons/fabrica_personagens/nucleo/sorteador.gd")
const Montador := preload("res://addons/fabrica_personagens/nucleo/montador.gd")
const Infancia := preload("res://addons/fabrica_personagens/nucleo/infancia.gd")
const Camadas := preload("res://addons/fabrica_personagens/nucleo/camadas.gd")
const EstudioFotos := preload("res://addons/fabrica_personagens/painel/estudio_fotos.gd")

const PELES: Array[String] = ["#f3d9c6", "#b07d58", "#5d3a29"]
## Nas camadas, roupa que mostra a pele e que tem barra.
const ROUPA := {"vestido": "vestido_f05", "calcado": "calcado_f04"}
const GRANDE := Vector2i(720, 1280)
const CELULA := Vector2i(300, 500)
## [legenda, camadas, "corpo" | "cima" | "baixo" | "braco" | "costas"]
const COLUNAS_CAMADAS: Array = [
	["lua no antebraço", [{"desenho": "tatuagem_lua", "lugar": "antebraco_e"}], "braco"],
	["ramo + bracelete", [{"desenho": "tatuagem_ramo", "lugar": "antebraco_e"}, {"desenho": "tatuagem_bracelete", "lugar": "braco_e"}], "braco"],
	["ondas", [{"desenho": "tatuagem_ondas", "lugar": "antebraco_e", "angulo": 90}], "braco"],
	["sinais", [{"desenho": "tatuagem_sinais", "lugar": "antebraco_e"}], "braco"],
	["pena no pescoço", [{"desenho": "tatuagem_pena", "lugar": "pescoco", "tamanho": 0.7}], "cima"],
	["sol no ombro", [{"desenho": "tatuagem_sol", "lugar": "ombro_e"}], "braco"],
	["flores na barra", [{"desenho": "bordado_flores"}], "corpo"],
	["folhas + ramalhete", [{"desenho": "bordado_folhas"}, {"desenho": "bordado_ramalhete"}], "corpo"],
	["voltas na barra e punho", [{"desenho": "bordado_grega"}, {"desenho": "bordado_grega", "lugar": "punhos"}, {"desenho": "bordado_estrela"}], "corpo"],
	["losangos na frente", [{"desenho": "bordado_losangos", "lugar": "frente"}, {"desenho": "bordado_losangos"}], "corpo"],
]
const COLUNAS_MARCAS: Array = [["nenhuma", {}, "corpo"], ["luto", {"luto": 1.0}, "corpo"], ["festa", {"festa": 1.0}, "corpo"],
	["ferido, de perto", {"ferido": 1.0}, "braco"], ["cicatriz", {"cicatriz": 1.0, "cicatriz_costurada": 1.0}, "braco"], ["desgaste", {"desgaste": 1.0}, "corpo"], ["ferido", {"ferido": 1.0}, "corpo"],
	["sujeira 0,4", {"sujeira": 0.4}, "corpo"], ["sujeira 1", {"sujeira": 1.0}, "corpo"], ["sujeira 1, costas", {"sujeira": 1.0}, "costas"], ["caído", {"caido": 1.0}, "corpo"]]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	await process_frame
	var estudio := EstudioFotos.new()
	root.add_child(estudio)
	var bases: Dictionary[String, PerfilDeBase] = {}
	var montadores: Dictionary[String, Montador] = {}
	for base: PerfilDeBase in Configuracao.carregar_bases():
		bases[base.sexo] = base
		montadores[base.sexo] = Montador.new(CatalogoPecas.new(base, Configuracao.pasta_personagens()))
	var de_marcas: bool = args[1] == "marcas"
	var semente := int(args[2]) if args.size() > 2 else 5
	var colunas := COLUNAS_MARCAS if de_marcas else COLUNAS_CAMADAS
	if args.size() > 3:
		colunas = colunas.slice(int(args[3].get_slice(":", 0)), int(args[3].get_slice(":", 1)))
	var pessoas: Array[ReceitaNpc] = []
	for i: int in 4 if de_marcas else 3:
		var base := bases["m" if de_marcas and i == 1 else "f"]
		var r := ReceitaNpc.new()
		r.usar_base(base)
		r.catalogo = 8
		r = Sorteador.sortear(r, semente + i, montadores[base.sexo].catalogo)
		if i == 3:
			r = Infancia.virar_crianca(r, montadores[base.sexo].catalogo)
		r.cores["pele"] = Color.html(PELES[i % 3])
		if not de_marcas:
			for encaixe: String in ["conjunto", "cima", "baixo", "cabeca", "ombros"]:
				r.pecas.erase(encaixe)
			for encaixe: String in ROUPA:
				r.pecas[encaixe] = ROUPA[encaixe]
		r.pose = "natural"
		pessoas.append(r)
	var folha := Image.create_empty(CELULA.x * colunas.size(), CELULA.y * pessoas.size(), false, Image.FORMAT_RGB8)
	for y: int in pessoas.size():
		var r := pessoas[y]
		var montador := montadores[r.sexo]
		for x: int in colunas.size():
			r.decalques = colunas[x][1] if not de_marcas else []
			var personagem := montador.montar(r)
			if personagem == null:
				print("SEM FOTO ", montador.avisos)
				continue
			if de_marcas:
				print(colunas[x][0], " ", Camadas.marcar(personagem, colunas[x][1], bases[r.sexo]))
			elif not montador.avisos.is_empty():
				print(colunas[x][0], " ", montador.avisos)
			var jeito: String = colunas[x][2]
			estudio._preparar(personagem, bases[r.sexo], GRANDE, 35.0, "", r, montador.itens)
			estudio._alvo = Vector3(0.0, 0.86, 0.0)
			estudio._distancia = 1.02 / tan(deg_to_rad(35.0 * 0.5))
			estudio._inclinacao = -0.04
			estudio._giro = {"costas": PI - 0.25, "braco": 1.2}.get(jeito, 0.25)
			if colunas[x][0] == "caído":
				estudio._alvo = Vector3(0.0, 0.1, 0.0)
				estudio._inclinacao = -0.9
				estudio._giro = 0.35
				estudio._distancia *= 1.1
			if jeito in ["braco", "cima"]:
				var alto := float(personagem.get_meta(Camadas.META_MAPA)["pescoco"])
				estudio._alvo = Vector3(0.0, alto - (0.22 if jeito == "braco" else 0.0), 0.0)
				estudio._distancia = (0.36 if jeito == "braco" else 0.2) / tan(deg_to_rad(35.0 * 0.5))
			estudio._mover_camera()
			var foto: Image = await estudio._foto_rgb()
			foto.resize(CELULA.x, roundi(CELULA.x * 1280.0 / 720.0), Image.INTERPOLATE_LANCZOS)
			folha.blit_rect(foto, Rect2i(0, (foto.get_height() - CELULA.y) / 2, CELULA.x, CELULA.y), Vector2i(x * CELULA.x, y * CELULA.y))
	estudio.limpar()
	folha.save_png(args[0])
	print("FOTO ", args[0])
	quit()
