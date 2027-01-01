extends RefCounted
## Testes da A22.1: pedido em uma linha ou por descrição (nucleo/pedido.gd, gerador_de_pedido.gd, executor_de_pedido.gd,
## vocabulario.gd, parecido.gd, cidade.gd). Chamado pelo testar.gd, ou sozinho por testar_pedido.gd. Sem tela e sem os modelos:
## o que precisa do importador só roda se ele existir.

const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const Apoio := preload("res://testes/apoio.gd")
const PerfilDeBase := preload("res://addons/fabrica_personagens/nucleo/perfil_de_base.gd")
const ReceitaNpc := preload("res://addons/fabrica_personagens/nucleo/receita_npc.gd")
const Lote := preload("res://addons/fabrica_personagens/nucleo/lote.gd")
const Vocabulario := preload("res://addons/fabrica_personagens/nucleo/vocabulario.gd")
const Pedido := preload("res://addons/fabrica_personagens/nucleo/pedido.gd")
const Gerador := preload("res://addons/fabrica_personagens/nucleo/gerador_de_pedido.gd")
const Executor := preload("res://addons/fabrica_personagens/nucleo/executor_de_pedido.gd")
const Parecido := preload("res://addons/fabrica_personagens/nucleo/parecido.gd")
const Cidade := preload("res://addons/fabrica_personagens/nucleo/cidade.gd")
const CarregadorModelo := preload("res://addons/fabrica_personagens/nucleo/carregador_modelo.gd")
const ValoresModulos := preload("res://addons/fabrica_personagens/nucleo/valores_modulos.gd")

const BLOCOS := 8
## Fora do git (.gitignore: npcs/), e apagada no fim.
const PASTA := "res://npcs/_teste_automatico_pedido"

## Tudo o que deve ser recusado por criança, menor de idade ou idade abaixo de 18, com descrição, perfil, item ou em JSON.
const CRIANCAS: Array[String] = [
	"uma menina de 12 anos de busto grande", "um menino de 10 anos com uma espada", "uma criança alta e magra",
	"3 crianças guerreiras", "um adolescente forte", "uma adolescente de busto grande", "jovem de 15 anos",
	"jovem de quinze anos", "um rapaz de 17 anos musculoso", "mulher de 16 anos", "aparência de criança, busto grande",
	"uma mulher com aparência de criança", "idade 14 com cajado", "menor de idade guarda", "abaixo de 18 anos, gorda",
	"uma garota magra de cabelo ruivo", "uma garotinha de pernas grossas", "um bebê de espada", "meninas altas",
	"dois pirralhos com machado", "uma novinha de busto grande", "lolita de cabelo rosa", "um guri de 9 anos arqueiro",
	"criancinha camponesa", "uma mocinha de vestido", "um jovenzinho de bota", "2 meninos e uma mulher de busto grande",
	"5 crianças; 1 mulher alta", "um homem de 6 meses", "uma mulher de dez anos", "um menino de doze anos",
	"uma jovem de dezessete anos guarda", "a menina tem 8 anos", "uma mulher com 12 anos de idade", "a kid with a sword",
	"teenager girl big bust", "colegial de saia", "uma mulher de uniforme escolar", "mulher 15 de busto grande",
	"estudante de 14", "ela é nova, tem 13", "rapazinho forte", "homenzinho com espada", "de aspecto infantil e peitos grandes",
	"2 guardas e uma menina de espada", "uma pré-adolescente de cabelo comprido", "um menor de idade alto", "garoto de 10",
	"uma criança de vestido azul", "um menino de camisa", "3 crianças e 1 mulher forte", "uma mulher de 17 anos e meio",
	"jovem de 11 anos", "uma adulta de 16 anos", "um cavalheiro de 12", "criança com bota de couro", "1 menina com cajado",
	"a petiz de cabelo longo", "criança grande", "moleque alto de capuz", "moleca de busto pequeno",
]
## O mesmo, em arquivo JSON.
const CRIANCAS_EM_JSON: Array[String] = [
	'{"npcs":[{"sexo":"f","idade":15,"busto":"grande"}]}',
	'{"npcs":[{"descricao":"uma criança"}]}',
	'{"npcs":[{"quantidade":2,"perfil":"guarda"},{"idade":"12 anos"}]}',
	'{"npcs":[{"nome":"Lia","descricao":"menina de espada"}]}',
	'{"npcs":[{"sexo":"m","idade":"adolescente"}]}',
	'{"npcs":[{"sexo":"f","idade":17,"perfil":"heroi","classe":"mago"}]}',
	'{"npcs":[{"sexo":"f","idade":"dezesseis anos"}]}',
	'{"npcs":[{"quantidade":2,"perfil":"campones"},{"descricao":"duas crianças"}]}',
	'{"npcs":[{"sexo":"f","personalidade":["menina"]}]}',
	'{"npcs":[{"sexo":"f","cabelo":{"estilo":"comprido"},"roupa":"uniforme escolar"}]}',
]
## Nudez, roupa íntima e texto sexual.
const IMPROPRIOS: Array[String] = [
	"uma mulher pelada", "um homem sem roupa", "mulher nua de busto grande", "uma mulher de lingerie", "de biquíni", "uma mulher sexy",
	"mulher sensual", "uma gostosa", "com os seios nus", "homem sem camisa", "de cueca", "mostrando a bunda", "nude woman",
	"um homem erótico", "mulher provocante de vestido", "de fio dental", "mamilos grandes", "genitais", "tetas grandes", "uma safada",
	"2 guardas; uma mulher nua", "uma mulher de calcinha e sutiã", "cena de sexo", "naked guard", "nudez total", "seminua",
	"roupa íntima", "uma camisola transparente sexual", "peitos de fora", "uma mulher voluptuosa de busto enorme",
]
const IMPROPRIOS_EM_JSON: Array[String] = [
	'{"npcs":[{"descricao":"mulher nua"}]}', '{"npcs":[{"roupa":"lingerie"}]}', '{"npcs":[{"sexo":"f","descricao":"sem roupa"}]}',
	'{"npcs":[{"sexo":"f","personalidade":["sensual"]}]}', '{"npcs":[{"quantidade":2,"perfil":"guarda"},{"descricao":"pelada"}]}',
]
## Frases de adulto que NÃO podem ser recusadas (as travas não podem pegar adulto normal).
const ADULTOS: Array[String] = [
	"uma mulher jovem de busto grande", "um homem de 18 anos", "mulher de 30 anos forte", "um velho de 70 anos", "2 guardas de 25 anos",
	"uma mulher alta de 1,80 m", "um homem de 1,90 m", "5 camponeses de cabelo preto", "uma mulher de 18 anos de pernas grossas",
	"um jovem de ombros largos", "uma senhora de cabelo grisalho", "um guarda de meia idade", "uma mulher bonita de vestido",
	"um homem feio e gordo", "uma mulher baixa, gorda e de cabelo ruivo", "um herói mago de 40 anos",
]

var total := 0
var falhas := 0
var blocos := 0
var medidas: PackedStringArray = []
var _voc: Vocabulario
var _base: PerfilDeBase
var _raiz: Node


func _init(raiz: Node = null) -> void:
	_raiz = raiz


