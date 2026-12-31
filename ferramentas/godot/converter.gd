extends SceneTree
## Passa receitas antigas (base do VRoid) para a base própria, que é a que pode ir num jogo. Na pasta do projeto:
##
##   godot --headless --path . --script ferramentas/godot/converter.gd -- receitas            (só mostra o que mudaria)
##   godot --headless --path . --script ferramentas/godot/converter.gd -- receitas --gravar   (grava)
##
## Aceita arquivos .npc.json e pastas. Com --gravar, a receita como era fica em _antigas/, ao lado, e a nova entra no mesmo arquivo,
## com o mesmo id; as cidades em que o NPC mora são postas em dia. NPC já assado precisa ser assado de novo. Regras do que muda:
## nucleo/conversor_de_receita.gd.
##
## Código de saída: 0 = deu certo; 1 = alguma receita não foi convertida ou gravada; 2 = pedido errado.

const Conversor := preload("res://addons/fabrica_personagens/nucleo/conversor_de_receita.gd")
const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const ReceitaNpc := preload("res://addons/fabrica_personagens/nucleo/receita_npc.gd")


func _initialize() -> void:
	quit(_rodar(OS.get_cmdline_user_args()))


func _rodar(pedido: PackedStringArray) -> int:
	var receitas := PackedStringArray()
	var gravar := false
	for parte: String in pedido:
		if parte == "--gravar":
			gravar = true
		elif parte.begins_with("-"):
			return _pedido_errado("não conheço a opção %s" % parte)
		elif DirAccess.dir_exists_absolute(parte):
			receitas.append_array(_receitas_em(parte))
		elif FileAccess.file_exists(parte):
			receitas.append(parte)
		else:
			return _pedido_errado("não existe %s" % parte)
	if receitas.is_empty():
		return _pedido_errado("não achei nenhuma receita (.%s)" % ReceitaNpc.EXTENSAO)
	var conversor := Conversor.new()
	if not conversor.erro.is_empty():
		return _pedido_errado(conversor.erro)
	var feitas := 0
	var ja_eram := 0
	var falharam := 0
	for caminho: String in receitas:
		var lida := ReceitaNpc.de_texto(FileAccess.get_file_as_string(caminho))
		var receita: ReceitaNpc = lida["receita"]
		if receita != null and not conversor.e_antiga(receita) and not receita.base.is_empty():
			ja_eram += 1
			continue
		var problema: String = "não é uma receita de NPC: %s" % lida["erro"] if receita == null else _converter(conversor, receita, caminho, gravar)
		if problema.is_empty():
			feitas += 1
		else:
			falharam += 1
			print("NÃO CONVERTI: %s: %s" % [caminho, problema])
	print("RESULTADO: %d %s, %d que não precisavam, %d com problema" % [feitas, "convertidas" if gravar else "para converter", ja_eram, falharam])
	if feitas > 0:
		print("Agora confira a roupa: godot --path . --script ferramentas/godot/conferir.gd -- <receitas>" if gravar
			else "Nada foi gravado. Para gravar, repita com --gravar")
	return 0 if falharam == 0 else 1


## Devolve o problema, ou "".
func _converter(conversor: Conversor, receita: ReceitaNpc, caminho: String, gravar: bool) -> String:
	var r := conversor.converter(receita)
	if r.receita == null:
		return r.erro
	var copia := ""
	var cidades := {"cidades": PackedStringArray(), "erro": ""}
	if gravar:
		var gravada := Conversor.gravar(r.receita, caminho)
		if not gravada["erro"].is_empty():
			return gravada["erro"]
		copia = gravada["copia"]
		cidades = Conversor.atualizar_cidades(r.receita, Configuracao.pasta_cidades())
	var nome := str(receita.ficha.get("nome", ""))
	print("%s: %s" % ["CONVERTIDA" if gravar else "CONVERTERIA", caminho if nome.is_empty() else "%s (%s)" % [nome, caminho]])
	for aviso: String in r.avisos:
		print("  " + aviso)
	if gravar:
		print("  a de antes está em %s" % copia)
	if not cidades["cidades"].is_empty():
		print("  cidades postas em dia: %s" % ", ".join(cidades["cidades"]))
	return cidades["erro"]


## As receitas da pasta e das pastas dentro dela, menos as que começam com "_".
func _receitas_em(pasta: String) -> PackedStringArray:
	var lista := PackedStringArray()
	for arquivo: String in DirAccess.get_files_at(pasta):
		if arquivo.ends_with("." + ReceitaNpc.EXTENSAO):
			lista.append(pasta.path_join(arquivo))
	for sub: String in DirAccess.get_directories_at(pasta):
		if not sub.begins_with("_"):
			lista.append_array(_receitas_em(pasta.path_join(sub)))
	return lista


func _pedido_errado(motivo: String) -> int:
	print("PEDIDO ERRADO: %s" % motivo)
	print("Uso: godot --headless --path . --script ferramentas/godot/converter.gd -- receitas/ana.npc.json | receitas [--gravar]")
	return 2
