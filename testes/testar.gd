extends SceneTree
## Testes sem tela do núcleo do plugin.
##   godot --headless --path . --script testes/testar.gd
## Os de modelo precisam da pasta personagens/ e do importador; sem eles, são pulados.

const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const PerfilDeBase := preload("res://addons/fabrica_personagens/nucleo/perfil_de_base.gd")
const CatalogoPecas := preload("res://addons/fabrica_personagens/nucleo/catalogo_pecas.gd")
const ReceitaNpc := preload("res://addons/fabrica_personagens/nucleo/receita_npc.gd")
const CarregadorModelo := preload("res://addons/fabrica_personagens/nucleo/carregador_modelo.gd")
const Montador := preload("res://addons/fabrica_personagens/nucleo/montador.gd")
const Sorteador := preload("res://addons/fabrica_personagens/nucleo/sorteador.gd")
const PerfilDeSorteio := preload("res://addons/fabrica_personagens/nucleo/perfil_de_sorteio.gd")
const Dna := preload("res://addons/fabrica_personagens/nucleo/dna.gd")
const Colecao := preload("res://addons/fabrica_personagens/nucleo/colecao.gd")
const Painel := preload("res://addons/fabrica_personagens/painel/painel_personagens.gd")
const EstudioFotos := preload("res://addons/fabrica_personagens/painel/estudio_fotos.gd")
const Ficha := preload("res://addons/fabrica_personagens/nucleo/ficha.gd")
const Regiao := preload("res://addons/fabrica_personagens/nucleo/regiao.gd")
const Lote := preload("res://addons/fabrica_personagens/nucleo/lote.gd")

var _falhas := 0
var _total := 0
var _blocos_terminados := 0


func _initialize() -> void:
	# A aba do lote cede quadros enquanto gera, e em _initialize a árvore ainda não começou.
	await process_frame
	var bases := Configuracao.carregar_bases()
	_testar_receita()
	_testar_dna(bases)
	_testar_colecao()
	_testar_painel(bases)
	_testar_modo_conversa(bases)
	_testar_comandos(bases)
	_testar_fotos(bases)
	_testar_ficha(bases)
	_testar_lote(bases)
	await _testar_aba_lote(bases)
	for perfil: PerfilDeBase in bases:
		_testar_base(perfil)
		_testar_sorteio(perfil)
		_testar_perfis(perfil)
		_testar_cores(perfil)
		_testar_pele(perfil)
	# Um erro de script aborta a função sem derrubar o teste; aqui ele aparece.
	_ok(_blocos_terminados == 10 + 5 * bases.size(), "algum bloco de teste parou no meio")
	print("RESULTADO: %d verificações, %d falhas" % [_total, _falhas])
	quit(1 if _falhas > 0 else 0)


func _ok(condicao: bool, texto: String) -> void:
	_total += 1
	if not condicao:
		_falhas += 1
		print("FALHOU: ", texto)


func _testar_receita() -> void:
	var bases := Configuracao.carregar_bases()
	_ok(bases.size() == 2, "duas bases do VRoid")
	var perfil := bases[0]
	var r := ReceitaNpc.new()
	r.usar_base(perfil)
	r.semente = 4294967295
	r.vestir("cima", "cima_x", perfil)
	r.vestir("baixo", "baixo_x", perfil)
	r.vestir("calcado", "calcado_x", perfil)
	r.vestir("vestido", "vestido_x", perfil)
	_ok(r.pecas.keys() == ["calcado", "vestido"], "vestido tira cima e baixo: %s" % r.pecas)
	r.vestir("cima", "cima_x", perfil)
	_ok(not r.pecas.has("vestido"), "cima tira o vestido (conflito nos dois sentidos)")
	r.vestir("cima", "", perfil)
	_ok(not r.pecas.has("cima"), "id vazio tira a peça")
	r.cores["cabelo"] = Color("#a03010")
	r.formas["peso"] = 0.25
	r.ficha["nome"] = "Conceição"
	r.travas = ["cabelo"]
	r.desconhecidos = {"do_futuro": {"a": "b"}}
	var caminho := OS.get_temp_dir().path_join("fabrica_teste_%d/npc.npc.json" % OS.get_process_id())
	_ok(r.salvar(caminho) == OK, "salvar")
	_ok(r.salvar(caminho) == OK, "salvar por cima")
	var l: ReceitaNpc = ReceitaNpc.carregar(caminho)
	_ok(l != null and l.para_dicionario() == r.para_dicionario(), "salvar e carregar dá a mesma receita")
	_ok(l != null and l.avisos.is_empty(), "receita boa não gera aviso")
	_ok(not FileAccess.file_exists(caminho + ".novo"), "não sobra arquivo temporário")
	DirAccess.remove_absolute(caminho)
	DirAccess.remove_absolute(caminho.get_base_dir())
	_ok(ReceitaNpc.carregar(caminho) == null, "arquivo que não existe")
	var ruim: ReceitaNpc = ReceitaNpc.de_dicionario({
		"versao": 99, "base": 3, "pecas": ["x"], "cores": {"pele": "azul"}, "formas": {"peso": 7},
		"semente": "abc", "ficha": null,
	})
	_ok(ruim.avisos.size() == 6, "receita torta vira avisos, não erro: %s" % ruim.avisos)
	_ok(ruim.formas["peso"] == 1.0, "forma presa entre -1 e 1")
	_blocos_terminados += 1


## Não precisa das peças: o código só leva texto.
func _testar_dna(bases: Array[PerfilDeBase]) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var erradas: Array[String] = []
	var maior := 0
	for i: int in 400:
		var perfil := bases[i % bases.size()]
		var s := perfil.sexo
		var r := ReceitaNpc.new()
		r.usar_base(perfil)
		r.semente = rng.randi()
		r.perfil = ["", "guarda", "heroi"][i % 3]
		r.classe = "mago" if r.perfil == "heroi" else ""
		for encaixe: String in perfil.encaixes:
			if rng.randf() < 0.6:
				r.pecas[encaixe] = "%s_%s%02d" % [encaixe, s, rng.randi_range(0, 120)]
		for alvo: String in perfil.alvos_de_cor:
			if rng.randf() < 0.8:
				r.cores[alvo] = Color(rng.randf(), rng.randf(), rng.randf())
		if i % 4 == 0:
			r.ficha["nome"] = "Conceição d'Ávila"
		var codigo := Dna.codificar(r, bases)
		maior = maxi(maior, codigo.length())
		var lido: ReceitaNpc = Dna.decodificar(codigo, bases)["receita"]
		if lido == null or lido.para_dicionario() != r.para_dicionario() or not lido.avisos.is_empty():
			erradas.append("%s -> %s" % [r.para_dicionario(), lido.para_dicionario() if lido else null])
	_ok(erradas.is_empty(), "DNA ida e volta: %d problemas, ex.: %s" % [erradas.size(), erradas.slice(0, 2)])
	_ok(maior < 140, "o código é curto: o maior teve %d letras" % maior)

	# Tudo o que a receita pode ter fora do comum.
	var cheia := ReceitaNpc.new()
	cheia.usar_base(bases[0])
	cheia.tipo = "monstro"
	cheia.sexo = "m"
	cheia.estilo = "outro"
	cheia.regiao = "vale"
	cheia.pecas = {"cabelo": "cabelo_m07", "chapeu": "chapeu_azul", "cima": "cima_f1"}
	cheia.cores = {"pele": Color("#11223344"), "asa": Color("#abcdef"), "roupa": Color("#000000")}
	cheia.formas = {"peso": 0.1, "idade": -0.333}
	cheia.decalques = [{"tipo": "cicatriz", "onde": "rosto"}]
	cheia.animacoes = ["andar"]
	cheia.ficha = {"nome": "x".repeat(300), "profissao": "ferreiro", "frase": "Olá!"}
	cheia.desconhecidos = {"do_futuro": {"a": "b"}}
	cheia.travas = ["cabelo"]
	var lido: ReceitaNpc = Dna.decodificar(Dna.codificar(cheia, bases), bases)["receita"]
	var esperado := cheia.para_dicionario()
	esperado["travas"] = []
	_ok(lido != null and lido.para_dicionario() == esperado,
		"DNA leva tudo menos as travas: %s" % [lido.para_dicionario() if lido else null])

	var bom := Dna.codificar(cheia, bases)
	var partido := " " + bom.substr(0, 20) + "\r\n " + bom.substr(20) + "\n"
	_ok(Dna.decodificar(partido, bases)["receita"] != null, "aceita o código partido em linhas")
	var trocada := bom.substr(0, 30) + ("A" if bom[30] != "A" else "B") + bom.substr(31)
	for ruim: String in ["", "oi", "DNA1-", "DNA1-%%%", "DNA1-AAAA", bom.substr(0, bom.length() - 3), trocada, bom + "A"]:
		var r: Dictionary = Dna.decodificar(ruim, bases)
		_ok(r["receita"] == null and not r["erro"].is_empty(), "código ruim recusado: %s" % ruim.left(40))
	_blocos_terminados += 1


func _pasta_de_teste(nome: String) -> String:
	return OS.get_temp_dir().path_join("fabrica_teste_%d_%s" % [OS.get_process_id(), nome])


func _apagar_pasta(pasta: String) -> void:
	for arquivo: String in DirAccess.get_files_at(pasta):
		DirAccess.remove_absolute(pasta.path_join(arquivo))
	DirAccess.remove_absolute(pasta)


