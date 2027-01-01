extends SceneTree
## Testes sem tela do núcleo do plugin.
##   godot --headless --path . --script testes/testar.gd              (na base própria, a dos NPCs do jogo)
##   godot --headless --path . --script testes/testar.gd -- --vroid   (nos bonecos de teste)
## Os de modelo precisam da pasta personagens/ e do importador; sem eles, são pulados.

const Apoio := preload("res://testes/apoio.gd")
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
const BibliotecaModulos := preload("res://addons/fabrica_personagens/nucleo/biblioteca_modulos.gd")
const DefinicaoModulo := preload("res://addons/fabrica_personagens/nucleo/definicao_modulo.gd")
const ValoresModulos := preload("res://addons/fabrica_personagens/nucleo/valores_modulos.gd")
const EstadoNpc := preload("res://addons/fabrica_personagens/nucleo/estado_npc.gd")
const VersoesCatalogo := preload("res://addons/fabrica_personagens/nucleo/versoes_catalogo.gd")
const ModulosPainel := preload("res://addons/fabrica_personagens/painel/modulos_painel.gd")
const ModulosDoNpc := preload("res://addons/fabrica_personagens/painel/modulos_do_npc.gd")
const TestesFamilia := preload("res://testes/testes_familia.gd")
const TestesRoupas := preload("res://testes/testes_roupas.gd")
const TestesPerfis := preload("res://testes/testes_perfis.gd")
const TestesFormas := preload("res://testes/testes_formas.gd")
const TestesCorpo := preload("res://testes/testes_corpo.gd")
const TestesCrianca := preload("res://testes/testes_crianca.gd")
const TestesExpressao := preload("res://testes/testes_expressao.gd")
const TestesCamadas := preload("res://testes/testes_camadas.gd")
const TestesOrigem := preload("res://testes/testes_origem.gd")
const TestesAssar := preload("res://testes/testes_assar.gd")
const TestesPedido := preload("res://testes/testes_pedido.gd")
const TestesPropria := preload("res://testes/testes_propria.gd")
const TestesConferencia := preload("res://testes/testes_conferencia.gd")
const TestesConversor := preload("res://testes/testes_conversor.gd")

var _falhas := 0
var _total := 0
var _blocos_terminados := 0


func _initialize() -> void:
	# A aba do lote cede quadros enquanto gera, e em _initialize a árvore ainda não começou.
	await process_frame
	var bases := Apoio.bases_dos_testes()
	_testar_receita(bases)
	_testar_dna(bases)
	_testar_colecao()
	_testar_painel(bases)
	_testar_modo_conversa(bases)
	await Apoio.com_os_bonecos(_testar_comandos)  # A receita da Ana é antiga; na base própria, testes_conversor.gd.
	_testar_fotos(bases)
	_testar_ficha(bases)
	_testar_lote(bases)
	_testar_modulos(bases)
	_testar_edicao_de_modulos()
	_testar_id_e_estado(bases)
	_testar_versoes_do_catalogo(bases)
	await _testar_aba_lote(bases)
	_testar_tela_de_modulos()
	_testar_modulos_no_npc(bases)
	# Trava de criança e famílias (A13): os testes ficam em testes/testes_familia.gd.
	var familia := TestesFamilia.new(root)
	await familia.rodar(bases)
	_total += familia.total
	_falhas += familia.falhas
	_blocos_terminados += familia.blocos
	# Roupas feitas por nós, encaixes e emblema (A18.0).
	var roupas := TestesRoupas.new()
	await roupas.rodar(bases)
	_total += roupas.total
	_falhas += roupas.falhas
	_blocos_terminados += roupas.blocos
	# Perfis, itens e emblema no sorteio, etiquetas (A18.0, parte 2).
	var perfis := TestesPerfis.new(root)
	await perfis.rodar(bases)
	_total += perfis.total
	_falhas += perfis.falhas
	_blocos_terminados += perfis.blocos
	# Formas de corpo e rosto (A15 e A18).
	var formas := TestesFormas.new()
	formas.rodar(bases)
	_total += formas.total
	_falhas += formas.falhas
	_blocos_terminados += formas.blocos
	# Sliders, peso, altura e idades (A16).
	var corpo := TestesCorpo.new(root)
	await corpo.rodar(bases)
	_total += corpo.total
	_falhas += corpo.falhas
	_blocos_terminados += corpo.blocos
	# A versão criança (A16, parte 2).
	var crianca := TestesCrianca.new(root)
	await crianca.rodar(bases)
	_total += crianca.total
	_falhas += crianca.falhas
	_blocos_terminados += crianca.blocos
	# Expressões, piscar, olhar, poses e o sorteio delas (A19).
	var expressao := TestesExpressao.new(root)
	await expressao.rodar(bases)
	_total += expressao.total
	_falhas += expressao.falhas
	_blocos_terminados += expressao.blocos
	print("A19: custo por NPC e por quadro (microssegundos): ", expressao.custo_por_npc)
	# Camadas (tatuagem, bordado) e marcas de estado (A20).
	var camadas := TestesCamadas.new(root)
	await camadas.rodar(bases)
	_total += camadas.total
	_falhas += camadas.falhas
	_blocos_terminados += camadas.blocos
	print("A20: custo (microssegundos): ", camadas.custo)
	# Conferência de origem: nada do VRoid num NPC de entrega (A22.0).
	var origem := TestesOrigem.new()
	await Apoio.com_os_bonecos(origem.rodar)
	_total += origem.total
	_falhas += origem.falhas
	_blocos_terminados += origem.blocos
	print("A22.0: folga das nossas (1 = barraria): ", origem.folga)
	# Assar o NPC e o que o jogo chama nele (A22).
	var assar := TestesAssar.new(root)
	await assar.rodar(bases)
	_total += assar.total
	_falhas += assar.falhas
	_blocos_terminados += assar.blocos
	print("A22: ", "; ".join(assar.medidas))
	# Pedido em uma linha ou por descrição, cidade e parecidos (A22.1).
	var pedido := TestesPedido.new(root)
	await pedido.rodar(bases)
	_total += pedido.total
	_falhas += pedido.falhas
	_blocos_terminados += pedido.blocos
	print("A22.1: ", "; ".join(pedido.medidas))
	# A base própria no plugin (BP1.3).
	var propria := TestesPropria.new(root)
	await propria.rodar()
	_total += propria.total
	_falhas += propria.falhas
	_blocos_terminados += propria.blocos
	print("BP1.3: ", "; ".join(propria.medidas))
	# Peça atravessando peça (A22.3).
	var conferencia := TestesConferencia.new(root)
	await conferencia.rodar()
	_total += conferencia.total
	_falhas += conferencia.falhas
	_blocos_terminados += conferencia.blocos
	# Receita antiga na base própria (BP2.7).
	var conversor := TestesConversor.new()
	conversor.rodar()
	_total += conversor.total
	_falhas += conversor.falhas
	_blocos_terminados += conversor.blocos
	for perfil: PerfilDeBase in bases:
		_testar_base(perfil)
		_testar_sorteio(perfil)
		_testar_perfis(perfil)
		_testar_cores(perfil)
		_testar_pele(perfil)
	# Um erro de script aborta a função sem derrubar o teste; aqui ele aparece.
	_ok(_blocos_terminados == 16 + TestesConversor.BLOCOS + TestesFamilia.BLOCOS + TestesRoupas.BLOCOS + TestesPerfis.BLOCOS + TestesFormas.BLOCOS + TestesCorpo.BLOCOS + TestesCrianca.BLOCOS + TestesExpressao.BLOCOS + TestesCamadas.BLOCOS + TestesOrigem.BLOCOS + TestesAssar.BLOCOS + TestesPedido.BLOCOS + TestesPropria.BLOCOS + TestesConferencia.BLOCOS + 5 * bases.size(), "algum bloco de teste parou no meio")
	print("RESULTADO: %d verificações, %d falhas" % [_total, _falhas])
	quit(1 if _falhas > 0 else 0)


func _ok(condicao: bool, texto: String) -> void:
	_total += 1
	if not condicao:
		_falhas += 1
		print("FALHOU: ", texto)


func _testar_receita(bases: Array[PerfilDeBase]) -> void:
	_ok(bases.size() == 2, "duas bases, mulher e homem")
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
	# A própria tem encaixes e cores que o código leva por extenso.
	_ok(maior < (320 if bases[0].entrega else 140), "o código é curto: o maior teve %d letras" % maior)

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
	_ok(Apoio.mesma_receita(npc.call(), oito) and painel.tem_mudancas(), "colar o DNA traz o mesmo NPC, ainda não salvo")
	painel.carregar_dna("DNA1-lixo")
	_ok(Apoio.mesma_receita(npc.call(), oito), "código ruim não mexe no NPC")

	painel.alternar_favorito()
	_ok(painel._lista_favoritos.item_count == 1 and painel._botao_favorito.text.begins_with("★"), "favoritar")
	painel.alternar_favorito()
	_ok(painel._lista_favoritos.item_count == 0 and painel._botao_favorito.text.begins_with("☆"), "tirar")
	painel.alternar_favorito()
	painel.sortear_com(10)
	painel._lista_favoritos.item_activated.emit(0)
	_ok(Apoio.mesma_receita(npc.call(), oito), "abrir um favorito")
	_ok(painel._botao_favorito.text.begins_with("★"), "o favorito aberto tem a estrela")
	painel.alternar_favorito()
	_ok(painel._lista_favoritos.item_count == 0 and painel._botao_favorito.text.begins_with("☆"), "tirar o favorito aberto")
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

	# Emblema: escolher, mudar de lugar e de cor, sortear por cima e tirar.
	painel.mudar_emblema("desenho", "lua")
	var emblema := func() -> MeshInstance3D: return painel.previa.personagem().find_child("Emblema", true, false)
	_ok(emblema.call() != null and painel._lista_emblemas.text == "Lua" and not painel._lista_lugares.disabled, "emblema na prévia e na lista")
	painel.mudar_emblema("cor_1", "#112233")
	painel.mudar_emblema("lugar", "costas")
	painel.sortear_com(15)
	_ok(painel.receita.emblema == {"desenho": "lua", "cor_1": "#112233", "lugar": "costas"}
		and painel._cores_do_emblema["cor_1"].color == Color("112233"), "sortear não troca o emblema: %s" % painel.receita.emblema)
	painel.mudar_emblema("desenho", "")
	_ok(emblema.call() == null and not npc.call().has("emblema") and painel._lista_lugares.disabled, "tirar o emblema")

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
		var lido: ReceitaNpc = Dna.decodificar(amostra["codigo"], Configuracao.carregar_bases())["receita"]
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
					var opcoes: Array = Array(Ficha.opcoes(campo, perfil.sexo, perfil_npc, banco))
					if campo == "nome" and perfil_npc != null and not perfil_npc.sobrenomes.is_empty():
						opcoes = opcoes.filter(func(nome: String) -> bool: return r.ficha[campo].begins_with(nome) \
							and perfil_npc.sobrenomes.has(r.ficha[campo].trim_prefix(nome).strip_edges()))
						if not opcoes.is_empty():
							continue
					if not opcoes.has(r.ficha[campo]):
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
						var na_paleta := perfil.alvo_na_paleta(alvo)
						if regiao.paletas.has(na_paleta):
							if not regiao.paletas[na_paleta].has(na_regiao.cores[alvo]):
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
		vazia.catalogo = r.catalogo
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
	var cabelo_travado := Apoio.peca(bases[0], "cabelo", "05")
	var modelo: ReceitaNpc = ReceitaNpc.de_dicionario({"base": bases[0].id, "sexo": s, "catalogo": Apoio.catalogo(bases[0]),
		"pecas": {"cabelo": cabelo_travado}, "cores": {"roupa": "#123456"},
		"ficha": {"nome": "Ana", "profissao": "padeira"},
		"travas": ["cabelo", "cor:roupa", "ficha:nome", "ficha:profissao"]})
	var travados := Lote.new().gerar({"quantidade": 30, "semente": 1, "modelo": modelo})
	var respeita := func(r: ReceitaNpc) -> bool:
		var cabelo: bool = r.base != bases[0].id or r.pecas["cabelo"] == cabelo_travado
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
	var ids_salvos := {}
	for i: int in caminhos.size():
		var lida: ReceitaNpc = ReceitaNpc.carregar(caminhos[i])
		var salva := lida.para_dicionario()
		var pedida := tres[i].para_dicionario()
		ids_salvos[salva["id"]] = true
		salva.erase("id")
		pedida.erase("id")
		_ok(Apoio.mesma_receita(salva, pedida), "a receita salva abre igual")
	_ok(ids_salvos.size() == 3, "cada arquivo é um NPC, com o próprio id")
	_apagar_pasta(pasta)

	# Filtros.
	var um := cem[0].para_dicionario()
	_ok(Lote.passa(um, {}) and Lote.passa(um, {"sexo": "f", "cabelo": um["pecas"]["cabelo"],
		"traje": Lote.traje(um["pecas"]), "texto": um["ficha"]["nome"].to_upper()}), "filtro que serve")
	for fora: Dictionary in [{"sexo": "m"}, {"cabelo": "cabelo_x"}, {"traje": "outro"}, {"texto": "zzz"}]:
		_ok(not Lote.passa(um, fora), "filtro que não serve: %s" % fora)
	_blocos_terminados += 1


