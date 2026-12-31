extends SceneTree
## Miniaturas das peças da base própria: uma foto de 400x400 de cada peça vestida, em personagens/propria/<sexo>/_previas/.
## Rode depois de gerar as peças de novo (ferramentas/blender/propria/README.md). Precisa de tela.
##   godot --path . --script ferramentas/godot/previas.gd [-- infantil]     (só as peças infantis)

const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const PerfilDeBase := preload("res://addons/fabrica_personagens/nucleo/perfil_de_base.gd")
const CatalogoPecas := preload("res://addons/fabrica_personagens/nucleo/catalogo_pecas.gd")
const ReceitaNpc := preload("res://addons/fabrica_personagens/nucleo/receita_npc.gd")
const Infancia := preload("res://addons/fabrica_personagens/nucleo/infancia.gd")
const TravaCrianca := preload("res://addons/fabrica_personagens/nucleo/trava_crianca.gd")
const Montador := preload("res://addons/fabrica_personagens/nucleo/montador.gd")
const EstudioFotos := preload("res://addons/fabrica_personagens/painel/estudio_fotos.gd")

const LADO := 400
## Encaixe -> [altura do meio da foto acima do osso da cabeça, meia altura da foto], em metros: de perto, sem recorte no painel.
const ALTURA_DA_CRIANCA := 1.25
const DE_PERTO := {"rosto": [0.085, 0.135], "olhos": [0.085, 0.062]}


func _initialize() -> void:
	await process_frame
	var so_infantil := OS.get_cmdline_user_args().has("infantil")
	var estudio := EstudioFotos.new()
	root.add_child(estudio)
	for base: PerfilDeBase in Configuracao.carregar_bases():
		if base.fonte != "propria":
			continue
		var catalogo := CatalogoPecas.new(base, Configuracao.pasta_personagens())
		if not catalogo.erro.is_empty():
			print(base.id, ": ", catalogo.erro)
			continue
		var montador := Montador.new(catalogo)
		for encaixe: String in base.encaixes:
			for peca: CatalogoPecas.Peca in catalogo.do_encaixe(encaixe):
				if so_infantil and not peca.infantil:
					continue
				var r := ReceitaNpc.new()
				r.usar_base(base)
				if peca.infantil:
					r.idade = TravaCrianca.IDADE
					r.pecas = {"cabelo": base.cabelos_infantis[0]}
				for fixo: String in base.pecas_fixas if not peca.infantil else {}:
					r.pecas[fixo] = base.pecas_fixas[fixo]
				if encaixe == base.encaixe_dos_olhos:
					r.pecas.merge(base.pecas_iniciais, true)
				r.vestir(encaixe, peca.id, base)        # o vestido tira a parte de cima e a de baixo
				if peca.infantil:
					r = Infancia.completar(r, catalogo)   # criança só aparece com a roupa inteira
				var altura := ALTURA_DA_CRIANCA if peca.infantil else base.altura_m
				var destino := peca.caminho_previa
				DirAccess.make_dir_recursive_absolute(destino.get_base_dir())
				estudio._preparar(montador.montar(r), base, Vector2i(LADO, LADO) * 2, 25.0, "", r, montador.itens)
				# A pessoa inteira, com a cabeça no alto: é o enquadramento que recortes_miniatura espera.
				estudio._alvo = Vector3(0.0, altura * 0.465, 0.0)
				estudio._inclinacao = 0.0
				estudio._giro = 0.25
				estudio._distancia = altura * 0.563 / tan(deg_to_rad(12.5))
				if DE_PERTO.has(encaixe):
					var esqueleto := estudio.find_child(base.nome_esqueleto, true, false) as Skeleton3D
					var cabeca := esqueleto.global_transform * esqueleto.get_bone_global_pose(esqueleto.find_bone(base.osso_cabeca)).origin
					estudio._alvo = cabeca + Vector3(0.0, DE_PERTO[encaixe][0], 0.0)
					estudio._distancia = DE_PERTO[encaixe][1] / tan(deg_to_rad(12.5))
				estudio._mover_camera()
				var foto: Image = await estudio._foto_rgb()
				foto.resize(LADO, LADO, Image.INTERPOLATE_LANCZOS)
				print(destino, ": ", error_string(foto.save_png(destino)))
	quit()