func _testar_colecao() -> void:
	var pasta := _pasta_de_teste("colecao")
	var c := Colecao.new(pasta.path_join("h.json"), 3)
	_ok(c.itens().is_empty() and c.erro.is_empty(), "sem arquivo, lista vazia")
	for dna: String in ["a", "a", "b", "c", "d"]:
		c.adicionar(dna, {"n": dna})
	var dnas := func() -> Array: return c.itens().map(func(i: Dictionary) -> String: return i["dna"])
	_ok(dnas.call() == ["d", "c", "b"], "mais novo primeiro, sem repetido seguido e com limite: %s" % [dnas.call()])
	c.adicionar("b", {"n": "b"})
	_ok(dnas.call() == ["b", "d", "c"], "o histórico aceita repetir mais tarde: %s" % [dnas.call()])
	c.adicionar("c", {"n": "c"}, true)
	_ok(dnas.call() == ["c", "b", "d"], "sem repetir, sobe para a frente: %s" % [dnas.call()])
	c.remover("b")
	_ok(dnas.call() == ["c", "d"] and c.tem("d") and not c.tem("b"), "remover e procurar")

	var arquivo := FileAccess.open(c.caminho, FileAccess.WRITE)
	arquivo.store_string("{ estragado")
	arquivo.close()
	c.adicionar("z", {})
	c.remover("c")
	_ok(not c.erro.is_empty() and FileAccess.get_file_as_string(c.caminho) == "{ estragado",
		"arquivo ilegível não é gravado por cima")
	_apagar_pasta(pasta)
	_blocos_terminados += 1


## A aba sem tela e sem desfazer (o do editor é conferido num editor de verdade). Grava só em pasta
## temporária, para não mexer no histórico nem nos favoritos do projeto.
func _testar_painel(bases: Array[PerfilDeBase]) -> void:
	if bases.any(func(p: PerfilDeBase) -> bool: return _catalogo_de(p) == null):
		_blocos_terminados += 1
		return
	var pasta := _pasta_de_teste("painel")
	var painel := Painel.new()
	painel.arquivo_historico = pasta.path_join("historico.json")
	painel.arquivo_favoritos = pasta.path_join("favoritos.json")
	root.add_child(painel)
	painel.ao_abrir()
	var npc := func() -> Dictionary: return painel.receita.para_dicionario()

	painel.escolher_perfil("guarda")
	painel.sortear_com(7)
	painel.sortear_com(7)
	_ok(painel._historico.itens().size() == 1, "o mesmo sorteio entra uma vez no histórico")
	painel.sortear_com(8)
	var oito: Dictionary = npc.call()
	var codigo := painel.codigo_dna()
	_ok(painel._historico.itens().size() == 2 and painel._lista_historico.item_count == 2, "histórico na lista")
	_ok(painel._campo_dna.text == codigo, "o campo mostra o DNA do NPC")
	painel.sortear_com(9)
	painel.carregar_dna(codigo)
	_ok(npc.call() == oito and painel.tem_mudancas(), "colar o DNA traz o mesmo NPC, ainda não salvo")
	painel.carregar_dna("DNA1-lixo")
	_ok(npc.call() == oito, "código ruim não mexe no NPC")

	painel.alternar_favorito()
	_ok(painel._lista_favoritos.item_count == 1 and painel._botao_favorito.text.begins_with("★"), "favoritar")
	painel.alternar_favorito()
	_ok(painel._lista_favoritos.item_count == 0 and painel._botao_favorito.text.begins_with("☆"), "tirar")
	painel.alternar_favorito()
	painel.sortear_com(10)
	painel._lista_favoritos.item_activated.emit(0)
	_ok(npc.call() == oito and painel._botao_favorito.text.begins_with("★"), "abrir um favorito")
	painel._lista_historico.item_activated.emit(0)
	_ok(painel.receita.semente == 10, "voltar a um sorteio pelo histórico")

	painel.fixar(0)
	var a: Dictionary = npc.call()
	painel.sortear_com(11)
	painel.comparar(true)
	_ok(painel.comparador.visible and not painel.previa.visible, "comparação no lugar da prévia")
	_ok(painel._na_comparacao[0] == a and painel._na_comparacao[1] == npc.call(), "A fixado, B na edição")
	painel.sortear_com(12)
	_ok(painel._na_comparacao[0] == a and painel._na_comparacao[1] == npc.call(), "B acompanha a edição")
	painel.pintar("roupa", Color("123456"))
	_ok(painel._na_comparacao[1] == npc.call(), "B acompanha a cor")
	painel.fixar(1)
	var b: Dictionary = npc.call()
	painel.sortear_com(13)
	_ok(painel._na_comparacao[1] == b, "B fixado não muda")
	for tela: Node in painel.comparador.previas:
		_ok(tela.personagem() != null, "os dois lados têm personagem")
	painel.usar_lado(0)
	_ok(npc.call() == a and painel.previa.visible and not painel._botao_comparar.button_pressed, "usar o A")

	var guardado: Dictionary = npc.call()
	painel.nova_receita(bases[1])
	_ok(painel.receita.perfil == "guarda" and painel.receita.base == bases[1].id, "o perfil continua na base nova")
	painel.sortear_com(14)
	painel.comparar(true)
	_ok(painel.comparador.previas[1].personagem() != null, "comparar entre bases diferentes")
	painel.usar_lado(0)
	_ok(npc.call() == guardado, "usar um NPC da outra base")

	# Ficha e região na aba.
	painel.nova_receita(bases[0])
	painel.escolher_regiao("litoral")
	painel.sortear_com(31)
	var sorteado: Dictionary = npc.call()
	_ok(sorteado["regiao"] == "litoral" and not sorteado["ficha"]["nome"].is_empty()
		and painel._campo_nome.text == sorteado["ficha"]["nome"]
		and painel._linhas_ficha["frase"]["texto"].text == sorteado["ficha"]["frase"], "ficha sorteada nos campos")
	painel.escrever_ficha("nome", "Ana")
	_ok(painel.receita.travado("ficha:nome") and painel._linhas_ficha["nome"]["trava"].button_pressed,
		"escrever trava o campo")
	painel.sortear_com(32)
	_ok(painel.receita.ficha["nome"] == "Ana" and painel.receita.ficha["frase"] != "", "o sorteio não apaga o escrito")
	painel.escrever_ficha("nome", "")
	_ok(not painel.receita.travado("ficha:nome"), "apagar destrava")
	painel.preencher_ficha()
	_ok(painel.receita.ficha["nome"] == Sorteador.sortear(painel.receita, 32, painel._catalogo).ficha["nome"],
		"preencher usa a semente do NPC")
	painel.nova_receita(bases[1])
	_ok(painel.receita.regiao == "litoral" and painel.receita.ficha["nome"].is_empty(), "a região continua, a ficha não")

	painel.free()
	_apagar_pasta(pasta)
	_blocos_terminados += 1


func _escrever(caminho: String, texto: String) -> void:
	var arquivo := FileAccess.open(caminho, FileAccess.WRITE)
	arquivo.store_string(texto)
	arquivo.close()