## Módulos: definição, importar e exportar, valores no NPC e o que não pode se perder.
func _testar_modulos(bases: Array[PerfilDeBase]) -> void:
	var pasta := _pasta_de_teste("modulos")
	var b := BibliotecaModulos.new(pasta)
	_ok(b.erros.is_empty() and b.modulos().map(func(m: DefinicaoModulo) -> String: return m.id) == ["equipamento", "vida"],
		"os dois de exemplo: %s" % b.erros)
	var vida := b.modulo("vida")
	var ids_de := func(m: DefinicaoModulo) -> Array: return m.campos.map(func(c: Dictionary) -> String: return c["id"])
	_ok(ids_de.call(vida) == ["familia", "sonho", "medo", "perda", "segredo", "fala"], "campos de vida")
	_ok(ids_de.call(b.modulo("equipamento")) == ["cabeca_topo", "cabeca_meio", "cabeca_baixo", "armadura", "botas", "capa",
		"mao_direita", "mao_esquerda", "acessorio_1", "acessorio_2"], "10 espaços de equipamento")
	# Os exemplos não são caso especial: nenhum script do plugin fala deles, nem as telas.
	for pasta_de_codigo: String in ["nucleo", "painel"]:
		for arquivo: String in DirAccess.get_files_at("res://addons/fabrica_personagens/" + pasta_de_codigo):
			var codigo := ""
			if arquivo.get_extension() == "gd":
				for linha: String in FileAccess.get_file_as_string("res://addons/fabrica_personagens/%s/%s" % [pasta_de_codigo, arquivo]).split("\n"):
					codigo += "" if linha.strip_edges().begins_with("#") else linha
			_ok(not codigo.contains("\"vida\"") and not codigo.contains("equipamento") and not codigo.contains("cabeca_topo"),
				"%s/%s não conhece os módulos de exemplo" % [pasta_de_codigo, arquivo])

	# Criar do zero, como a tela fará.
	var fama := b.criar("  Fama & Reputação ")
	_ok(fama.id == "fama_reputacao" and b.criar("Vida").id == "vida_2" and b.criar("99 ♥").id == "99"
		and b.criar("♥").id == "modulo" and b.criar("Con").id == "modulo_con", "id a partir do nome: %s" % fama.id)
	_ok(fama.adicionar_campo("Pontos", "numero") == "pontos" and fama.adicionar_campo("Título", "texto", ["Herói"]) == "titulo"
		and fama.adicionar_campo("Título") == "titulo_2" and fama.adicionar_campo("Procurado", "sim_nao") == "procurado",
		"ids dos campos")
	fama.campos[0].merge({"minimo": -10, "maximo": 10})
	_ok(b.salvar(fama).is_empty() and fama.versao == 1 and b.modulos().size() == 3 and not b.e_de_exemplo(fama.id), "salvar")
	_ok(b.salvar(fama).is_empty() and fama.versao == 1, "salvar igual não sobe a versão")
	fama.adicionar_campo("Boatos", "lista")
	_ok(b.salvar(fama).is_empty() and fama.versao == 2, "campo novo sobe a versão")
	fama.campos.clear()
	_ok(b.modulo(fama.id).campos.size() == 5, "a biblioteca dá cópias")
	fama = b.modulo(fama.id)
	_ok(BibliotecaModulos.new(pasta).modulo(fama.id).para_dicionario() == fama.para_dicionario(), "relido do disco igual")
	fama.nome = ""
	_ok(not b.salvar(fama).is_empty() and b.modulo(fama.id).nome != "", "módulo sem nome não grava")
	fama = b.modulo(fama.id)

	# Exportar e importar em outro projeto, com campo que esta versão não conhece.
	fama.desconhecidos = {"autor": "Bia", "numero": 3}
	b.salvar(fama)
	var troca := _pasta_de_teste("troca")
	_ok(b.exportar(fama.id, troca.path_join("fama.json")).is_empty()
		and FileAccess.file_exists(troca.path_join("fama.modulo.json")), "exportar")
	var pasta_b := _pasta_de_teste("modulos_b")
	var outra := BibliotecaModulos.new(pasta_b)
	var lido := outra.importar(troca.path_join("fama.modulo.json"))
	_ok(lido["erro"].is_empty() and outra.modulo(fama.id).para_dicionario() == fama.para_dicionario(), "importar: igual ao original")
	lido = outra.importar(troca.path_join("fama.modulo.json"))
	_ok(lido["ja_existe"] and not lido["erro"].is_empty() and outra.importar(troca.path_join("fama.modulo.json"), true)["erro"].is_empty(),
		"repetido só entra substituindo")
	var minha_vida: Dictionary = vida.para_dicionario()
	minha_vida["campos"] = [{"id": "sonho", "nome": "Sonho", "tipo": "texto"}]
	_ok(outra.importar_texto(JSON.stringify(minha_vida))["ja_existe"], "o de exemplo também pergunta antes")
	_ok(outra.importar_texto(JSON.stringify(minha_vida), true)["erro"].is_empty() and outra.modulo("vida").campos.size() == 1
		and not outra.e_de_exemplo("vida"), "o do projeto vale mais que o de exemplo")
	_ok(outra.apagar("vida").is_empty() and outra.modulo("vida").campos.size() == 6 and not outra.apagar("vida").is_empty(),
		"apagar devolve o de exemplo, que não se apaga")

	# Arquivo de terceiros: nada estranho entra, e a mensagem diz o que é.
	var ruins: Array = ["", "[1]", "{ \"formato\"", "[gd_resource type=\"Resource\"]\nscript = 1", {"formato": "outro"}]
	for mudanca: Dictionary in [{"formato_versao": 2}, {"formato_versao": "1"}, {"id": "../x"}, {"id": "Vida"}, {"id": "con"},
			{"id": "com1"}, {"id": 3}, {"nome": ""}, {"nome": "a\nb"}, {"nome": "x".repeat(81)}, {"versao": 0}, {"versao": 1.5},
			{"descricao": []}, {"campos": null}, {"campos": ["x"]}, {"campos": [{"id": "ab", "nome": "A"}]},
			{"campos": [{"id": "ab", "nome": "A", "tipo": "codigo"}]}, {"campos": [{"id": "ab", "nome": "A", "tipo": {}}]},
			{"campos": [{"id": "ab", "nome": "A", "tipo": "texto"}, {"id": "ab", "nome": "B", "tipo": "texto"}]},
			{"campos": [{"id": "ab", "nome": "A", "tipo": "texto", "opcoes": [1]}]},
			{"campos": [{"id": "ab", "nome": "A", "tipo": "numero", "minimo": 3, "maximo": 1}]},
			{"extra": [[[[[[[[[1]]]]]]]]]}, {"extra": "x".repeat(DefinicaoModulo.TAMANHO_MAXIMO)}]:
		var d := fama.para_dicionario()
		d.merge(mudanca, true)
		ruins.append(d)
	var cheio := fama.para_dicionario()
	for i: int in DefinicaoModulo.CAMPOS_MAXIMO + 1:
		cheio["campos"].append({"id": "campo_%d" % i, "nome": "C", "tipo": "texto"})
	ruins.append(cheio)
	for ruim: Variant in ruins:
		var texto: String = ruim if ruim is String else JSON.stringify(ruim)
		var r := outra.importar_texto(texto, true)
		_ok(r["modulo"] == null and not r["erro"].is_empty() and r["erro"].length() < 200, "recusado: " + texto.left(120))
	_escrever(troca.path_join("grande.modulo.json"), " ".repeat(DefinicaoModulo.TAMANHO_MAXIMO + 1))
	_ok("grande demais" in outra.importar(troca.path_join("grande.modulo.json"))["erro"], "arquivo grande nem é lido")
	_ok(not outra.importar(troca.path_join("nao_existe.modulo.json"))["erro"].is_empty(), "arquivo que não existe")
	_escrever(pasta_b.path_join("quebrado.modulo.json"), "{ oi")
	outra.recarregar()
	_ok(outra.erros.size() == 1 and outra.modulos().size() == 3
		and FileAccess.get_file_as_string(pasta_b.path_join("quebrado.modulo.json")) == "{ oi", "arquivo quebrado fica onde está")

	# Valores no NPC.
	var r := ReceitaNpc.new()
	r.usar_base(bases[0])
	_ok(not r.para_dicionario().has("modulos") and not r.para_dicionario().has("id"), "sem módulo nem id, nada a mais no arquivo")
	_ok(ValoresModulos.definir(r.modulos, vida, "sonho", "abrir uma padaria na lua").is_empty(), "texto fora das opções vale")
	_ok(ValoresModulos.definir(r.modulos, vida, "fala", PackedStringArray(["Oi.", "Tchau."])).is_empty(), "lista")
	_ok(ValoresModulos.definir(r.modulos, fama, "pontos", 7).is_empty() and ValoresModulos.definir(r.modulos, fama, "procurado", false).is_empty(),
		"número e sim ou não")
	for errado: Array in [["pontos", 11], ["pontos", "7"], ["pontos", INF], ["titulo", 3], ["procurado", 1], ["boatos", [1]], ["nada", ""]]:
		_ok(not ValoresModulos.definir(r.modulos, fama, errado[0], errado[1]).is_empty(), "valor recusado: %s" % [errado])
	_ok(ValoresModulos.definir_livre(r.modulos, "vida", "Comida preferida", "pão").is_empty()
		and ValoresModulos.livres(r.modulos, "vida") == {"Comida preferida": "pão"}
		and not ValoresModulos.definir_livre(r.modulos, "vida", " ", "x").is_empty(), "campo livre")
	_ok(ValoresModulos.valor(r.modulos, "fama_reputacao", "pontos") == 7 and ValoresModulos.valor(r.modulos, "x", "y", 5) == 5, "ler")
	_ok(ValoresModulos.conferir(r.modulos, b.modulos()).is_empty(), "sem avisos: %s" % ValoresModulos.conferir(r.modulos, b.modulos()))
	var antes := r.modulos.duplicate(true)
	ValoresModulos.definir(r.modulos, vida, "medo", "x")
	ValoresModulos.definir(r.modulos, vida, "medo", "")
	ValoresModulos.definir_livre(r.modulos, "fama_reputacao", "a", "b")
	ValoresModulos.definir_livre(r.modulos, "fama_reputacao", "a", "")
	_ok(r.modulos == antes, "vazio apaga")

	# Módulo desconhecido, mais novo ou de formato estranho: abre e salva sem perder nem mudar nada.
	var do_futuro := {"versao": 9, "campos": {"sonho": {"texto": "x", "peso": 0.5}, "n": 3}, "novidade": [1, [2.25, null, true]]}
	r.modulos["vida"] = do_futuro.duplicate(true)
	r.modulos["naves"] = {"versao": 1, "campos": {"motor": "V8"}}
	r.modulos["lista_estranha"] = [1, 2, {"a": 3}]
	var caminho := pasta.path_join("npc.npc.json")
	r.salvar(caminho)
	var texto_salvo := FileAccess.get_file_as_string(caminho)
	var volta: ReceitaNpc = ReceitaNpc.carregar(caminho)
	_ok(volta.modulos == r.modulos and volta.avisos.is_empty(), "nada se perdeu: %s" % volta.modulos)
	volta.salvar(caminho)
	_ok(FileAccess.get_file_as_string(caminho) == texto_salvo and not texto_salvo.contains("3.0"), "o arquivo volta letra por letra")
	_ok(ValoresModulos.definir(volta.modulos, vida, "medo", "altura").is_empty() and volta.modulos["vida"]["versao"] == 9
		and volta.modulos["vida"]["novidade"] == do_futuro["novidade"], "mexer num campo não rebaixa a versão nem apaga o resto")
	r.modulos["vida"] = [1]
	_ok(not ValoresModulos.definir(r.modulos, vida, "medo", "x").is_empty() and r.modulos["vida"] == [1], "formato estranho não é trocado")
	_ok(ValoresModulos.conferir(volta.modulos, b.modulos()).size() == 5, "avisos: %s" % ValoresModulos.conferir(volta.modulos, b.modulos()))

	# DNA leva os módulos e deixa o id; o sorteio não mexe em nenhum dos dois.
	var codigo := Dna.codificar(volta, bases)
	var do_dna: ReceitaNpc = Dna.decodificar(codigo, bases)["receita"]
	_ok(do_dna.modulos == volta.modulos and do_dna.id.is_empty(), "DNA com módulos")
	var sem_nada: ReceitaNpc = ReceitaNpc.de_dicionario(volta.para_dicionario())
	sem_nada.id = ""
	sem_nada.modulos = {}
	var com_id: ReceitaNpc = ReceitaNpc.de_dicionario(sem_nada.para_dicionario())
	com_id.id = ReceitaNpc.novo_id()
	_ok(Dna.codificar(sem_nada, bases) == Dna.codificar(com_id, bases), "o id não muda o DNA")
	if _catalogo_de(bases[0]) != null:
		var mudaram := 0
		for semente: int in 100:
			var a := Sorteador.sortear(volta, semente, _catalogo_de(bases[0])).para_dicionario()
			var c := Sorteador.sortear(sem_nada, semente, _catalogo_de(bases[0])).para_dicionario()
			mudaram += int(a["id"] != volta.id or a["modulos"] != volta.modulos)
			a.erase("id")
			a.erase("modulos")
			mudaram += int(a != c)
		_ok(mudaram == 0, "sortear não mexe em id nem módulos, e eles não mexem no sorteio: %d" % mudaram)
	for p: String in [pasta, troca, pasta_b]:
		_apagar_pasta(p)
	_blocos_terminados += 1


