extends RefCounted
## Testes da trava de criança (A13) e das famílias. Rodam dentro de testes/testar.gd, e sozinhos com
##   godot --headless --path . --script testes/testar_familia.gd
## Os que precisam das peças e do importador são pulados sem a pasta personagens/.

const Apoio := preload("res://testes/apoio.gd")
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
const Familia := preload("res://addons/fabrica_personagens/nucleo/familia.gd")
const Parentesco := preload("res://addons/fabrica_personagens/nucleo/parentesco.gd")
const BibliotecaModulos := preload("res://addons/fabrica_personagens/nucleo/biblioteca_modulos.gd")
const Painel := preload("res://addons/fabrica_personagens/painel/painel_personagens.gd")

## Impressão digital de 1660 NPCs sorteados com o código de antes da A13 (200 sementes x 4 variantes x 2
## bases, mais um lote de 60), com o DNA de cada um. Se mudar, uma semente antiga passou a dar outro NPC.
const OURO_QUANTOS := 1660
const OURO_HASH := "07b690fb8696112d95f9c7d5670ab4df"

## Quantos blocos rodar() termina; testar.gd confere.
const BLOCOS := 7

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
	await Apoio.com_os_bonecos(_testar_ouro)
	_testar_receita_nova()
	_testar_trava_de_crianca(bases)
	await _testar_trava_na_tela(bases)
	_testar_familia(bases)
	_testar_familia_de_crianca(bases)
	await _testar_aba_familia(bases)


## Sorteio, DNA e lote de antes da A13 dão exatamente o mesmo de antes.
func _testar_ouro(bases: Array[PerfilDeBase]) -> void:
	if bases.any(func(p: PerfilDeBase) -> bool: return catalogo_de(p) == null):
		blocos += 1
		return
	# Os 8 perfis e o catálogo de quando a impressão digital foi tirada; perfil novo entra depois na ordem.
	var perfis := Configuracao.carregar_perfis_de_sorteio().slice(0, 8)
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
				r.catalogo = 1
				var perfil: PerfilDeSorteio = null if variante == 0 else perfis[(semente + variante) % perfis.size()]
				var regiao: Regiao = null if variante < 2 else regioes[semente % regioes.size()]
				if semente % 7 == 0:
					r.travar("cabelo", true)
					r.pecas["cabelo"] = cat.do_encaixe("cabelo")[0].id
				var s := Sorteador.sortear(r, semente * 977 + variante, cat, perfil, regiao)
				ctx.update((JSON.stringify(s.para_dicionario(), "", true) + Dna.codificar(s, bases)).to_utf8_buffer())
				n += 1
	for item: ReceitaNpc in Lote.new().gerar({"quantidade": 60, "semente": 5, "perfil": "guarda", "catalogo": 1}):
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


## Copia o catálogo das bases para uma pasta de teste, sem as peças infantis de verdade, marcando como infantis a
## quantidade pedida de peças de cada encaixe (as primeiras que o sorteio usa). Com zero, é o catálogo de quem ainda não
## fez a roupa infantil. Devolve {"pasta", "ids": base -> {id: true}}, já com os cabelos que servem aos dois.
func _catalogos_com_infantis(bases: Array[PerfilDeBase], por_encaixe: int) -> Dictionary:
	var pasta := pasta_de_teste("infantis")
	var ids := {}
	for base: PerfilDeBase in bases:
		var origem := Configuracao.pasta_personagens().path_join(base.pasta).path_join(base.arquivo_catalogo)
		var dados: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(origem))
		var conta := {}
		ids[base.id] = {}
		dados["pecas"] = dados["pecas"].filter(func(item: Dictionary) -> bool: return item.get("infantil", false) != true)
		for item: Dictionary in dados["pecas"]:
			if base.cabelos_infantis.has(str(item["nome"])):
				ids[base.id][item["nome"]] = true
			var tipo := str(item.get("tipo", ""))
			if not base.encaixes.has(tipo) or base.fora_do_sorteio.has(str(item["nome"])):
				continue
			conta[tipo] = int(conta.get(tipo, 0)) + 1
			if conta[tipo] <= por_encaixe:
				item["infantil"] = true
				ids[base.id][item["nome"]] = true
		var destino := pasta.path_join(base.pasta)
		DirAccess.make_dir_recursive_absolute(destino)
		if por_encaixe > 0:
			# Só para constar que há corpo infantil; nestes testes nada é montado.
			FileAccess.open(destino.path_join(base.arquivo_corpo_infantil), FileAccess.WRITE).store_string("x")
		var arquivo := FileAccess.open(destino.path_join(base.arquivo_catalogo), FileAccess.WRITE)
		arquivo.store_string(JSON.stringify(dados))
		arquivo.close()
	return {"pasta": pasta, "ids": ids}


