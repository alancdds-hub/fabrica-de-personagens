extends RefCounted
## Testes da trava de criança (A13) e das famílias. Rodam dentro de testes/testar.gd, e sozinhos com
##   godot --headless --path . --script testes/testar_familia.gd
## Os que precisam das peças e do importador são pulados sem a pasta personagens/.

const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const PerfilDeBase := preload("res://addons/fabrica_personagens/nucleo/perfil_de_base.gd")
const CatalogoPecas := preload("res://addons/fabrica_personagens/nucleo/catalogo_pecas.gd")
const ReceitaNpc := preload("res://addons/fabrica_personagens/nucleo/receita_npc.gd")
const CarregadorModelo := preload("res://addons/fabrica_personagens/nucleo/carregador_modelo.gd")
const Montador := preload("res://addons/fabrica_personagens/nucleo/montador.gd")
const Sorteador := preload("res://addons/fabrica_personagens/nucleo/sorteador.gd")
const Dna := preload("res://addons/fabrica_personagens/nucleo/dna.gd")
const Lote := preload("res://addons/fabrica_personagens/nucleo/lote.gd")
const TravaCrianca := preload("res://addons/fabrica_personagens/nucleo/trava_crianca.gd")
const Painel := preload("res://addons/fabrica_personagens/painel/painel_personagens.gd")

## Impressão digital de 1660 NPCs sorteados com o código de antes da A13 (200 sementes x 4 variantes x 2
## bases, mais um lote de 60), com o DNA de cada um. Se mudar, uma semente antiga passou a dar outro NPC.
const OURO_QUANTOS := 1660
const OURO_HASH := "07b690fb8696112d95f9c7d5670ab4df"

## Quantos blocos rodar() termina; testar.gd confere.
const BLOCOS := 4

var total := 0
var falhas := 0
var blocos := 0
var raiz: Node


func _init(raiz_: Node = null) -> void:
	raiz = raiz_


func ok(condicao: bool, texto: String) -> void:
	total += 1
	if not condicao:
		falhas += 1
		print("FALHOU: ", texto)


func pasta_de_teste(nome: String) -> String:
	return OS.get_temp_dir().path_join("fabrica_teste_%d_%s" % [OS.get_process_id(), nome])


func apagar_pasta(pasta: String) -> void:
	if not DirAccess.dir_exists_absolute(pasta):
		return
	for arquivo: String in DirAccess.get_files_at(pasta):
		DirAccess.remove_absolute(pasta.path_join(arquivo))
	for sub: String in DirAccess.get_directories_at(pasta):
		apagar_pasta(pasta.path_join(sub))
	DirAccess.remove_absolute(pasta)


func catalogo_de(perfil: PerfilDeBase) -> CatalogoPecas:
	var catalogo := CatalogoPecas.new(perfil, Configuracao.pasta_personagens())
	if not catalogo.erro.is_empty() or not CarregadorModelo.falta_importador().is_empty():
		return null
	return catalogo


func rodar(bases: Array[PerfilDeBase]) -> void:
	_testar_ouro(bases)
	_testar_receita_nova()
	_testar_trava_de_crianca(bases)
	await _testar_trava_na_tela(bases)


## Sorteio, DNA e lote de antes da A13 dão exatamente o mesmo de antes.
func _testar_ouro(bases: Array[PerfilDeBase]) -> void:
	if bases.any(func(p: PerfilDeBase) -> bool: return catalogo_de(p) == null):
		blocos += 1
		return
	var perfis := Configuracao.carregar_perfis_de_sorteio()
	var regioes := Configuracao.carregar_regioes()
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	var n := 0
	for base: PerfilDeBase in bases:
		var cat := CatalogoPecas.new(base, Configuracao.pasta_personagens())
		for semente: int in 200:
			for variante: int in 4:
				var r := ReceitaNpc.new()
				r.usar_base(base)
				r.catalogo = 1 if variante == 3 else cat.versoes.atual()
				var perfil: PerfilDeSorteio = null if variante == 0 else perfis[(semente + variante) % perfis.size()]
				var regiao: Regiao = null if variante < 2 else regioes[semente % regioes.size()]
				if semente % 7 == 0:
					r.travar("cabelo", true)
					r.pecas["cabelo"] = cat.do_encaixe("cabelo")[0].id
				var s := Sorteador.sortear(r, semente * 977 + variante, cat, perfil, regiao)
				ctx.update((JSON.stringify(s.para_dicionario(), "", true) + Dna.codificar(s, bases)).to_utf8_buffer())
				n += 1
	for item: ReceitaNpc in Lote.new().gerar({"quantidade": 60, "semente": 5, "perfil": "guarda"}):
		ctx.update(JSON.stringify(item.para_dicionario(), "", true).to_utf8_buffer())
		n += 1
	var hash := ctx.finish().hex_encode()
	ok(n == OURO_QUANTOS and hash == OURO_HASH, "sorteio, DNA e lote antigos idênticos: %d %s" % [n, hash])
	blocos += 1


