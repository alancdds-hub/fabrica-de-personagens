@tool
extends RefCounted
## Retratos automáticos do NPC, para ficha e diálogo: fundo transparente, enquadramento idêntico para todos (criança,
## baixo, alto, com ou sem chapéu: o quadro é medido pela cabeça de cada um) e a pose e os itens da receita. Faz o
## retrato da expressão da receita, ou o conjunto de todas as expressões de uma vez.
##
## É a função que as outras etapas chamam (a A22 gera com ela os retratos dos NPCs prontos):
##
##   var estudio := EstudioFotos.new()          # painel/estudio_fotos.gd; precisa estar na árvore e de tela (não headless)
##   add_child(estudio)
##   var retratos: Dictionary = await Retratos.gerar(estudio, montador, receita, Retratos.TODAS)
##   # retratos: id da expressão -> Image RGBA de 512 x 640
##   var arquivos := Retratos.salvar(retratos, "res://dialogos/retratos", "ana")   # ana_neutro.png, ana_feliz.png...
##
## Só ela mexe nas imagens; o jogo recebe PNGs prontos (nada de VRoid nem de plugin nele).

const PerfilDeBase := preload("../nucleo/perfil_de_base.gd")
const ReceitaNpc := preload("../nucleo/receita_npc.gd")
const Montador := preload("../nucleo/montador.gd")
const Expressoes := preload("../nucleo/expressoes.gd")
const EstudioFotos := preload("estudio_fotos.gd")

## Pede todas as expressões que servem ao NPC (as de criança, se ele for criança).
const TODAS := "*"


## Faz os retratos. `expressoes`: ids ("neutro", "feliz"...), `TODAS`, ou vazio para só a expressão da receita (e a força
## dela). Devolve id -> Image RGBA, na ordem pedida; id que ninguém conhece fica de fora, e criança não ganha as que não
## servem a ela. `tamanho` é o do quadro (o enquadramento é proporcional). Devolve {} se não deu para montar o NPC.
## Precisa de `await`. O estúdio fica limpo no fim.
static func gerar(estudio: EstudioFotos, montador: Montador, receita: ReceitaNpc, expressoes: Variant = PackedStringArray(),
		tamanho: Vector2i = EstudioFotos.RETRATO_PADRAO) -> Dictionary:
	var catalogo_de_expressoes := Expressoes.do_projeto() as Expressoes
	var ids := PackedStringArray()
	if expressoes is String and expressoes == TODAS:
		for e: Dictionary in catalogo_de_expressoes.lista(receita.e_crianca()):
			ids.append(str(e["id"]))
	elif expressoes is String:
		ids.append(expressoes)
	else:
		ids = PackedStringArray(expressoes)
	var so_a_da_receita := ids.is_empty()
	if so_a_da_receita:
		ids.append(receita.expressao if catalogo_de_expressoes.conhece(receita.expressao) else Expressoes.NEUTRO)
	var perfil := montador.catalogo.perfil
	var personagem := montador.montar(receita)
	if personagem == null:
		return {}
	var saida := {}
	for id: String in ids:
		if not catalogo_de_expressoes.conhece(id) or (receita.e_crianca() and not catalogo_de_expressoes.serve_a_crianca(id)):
			continue
		# A expressão da própria receita sai na força dela; as outras, inteiras.
		var forca := receita.expressao_forca if so_a_da_receita or id == receita.expressao else 1.0
		saida[id] = await estudio.foto_retrato_padrao(personagem, perfil, receita, montador.itens, id, forca, tamanho)
	estudio.limpar()
	return saida


## Grava os retratos como `<pasta>/<prefixo>_<expressao>.png`. Devolve os caminhos gravados.
static func salvar(retratos: Dictionary, pasta: String, prefixo: String) -> PackedStringArray:
	var caminhos := PackedStringArray()
	if retratos.is_empty() or DirAccess.make_dir_recursive_absolute(pasta) != OK:
		return caminhos
	for id: String in retratos:
		var caminho := pasta.path_join("%s_%s.png" % [prefixo.validate_filename(), id])
		if (retratos[id] as Image).save_png(caminho) == OK:
			caminhos.append(caminho)
	return caminhos