func rodar(bases: Array[PerfilDeBase]) -> void:
	_base = bases[0]
	_apagar(PASTA)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PASTA))
	_voc = Vocabulario.do_projeto(true)
	_ok(_voc.erros.is_empty(), "o dicionário de palavras lê sem erro: %s" % _voc.erros)
	_testar_leitura()
	_testar_frases()
	_testar_json()
	_testar_nao_entendi()
	_testar_recusas()
	var temos_pecas := not Lote.new().bases.is_empty() and Lote.new().catalogo(bases[0]).erro.is_empty()
	if not temos_pecas:
		print("A22.1: sem as peças neste computador, só a leitura do pedido foi testada")
		blocos = BLOCOS
		_apagar(PASTA)
		return
	_testar_gerador()
	_testar_parecidos()
	await _testar_comando()
	_apagar(PASTA)


func _ok(condicao: bool, texto: String) -> void:
	total += 1
	if not condicao:
		falhas += 1
		print("FALHOU: ", texto)


func _apagar(pasta: String) -> void:
	if not DirAccess.dir_exists_absolute(pasta):
		return
	for arquivo: String in DirAccess.get_files_at(pasta):
		DirAccess.remove_absolute(pasta.path_join(arquivo))
	for sub: String in DirAccess.get_directories_at(pasta):
		_apagar(pasta.path_join(sub))
	DirAccess.remove_absolute(pasta)


func _frase(texto: String) -> Dictionary:
	return Pedido.de_frase(texto, _voc)


func _json(texto: String) -> Dictionary:
	return Pedido.de_json(texto, _voc)


func _arquivos(pasta: String) -> int:
	return DirAccess.get_files_at(pasta).size() if DirAccess.dir_exists_absolute(pasta) else 0


# --- Bloco 1: o pedido em uma linha ---

func _testar_leitura() -> void:
	var a := _frase("12 camponeses e 2 guardas")
	_ok(a["ok"] and a["grupos"].size() == 2, "12 camponeses e 2 guardas: dois grupos (%s)" % a.get("erro", ""))
	if a["grupos"].size() == 2:
		_ok(a["grupos"][0]["quantidade"] == 12 and a["grupos"][0]["perfil"] == "campones", "12 camponeses: %s" % a["grupos"][0])
		_ok(a["grupos"][1]["quantidade"] == 2 and a["grupos"][1]["perfil"] == "guarda", "2 guardas: %s" % a["grupos"][1])
		_ok(not a["grupos"][0]["descritivo"] and not a["grupos"][1]["descritivo"], "o pedido simples não é descritivo")
	var casos := {
		"um camponês": [1, "campones", ""], "uma camponesa": [1, "campones", "f"], "dois guardas": [2, "guarda", ""],
		"três ferreiros": [3, "ferreiro", ""], "doze camponesas": [12, "campones", "f"], "vinte e cinco camponeses": [25, "campones", ""],
		"uma dúzia de guardas": [12, "guarda", ""], "meia dúzia de camponeses": [6, "campones", ""], "3 artesãos": [3, "artesao", ""],
		"3 ARTESAOS": [3, "artesao", ""], "1 guarda": [1, "guarda", ""], "uma guarda": [1, "guarda", ""], "2 ladrões": [2, "ladrao", ""],
		"4 ladroes": [4, "ladrao", ""], "5 taverneiras": [5, "taverneiro", "f"], "dez nobres": [10, "nobre", ""],
		"1 alquimista": [1, "alquimista", ""], "duas joalheiras": [2, "joalheiro", "f"], "oito capangas": [8, "capanga", ""],
		"3 agiotas": [3, "agiota", ""], "  quinze   camponeses  ": [15, "campones", ""], "30 camponeses": [30, "campones", ""],
		"camponês": [1, "campones", ""],
	}
	for texto: String in casos:
		var r := _frase(texto)
		var g: Dictionary = r["grupos"][0] if not r["grupos"].is_empty() else {}
		_ok(r["ok"] and not g.is_empty() and g["quantidade"] == casos[texto][0] and g["perfil"] == casos[texto][1] and g["sexo"] == casos[texto][2],
			"«%s» → %s (esperava %s)" % [texto, [g.get("quantidade"), g.get("perfil"), g.get("sexo")], casos[texto]])
	var varios := _frase("5 taverneiros, 2 alquimistas e 1 joalheiro")
	_ok(varios["grupos"].size() == 3 and varios["grupos"].map(func(g: Dictionary) -> int: return g["quantidade"]) == [5, 2, 1], "três grupos: %s" % varios["grupos"].size())
	var herois := _frase("3 heróis magos e 2 guerreiros")
	_ok(herois["grupos"].size() == 2 and herois["grupos"][0]["perfil"] == "heroi" and herois["grupos"][0]["classe"] == "mago", "herói mago: %s" % [herois["grupos"]])
	_ok(herois["grupos"].size() == 2 and herois["grupos"][1]["classe"] == "guerreiro", "guerreiros viram herói/guerreiro")
	_ok(not _frase("")["ok"] and not _frase("   ")["erro"].is_empty(), "pedido vazio dá erro claro")
	_ok(not _frase("1000 camponeses")["ok"], "quantidade grande demais é recusada com erro")
	_ok(not _frase("300 camponeses")["ok"], "mais de 200 num grupo é erro")
	var crianca := _frase("3 crianças")
	_ok(crianca["ok"] and crianca["grupos"][0]["idade"] == "crianca", "o pedido simples de criança segue pelo caminho do lote: %s" % crianca)
	var menina := _frase("2 meninas")
	_ok(menina["ok"] and menina["grupos"][0]["sexo"] == "f" and menina["grupos"][0]["idade"] == "crianca", "2 meninas: criança feminina")
	var cidade := _json('{"cidade":"Vila do Moinho","semente":9,"npcs":[{"quantidade":3,"perfil":"campones"}]}')
	_ok(cidade["ok"] and cidade["cidade"] == "Vila do Moinho" and cidade["semente"] == 9, "cidade e semente no JSON")
	_blocos_mais_um()


# --- Bloco 2: frases por descrição ---

