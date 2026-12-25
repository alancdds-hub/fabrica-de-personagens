@tool
extends RefCounted
## Grava o NPC pronto. A entrega só sai se passar na conferência de origem; o boneco de teste sai sempre, mas marcado por
## dentro e por fora, e nunca passa por entrega.
##   var resultado := Entrega.gravar(personagem, receita, "res://npcs/ana.scn")
##   if not resultado.passa: print(resultado.texto())   # nada foi gravado
##   Entrega.gravar_teste(personagem, receita, "res://npcs/ana.scn")   # grava res://npcs/ana.teste.scn

const Conferencia := preload("conferencia_de_origem.gd")
const ReceitaNpc := preload("receita_npc.gd")

const FIM_DE_TESTE := ".teste.scn"
const AVISO_DE_TESTE := "BONECO DE TESTE, só para desenvolver: pode ter peça do VRoid. Não pode ir num jogo."


## Confere o personagem, grava num arquivo provisório, confere o que ficou gravado e só então põe no lugar. Se não passa, não
## grava nada e o arquivo que já existia fica como estava.
static func gravar(personagem: Node3D, receita: ReceitaNpc, caminho: String, conferencia: Conferencia = null) -> Conferencia.Resultado:
	if conferencia == null:
		conferencia = Conferencia.new()
	var recusa := Conferencia.Resultado.new()
	if receita == null:
		recusa.barrar("receita", "sem a receita não dá para saber de que base o NPC é")
		return recusa
	if not caminho.ends_with(".scn") or caminho.ends_with(FIM_DE_TESTE):
		recusa.barrar("arquivo", "a entrega é um .scn, e não pode terminar em %s" % FIM_DE_TESTE)
		return recusa
	var resultado := conferencia.conferir(personagem, receita)
	if not resultado.passa:
		return resultado
	var provisorio := caminho.trim_suffix(".scn") + ".conferindo.scn"
	var erro := _gravar_cena(personagem, provisorio)
	if erro == OK:
		resultado = conferencia.conferir_arquivo(provisorio, receita)
		if resultado.passa:
			erro = DirAccess.rename_absolute(ProjectSettings.globalize_path(provisorio), ProjectSettings.globalize_path(caminho))
	if FileAccess.file_exists(provisorio):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(provisorio))
	if erro != OK:
		resultado.barrar("arquivo", "não consegui gravar %s (%s)" % [caminho, error_string(erro)])
		resultado.passa = false
	return resultado


## O boneco de teste, sem conferência. Devolve o caminho gravado (sempre com .teste.scn no fim) ou "" se não deu.
static func gravar_teste(personagem: Node3D, receita: ReceitaNpc, caminho: String) -> String:
	var destino := caminho if caminho.ends_with(FIM_DE_TESTE) else caminho.get_basename() + FIM_DE_TESTE
	var antes: Variant = personagem.get_meta(Conferencia.META_DE_TESTE) if personagem.has_meta(Conferencia.META_DE_TESTE) else null
	personagem.set_meta(Conferencia.META_DE_TESTE, "%s Base: %s." % [AVISO_DE_TESTE, receita.base if receita != null else "?"])
	var erro := _gravar_cena(personagem, destino)
	personagem.set_meta(Conferencia.META_DE_TESTE, antes)  # null tira a marca
	return destino if erro == OK else ""


static func _gravar_cena(personagem: Node3D, caminho: String) -> Error:
	# Nó sem dono, ou com outro dono (modelo pendurado na cena), some do arquivo sem aviso.
	personagem.scene_file_path = ""
	for no: Node in personagem.find_children("*", "", true, false):
		no.scene_file_path = ""
		no.owner = personagem
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(caminho.get_base_dir()))
	var pacote := PackedScene.new()
	var erro := pacote.pack(personagem)
	return erro if erro != OK else ResourceSaver.save(pacote, caminho, ResourceSaver.FLAG_BUNDLE_RESOURCES | ResourceSaver.FLAG_COMPRESS)