## O arquivo da receita muda por fora e a aba acompanha, sem perder o que não foi salvo.
func _testar_modo_conversa(bases: Array[PerfilDeBase]) -> void:
	var quebrada := ReceitaNpc.de_texto('{ "base": "vroid_fem')
	_ok(quebrada["receita"] == null and quebrada["erro"].begins_with("linha"), "JSON pela metade tem erro com linha")
	_ok(ReceitaNpc.de_texto("")["receita"] == null and ReceitaNpc.de_texto("[1]")["receita"] == null,
		"arquivo vazio ou que não é receita")
	if bases.any(func(p: PerfilDeBase) -> bool: return _catalogo_de(p) == null):
		_blocos_terminados += 1
		return
	var pasta := _pasta_de_teste("conversa")
	DirAccess.make_dir_recursive_absolute(pasta)
	var painel := Painel.new()
	painel.arquivo_historico = pasta.path_join("historico.json")
	painel.arquivo_favoritos = pasta.path_join("favoritos.json")
	root.add_child(painel)
	painel.ao_abrir()
	var npc := func() -> Dictionary: return painel.receita.para_dicionario()
	var caminho := pasta.path_join("ana.npc.json")
	painel.sortear_com(21)
	painel.salvar_receita(caminho)
	painel.verificar_arquivo()
	_ok(not painel.tem_mudancas() and not painel._aviso_arquivo.visible, "salvar não conta como mudança de fora")
	_ok(painel._rotulo_arquivo.text == "Arquivo: ana.npc.json", "o rótulo diz o arquivo")

	# Sem mudança pendente, recarrega direto.
	var mudada: Dictionary = npc.call()
	mudada["cores"]["cabelo"] = "#336699"
	mudada["ficha"]["nome"] = "Ana"
	_escrever(caminho, JSON.stringify(mudada))
	painel.verificar_arquivo()
	_ok(painel.receita.cores["cabelo"] == Color("#336699") and painel._campo_nome.text == "Ana", "recarregou")
	_ok(not painel.tem_mudancas() and painel._situacao.text.begins_with("Recarreguei"), "e conta como salvo")
	_ok(painel.previa.personagem() != null, "com personagem na prévia")

	# Peça trocada no arquivo remonta o personagem.
	var antes_do_personagem: Node3D = painel.previa.personagem()
	var outra_peca: Dictionary = npc.call()
	outra_peca["pecas"]["cabelo"] = "cabelo_%s03" % bases[0].sexo
	if outra_peca["pecas"] == npc.call()["pecas"]:
		outra_peca["pecas"]["cabelo"] = "cabelo_%s04" % bases[0].sexo
	_escrever(caminho, JSON.stringify(outra_peca))
	painel.verificar_arquivo()
	_ok(npc.call()["pecas"] == outra_peca["pecas"] and painel.previa.personagem() != antes_do_personagem,
		"peça nova na prévia")

	# Arquivo quebrado mantém o NPC.
	var boa: Dictionary = npc.call()
	for ruim: String in ['{ "base": "vroid_fem', "", "[]", JSON.stringify({"base": "nao_existe"}),
			JSON.stringify(boa).left(40)]:
		_escrever(caminho, ruim)
		painel.verificar_arquivo()
		_ok(npc.call() == boa and "Mantive o NPC atual" in painel._situacao.text, "mantém com: " + ruim.left(30))
	_escrever(caminho, JSON.stringify(boa))
	painel.verificar_arquivo()
	_ok(npc.call() == boa and "igual" in painel._situacao.text, "arquivo consertado")
	DirAccess.remove_absolute(caminho)
	painel.verificar_arquivo()
	_ok(npc.call() == boa, "arquivo apagado não mexe no NPC")

	# Com mudança não salva: avisa e não troca.
	painel.salvar_receita(caminho)
	painel.pintar("roupa", Color("#111111"))
	var meu: Dictionary = npc.call()
	var deles: Dictionary = boa.duplicate(true)
	deles["cores"]["cabelo"] = "#ff0000"
	_escrever(caminho, JSON.stringify(deles))
	painel.verificar_arquivo()
	_ok(npc.call() == meu and painel._aviso_arquivo.visible, "avisa antes de perder o trabalho")
	painel.ficar_com_o_meu()
	painel.verificar_arquivo()
	_ok(npc.call() == meu and not painel._aviso_arquivo.visible and painel.tem_mudancas(),
		"ficar com o meu: não pergunta de novo e segue não salvo")
	deles["cores"]["cabelo"] = "#00ff00"
	_escrever(caminho, JSON.stringify(deles))
	painel.verificar_arquivo()
	_ok(painel._aviso_arquivo.visible, "mudança nova pergunta de novo")
	painel.carregar_do_arquivo()
	_ok(painel.receita.cores["cabelo"] == Color("#00ff00") and not painel.tem_mudancas()
		and not painel._aviso_arquivo.visible, "carregar o arquivo")

	# O arquivo ficou igual à tela: nada a perguntar.
	painel.pintar("roupa", Color("#222222"))
	_escrever(caminho, JSON.stringify(npc.call()))
	painel.verificar_arquivo()
	_ok(not painel._aviso_arquivo.visible and not painel.tem_mudancas(), "igual à tela já conta como salvo")

	# Salvar por cima fecha o aviso; NPC novo não segue o arquivo antigo.
	painel.pintar("roupa", Color("#333333"))
	_escrever(caminho, JSON.stringify(boa))
	painel.verificar_arquivo()
	painel.salvar_receita(caminho)
	_ok(not painel._aviso_arquivo.visible and not painel.tem_mudancas(), "salvar resolve o aviso")
	painel.nova_receita(bases[0])
	var nova: Dictionary = npc.call()
	_escrever(caminho, JSON.stringify(boa))
	painel.verificar_arquivo()
	_ok(npc.call() == nova and not painel._rotulo_arquivo.visible, "NPC novo sem arquivo")
	painel.abrir_receita(caminho)
	_ok(npc.call() == boa and not painel.tem_mudancas(), "abrir o arquivo")

	painel.free()
	_apagar_pasta(pasta)
	_blocos_terminados += 1


## Os pedidos de docs/COMANDOS_RECEITA.md: o arquivo muda, continua válido e a prévia aceita sem avisos.
## Em cada pedido, null apaga o campo.
func _testar_comandos(bases: Array[PerfilDeBase]) -> void:
	if bases.any(func(p: PerfilDeBase) -> bool: return _catalogo_de(p) == null):
		_blocos_terminados += 1
		return
	var pasta := _pasta_de_teste("comandos")
	DirAccess.make_dir_recursive_absolute(pasta)
	var painel := Painel.new()
	painel.arquivo_historico = pasta.path_join("historico.json")
	painel.arquivo_favoritos = pasta.path_join("favoritos.json")
	root.add_child(painel)
	painel.ao_abrir()
	var ana := {"versao": 1, "tipo": "personagem", "fonte": "vroid", "estilo": "anime", "base": "vroid_feminino",
		"sexo": "f", "perfil": "campones",
		"pecas": {"cabelo": "cabelo_f06", "cima": "cima_f04", "baixo": "baixo_f02", "calcado": "calcado_f01"},
		"cores": {"pele": "#f2d5c0", "cabelo": "#6b4633", "sobrancelha": "#6b4633", "roupa": "#d2ab85"},
		"ficha": {"nome": "Ana"}}
	var pedidos: Array[Dictionary] = [
		{"pedido": "cabelo mais claro", "cores": {"cabelo": "#93603c", "sobrancelha": "#93603c"}},
		{"pedido": "olhos verdes e pele mais morena", "cores": {"olhos": "#5f9457", "pele": "#d6a47f"}},
		{"pedido": "troca a bota", "pecas": {"calcado": "calcado_f02"}},
		{"pedido": "cabelo comprido", "pecas": {"cabelo": "cabelo_f05"}},
		{"pedido": "roupa azul", "cores": {"roupa": "#8fa6cc"}},
		{"pedido": "volta a cor original da roupa", "cores": {"roupa": null}},
		{"pedido": "põe um vestido", "pecas": {"vestido": "vestido_f01", "cima": null, "baixo": null}},
		{"pedido": "deixa mais nobre", "campos": {"perfil": "nobre"}, "cores": {"roupa": "#b09cc2"},
			"pecas": {"vestido": "vestido_f04", "calcado": "calcado_f04"}},
		{"pedido": "cara de guerreira", "campos": {"perfil": "heroi", "classe": "guerreiro"},
			"pecas": {"conjunto": "conjunto_f01", "vestido": null, "calcado": null}},
		{"pedido": "tira o cabelo", "pecas": {"cabelo": null}},
		{"pedido": "nome, profissão e não mexe mais na roupa", "ficha": {"nome": "Bia", "profissao": "guarda"},
			"campos": {"travas": ["conjunto", "cor:roupa"]}},
		{"pedido": "faz uma versão homem", "campos": {"base": "vroid_masculino", "sexo": "m", "travas": []},
			"pecas": {"cabelo": "cabelo_m03", "conjunto": "conjunto_m01"}},
	]
	var caminho := pasta.path_join("ana.npc.json")
	_escrever(caminho, JSON.stringify(ana, "\t", false))
	painel.abrir_receita(caminho)
	for pedido: Dictionary in pedidos:
		var nome: String = pedido["pedido"]
		ana.merge(pedido.get("campos", {}), true)
		for campo: String in ["pecas", "cores", "ficha"]:
			for chave: String in pedido.get(campo, {}):
				if pedido[campo][chave] == null:
					ana[campo].erase(chave)
				else:
					ana[campo][chave] = pedido[campo][chave]
		_escrever(caminho, JSON.stringify(ana, "\t", false))
		painel.verificar_arquivo()
		_conferir_na_aba(painel, ana, nome)
		_ok(painel._situacao.text.begins_with("Recarreguei") and not painel.tem_mudancas(),
			"\"%s\": recarregou (%s)" % [nome, painel._situacao.text])

	# "faz 5 variações": arquivos novos, todos diferentes, e o original fica igual.
	var original := FileAccess.get_file_as_string(caminho)
	var vistas := {}
	for i: int in 5:
		var v: Dictionary = ana.duplicate(true)
		v["pecas"]["cabelo"] = "cabelo_m%02d" % [2, 3, 4, 5, 7][i]
		v["cores"]["cabelo"] = ["#221c1b", "#3d2a22", "#a8452a", "#d9b36c", "#aaa6a5"][i]
		v["cores"]["sobrancelha"] = v["cores"]["cabelo"]
		var arquivo := pasta.path_join("ana_v%d.npc.json" % (i + 1))
		_escrever(arquivo, JSON.stringify(v, "\t", false))
		painel.abrir_receita(arquivo)
		_conferir_na_aba(painel, v, "variação %d" % (i + 1))
		vistas[str(painel.receita.para_dicionario())] = true
	_ok(vistas.size() == 5 and FileAccess.get_file_as_string(caminho) == original, "5 variações, original intacto")

	painel.free()
	_apagar_pasta(pasta)
	_blocos_terminados += 1


func _conferir_na_aba(painel: Painel, esperada: Dictionary, nome: String) -> void:
	var tem: Dictionary = painel.receita.para_dicionario()
	for campo: String in ["base", "sexo", "perfil", "pecas", "cores"]:
		_ok(tem[campo] == esperada[campo], "\"%s\": %s ficou %s" % [nome, campo, tem[campo]])
	_ok(tem["ficha"]["nome"] == esperada["ficha"]["nome"], "\"%s\": ficha" % nome)
	var avisos: PackedStringArray = painel.receita.avisos + painel._montadores[tem["base"]].avisos
	_ok(avisos.is_empty() and painel.previa.personagem() != null, "\"%s\": prévia com avisos %s" % [nome, avisos])