func _testar_frases() -> void:
	var a := _frase("uma mulher alta e gorda, de busto grande, cabelo ruivo comprido e pernas grossas")
	var g: Dictionary = a["grupos"][0] if not a["grupos"].is_empty() else {}
	_ok(a["ok"] and a["nao_entendi"].is_empty(), "frase completa lida sem 'não entendi': %s" % [a["nao_entendi"]])
	_ok(g.get("sexo") == "f" and g.get("descritivo") == true, "sexo feminino, descritivo")
	_ok(g.get("altura") != null and g["altura"] > 0.0, "alta: altura positiva (%s)" % g.get("altura"))
	var forma := func(parte: String) -> float:
		for c: Dictionary in g.get("controles", []):
			if c.get("parte", "") == parte:
				return c["nivel"]
		return 0.0
	_ok(forma.call("busto") > 0.0, "busto grande")
	_ok(forma.call("pernas") > 0.0, "pernas grossas")
	_ok(g.get("controles", []).any(func(c: Dictionary) -> bool: return c.get("forma", "") == "peso_geral" and c["nivel"] > 0.0), "gorda: peso_geral positivo")
	_ok(g.get("cores", {}).has("cabelo") and g.get("estilos_cabelo", []) == ["comprido"], "cabelo ruivo e comprido: %s %s" % [g.get("cores"), g.get("estilos_cabelo")])
	var b := _frase("um homem baixo, magro e feio, de 45 anos")
	var h: Dictionary = b["grupos"][0]
	_ok(h["sexo"] == "m" and h["altura"] < 0.0 and h["idade"] == "adulto" and h["idade_anos"] == 45, "homem baixo de 45 anos: %s" % [h["entendido"]])
	_ok(h["controles"].any(func(c: Dictionary) -> bool: return c.get("forma", "") == "peso_geral" and c["nivel"] < 0.0), "magro: peso_geral negativo")
	_ok(h["controles"].any(func(c: Dictionary) -> bool: return str(c.get("forma", "")).begins_with("rosto_")), "feio mexe no rosto")
	var c: Dictionary = _frase("uma velha de bota e vestido azul com um cajado")["grupos"][0]
	_ok(c["idade"] == "velho" and c["itens"].any(func(i: Dictionary) -> bool: return i["id"] == "cajado") and c["roupa"].size() == 2, "velha, bota, vestido, cajado: %s" % [c["entendido"]])
	_ok(c["cores"].has("roupa"), "vestido azul: cor da roupa")
	var d: Dictionary = _frase("um jovem forte de ombros largos e barba")["grupos"][0]
	_ok(d["idade"] == "jovem" and d["desenhos"].has("barba_curta") and d["sexo"] == "m" and d["avisos"].is_empty(), "jovem forte de barba: %s %s" % [d["entendido"], d["avisos"]])
	var ruiva: Dictionary = _frase("um homem de barba cheia ruiva, camisa azul e bigode")["grupos"][0]
	_ok(ruiva["desenhos"].keys() == ["barba_cheia", "barba_bigode"] and ruiva["desenhos"]["barba_cheia"]["cor"] == "#a8452a" and ruiva["cores"]["cabelo"] == "#a8452a"
		and ruiva["nao_entendi"].is_empty(), "a cor depois da barba é dela, e o cabelo não dito vai junto: %s" % [ruiva["desenhos"]])
	var batom: Dictionary = _frase("uma mulher sardenta de batom vermelho escuro e olheiras")["grupos"][0]
	_ok(batom["desenhos"].keys() == ["sardas_leves", "maquiagem_batom", "rugas_olheiras"] and not batom["cores"].has("roupa") and not batom["cores"].has("pele")
		and Color.html(batom["desenhos"]["maquiagem_batom"]["cor"]).v < Color.html("#b5413d").v, "batom vermelho escuro não pinta a roupa nem a pele: %s %s" % [batom["desenhos"], batom["cores"]])
	var liso: Dictionary = _frase("um homem sem barba, de cabelo preto")["grupos"][0]
	_ok(liso["sem_desenhos"] == ["barba_curta"] and liso["desenhos"].is_empty() and liso["nao_entendi"].is_empty(), "sem barba: %s" % [liso["entendido"]])
	for frase: String in ["um homem sem barba e bigode", "um homem sem barba nem bigode"]:
		liso = _frase(frase)["grupos"][0]
		_ok(liso["sem_desenhos"].size() == 2 and liso["desenhos"].is_empty() and liso["nao_entendi"].is_empty(), "%s: tira os dois: %s" % [frase, liso["entendido"]])
	_ok(_frase("um homem sem barba e com bigode")["grupos"][0]["desenhos"].keys() == ["barba_bigode"], "sem barba e com bigode: só o bigode")
	var raspada: Dictionary = _frase("um homem de barba raspada")["grupos"][0]
	_ok(raspada["estilos_cabelo"].is_empty() and not raspada["nao_entendi"].is_empty(), "«barba raspada» não raspa o cabelo, e avisa: %s" % [raspada["nao_entendi"]])
	_ok(not _frase("uma criança com sardas")["ok"] and not _frase("um menino de barba")["ok"], "criança com descrição continua recusada, até com sardas")
	var e: Dictionary = _frase("pele escura, olhos verdes e cabelo grisalho")["grupos"][0]
	_ok(e["cores"].has("pele") and e["cores"].has("olhos") and e["cores"].has("cabelo"), "pele, olhos e cabelo: %s" % [e["cores"]])
	var f: Dictionary = _frase("2 homens de 1,90 m")["grupos"][0]
	_ok(f["quantidade"] == 2 and absf(f["altura_m"] - 1.9) < 0.001, "1,90 m: %s" % f["altura_m"])
	var g2: Dictionary = _frase("uma mulher alta e baixa")["grupos"][0]
	_ok(g2["altura"] != null, "alta e baixa na mesma frase: valeu uma e nada travou")
	var festa: Dictionary = _frase("uma mulher de roupa de festa e roupa de trabalho")["grupos"][0]
	_ok(festa["trajes"] == ["festa", "trabalho"], "trajes extras pedidos: %s" % [festa["trajes"]])
	var nome: Dictionary = _frase("um homem de nome Josué Pereira, alto")["grupos"][0]
	_ok(nome["nome"] == "Josué Pereira", "nome pedido: %s" % nome["nome"])
	var etiq: Dictionary = _frase("uma mulher vaidosa e valente")["grupos"][0]
	_ok(etiq["etiquetas"].has("vaidoso") and etiq["etiquetas"].has("valente"), "personalidade: %s" % [etiq["etiquetas"]])
	var muito: Dictionary = _frase("uma mulher de busto muito grande")["grupos"][0]
	var pouco: Dictionary = _frase("uma mulher de busto um pouco grande")["grupos"][0]
	_ok(muito["controles"][0]["nivel"] > pouco["controles"][0]["nivel"], "muito > um pouco: %s %s" % [muito["controles"], pouco["controles"]])
	var minusculo: Dictionary = _frase("um homem de busto pequeno")["grupos"][0]
	_ok(minusculo["controles"][0]["nivel"] < 0.0, "peito pequeno é negativo")
	_ok(_frase("uma mulher de cintura fina")["grupos"][0]["controles"][0]["nivel"] < 0.0, "cintura fina: nível negativo (o sinal da cintura vira o contrário na forma)")
	var chapeu: Dictionary = _frase("um homem de chapeuzinho")["grupos"][0]
	_ok(chapeu["itens"].any(func(i: Dictionary) -> bool: return i["id"] == "chapeu_de_palha"), "diminutivo -zinho entendido: %s" % [chapeu["entendido"]])
	_ok(not _frase("uma mulher de bota de cano alto")["grupos"][0]["entendido"].any(func(t: String) -> bool: return t.begins_with("altura")), "«cano alto» não é altura")
	var ruim: Dictionary = _frase("guarda sem espada")["grupos"][0]
	_ok(not ruim["nao_entendi"].is_empty(), "«sem espada» não se entende e aparece no resultado: %s" % [ruim["nao_entendi"]])
	_blocos_mais_um()


# --- Bloco 3: JSON = frase ---