const PerfilDeSorteio := preload("res://addons/fabrica_personagens/nucleo/perfil_de_sorteio.gd")
const Regiao := preload("res://addons/fabrica_personagens/nucleo/regiao.gd")


## Os campos novos só aparecem quando têm o que dizer, e receita antiga volta igual.
func _testar_receita_nova() -> void:
	var antiga := {"versao": 1, "base": "vroid_feminino", "sexo": "f", "pecas": {"cabelo": "cabelo_f04"}}
	var r: ReceitaNpc = ReceitaNpc.de_dicionario(antiga)
	var d := r.para_dicionario()
	ok(not d.has("idade") and not d.has("parentesco") and r.avisos.is_empty(), "receita antiga sem idade nem parentesco")
	ok(ReceitaNpc.de_dicionario(d).para_dicionario() == d, "receita antiga volta igual")
	var com: ReceitaNpc = ReceitaNpc.de_dicionario({"base": "vroid_feminino", "idade": "adulto",
		"parentesco": {"pais": ["npc_aaaaaaaa", "npc_bbbbbbbb", "npc_aaaaaaaa"], "filhos": ["npc_cccccccc"], "extra": 3}})
	ok(com.idade == "adulto" and not com.e_crianca(), "idade adulto é adulto")
	ok(com.parentesco["pais"] == ["npc_aaaaaaaa", "npc_bbbbbbbb"], "pais sem repetir: %s" % com.parentesco)
	ok(com.parentesco["filhos"] == ["npc_cccccccc"] and com.parentesco["extra"] == 3, "filhos e o resto do parentesco")
	ok(ReceitaNpc.de_dicionario(com.para_dicionario()).para_dicionario() == com.para_dicionario(), "parentesco volta igual")
	var ruim: ReceitaNpc = ReceitaNpc.de_dicionario({"base": "x", "parentesco": {"pais": ["Maiúscula!", 3, "npc_dddddddd"], "filhos": "ana"}})
	ok(ruim.parentesco == {"pais": ["npc_dddddddd"]} and ruim.avisos.size() == 3, "parentesco torto vira aviso: %s" % ruim.avisos)
	var vazio: ReceitaNpc = ReceitaNpc.de_dicionario({"base": "x", "idade": "", "parentesco": {}})
	ok(not vazio.para_dicionario().has("idade") and not vazio.para_dicionario().has("parentesco")
		and not vazio.desconhecidos.has("idade"), "campos vazios não viram lixo no arquivo")
	blocos += 1


## Copia o catálogo das bases para uma pasta de teste marcando como infantis a quantidade pedida de peças
## de cada encaixe (as primeiras que o sorteio usa). Devolve {"pasta", "ids": base -> {id: true}}.
func _catalogos_com_infantis(bases: Array[PerfilDeBase], por_encaixe: int) -> Dictionary:
	var pasta := pasta_de_teste("infantis")
	var ids := {}
	for base: PerfilDeBase in bases:
		var origem := Configuracao.pasta_personagens().path_join(base.pasta).path_join(base.arquivo_catalogo)
		var dados: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(origem))
		var conta := {}
		ids[base.id] = {}
		for item: Dictionary in dados["pecas"]:
			var tipo := str(item.get("tipo", ""))
			if not base.encaixes.has(tipo) or base.fora_do_sorteio.has(str(item["nome"])):
				continue
			conta[tipo] = int(conta.get(tipo, 0)) + 1
			if conta[tipo] <= por_encaixe:
				item["infantil"] = true
				ids[base.id][item["nome"]] = true
		var destino := pasta.path_join(base.pasta)
		DirAccess.make_dir_recursive_absolute(destino)
		var arquivo := FileAccess.open(destino.path_join(base.arquivo_catalogo), FileAccess.WRITE)
		arquivo.store_string(JSON.stringify(dados))
		arquivo.close()
	return {"pasta": pasta, "ids": ids}