## Sem tela só se testa a montagem da folha; as fotos são conferidas num editor de verdade.
func _testar_fotos(bases: Array[PerfilDeBase]) -> void:
	var fotos: Array[Image] = []
	for i: int in 20:
		var foto := Image.create_empty(EstudioFotos.CELULA.x, EstudioFotos.CELULA.y, false, Image.FORMAT_RGB8)
		foto.fill(Color(i / 20.0, 0.0, 0.0))
		fotos.append(foto)
	var folha := EstudioFotos.juntar(fotos)
	_ok(folha.get_size() == Vector2i(1800, 2560), "folha de 20 em 5 x 4: %s" % folha.get_size())
	_ok(folha.get_pixel(1799, 2559).is_equal_approx(fotos[19].get_pixel(0, 0)), "a última foto no canto")
	_ok(Configuracao.pasta_fotos() == "res://fotos_npcs", "pasta padrão das fotos")
	_blocos_terminados += 1


## Ficha sorteada e regiões. As amostras de DNA são de antes de existirem: têm de abrir iguais.
func _testar_ficha(bases: Array[PerfilDeBase]) -> void:
	var antigos: Array[Dictionary] = [
		{"codigo": "DNA1-AQ52cm9pZF9mZW1pbmlubwAAAAAAAAtDb25jZWnDp8OjbwQADQMCBAYFAh9fPSvZs2yKWjTZs2zv4sZfAQ",
			"pecas": {"baixo": "baixo_f06", "cabelo": "cabelo_f13", "calcado": "calcado_f02", "cima": "cima_f02"},
			"cores": {"cabelo": "#d9b36c", "olhos": "#8a5a34", "pele": "#5f3d2b", "roupa": "#efe2c6", "sobrancelha": "#d9b36c"}},
		{"codigo": "DNA1-AQ92cm9pZF9tYXNjdWxpbm8AAAAAAAALQ29uY2Vpw6fDo28EAAQDCAQDBQMfXz0r2bNsilo02bNs7-LGGPM",
			"pecas": {"baixo": "baixo_m03", "cabelo": "cabelo_m04", "calcado": "calcado_m03", "cima": "cima_m08"},
			"cores": {"cabelo": "#d9b36c", "olhos": "#8a5a34", "pele": "#5f3d2b", "roupa": "#efe2c6", "sobrancelha": "#d9b36c"}}]
	for amostra: Dictionary in antigos:
		var lido: ReceitaNpc = Dna.decodificar(amostra["codigo"], bases)["receita"]
		_ok(lido != null and lido.para_dicionario()["pecas"] == amostra["pecas"]
			and lido.para_dicionario()["cores"] == amostra["cores"] and lido.ficha["nome"] == "Conceição"
			and lido.ficha["profissao"].is_empty(), "DNA antigo abre igual")

	var banco := Configuracao.carregar_banco_de_ficha()
	var perfis := Configuracao.carregar_perfis_de_sorteio()
	var regioes := Configuracao.carregar_regioes()
	_ok(regioes.map(func(r: Regiao) -> String: return r.id) == ["floresta", "litoral", "montanha"], "três regiões")
	for lista: PackedStringArray in [banco.nomes_f, banco.nomes_m]:
		var unicos := {}
		for nome: String in lista:
			unicos[nome] = true
		_ok(lista.size() >= 80 and unicos.size() == lista.size(), "nomes sem repetido: %d" % lista.size())
	for perfil_npc: PerfilDeSorteio in perfis:
		_ok(perfil_npc.profissoes_f.size() >= 7 and perfil_npc.profissoes_m.size() >= 7
			and perfil_npc.frases.size() >= 10, "%s tem profissões e frases próprias" % perfil_npc.nome)
	if bases.any(func(p: PerfilDeBase) -> bool: return _catalogo_de(p) == null):
		_blocos_terminados += 1
		return

	for perfil: PerfilDeBase in bases:
		var catalogo := _catalogo_de(perfil)
		var vazia := ReceitaNpc.new()
		vazia.usar_base(perfil)
		var todos: Array = [null]
		todos.append_array(perfis)
		var erradas: Array[String] = []
		var nomes := {}
		for perfil_npc: PerfilDeSorteio in todos:
			for semente: int in 60:
				var r: ReceitaNpc = Sorteador.sortear(vazia, semente, catalogo, perfil_npc)
				nomes[r.ficha["nome"]] = true
				for campo: String in Ficha.CAMPOS:
					if not Ficha.opcoes(campo, perfil.sexo, perfil_npc, banco).has(r.ficha[campo]):
						erradas.append("%s fora da lista: %s" % [campo, r.ficha])
				if r.ficha != Sorteador.sortear(vazia, semente, catalogo, perfil_npc).ficha:
					erradas.append("a ficha não repete")
				for regiao: Regiao in regioes:
					var na_regiao: ReceitaNpc = Sorteador.sortear(vazia, semente, catalogo, perfil_npc, regiao)
					if na_regiao.pecas != r.pecas or na_regiao.ficha != r.ficha:
						erradas.append("a região mexeu em peça ou ficha")
					for alvo: String in perfil.alvos_de_cor:
						if alvo == "sobrancelha":
							continue
						if regiao.paletas.has(alvo):
							if not regiao.paletas[alvo].has(na_regiao.cores[alvo]):
								erradas.append("cor de %s fora da região %s" % [alvo, regiao.id])
						elif na_regiao.cores[alvo] != r.cores[alvo]:
							erradas.append("a região %s não define %s e ele mudou" % [regiao.id, alvo])
					if na_regiao.cores["sobrancelha"] != na_regiao.cores["cabelo"]:
						erradas.append("sobrancelha na região")
		_ok(erradas.is_empty(), "%s: ficha e região, %d problemas, ex.: %s" % [perfil.id, erradas.size(),
			erradas.slice(0, 3)])
		_ok(nomes.size() > 35, "%s: os nomes variam: %d" % [perfil.id, nomes.size()])

		# Cada campo travado fica; os outros saem como sairiam sem a trava.
		for campo: String in Ficha.CAMPOS:
			var antes: ReceitaNpc = ReceitaNpc.de_dicionario(vazia.para_dicionario())
			antes.ficha[campo] = "escrito à mão"
			antes.travar(ReceitaNpc.trava_de_ficha(campo), true)
			var livre: ReceitaNpc = Sorteador.sortear(vazia, 77, catalogo, perfis[0])
			var travada: ReceitaNpc = Sorteador.sortear(antes, 77, catalogo, perfis[0])
			var esperada := livre.ficha.duplicate()
			esperada[campo] = "escrito à mão"
			_ok(travada.ficha == esperada and travada.pecas == livre.pecas, "%s travado: %s" % [campo, travada.ficha])
	_blocos_terminados += 1