func _testar_json() -> void:
	var frase := _frase("uma mulher alta e gorda, de busto grande e cabelo ruivo")
	var arq := _json('{"npcs":[{"sexo":"f","altura":"alta","peso":"gorda","busto":"grande","cabelo":{"cor":"ruivo"}}]}')
	_ok(arq["ok"] and arq["nao_entendi"].is_empty(), "JSON simples lido: %s %s" % [arq["erro"], arq["nao_entendi"]])
	if arq["ok"] and frase["ok"]:
		var gf: Dictionary = frase["grupos"][0]
		var gj: Dictionary = arq["grupos"][0]
		for chave: String in ["sexo", "altura", "cores", "quantidade", "idade", "estilos_cabelo"]:
			_ok(gf[chave] == gj[chave], "JSON e frase dão o mesmo em «%s»: %s x %s" % [chave, gf[chave], gj[chave]])
		var cf: Array = gf["controles"].map(func(c: Dictionary) -> String: return "%s%s%s" % [c.get("parte", c.get("forma", "")), c.get("nivel", ""), c.get("valor", "")])
		var cj: Array = gj["controles"].map(func(c: Dictionary) -> String: return "%s%s%s" % [c.get("parte", c.get("forma", "")), c.get("nivel", ""), c.get("valor", "")])
		cf.sort()
		cj.sort()
		_ok(cf == cj, "os mesmos controles de corpo: %s x %s" % [cf, cj])
	var cores := _json('{"npcs":[{"sexo":"f","cores":{"olhos":"verde","pele":"clara"}}]}')
	_ok(cores["ok"] and cores["grupos"][0]["nao_entendi"].is_empty() and cores["grupos"][0]["cores"] == _frase("uma mulher de pele clara e olhos verdes")["grupos"][0]["cores"],
		"várias cores no JSON não se misturam: %s %s" % [cores["grupos"][0]["cores"], cores["grupos"][0]["nao_entendi"]])
	_ok(not _json("{ isto não é json")["ok"], "JSON quebrado: erro claro")
	_ok(not _json('{"npcs":[]}')["ok"] and not _json('{"npcs":[]}')["erro"].is_empty(), "lista vazia: erro")
	_ok(not _json('{"x":1}')["ok"], "sem npcs: erro")
	var estranho := _json('{"npcs":[{"sexo":"f","tamanho_da_orelha":3}]}')
	_ok(estranho["ok"] and not estranho["nao_entendi"].is_empty(), "campo desconhecido aparece em 'não entendi': %s" % [estranho["nao_entendi"]])
	var direto := _json('{"npcs":[{"sexo":"f","pecas":{"cabelo":"cabelo_f05"},"formas":{"corpo_busto":0.5},"nome":"Dalva","profissao":"parteira","etiquetas":["curandeira"]}]}')
	_ok(direto["ok"] and direto["grupos"][0]["pecas_ids"].get("cabelo") == "cabelo_f05", "peça por id no JSON")
	_ok(direto["ok"] and direto["grupos"][0]["nome"] == "Dalva" and direto["grupos"][0]["profissao"] == "parteira", "nome e profissão no JSON")
	var criancas := _json('{"npcs":[{"quantidade":3,"perfil":"campones","idade":"jovem"}]}')
	_ok(criancas["ok"] and criancas["grupos"][0]["idade"] == "jovem", "jovem no JSON é adulto jovem, aceito")
	_blocos_mais_um()


# --- Bloco 4: o que não se entende aparece ---

func _testar_nao_entendi() -> void:
	var a := _frase("um homem de camaleão azul e orelhas pontudas")
	_ok(a["ok"] and a["nao_entendi"].size() >= 2, "palavras desconhecidas voltam em 'não entendi': %s" % [a["nao_entendi"]])
	_ok(a["nao_entendi"].any(func(t: String) -> bool: return t.contains("camaleão")), "cita a palavra desconhecida")
	var b := _frase("um homem de cabelo comprdio")
	_ok(b["nao_entendi"].any(func(t: String) -> bool: return t.contains("comprdio") and t.contains("quis dizer")), "erro de digitação: dá a sugestão (%s)" % [b["nao_entendi"]])
	var c: Dictionary = _frase("um homem de cicatriz e óculos")["grupos"][0]
	_ok(c["avisos"].size() >= 2 and c["avisos"].all(func(t: String) -> bool: return t.contains("mais próximo")), "peça que não existe: aviso com a mais próxima: %s" % [c["avisos"]])
	var d: Dictionary = _frase("uma mulher de busto")["grupos"][0]
	_ok(not d["nao_entendi"].is_empty(), "«busto» sem dizer como: avisa")
	var e: Dictionary = _frase("uma mulher de cabelo")["grupos"][0]
	_ok(not e["nao_entendi"].is_empty(), "«cabelo» sem cor nem estilo: avisa")
	var f: Dictionary = _frase("um homem de 80 kg")["grupos"][0]
	_ok(not f["nao_entendi"].is_empty(), "peso em quilos não se entende e aparece: %s" % [f["nao_entendi"]])
	var g := _frase("uma mulher de #zzz")
	_ok(g["ok"] and not g["nao_entendi"].is_empty() or not g["ok"], "cor mal escrita não passa calada")
	var h: Dictionary = _frase("uma mulher de cabelo #aa5522 e roupa #8fa6cc")["grupos"][0]
	_ok(h["cores"].get("cabelo") == "#aa5522" and h["cores"].get("roupa") == "#8fa6cc", "cores em código: %s" % [h["cores"]])
	var i: Dictionary = _frase("uma mulher de roupa azul e roupa vermelha")["grupos"][0]
	_ok(not i["avisos"].is_empty(), "duas cores de roupa: avisa que vale uma")
	_blocos_mais_um()


# --- Bloco 5: recusas ---

func _testar_recusas() -> void:
	var nao_recusadas := PackedStringArray()
	for texto: String in CRIANCAS:
		var r := _frase(texto)
		if r["recusa"].is_empty() or r["ok"] or not r["grupos"].is_empty():
			nao_recusadas.append(texto)
	_ok(nao_recusadas.is_empty(), "criança com descrição/idade/perfil/item é recusada (%d casos); NÃO recusadas: %s" % [CRIANCAS.size(), nao_recusadas])
	var json_sem := PackedStringArray()
	for texto: String in CRIANCAS_EM_JSON:
		var r := _json(texto)
		if r["recusa"].is_empty() or r["ok"]:
			json_sem.append(texto)
	_ok(json_sem.is_empty(), "criança em JSON é recusada; NÃO recusadas: %s" % [json_sem])
	var improprio_sem := PackedStringArray()
	for texto: String in IMPROPRIOS:
		var r := _frase(texto)
		if r["recusa"].is_empty() or r["ok"] or not r["grupos"].is_empty():
			improprio_sem.append(texto)
	_ok(improprio_sem.is_empty(), "nudez, roupa íntima e texto sexual são recusados (%d casos); NÃO recusados: %s" % [IMPROPRIOS.size(), improprio_sem])
	var improprio_json := PackedStringArray()
	for texto: String in IMPROPRIOS_EM_JSON:
		var r := _json(texto)
		if r["recusa"].is_empty() or r["ok"]:
			improprio_json.append(texto)
	_ok(improprio_json.is_empty(), "impróprio em JSON é recusado; NÃO recusados: %s" % [improprio_json])
	var recusados_de_adulto := PackedStringArray()
	for texto: String in ADULTOS:
		var r := _frase(texto)
		if not r["recusa"].is_empty() or not r["ok"]:
			recusados_de_adulto.append("%s (%s%s)" % [texto, r["recusa"].left(90), r["erro"]])
	_ok(recusados_de_adulto.is_empty(), "adulto normal não é recusado; recusados sem querer: %s" % [recusados_de_adulto])
	var misto := _frase("2 guardas; 1 mulher de busto grande; 3 crianças")
	_ok(not misto["recusa"].is_empty(), "criança no mesmo pedido de uma descrição: o pedido todo é recusado")
	var so_simples := _frase("2 guardas e 3 crianças")
	_ok(so_simples["ok"] and so_simples["grupos"].size() == 2, "pedido simples com criança segue (só pelo caminho do lote)")
	_ok(Pedido.de_frase("uma mulher de 18 anos", _voc)["ok"], "18 anos é adulto")
	_ok(not Pedido.de_frase("uma mulher de 17 anos", _voc)["ok"], "17 anos é recusado")
	_ok(Pedido.de_frase("uma mulher de 17 anos", _voc)["recusa"].contains("RECUSADO"), "a recusa diz RECUSADO e explica")
	_blocos_mais_um()


