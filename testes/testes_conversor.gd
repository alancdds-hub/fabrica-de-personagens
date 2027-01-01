extends RefCounted
## Testes do conversor de receita antiga (BP2.7). Precisa da base própria gerada; sem ela, só a tabela é conferida.
## Chamado pelo testar.gd, ou sozinho por testar_conversor.gd.

const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const PerfilDeBase := preload("res://addons/fabrica_personagens/nucleo/perfil_de_base.gd")
const PerfilDeSorteio := preload("res://addons/fabrica_personagens/nucleo/perfil_de_sorteio.gd")
const CatalogoPecas := preload("res://addons/fabrica_personagens/nucleo/catalogo_pecas.gd")
const ReceitaNpc := preload("res://addons/fabrica_personagens/nucleo/receita_npc.gd")
const Conversor := preload("res://addons/fabrica_personagens/nucleo/conversor_de_receita.gd")
const Sorteador := preload("res://addons/fabrica_personagens/nucleo/sorteador.gd")
const Infancia := preload("res://addons/fabrica_personagens/nucleo/infancia.gd")
const Montador := preload("res://addons/fabrica_personagens/nucleo/montador.gd")
const Assador := preload("res://addons/fabrica_personagens/nucleo/assador.gd")
const Cidade := preload("res://addons/fabrica_personagens/nucleo/cidade.gd")
const Dados := preload("res://addons/fabrica_personagens/nucleo/dados.gd")
const Parecido := preload("res://addons/fabrica_personagens/nucleo/parecido.gd")

const BLOCOS := 7
## O que a conversão não pode mudar em ninguém.
const IGUAIS: Array[String] = ["id", "tipo", "semente", "perfil", "classe", "regiao", "idade", "ficha", "parentesco", "decalques",
	"animacoes", "modulos", "emblema", "etiquetas", "sorteados", "pose", "expressao", "expressao_forca", "do_futuro"]
const SORTEADAS := 150

var total := 0
var falhas := 0
var blocos := 0
var _bases: Dictionary[String, PerfilDeBase] = {}
var _catalogos: Dictionary[String, CatalogoPecas] = {}


## Desliga a chave dos bonecos de teste, que esconde a base própria, e a devolve como estava.
func rodar() -> void:
	var antes := Configuracao.bonecos_de_teste
	Configuracao.bonecos_de_teste = false
	for base: PerfilDeBase in Configuracao.carregar_bases():
		_bases[base.id] = base
		_catalogos[base.id] = CatalogoPecas.new(base, Configuracao.pasta_personagens())
	_testar_tabela()
	if _bases.values().any(func(b: PerfilDeBase) -> bool: return b.entrega and not _catalogos[b.id].erro.is_empty()):
		print("AVISO: sem a base própria gerada; o conversor não foi testado")
		blocos = BLOCOS
	else:
		_testar_uma()
		_testar_sorteadas()
		_testar_trajes_e_guardado()
		_testar_o_que_nao_tem_par()
		_testar_criancas()
		_testar_arquivos()
	Configuracao.bonecos_de_teste = antes


func _ok(condicao: bool, texto: String) -> void:
	total += 1
	if not condicao:
		falhas += 1
		print("FALHOU: ", texto)


func _antiga(sexo: String, mais: Dictionary = {}) -> ReceitaNpc:
	var d := {"versao": 1, "id": "npc_0123456789abcdef", "fonte": "vroid", "base": "vroid_feminino" if sexo == "f" else "vroid_masculino",
		"sexo": sexo, "semente": 7, "catalogo": 5}
	d.merge(mais, true)
	return ReceitaNpc.de_dicionario(d)


func _tem(r: Conversor.Resultado, trecho: String) -> bool:
	return Array(r.avisos).any(func(a: String) -> bool: return a.contains(trecho))