## O núcleo do lote, sem aba: repetição pela semente, sem repetidos, travas, variações e gravação.
func _testar_lote(bases: Array[PerfilDeBase]) -> void:
	if bases.any(func(p: PerfilDeBase) -> bool: return _catalogo_de(p) == null):
		_blocos_terminados += 1
		return
	var dados := func(lista: Array[ReceitaNpc]) -> Array:
		return lista.map(func(r: ReceitaNpc) -> Dictionary: return r.para_dicionario())
	var pedido := {"quantidade": 100, "semente": 5, "perfil": "campones", "regiao": "floresta"}
	var inicio := Time.get_ticks_usec()
	var lote := Lote.new()
	var cem := lote.gerar(pedido)
	print("Lote de 100 receitas, sem aba: %.0f ms" % ((Time.get_ticks_usec() - inicio) / 1000.0))
	var assinaturas := {}
	var nomes := {}
	var erradas: Array[String] = []
	var montadores := {}
	for base: PerfilDeBase in bases:
		montadores[base.id] = Montador.new(_catalogo_de(base))
	for i: int in cem.size():
		var r := cem[i]
		assinaturas[Lote.assinatura(r)] = true
		nomes[r.sexo + r.ficha["nome"]] = true
		if r.sexo != ["f", "m"][i % 2] or r.perfil != "campones" or r.regiao != "floresta":
			erradas.append("sexo, perfil ou região no %d" % i)
		var base: PerfilDeBase = bases.filter(func(b: PerfilDeBase) -> bool: return b.id == r.base)[0]
		var vazia := ReceitaNpc.new()
		vazia.usar_base(base)
		vazia.perfil = r.perfil
		vazia.regiao = r.regiao
		var de_novo: ReceitaNpc = Sorteador.sortear(vazia, r.semente, _catalogo_de(base),
			lote.perfil_de_sorteio("campones", ""), lote.regiao_de("floresta"))
		if de_novo.para_dicionario() != r.para_dicionario():
			erradas.append("a semente do %d não recria o NPC" % i)
		if i < 12:
			var npc: Node3D = montadores[r.base].montar(r)
			if npc == null or not montadores[r.base].avisos.is_empty():
				erradas.append("montar o %d: %s" % [i, montadores[r.base].avisos])
			if npc != null:
				npc.free()
	_ok(cem.size() == 100 and erradas.is_empty(), "lote de 100: %d feitos, %s" % [cem.size(), erradas.slice(0, 3)])
	_ok(assinaturas.size() == 100, "sem repetidos: %d" % assinaturas.size())
	_ok(nomes.size() == 100, "sem nome repetido: %d" % nomes.size())
	_ok(dados.call(Lote.new().gerar(pedido)) == dados.call(cem), "a mesma semente repete o lote")
	var dez := pedido.duplicate()
	dez["quantidade"] = 10
	_ok(dados.call(Lote.new().gerar(dez)) == dados.call(cem).slice(0, 10), "10 são os primeiros de 100")
	var outro := pedido.duplicate()
	outro["semente"] = 6
	_ok(dados.call(Lote.new().gerar(outro)) != dados.call(cem), "outra semente, outro lote")
	_ok(lote.gerar(dez).all(func(r: ReceitaNpc) -> bool: return not assinaturas.has(Lote.assinatura(r))),
		"o mesmo objeto não repete entre pedidos")
	for ruim: Dictionary in [{"perfil": "pirata"}, {"regiao": "lua"}, {"sexo": "x"}]:
		var q := Lote.new()
		ruim["quantidade"] = 3
		_ok(q.gerar(ruim).is_empty() and not q.erro.is_empty(), "pedido errado: %s" % q.erro)
	_ok(Lote.new().gerar({"quantidade": 30}).size() == 30, "só a quantidade já serve")

	# Travas do modelo: peça só na mesma base, cor nas duas, nome nunca.
	var s := bases[0].sexo
	var modelo: ReceitaNpc = ReceitaNpc.de_dicionario({"base": bases[0].id, "sexo": s,
		"pecas": {"cabelo": "cabelo_%s05" % s}, "cores": {"roupa": "#123456"},
		"ficha": {"nome": "Ana", "profissao": "padeira"},
		"travas": ["cabelo", "cor:roupa", "ficha:nome", "ficha:profissao"]})
	var travados := Lote.new().gerar({"quantidade": 30, "semente": 1, "modelo": modelo})
	var respeita := func(r: ReceitaNpc) -> bool:
		var cabelo: bool = r.base != bases[0].id or r.pecas["cabelo"] == "cabelo_%s05" % s
		return cabelo and r.cores["roupa"] == Color("#123456") and r.ficha["profissao"] == "padeira"
	_ok(travados.size() == 30 and travados.all(respeita), "travas do modelo no lote")
	_ok(travados.any(func(r: ReceitaNpc) -> bool: return r.ficha["nome"] != "Ana"), "o nome travado não se copia")

	# Tudo travado: só há um NPC diferente, e o lote para em vez de repetir.
	var tudo: ReceitaNpc = Sorteador.sortear(modelo, 3, _catalogo_de(bases[0]))
	for encaixe: String in bases[0].encaixes:
		tudo.travar(encaixe, true)
	for alvo: String in bases[0].alvos_de_cor:
		tudo.travar(ReceitaNpc.trava_de_cor(alvo), true)
	_ok(Lote.new().gerar({"quantidade": 10, "sexo": s, "modelo": tudo}).size() == 1, "lote esgotado para")

	# Variações vizinhas.
	for original: ReceitaNpc in [cem[0], cem[1], Sorteador.sortear(modelo, 9, _catalogo_de(bases[0]))]:
		var v := Lote.new()
		_ok(v.iniciar_variacoes(original, 12, 4), "variações: " + v.erro)
		var lista: Array[ReceitaNpc] = []
		var proxima := v.proximo()
		while proxima != null:
			lista.append(proxima)
			proxima = v.proximo()
		var vistas := {Lote.assinatura(original): true}
		var ruins: Array[String] = []
		var antes := original.para_dicionario()
		for r: ReceitaNpc in lista:
			var depois := r.para_dicionario()
			vistas[Lote.assinatura(r)] = true
			var mudou := 0
			for encaixe: String in bases[0].encaixes:
				mudou += int(r.pecas.get(encaixe) != original.pecas.get(encaixe))
			for alvo: String in ["cabelo", "roupa"]:
				mudou += int(depois["cores"].get(alvo) != antes["cores"].get(alvo))
			if mudou < 1 or mudou > 2:
				ruins.append("mudou %d coisas" % mudou)
			if r.base != original.base or r.ficha != original.ficha or depois["cores"].get("pele") != antes["cores"].get("pele") \
					or depois["cores"].get("olhos") != antes["cores"].get("olhos") or r.pecas.size() != original.pecas.size():
				ruins.append("mudou o que não devia")
			for chave: String in original.travas:
				var alvo := chave.trim_prefix("cor:")
				if chave.begins_with("cor:") and depois["cores"].get(alvo) != antes["cores"].get(alvo):
					ruins.append("cor travada " + alvo)
				elif not chave.contains(":") and r.pecas.get(chave) != original.pecas.get(chave):
					ruins.append("peça travada " + chave)
			var montador: Montador = montadores[r.base]
			var npc: Node3D = montador.montar(r)
			if npc == null or not montador.avisos.is_empty():
				ruins.append("aviso %s" % montador.avisos)
			if npc != null:
				npc.free()
		_ok(lista.size() == 12 and vistas.size() == 13, "12 variações diferentes: %d" % lista.size())
		_ok(ruins.is_empty(), "variações: %s" % [ruins.slice(0, 3)])
		var w := Lote.new()
		w.iniciar_variacoes(original, 12, 4)
		var repetidas: Array[ReceitaNpc] = []
		for i: int in 12:
			repetidas.append(w.proximo())
		_ok(dados.call(repetidas) == dados.call(lista), "variações repetem com a semente")
	var presa := Lote.new()
	_ok(not presa.iniciar_variacoes(tudo, 5, 1) and not presa.erro.is_empty() and presa.proximo() == null,
		"tudo travado não varia")

	# Gravar sem passar por cima.
	var pasta := _pasta_de_teste("lote")
	DirAccess.make_dir_recursive_absolute(pasta)
	var tres: Array[ReceitaNpc] = [cem[0], cem[0], cem[2]]
	tres[2] = ReceitaNpc.de_dicionario(cem[2].para_dicionario())
	tres[2].ficha["nome"] = ""
	var gravado := Lote.salvar(tres, pasta)
	var caminhos: PackedStringArray = gravado["caminhos"]
	_ok(gravado["erro"].is_empty() and caminhos.size() == 3 and caminhos[0] != caminhos[1]
		and caminhos[1].ends_with("_2.npc.json") and caminhos[2].get_file().begins_with("campones_"),
		"nomes de arquivo: %s" % [caminhos])
	for i: int in caminhos.size():
		var lida: ReceitaNpc = ReceitaNpc.carregar(caminhos[i])
		_ok(lida != null and lida.para_dicionario() == tres[i].para_dicionario(), "a receita salva abre igual")
	_apagar_pasta(pasta)

	# Filtros.
	var um := cem[0].para_dicionario()
	_ok(Lote.passa(um, {}) and Lote.passa(um, {"sexo": "f", "cabelo": um["pecas"]["cabelo"],
		"traje": Lote.traje(um["pecas"]), "texto": um["ficha"]["nome"].to_upper()}), "filtro que serve")
	for fora: Dictionary in [{"sexo": "m"}, {"cabelo": "cabelo_x"}, {"traje": "outro"}, {"texto": "zzz"}]:
		_ok(not Lote.passa(um, fora), "filtro que não serve: %s" % fora)
	_blocos_terminados += 1