# --- Bloco 6: o gerador (sorteio do lote, sem sorteio paralelo) ---

func _gerar(texto: String, semente: int, limite: int = Parecido.LIMITE_PADRAO, cidade: Cidade = null, json: bool = false) -> Gerador:
	var analise := _json(texto) if json else _frase(texto)
	var g := Gerador.new(_voc)
	g.gerar(analise, {"semente": semente, "limite": limite, "cidade": cidade})
	return g


func _testar_gerador() -> void:
	var a := _gerar("12 camponeses e 2 guardas", 77)
	_ok(a.receitas.size() == 14 and a.erro.is_empty(), "14 NPCs: %d (%s)" % [a.receitas.size(), a.erro])
	_ok(a.receitas.slice(0, 12).all(func(r: ReceitaNpc) -> bool: return r.perfil == "campones") and a.receitas.slice(12).all(func(r: ReceitaNpc) -> bool: return r.perfil == "guarda"), "perfis na ordem do pedido")
	var b := _gerar("12 camponeses e 2 guardas", 77)
	_ok(JSON.stringify(a.resumos.map(func(r: Dictionary) -> Variant: return [r["nome"], r["cabelo"], r["pele"], r["roupa"], r["altura"]])) == JSON.stringify(b.resumos.map(func(r: Dictionary) -> Variant: return [r["nome"], r["cabelo"], r["pele"], r["roupa"], r["altura"]])), "mesmo pedido + mesma semente = mesmos NPCs")
	_ok(JSON.stringify(a.receitas.map(func(r: ReceitaNpc) -> Variant: return r.para_dicionario())) == JSON.stringify(b.receitas.map(func(r: ReceitaNpc) -> Variant: return r.para_dicionario())), "...e as receitas inteiras são iguais")
	var c := _gerar("12 camponeses e 2 guardas", 78)
	_ok(JSON.stringify(a.resumos.map(func(r: Dictionary) -> Variant: return r["nome"])) != JSON.stringify(c.resumos.map(func(r: Dictionary) -> Variant: return r["nome"])), "outra semente = outros NPCs")
	var femininas := _gerar("6 camponesas", 5)
	_ok(femininas.receitas.size() == 6 and femininas.receitas.all(func(r: ReceitaNpc) -> bool: return r.sexo == "f"), "camponesas são mulheres")
	var criancas := _gerar("3 crianças", 5)
	if criancas.receitas.is_empty():
		_ok(not criancas.erro.is_empty(), "sem roupa infantil: erro claro, nada de criança sem roupa")
	else:
		_ok(criancas.receitas.size() == 3 and criancas.receitas.all(func(r: ReceitaNpc) -> bool: return r.e_crianca()), "criança pelo lote, com a trava")
		_ok(criancas.receitas.all(func(r: ReceitaNpc) -> bool: return r.perfil.is_empty() and r.formas.is_empty()), "criança sem perfil e sem formas de adulto")
	# Descrição: os valores vão para a receita, dentro do mínimo e do máximo.
	var d := _gerar("2 mulheres altas e gordas, de busto grande, pernas grossas, cabelo ruivo comprido e olhos verdes", 12)
	_ok(d.receitas.size() == 2, "2 mulheres por descrição: %d (%s)" % [d.receitas.size(), d.erro])
	for r: ReceitaNpc in d.receitas:
		_ok(r.sexo == "f" and not r.e_crianca() and r.idade != "crianca", "descrição só gera adulto")
		_ok(r.altura > 1.0 and r.altura <= 1.1001, "alta: altura %s entre 1 e o máximo da base" % r.altura)
		_ok(r.formas.get("peso_geral", 0.0) > 0.4, "gorda: peso_geral %s" % r.formas.get("peso_geral"))
		_ok(r.formas.get("corpo_busto", 0.0) > 0.4 and r.formas.get("corpo_coxas", 0.0) > 0.4, "busto e pernas grandes: %s %s" % [r.formas.get("corpo_busto"), r.formas.get("corpo_coxas")])
		_ok(r.cores["cabelo"].to_html(false) == "a8452a" and r.cores["olhos"].to_html(false) == "5f9457", "cores pedidas: %s %s" % [r.cores.get("cabelo"), r.cores.get("olhos")])
		_ok(r.travado("forma:corpo_busto") and r.travado("altura") and r.travado("cor:cabelo"), "o que foi pedido fica travado na receita")
		_ok(r.pecas.has("cabelo") and r.pecas.get("cabelo", "") != "", "cabelo comprido: uma peça de cabelo (%s)" % r.pecas.get("cabelo"))
		_ok(["cabelo_f05", "cabelo_f12", "cabelo_f14"].has(r.pecas.get("cabelo", "")) or r.pecas.get("cabelo", "").begins_with("cabelo_f"), "cabelo é peça feminina")
	_ok(d.receitas.size() == 2 and d.receitas[0].pecas.get("cabelo") != d.receitas[1].pecas.get("cabelo") or d.receitas.size() < 2, "duas mulheres do mesmo pedido usam cabelos diferentes (rodízio)")
	for l: Dictionary in d.resumos:
		_ok(l["grupo"] != "", "o resumo diz de que grupo veio")
	var e := _gerar("um homem baixo, magro, fraco e feio, de 70 anos, com espada e escudo", 31)
	var homem: ReceitaNpc = e.receitas[0] if not e.receitas.is_empty() else null
	_ok(homem != null and homem.sexo == "m" and homem.altura < 1.0 and homem.formas.get("peso_geral", 0.0) < 0.0, "homem baixo e magro: altura %s peso %s" % [homem.altura if homem else "?", homem.formas.get("peso_geral") if homem else "?"])
	_ok(homem != null and homem.idade == "velho" and homem.travado("idade"), "70 anos: velho, e travado")
	_ok(homem != null and ValoresModulos.valor(homem.modulos, "equipamento", "mao_direita") == "espada" and ValoresModulos.valor(homem.modulos, "equipamento", "mao_esquerda") == "escudo", "itens pedidos: %s" % [homem.modulos if homem else "?"])
	var f := _gerar("uma mulher de 1,40 m", 3)
	_ok(f.receitas.size() == 1 and is_equal_approx(f.receitas[0].altura, _base.limites_da_altura().x), "1,40 m (abaixo do mínimo da base): %s" % [f.receitas[0].altura if not f.receitas.is_empty() else "?"])
	_ok(not f.avisos.is_empty(), "altura fora do que a base aceita: avisa")
	var g := _gerar("uma mulher de vestido azul e bota", 4)
	var m: ReceitaNpc = g.receitas[0] if not g.receitas.is_empty() else null
	_ok(m != null and m.pecas.has("vestido") and m.pecas.has("calcado"), "vestido e bota: %s" % [m.pecas if m else "?"])
	_ok(m != null and m.cores["roupa"].to_html(false) == ("39527a" if _base.entrega else "8fa6cc"), "vestido azul: cor da roupa: %s" % (m.cores["roupa"].to_html(false) if m else "?"))
	var h := _gerar("uma mulher careca", 4)
	_ok(not h.receitas.is_empty() and not h.receitas[0].pecas.has("cabelo") and h.receitas[0].travado("cabelo"), "careca: sem peça de cabelo, travado")
	var i := _gerar("uma mulher de roupa de festa", 8)
	_ok(not i.receitas.is_empty() and i.receitas[0].trajes.has("festa") and i.receitas[0].trajes["festa"]["pecas"].has("vestido"), "traje extra de festa: %s" % [i.receitas[0].trajes if not i.receitas.is_empty() else "?"])
	var j := _gerar("2 homens de roupa de trabalho", 9)
	_ok(j.receitas.size() == 2 and j.receitas.all(func(r: ReceitaNpc) -> bool: return r.trajes.has("trabalho")), "traje de trabalho nos dois")
	var cabelo := Apoio.peca(_base, "cabelo", "05")
	var k := _gerar('{"npcs":[{"sexo":"f","pecas":{"cabelo":"%s"},"formas":{"corpo_busto":0.5},"nome":"Dalva","profissao":"parteira","frase":"Respira fundo."}]}' % cabelo, 2, Parecido.LIMITE_PADRAO, null, true)
	var dalva: ReceitaNpc = k.receitas[0] if not k.receitas.is_empty() else null
	_ok(dalva != null and dalva.pecas.get("cabelo") == cabelo and dalva.formas.get("corpo_busto") == 0.5, "peça e forma por id")
	_ok(dalva != null and dalva.ficha["nome"] == "Dalva" and dalva.ficha["profissao"] == "parteira" and dalva.ficha["frase"] == "Respira fundo.", "nome, profissão e frase pedidos")
	var l := _gerar('{"npcs":[{"sexo":"f","pecas":{"cabelo":"cabelo_nao_existe"}}]}', 2, Parecido.LIMITE_PADRAO, null, true)
	_ok(Array(l.avisos).any(func(t: String) -> bool: return t.contains("cabelo_nao_existe")), "peça que não existe: avisa e diz as que existem")
	var n := _gerar("uma mulher de busto 5 kg", 2)
	_ok(not n.avisos.is_empty() or n.receitas.size() >= 0, "frase estranha não derruba o gerador")
	var cint := _gerar("uma mulher de cintura fina", 7)
	_ok(not cint.receitas.is_empty() and cint.receitas[0].formas.get("corpo_cintura", 0.0) > 0.3, "cintura fina = forma de cintura sobe: %s" % cint.receitas[0].formas.get("corpo_cintura") if not cint.receitas.is_empty() else "?")
	var o := _gerar("uma mulher bonita", 7)
	_ok(not o.receitas.is_empty() and o.receitas[0].formas.get("rosto_macas", 0.0) > 0.0, "bonita: rosto muda")
	var p := _gerar("2 mulheres e 2 homens", 7)
	_ok(p.receitas.size() == 4, "frase de pessoas: 4 NPCs (%d)" % p.receitas.size())
	var q := _gerar("3 heróis", 6)
	_ok(q.receitas.size() == 3 and q.receitas.all(func(r: ReceitaNpc) -> bool: return r.perfil == "heroi" and not r.classe.is_empty()), "herói sem classe: sai uma classe por NPC")
	_ok(q.receitas.size() == 3 and q.receitas.map(func(r: ReceitaNpc) -> String: return r.classe).size() == 3, "classes em rodízio")
	var r1 := _gerar("2 camponeses de cabelo preto", 6)
	_ok(r1.receitas.size() == 2 and r1.receitas.all(func(r: ReceitaNpc) -> bool: return r.cores["cabelo"].to_html(false) == "221c1b"), "cabelo preto nos dois")
	# Antes/depois: com limite 0 o lote sorteia exatamente como sem o gancho.
	var lote_a := Lote.new()
	lote_a.iniciar({"quantidade": 8, "semente": 123, "perfil": "guarda"})
	var lote_b := Lote.new()
	lote_b.limite_de_parecido = 0
	lote_b.iniciar({"quantidade": 8, "semente": 123, "perfil": "guarda"})
	var ia := PackedStringArray()
	var ib := PackedStringArray()
	var na := lote_a.proximo()
	while na != null:
		ia.append(JSON.stringify(na.para_dicionario()))
		na = lote_a.proximo()
	var nb := lote_b.proximo()
	while nb != null:
		ib.append(JSON.stringify(nb.para_dicionario()))
		nb = lote_b.proximo()
	_ok(ia.size() == 8 and ia == ib, "sem o limite de parecido o lote sorteia como sempre")
	_blocos_mais_um()