## Toda peça que a base antiga já teve tem par: na tabela, ou por ser nossa e existir nas duas. E o par existe.
func _testar_tabela() -> void:
	var tabela: Dictionary = Dados.de_texto(FileAccess.get_file_as_string(Conversor.ARQUIVO))["dados"]["bases"]
	for id: String in _bases:
		_ok(tabela.has(id) != _bases[id].entrega, "%s: só base antiga se converte" % id)
	for de: String in tabela:
		var para: String = tabela[de]["para"]
		var versoes := _catalogos[de].versoes
		_ok(_bases[para].entrega and _bases[para].sexo == _bases[de].sexo, "%s vai para uma base de entrega do mesmo sexo" % de)
		var sem_par: Array[String] = []
		for encaixe: String in _bases[de].encaixes:
			for versao: int in range(1, versoes.atual() + 1):
				for id: String in versoes.ids(de, encaixe, versao):
					if not tabela[de]["pecas"].has(id) and not versoes.conhece_peca(para, id) and not sem_par.has(id):
						sem_par.append(id)
		_ok(sem_par.is_empty(), "%s: peças sem par: %s" % [de, sem_par])
		var erradas: Array[String] = []
		for id: String in tabela[de]["pecas"]:
			var linha: Dictionary = tabela[de]["pecas"][id]
			if not versoes.conhece_peca(de, id) or str(linha.get("nome", "")).is_empty() or linha["vira"].is_empty():
				erradas.append(id)
			for encaixe: String in linha["vira"]:
				for nova: String in linha["vira"][encaixe]:
					if not versoes.ids(para, encaixe, 0).has(nova) or versoes.e_infantil(para, nova):
						erradas.append("%s -> %s" % [id, nova])
			for alvo: String in linha.get("cores", {}):
				if not _bases[para].alvos_de_cor.has(alvo) or not Color.html_is_valid(linha["cores"][alvo]):
					erradas.append("%s: cor %s" % [id, alvo])
		_ok(erradas.is_empty(), "%s: linhas erradas na tabela: %s" % [de, erradas])
		# O conversor deixa itens, emblema e camadas como estão: isso só vale se a base nova tiver os mesmos lugares.
		_ok(_bases[de].campos_com_item == _bases[para].campos_com_item and _bases[para].lugares_de_emblema.has_all(_bases[de].lugares_de_emblema.keys())
			and _bases[para].dados_das_camadas()["lugares"].has_all(_bases[de].dados_das_camadas()["lugares"].keys()), "%s: mesmos lugares de item, emblema e camada" % de)
	blocos += 1