func _testar_trava_de_crianca(bases: Array[PerfilDeBase]) -> void:
	if bases.any(func(p: PerfilDeBase) -> bool: return catalogo_de(p) == null):
		blocos += 1
		return
	var pasta_real := Configuracao.pasta_personagens()
	for base: PerfilDeBase in bases:
		ok(not CatalogoPecas.new(base, pasta_real).tem_infantis() and TravaCrianca.infantis_da_base(base.id).is_empty(),
			"o catálogo de hoje não tem peça infantil (%s)" % base.id)

	# Sem peça infantil: criança fica sem roupa, nunca com a de adulto.
	var guarda := Lote.new().perfil_de_sorteio("guarda", "")
	for base: PerfilDeBase in bases:
		var cat := CatalogoPecas.new(base, pasta_real)
		var crianca := ReceitaNpc.new()
		crianca.usar_base(base)
		crianca.idade = TravaCrianca.IDADE
		crianca.perfil = "guarda"
		crianca.formas = {"peso": 0.4}
		crianca.travar("cabelo", true)
		crianca.pecas["cabelo"] = cat.do_encaixe("cabelo")[0].id
		var nua := 0
		for semente: int in 60:
			var s: ReceitaNpc = Sorteador.sortear(crianca, semente, cat, guarda)
			nua += int(s.pecas.is_empty() and s.perfil.is_empty() and s.formas.is_empty() and s.e_crianca())
		ok(nua == 60, "sem peça infantil, a criança fica sem roupa, sem perfil e sem formas (%s: %d de 60)" % [base.id, nua])

	var montado := _catalogos_com_infantis(bases, 2)
	ProjectSettings.set_setting(Configuracao.PASTA_PERSONAGENS, montado["pasta"])
	var erradas: Array[String] = []
	for base: PerfilDeBase in bases:
		var infantis: Dictionary = montado["ids"][base.id]
		var cat := CatalogoPecas.new(base, montado["pasta"])
		ok(cat.erro.is_empty() and cat.infantis() == infantis and cat.tem_infantis() and infantis.size() >= 6,
			"catálogo com peças infantis marcadas (%s: %d)" % [base.id, infantis.size()])
		ok(TravaCrianca.infantis_da_base(base.id) == infantis, "a trava lê as peças infantis do catálogo (%s)" % base.id)
		var crianca := ReceitaNpc.new()
		crianca.usar_base(base)
		crianca.idade = TravaCrianca.IDADE
		var vistas := {}
		for semente: int in 200:
			var s: ReceitaNpc = Sorteador.sortear(crianca, semente, cat, guarda)
			var igual: ReceitaNpc = Sorteador.sortear(crianca, semente, cat, guarda)
			if s.para_dicionario() != igual.para_dicionario():
				erradas.append("semente %d não repete" % semente)
			for id: String in s.pecas.values():
				if not infantis.has(id):
					erradas.append("peça de adulto %s na semente %d" % [id, semente])
			if not s.perfil.is_empty() or not s.classe.is_empty() or not s.formas.is_empty() or not s.e_crianca():
				erradas.append("perfil, classe ou formas na semente %d" % semente)
			if not s.ficha["profissao"].is_empty() or s.ficha["nome"].is_empty():
				erradas.append("ficha da criança na semente %d: %s" % [semente, s.ficha])
			vistas[str(s.pecas) + str(s.cores)] = true
			# O que não é de criança não pode ficar escondido na receita de adulto.
			var adulta := ReceitaNpc.new()
			adulta.usar_base(base)
			for id: String in Sorteador.sortear(adulta, semente, cat, guarda).pecas.values():
				if infantis.has(id):
					erradas.append("adulto com peça infantil %s na semente %d" % [id, semente])
		ok(vistas.size() > 20, "o sorteio de criança varia (%s: %d)" % [base.id, vistas.size()])
		# Peça de adulto travada à mão não fica.
		var travada := ReceitaNpc.new()
		travada.usar_base(base)
		travada.idade = TravaCrianca.IDADE
		var adulto_id: String = cat.do_encaixe("cabelo").filter(func(p: CatalogoPecas.Peca) -> bool: return not infantis.has(p.id))[0].id
		travada.pecas["cabelo"] = adulto_id
		travada.travar("cabelo", true)
		ok(not Sorteador.sortear(travada, 3, cat).pecas.values().has(adulto_id), "a trava de peça não vence a de criança")

		# Receita lida de qualquer lugar passa pela trava: arquivo à mão, DNA, texto.
		var texto := JSON.stringify({"base": base.id, "sexo": base.sexo, "idade": "crianca", "perfil": "guarda",
			"formas": {"peso": 0.5}, "pecas": {"cabelo": adulto_id, "calcado": infantis.keys().filter(
				func(id: String) -> bool: return id.begins_with("calcado"))[0]}})
		var lida: ReceitaNpc = ReceitaNpc.de_texto(texto)["receita"]
		ok(lida.pecas.keys() == ["calcado"] and lida.perfil.is_empty() and lida.formas.is_empty() and lida.avisos.size() == 3,
			"arquivo editado à mão: a trava tira o que é de adulto (%s): %s" % [lida.pecas, lida.avisos])
		var adulta_igual: ReceitaNpc = ReceitaNpc.de_texto(texto.replace("crianca", "adulto"))["receita"]
		ok(adulta_igual.pecas.has("cabelo") and adulta_igual.perfil == "guarda" and not adulta_igual.formas.is_empty(),
			"o mesmo arquivo de adulto fica como está")
		var manual := ReceitaNpc.new()
		manual.usar_base(base)
		manual.idade = TravaCrianca.IDADE
		manual.perfil = "guarda"
		manual.pecas = {"cabelo": adulto_id}
		var decodificada: ReceitaNpc = Dna.decodificar(Dna.codificar(manual, bases), bases)["receita"]
		ok(decodificada != null and decodificada.pecas.is_empty() and decodificada.perfil.is_empty() and decodificada.e_crianca(),
			"DNA de criança com peça de adulto: a trava tira ao abrir")
		var salva := pasta_de_teste("crianca").path_join("c.npc.json")
		var com_id := ReceitaNpc.de_texto(texto)["receita"] as ReceitaNpc
		ok(com_id.salvar(salva) == OK and ReceitaNpc.carregar(salva).para_dicionario() == com_id.para_dicionario(),
			"salvar e abrir criança dá a mesma receita")
		apagar_pasta(pasta_de_teste("crianca"))

		# Lote e variações.
		var lote := Lote.new()
		var filhos := lote.gerar({"quantidade": 20, "semente": 4, "idade": "crianca", "sexo": base.sexo})
		ok(filhos.size() == 20 and filhos.all(func(r: ReceitaNpc) -> bool:
			return r.e_crianca() and r.perfil.is_empty() and r.pecas.values().all(func(id: String) -> bool: return infantis.has(id))),
			"lote de crianças (%s): só peça infantil, sem perfil (%d)" % [base.id, filhos.size()])
		var assinaturas := {}
		for f: ReceitaNpc in filhos:
			assinaturas[Lote.assinatura(f)] = true
		ok(assinaturas.size() == filhos.size(), "lote de crianças sem repetidos (%d de %d)" % [assinaturas.size(), filhos.size()])
		var com_perfil := Lote.new()
		ok(com_perfil.gerar({"quantidade": 3, "idade": "crianca", "perfil": "guarda"}).is_empty()
			and com_perfil.erro.contains("perfil"), "lote de crianças recusa perfil: %s" % com_perfil.erro)
		var variacoes := Lote.new()
		var vs: Array[ReceitaNpc] = []
		if variacoes.iniciar_variacoes(filhos[0], 8, 2):
			var v := variacoes.proximo()
			while v != null:
				vs.append(v)
				v = variacoes.proximo()
		ok(not vs.is_empty() and vs.all(func(r: ReceitaNpc) -> bool:
			return r.e_crianca() and r.pecas.values().all(func(id: String) -> bool: return infantis.has(id))),
			"variações de criança só usam peça infantil (%d)" % vs.size())
	ok(erradas.is_empty(), "sorteio de criança: %d problemas, ex.: %s" % [erradas.size(), erradas.slice(0, 3)])
	ProjectSettings.set_setting(Configuracao.PASTA_PERSONAGENS, pasta_real)
	apagar_pasta(montado["pasta"])

	# Sem peça infantil, o lote recusa criança com a explicação.
	var recusa := Lote.new()
	ok(recusa.gerar({"quantidade": 3, "idade": "crianca"}).is_empty() and recusa.erro == TravaCrianca.EXPLICACAO,
		"lote de crianças sem peça infantil é recusado: %s" % recusa.erro)

	# Última guarda: montar criança com peça de adulto deixa a peça de fora.
	var perfil := bases[0]
	var montador := Montador.new(catalogo_de(perfil))
	var cat := CatalogoPecas.new(perfil, pasta_real)
	var manual := ReceitaNpc.new()
	manual.usar_base(perfil)
	manual.idade = TravaCrianca.IDADE
	manual.pecas = {"cabelo": cat.do_encaixe("cabelo")[0].id, "calcado": cat.do_encaixe("calcado")[0].id}
	var npc := montador.montar(manual)
	ok(npc != null and montador.avisos.size() == 2 and Array(montador.avisos).all(func(a: String) -> bool: return a.contains("não é peça infantil")),
		"o montador não veste criança com peça de adulto: %s" % [montador.avisos])
	if npc != null:
		npc.free()
	blocos += 1