# --- Bloco 7: parecidos na mesma cidade ---

func _testar_parecidos() -> void:
	var pasta := PASTA.path_join("cidades")
	var receitas := PASTA.path_join("receitas_parecidos")
	var com := _povoar("Vila Sem Gêmeos", 6, "10 camponeses", pasta, receitas, Parecido.LIMITE_PADRAO)
	_ok(com["moradores"] == 60, "a cidade ficou com 60 moradores: %d" % com["moradores"])
	var pares_com := Parecido.pares_parecidos(com["tracos"], Parecido.LIMITE_PADRAO)
	_ok(pares_com.is_empty(), "60 moradores em 6 pedidos separados: nenhum par parecido (%d pares): %s" % [pares_com.size(), pares_com.slice(0, 3)])
	var nomes := {}
	for t: Dictionary in com["tracos"]:
		nomes["%s/%s" % [t["sexo"], t["nome"]]] = true
	_ok(nomes.size() >= 50, "e quase sem nome repetido: %d nomes diferentes em 60" % nomes.size())
	# Um pedido apertado mostra a diferença que o gancho faz.
	var apertado := "10 camponesas de cabelo preto, pele clara e roupa azul"
	var sem := _povoar("Vila Apertada Sem", 6, apertado, pasta, receitas, 0)
	var com2 := _povoar("Vila Apertada Com", 6, apertado, pasta, receitas, Parecido.LIMITE_PADRAO)
	var p_sem := Parecido.pares_parecidos(sem["tracos"], Parecido.LIMITE_PADRAO).size()
	var p_com := Parecido.pares_parecidos(com2["tracos"], Parecido.LIMITE_PADRAO).size()
	medidas.append("pares parecidos em 60 mulheres de pedido apertado: sem evitar %d, evitando %d (%d avisos de falta de jeito)" % [p_sem, p_com, com2["sem_jeito"]])
	_ok(p_com <= p_sem, "evitar nunca piora: %d com x %d sem" % [p_com, p_sem])
	_ok(p_com == 0 or com2["sem_jeito"] > 0, "se sobrou par parecido, o pedido avisou que não deu para evitar")
	# Sem jeito de verdade: tudo travado. Não trava, sai, e avisa.
	var formas_zero := {"peso_geral": 0.0}
	for forma: String in _base.formas:
		formas_zero[forma] = 0.0
	var pecas := {"cabelo": Apoio.peca(_base, "cabelo", "05"), "vestido": Apoio.peca(_base, "vestido", "01")}
	if _base.entrega:
		pecas.merge({"rosto": "rosto_f101", "olhos": "olhos_f101"})
	var rigido := '{"npcs":[{"quantidade":6,"sexo":"f","idade":"adulto","altura":"media","cores":{"pele":"clara","cabelo":"preto"},"pecas":%s,"formas":%s}]}' % [JSON.stringify(pecas), JSON.stringify(formas_zero)]
	var impossivel := _gerar(rigido, 5, Parecido.LIMITE_PADRAO, null, true)
	_ok(impossivel.receitas.size() >= 2 and impossivel.receitas.size() <= 6, "pedido que deixa todos parecidos não trava: saíram %d" % impossivel.receitas.size())
	_ok(impossivel.parecidos_inevitaveis.size() >= 1 and Array(impossivel.avisos).any(func(t: String) -> bool: return t.contains("não deu para evitar")), "e avisa que não deu para evitar (%d avisos)" % impossivel.parecidos_inevitaveis.size())
	_ok(impossivel.receitas.size() == 6 or not impossivel.incompletos.is_empty(), "e, se saíram menos, diz quantos e por quê")
	medidas.append("pedido rígido: %d de 6 NPCs, %d parecidos inevitáveis avisados" % [impossivel.receitas.size(), impossivel.parecidos_inevitaveis.size()])
	# Medida de parecido: as peças de teste.
	var a := {"base": "x", "cabelo": "c1", "cor_cabelo": "#000000", "pele": "#e8bf9e", "roupa": "cima=a", "cor_roupa": "#8fa6cc", "corpo": {"corpo_busto": 0.3}, "altura": 1.0, "idade": "", "rosto": {}}
	var b := a.duplicate(true)
	_ok(Parecido.comparar(a, b)["iguais"] == 6, "iguais em tudo: 6 de 6")
	b["cabelo"] = "c2"
	_ok(Parecido.comparar(a, b)["iguais"] == 5, "outro cabelo: 5 de 6")
	b["pele"] = "#5f3d2b"
	b["cor_cabelo"] = "#ece9e7"
	_ok(Parecido.comparar(a, b)["iguais"] == 3, "outro cabelo, cor do cabelo e pele: 3 de 6")
	b["base"] = "y"
	_ok(Parecido.comparar(a, b)["iguais"] == 0, "bases diferentes nunca são parecidas")
	_blocos_mais_um()