func _testar_trava_de_crianca(bases: Array[PerfilDeBase]) -> void:
	if bases.any(func(p: PerfilDeBase) -> bool: return catalogo_de(p) == null):
		blocos += 1
		return
	var pasta_real := Configuracao.pasta_personagens()
	var pelado := _catalogos_com_infantis(bases, 0)
	ProjectSettings.set_setting(Configuracao.PASTA_PERSONAGENS, pelado["pasta"])
	for base: PerfilDeBase in bases:
		ok(not CatalogoPecas.new(base, pelado["pasta"]).tem_infantis(), "catálogo sem roupa infantil (%s)" % base.id)

	# Sem peça infantil: criança fica sem roupa, nunca com a de adulto.
	var guarda := Lote.new().perfil_de_sorteio("guarda", "")
	for base: PerfilDeBase in bases:
		var cat := CatalogoPecas.new(base, pelado["pasta"])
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
			nua += int(s.pecas.values().all(func(id: String) -> bool: return base.cabelos_infantis.has(id)) and s.perfil.is_empty() and s.formas.is_empty() and s.e_crianca())
		ok(nua == 60, "sem peça infantil, a criança fica sem roupa (e não aparece), sem perfil e sem formas (%s: %d de 60)" % [base.id, nua])

	# Sem peça infantil, o lote recusa criança com a explicação.
	var recusa := Lote.new()
	ok(recusa.gerar({"quantidade": 3, "idade": "crianca"}).is_empty() and recusa.erro == TravaCrianca.EXPLICACAO,
		"lote de crianças sem peça infantil é recusado: %s" % recusa.erro)
	ProjectSettings.set_setting(Configuracao.PASTA_PERSONAGENS, pasta_real)
	apagar_pasta(pelado["pasta"])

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
			if s.ficha["profissao"].is_empty() or TravaCrianca.e_profissao_de_adulto(s.ficha["profissao"]) or s.ficha["nome"].is_empty():
				erradas.append("ficha da criança na semente %d: %s" % [semente, s.ficha])
			vistas[str(s.pecas) + str(s.cores)] = true
			# O que não é de criança não pode ficar escondido na receita de adulto.
			var adulta := ReceitaNpc.new()
			adulta.usar_base(base)
			for id: String in Sorteador.sortear(adulta, semente, cat, guarda).pecas.values():
				if cat.peca(id) != null and cat.peca(id).infantil:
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
		ok(decodificada != null and decodificada.pecas.is_empty() and decodificada.guardado["adulto"]["pecas"]["cabelo"] == adulto_id and decodificada.perfil.is_empty() and decodificada.e_crianca(),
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

	# Última guarda: criança com peça de adulto não é montada (os outros caminhos estão em testes_crianca.gd).
	var perfil := bases[0]
	var montador := Montador.new(catalogo_de(perfil))
	var cat := CatalogoPecas.new(perfil, pasta_real)
	var manual := ReceitaNpc.new()
	manual.usar_base(perfil)
	manual.idade = TravaCrianca.IDADE
	manual.pecas = {"cabelo": cat.do_encaixe("cabelo")[0].id, "calcado": cat.do_encaixe("calcado")[0].id}
	var npc := montador.montar(manual)
	ok(npc == null and montador.avisos[-1].contains("roupa infantil completa"),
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
	var pasta_real := Configuracao.pasta_personagens()
	var pelado := _catalogos_com_infantis(bases, 0)
	ProjectSettings.set_setting(Configuracao.PASTA_PERSONAGENS, pelado["pasta"])
	var painel := Painel.new()
	painel.arquivo_historico = pasta.path_join("historico.json")
	painel.arquivo_favoritos = pasta.path_join("favoritos.json")
	raiz.add_child(painel)
	painel.ao_abrir()
	ok(painel._caixa_crianca.disabled and painel._aviso_crianca.visible
		and painel._aviso_crianca.text == TravaCrianca.explicacao(bases[0]),
		"sem peça infantil, a opção Criança aparece desligada com a explicação")
	painel.marcar_crianca(true)
	ok(not painel.receita.e_crianca(), "sem peça infantil, a tela não liga criança")
	ok(painel.lote._crianca.disabled and painel.lote._crianca.tooltip_text == TravaCrianca.EXPLICACAO, "nem a aba Lote")
	painel.free()
	ProjectSettings.set_setting(Configuracao.PASTA_PERSONAGENS, pasta_real)
	apagar_pasta(pelado["pasta"])

	# Com as peças infantis do catálogo.
	painel = Painel.new()
	painel.arquivo_historico = pasta.path_join("historico.json")
	painel.arquivo_favoritos = pasta.path_join("favoritos.json")
	raiz.add_child(painel)
	painel.ao_abrir()
	var base := bases[0]
	var cat: CatalogoPecas = painel._montador(base).catalogo
	var infantis := cat.infantis()
	painel.nova_receita(base)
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
	painel.free()
	apagar_pasta(pasta)
	blocos += 1


## Dois pais de bases diferentes, com cores bem distantes para dar para ver de onde veio cada uma.
func _pais(bases: Array[PerfilDeBase], base_a: int = 0, base_b: int = 1) -> Array[ReceitaNpc]:
	var pais: Array[ReceitaNpc] = []
	var cores_a := {"pele": "#f7e3d4", "cabelo": "#221c1b", "olhos": "#4f86c6"}
	var cores_b := {"pele": "#5f3d2b", "cabelo": "#f0ddab", "olhos": "#8a5a34"}
	for i: int in 2:
		var base := bases[[base_a, base_b][i]]
		var cat := CatalogoPecas.new(base, Configuracao.pasta_personagens())
		var vazia := ReceitaNpc.new()
		vazia.usar_base(base)
		var pai: ReceitaNpc = Sorteador.sortear(vazia, 100 + i, cat)
		for alvo: String in (cores_a if i == 0 else cores_b):
			pai.cores[alvo] = Color((cores_a if i == 0 else cores_b)[alvo])
		pai.cores["sobrancelha"] = pai.cores["cabelo"]
		pai.id = ["npc_aaaaaaaa", "npc_bbbbbbbb"][i]
		pai.ficha["nome"] = ["Ana Souza", "Beto"][i]
		pais.append(pai)
	return pais


func _vazia(base: PerfilDeBase, catalogo: CatalogoPecas) -> ReceitaNpc:
	var vazia := ReceitaNpc.new()
	vazia.usar_base(base)
	vazia.catalogo = catalogo.versoes.atual()
	return vazia


func _dist(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


## Distância da cor ao segmento entre as duas cores dos pais (0 = em cima da linha).
func _distancia_da_linha(c: Color, a: Color, b: Color) -> float:
	var va := Vector3(a.r, a.g, a.b)
	var linha := Vector3(b.r, b.g, b.b) - va
	var p := Vector3(c.r, c.g, c.b) - va
	var t := clampf(p.dot(linha) / maxf(linha.length_squared(), 0.00001), 0.0, 1.0)
	return (p - linha * t).length()


func _testar_familia(bases: Array[PerfilDeBase]) -> void:
	if bases.any(func(p: PerfilDeBase) -> bool: return catalogo_de(p) == null):
		blocos += 1
		return
	var catalogos := {}
	for base: PerfilDeBase in bases:
		catalogos[base.id] = CatalogoPecas.new(base, Configuracao.pasta_personagens())
	var definicoes := BibliotecaModulos.new().modulos()
	var pais := _pais(bases)
	var antes := [pais[0].para_dicionario(), pais[1].para_dicionario()]
	var erradas: Array[String] = []
	var perto := {"pele": [0, 0, 0], "cabelo": [0, 0, 0], "olhos": [0, 0, 0]}  # só um, só o outro, meio-termo
	var cores_vistas := {}
	var nomes := {}
	for semente: int in 300:
		var base := bases[semente % 2]
		var cat: CatalogoPecas = catalogos[base.id]
		var filho: ReceitaNpc = Familia.gerar(_vazia(base, cat), pais, semente, cat, bases, null, null, definicoes)
		var igual: ReceitaNpc = Familia.gerar(_vazia(base, cat), pais, semente, cat, bases, null, null, definicoes)
		if filho.para_dicionario() != igual.para_dicionario():
			erradas.append("a semente %d não repete o filho" % semente)
		for alvo: String in ["pele", "cabelo", "olhos"]:
			var cor: Color = filho.cores[alvo]
			var ca: Color = pais[0].cores[alvo]
			var cb: Color = pais[1].cores[alvo]
			if _distancia_da_linha(cor, ca, cb) > 0.15:
				erradas.append("%s fora do caminho entre os pais na semente %d" % [alvo, semente])
			var grupo := 0 if _dist(cor, ca) < 0.12 else 1 if _dist(cor, cb) < 0.12 else 2
			perto[alvo][grupo] += 1
		cores_vistas[filho.cores["pele"].to_html() + filho.cores["cabelo"].to_html()] = true
		if filho.cores["sobrancelha"] != filho.cores["cabelo"]:
			erradas.append("sobrancelha não acompanha o cabelo na semente %d" % semente)
		if filho.base != base.id or filho.sexo != base.sexo or filho.e_crianca():
			erradas.append("base ou idade errada na semente %d" % semente)
		if not filho.pecas.has("cabelo") or catalogos[filho.base].peca(filho.pecas["cabelo"]) == null:
			erradas.append("penteado que não existe na base do filho na semente %d: %s" % [semente, filho.pecas])
		# Roupa não se herda: é a do sorteio normal, igual com quaisquer pais.
		var normal: ReceitaNpc = Sorteador.sortear(_vazia(base, cat), semente, cat)
		for encaixe: String in base.encaixes:
			if encaixe != "cabelo" and normal.pecas.get(encaixe, "") != filho.pecas.get(encaixe, ""):
				erradas.append("roupa diferente do sorteio normal (%s) na semente %d" % [encaixe, semente])
		if filho.parentesco != {"pais": ["npc_aaaaaaaa", "npc_bbbbbbbb"]}:
			erradas.append("parentesco: %s" % filho.parentesco)
		var nome: String = filho.ficha["nome"]
		nomes[nome] = true
		if not (nome.ends_with(" Souza") and nome.split(" ").size() == 2):
			erradas.append("sobrenome de um dos pais: %s" % nome)
		if filho.ficha["profissao"].is_empty() or filho.ficha["frase"].is_empty():
			erradas.append("ficha pela metade na semente %d" % semente)
		if filho.id != "" or not filho.avisos.is_empty():
			erradas.append("filho nasce sem id e sem avisos")
	ok(erradas.is_empty(), "300 filhos: %d problemas, ex.: %s" % [erradas.size(), erradas.slice(0, 3)])
	ok([pais[0].para_dicionario(), pais[1].para_dicionario()] == antes, "os pais não mudam")
	for alvo: String in perto:
		var g: Array = perto[alvo]
		ok(g[0] >= 45 and g[1] >= 45 and g[2] >= 45, "%s: às vezes de um (%d), do outro (%d) e meio-termo (%d)" % [alvo, g[0], g[1], g[2]])
	ok(cores_vistas.size() > 150, "irmãos parecidos, mas não iguais: %d combinações de pele e cabelo em 300" % cores_vistas.size())
	ok(nomes.size() > 40, "nomes novos, não os dos pais: %d" % nomes.size())

	# Mesma semente, outros pais, outra roupa dos pais: o filho muda só no que vem dos pais.
	var outros := _pais(bases)
	outros[0].pecas["cima"] = Apoio.peca(bases[0], "cima", "01")
	outros[0].ficha["nome"] = "Ana Souza"
	var f1: ReceitaNpc = Familia.gerar(_vazia(bases[0], catalogos[bases[0].id]), pais, 9, catalogos[bases[0].id], bases)
	var f2: ReceitaNpc = Familia.gerar(_vazia(bases[0], catalogos[bases[0].id]), outros, 9, catalogos[bases[0].id], bases)
	ok(f1.para_dicionario() == f2.para_dicionario(), "a roupa dos pais não influi no filho")
	ok(Familia.gerar(_vazia(bases[0], catalogos[bases[0].id]), pais, 9, catalogos[bases[0].id], bases).para_dicionario()
		!= Familia.gerar(_vazia(bases[0], catalogos[bases[0].id]), pais, 10, catalogos[bases[0].id], bases).para_dicionario(),
		"semente diferente, filho diferente")
	var trocados: Array[ReceitaNpc] = [pais[1], pais[0]]
	ok(Familia.gerar(_vazia(bases[0], catalogos[bases[0].id]), trocados, 9, catalogos[bases[0].id], bases).parentesco["pais"]
		== ["npc_bbbbbbbb", "npc_aaaaaaaa"], "a ordem dos pais fica no parentesco")

	# Sexo diferente do dos pais: o penteado vira o mais parecido da base do filho.
	var esperados_m := {"cabelo_f05": "cabelo_m07", "cabelo_f08": "cabelo_m03", "cabelo_f15": "cabelo_m05", "cabelo_f11": "cabelo_m02"}
	var do_homem := "cabelo_m07"
	var da_filha := "cabelo_f05"
	var das_maes: Array[String] = ["cabelo_f05", "cabelo_f12"]
	if bases[0].entrega:
		esperados_m = {"cabelo_f101": "cabelo_m102", "cabelo_f105": "cabelo_m104", "cabelo_f107": "cabelo_m105"}
		do_homem = "cabelo_m103"
		da_filha = "cabelo_f107"
		das_maes = ["cabelo_f102", "cabelo_f105"]
	for cabelo_f: String in esperados_m:
		var maes := _pais(bases, 0, 0)
		maes[0].pecas["cabelo"] = cabelo_f
		maes[1].pecas["cabelo"] = cabelo_f
		var cat_m: CatalogoPecas = catalogos[bases[1].id]
		var contagem := {}
		for semente: int in 200:
			var filho: ReceitaNpc = Familia.gerar(_vazia(bases[1], cat_m), maes, semente, cat_m, bases)
			contagem[filho.pecas["cabelo"]] = int(contagem.get(filho.pecas["cabelo"], 0)) + 1
		var parecido: String = esperados_m[cabelo_f]
		ok(int(contagem.get(parecido, 0)) >= 120, "filho de %s ganha o parecido da base dele (%s): %s" % [cabelo_f, parecido, contagem])
	# E ao contrário: pais homens e filha mulher.
	var homens := _pais(bases, 1, 1)
	homens[0].pecas["cabelo"] = do_homem
	homens[1].pecas["cabelo"] = do_homem
	var cat_f: CatalogoPecas = catalogos[bases[0].id]
	var parecidas := 0
	for semente: int in 200:
		parecidas += int(Familia.gerar(_vazia(bases[0], cat_f), homens, semente, cat_f, bases).pecas["cabelo"] == da_filha)
	ok(parecidas >= 120, "filha de pais com %s ganha o %s (%d de 200)" % [do_homem, da_filha, parecidas])
	# Mesma base: o penteado do pai, ele mesmo.
	var mesmos := _pais(bases, 0, 0)
	mesmos[0].pecas["cabelo"] = das_maes[0]
	mesmos[1].pecas["cabelo"] = das_maes[1]
	var iguais := 0
	for semente: int in 200:
		iguais += int(Familia.gerar(_vazia(bases[0], cat_f), mesmos, semente, cat_f, bases).pecas["cabelo"] in das_maes)
	ok(iguais >= 120, "na mesma base o filho herda o penteado de um dos pais (%d de 200)" % iguais)

	# Travas valem sobre a herança.
	var cat0: CatalogoPecas = catalogos[bases[0].id]
	var travada := _vazia(bases[0], cat0)
	travada.cores["pele"] = Color("#123456")
	travada.travar("cor:pele", true)
	travada.pecas["cabelo"] = das_maes[1]
	travada.travar("cabelo", true)
	travada.ficha["nome"] = "Nome Fixo"
	travada.travar("ficha:nome", true)
	var fixo := true
	for semente: int in 40:
		var filho := Familia.gerar(travada, pais, semente, cat0, bases)
		fixo = fixo and filho.cores["pele"] == Color("#123456") and filho.pecas["cabelo"] == das_maes[1] and filho.ficha["nome"] == "Nome Fixo"
	ok(fixo, "cor, penteado e nome travados continuam")
	# Perfil e região valem para a roupa, como em qualquer adulto.
	var guarda := Lote.new().perfil_de_sorteio("guarda", "")
	var regiao := Lote.new().regiao_de("litoral")
	var com_perfil := true
	for semente: int in 40:
		var vaz := _vazia(bases[0], cat0)
		vaz.perfil = "guarda"
		vaz.regiao = "litoral"
		var filho := Familia.gerar(vaz, pais, semente, cat0, bases, guarda, regiao)
		var normal := Sorteador.sortear(vaz, semente, cat0, guarda, regiao)
		for encaixe: String in bases[0].encaixes:
			if encaixe != "cabelo" and normal.pecas.get(encaixe, "") != filho.pecas.get(encaixe, ""):
				com_perfil = false
		com_perfil = com_perfil and filho.perfil == "guarda" and filho.regiao == "litoral"
	ok(com_perfil, "a roupa do filho segue o perfil e a região")

	# Ficha: sem sobrenome nos pais, sem sobrenome no filho; com só um deles, o dele.
	var sem := _pais(bases)
	sem[0].ficha["nome"] = "Ana"
	var sem_filho := Familia.gerar(_vazia(bases[0], cat0), sem, 5, cat0, bases)
	ok(not sem_filho.ficha["nome"].contains(" "), "pais sem sobrenome: filho sem sobrenome (%s)" % sem_filho.ficha["nome"])
	var dois := _pais(bases)
	dois[1].ficha["nome"] = "Beto Lima Neto"
	var sobrenomes := {}
	for semente: int in 60:
		sobrenomes[Familia.gerar(_vazia(bases[0], cat0), dois, semente, cat0, bases).ficha["nome"].split(" ", false).slice(1)[0]] = true
	ok(sobrenomes.has("Souza") and sobrenomes.has("Lima"), "o sobrenome vem às vezes de um e às vezes do outro: %s" % [sobrenomes.keys()])

	# Módulos: o filho usa os dos pais e o campo "familia" recebe o laço, sem caso especial de módulo.
	var com_vida := _pais(bases)
	com_vida[0].modulos = {"vida": {"versao": 1, "campos": {"sonho": "Ver o mar"}}, "equipamento": {"versao": 1, "campos": {"botas": "couro"}}}
	var menino: ReceitaNpc = Familia.gerar(_vazia(bases[1], catalogos[bases[1].id]), com_vida, 3, catalogos[bases[1].id], bases, null, null, definicoes)
	var menina: ReceitaNpc = Familia.gerar(_vazia(bases[0], cat0), com_vida, 3, cat0, bases, null, null, definicoes)
	ok(menino.modulos["vida"]["campos"] == {"familia": "Filho de Ana Souza e Beto"}
		and menina.modulos["vida"]["campos"] == {"familia": "Filha de Ana Souza e Beto"}, "laço no campo família: %s" % [menino.modulos])
	ok(menino.modulos["equipamento"]["campos"].is_empty(), "outro módulo dos pais vai vazio: %s" % [menino.modulos["equipamento"]])
	ok(sem_filho.modulos.is_empty(), "sem módulo nos pais, o filho não tem módulo")
	var sem_definicao := Familia.gerar(_vazia(bases[1], catalogos[bases[1].id]), com_vida, 3, catalogos[bases[1].id], bases)
	ok(sem_definicao.modulos["vida"]["campos"].is_empty(), "sem a definição do módulo, só o módulo vazio")

	# Formas: sem formas nos pais, nada inventado; com, herdadas e presas entre -1 e 1.
	ok(menino.formas.is_empty() and sem_filho.formas.is_empty(), "pais sem formas: o filho fica sem formas")
	var com_formas := _pais(bases)
	com_formas[0].formas = {"largura_rosto": 0.8, "altura": -0.4, "so_da_mae": 1.0}
	com_formas[1].formas = {"largura_rosto": -0.6, "altura": -0.2}
	var vistas := {"mae": 0, "pai": 0, "meio": 0}
	var formas_ok := true
	for semente: int in 300:
		var filho := Familia.gerar(_vazia(bases[0], cat0), com_formas, semente, cat0, bases)
		var v: float = filho.formas["largura_rosto"]
		vistas["mae" if absf(v - 0.8) < 0.1 else "pai" if absf(v + 0.6) < 0.1 else "meio"] += 1
		formas_ok = formas_ok and filho.formas.size() == 3 and filho.formas["so_da_mae"] > 0.9 \
			and filho.formas.values().all(func(x: float) -> bool: return x >= -1.0 and x <= 1.0) \
			and filho.formas["altura"] >= -0.5 and filho.formas["altura"] <= -0.1
	ok(formas_ok and vistas["mae"] > 45 and vistas["pai"] > 45 and vistas["meio"] > 45, "formas herdadas: %s" % vistas)

	# Parentesco na pasta.
	var pasta := pasta_de_teste("parentesco")
	var mae := pais[0]
	var pai := pais[1]
	ok(mae.salvar(pasta.path_join("ana.npc.json")) == OK and pai.salvar(pasta.path_join("beto.npc.json")) == OK, "salvar os pais")
	var lote_dos_filhos := Lote.new()
	var filhos := lote_dos_filhos.gerar({"quantidade": 3, "semente": 1, "pais": [mae, pai], "definicoes": definicoes})
	ok(filhos.size() == 3, "lote de filhos: %d (%s)" % [filhos.size(), lote_dos_filhos.erro])
	var gravado := Lote.salvar(filhos, pasta)
	ok(gravado["erro"] == "" and gravado["caminhos"].size() == 3, "salvar os filhos: %s" % gravado["erro"])
	var ids := {}
	for caminho: String in gravado["caminhos"]:
		var lida: ReceitaNpc = ReceitaNpc.carregar(caminho)
		ids[lida.id] = true
		ok(lida.parentesco == {"pais": ["npc_aaaaaaaa", "npc_bbbbbbbb"]} and not lida.id.is_empty(), "o filho salvo guarda os pais e ganha id")
	ok(ids.size() == 3, "cada filho com o seu id")
	ok(Parentesco.filhos_na_pasta("npc_aaaaaaaa", pasta).size() == 3 and Parentesco.filhos_na_pasta("npc_bbbbbbbb", pasta).size() == 3
		and Parentesco.filhos_na_pasta("npc_cccccccc", pasta).is_empty(), "achar os filhos pela pasta")
	var um_filho: ReceitaNpc = ReceitaNpc.carregar(gravado["caminhos"][0])
	var os_pais := Parentesco.pais_na_pasta(um_filho, pasta)
	ok(os_pais.size() == 2 and (os_pais[0]["receita"] as ReceitaNpc).id == "npc_aaaaaaaa", "achar os pais pela pasta")
	ok(Parentesco.irmaos_na_pasta(um_filho, pasta).size() == 2, "achar os irmãos pela pasta")
	# O campo "filhos" escrito à mão também vale.
	var madrinha: ReceitaNpc = ReceitaNpc.de_dicionario(pais[0].para_dicionario())
	madrinha.id = "npc_dddddddd"
	madrinha.parentesco = {"filhos": [um_filho.id]}
	madrinha.salvar(pasta.path_join("madrinha.npc.json"))
	ok(Parentesco.filhos_na_pasta("npc_dddddddd", pasta).size() == 1, "filhos listados à mão na receita do pai")
	apagar_pasta(pasta)

	# Lote de filhos: repete, 10 são os primeiros de 12, sem repetidos, pedidos errados recusados.
	var dados := func(lista: Array[ReceitaNpc]) -> Array:
		return lista.map(func(r: ReceitaNpc) -> Dictionary: return r.para_dicionario())
	var pedido := {"quantidade": 30, "semente": 3, "pais": pais, "definicoes": definicoes, "perfil": "campones"}
	var trinta := Lote.new().gerar(pedido)
	var dez := pedido.duplicate()
	dez["quantidade"] = 10
	ok(trinta.size() == 30 and dados.call(Lote.new().gerar(pedido)) == dados.call(trinta), "a mesma semente repete os filhos")
	ok(dados.call(Lote.new().gerar(dez)) == dados.call(trinta).slice(0, 10), "10 filhos são os primeiros de 30")
	var assinaturas := {}
	for f: ReceitaNpc in trinta:
		assinaturas[Lote.assinatura(f)] = true
	ok(assinaturas.size() == 30, "filhos sem repetidos: %d" % assinaturas.size())
	ok(trinta.all(func(f: ReceitaNpc) -> bool: return f.perfil == "campones" and f.sexo == ["f", "m"][trinta.find(f) % 2]),
		"o lote de filhos alterna o sexo e segue o perfil")
	var so_um := Lote.new()
	ok(so_um.gerar({"quantidade": 2, "pais": [pais[0]]}).is_empty() and not so_um.erro.is_empty(), "um pai só não basta: %s" % so_um.erro)
	var pequeno := ReceitaNpc.de_dicionario(pais[0].para_dicionario())
	pequeno.idade = "crianca"
	var com_crianca := Lote.new()
	ok(com_crianca.gerar({"quantidade": 2, "pais": [pais[0], pequeno]}).is_empty() and com_crianca.erro.contains("Criança"),
		"criança não é pai nem mãe: %s" % com_crianca.erro)
	var em_menino := Lote.new().gerar({"quantidade": 4, "semente": 1, "sexo": "m", "pais": pais})
	ok(em_menino.size() == 4 and em_menino.all(func(f: ReceitaNpc) -> bool: return f.sexo == "m" and f.base == bases[1].id),
		"filhos só do sexo pedido")
	blocos += 1


func _testar_familia_de_crianca(bases: Array[PerfilDeBase]) -> void:
	if bases.any(func(p: PerfilDeBase) -> bool: return catalogo_de(p) == null):
		blocos += 1
		return
	var pasta_real := Configuracao.pasta_personagens()
	var pais := _pais(bases)
	var pelado := _catalogos_com_infantis(bases, 0)
	ProjectSettings.set_setting(Configuracao.PASTA_PERSONAGENS, pelado["pasta"])
	var recusa := Lote.new()
	ok(recusa.gerar({"quantidade": 3, "pais": pais, "idade": "crianca"}).is_empty()
		and recusa.erro.contains("gerar.py --so infantil" if bases[0].entrega else TravaCrianca.EXPLICACAO),
		"filho criança sem peça infantil é recusado com a explicação: %s" % recusa.erro)
	ProjectSettings.set_setting(Configuracao.PASTA_PERSONAGENS, pasta_real)
	apagar_pasta(pelado["pasta"])
	var montado := _catalogos_com_infantis(bases, 3)
	ProjectSettings.set_setting(Configuracao.PASTA_PERSONAGENS, montado["pasta"])
	var infantis: Dictionary = montado["ids"][bases[0].id].duplicate()
	infantis.merge(montado["ids"][bases[1].id])
	var erradas: Array[String] = []
	var filhos := Lote.new().gerar({"quantidade": 40, "semente": 2, "pais": pais, "idade": "crianca"})
	ok(filhos.size() == 40, "40 filhos crianças: %d" % filhos.size())
	var cabelos := {}
	for f: ReceitaNpc in filhos:
		if not f.e_crianca() or not f.perfil.is_empty() or not f.formas.is_empty():
			erradas.append("criança sem a trava: %s" % f.ficha["nome"])
		for id: String in f.pecas.values():
			if not infantis.has(id):
				erradas.append("peça de adulto %s em %s" % [id, f.ficha["nome"]])
		cabelos[f.pecas.get("cabelo", "")] = true
		if not (f.cores.has("pele") and f.cores.has("cabelo") and f.cores.has("olhos") and f.cores.has("sobrancelha")) or f.parentesco.get("pais", []).size() != 2 or f.ficha["profissao"] == "" or TravaCrianca.e_profissao_de_adulto(f.ficha["profissao"]):
			erradas.append("cores, pais ou ofício de %s" % f.ficha["nome"])
	ok(erradas.is_empty(), "filhos crianças: %d problemas, ex.: %s" % [erradas.size(), erradas.slice(0, 3)])
	ok(cabelos.keys().all(func(id: String) -> bool: return id == "" or infantis.has(id)), "penteado de criança só infantil: %s" % [cabelos.keys()])
	ProjectSettings.set_setting(Configuracao.PASTA_PERSONAGENS, pasta_real)
	apagar_pasta(montado["pasta"])
	blocos += 1


func _testar_aba_familia(bases: Array[PerfilDeBase]) -> void:
	if bases.any(func(p: PerfilDeBase) -> bool: return catalogo_de(p) == null):
		blocos += 1
		return
	var pasta := pasta_de_teste("aba_familia")
	var pasta_real := Configuracao.pasta_personagens()
	var painel := Painel.new()
	painel.arquivo_historico = pasta.path_join("historico.json")
	painel.arquivo_favoritos = pasta.path_join("favoritos.json")
	raiz.add_child(painel)
	painel.ao_abrir()
	var aba := painel.familia
	aba.pasta_receitas = pasta.path_join("receitas")
	ok(aba.get_parent() == painel._abas_direita and aba.name == "Família", "a aba Família está ao lado das outras")
	ok(not aba.lista._controles.visible and aba.lista._lista != null, "dentro dela, a lista do lote sem os controles de geração")
	ok(aba.gerar() == "Escolha os dois pais primeiro", "sem pais não gera: %s" % aba._situacao.text)
	ok(not aba._crianca.disabled and not aba._aviso_crianca.visible, "com a roupa infantil do catálogo, a opção criança está ligada")

	# Pai da tela (salvo), mãe de arquivo, e um favorito.
	painel.sortear_com(40)
	var arquivo_pai := pasta.path_join("receitas/pai.npc.json")
	painel.salvar_receita(arquivo_pai)
	var id_pai := painel.receita.id
	ok(not id_pai.is_empty() and aba.escolher_da_tela(0) == "" and aba.pai(0).id == id_pai, "escolher o NPC da tela, salvo")
	ok(aba._descricoes[0].text.begins_with("NPC da tela") and not aba._descricoes[0].text.contains("ainda não salvo"), "origem à vista")
	painel.nova_receita(bases[1])
	painel.sortear_com(41)
	var arquivo_mae := pasta.path_join("receitas/mae.npc.json")
	painel.salvar_receita(arquivo_mae)
	var id_mae := painel.receita.id
	ok(aba.escolher_arquivo(1, arquivo_mae) == "" and aba.pai(1).id == id_mae and aba._descricoes[1].text.begins_with("mae.npc.json"),
		"escolher um arquivo")
	ok(aba.escolher_arquivo(1, pasta.path_join("nao_existe.npc.json")).contains("Não consegui ler") and aba.pai(1).id == id_mae,
		"arquivo que não existe não troca o pai")
	painel.sortear_com(42)
	painel.alternar_favorito()
	aba.atualizar()
	ok(aba._escolher_favorito[0].item_count == 2 and not aba._escolher_favorito[0].disabled, "o favorito aparece na lista de escolha")
	ok(aba.escolher_favorito(0, 0) == "" and aba.pai(0).semente == 42 and aba._descricoes[0].text.contains("favorito"), "escolher um favorito")
	ok(aba._descricoes[0].text.contains("ainda não salvo") or not painel.receita.id.is_empty(), "NPC sem id avisa que não fica ligado")
	aba.escolher_arquivo(0, arquivo_pai)
	ok(aba.pai(0).id == id_pai, "voltou ao pai do arquivo")

	# Gerar os irmãos.
	aba._quantidade.value = 8
	aba._semente.text = "7"
	aba.gerar()
	ok(aba.lista.gerando(), "gerar os filhos começa sem travar")
	await aba.lista.terminou
	var irmaos: Array = aba.lista.itens().map(func(item: Dictionary) -> ReceitaNpc: return item["receita"])
	ok(irmaos.size() == 8 and irmaos.all(func(r: ReceitaNpc) -> bool: return r.parentesco.get("pais", []) == [id_pai, id_mae] and not r.e_crianca()),
		"8 filhos ligados aos dois pais: %d" % irmaos.size())
	var assinaturas := {}
	for r: ReceitaNpc in irmaos:
		assinaturas[Lote.assinatura(r)] = true
	ok(assinaturas.size() == 8 and irmaos.any(func(r: ReceitaNpc) -> bool: return r.sexo == "f") and irmaos.any(func(r: ReceitaNpc) -> bool: return r.sexo == "m"),
		"irmãos diferentes entre si, dos dois sexos")
	ok(aba.lista._situacao.text.contains("Filhos de"), "a situação diz de quem são os filhos: %s" % aba.lista._situacao.text)
	var de_novo: Array = []
	aba.gerar()
	await aba.lista.terminou
	de_novo = aba.lista.itens().map(func(item: Dictionary) -> Dictionary: return item["receita"].para_dicionario())
	ok(de_novo == irmaos.map(func(r: ReceitaNpc) -> Dictionary: return r.para_dicionario()), "a mesma semente dá os mesmos filhos")

	# Marcar e salvar os escolhidos.
	aba.lista.marcar(1, true)
	aba.lista.marcar(4, true)
	var caminhos := aba.lista.salvar_marcados()
	ok(caminhos.size() == 2 and FileAccess.file_exists(caminhos[0]), "salvar os dois marcados")
	var salvo: ReceitaNpc = ReceitaNpc.carregar(caminhos[0])
	ok(salvo.parentesco == {"pais": [id_pai, id_mae]} and not salvo.id.is_empty() and salvo.id != id_pai, "o filho salvo tem id e pais")
	ok(Parentesco.filhos_na_pasta(id_pai, pasta.path_join("receitas")).size() == 2, "os pais acham os dois filhos salvos")
	# Abrir um filho na edição.
	aba.lista.abrir(1)
	ok(painel._abas_direita.current_tab == 0 and painel.receita.parentesco.get("pais", []) == [id_pai, id_mae], "abrir o filho na aba NPC")
	ok(painel.receita.id == salvo.id, "o filho já salvo abre pelo arquivo, com o mesmo id")

	# Pais de outra forma: criança não serve de pai; pai que não existe.
	var pequeno := ReceitaNpc.de_dicionario(painel.receita.para_dicionario())
	pequeno.idade = TravaCrianca.IDADE
	ok(aba.definir_pai(0, pequeno, "x").contains("Criança") and aba.pai(0).id == id_pai, "criança não é pai nem mãe")
	ok(aba.definir_pai(0, ReceitaNpc.de_dicionario({"base": "nao_existe"}), "x").contains("não está instalada"), "base que não existe")
	await raiz.get_tree().process_frame
	painel.free()

	# Com peças infantis no catálogo, a opção criança liga e os filhos vêm infantis.
	var montado := _catalogos_com_infantis(bases, 3)
	ProjectSettings.set_setting(Configuracao.PASTA_PERSONAGENS, montado["pasta"])
	painel = Painel.new()
	painel.arquivo_historico = pasta.path_join("historico2.json")
	painel.arquivo_favoritos = pasta.path_join("favoritos2.json")
	raiz.add_child(painel)
	painel.ao_abrir()
	aba = painel.familia
	aba.pasta_receitas = pasta.path_join("receitas2")
	ok(not aba._crianca.disabled and not aba._aviso_crianca.visible, "com peça infantil, a opção criança liga")
	aba.escolher_arquivo(0, arquivo_pai)
	aba.escolher_arquivo(1, arquivo_mae)
	aba._crianca.button_pressed = true
	ok(aba._perfil.disabled, "criança: sem perfil")
	aba._quantidade.value = 5
	aba._semente.text = "3"
	aba.gerar()
	await aba.lista.terminou
	var infantis: Dictionary = montado["ids"][bases[0].id].duplicate()
	infantis.merge(montado["ids"][bases[1].id])
	var criancas: Array = aba.lista.itens().map(func(item: Dictionary) -> ReceitaNpc: return item["receita"])
	ok(criancas.size() == 5 and criancas.all(func(r: ReceitaNpc) -> bool:
		return r.e_crianca() and r.perfil.is_empty() and r.pecas.values().all(func(id: String) -> bool: return infantis.has(id))),
		"filhos crianças só com peça infantil (%d)" % criancas.size())
	await raiz.get_tree().process_frame
	painel.free()
	ProjectSettings.set_setting(Configuracao.PASTA_PERSONAGENS, pasta_real)
	apagar_pasta(montado["pasta"])
	apagar_pasta(pasta)
	blocos += 1