## A aba do lote sem tela: tudo menos as miniaturas, que são conferidas num editor de verdade.
func _testar_aba_lote(bases: Array[PerfilDeBase]) -> void:
	if bases.any(func(p: PerfilDeBase) -> bool: return _catalogo_de(p) == null):
		_blocos_terminados += 1
		return
	var pasta := _pasta_de_teste("aba_lote")
	var painel := Painel.new()
	painel.arquivo_historico = pasta.path_join("historico.json")
	painel.arquivo_favoritos = pasta.path_join("favoritos.json")
	root.add_child(painel)
	painel.ao_abrir()
	var aba := painel.lote
	aba.pasta_receitas = pasta.path_join("receitas")
	aba._quantidade.value = 12
	aba._semente.text = "7"
	aba._perfil.select(4)  # Guarda, o quarto perfil.
	var quadros := [0]
	var contar := func() -> void: quadros[0] += 1
	process_frame.connect(contar)
	aba.gerar()
	_ok(aba.gerando() and aba._botao_gerar.disabled and aba._andamento.visible, "o lote começa sem travar")
	await aba.terminou
	process_frame.disconnect(contar)
	_ok(aba.itens().size() == 12 and aba._lista.item_count == 12 and not aba.gerando(), "12 na lista")
	_ok(quadros[0] >= 12, "cedeu um quadro por NPC ou mais: %d" % quadros[0])
	var primeiro: ReceitaNpc = aba.itens()[0]["receita"]
	_ok(primeiro.perfil == "guarda", "o perfil escolhido na aba: " + primeiro.perfil)

	aba._filtro_sexo.select(1)
	aba._filtro_sexo.item_selected.emit(1)
	_ok(aba._lista.item_count == 6, "filtro por sexo: %d" % aba._lista.item_count)
	aba._filtro_sexo.select(0)
	aba._filtro_texto.text = primeiro.ficha["nome"]
	aba._filtro_texto.text_changed.emit(aba._filtro_texto.text)
	_ok(aba._lista.item_count >= 1 and aba._lista.item_count < 12, "busca por nome")
	aba._filtro_texto.text = ""
	aba._filtro_texto.text_changed.emit("")

	aba._lista.item_clicked.emit(0, Vector2.ZERO, MOUSE_BUTTON_LEFT)
	aba.marcar(1, true)
	aba.marcar(2, true)
	aba._lista.item_clicked.emit(2, Vector2.ZERO, MOUSE_BUTTON_LEFT)
	aba._so_marcados.button_pressed = true
	_ok(aba._lista.item_count == 2 and aba._situacao.text.ends_with("marcados: 2."), "só os marcados")
	aba._so_marcados.button_pressed = false
	var caminhos := aba.salvar_marcados()
	_ok(caminhos.size() == 2 and aba.salvar_marcados().is_empty(), "salva os marcados uma vez só")
	_ok(aba._lista.get_item_text(0).begins_with("✔"), "o salvo aparece na lista")
	_ok(ReceitaNpc.carregar(caminhos[0]).para_dicionario() == primeiro.para_dicionario(), "a receita salva")

	aba.abrir(0)
	_ok(painel.receita.para_dicionario() == primeiro.para_dicionario() and not painel.tem_mudancas()
		and painel._abas_direita.current_tab == 0 and painel.previa.personagem() != null, "abrir um salvo")
	aba.abrir(3)
	_ok(painel.receita.para_dicionario() == aba.itens()[3]["receita"].para_dicionario() and painel.tem_mudancas(),
		"abrir um ainda não salvo")
	aba.abrir(1)
	_ok(painel.receita.para_dicionario() == aba.itens()[1]["receita"].para_dicionario()
		and not painel._dialogo_descartar.visible, "abrir um salvo por cima de um não salvo, sem perguntar")

	aba._quantidade.value = 5
	aba.variar()
	await aba.terminou
	_ok(aba.itens().size() == 5 and aba.itens().all(func(i: Dictionary) -> bool:
		return i["receita"].ficha == painel.receita.ficha and i["receita"].base == painel.receita.base),
		"variações do NPC da tela: %s" % aba._situacao.text)

	aba.marcar(0, true)
	aba.gerar()
	_ok(not aba.gerando() and aba._dialogo.visible and aba.itens().size() == 5, "marcado sem salvar: pergunta")
	aba._dialogo.hide()
	aba.marcar(0, false)

	aba._quantidade.value = 200
	aba._semente.text = ""
	aba.gerar()
	for i: int in 30:
		await process_frame
	aba.cancelar()
	if aba.gerando():
		await aba.terminou
	_ok(aba.itens().size() > 0 and aba.itens().size() < 200 and "cancelado" in aba._situacao.text
		and not aba._botao_gerar.disabled, "cancelar: %d feitos" % aba.itens().size())

	# Sai de dentro do aviso "terminou" antes de apagar a aba que o mandou.
	await process_frame

	aba._semente.text = "abc"
	var antes := aba.itens().size()
	aba.gerar()
	_ok(aba.itens().size() == antes and "semente" in aba._situacao.text, "semente que não é número")

	painel.free()
	_apagar_pasta(pasta.path_join("receitas"))
	_apagar_pasta(pasta)
	_blocos_terminados += 1


func _testar_base(perfil: PerfilDeBase) -> void:
	var catalogo := CatalogoPecas.new(perfil, Configuracao.pasta_personagens())
	if not catalogo.erro.is_empty() or not CarregadorModelo.falta_importador().is_empty():
		print("PULADO %s: %s %s" % [perfil.id, catalogo.erro, CarregadorModelo.falta_importador()])
		_blocos_terminados += 1
		return
	print("%s: %d peças" % [perfil.id, catalogo.total()])
	var montador := Montador.new(catalogo)
	var r := ReceitaNpc.new()
	r.usar_base(perfil)
	var nu := montador.montar(r)
	_ok(nu != null, "corpo sozinho abre")
	var ossos_corpo: int = _esqueleto(nu).get_bone_count()
	_ok(is_zero_approx(_esqueleto(nu).position.y), "descalço fica no chão")
	nu.free()

	var conferidas := 0
	for encaixe: String in perfil.encaixes:
		for peca: CatalogoPecas.Peca in catalogo.do_encaixe(encaixe):
			_ok(FileAccess.file_exists(peca.caminho), "arquivo de %s" % peca.id)
			_ok(FileAccess.file_exists(peca.caminho_previa), "prévia de %s" % peca.id)
			r.pecas.clear()
			r.vestir(encaixe, peca.id, perfil)
			_conferir(montador, r, peca.id, peca.salto_mm)
			conferidas += 1
	_ok(conferidas == catalogo.total(), "todas as peças conferidas")

	# Peças com ossos de mesmo nome, juntas.
	r.pecas.clear()
	for encaixe: String in ["cabelo", "cima", "baixo", "calcado"]:
		r.vestir(encaixe, catalogo.do_encaixe(encaixe)[3].id, perfil)
	_conferir(montador, r, "traje completo", catalogo.peca(r.pecas["calcado"]).salto_mm)

	r.pecas = {"cima": "nao_existe", "chapeu": "x"}
	var com_aviso := montador.montar(r)
	_ok(com_aviso != null and montador.avisos.size() == 2, "peça e encaixe errados viram aviso")
	_ok(_esqueleto(com_aviso).get_bone_count() == ossos_corpo, "nada sobra da roupa anterior")
	com_aviso.free()
	_blocos_terminados += 1


func _conferir(montador: Montador, r: ReceitaNpc, nome: String, salto_mm: float) -> void:
	var npc := montador.montar(r)
	_ok(npc != null and montador.avisos.is_empty(), "%s montou sem aviso: %s" % [nome, montador.avisos])
	if npc == null:
		return
	var esqueleto := _esqueleto(npc)
	_ok(is_equal_approx(esqueleto.position.y, salto_mm / 1000.0), "%s: altura do salto" % nome)
	for no: Node in esqueleto.get_children():
		var malha := no as MeshInstance3D
		if malha == null:
			continue
		_ok(malha.get_node_or_null(malha.skeleton) == esqueleto, "%s: %s no esqueleto comum" % [nome, malha.name])
		for i: int in malha.mesh.get_surface_count():
			var material := malha.mesh.surface_get_material(i) as ShaderMaterial
			_ok(material != null and material.shader.resource_path.get_file().begins_with("mtoon"),
				"%s: material %d é MToon" % [nome, i])
		var soltos := 0
		for i: int in malha.skin.get_bind_count():
			if esqueleto.find_bone(malha.skin.get_bind_name(i)) < 0:
				soltos += 1
		_ok(soltos == 0, "%s: %d ossos da pele fora do esqueleto" % [nome, soltos])
	var secundario := npc.get_node_or_null(^"secondary")
	var molas: Variant = secundario.get(&"spring_bones") if secundario != null else null
	if molas != null:
		for mola: Resource in molas:
			for junta: String in mola.joint_nodes:
				_ok(junta.is_empty() or esqueleto.find_bone(junta) >= 0, "%s: junta %s" % [nome, junta])
	npc.free()


func _esqueleto(npc: Node3D) -> Skeleton3D:
	return npc.get_node(^"%GeneralSkeleton") as Skeleton3D


## Sem a pasta personagens/ ou sem o importador, o bloco é pulado.
func _catalogo_de(perfil: PerfilDeBase) -> CatalogoPecas:
	var catalogo := CatalogoPecas.new(perfil, Configuracao.pasta_personagens())
	if not catalogo.erro.is_empty() or not CarregadorModelo.falta_importador().is_empty():
		return null
	return catalogo