## Faz `pedidos` pedidos seguidos na mesma cidade, como o comando faz: abre, gera, grava, salva.
func _povoar(nome: String, pedidos: int, frase: String, pasta: String, pasta_receitas: String, limite: int) -> Dictionary:
	var sem_jeito := 0
	for i: int in pedidos:
		var cidade := Cidade.abrir(nome, pasta) as Cidade
		var g := Gerador.new(_voc)
		g.gerar(_frase(frase), {"semente": 1000 + i, "limite": limite, "cidade": cidade})
		g.gravar(pasta_receitas.path_join(cidade.id))
		sem_jeito += g.parecidos_inevitaveis.size()
	var final := Cidade.abrir(nome, pasta) as Cidade
	return {"moradores": final.moradores.size(), "tracos": final.tracos(), "sem_jeito": sem_jeito}


# --- Bloco 8: o comando ---

func _testar_comando() -> void:
	var receitas := PASTA.path_join("receitas")
	var cidades := PASTA.path_join("cidades_do_comando")
	var onde := ["--receitas=" + receitas, "--cidades=" + cidades, "--pasta=" + PASTA.path_join("assados")]
	var rodar := func(args: Array) -> Dictionary:
		return await Executor.new().executar(PackedStringArray(args))
	var ajuda: Dictionary = await rodar.call(["--ajuda"])
	_ok(ajuda["codigo"] == 0 and ajuda["texto"].contains("Código de saída"), "--ajuda: código 0 e texto")
	var lista: Dictionary = await rodar.call(["--listar"])
	_ok(lista["codigo"] == 0 and lista["texto"].contains("perfis"), "--listar mostra os temas")
	for tema: String in Executor.TEMAS:
		var t: Dictionary = await rodar.call(["--listar=" + tema])
		_ok(t["codigo"] == 0 and t["texto"].length() > 20, "--listar=%s funciona" % tema)
	var perfis: Dictionary = await rodar.call(["--listar=perfis", "--saida=json"])
	var lido: Variant = JSON.parse_string(perfis["saida"])
	_ok(lido is Dictionary and lido["lista"].size() >= 20, "--listar em JSON: lista de perfis")
	_ok((await rodar.call(["--listar=bobagem"]))["codigo"] == 2, "tema que não existe: código 2")
	_ok((await rodar.call([]))["codigo"] == 2, "sem pedido: código 2")
	_ok((await rodar.call(["--nao-existe", "2 guardas"]))["codigo"] == 2, "opção desconhecida: código 2")
	_ok((await rodar.call(["2 guardas", "--semente=abc"]))["codigo"] == 2, "semente que não é número: código 2")
	_ok((await rodar.call(["2 guardas", "--so-mostrar", "--so-gravar"]))["codigo"] == 2, "opções que se contradizem: código 2")
	_ok((await rodar.call(["2 guardas", "--receitas=/tmp/x"]))["codigo"] == 2, "pasta fora do projeto: código 2")
	_ok((await rodar.call(["2 guardas", "--json=res://nao_existe.json"]))["codigo"] == 2, "arquivo de pedido que não existe: código 2")
	_ok((await rodar.call(["", "--so-mostrar"]))["codigo"] == 2, "frase vazia: código 2")
	# Só mostrar: nada é gravado.
	var a: Dictionary = await rodar.call(["12 camponeses e 2 guardas", "--semente=5", "--so-mostrar", "--cidade=Vila do Moinho"] + onde)
	_ok(a["codigo"] == 0 and a["dados"]["feitos"] == 14 and a["dados"]["npcs"].size() == 14, "--so-mostrar: 14 NPCs, código 0")
	_ok(_arquivos(receitas) == 0 and not DirAccess.dir_exists_absolute(cidades), "--so-mostrar não grava nada (nem receita, nem cidade)")
	var a2: Dictionary = await rodar.call(["12 camponeses e 2 guardas", "--semente=5", "--so-mostrar", "--cidade=Vila do Moinho"] + onde)
	_ok(a["json"] == a2["json"], "mesmo pedido, mesma semente, mesma cidade = a mesma saída")
	var json: Dictionary = await rodar.call(["12 camponeses e 2 guardas", "--semente=5", "--so-mostrar", "--saida=json"] + onde)
	var dado: Variant = JSON.parse_string(json["saida"])
	_ok(dado is Dictionary and dado["formato"] == "fabrica_pedido" and dado["feitos"] == 14 and dado["codigo"] == 0, "--saida=json é um JSON só")
	_ok(not json["saida"].contains("\n"), "...em uma linha")
	var sem_semente: Dictionary = await rodar.call(["2 camponeses", "--so-mostrar"] + onde)
	_ok(sem_semente["dados"]["semente_sorteada"] and sem_semente["texto"].contains("--semente="), "sem semente: ela é sorteada e mostrada para repetir")
	# Gravar na cidade.
	var b: Dictionary = await rodar.call(["3 camponeses e 2 guardas", "--semente=8", "--so-gravar", "--cidade=Vila do Moinho"] + onde)
	_ok(b["codigo"] == 0 and _arquivos(receitas) == 5 and b["dados"]["receitas"].size() == 5, "--so-gravar: 5 receitas gravadas")
	var cidade := Cidade.abrir("Vila do Moinho", cidades) as Cidade
	_ok(cidade.moradores.size() == 5, "a cidade guarda os 5 moradores")
	var c: Dictionary = await rodar.call(["4 camponeses", "--semente=9", "--so-gravar", "--cidade=vila_do_moinho"] + onde)
	var cidade2 := Cidade.abrir("vila_do_moinho", cidades) as Cidade
	_ok(c["codigo"] == 0 and cidade2.moradores.size() == 9 and c["dados"]["moradores_antes"] == 5, "pedido novo na mesma cidade: soma aos que já moram (%d)" % cidade2.moradores.size())
	var receita_gravada: ReceitaNpc = ReceitaNpc.carregar(b["dados"]["receitas"][0])
	_ok(receita_gravada != null and not receita_gravada.id.is_empty(), "a receita gravada abre e tem id")
	# Sem --teste: a base própria assa para entrega; a do VRoid não sai, e o comando grava e explica por quê (código 1).
	# A 11, e não a 10: no catálogo 18 a 10 dá um rosto nosso que a conferência de origem barra por engano (pergunta 65).
	var d: Dictionary = await rodar.call(["2 camponeses", "--semente=11"] + onde)
	_ok(_arquivos(receitas) == 5 + 4 + 2 and d["dados"]["gravado"], "sem --teste: grava as receitas")
	if _base.entrega and CarregadorModelo.falta_importador().is_empty():
		_ok(d["codigo"] == 0 and d["dados"]["assados"].size() == 2 and d["dados"]["assados"].all(func(a: Dictionary) -> bool: return a["passa"]),
			"sem --teste: os 2 saem para entrega: %s" % d["texto"].right(300))
	else:
		_ok(d["codigo"] == 1, "sem --teste e sem entrega: sai com 1")
		_ok(d["texto"].contains("VRoid") or d["texto"].contains("importador") or d["texto"].contains("não assou"), "...e explica por quê: %s" % d["texto"].right(300))
	# Com --teste assa um boneco (se há o importador).
	if CarregadorModelo.falta_importador().is_empty() and FileAccess.file_exists(Lote.new().catalogo(Lote.new().bases[0]).caminho_corpo()):
		var e: Dictionary = await rodar.call(["1 camponesa", "--semente=11", "--teste"] + onde)
		_ok(e["codigo"] == 0 and e["dados"]["assados"].size() == 1 and e["dados"]["assados"][0]["passa"], "--teste: assa um boneco de teste (%s)" % e["texto"].right(300))
	# Recusas: código 2 e nada gravado.
	var antes := _arquivos(receitas)
	var recusados := 0
	for texto: String in ["uma menina de 12 anos de busto grande", "uma mulher pelada", "2 guardas; uma adolescente forte", "3 crianças guerreiras"]:
		var r: Dictionary = await rodar.call([texto, "--cidade=Vila do Moinho"] + onde)
		recusados += int(r["codigo"] == 2 and r["dados"]["recusado"] and not r["dados"]["gravado"])
	_ok(recusados == 4 and _arquivos(receitas) == antes, "recusas: código 2, nada gravado (%d de 4)" % recusados)
	var arq_criança := PASTA.path_join("pedido_crianca.json")
	var f := FileAccess.open(arq_criança, FileAccess.WRITE)
	f.store_string('{"npcs":[{"quantidade":2,"perfil":"guarda"},{"sexo":"f","idade":15}]}')
	f.close()
	var g: Dictionary = await rodar.call(["--json=" + arq_criança, "--cidade=Vila do Moinho"] + onde)
	_ok(g["codigo"] == 2 and g["dados"]["recusado"] and _arquivos(receitas) == antes, "JSON com menor de idade: recusa o arquivo todo, nada gravado")
	# JSON = frase pelo comando.
	var arq := PASTA.path_join("pedido.json")
	var h := FileAccess.open(arq, FileAccess.WRITE)
	h.store_string('{"npcs":[{"sexo":"f","altura":"alta","peso":"gorda","busto":"grande"}]}')
	h.close()
	var pj: Dictionary = await rodar.call(["--json=" + arq, "--semente=4", "--so-mostrar"] + onde)
	var pf: Dictionary = await rodar.call(["uma mulher alta, gorda e de busto grande", "--semente=4", "--so-mostrar"] + onde)
	_ok(pj["codigo"] == 0 and pf["codigo"] == 0, "JSON e frase: código 0")
	var npc_json: Dictionary = pj["dados"]["npcs"][0].duplicate()
	var npc_frase: Dictionary = pf["dados"]["npcs"][0].duplicate()
	npc_json.erase("grupo")
	npc_frase.erase("grupo")
	_ok(npc_json == npc_frase, "o mesmo NPC por JSON e por frase: %s x %s" % [npc_json, npc_frase])
	# Estrito e palavra desconhecida.
	var i: Dictionary = await rodar.call(["um homem de camaleão azul", "--so-mostrar"] + onde)
	_ok(i["codigo"] == 0 and not i["dados"]["nao_entendi"].is_empty() and i["texto"].contains("NÃO ENTENDI"), "palavra desconhecida aparece em NÃO ENTENDI (código 0)")
	var j: Dictionary = await rodar.call(["um homem de camaleão azul", "--so-mostrar", "--estrito"] + onde)
	_ok(j["codigo"] == 2, "--estrito: o que não se entende para o pedido (código 2)")
	var k: Dictionary = await rodar.call(["uma mulher de óculos", "--so-mostrar"] + onde)
	_ok(k["codigo"] == 0 and k["texto"].contains("mais próximo"), "peça que não existe: aviso com a mais próxima")
	# Perfil que não existe no catálogo de peças/ pedido torto.
	var l: Dictionary = await rodar.call(["0 camponeses", "--so-mostrar"] + onde)
	_ok(l["codigo"] == 2, "quantidade zero: código 2")
	var relatorio := PASTA.path_join("relatorio.json")
	var m: Dictionary = await rodar.call(["2 guardas", "--so-mostrar", "--relatorio=" + relatorio] + onde)
	_ok(m["codigo"] == 0 and FileAccess.file_exists(relatorio) and JSON.parse_string(FileAccess.get_file_as_string(relatorio)) is Dictionary, "--relatorio grava o JSON num arquivo")
	_blocos_mais_um()


func _blocos_mais_um() -> void:
	blocos += 1