func _testar_uma() -> void:
	var velha := _antiga("f", {
		"pecas": {"cabelo": "cabelo_f05", "cima": "cima_f04", "baixo": "baixo_f06", "calcado": "calcado_f03"},
		"cores": {"pele": "#d6a47f", "olhos": "#4f86c6", "roupa": "#808080"},
		"formas": {"peso_geral": -0.6, "corpo_busto": 0.3, "rosto_queixo": -0.4}, "altura": 1.04, "idade": "velho",
		"ficha": {"nome": "Ana Prado", "profissao": "costureira", "frase": "Oi"}, "parentesco": {"pais": ["npc_aaaaaaaaaaaaaaaa"]},
		"travas": ["cabelo", "cor:roupa", "ficha:nome"], "decalques": [{"desenho": "bordado_estrela", "lugar": "costas"}],
		"etiquetas": ["curandeira"], "do_futuro": {"a": "b"}})
	var antes := velha.para_dicionario()
	var r := Conversor.new().converter(velha)
	_ok(r.erro.is_empty() and r.receita != null, "converte: %s" % r.erro)
	if r.receita == null:
		return
	var d := r.receita.para_dicionario()
	_ok(velha.para_dicionario() == antes, "a receita recebida não muda")
	for campo: String in IGUAIS:
		_ok(d.get(campo) == antes.get(campo), "%s fica igual: %s" % [campo, d.get(campo)])
	_ok(d["base"] == "propria_feminino" and d["fonte"] == "propria" and d["sexo"] == "f" and d["catalogo"] == _catalogos["propria_feminino"].versoes.atual(), "base nova")
	_ok(d["pecas"] == {"cabelo": "cabelo_f104", "cima": "cima_f52", "baixo": "baixo_f56", "calcado": "calcado_f102", "rosto": "rosto_f101", "olhos": "olhos_f101"},
		"as peças mais parecidas: %s" % d["pecas"])
	_ok(d["cores"]["pele"] == "#d6a47f" and d["cores"]["olhos"] == "#4f86c6", "cores da pessoa ficam")
	_ok(r.receita.cores["cabelo"].is_equal_approx(Color.html(_bases["vroid_feminino"].cor_da_textura["cabelo"].to_html(false))), "a cor que a receita não dizia é a da textura antiga")
	var meia: Color = Color("#8f95a3") * Color("#808080")
	_ok(d["cores"]["roupa"] == "#" + meia.to_html(false) and d["cores"].has("calca") and d["cores"].has("couro"), "a tinta entra na cor de cada peça: %s" % d["cores"])
	_ok(d["formas"]["peso_geral"] == -0.5 and d["formas"]["corpo_busto"] == 0.3 and d["altura"] == 1.04, "formas no limite da base nova: %s" % d["formas"])
	_ok(d["travas"] == ["cabelo", "cor:roupa", "cor:blusa", "cor:couro", "cor:calca", "ficha:nome"], "a trava da cor da roupa vale para as quatro: %s" % [d["travas"]])
	for trecho: String in ["camisa solta (cima_f04)", "saia comprida reta (baixo_f06)", "sapato (calcado_f03)", "comprido solto (cabelo_f05)", "Peso foi de -0.60 para -0.50", "Rosto:"]:
		_ok(_tem(r, trecho), "avisa: %s" % trecho)
	_ok(Conversor.new().converter(velha).receita.para_dicionario() == d, "a mesma receita dá sempre o mesmo resultado")
	_ok(not Conversor.new().converter(r.receita).erro.is_empty(), "receita já convertida não se converte de novo")

	# Saia curta não combina com a blusa de vila, que já traz a saia: entra a calça por baixo.
	var saia := Conversor.new().converter(_antiga("f", {"pecas": {"cima": "cima_f01", "baixo": "baixo_f04", "calcado": "calcado_f01"}}))
	_ok(saia.receita.pecas["cima"] == "cima_f101" and saia.receita.pecas["baixo"] == "baixo_f101" and not saia.receita.pecas.has("cabelo"), "escolhe o par que combina; careca segue careca: %s" % saia.receita.pecas)
	var conjunto := Conversor.new().converter(_antiga("m", {"pecas": {"conjunto": "conjunto_m06"}, "travas": ["conjunto"]}))
	_ok(conjunto.receita.pecas.get("cima") == "cima_m56" and conjunto.receita.pecas.get("baixo") == "baixo_m101" and conjunto.receita.pecas.get("calcado") == "calcado_m101",
		"o conjunto vira três peças: %s" % conjunto.receita.pecas)
	_ok(Array(conjunto.receita.travas) == ["cima", "baixo", "calcado"], "e a trava dele, três travas: %s" % conjunto.receita.travas)
	var nossa := Conversor.new().converter(_antiga("m", {"pecas": {"cima": "cima_m51", "baixo": "baixo_m51", "calcado": "calcado_m01", "cabeca": "cabeca_m53", "ombros": "ombros_m51"}}))
	_ok(nossa.receita.pecas["cima"] == "cima_m51" and nossa.receita.pecas["ombros"] == "ombros_m51" and not _tem(nossa, "cima_m51") and not _tem(nossa, "ombros_m51"),
		"peça nossa continua a mesma, sem aviso: %s" % nossa.avisos)
	var chapeu := Conversor.new().converter(_antiga("f", {"pecas": {"cima": "cima_f04", "baixo": "baixo_f02", "calcado": "calcado_f01", "cabeca": "cabeca_f54"}}))
	_ok(_tem(chapeu, "cabeca_f54) fica da mesma cor"), "avisa quando duas peças passam a dividir a cor: %s" % chapeu.avisos)
	blocos += 1


## Gente de todos os perfis, nas versões do catálogo da base antiga: ninguém perde o que é dele, ninguém fica sem roupa, e o par combina.
func _testar_sorteadas() -> void:
	var perfis: Array[PerfilDeSorteio] = [null]
	perfis.append_array(Configuracao.carregar_perfis_de_sorteio())
	var conversor := Conversor.new()
	var erradas: Array[String] = []
	for de: PerfilDeBase in _bases.values():
		if de.entrega:
			continue
		for i: int in SORTEADAS:
			var vazia := ReceitaNpc.new()
			vazia.usar_base(de)
			vazia.id = "npc_%016d" % i
			vazia.catalogo = 1 + i % 9
			var velha := Sorteador.sortear(vazia, i * 7919 + 13, _catalogos[de.id], perfis[i % perfis.size()])
			var r := conversor.converter(velha)
			if r.receita == null:
				erradas.append("%d: %s" % [i, r.erro])
				continue
			var a := velha.para_dicionario()
			var d := r.receita.para_dicionario()
			for campo: String in IGUAIS:
				if a.get(campo) != d.get(campo):
					erradas.append("%d: %s mudou" % [i, campo])
			var base := _bases[r.receita.base]
			for encaixe: String in r.receita.pecas:
				var peca := _catalogos[base.id].peca(r.receita.pecas[encaixe])
				if peca == null or peca.encaixe != encaixe or not base.combina(peca.id, r.receita.pecas.values()) \
						or r.receita.pecas.keys().any(func(outro: String) -> bool: return outro != encaixe and base.conflitam(encaixe, outro)):
					erradas.append("%d: %s em %s" % [i, r.receita.pecas[encaixe], r.receita.pecas])
			if _tem(r, "e saiu"):
				erradas.append("%d: %s" % [i, r.avisos])
			if not (r.receita.pecas.has("vestido") or r.receita.pecas.has_all(["cima", "baixo"])):
				erradas.append("%d: sem roupa: %s" % [i, r.receita.pecas])
	_ok(erradas.is_empty(), "sorteadas: %d problemas, ex.: %s" % [erradas.size(), erradas.slice(0, 3)])
	blocos += 1