func _testar_sorteio(perfil: PerfilDeBase) -> void:
	var catalogo := _catalogo_de(perfil)
	if catalogo == null:
		_blocos_terminados += 1
		return
	var montador := Montador.new(catalogo)
	var vazia := ReceitaNpc.new()
	vazia.usar_base(perfil)

	var vestida := ReceitaNpc.new()
	vestida.usar_base(perfil)
	vestida.vestir("vestido", "vestido_%s01" % perfil.sexo, perfil)
	vestida.cores["pele"] = Color.RED

	var diferentes := {}
	var trajes := {}
	var erradas: Array[String] = []
	for semente: int in 500:
		var r: ReceitaNpc = Sorteador.sortear(vazia, semente, catalogo)
		diferentes[str(r.pecas) + str(r.cores)] = true
		var texto := "semente %d: %s" % [semente, r.pecas]
		if r.para_dicionario() != Sorteador.sortear(vestida, semente, catalogo).para_dicionario():
			erradas.append("o que não está travado influiu, " + texto)
		for a: String in r.pecas:
			for b: String in r.pecas:
				if a != b and perfil.conflitam(a, b):
					erradas.append("conflito, " + texto)
		var tipo := "conjunto" if r.pecas.has("conjunto") else "vestido" if r.pecas.has("vestido") else "cima+baixo"
		trajes[tipo] = true
		if tipo == "cima+baixo" and not (r.pecas.has("cima") and r.pecas.has("baixo")):
			erradas.append("traje pela metade, " + texto)
		for id: String in r.pecas.values():
			if perfil.fora_do_sorteio.has(id):
				erradas.append("peça fora do sorteio, " + texto)
		if not r.pecas.has("cabelo") or r.pecas.has("calcado") == r.pecas.has("conjunto"):
			erradas.append("cabelo ou calçado errado, " + texto)
		if r.cores.size() != perfil.alvos_de_cor.size() or r.cores["sobrancelha"] != r.cores["cabelo"]:
			erradas.append("cores, " + texto)
		var npc := montador.montar(r)
		if npc == null or not montador.avisos.is_empty():
			erradas.append("aviso %s, %s" % [montador.avisos, texto])
		if npc != null:
			npc.free()
	_ok(erradas.is_empty(), "500 sementes: %d problemas, ex.: %s" % [erradas.size(), erradas.slice(0, 3)])
	_ok(diferentes.size() > 450, "sorteio varia: %d diferentes em 500" % diferentes.size())
	var tipos := 3 if perfil.sexo == "f" else 2  # A base masculina não sorteia vestido.
	_ok(trajes.size() == tipos, "os tipos de traje aparecem: %s" % [trajes.keys()])
	_ok(Sorteador.sortear(vazia, -5, catalogo).semente == 0, "semente negativa vira 0")
	_ok(Sorteador.sortear(vazia, 1 << 40, catalogo).semente == Sorteador.SEMENTE_MAXIMA, "semente grande é presa")

	# Travar o que saiu e sortear a mesma semente de novo não muda o resto.
	var mudaram := 0
	for semente: int in 100:
		var r: ReceitaNpc = Sorteador.sortear(vazia, semente, catalogo)
		for chave: String in [perfil.encaixes[semente % perfil.encaixes.size()], "cabelo", "cor:pele", "cor:cabelo"]:
			r.travar(chave, true)
		var de_novo: ReceitaNpc = Sorteador.sortear(r, semente, catalogo)
		if de_novo.para_dicionario() != r.para_dicionario():
			mudaram += 1
	_ok(mudaram == 0, "travar não muda o resto: %d mudaram" % mudaram)

	var s := perfil.sexo
	var casos: Array[Dictionary] = [
		{"pecas": {"cabelo": "cabelo_%s03" % s}, "travas": ["cabelo"]},
		{"pecas": {"vestido": "vestido_%s02" % s}, "travas": ["vestido"]},
		{"pecas": {"calcado": "calcado_%s03" % s}, "travas": ["calcado"]},
		{"pecas": {"conjunto": "conjunto_%s02" % s}, "travas": ["conjunto"]},
		{"pecas": {"baixo": "baixo_%s02" % s}, "travas": ["baixo"]},
		{"pecas": {}, "travas": ["cabelo", "cima", "calcado"]},
		{"pecas": {}, "travas": ["vestido", "conjunto"]},
		{"pecas": {"cima": "cima_%s01" % s}, "cores": {"cabelo": "#123456"},
			"travas": ["cima", "cor:cabelo", "cor:olhos", "cor:sobrancelha"]},
		{"pecas": {"vestido": "vestido_%s01" % s, "cima": "cima_%s02" % s}, "travas": ["vestido", "cima"]},
	]
	for i: int in casos.size():
		var dados: Dictionary = casos[i].duplicate(true)
		dados["base"] = perfil.id
		var antes: ReceitaNpc = ReceitaNpc.de_dicionario(dados)
		var desrespeitadas := 0
		var brigas := 0
		for semente: int in 100:
			var r: ReceitaNpc = Sorteador.sortear(antes, semente, catalogo)
			for chave: String in antes.travas:
				var alvo := chave.trim_prefix("cor:")
				if chave.begins_with("cor:"):
					if r.cores.get(alvo) != antes.cores.get(alvo):
						desrespeitadas += 1
				elif r.pecas.get(alvo, "") != antes.pecas.get(alvo, ""):
					desrespeitadas += 1
			# O último caso trava duas peças que brigam: a trava vence e o montador avisa.
			for a: String in r.pecas:
				for b: String in r.pecas:
					if a != b and perfil.conflitam(a, b) and not (r.travado(a) and r.travado(b)):
						brigas += 1
		_ok(desrespeitadas == 0, "caso %d: travas respeitadas (%d falhas)" % [i, desrespeitadas])
		_ok(brigas == 0, "caso %d: sem conflito com o sorteado (%d)" % [i, brigas])
	_blocos_terminados += 1


func _testar_perfis(perfil: PerfilDeBase) -> void:
	var catalogo := _catalogo_de(perfil)
	if catalogo == null:
		_blocos_terminados += 1
		return
	var montador := Montador.new(catalogo)
	var perfis := Configuracao.carregar_perfis_de_sorteio()
	_ok(perfis.size() == 8, "camponês, artesão, nobre, guarda e quatro heróis: %d" % perfis.size())
	var s := perfil.sexo
	for perfil_npc: PerfilDeSorteio in perfis:
		var nome := "%s/%s" % [perfil.id, perfil_npc.nome]
		# Todo id escrito no perfil existe (nas bases em que está) e pode ser sorteado.
		var permitidas: Dictionary[String, Array] = {}
		var listas: Array[Dictionary] = [perfil_npc.pecas]
		for traje: Dictionary in perfil_npc.trajes:
			listas.append(traje["pecas"])
		for lista: Dictionary in listas:
			for encaixe: String in lista:
				for id: String in lista[encaixe]:
					if not id.substr(id.length() - 3).begins_with(s):
						continue
					var peca := catalogo.peca(id)
					_ok(peca != null and peca.encaixe == encaixe, "%s: %s não existe em %s" % [nome, id, encaixe])
					_ok(not perfil.fora_do_sorteio.has(id), "%s: %s está fora do sorteio" % [nome, id])
					if not permitidas.has(encaixe):
						permitidas[encaixe] = []
					permitidas[encaixe].append(id)
		# A base precisa de um traje de duas partes em cada perfil, senão travar "cima" o deixaria sem baixo.
		var trajes := Sorteador._trajes(catalogo, perfil_npc)
		var duas_partes := trajes.any(func(t: Dictionary) -> bool: return t["encaixes"].has("cima"))
		_ok(duas_partes and trajes.all(func(t: Dictionary) -> bool:
			return t["ids"].values().all(func(ids: PackedStringArray) -> bool: return not ids.is_empty())),
			"%s: trajes completos" % nome)

		var vazia := ReceitaNpc.new()
		vazia.usar_base(perfil)
		var erradas: Array[String] = []
		var diferentes := {}
		for semente: int in 300:
			var r: ReceitaNpc = Sorteador.sortear(vazia, semente, catalogo, perfil_npc)
			var texto := "semente %d: %s" % [semente, r.pecas]
			diferentes[str(r.pecas) + str(r.cores)] = true
			for encaixe: String in r.pecas:
				if not permitidas.get(encaixe, []).has(r.pecas[encaixe]):
					erradas.append("peça de fora do perfil, " + texto)
			if not r.pecas.has("cabelo") or r.pecas.has("calcado") == r.pecas.has("conjunto"):
				erradas.append("cabelo ou calçado errado, " + texto)
			if not (r.pecas.has("conjunto") or r.pecas.has("vestido") or (r.pecas.has("cima") and r.pecas.has("baixo"))):
				erradas.append("traje pela metade, " + texto)
			for alvo: String in ["roupa", "cabelo"]:
				if not perfil_npc.paletas[alvo].has(r.cores[alvo]):
					erradas.append("cor de %s fora do perfil, %s" % [alvo, texto])
			if r.cores["sobrancelha"] != r.cores["cabelo"]:
				erradas.append("sobrancelha, " + texto)
			if r.para_dicionario() != Sorteador.sortear(vazia, semente, catalogo, perfil_npc).para_dicionario():
				erradas.append("semente não repete, " + texto)
			if semente < 40:
				var npc := montador.montar(r)
				if npc == null or not montador.avisos.is_empty():
					erradas.append("aviso %s, %s" % [montador.avisos, texto])
				if npc != null:
					npc.free()
		_ok(erradas.is_empty(), "%s: %d problemas, ex.: %s" % [nome, erradas.size(), erradas.slice(0, 3)])
		_ok(diferentes.size() > 100, "%s varia: %d diferentes em 300" % [nome, diferentes.size()])
		var mudaram := 0
		for semente: int in 100:
			var r: ReceitaNpc = Sorteador.sortear(vazia, semente, catalogo, perfil_npc)
			for chave: String in [perfil.encaixes[semente % perfil.encaixes.size()], "cabelo", "cor:cabelo"]:
				r.travar(chave, true)
			mudaram += int(Sorteador.sortear(r, semente, catalogo, perfil_npc).para_dicionario() != r.para_dicionario())
		_ok(mudaram == 0, "%s: travar não muda o resto: %d mudaram" % [nome, mudaram])

		# Travas, inclusive de peça que o perfil não usa: a trava vence e o resto continua vestido.
		for caso: Dictionary in [
				{"pecas": {"cima": "cima_%s02" % s}, "travas": ["cima"]},
				{"pecas": {"baixo": "baixo_%s04" % s}, "travas": ["baixo", "cor:roupa"]},
				{"pecas": {"cabelo": "cabelo_%s09" % s, "calcado": "calcado_%s04" % s}, "travas": ["cabelo", "calcado"]},
				{"pecas": {"conjunto": "conjunto_%s06" % s}, "travas": ["conjunto", "cor:cabelo"]},
				{"pecas": {"vestido": "vestido_%s02" % s}, "travas": ["vestido"]}]:
			var antes: ReceitaNpc = ReceitaNpc.de_dicionario({"base": perfil.id, "pecas": caso["pecas"],
				"cores": {"roupa": "#123456", "cabelo": "#654321"}, "travas": caso["travas"]})
			var ruins := 0
			for semente: int in 50:
				var r: ReceitaNpc = Sorteador.sortear(antes, semente, catalogo, perfil_npc)
				for chave: String in antes.travas:
					var alvo := chave.trim_prefix("cor:")
					if chave.begins_with("cor:"):
						ruins += int(r.cores.get(alvo) != antes.cores.get(alvo))
					else:
						ruins += int(r.pecas.get(alvo, "") != antes.pecas.get(alvo, ""))
				for a: String in r.pecas:
					for b: String in r.pecas:
						ruins += int(a != b and perfil.conflitam(a, b))
				if r.pecas.has("cima") != r.pecas.has("baixo"):
					ruins += 1
			_ok(ruins == 0, "%s com %s: %d problemas" % [nome, caso["travas"], ruins])
	_blocos_terminados += 1


