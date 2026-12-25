extends SceneTree
## Só os testes da A22.0 (conferência de origem), com as medidas.
##   godot --headless --path . --script testes/testar_origem.gd
## Com "-- arquivo.scn" confere um arquivo e diz se passa.

const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const Conferencia := preload("res://addons/fabrica_personagens/nucleo/conferencia_de_origem.gd")
const TestesOrigem := preload("res://testes/testes_origem.gd")


func _initialize() -> void:
	await process_frame
	var arquivos := OS.get_cmdline_user_args()
	if not arquivos.is_empty():
		var reprovados := 0
		for arquivo: String in arquivos:
			var r := Conferencia.new().conferir_arquivo(arquivo)
			reprovados += 0 if r.passa else 1
			var rosto := 0.0
			for m: Dictionary in r.medidas:
				rosto = maxf(rosto, m["valor"] if m["conta"] == "rosto" else 0.0)
			print("%s: %s (rosto sobre o do VRoid: %d%% dos pontos)" % [arquivo, r.texto(), roundi(rosto * 100.0)])
		quit(1 if reprovados > 0 else 0)
		return
	var t := TestesOrigem.new()
	t.rodar(Configuracao.carregar_bases())
	print("FOLGA das nossas (1 = barraria): ", t.folga)
	print("TEMPO: ", ", ".join(t.tempos))
	print("RESULTADO: %d verificações, %d falhas, %d de %d blocos" % [t.total, t.falhas, t.blocos, TestesOrigem.BLOCOS])
	quit(1 if t.falhas > 0 or t.blocos != TestesOrigem.BLOCOS else 0)