## Id fixo, receita antiga e estado. A receita antiga é o texto exato que o plugin gravava antes da A12.1.
func _testar_id_e_estado(bases: Array[PerfilDeBase]) -> void:
	var pasta := _pasta_de_teste("id")
	DirAccess.make_dir_recursive_absolute(pasta)
	var antiga := {"versao": 1, "tipo": "personagem", "fonte": "vroid", "estilo": "anime", "base": "vroid_feminino", "sexo": "f",
		"semente": 7, "perfil": "nobre", "classe": "", "regiao": "litoral", "pecas": {"cabelo": "cabelo_f05", "vestido": "vestido_f04"},
		"cores": {"cabelo": "#d9b36c"}, "formas": {"peso": 0.25}, "decalques": [], "travas": ["cabelo"],
		"ficha": {"nome": "Ana", "profissao": "", "frase": ""}, "animacoes": [], "do_futuro": {"a": "b"}}
	var caminho := pasta.path_join("ana.npc.json")
	_escrever(caminho, JSON.stringify(antiga, "\t", false) + "\n")
	var r: ReceitaNpc = ReceitaNpc.carregar(caminho)
	var d := r.para_dicionario()
	_ok(r.avisos.is_empty() and r.id.is_empty() and r.catalogo == 1, "receita antiga abre sem aviso")
	d.erase("catalogo")
	_ok(JSON.stringify(d, "\t", false) + "\n" == FileAccess.get_file_as_string(caminho), "e com os mesmos campos, na mesma ordem")
	_ok(r.salvar(caminho) == OK and ReceitaNpc.id_valido(r.id), "ganha o id ao salvar: " + r.id)
	var id := r.id
	r.ficha["nome"] = "Bia"
	r.salvar(caminho)
	DirAccess.rename_absolute(caminho, pasta.path_join("bia.npc.json"))
	caminho = pasta.path_join("bia.npc.json")
	_ok(r.id == id and ReceitaNpc.carregar(caminho).id == id, "editar, salvar e renomear não mudam o id")
	var ids := {}
	for i: int in 500:
		ids[ReceitaNpc.novo_id()] = true
	_ok(ids.size() == 500, "ids não se repetem")
	for ruim: Variant in ["../../x_y_z", "com espaco", "Maiuscula", "curto", 12345678, "a".repeat(65)]:
		var torta: ReceitaNpc = ReceitaNpc.de_dicionario({"base": "x", "id": ruim})
		_ok(torta.id.is_empty() and torta.avisos.size() == 1 and not torta.para_dicionario().has("id"), "id recusado: %s" % ruim)
	_ok(ReceitaNpc.de_dicionario({"base": "x", "id": "ferreiro_da_vila"}).id == "ferreiro_da_vila", "id escrito à mão")

	# Estado: muda no jogo, e a receita não.
	var equipamento := BibliotecaModulos.new(pasta).modulo("equipamento")
	ValoresModulos.definir(r.modulos, equipamento, "mao_direita", "espada")
	ValoresModulos.definir(r.modulos, equipamento, "botas", "botas de couro")
	r.salvar(caminho)
	var receita_no_disco := FileAccess.get_file_as_string(caminho)
	var estado: EstadoNpc = EstadoNpc.do_npc(r)
	var desgaste := DefinicaoModulo.new()
	desgaste.id = "desgaste"
	desgaste.nome = "Desgaste"
	desgaste.adicionar_campo("Sujeira", "numero")
	desgaste.adicionar_campo("Cicatrizes", "lista")
	_ok(estado.definir(desgaste, "sujeira", 0.5).is_empty() and estado.definir(desgaste, "cicatrizes", ["rosto"]).is_empty()
		and estado.definir(equipamento, "mao_direita", "machado").is_empty() and estado.definir(equipamento, "botas", "").is_empty()
		and not estado.definir(equipamento, "botas", 3).is_empty(), "mudanças no estado")
	estado.desconhecidos = {"vila": "Porto"}
	_ok(estado.salvar(pasta) == OK and FileAccess.file_exists(pasta.path_join(id + ".estado.json")), "o estado tem arquivo próprio")
	var lido: EstadoNpc = EstadoNpc.carregar(pasta, id)
	_ok(lido != null and lido.para_dicionario() == estado.para_dicionario() and lido.npc == id and lido.avisos.is_empty(), "e volta igual")
	r.salvar(caminho)
	_ok(FileAccess.get_file_as_string(caminho) == receita_no_disco, "a receita não mudou")
	var agora: Dictionary = lido.modulos_atuais(r)
	_ok(ValoresModulos.valor(agora, "equipamento", "mao_direita") == "machado" and ValoresModulos.valor(agora, "equipamento", "botas") == ""
		and ValoresModulos.valor(agora, "desgaste", "sujeira") == 0.5, "o estado vale mais que a receita")
	_ok(ValoresModulos.valor(r.modulos, "equipamento", "mao_direita") == "espada" and not r.modulos.has("desgaste"), "sem tocar nela")
	_ok(EstadoNpc.new().salvar(pasta) != OK and EstadoNpc.carregar(pasta, "../ana") == null, "sem id não há estado")
	var novo_demais: EstadoNpc = EstadoNpc.de_dicionario({"formato": "fabrica_estado", "versao": 4, "npc": id, "clima": 2})
	_ok(novo_demais.avisos.size() == 1 and novo_demais.para_dicionario()["versao"] == 4 and novo_demais.para_dicionario()["clima"] == 2,
		"estado de versão mais nova não se perde")
	_ok(EstadoNpc.de_texto("{}")["estado"] == null and EstadoNpc.de_texto("{ oi")["estado"] == null, "não é um estado")

	# O jogo, sem nada do plugin: só FileAccess e JSON (é o exemplo de docs/RECEITA_NPC.md).
	var npc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(caminho))
	var mudou: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(pasta.path_join(npc["id"] + ".estado.json")))
	var na_mao: String = npc["modulos"]["equipamento"]["campos"]["mao_direita"]
	na_mao = mudou["modulos"].get("equipamento", {}).get("campos", {}).get("mao_direita", na_mao)
	_ok(na_mao == "machado" and npc["ficha"]["nome"] == "Bia", "o jogo lê sem o plugin")

	if bases.any(func(p: PerfilDeBase) -> bool: return _catalogo_de(p) == null):
		_apagar_pasta(pasta)
		_blocos_terminados += 1
		return

	# Na aba. O desfazer do editor chama _aplicar com o que havia antes.
	var painel := Painel.new()
	painel.arquivo_historico = pasta.path_join("historico.json")
	painel.arquivo_favoritos = pasta.path_join("favoritos.json")
	root.add_child(painel)
	painel.ao_abrir()
	painel.sortear_com(1)
	var antes_de_salvar := {"documento": painel._documento, "receita": painel.receita.para_dicionario()}
	painel.salvar_receita(pasta.path_join("nova.npc.json"))
	var id_da_nova: String = painel.receita.id
	painel._aplicar(antes_de_salvar)
	_ok(not id_da_nova.is_empty() and painel.receita.id == id_da_nova and not painel.tem_mudancas(),
		"desfazer até antes de salvar não tira o id")
	painel.abrir_receita(caminho)
	_ok(painel.receita.id == id and not painel.tem_mudancas(), "abrir na aba")
	painel.sortear_com(3)
	painel.vestir("cabelo", "cabelo_f06")
	_ok(painel.receita.id == id and painel.receita.modulos == r.modulos, "sortear e editar na aba mantêm id e módulos")
	painel.salvar_receita(caminho)
	_ok(ReceitaNpc.carregar(caminho).id == id, "salvar por cima")
	painel.salvar_receita(pasta.path_join("copia.npc.json"))
	var id_da_copia: String = painel.receita.id
	_ok(id_da_copia != id and ReceitaNpc.carregar(caminho).id == id and not painel.tem_mudancas(), "salvar com outro nome faz outro NPC")
	DirAccess.remove_absolute(pasta.path_join("copia.npc.json"))
	painel.salvar_receita(pasta.path_join("outro_nome.npc.json"))
	_ok(painel.receita.id == id_da_copia, "sem o arquivo antigo, é só mudança de nome")
	var na_tela: Dictionary = painel.receita.para_dicionario()
	na_tela.erase("id")
	na_tela["ficha"]["nome"] = "Lia"
	_escrever(pasta.path_join("outro_nome.npc.json"), JSON.stringify(na_tela))
	painel.verificar_arquivo()
	_ok(painel.receita.ficha["nome"] == "Lia" and painel.receita.id == id_da_copia and "sem o id" in painel._situacao.text,
		"arquivo reescrito sem o id: a aba guarda e avisa")
	painel.salvar_receita(pasta.path_join("outro_nome.npc.json"))
	_ok(ReceitaNpc.carregar(pasta.path_join("outro_nome.npc.json")).id == id_da_copia, "e devolve ao salvar")
	painel.alternar_favorito()
	painel.sortear_com(4)
	painel._lista_favoritos.item_activated.emit(0)
	_ok(painel.receita.id.is_empty() and painel.receita.ficha["nome"] == "Lia", "do favorito vem outro NPC, sem id")
	painel.salvar_receita(caminho)
	_ok(painel.receita.id == id, "salvo por cima de um NPC que existe, continua sendo ele")
	var v := Lote.new()
	v.iniciar_variacoes(painel.receita, 3, 1)
	var variacao := v.proximo()
	_ok(variacao.id.is_empty() and variacao.modulos == painel.receita.modulos, "variação é outro NPC")

	painel.nova_receita(bases[0])
	_ok(painel.receita.id.is_empty() and painel.receita.modulos.is_empty(), "NPC novo")
	painel.free()
	_apagar_pasta(pasta)
	_blocos_terminados += 1