## A aba: escolher criança, vestir à mão, perfil, sorteio, DNA e histórico passam pela trava.
func _testar_trava_na_tela(bases: Array[PerfilDeBase]) -> void:
	if bases.any(func(p: PerfilDeBase) -> bool: return catalogo_de(p) == null):
		blocos += 1
		return
	var pasta := pasta_de_teste("tela_crianca")
	var painel := Painel.new()
	painel.arquivo_historico = pasta.path_join("historico.json")
	painel.arquivo_favoritos = pasta.path_join("favoritos.json")
	raiz.add_child(painel)
	painel.ao_abrir()
	ok(painel._caixa_crianca.disabled and painel._aviso_crianca.visible
		and painel._aviso_crianca.text == TravaCrianca.EXPLICACAO,
		"sem peça infantil, a opção Criança aparece desligada com a explicação")
	painel.marcar_crianca(true)
	ok(not painel.receita.e_crianca(), "sem peça infantil, a tela não liga criança")

	# Com peças infantis de mentira: as duas primeiras de cada encaixe da base.
	var base := bases[0]
	var cat: CatalogoPecas = painel._montador(base).catalogo
	var infantis := {}
	for encaixe: String in base.encaixes:
		for peca: CatalogoPecas.Peca in cat.do_encaixe(encaixe).slice(0, 2):
			infantis[peca.id] = true
	cat.fingir_infantis(infantis.keys())
	TravaCrianca.fingir_infantis(base.id, infantis)
	painel.nova_receita(base)
	var npc := func() -> Dictionary: return painel.receita.para_dicionario()
	ok(not painel._caixa_crianca.disabled and not painel._aviso_crianca.visible, "com peça infantil, a opção Criança liga")
	painel.escolher_perfil("guarda")
	painel.sortear_com(21)
	ok(painel.receita.perfil == "guarda" and not painel.receita.pecas.is_empty(), "adulto sorteado com perfil")
	painel.marcar_crianca(true)
	ok(painel.receita.e_crianca() and painel._caixa_crianca.button_pressed and painel.receita.perfil.is_empty()
		and painel.receita.pecas.values().all(func(id: String) -> bool: return infantis.has(id)),
		"ligar criança tira perfil e peças de adulto: %s" % [painel.receita.pecas])
	ok(painel._lista_perfis.disabled, "criança: a lista de perfis fica desligada")
	var adulta: String = cat.do_encaixe("cima").filter(func(p: CatalogoPecas.Peca) -> bool: return not infantis.has(p.id))[0].id
	painel.vestir("cima", adulta)
	ok(not painel.receita.pecas.values().has(adulta), "vestir peça de adulto na criança é recusado à mão")
	painel.escolher_perfil("nobre")
	ok(painel.receita.perfil.is_empty(), "perfil recusado na criança")
	painel.sortear_com(22)
	ok(painel.receita.e_crianca() and painel.receita.pecas.values().all(func(id: String) -> bool: return infantis.has(id)),
		"sortear a criança na tela")
	var dna := painel.codigo_dna()
	painel.marcar_crianca(false)
	ok(not painel.receita.e_crianca() and not painel._caixa_crianca.button_pressed, "voltar a adulto")
	painel.carregar_dna(dna)
	ok(painel.receita.e_crianca(), "DNA traz a criança de volta")
	TravaCrianca.fingir_infantis(base.id, null)
	painel.free()
	apagar_pasta(pasta)
	blocos += 1