func _testar_cores(perfil: PerfilDeBase) -> void:
	var catalogo := _catalogo_de(perfil)
	if catalogo == null:
		_blocos_terminados += 1
		return
	var montador := Montador.new(catalogo)

	# Toda superfície de peça recebe a cor esperada.
	var erradas: Array[String] = []
	for encaixe: String in perfil.encaixes:
		var alvo_certo := "cabelo" if encaixe == "cabelo" else "roupa"
		for peca: CatalogoPecas.Peca in catalogo.do_encaixe(encaixe):
			var lida := montador._ler_peca(peca)
			for dados: Dictionary in lida.malhas:
				var malha: Mesh = dados["malha"]
				for i: int in malha.get_surface_count():
					var nome := malha.surface_get_material(i).resource_name
					if perfil.alvo_do_material(nome) != alvo_certo:
						erradas.append("%s: %s" % [peca.id, nome])
	_ok(erradas.is_empty(), "materiais sem o alvo certo: %s" % [erradas.slice(0, 5)])

	var s := perfil.sexo
	var sem_cor := ReceitaNpc.new()
	sem_cor.usar_base(perfil)
	sem_cor.vestir("cabelo", "cabelo_%s05" % s, perfil)
	sem_cor.vestir("cima", "cima_%s01" % s, perfil)
	var pintada: ReceitaNpc = ReceitaNpc.de_dicionario(sem_cor.para_dicionario())
	pintada.cores = {"pele": Color("7f5439"), "cabelo": Color("f0ddab"), "olhos": Color("4f86c6"),
		"sobrancelha": Color("f0ddab"), "roupa": Color("cf8378")}
	pintada.travas = ["cabelo", "cor:cabelo"]

	var caminho := OS.get_temp_dir().path_join("fabrica_teste_%d_cores.npc.json" % OS.get_process_id())
	_ok(pintada.salvar(caminho) == OK, "salvar com cores")
	var lida_de_volta: ReceitaNpc = ReceitaNpc.carregar(caminho)
	_ok(lida_de_volta != null and lida_de_volta.para_dicionario() == pintada.para_dicionario(),
		"receita com cores e travas volta igual")
	DirAccess.remove_absolute(caminho)

	var antes := montador.montar(sem_cor)
	var originais := _parametros(antes)
	antes.free()

	var npc := montador.montar(pintada)
	var pintados := {}
	for no: Node in _esqueleto(npc).get_children():
		var malha := no as MeshInstance3D
		if malha == null:
			continue
		for i: int in malha.mesh.get_surface_count():
			var original := malha.mesh.surface_get_material(i) as ShaderMaterial
			var alvo := perfil.alvo_do_material(original.resource_name)
			var copia := malha.get_surface_override_material(i) as ShaderMaterial
			_ok((copia != null) == (not alvo.is_empty()), "cópia só onde há cor: %s" % original.resource_name)
			if copia == null:
				continue
			pintados[alvo] = true
			_ok(copia != original and (original.next_pass == null or copia.next_pass != original.next_pass),
				"material e contorno são cópias")
			if perfil.modo_de_cor[alvo] == "cinza":
				var textura := copia.get_shader_parameter(&"_MainTex") as Texture2D
				_ok(textura != original.get_shader_parameter(&"_MainTex"), "%s: textura em cinza" % alvo)
				_ok(textura == copia.get_shader_parameter(&"_ShadeTexture"), "%s: sombra trocada junto" % alvo)
				var maximo := _mais_claro(textura)
				_ok(maximo > 0.9, "%s: cinza clareada até %.2f" % [alvo, maximo])
	_ok(pintados.size() == perfil.alvos_de_cor.size(), "todos os alvos pintados: %s" % [pintados.keys()])

	var depois := montador.montar(sem_cor)
	_ok(_parametros(depois) == originais, "pintar um NPC não muda o próximo")
	depois.free()
	montador.pintor.pintar(npc, sem_cor.cores)
	_ok(_parametros(npc) == originais, "tirar as cores volta ao original")
	npc.free()
	_blocos_terminados += 1


## A pele tapada some, a que aparece fica, e tirar a roupa traz tudo de volta.
func _testar_pele(perfil: PerfilDeBase) -> void:
	var catalogo := _catalogo_de(perfil)
	if catalogo == null:
		_blocos_terminados += 1
		return
	var montador := Montador.new(catalogo)
	var r := ReceitaNpc.new()
	r.usar_base(perfil)
	var nua := _malha_da_pele(montador, r)
	var inteira: int = _faces(nua)
	var sozinhas: Dictionary[String, int] = {}
	var sem_efeito: Array[String] = []
	for encaixe: String in perfil.encaixes:
		for peca: CatalogoPecas.Peca in catalogo.do_encaixe(encaixe):
			if encaixe == "cabelo":
				continue
			_ok(FileAccess.file_exists(peca.caminho_mascara), "máscara de %s (rode mascaras.py)" % peca.id)
			r.pecas.clear()
			r.vestir(encaixe, peca.id, perfil)
			var malha := _malha_da_pele(montador, r)
			sozinhas[peca.id] = _faces(malha)
			if sozinhas[peca.id] >= inteira or sozinhas[peca.id] == 0:
				sem_efeito.append(peca.id)
			_ok(malha.surface_get_material(0) == nua.surface_get_material(0), "%s: pele com o mesmo material" % peca.id)
	_ok(sem_efeito.is_empty(), "toda roupa esconde pele, e nenhuma esconde tudo: %s" % [sem_efeito])

	r.pecas.clear()
	for encaixe: String in ["cima", "baixo", "calcado"]:
		r.vestir(encaixe, catalogo.do_encaixe(encaixe)[1].id, perfil)
	var junto: int = _faces(_malha_da_pele(montador, r))
	for id: String in r.pecas.values():
		_ok(junto < sozinhas[id], "o traje esconde mais que %s sozinha" % id)
	_ok(_malha_da_pele(montador, r) == _malha_da_pele(montador, r), "o mesmo traje reusa a malha")

	r.vestir("baixo", "", perfil)
	r.vestir("calcado", "", perfil)
	_ok(_faces(_malha_da_pele(montador, r)) == sozinhas[r.pecas["cima"]],
		"tirar calça e calçado traz as pernas de volta")
	r.pecas.clear()
	var depois := _malha_da_pele(montador, r)
	_ok(depois == nua and _faces(depois) == inteira, "sem roupa a pele volta inteira")

	var caminhos: Array[String] = ["res://nao_existe.json"]
	_ok(montador.mascara.aplicar(nua, caminhos) == nua, "peça sem máscara deixa a pele inteira")
	_blocos_terminados += 1


func _faces(malha: Mesh) -> int:
	return (malha as ArrayMesh).surface_get_array_index_len(0) / 3


func _malha_da_pele(montador: Montador, r: ReceitaNpc) -> Mesh:
	var npc := montador.montar(r)
	var malha: Mesh = null
	for no: Node in _esqueleto(npc).get_children():
		var item := no as MeshInstance3D
		if item != null and item.mesh.surface_get_material(0).resource_name.contains(
				montador.catalogo.perfil.material_pele_do_corpo):
			malha = item.mesh
	npc.free()
	return malha


## Os parâmetros de cor que cada superfície mostra, contando o material de cima.
func _parametros(npc: Node3D) -> Array:
	var lista := []
	for no: Node in _esqueleto(npc).get_children():
		var malha := no as MeshInstance3D
		if malha == null:
			continue
		for i: int in malha.mesh.get_surface_count():
			var material := malha.get_active_material(i) as ShaderMaterial
			while material != null:
				for nome: StringName in [&"_MainTex", &"_ShadeTexture", &"_Color", &"_ShadeColor", &"_EmissionColor"]:
					lista.append(material.get_shader_parameter(nome))
				material = material.next_pass as ShaderMaterial
	return lista


func _mais_claro(textura: Texture2D) -> float:
	var imagem := textura.get_image().duplicate() as Image
	imagem.resize(128, 128, Image.INTERPOLATE_NEAREST)
	var maximo := 0.0
	for y: int in 128:
		for x: int in 128:
			var c := imagem.get_pixel(x, y)
			if c.a >= 0.5:
				maximo = maxf(maximo, c.r)
	return maximo
