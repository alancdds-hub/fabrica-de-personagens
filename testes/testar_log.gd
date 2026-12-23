extends SceneTree
## Simula execuções para o registro de queda. Rode por testes/testar_log.ps1.
##   -- <pasta> limpo | cair | esperar | medir

const RegistroExecucao := preload("res://addons/fabrica_personagens/log/registro_execucao.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var registro := RegistroExecucao.iniciar("teste", args[0])
	print("NOVOS=%d" % registro.relatorios_novos.size())
	push_warning("aviso de teste")
	match args[1]:
		"limpo":
			registro.encerrar()
			quit()
		"cair":
			print("ultima linha antes da queda")
			OS.crash("queda de teste")
		"esperar":
			await create_timer(6.0).timeout
			registro.encerrar()
			quit()
		"medir":
			var t := Time.get_ticks_usec()
			for i: int in 1000:
				registro._log_message("linha de teste %d" % i, false)
			print("US_POR_LINHA=%.2f" % ((Time.get_ticks_usec() - t) / 1000.0))
			registro.encerrar()
			quit()