func _testar_trajes_e_guardado() -> void:
	var velha := _antiga("f", {"pecas": {"cabelo": "cabelo_f04", "cima": "cima_f04", "baixo": "baixo_f02", "calcado": "calcado_f01"}, "cores": {"roupa": "#ffffff"},
		"trajes": {"festa": {"nome": "Festa", "pecas": {"vestido": "vestido_f02", "calcado": "calcado_f04"}, "cores": {"roupa": "#112233"}, "emblema": {"desenho": "lua"}}},
		"guardado": {"crianca": {"idade": "crianca", "pecas": {"cabelo": "cabelo_f12", "cima": "cima_f71", "baixo": "baixo_f72", "calcado": "calcado_f71"}, "cores": {"roupa": "#ffe08a"}}}})
	var r := Conversor.new().converter(velha)
	var festa: Dictionary = r.receita.trajes["festa"]
	_ok(festa["pecas"] == {"vestido": "vestido_f57", "calcado": "calcado_f102"} and festa["nome"] == "Festa" and festa["emblema"] == {"desenho": "lua"}, "o traje também se converte: %s" % festa)
	_ok(festa["cores"].get("roupa") == "#" + (Color("#ecc9cf") * Color("#112233")).to_html(false) and _tem(r, "traje festa: "), "com a cor dele e aviso: %s" % festa["cores"])
	var base := _bases[r.receita.base]
	var vestida := Assador.receita_do_traje(r.receita, "festa", base)
	_ok(vestida.pecas.get("rosto") == "rosto_f101" and vestida.avisos.is_empty(), "o traje veste na base nova")
	var crianca: Dictionary = r.receita.guardado["crianca"]
	_ok(crianca["pecas"].get("cima") == "cima_f71" and crianca["pecas"].get("baixo") == "baixo_f72" and base.cabelos_infantis.has(crianca["pecas"].get("cabelo"))
		and not crianca["pecas"].has("rosto"), "o lado criança guarda a roupa infantil dele: %s" % crianca)
	var virou := Infancia.virar_crianca(r.receita, _catalogos[base.id])
	_ok(virou.e_crianca() and virou.pecas.get("cima") == "cima_f71" and base.falta_na_roupa_infantil(virou.pecas.keys()).is_empty(), "e volta criança com ela: %s" % virou.pecas)
	blocos += 1


func _testar_o_que_nao_tem_par() -> void:
	var r := Conversor.new().converter(_antiga("m", {"pecas": {"cima": "cima_m99", "asa": "asa_azul", "calcado": "calcado_m01"}, "cores": {"pele": "azul"}}))
	_ok(r.receita.pecas.keys().all(func(e: String) -> bool: return e in ["calcado", "rosto", "olhos"]), "o que ninguém conhece sai: %s" % r.receita.pecas)
	_ok(_tem(r, "cima_m99 não tem par") and _tem(r, "asa_azul não tem par") and _tem(r, "aparece com Camisa e gibão") and _tem(r, "ao ler a receita: cores.pele"),
		"e tudo é avisado: %s" % r.avisos)
	for base: String in ["", "nao_existe", "propria_feminino"]:
		var outra := ReceitaNpc.de_dicionario({"base": base})
		_ok(Conversor.new().converter(outra).receita == null and not Conversor.new().e_antiga(outra), "base \"%s\" não se converte" % base)
	Configuracao.bonecos_de_teste = true
	var escondida := Conversor.new().converter(_antiga("f"))
	Configuracao.bonecos_de_teste = false
	_ok(escondida.receita == null and escondida.erro.contains("não está instalada"), "sem a base própria, diz por quê")
	blocos += 1


