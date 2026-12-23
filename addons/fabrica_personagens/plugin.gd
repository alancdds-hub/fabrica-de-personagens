@tool
extends EditorPlugin

const Configuracao := preload("nucleo/configuracao.gd")
const PainelPersonagens := preload("painel/painel_personagens.gd")
const RegistroExecucao := preload("log/registro_execucao.gd")

const PASTA_REGISTRO := "user://fabrica_personagens"

var _painel: PainelPersonagens
var _registro: RegistroExecucao


func _enter_tree() -> void:
	_registro = RegistroExecucao.iniciar("editor", PASTA_REGISTRO)
	Configuracao.registrar()
	_painel = PainelPersonagens.new()
	_painel.undo = get_undo_redo()
	_painel.mostrar_quedas(_registro.relatorios_novos, _registro.pasta_relatorios())
	EditorInterface.get_editor_main_screen().add_child(_painel)
	_make_visible(false)


func _exit_tree() -> void:
	if _painel != null:
		_painel.queue_free()
		_painel = null
	if _registro != null:
		_registro.encerrar()
		_registro = null


func _has_main_screen() -> bool:
	return true


func _get_plugin_name() -> String:
	return "Personagens"


func _get_plugin_icon() -> Texture2D:
	return EditorInterface.get_editor_theme().get_icon(&"CharacterBody3D", &"EditorIcons")


func _make_visible(visivel: bool) -> void:
	if _painel == null:
		return
	_painel.visible = visivel
	if visivel:
		_painel.ao_abrir()