## O catálogo cresce e perde peças: semente antiga não muda, e peça que saiu ganha substituta. Usa um
## catálogo inventado a partir do registro, sem precisar das peças; só a montagem precisa delas.
func _testar_versoes_do_catalogo(bases: Array[PerfilDeBase]) -> void:
	var pasta := _pasta_de_teste("versoes")
	var do_plugin := VersoesCatalogo.new()
	_ok(do_plugin.erro.is_empty() and do_plugin.atual() >= 1, "registro do plugin: " + do_plugin.erro)
	var perfis := Configuracao.carregar_perfis_de_sorteio()
	for base: PerfilDeBase in bases:
		var instalado := _catalogo_de(base)
		if instalado != null:
			var no_registro := do_plugin._da_versao(base.id, 0).keys()
			var na_pasta := instalado._pecas.keys()
			no_registro.sort()
			na_pasta.sort()
			_ok(no_registro == na_pasta, "%s: peças fora do registro; rode ferramentas/godot/registrar_catalogo.gd" % base.id)
			_ok(base.encaixes.size() > 0 and instalado.peca(na_pasta[0]).medidas["vertices"] > 0, "medidas lidas do catálogo")

		var s := base.sexo
		var original := CatalogoPecas.new(base, pasta, do_plugin)
		var arquivo := pasta.path_join(base.id + ".json")
		DirAccess.make_dir_recursive_absolute(pasta)
		DirAccess.copy_absolute(VersoesCatalogo.ARQUIVO, arquivo)
		var versoes := VersoesCatalogo.new(arquivo)
		var v1 := versoes.atual()
		var de_agora := func() -> Dictionary:
			var tem := {}
			for id: String in versoes._da_versao(base.id, 0):
				tem[id] = versoes._pecas[base.id][id].duplicate(true)
			return tem
		_ok(versoes.registrar([{"base": base.id, "pecas": de_agora.call(), "fora": base.fora_do_sorteio}]).is_empty()
			and versoes.atual() == v1, "nada mudou, nada é gravado")

		# Cresce: uma peça nova em cada encaixe, também nas listas dos perfis, e um encaixe novo no meio.
		var maior := base.duplicate(true) as PerfilDeBase
		maior.encaixes.insert(base.encaixes.find("cabelo") + 1, "chapeu")
		maior.sempre = base.sempre + PackedStringArray(["chapeu"])
		maior.trajes.append({"encaixes": ["cima", "chapeu"], "peso": 5.0})
		var pecas: Dictionary = de_agora.call()
		var novas := PackedStringArray()
		for encaixe: String in maior.encaixes:
			for id: String in ["%s_%s00" % [encaixe, s], "%s_%s99" % [encaixe, s]]:
				novas.append(id)
				pecas[id] = {"encaixe": encaixe}
		var maiores: Array[PerfilDeSorteio] = [null]
		for perfil_npc: PerfilDeSorteio in perfis:
			var p := perfil_npc.duplicate(true) as PerfilDeSorteio
			for encaixe: String in p.pecas:
				p.pecas[encaixe].append_array(Array(novas))
			for traje: Dictionary in p.trajes:
				for encaixe: String in traje["pecas"]:
					traje["pecas"][encaixe].append_array(Array(novas))
			maiores.append(p)
		var resumo := versoes.registrar([{"base": base.id, "pecas": pecas, "fora": base.fora_do_sorteio}])
		_ok(versoes.atual() == v1 + 1 and novas[0] in resumo, "peça nova vira versão nova: " + resumo.left(80))
		versoes = VersoesCatalogo.new(arquivo)
		var crescido := CatalogoPecas.new(maior, pasta, versoes)
		var mudaram := 0
		var usou_nova := 0
		var antes: Array[Dictionary] = []
		for i: int in maiores.size():
			for semente: int in 60:
				var velha := ReceitaNpc.new()
				velha.usar_base(base)
				velha.catalogo = v1
				var a := Sorteador.sortear(velha, semente, original, null if i == 0 else perfis[i - 1]).para_dicionario()
				antes.append(a)
				mudaram += int(Sorteador.sortear(velha, semente, crescido, maiores[i]).para_dicionario() != a)
				velha.catalogo = v1 + 1
				var hoje: ReceitaNpc = Sorteador.sortear(velha, semente, crescido, maiores[i])
				usou_nova += int(hoje.pecas.values().any(func(id: String) -> bool: return novas.has(id)))
		_ok(mudaram == 0, "%s: semente antiga igual com o catálogo maior: %d mudaram em %d" % [base.id, mudaram, antes.size()])
		_ok(usou_nova > antes.size() / 2, "%s: no catálogo novo as peças novas saem: %d" % [base.id, usou_nova])

		# Perde peças: a semente antiga continua dando o mesmo id, e a nova não dá mais.
		var comuns := Array(versoes.ids(base.id, "cima", v1)).filter(func(id: String) -> bool: return not base.fora_do_sorteio.has(id))
		var saiu: String = comuns[0]
		pecas.erase(saiu)
		versoes.registrar([{"base": base.id, "pecas": pecas, "fora": base.fora_do_sorteio}])
		versoes = VersoesCatalogo.new(arquivo)
		var menor := CatalogoPecas.new(maior, pasta, versoes)
		mudaram = 0
		var ainda_sai := 0
		var numero := 0
		for i: int in maiores.size():
			for semente: int in 60:
				var velha := ReceitaNpc.new()
				velha.usar_base(base)
				velha.catalogo = v1
				mudaram += int(Sorteador.sortear(velha, semente, menor, maiores[i]).para_dicionario() != antes[numero])
				velha.catalogo = v1 + 2
				ainda_sai += int(Sorteador.sortear(velha, semente, menor, maiores[i]).pecas.get("cima") == saiu)
				numero += 1
		_ok(mudaram == 0 and ainda_sai == 0, "%s: peça removida: %d mudaram, %d ainda saem" % [base.id, mudaram, ainda_sai])

		# A substituta: mesmo encaixe, do sorteio, gravada, e em cadeia se ela também sair.
		var instaladas: Array[String] = []
		instaladas.assign(pecas.keys())
		var troca := versoes.substituta(base.id, saiu, instaladas)
		_ok(pecas.has(troca) and pecas[troca]["encaixe"] == "cima" and not base.fora_do_sorteio.has(troca),
			"%s: no lugar de %s entra %s" % [base.id, saiu, troca])
		pecas["cima_%s98" % s] = versoes._pecas[base.id][saiu].duplicate(true)
		versoes.registrar([{"base": base.id, "pecas": pecas, "fora": base.fora_do_sorteio}])
		instaladas.append("cima_%s98" % s)
		_ok(versoes.substituta(base.id, saiu, instaladas) == troca, "peça nova mais parecida não troca a substituta já escolhida")
		pecas.erase(troca)
		instaladas.erase(troca)
		versoes.registrar([{"base": base.id, "pecas": pecas, "fora": base.fora_do_sorteio}])
		var segunda := versoes.substituta(base.id, saiu, instaladas)
		_ok(segunda != troca and segunda == versoes.substituta(base.id, troca, instaladas) and pecas.has(segunda), "em cadeia: " + segunda)
		_ok(versoes.substituta(base.id, "nunca_existiu", instaladas).is_empty(), "id que nunca existiu não ganha substituta")
		_escrever(arquivo, "{ oi")
		var quebrado := VersoesCatalogo.new(arquivo)
		_ok(not quebrado.erro.is_empty() and quebrado.registrar([{"base": base.id, "pecas": pecas}]).is_empty()
			and FileAccess.get_file_as_string(arquivo) == "{ oi", "registro ilegível não é gravado por cima")

		# Na montagem, com as peças de verdade: some uma do catálogo.
		if instalado == null:
			continue
		var r := ReceitaNpc.new()
		r.usar_base(base)
		r.vestir("cima", saiu, base)
		r.vestir("baixo", Apoio.peca(base, "baixo", "01"), base)
		Apoio.vestir_o_que_falta(r, base)
		instalado._pecas.erase(saiu)
		instalado._por_encaixe["cima"] = instalado.do_encaixe("cima").filter(func(p: CatalogoPecas.Peca) -> bool: return p.id != saiu)
		var no_lugar := instalado.para_vestir("cima", saiu)
		var montador := Montador.new(instalado)
		while montador.preparar_um(r):
			pass
		var npc := montador.montar(r)
		_ok(npc != null and no_lugar != null and montador._pecas.has(no_lugar.id) and montador.avisos.size() == 1
			and saiu in montador.avisos[0] and no_lugar.id in montador.avisos[0], "aviso claro: %s" % montador.avisos)
		_ok(r.pecas["cima"] == saiu, "a receita guarda o id original")
		var com_a_outra := r.pecas.duplicate()
		com_a_outra["cima"] = no_lugar.id
		var direta: ReceitaNpc = ReceitaNpc.de_dicionario(r.para_dicionario())
		direta.pecas = com_a_outra
		var npc_b := montador.montar(direta)
		var malhas := func(n: Node3D) -> Array:
			return _esqueleto(n).get_children().map(func(no: Node) -> Mesh: return no.mesh if no is MeshInstance3D else null)
		var das_pecas: Array = malhas.call(npc).filter(func(m: Mesh) -> bool: return malhas.call(npc_b).has(m))
		_ok(montador.avisos.is_empty() and malhas.call(npc).size() == malhas.call(npc_b).size() and das_pecas.size() >= 2,
			"veste a substituta como se fosse ela")
		npc.free()
		npc_b.free()
	# O campo na receita e no DNA.
	var r2 := ReceitaNpc.new()
	r2.usar_base(bases[0])
	var codigo_1 := Dna.codificar(r2, bases)
	r2.catalogo = 3
	_ok(Dna.decodificar(Dna.codificar(r2, bases), bases)["receita"].catalogo == 3 and Dna.decodificar(codigo_1, bases)["receita"].catalogo == 1,
		"o DNA leva a versão do catálogo")
	_ok(ReceitaNpc.de_dicionario({"base": "x", "catalogo": "a"}).avisos.size() == 1, "catálogo que não é número")
	if _catalogo_de(bases[0]) != null:
		_ok(Lote.new().gerar({"quantidade": 2, "catalogo": 1})[0].catalogo == 1, "lote com a versão pedida")
	_apagar_pasta(pasta)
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
	_ok(Apoio.mesma_receita(ReceitaNpc.carregar(caminhos[0]).para_dicionario(), primeiro.para_dicionario()), "a receita salva")

	aba.abrir(0)
	_ok(Apoio.mesma_receita(painel.receita.para_dicionario(), primeiro.para_dicionario()) and not painel.tem_mudancas()
		and painel._abas_direita.current_tab == 0 and painel.previa.personagem() != null, "abrir um salvo")
	aba.abrir(3)
	_ok(painel.receita.para_dicionario() == aba.itens()[3]["receita"].para_dicionario() and painel.tem_mudancas(),
		"abrir um ainda não salvo")
	aba.abrir(1)
	_ok(Apoio.mesma_receita(painel.receita.para_dicionario(), aba.itens()[1]["receita"].para_dicionario())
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


## Um desfazer de mentira, com a mesma cara do EditorUndoRedoManager, para conferir o Ctrl+Z sem editor.
class DesfazerFalso extends RefCounted:
	var historico: Array[Dictionary] = []
	var posicao := 0
	var _atual: Dictionary = {}

	func create_action(nome: String, juntar: int = 0, _contexto: Object = null, _inverso: bool = false, _marcar: bool = true) -> void:
		_atual = {"nome": nome, "juntar": juntar, "do": [], "undo": []}

	func add_do_method(objeto: Object, metodo: StringName, argumento: Variant = null) -> void:
		_atual["do"].append([objeto, metodo, argumento])

	func add_undo_method(objeto: Object, metodo: StringName, argumento: Variant = null) -> void:
		_atual["undo"].append([objeto, metodo, argumento])

	func commit_action() -> void:
		historico.resize(posicao)
		if _atual["juntar"] == UndoRedo.MERGE_ENDS and not historico.is_empty() and historico[-1]["nome"] == _atual["nome"]:
			historico[-1]["do"] = _atual["do"]
		else:
			historico.append(_atual)
			posicao += 1
		_rodar(_atual["do"])

	func desfazer() -> void:
		if posicao > 0:
			posicao -= 1
			_rodar(historico[posicao]["undo"])

	func refazer() -> void:
		if posicao < historico.size():
			_rodar(historico[posicao]["do"])
			posicao += 1

	func _rodar(chamadas: Array) -> void:
		for c: Array in chamadas:
			c[0].call(c[1], c[2])


## Editar um módulo: tirar, mover, renomear e mudar o tipo de campos, copiar, trocar por outro de mesmo id,
## e ler o que o NPC tem sem estragar. Tudo no núcleo, sem tela.
func _testar_edicao_de_modulos() -> void:
	var m := DefinicaoModulo.new()
	m.id = "tropa"
	m.nome = "Tropa"
	for nome: String in ["Soldados", "Moral", "Comandante", "Lema"]:
		m.adicionar_campo(nome)
	var ids := func(d: DefinicaoModulo) -> Array: return d.campos.map(func(c: Dictionary) -> String: return c["id"])
	_ok(m.mover_campo("lema", -1) and ids.call(m) == ["soldados", "moral", "lema", "comandante"], "mover para cima")
	_ok(m.mover_campo("soldados", 5) and ids.call(m) == ["moral", "lema", "comandante", "soldados"], "mover passa do fim: para no fim")
	_ok(not m.mover_campo("soldados", 1) and not m.mover_campo("moral", -1) and not m.mover_campo("x", 1), "não anda além das pontas")
	_ok(m.remover_campo("lema") and not m.remover_campo("lema") and ids.call(m) == ["moral", "comandante", "soldados"], "tirar campo")
	_ok(m.renomear_campo("moral", "Ânimo da tropa").is_empty() and m.campo("moral")["nome"] == "Ânimo da tropa"
		and not m.renomear_campo("moral", "  ").is_empty() and not m.renomear_campo("moral", "a\nb").is_empty()
		and not m.renomear_campo("nada", "x").is_empty() and m.campo("moral")["nome"] == "Ânimo da tropa", "renomear mantém o id")
	m.campo("soldados").merge({"minimo": 0, "maximo": 9})
	_ok(m.mudar_tipo("soldados", "numero").is_empty() and m.campo("soldados").has("minimo")
		and m.mudar_tipo("soldados", "lista").is_empty() and not m.campo("soldados").has("minimo")
		and not m.campo("soldados").has("maximo") and not m.mudar_tipo("soldados", "codigo").is_empty()
		and m.campo("soldados")["tipo"] == "lista", "mudar tipo: limites só em número")
	var c := m.duplicar() as DefinicaoModulo
	c.campos[0]["nome"] = "Outro"
	c.desconhecidos["x"] = 1
	_ok(m.campos[0]["nome"] != "Outro" and m.desconhecidos.is_empty() and not c.e_igual_a(m) and m.e_igual_a(m.duplicar()),
		"duplicar não divide nada com o original")
	var mais_nova := m.duplicar()
	mais_nova.versao = 7
	_ok(m.e_igual_a(mais_nova), "a versão não conta para ser igual")

	# Copiar um módulo (a tela usa para mudar um exemplo).
	var pasta := _pasta_de_teste("modulos_edicao")
	var b := BibliotecaModulos.new(pasta)
	var vida := b.copiar("vida")
	_ok(vida.id == "vida_copia" and vida.nome == "Vida (cópia)" and vida.versao == 1 and vida.campos == b.modulo("vida").campos
		and b.modulo("vida_copia") == null and b.copiar("nada") == null, "copiar: outro id, ainda não salvo")
	vida.campos[0]["nome"] = "Parentes"
	_ok(b.salvar(vida).is_empty() and b.modulo("vida").campos[0]["nome"] == "Família" and not b.e_de_exemplo("vida_copia")
		and b.modulo("vida_copia").campos[0]["nome"] == "Parentes", "salvar a cópia não mexe no exemplo")
	var grande := b.modulo("vida_copia")
	grande.nome = "N".repeat(DefinicaoModulo.NOME_MAXIMO)
	b.salvar(grande)
	_ok(b.copiar("vida_copia").conferir().is_empty(), "copiar de nome comprido continua válido: %s" % b.copiar("vida_copia").conferir())

	# Trocar por um importado de versão menor nunca baixa a versão.
	var tres := b.modulo("vida_copia")
	tres.adicionar_campo("Mais um")
	b.salvar(tres)
	tres.adicionar_campo("E outro")
	b.salvar(tres)
	var velho := b.modulo("vida_copia")
	var versao_boa := velho.versao
	velho.versao = 1
	velho.campos.pop_back()
	var lido := b.importar_texto(JSON.stringify(velho.para_dicionario()), true)
	_ok(lido["erro"].is_empty() and b.modulo("vida_copia").versao == versao_boa + 1,
		"importar por cima de versão maior: sobe, não baixa: %d" % b.modulo("vida_copia").versao)
	var igual := b.modulo("vida_copia")
	var antes_versao := igual.versao
	igual.versao = 1
	_ok(b.importar_texto(JSON.stringify(igual.para_dicionario()), true)["erro"].is_empty() and b.modulo("vida_copia").versao == antes_versao,
		"importar igual não sobe a versão")

	# O que o NPC tem.
	var tropa := DefinicaoModulo.new()
	tropa.id = "tropa"
	tropa.nome = "Tropa"
	tropa.adicionar_campo("Soldados", "numero")
	tropa.adicionar_campo("Lema")
	var modulos := {}
	_ok(ValoresModulos.situacao(modulos, "tropa", tropa) == "formato" or ValoresModulos.situacao(modulos, "tropa", tropa) == "ok",
		"situação de módulo que o NPC ainda não tem não quebra")
	_ok(ValoresModulos.situacao(modulos, "tropa", null) == "nao_instalado", "situação: sem definição")
	ValoresModulos.adicionar(modulos, tropa)
	_ok(ValoresModulos.situacao(modulos, "tropa", tropa) == "ok" and ValoresModulos.preenchidos(modulos, "tropa") == 0, "recém-posto: nada preenchido")
	ValoresModulos.definir(modulos, tropa, "soldados", 30)
	ValoresModulos.definir(modulos, tropa, "lema", "Avante")
	ValoresModulos.definir_livre(modulos, "tropa", "Bandeira", "azul")
	_ok(ValoresModulos.preenchidos(modulos, "tropa") == 3 and ValoresModulos.preenchidos(modulos, "naves") == 0, "preenchidos conta campos e livres")
	_ok(ValoresModulos.definir(modulos, tropa, "soldados", null).is_empty() and not modulos["tropa"]["campos"].has("soldados")
		and not ValoresModulos.definir(modulos, tropa, "inexistente", null).is_empty()
		and ValoresModulos.definir({}, tropa, "soldados", null).is_empty(), "null limpa o campo, de qualquer tipo, sem criar módulo")
	ValoresModulos.definir(modulos, tropa, "soldados", 30)
	tropa.remover_campo("lema")
	_ok(ValoresModulos.orfaos(modulos, tropa) == PackedStringArray(["lema"]) and ValoresModulos.valor(modulos, "tropa", "lema") == "Avante",
		"campo tirado do módulo: o valor continua no NPC")
	_ok(not ValoresModulos.conferir(modulos, [tropa]).is_empty(), "e a conferência avisa")
	ValoresModulos.tirar_valor(modulos, "tropa", "lema")
	_ok(ValoresModulos.orfaos(modulos, tropa).is_empty() and ValoresModulos.valor(modulos, "tropa", "soldados") == 30, "tirar o valor órfão só tira ele")
	var versao_nova := {"tropa": {"versao": 9, "campos": {}}}
	var estranho := {"tropa": [1, 2], "livre_ruim": {"campos": {}, "livres": 5}}
	_ok(ValoresModulos.situacao(versao_nova, "tropa", tropa) == "mais_nova" and ValoresModulos.situacao(estranho, "tropa", tropa) == "formato"
		and ValoresModulos.situacao(estranho, "livre_ruim", tropa) == "formato", "situação: versão mais nova e formato estranho")
	_ok(ValoresModulos.como_texto(true) == "sim" and ValoresModulos.como_texto(["a", 2]) == "a, 2" and ValoresModulos.como_texto(null) == "null"
		and ValoresModulos.como_texto("x".repeat(500), 10) == "xxxxxxxxxx..." and ValoresModulos.como_texto({"a": 1}) == "{\"a\":1}",
		"como_texto")
	_ok(ValoresModulos.numero_de_texto(" 12 ") == 12 and ValoresModulos.numero_de_texto("-2,5") == -2.5 and ValoresModulos.numero_de_texto("1.5") == 1.5
		and ValoresModulos.numero_de_texto("abc") == null and ValoresModulos.numero_de_texto("") == null and ValoresModulos.numero_de_texto("-") == null
		and ValoresModulos.numero_de_texto("1".repeat(20)) == null, "número digitado")
	_apagar_pasta(pasta)
	_blocos_terminados += 1


## A tela que cria, copia, importa, exporta e apaga módulos, com o desfazer. Só o que a tela faz: os
## arquivos são da biblioteca, já testada acima.
func _testar_tela_de_modulos() -> void:
	var pasta := _pasta_de_teste("tela_modulos")
	DirAccess.make_dir_recursive_absolute(pasta)
	var tela := ModulosPainel.new()
	var desfazer := DesfazerFalso.new()
	tela.undo = desfazer
	var salvos := [0]
	tela.mudou.connect(func() -> void: salvos[0] += 1)
	root.add_child(tela)
	var biblioteca := BibliotecaModulos.new(pasta)
	var do_npc := {"modulos": {}}
	tela.configurar(biblioteca, func() -> Dictionary: return do_npc["modulos"])
	_ok(tela._lista.item_count == 2 and tela._lista.get_item_text(0) == "Equipamento (exemplo)" and not tela._editor.visible, "lista: os dois de exemplo")

	# Exemplo: só leitura, copia-se.
	tela.abrir("vida")
	_ok(tela.rascunho().id == "vida" and tela.somente_leitura() and tela._editor.visible and tela._botao_apagar.disabled
		and tela._botao_salvar.disabled and not tela._botao_copiar.disabled, "exemplo abre só para ler")
	tela.mudar_nome("Outro")
	_ok(tela.adicionar_campo("Novo") == "" and tela.rascunho().nome == "Vida" and tela.situacao().contains("Copiar"), "exemplo não muda")
	tela.pedir_apagar()
	_ok(not tela._dialogo_apagar.visible and biblioteca.modulo("vida") != null, "exemplo não se apaga")
	tela.copiar()
	_ok(tela.rascunho().id == "vida_copia" and tela.rascunho().nome == "Vida (cópia)" and not tela.somente_leitura() and tela.aberto().is_empty()
		and tela.tem_mudancas() and biblioteca.modulo("vida_copia") == null and tela.rascunho().campos.size() == 6,
		"copiar um de exemplo: rascunho novo com os mesmos campos")
	tela.descartar()
	_ok(tela.rascunho() == null, "descartar a cópia")
	tela.novo()
	_ok(tela.rascunho().nome == "Novo módulo" and tela.rascunho().campos.is_empty() and tela.tem_mudancas() and tela._editor.visible, "módulo em branco")
	tela.mudar_nome("Tropa")
	_ok(tela.adicionar_campo("Soldados", "numero") == "soldados" and tela.adicionar_campo("Soldados") == "soldados_2"
		and tela.adicionar_campo("  ") == "" and tela.adicionar_campo("Lema") == "lema", "campos novos")
	tela.mudar_limite("soldados", "minimo", "0")
	tela.mudar_limite("soldados", "maximo", "1000")
	tela.mudar_limite("soldados", "maximo", "mil")
	_ok(tela.rascunho().campo("soldados")["minimo"] == 0 and tela.rascunho().campo("soldados")["maximo"] == 1000
		and tela.situacao().contains("esperava número"), "limites do número")
	tela.mudar_opcoes("lema", "Avante\n\n Por todos \n")
	tela.mudar_dica("lema", "Grito de guerra")
	tela.mudar_tipo("soldados_2", "sim_nao")
	tela.renomear_campo("soldados_2", "Veteranos")
	tela.mover_campo("lema", -2)
	_ok(tela.rascunho().campos.map(func(c: Dictionary) -> String: return c["id"]) == ["lema", "soldados", "soldados_2"]
		and tela.rascunho().campo("lema")["opcoes"] == ["Avante", "Por todos"] and tela.rascunho().campo("lema")["dica"] == "Grito de guerra"
		and tela.rascunho().campo("soldados_2")["nome"] == "Veteranos" and tela.rascunho().campo("soldados_2")["tipo"] == "sim_nao",
		"opções, dica, tipo, nome e ordem")
	_ok(tela._caixa_campos.get_child_count() == 3 and tela._linhas["soldados"].has("minimo") and not tela._linhas["soldados_2"].has("opcoes"),
		"a tela tem um cartão por campo, com o que cada tipo pede")

	# Desfazer: tirar um campo e trazer de volta; digitar vira um desfazer só.
	var antes := tela.rascunho().duplicar()
	do_npc["modulos"] = {"tropa": {"versao": 1, "campos": {"lema": "Avante"}}}
	tela.copiar()
	_ok(tela.rascunho().nome == "Tropa (cópia)" and tela.aberto().is_empty(), "copiar de um rascunho novo copia o que está na tela")
	desfazer.desfazer()
	_ok(tela.rascunho().e_igual_a(antes) and tela.rascunho().id == antes.id, "Ctrl+Z desfaz a cópia")
	tela.descartar()
	_ok(tela.rascunho() == null and not tela._editor.visible, "descartar o novo fecha")
	desfazer.desfazer()
	_ok(tela.rascunho() != null and tela.rascunho().e_igual_a(antes), "Ctrl+Z traz de volta o que foi descartado")
	tela.remover_campo("lema")
	_ok(tela.rascunho().campo("lema").is_empty() and tela._caixa_campos.get_child_count() == 2 and tela.situacao().contains("Ctrl+Z")
		and tela.situacao().contains("guardam o valor"), "tirar campo: avisa que o valor fica guardado")
	desfazer.desfazer()
	_ok(not tela.rascunho().campo("lema").is_empty() and tela.rascunho().e_igual_a(antes) and tela._caixa_campos.get_child_count() == 3,
		"Ctrl+Z traz o campo de volta")
	desfazer.refazer()
	_ok(tela.rascunho().campo("lema").is_empty(), "refazer tira de novo")
	desfazer.desfazer()
	var passos := desfazer.posicao
	for letras: String in ["T", "Tr", "Tro", "Trop", "Tropa 2"]:
		tela._campo_nome.text = letras
		tela._campo_nome.text_changed.emit(letras)
	_ok(desfazer.posicao == passos + 1 and tela.rascunho().nome == "Tropa 2", "digitar o nome é um desfazer só")
	desfazer.desfazer()
	_ok(tela.rascunho().nome == "Tropa" and tela._campo_nome.text == "Tropa", "e volta ao nome de antes: %s" % tela._campo_nome.text)

	# Salvar.
	_ok(tela.salvar().is_empty() and tela.aberto() == "tropa" and not tela.tem_mudancas() and biblioteca.modulo("tropa").campos.size() == 3
		and FileAccess.file_exists(pasta.path_join("tropa.modulo.json")) and salvos[0] == 1 and tela._lista.item_count == 3,
		"salvar: o id sai do nome")
	tela.mudar_nome("Tropa do Norte")
	_ok(tela.rascunho().id == "tropa" and tela.tem_mudancas() and biblioteca.modulo("tropa").nome == "Tropa", "mudar o nome não muda o id")
	tela.adicionar_campo("Cavalos", "numero")
	_ok(tela.salvar().is_empty() and biblioteca.modulo("tropa").versao == 2 and biblioteca.modulo("tropa").nome == "Tropa do Norte",
		"campo novo: versão sobe ao salvar")
	tela.mudar_nome("")
	_ok(not tela.salvar().is_empty() and biblioteca.modulo("tropa").nome == "Tropa do Norte" and tela.situacao().begins_with("Não salvei"),
		"módulo sem nome não grava, e a tela diz por quê")
	tela.descartar()
	_ok(tela.rascunho().nome == "Tropa do Norte" and not tela.tem_mudancas(), "descartar volta ao salvo")

	# Abrir outro com mudança não salva pergunta.
	tela.mudar_descricao("rascunho")
	tela.abrir("equipamento")
	_ok(tela._dialogo_descartar.visible and tela.rascunho().id == "tropa", "mudança não salva: pergunta antes de abrir outro")
	tela._dialogo_descartar.confirmed.emit()
	_ok(tela.rascunho().id == "equipamento" and tela.somente_leitura(), "confirmado: abre o outro")
	tela._dialogo_descartar.hide()

	# Exportar e importar.
	var troca := _pasta_de_teste("tela_troca")
	DirAccess.make_dir_recursive_absolute(troca)
	tela.abrir("tropa")
	_ok(tela.exportar_para(troca.path_join("tropa_norte")).is_empty() and FileAccess.file_exists(troca.path_join("tropa_norte.modulo.json")), "exportar")
	tela.copiar()
	_ok(tela.exportar_para(troca.path_join("x")) != "" and tela.situacao().contains("Salve"), "novo, não salvo: não exporta")
	desfazer.desfazer()
	var salvos_antes: int = salvos[0]
	for ruim: String in ["{ oi", "[1]", "{\"formato\": \"outro\"}"]:
		_escrever(troca.path_join("ruim.modulo.json"), ruim)
		tela.importar_arquivo(troca.path_join("ruim.modulo.json"))
		_ok(tela.situacao().begins_with("Não importei ruim.modulo.json: ") and tela.situacao().length() < 200 and salvos[0] == salvos_antes
			and biblioteca.modulos().size() == 3, "erro de importação em texto claro: %s" % tela.situacao())
	tela.importar_arquivo(troca.path_join("nao_existe.modulo.json"))
	_ok(tela.situacao().begins_with("Não importei") and salvos[0] == salvos_antes, "arquivo que não existe")
	tela.importar_arquivo(troca.path_join("tropa_norte.modulo.json"))
	_ok(tela._dialogo_substituir.visible and tela._dialogo_substituir.dialog_text.contains("Já existe") and salvos[0] == salvos_antes
		and biblioteca.modulos().size() == 3, "id repetido: pergunta, sem trocar")
	tela._dialogo_substituir.hide()
	var de_fora: Dictionary = biblioteca.modulo("tropa").para_dicionario()
	de_fora["id"] = "fama"
	de_fora["nome"] = "[b]Fama[/b] [url=x]clique[/url]"
	de_fora["descricao"] = "[color=red]texto de terceiros[/color]"
	de_fora["campos"][0]["nome"] = "[b]Pontos[/b]"
	_escrever(troca.path_join("fama.modulo.json"), JSON.stringify(de_fora))
	tela.importar_arquivo(troca.path_join("fama.modulo.json"))
	_ok(biblioteca.modulo("fama") != null and tela.rascunho().id == "fama" and salvos[0] == salvos_antes + 1 and tela._lista.item_count == 4
		and tela.situacao().begins_with("Importei"), "importar: entra e abre")
	_ok(tela._lista.get_item_text(tela._lista.get_selected_items()[0]).begins_with("[b]Fama[/b]"), "o nome de terceiros aparece como texto, sem formatação")
	de_fora["nome"] = "Fama 2"
	_escrever(troca.path_join("fama.modulo.json"), JSON.stringify(de_fora))
	tela.importar_arquivo(troca.path_join("fama.modulo.json"))
	_ok(tela._dialogo_substituir.visible and biblioteca.modulo("fama").nome.begins_with("[b]"), "repetido: pergunta")
	tela._dialogo_substituir.confirmed.emit()
	_ok(biblioteca.modulo("fama").nome == "Fama 2" and tela.rascunho().nome == "Fama 2", "confirmado: substitui e a tela mostra o novo")
	tela._dialogo_substituir.hide()
	_ok(_nos_do_tipo(tela, "RichTextLabel").is_empty(), "a tela de módulos não usa RichTextLabel")

	# Apagar.
	tela.abrir("fama")
	tela.pedir_apagar()
	_ok(tela._dialogo_apagar.visible and FileAccess.file_exists(pasta.path_join("fama.modulo.json")), "apagar pergunta antes")
	tela._dialogo_apagar.confirmed.emit()
	_ok(not FileAccess.file_exists(pasta.path_join("fama.modulo.json")) and tela.rascunho() == null and biblioteca.modulo("fama") == null
		and tela._lista.item_count == 3, "apagado")
	tela._dialogo_apagar.hide()
	tela.reler()
	_ok(biblioteca.modulos().size() == 3 and tela.situacao().contains("3 módulos"), "reler")
	_escrever(pasta.path_join("estragado.modulo.json"), "{ oi")
	tela.reler()
	_ok(tela._erros_de_leitura.visible and tela._erros_de_leitura.text.contains("estragado"), "arquivo que não dá para ler aparece na tela")

	# Cabe e rola em painel estreito.
	var estreito := Control.new()
	estreito.size = Vector2(360, 600)
	root.add_child(estreito)
	root.remove_child(tela)
	estreito.add_child(tela)
	tela.abrir("tropa")
	tela.adicionar_campo("Um nome de campo bem comprido que não cabe numa linha estreita", "lista")
	tela.mudar_nome("N".repeat(80))
	_ok(tela.get_combined_minimum_size().x <= 370, "tela de módulos num painel de 360 px: largura mínima %s" % tela.get_combined_minimum_size().x)
	_ok(tela.get_child(0) is ScrollContainer and (tela.get_child(0) as ScrollContainer).horizontal_scroll_mode
		== ScrollContainer.SCROLL_MODE_DISABLED, "rola na vertical")
	estreito.free()
	_apagar_pasta(pasta)
	_apagar_pasta(troca)
	_blocos_terminados += 1


func _nos_do_tipo(no: Node, tipo: String) -> Array[Node]:
	var achados: Array[Node] = []
	if no.is_class(tipo):
		achados.append(no)
	for filho: Node in no.get_children(true):
		achados.append_array(_nos_do_tipo(filho, tipo))
	return achados


func _textos_dos_rotulos(no: Node) -> Array[String]:
	var textos: Array[String] = []
	for rotulo: Node in _nos_do_tipo(no, "Label"):
		textos.append((rotulo as Label).text)
	return textos


## Escolher módulos no NPC e preencher: sempre pelo desfazer, sem mexer na aparência, sem perder o que
## esta versão não conhece.
func _testar_modulos_no_npc(bases: Array[PerfilDeBase]) -> void:
	if bases.any(func(p: PerfilDeBase) -> bool: return _catalogo_de(p) == null):
		_blocos_terminados += 1
		return
	var pasta := _pasta_de_teste("npc_modulos")
	DirAccess.make_dir_recursive_absolute(pasta)
	var tropa := DefinicaoModulo.new()
	tropa.id = "tropa"
	tropa.nome = "Tropa [b]forte[/b]"
	tropa.descricao = "[color=red]Soldados e afins"
	tropa.adicionar_campo("Soldados", "numero")
	tropa.campos[0].merge({"minimo": 0, "maximo": 100})
	tropa.adicionar_campo("Lema", "texto", PackedStringArray(["Avante", "Por todos"]))
	tropa.adicionar_campo("Hino", "texto_longo")
	tropa.adicionar_campo("Veterana", "sim_nao")
	tropa.adicionar_campo("Armas", "lista", PackedStringArray(["espada", "arco"]))
	_ok(BibliotecaModulos.new(pasta).salvar(tropa).is_empty(), "módulo de teste")

	var painel := Painel.new()
	painel.arquivo_historico = pasta.path_join("historico.json")
	painel.arquivo_favoritos = pasta.path_join("favoritos.json")
	painel.pasta_modulos = pasta
	var desfazer := DesfazerFalso.new()
	painel.undo = desfazer
	root.add_child(painel)
	painel.ao_abrir()
	painel.sortear_com(11)
	painel.escrever_ficha("nome", "Teste")
	painel.travar("cabelo", true)
	var tab := painel.modulos_npc
	var aparencia := func() -> Dictionary:
		var d: Dictionary = painel.receita.para_dicionario()
		d.erase("modulos")
		return d
	var base: Dictionary = aparencia.call()
	var dna_antes := painel.codigo_dna()
	_ok(painel.modulos_tela.undo == desfazer and tab.total() == 0 and painel.receita.modulos.is_empty(), "o NPC novo não usa módulo")
	_ok(tab._escolha.item_count == 4, "escolher: três módulos para usar (Equipamento, Tropa, Vida) e o aviso: %d" % tab._escolha.item_count)

	# Usar.
	var passos := desfazer.posicao
	for i: int in tab._escolha.item_count:
		if tab._escolha.get_item_metadata(i) == "tropa":
			tab._escolha.select(i)
	tab._botao_usar.pressed.emit()
	_ok(painel.receita.modulos.has("tropa") and tab.total() == 1 and desfazer.posicao == passos + 1 and tab._escolha.item_count == 3,
		"usar o módulo: entra no NPC, sai da lista de escolha")
	_ok(tab.controle("tropa", "soldados") is LineEdit and tab.controle("tropa", "hino") is TextEdit and tab.controle("tropa", "veterana") is OptionButton
		and tab.controle("tropa", "armas") is TextEdit and tab.controle("tropa", "lema") is LineEdit, "um controle de cada tipo")
	desfazer.desfazer()
	_ok(painel.receita.modulos.is_empty() and tab.total() == 0, "Ctrl+Z tira o módulo que entrou")
	desfazer.refazer()

	# Preencher: texto livre, sugestão, número, sim/não, lista e texto longo, pelos controles de verdade.
	var lema: LineEdit = tab.controle("tropa", "lema")
	lema.text = "Nenhuma das sugestões"
	lema.text_changed.emit(lema.text)
	_ok(ValoresModulos.valor(painel.receita.modulos, "tropa", "lema") == "Nenhuma das sugestões", "texto livre vale")
	var menu: PopupMenu = (lema.get_parent().get_child(1) as MenuButton).get_popup()
	menu.id_pressed.emit(1)
	_ok(ValoresModulos.valor(painel.receita.modulos, "tropa", "lema") == "Por todos" and lema.text == "Por todos", "sugestão escolhida no menu")
	var soldados: LineEdit = tab.controle("tropa", "soldados")
	var erro_soldados: Label = soldados.get_parent().get_parent().get_child(2)
	soldados.text = "250"
	soldados.text_changed.emit("250")
	_ok(ValoresModulos.valor(painel.receita.modulos, "tropa", "soldados") == null and soldados.text == "250" and erro_soldados.visible
		and erro_soldados.text.contains("fora do limite"), "número fora do limite: mostra o motivo e não grava")
	for digitado: String in ["7", "75", "75,5"]:
		soldados.text = digitado
		soldados.text_changed.emit(digitado)
	_ok(ValoresModulos.valor(painel.receita.modulos, "tropa", "soldados") == 75.5 and soldados.text == "75,5" and not erro_soldados.visible,
		"número com vírgula; o texto digitado fica como está")
	soldados.text = ""
	soldados.text_changed.emit("")
	_ok(ValoresModulos.valor(painel.receita.modulos, "tropa", "soldados") == null and not painel.receita.modulos["tropa"]["campos"].has("soldados"),
		"número apagado sai da receita")
	soldados.text = "12"
	soldados.text_changed.emit("12")
	var veterana: OptionButton = tab.controle("tropa", "veterana")
	veterana.select(2)
	veterana.item_selected.emit(2)
	_ok(ValoresModulos.valor(painel.receita.modulos, "tropa", "veterana") == false, "não é diferente de vazio")
	var armas: TextEdit = tab.controle("tropa", "armas")
	armas.text = "espada\n\nlança\n"
	armas.text_changed.emit()
	var hino: TextEdit = tab.controle("tropa", "hino")
	hino.text = "Linha 1\nLinha 2"
	hino.text_changed.emit()
	_ok(ValoresModulos.valor(painel.receita.modulos, "tropa", "armas") == ["espada", "lança"]
		and ValoresModulos.valor(painel.receita.modulos, "tropa", "hino") == "Linha 1\nLinha 2" and hino.text == "Linha 1\nLinha 2",
		"lista e texto longo")
	_ok(aparencia.call() == base and painel.codigo_dna() != dna_antes, "mexer em módulo não muda aparência, semente, travas nem ficha")
	_ok(painel.preencher_modulo("tropa", "soldados", "muitos") != "" and painel.preencher_modulo("tropa", "nao_tem", "x") != ""
		and painel.preencher_modulo("nada", "x", "y") != "", "valor que não serve é recusado")

	# Desfazer de digitação: um passo por campo.
	desfazer.desfazer()
	_ok(ValoresModulos.valor(painel.receita.modulos, "tropa", "armas") == ["espada", "lança"] and ValoresModulos.valor(painel.receita.modulos, "tropa", "hino") == null
		and hino.text == "", "Ctrl+Z desfaz o texto longo, e a caixa acompanha")
	desfazer.desfazer()
	_ok(ValoresModulos.valor(painel.receita.modulos, "tropa", "armas") == null and armas.text == "", "Ctrl+Z desfaz a lista")
	desfazer.refazer()
	desfazer.refazer()

	# Campo livre: sempre pode acrescentar.
	var livre_nome := tab._caixa.find_children("*", "LineEdit", true, false).filter(func(l: LineEdit) -> bool: return l.placeholder_text == "novo campo livre")[0] as LineEdit
	var livre_texto := tab._caixa.find_children("*", "LineEdit", true, false).filter(func(l: LineEdit) -> bool: return l.placeholder_text == "texto")[0] as LineEdit
	livre_nome.text = "Bandeira"
	livre_texto.text = "azul"
	(livre_texto.get_parent().get_child(2) as Button).pressed.emit()
	_ok(ValoresModulos.livres(painel.receita.modulos, "tropa") == {"Bandeira": "azul"} and tab.controle("tropa", "livre:Bandeira") != null, "campo livre acrescentado")
	var livre: LineEdit = tab.controle("tropa", "livre:Bandeira")
	livre.text = "vermelha"
	livre.text_changed.emit("vermelha")
	_ok(ValoresModulos.livres(painel.receita.modulos, "tropa") == {"Bandeira": "vermelha"}, "campo livre mudado")
	_ok(painel.escrever_livre("tropa", " ", "x") != "" and painel.escrever_livre("naves", "a", "b") != "", "campo livre sem nome ou em módulo que o NPC não usa")
	var livres_antes: Dictionary = painel.receita.modulos["tropa"].duplicate(true)
	livre.text = ""
	livre.text_changed.emit("")
	_ok(ValoresModulos.livres(painel.receita.modulos, "tropa").is_empty() and "Ctrl+Z" in painel._situacao.text, "campo livre esvaziado sai, e a aba avisa")
	desfazer.desfazer()
	_ok(painel.receita.modulos["tropa"] == livres_antes, "Ctrl+Z traz o campo livre de volta")

	# Tirar módulo com valores: pergunta, avisa, e o desfazer traz tudo de volta.
	var cheio: Dictionary = painel.receita.modulos.duplicate(true)
	tab.tirar_pedido.emit("tropa")
	_ok(painel._dialogo_tirar_modulo.visible and painel.receita.modulos == cheio and "valores" in painel._dialogo_tirar_modulo.dialog_text,
		"tirar módulo com valores: pergunta e não tira")
	painel._dialogo_tirar_modulo.hide()
	painel._dialogo_tirar_modulo.confirmed.emit()
	_ok(not painel.receita.modulos.has("tropa") and tab.total() == 0 and "valores saíram" in painel._situacao.text and "Ctrl+Z" in painel._situacao.text,
		"confirmado: sai, e a aba avisa")
	desfazer.desfazer()
	_ok(painel.receita.modulos == cheio and ValoresModulos.valor(painel.receita.modulos, "tropa", "lema") == "Por todos"
		and (tab.controle("tropa", "lema") as LineEdit).text == "Por todos", "Ctrl+Z traz o módulo e tudo o que estava preenchido")
	_ok(aparencia.call() == base, "a aparência continua a mesma")

	# Módulo sem nada preenchido sai sem perguntar.
	painel.usar_modulo("vida")
	painel.tirar_modulo("vida")
	_ok(not painel.receita.modulos.has("vida") and not painel._dialogo_tirar_modulo.visible, "vazio sai sem perguntar")

	# O módulo muda depois que o NPC já o usa: campo que sai fica guardado e aparece.
	var tropa2 := BibliotecaModulos.new(pasta).modulo("tropa")
	tropa2.remover_campo("lema")
	_ok(painel.biblioteca.salvar(tropa2).is_empty(), "módulo salvo sem o campo lema")
	painel.modulos_tela.mudou.emit()
	_ok(tab.controle("tropa", "lema") == null and ValoresModulos.valor(painel.receita.modulos, "tropa", "lema") == "Por todos"
		and not _textos_dos_rotulos(tab).filter(func(t: String) -> bool: return t.begins_with("lema: Por todos")).is_empty()
		and not tab._avisos.text.is_empty(), "campo tirado do módulo: o valor aparece como guardado, com aviso")
	var com_orfao: Dictionary = painel.receita.modulos.duplicate(true)
	tab.orfao_pedido.emit("tropa", "lema")
	_ok(ValoresModulos.valor(painel.receita.modulos, "tropa", "lema") == null and "Ctrl+Z" in painel._situacao.text, "tirar o valor órfão avisa")
	desfazer.desfazer()
	_ok(painel.receita.modulos == com_orfao, "Ctrl+Z traz o valor órfão")

	# Desconhecido, de versão mais nova ou em formato estranho: aparece como tal, não se mexe, é mantido ao salvar.
	var estranhos := {
		"naves": {"versao": 1, "campos": {"motor": "V8"}, "extra": [1, 2]},
		"tropa": {"versao": 9, "campos": {"lema": "Do futuro", "soldados": 5}, "novidade": {"a": 1}},
		"lista_estranha": [1, 2, {"a": 3}],
		"vida": [1, 2],
	}
	var dados: Dictionary = painel.receita.para_dicionario()
	dados["modulos"] = estranhos.duplicate(true)
	painel._mudar("Teste", ReceitaNpc.de_dicionario(dados))
	_ok(tab.total() == 4 and tab.controle("tropa", "soldados") == null and tab.controle("naves", "motor") == null, "só leitura: nenhum campo editável")
	var rotulos := _textos_dos_rotulos(tab)
	_ok(rotulos.any(func(t: String) -> bool: return t.begins_with("Módulo não instalado")) and rotulos.any(func(t: String) -> bool: return "versão 9" in t)
		and rotulos.any(func(t: String) -> bool: return t.begins_with("O que o NPC tem neste módulo está num formato")), "aparecem como não instalado, mais novo e estranho")
	var arquivo := pasta.path_join("estranho.npc.json")
	painel.salvar_receita(arquivo)
	var salvo := ReceitaNpc.carregar(arquivo)
	_ok(salvo.modulos == estranhos, "salvar mantém tudo como estava: %s" % salvo.modulos)
	_ok(painel.preencher_modulo("tropa", "lema", "x") != "" and painel.receita.modulos == estranhos, "e a receita não aceita escrita nele")
	tab.tirar_pedido.emit("naves")
	_ok(painel._dialogo_tirar_modulo.visible and painel.receita.modulos.has("naves"), "tirar dado desconhecido pergunta")
	painel._dialogo_tirar_modulo.hide()

	# Texto de terceiros não vira BBCode, e a aba cabe numa coluna estreita.
	_ok(_nos_do_tipo(tab, "RichTextLabel").is_empty(), "a aba Módulos do NPC não usa RichTextLabel")
	var estreito := Control.new()
	estreito.size = Vector2(360, 600)
	root.add_child(estreito)
	painel.modulos_npc.get_parent().remove_child(tab)
	estreito.add_child(tab)
	tab.atualizar(cheio, BibliotecaModulos.new(pasta).modulos())
	_ok(tab.get_combined_minimum_size().x <= 370, "aba Módulos num painel de 360 px: largura mínima %s" % tab.get_combined_minimum_size().x)
	_ok(tab.get_child(0) is ScrollContainer and (tab.get_child(0) as ScrollContainer).horizontal_scroll_mode
		== ScrollContainer.SCROLL_MODE_DISABLED, "rola na vertical, sem barra de lado")
	estreito.free()
	painel.free()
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
	var sem_pecas := montador.montar(r)  # Na base própria o montador veste a roupa da vila.
	_ok(sem_pecas != null, "receita sem peças abre")
	var ossos_corpo: int = _esqueleto(sem_pecas).get_bone_count()
	_ok(is_zero_approx(_esqueleto(sem_pecas).position.y), "sem salto, fica no chão")
	sem_pecas.free()

	var conferidas := 0
	for encaixe: String in perfil.encaixes:
		for peca: CatalogoPecas.Peca in catalogo.do_encaixe(encaixe):
			var arquivo := peca.caminho if peca.caminho_textura.is_empty() else peca.caminho_textura
			_ok(FileAccess.file_exists(arquivo), "arquivo de %s" % peca.id)
			_ok(FileAccess.file_exists(peca.caminho_previa), "prévia de %s" % peca.id)
			r.pecas.clear()
			r.idade = "crianca" if peca.infantil else ""
			if peca.infantil:  # criança só aparece com a roupa completa
				for outro: String in ["cima", "baixo", "calcado"]:
					r.vestir(outro, "%s_%s71" % [outro, perfil.sexo], perfil)
			r.vestir(encaixe, peca.id, perfil)
			Apoio.vestir_o_que_falta(r, perfil)
			_conferir(montador, r, peca.id, peca.salto_mm)
			conferidas += 1
	_ok(conferidas == catalogo.total(), "todas as peças conferidas")

	# Peças com ossos de mesmo nome, juntas.
	r.idade = ""
	r.pecas.clear()
	for encaixe: String in ["cabelo", "cima", "baixo", "calcado"]:
		var de_adulto := catalogo.do_encaixe(encaixe).filter(func(p: CatalogoPecas.Peca) -> bool: return not p.infantil)
		r.vestir(encaixe, de_adulto[mini(3, de_adulto.size() - 1)].id, perfil)
	Apoio.vestir_o_que_falta(r, perfil)
	_conferir(montador, r, "traje completo", catalogo.peca(r.pecas["calcado"]).salto_mm)

	r.pecas = {"cima": "nao_existe", "chapeu": "x"}
	Apoio.vestir_o_que_falta(r, perfil)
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
	vazia.catalogo = Apoio.catalogo(perfil)

	var vestida := ReceitaNpc.new()
	vestida.usar_base(perfil)
	vestida.catalogo = vazia.catalogo
	vestida.vestir("vestido", Apoio.peca(perfil, "vestido", "01"), perfil)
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
	# Só a feminina sorteia vestido sem perfil, e a própria não tem conjunto.
	var tipos := (2 if perfil.sexo == "f" else 1) + int(not perfil.entrega)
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

	var p := func(encaixe: String, numero: String) -> String: return Apoio.peca(perfil, encaixe, numero)
	var casos: Array[Dictionary] = [
		{"pecas": {"cabelo": p.call("cabelo", "05")}, "travas": ["cabelo"]},
		{"pecas": {"vestido": p.call("vestido", "02")}, "travas": ["vestido"]},
		{"pecas": {"calcado": p.call("calcado", "03")}, "travas": ["calcado"]},
		{"pecas": {"baixo": p.call("baixo", "02")}, "travas": ["baixo"]},
		{"pecas": {}, "travas": ["cabelo", "cima", "calcado"]},
		{"pecas": {}, "travas": ["vestido", "conjunto"]},
		{"pecas": {"cima": p.call("cima", "01")}, "cores": {"cabelo": "#123456"},
			"travas": ["cima", "cor:cabelo", "cor:olhos", "cor:sobrancelha"]},
		{"pecas": {"vestido": p.call("vestido", "01"), "cima": p.call("cima", "02")}, "travas": ["vestido", "cima"]},
	]
	if perfil.encaixes.has("conjunto"):
		casos.push_front({"pecas": {"conjunto": "conjunto_%s02" % perfil.sexo}, "travas": ["conjunto"]})
	for i: int in casos.size():
		var dados: Dictionary = casos[i].duplicate(true)
		dados["base"] = perfil.id
		dados["catalogo"] = vazia.catalogo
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
	_ok(perfis.size() >= 24, "os perfis do plugin: %d" % perfis.size())
	var s := perfil.sexo
	for perfil_npc: PerfilDeSorteio in perfis:
		var nome := "%s/%s" % [perfil.id, perfil_npc.nome]
		# Todo id escrito no perfil existe (nas bases em que está) e pode ser sorteado.
		var permitidas: Dictionary[String, Array] = {}
		# Na base própria valem os trajes com a fonte dela; a lista geral do perfil e os trajes sem fonte são do VRoid.
		var listas: Array[Dictionary] = [perfil_npc.pecas]
		for traje: Dictionary in perfil_npc.trajes:
			if traje.get("fonte", "vroid") == perfil.fonte:
				listas.append(traje["pecas"])
		for lista: Dictionary in listas:
			for encaixe: String in lista:
				for id: String in lista[encaixe]:
					var parte := id.get_slice("_", 1)
					if not parte.begins_with(s) or (perfil.entrega and lista == perfil_npc.pecas and catalogo.peca(id) == null):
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
		_ok((duas_partes or perfil.entrega) and not trajes.is_empty() and trajes.all(func(t: Dictionary) -> bool:
			return t["ids"].values().all(func(ids: PackedStringArray) -> bool: return not ids.is_empty())),
			"%s: trajes completos" % nome)

		var vazia := ReceitaNpc.new()
		vazia.usar_base(perfil)
		vazia.catalogo = catalogo.versoes.atual()
		var erradas: Array[String] = []
		var diferentes := {}
		for semente: int in 300:
			var r: ReceitaNpc = Sorteador.sortear(vazia, semente, catalogo, perfil_npc)
			var texto := "semente %d: %s" % [semente, r.pecas]
			diferentes[str(r.pecas) + str(r.cores)] = true
			for encaixe: String in r.pecas:
				if not perfil.entrega and not permitidas.get(encaixe, []).has(r.pecas[encaixe]):
					erradas.append("peça de fora do perfil, " + texto)
			# Na própria, rosto, olhos e cabelo são livres; a roupa tem de ser a de um dos trajes, inteira.
			if perfil.entrega and not trajes.any(func(t: Dictionary) -> bool:
				return t["ids"].keys().all(func(e: String) -> bool: return t["ids"][e].has(r.pecas.get(e, "")))):
				erradas.append("não é nenhum traje do perfil, " + texto)
			if not r.pecas.has("cabelo") or r.pecas.has("calcado") == r.pecas.has("conjunto"):
				erradas.append("cabelo ou calçado errado, " + texto)
			if not (r.pecas.has("conjunto") or r.pecas.has("vestido") or (r.pecas.has("cima") and r.pecas.has("baixo"))):
				erradas.append("traje pela metade, " + texto)
			for alvo: String in ["roupa", "cabelo"]:
				if not perfil_npc.paleta(perfil.alvo_na_paleta(alvo), PackedColorArray()).has(r.cores[alvo]):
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
				{"pecas": {"cima": Apoio.peca(perfil, "cima", "02")}, "travas": ["cima"]},
				{"pecas": {"baixo": Apoio.peca(perfil, "baixo", "04")}, "travas": ["baixo", "cor:roupa"]},
				{"pecas": {"cabelo": Apoio.peca(perfil, "cabelo", "09"), "calcado": Apoio.peca(perfil, "calcado", "04")}, "travas": ["cabelo", "calcado"]},
				{"pecas": {"conjunto": "conjunto_%s06" % s}, "travas": ["conjunto", "cor:cabelo"]},
				{"pecas": {"vestido": Apoio.peca(perfil, "vestido", "02")}, "travas": ["vestido"]}]:
			if caso["pecas"].has("conjunto") and not perfil.encaixes.has("conjunto"):
				continue
			var antes: ReceitaNpc = ReceitaNpc.de_dicionario({"base": perfil.id, "catalogo": Apoio.catalogo(perfil), "pecas": caso["pecas"],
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

	# Toda superfície de peça recebe a cor esperada. A "_FIXO" das peças nossas (metal, couro, palha) não recebe
	# nenhuma, de propósito.
	var erradas: Array[String] = []
	for encaixe: String in perfil.encaixes:
		var alvo_certo := "cabelo" if encaixe == "cabelo" else "roupa"
		for peca: CatalogoPecas.Peca in catalogo.do_encaixe(encaixe):
			if encaixe in ["rosto", "olhos"]:  # Pele, olhos e sobrancelha: conferidos em testes_propria.gd.
				continue
			var lida := montador._ler_peca(peca)
			for dados: Dictionary in lida.malhas:
				var malha: Mesh = dados["malha"]
				for i: int in malha.get_surface_count():
					var nome := malha.surface_get_material(i).resource_name
					if perfil.alvo_do_material(nome) != ("" if nome.contains("_FIXO") else alvo_certo):
						erradas.append("%s: %s" % [peca.id, nome])
	_ok(erradas.is_empty(), "materiais sem o alvo certo: %s" % [erradas.slice(0, 5)])

	var sem_cor := ReceitaNpc.new()
	sem_cor.usar_base(perfil)
	sem_cor.vestir("cabelo", Apoio.peca(perfil, "cabelo", "05"), perfil)
	sem_cor.vestir("cima", Apoio.peca(perfil, "cima", "01"), perfil)
	Apoio.vestir_o_que_falta(sem_cor, perfil)
	var pintada: ReceitaNpc = ReceitaNpc.de_dicionario(sem_cor.para_dicionario())
	pintada.cores = {"pele": Color("7f5439"), "cabelo": Color("f0ddab"), "olhos": Color("4f86c6"),
		"sobrancelha": Color("f0ddab"), "roupa": Color("cf8378")}
	for alvo: String in perfil.alvos_de_cor:  # Na própria, a blusa, o couro e a calça têm cor à parte.
		pintada.cores.get_or_add(alvo, Color("cf8378"))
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
			# Na pintura direta, a da própria, toda superfície recebe cópia, com cor ou sem.
			_ok((copia != null) == (not alvo.is_empty()) or (perfil.entrega and copia != null), "cópia só onde há cor: %s" % original.resource_name)
			if copia == null:
				continue
			pintados[alvo] = true
			_ok(copia != original and (original.next_pass == null or copia.next_pass != original.next_pass),
				"material e contorno são cópias")
			if perfil.modo_de_cor.get(alvo, "") == "cinza":
				var textura := copia.get_shader_parameter(&"_MainTex") as Texture2D
				_ok(textura != original.get_shader_parameter(&"_MainTex"), "%s: textura em cinza" % alvo)
				_ok(textura == copia.get_shader_parameter(&"_ShadeTexture"), "%s: sombra trocada junto" % alvo)
				var maximo := _mais_claro(textura)
				_ok(maximo > 0.9, "%s: cinza clareada até %.2f" % [alvo, maximo])
	var esperados: Array = ["pele", "cabelo", "olhos", "sobrancelha", "roupa"] if perfil.entrega else Array(perfil.alvos_de_cor)
	_ok(pintados.has_all(esperados), "todos os alvos pintados: %s" % [pintados.keys()])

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
	if perfil.entrega:  # O NPC dela sai sempre vestido: a pele inteira é a do corpo guardado no montador.
		nua = montador._pele_do_corpo(montador._esqueleto_de(montador._corpo)).mesh
	var inteira: int = _faces(nua)
	var sozinhas: Dictionary[String, int] = {}
	var sem_efeito: Array[String] = []
	for encaixe: String in perfil.encaixes:
		for peca: CatalogoPecas.Peca in catalogo.do_encaixe(encaixe):
			if encaixe in ["cabelo", "rosto", "olhos"]:
				continue
			_ok(FileAccess.file_exists(peca.caminho_mascara), "máscara de %s (rode mascaras.py)" % peca.id)
			if peca.infantil:  # é do corpo infantil: conferida em testes_crianca.gd
				continue
			r.pecas.clear()
			r.vestir(encaixe, peca.id, perfil)
			var malha := montador.mascara.aplicar(nua, [peca.caminho_mascara]) if perfil.entrega else _malha_da_pele(montador, r)
			sozinhas[peca.id] = _faces(malha)
			# Na própria, chapéu, elmo, faixa e manto de folhas ficam por cima de cabelo e roupa: não tapam pele.
			var por_cima := perfil.entrega and (encaixe in ["cabeca", "faixa"] or peca.id in ["ombros_f52", "ombros_m52"])
			if (sozinhas[peca.id] >= inteira and not por_cima) or sozinhas[peca.id] == 0:
				sem_efeito.append(peca.id)
			_ok(malha.surface_get_material(0) == nua.surface_get_material(0), "%s: pele com o mesmo material" % peca.id)
	_ok(sem_efeito.is_empty(), "toda roupa esconde pele, e nenhuma esconde tudo: %s" % [sem_efeito])

	r.pecas.clear()
	for encaixe: String in ["cima", "baixo", "calcado"]:
		r.vestir(encaixe, catalogo.do_encaixe(encaixe)[1].id, perfil)
	Apoio.vestir_o_que_falta(r, perfil)
	var junto: int = _faces(_malha_da_pele(montador, r))
	for encaixe: String in ["cima", "baixo", "calcado"]:
		_ok(junto < sozinhas[r.pecas[encaixe]], "o traje esconde mais que %s sozinha" % r.pecas[encaixe])
	_ok(_malha_da_pele(montador, r) == _malha_da_pele(montador, r), "o mesmo traje reusa a malha")

	var caminhos: Array[String] = ["res://nao_existe.json"]
	_ok(montador.mascara.aplicar(nua, caminhos) == nua, "peça sem máscara deixa a pele inteira")
	if perfil.entrega:  # Tirar a roupa, nela, é voltar à da vila: conferido em testes_propria.gd.
		_blocos_terminados += 1
		return

	r.vestir("baixo", "", perfil)
	r.vestir("calcado", "", perfil)
	_ok(_faces(_malha_da_pele(montador, r)) == sozinhas[r.pecas["cima"]],
		"tirar calça e calçado traz as pernas de volta")
	r.pecas.clear()
	var depois := _malha_da_pele(montador, r)
	_ok(depois == nua and _faces(depois) == inteira, "sem roupa a pele volta inteira")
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