func _testar_criancas() -> void:
	for sexo: String in ["f", "m"]:
		var de := _bases["vroid_feminino" if sexo == "f" else "vroid_masculino"]
		if not _catalogos[de.id].tem_infantis():
			print("AVISO: sem as roupas infantis do VRoid; a criança não foi convertida")
			continue
		for semente: int in 12:
			var vazia := ReceitaNpc.new()
			vazia.usar_base(de)
			vazia.id = "npc_%016d" % semente
			vazia.catalogo = 9
			vazia.idade = "crianca"
			var velha := Sorteador.sortear(vazia, semente, _catalogos[de.id])
			var r := Conversor.new().converter(velha)
			var catalogo := _catalogos[r.receita.base]
			_ok(r.receita.e_crianca() and r.receita.formas.is_empty() and r.receita.pecas.values().all(func(id: String) -> bool: return catalogo.serve(id, true))
				and catalogo.perfil.falta_na_roupa_infantil(r.receita.pecas.keys()).is_empty(), "criança %s %d só com roupa infantil completa: %s" % [sexo, semente, r.receita.pecas])
			for encaixe: String in ["cima", "baixo", "calcado", "vestido"]:
				_ok(velha.pecas.get(encaixe) == r.receita.pecas.get(encaixe), "e a mesma de antes: %s" % encaixe)
			_ok(r.receita.ficha == velha.ficha and r.receita.id == velha.id, "a criança é a mesma pessoa")
			if semente == 0:
				var montador := Montador.new(catalogo)
				var npc := montador.montar(r.receita)
				_ok(npc != null and montador.avisos.is_empty(), "a criança monta: %s" % montador.avisos)
				if npc != null:
					npc.free()
	# Criança que chegou sem roupa sai vestida, com aviso.
	var nua := Conversor.new().converter(_antiga("f", {"idade": "crianca"}))
	_ok(_bases["propria_feminino"].falta_na_roupa_infantil(nua.receita.pecas.keys()).is_empty() and _tem(nua, "faltava para a roupa infantil"), "roupa infantil completada com aviso: %s" % nua.avisos)
	blocos += 1


func _testar_arquivos() -> void:
	var pasta := OS.get_temp_dir().path_join("fabrica_teste_%d_conversor" % OS.get_process_id())
	var caminho := pasta.path_join("receitas/ana.npc.json")
	var velha := _antiga("f", {"pecas": {"cabelo": "cabelo_f04", "cima": "cima_f04", "baixo": "baixo_f02", "calcado": "calcado_f01"}, "ficha": {"nome": "Ana"}})
	_ok(velha.salvar(caminho) == OK, "salvar a antiga")
	var texto := FileAccess.get_file_as_string(caminho)
	var cidade: Cidade = Cidade.abrir("Vila", pasta.path_join("cidades"))
	cidade.acrescentar(velha, "res://receitas/ana.npc.json")
	_ok(cidade.salvar() == OK, "salvar a cidade")

	var nova := Conversor.new().converter(velha).receita
	var gravada := Conversor.gravar(nova, caminho)
	_ok(gravada["erro"].is_empty() and FileAccess.get_file_as_string(gravada["copia"]) == texto and gravada["copia"].get_base_dir().get_file() == "_antigas", "a antiga fica guardada: %s" % gravada)
	var lida: ReceitaNpc = ReceitaNpc.carregar(caminho)
	_ok(lida != null and lida.para_dicionario() == nova.para_dicionario() and lida.avisos.is_empty() and lida.id == velha.id, "a nova entra no lugar, com o mesmo id")
	var segunda := Conversor.gravar(nova, caminho)
	_ok(segunda["erro"].is_empty() and segunda["copia"] != gravada["copia"] and FileAccess.get_file_as_string(gravada["copia"]) == texto, "uma cópia nunca cobre outra")
	_ok(not Conversor.gravar(nova, pasta.path_join("receitas/nao_existe.npc.json"))["erro"].is_empty() and not FileAccess.file_exists(pasta.path_join("receitas/nao_existe.npc.json")),
		"sem guardar a antiga, não grava")

	var feito := Conversor.atualizar_cidades(nova, pasta.path_join("cidades"))
	var depois: Cidade = Cidade.abrir("Vila", pasta.path_join("cidades"))
	_ok(feito == {"cidades": PackedStringArray(["Vila"]), "erro": ""} and depois.moradores.size() == 1 and depois.moradores[0]["receita"] == "res://receitas/ana.npc.json"
		and Parecido.comparar(depois.moradores[0]["tracos"], Parecido.tracos(nova))["iguais"] == Parecido.GRUPOS.size(), "a cidade fica com os traços novos: %s" % feito)
	_apagar(pasta)
	blocos += 1


func _apagar(pasta: String) -> void:
	for sub: String in DirAccess.get_directories_at(pasta):
		_apagar(pasta.path_join(sub))
	for arquivo: String in DirAccess.get_files_at(pasta):
		DirAccess.remove_absolute(pasta.path_join(arquivo))
	DirAccess.remove_absolute(pasta)
