extends RefCounted
## Testes da A20 (parte 1): camadas na receita, marcas no estado, trava de criança, sementes antigas, sorteio moderado, PNG do
## usuário, o arquivo de execução sozinho, a montagem e a aba. Chamado pelo testar.gd, ou sozinho por testar_camadas.gd.

const Apoio := preload("res://testes/apoio.gd")
const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const PerfilDeBase := preload("res://addons/fabrica_personagens/nucleo/perfil_de_base.gd")
const CatalogoPecas := preload("res://addons/fabrica_personagens/nucleo/catalogo_pecas.gd")
const CarregadorModelo := preload("res://addons/fabrica_personagens/nucleo/carregador_modelo.gd")
const ReceitaNpc := preload("res://addons/fabrica_personagens/nucleo/receita_npc.gd")
const EstadoNpc := preload("res://addons/fabrica_personagens/nucleo/estado_npc.gd")
const Montador := preload("res://addons/fabrica_personagens/nucleo/montador.gd")
const Sorteador := preload("res://addons/fabrica_personagens/nucleo/sorteador.gd")
const Familia := preload("res://addons/fabrica_personagens/nucleo/familia.gd")
const Infancia := preload("res://addons/fabrica_personagens/nucleo/infancia.gd")
const TravaCrianca := preload("res://addons/fabrica_personagens/nucleo/trava_crianca.gd")
const Dna := preload("res://addons/fabrica_personagens/nucleo/dna.gd")
const Desenhos := preload("res://addons/fabrica_personagens/nucleo/desenhos.gd")
const Camadas := preload("res://addons/fabrica_personagens/nucleo/camadas.gd")
const SorteioDeCamadas := preload("res://addons/fabrica_personagens/nucleo/sorteio_de_camadas.gd")
const MarcasVivas := preload("res://addons/fabrica_personagens/execucao/marcas_vivas.gd")
const Painel := preload("res://addons/fabrica_personagens/painel/painel_personagens.gd")
const EstudioFotos := preload("res://addons/fabrica_personagens/painel/estudio_fotos.gd")
const Resumo := preload("res://testes/resumo_antigo.gd")

const BLOCOS := 9
## O que o sorteio e as famílias davam no catálogo 8, tirado do código de antes da A20. Se isto mudar, o NPC salvo só com a
## semente vira outro: não troque o número, ache o que mudou.
const SORTEIO_DO_8 := "2000 9fcd4368ed87599f529e2c342163d38b"
const FAMILIA_DO_8 := "60 89c9b42268f251f5c622b47848e198c7"
const TATUAGEM := {"desenho": "tatuagem_lua", "lugar": "antebraco_e", "tamanho": 1.2, "x": 0.5, "angulo": 15, "cor": "#402020", "forca": 0.8}
const BORDADO := {"desenho": "bordado_flores", "lugar": "barra"}

const DE_CRIANCA: Array[String] = ["pinta", "pintas_tres", "sardas_fortes", "sardas_leves"]

var total := 0
var falhas := 0
var blocos := 0
var custo: Dictionary = {}
var _raiz: Node


func _init(raiz: Node = null) -> void:
	_raiz = raiz


func rodar(bases: Array[PerfilDeBase]) -> void:
	_testar_dados(bases)
	_testar_receita(bases)
	_testar_estado()
	_testar_crianca(bases)
	await Apoio.com_os_bonecos(_testar_sementes_antigas)
	_testar_sorteio(bases)
	_testar_png()
	_testar_montagem(bases)
	_testar_aba(bases)


func _ok(condicao: bool, texto: String) -> void:
	total += 1
	if not condicao:
		falhas += 1
		print("FALHOU: ", texto)


static func _ids(desenhos: Array[Dictionary]) -> Array[String]:
	var saida: Array[String] = []
	saida.assign(desenhos.map(func(d: Dictionary) -> String: return d["id"]))
	saida.sort()
	return saida


func _vazia(base: PerfilDeBase, versao: int = 9) -> ReceitaNpc:
	var r := ReceitaNpc.new()
	r.usar_base(base)
	r.catalogo = versao
	return r


func _copia(r: ReceitaNpc) -> ReceitaNpc:
	return ReceitaNpc.de_dicionario(r.para_dicionario())


func _do_dna(dna: String, bases: Array[PerfilDeBase]) -> ReceitaNpc:
	var lido: Variant = Dna.decodificar(dna, bases)
	return lido["receita"] if lido is Dictionary else lido


func _sem_modelos(base: PerfilDeBase) -> CatalogoPecas:
	return CatalogoPecas.new(base, "res://pasta_que_nao_existe")


func _com_modelos(base: PerfilDeBase) -> CatalogoPecas:
	var catalogo := CatalogoPecas.new(base, Configuracao.pasta_personagens())
	return catalogo if catalogo.erro.is_empty() and CarregadorModelo.falta_importador().is_empty() else null


## Desenhos e marcas do plugin: tudo o que um cita existe, e o que é de criança é só o que o dono liberou.
func _testar_dados(bases: Array[PerfilDeBase]) -> void:
	var d := Desenhos.new("res://nada", "res://nada")
	_ok(d.erros.is_empty() and d.dados["desenhos"].size() >= 20 and d.dados["marcas"].size() == 9, "desenhos e marcas do plugin lidos sem erro: %s" % ", ".join(d.erros))
	for base: PerfilDeBase in bases:
		var da_base := base.dados_das_camadas()
		_ok(not da_base.is_empty() and da_base["shader"]["trocas"].size() == 3, "%s: a base diz onde ficam as camadas" % base.id)
		for id: String in d.dados["desenhos"]:
			var desenho := d.desenho(id)
			# O boneco do VRoid não tem as medidas do rosto; a base própria tem (testes_propria.gd).
			if not base.entrega and (desenho.get("tipo", "") in SorteioDeCamadas.TIPO_DESDE or id == "rastro_de_lagrima"):
				_ok(desenho.has("svg") and not Desenhos.tem_onde(desenho, da_base["lugares"]), "%s: o desenho de rosto %s não tem onde ficar" % [base.id, id])
				continue
			_ok(desenho.has("svg") and desenho["tela"].size() == 4 and desenho["lugares"].size() > 0
				and desenho["lugares"].all(func(l: String) -> bool: return da_base["lugares"].has(l)), "%s: o desenho %s tem arte e lugar" % [base.id, id])
		for m: Dictionary in d.lista_de_marcas():
			if m["id"] == "choro":
				continue
			for bloco: Dictionary in [m] + ([m["crianca"]] if m.has("crianca") else []):
				for c: Dictionary in bloco.get("camadas", []):
					_ok(not d.desenho(c["desenho"]).is_empty() and da_base["lugares"].has(c["lugar"]), "a marca %s usa desenho e lugar que existem (%s, %s)" % [m["id"], c["desenho"], c["lugar"]])
			for c: Dictionary in m.get("crianca", {}).get("camadas", []):
				_ok(d.desenho(c["desenho"]).get("crianca", false), "a marca %s, na criança, só usa desenho de criança" % m["id"])
			var cabem: Array = m.get("lugares", []).filter(func(l: String) -> bool: return da_base["lugares"].has(l))
			_ok(not m.has("lugares") or cabem.size() >= 7, "a marca %s pode ir nos lugares do corpo: %s" % [m["id"], cabem])
	for id: String in d.dados["desenhos"]:
		var svg := MarcasVivas.desenhar("<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"64\" height=\"64\" viewBox=\"%s\">%s</svg>" % [" ".join(PackedStringArray(d.desenho(id)["tela"].map(func(n: float) -> String: return str(n)))),
			str(d.desenho(id)["svg"]).replace("\"cor_1\"", "\"#ff0000\"").replace("\"cor_2\"", "\"#00ff00\"")], 1.0)
		_ok(svg != null and _quantos(svg) > 20, "o desenho %s aparece" % id)
	_ok(d.lista_de_marcas(true).map(func(m: Dictionary) -> String: return m["id"]) == ["luto", "festa", "ferido", "sujeira"], "marcas de criança: só luto, festa, ferido e sujeira")
	_ok(_ids(d.lista("", true)) == DE_CRIANCA, "camada de criança: só sardas e pintas: %s" % [_ids(d.lista("", true))])
	# O código não conhece base nenhuma.
	for arquivo: String in ["execucao/marcas_vivas.gd", "execucao/camadas.gdshaderinc", "nucleo/camadas.gd", "nucleo/desenhos.gd", "nucleo/sorteio_de_camadas.gd"]:
		var texto := FileAccess.get_file_as_string("res://addons/fabrica_personagens/" + arquivo)
		for proibido: String in ["VRoid", "vroid", "_SKIN", "_CLOTH", "_MainTex", "N00_"]:
			_ok(not proibido in texto, "%s não fala de \"%s\": isso é dado da base" % [arquivo, proibido])
	blocos += 1


## Camadas na receita: arquivo, DNA e receita antiga.
func _testar_receita(bases: Array[PerfilDeBase]) -> void:
	for base: PerfilDeBase in bases:
		var r := Sorteador.sortear(_vazia(base, 8), 77, _sem_modelos(base))
		_ok(r.decalques.is_empty() and r.para_dicionario()["decalques"] == [], "%s: sem camada, o campo continua vazio como sempre" % base.id)
		var sem := Dna.codificar(r, bases)
		r.decalques = [TATUAGEM.duplicate(), BORDADO.duplicate()]
		var lida := ReceitaNpc.de_dicionario(JSON.parse_string(JSON.stringify(r.para_dicionario()))) as ReceitaNpc
		_ok(lida.decalques == r.decalques, "%s: as camadas vão e voltam pelo arquivo, na ordem" % base.id)
		var dna := Dna.codificar(r, bases)
		var de_volta := _do_dna(dna, bases)
		_ok(dna != sem and de_volta != null and de_volta.decalques == r.decalques, "%s: as camadas vão e voltam pelo DNA" % base.id)
		var estranha := ReceitaNpc.de_dicionario(r.para_dicionario().merged({"decalques": "oi"}, true)) as ReceitaNpc
		_ok(estranha.decalques.is_empty(), "%s: camadas em formato estranho não derrubam a receita" % base.id)
	blocos += 1


func _testar_estado() -> void:
	var e := EstadoNpc.new()
	_ok(not e.para_dicionario().has("marcas"), "estado sem marca grava como sempre")
	_ok(e.marcar("sujeira", 0.6).is_empty() and e.marcar("cicatriz", 1.0, "antebraco_d").is_empty(), "marcar no estado")
	_ok(not e.marcar("nada_disso", 1.0).is_empty() and not e.marcar("cicatriz", 1.0, "barriga").is_empty(), "marca ou lugar que não existe diz por quê")
	_ok(not e.marcar("cicatriz", 1.0, "", true).is_empty() and not e.marcar("caido", 1.0, "", true).is_empty() and not e.marcar("desgaste", 1.0, "", true).is_empty(),
		"criança não recebe cicatriz, desgaste nem caído no estado")
	e.marcar("luto", 1.0)
	e.marcar("festa", 1.0)
	_ok(not e.marcas.has("luto") and e.marcas.has("festa"), "luto e festa não valem juntos")
	var d := e.para_dicionario()
	_ok(d["versao"] == EstadoNpc.new().para_dicionario()["versao"], "a versão do estado não muda")
	var lido: EstadoNpc = EstadoNpc.de_dicionario(JSON.parse_string(JSON.stringify(d)))
	_ok(lido.marcas["cicatriz"]["lugar"] == "antebraco_d" and is_equal_approx(lido.marcas["sujeira"]["intensidade"], 0.6), "as marcas vão e voltam pelo arquivo")
	d["marcas"] = {"sujeira": 0.4, "ruim": "x", "do_futuro": {"intensidade": 1.0, "cor": "#fff"}}
	lido = EstadoNpc.de_dicionario(d)
	_ok(is_equal_approx(lido.marcas["sujeira"]["intensidade"], 0.4) and not lido.marcas.has("ruim") and lido.marcas["do_futuro"]["cor"] == "#fff" and "marcas.ruim" in "\n".join(lido.avisos),
		"só o número também vale; o estranho vira aviso; o que não se conhece fica guardado")
	e.marcar("sujeira", 0.0)
	_ok(not e.marcas.has("sujeira"), "intensidade zero tira a marca")
	blocos += 1


## A mesma trava em todos os caminhos.
func _testar_crianca(bases: Array[PerfilDeBase]) -> void:
	_ok(not TravaCrianca.serve_a_camada(TATUAGEM) and not TravaCrianca.serve_a_camada(BORDADO) and not TravaCrianca.serve_a_camada("x")
		and not TravaCrianca.serve_a_camada({"desenho": "do_projeto_ou_do_futuro"}) and not TravaCrianca.serve_a_camada({"desenho": "curativo"}),
		"tatuagem, bordado, desconhecido e desenho de marca não são camada de criança")
	for base: PerfilDeBase in bases:
		# Virar criança precisa da roupa infantil, que está nos modelos.
		var catalogo := _com_modelos(base)
		if catalogo == null:
			continue
		var adulto := Sorteador.sortear(_vazia(base), 12, catalogo)
		adulto.decalques = [TATUAGEM.duplicate(), BORDADO.duplicate()]
		var crianca := Infancia.virar_crianca(_copia(adulto), catalogo)
		_ok(crianca.e_crianca() and crianca.decalques.is_empty(), "%s: ao virar criança as camadas saem" % base.id)
		_ok(_copia(crianca).decalques.is_empty(), "%s: e continuam fora ao reabrir" % base.id)
		# O adulto dentro da criança guarda as dele.
		var de_volta := _copia(crianca)
		de_volta.trazer_lado("adulto")
		_ok(de_volta.decalques == adulto.decalques, "%s: a mesma pessoa, adulta de novo, tem as camadas de volta" % base.id)
		# Arquivo mexido à mão e DNA.
		var a_mao := crianca.para_dicionario()
		a_mao["decalques"] = [TATUAGEM.duplicate()]
		var lida := ReceitaNpc.de_dicionario(a_mao) as ReceitaNpc
		var avisos := lida.aplicar_trava_de_crianca(catalogo.infantis())
		_ok(lida.decalques.is_empty() and "camadas" in "\n".join(avisos + lida.avisos), "%s: tatuagem escrita à mão no arquivo de criança sai, com aviso" % base.id)
		lida.decalques = [TATUAGEM.duplicate()]
		var pelo_dna := _do_dna(Dna.codificar(lida, bases), bases)
		pelo_dna.aplicar_trava_de_crianca(catalogo.infantis())
		_ok(pelo_dna.e_crianca() and pelo_dna.decalques.is_empty(), "%s: pelo DNA também não entra" % base.id)
		for semente: int in 60:
			var s := Sorteador.sortear(crianca, semente, catalogo)
			_ok(s.e_crianca() and s.decalques.is_empty(), "%s: criança não sorteia camada" % base.id)
		adulto.id = "npc_pai"
		var outro := Sorteador.sortear(_vazia(base), 13, catalogo)
		outro.id = "npc_mae"
		var filho := Familia.gerar(Infancia.virar_crianca(_vazia(base), catalogo), [adulto, outro], 5, catalogo, bases)
		_ok(filho.e_crianca() and filho.decalques.is_empty(), "%s: filho criança não herda camada" % base.id)
	blocos += 1


func _testar_sementes_antigas(bases: Array[PerfilDeBase]) -> void:
	_ok(Resumo.sorteios(bases, 8) == SORTEIO_DO_8, "sementes do catálogo 8 dão exatamente os mesmos NPCs")
	_ok(Resumo.familias(bases, 8) == FAMILIA_DO_8, "famílias do catálogo 8 dão exatamente os mesmos filhos")
	blocos += 1


func _tem(r: ReceitaNpc, tipo: String) -> bool:
	return r.decalques.any(func(c: Dictionary) -> bool: return (Desenhos.do_projeto() as Desenhos).desenho(c["desenho"])["tipo"] == tipo)


func _testar_sorteio(bases: Array[PerfilDeBase]) -> void:
	_ok(SorteioDeCamadas.CATALOGO_DESDE == 9, "o sorteio de camadas entra no catálogo 9")
	var perfis := {}
	for p in Configuracao.carregar_perfis_de_sorteio():
		perfis[p.id + p.classe] = p
	for base: PerfilDeBase in bases:
		var catalogo := _sem_modelos(base)
		_ok(catalogo.versoes.atual() >= 9, "o catálogo de agora é o 9 ou mais novo")
		var lugares: Dictionary = base.dados_das_camadas()["lugares"]
		var contas := {"tatuagem": 0, "bordado": 0}
		for semente: int in 400:
			var antes := Sorteador.sortear(_vazia(base, 8), semente, catalogo).para_dicionario()
			var r := Sorteador.sortear(_vazia(base), semente, catalogo)
			var depois := r.para_dicionario()
			for campo: String in ["decalques", "catalogo"]:
				antes.erase(campo)
				depois.erase(campo)
			_ok(JSON.stringify(antes) == JSON.stringify(depois), "%s %d: as camadas não mudam mais nada do NPC" % [base.id, semente])
			_ok(r.decalques.size() <= 2 and r.decalques.all(func(c: Dictionary) -> bool: return c["sorteada"] and lugares.has(c["lugar"])), "%s %d: no máximo uma de cada tipo, em lugar que existe" % [base.id, semente])
			for tipo: String in contas:
				contas[tipo] += int(_tem(r, tipo))
			_ok(Sorteador.sortear(_vazia(base), semente, catalogo).decalques == r.decalques, "mesma semente, mesmas camadas")
		_ok(contas["tatuagem"] > 20 and contas["tatuagem"] < 80 and contas["bordado"] > 50 and contas["bordado"] < 130, "%s: moderado (%s em 400)" % [base.id, contas])
		# Perfil, etiqueta e idade puxam.
		var conta := func(perfil_id: String, etiqueta: String, tipo: String, idade: String) -> int:
			var n := 0
			for semente: int in 300:
				var r := _vazia(base)
				if not etiqueta.is_empty():
					r.por_etiqueta(etiqueta)
				if not idade.is_empty():
					r.idade = "" if idade == "adulto" else idade
					r.travar(ReceitaNpc.TRAVA_DA_IDADE, true)
				n += int(_tem(Sorteador.sortear(r, semente, catalogo, perfis.get(perfil_id)), tipo))
			return n
		var capanga: int = conta.call("capanga", "", "tatuagem", "")
		var nobre: int = conta.call("nobre", "", "tatuagem", "")
		_ok(capanga > nobre * 4 and capanga < 200, "%s: capanga tem mais tatuagem que nobre (%d e %d)" % [base.id, capanga, nobre])
		_ok(conta.call("nobre", "", "bordado", "") > 90 and conta.call("capanga", "", "bordado", "") == 0, "%s: nobre usa bordado, capanga não" % base.id)
		_ok(conta.call("", "temido", "tatuagem", "") > conta.call("", "discreto", "tatuagem", "") * 2, "%s: o temido tem mais tatuagem que o discreto" % base.id)
		_ok(conta.call("", "", "tatuagem", "velho") < conta.call("", "", "tatuagem", "adulto"), "%s: velho tem menos tatuagem" % base.id)
		# O que é da pessoa fica; a trava segura tudo.
		var minha := _vazia(base)
		minha.decalques = [TATUAGEM.duplicate()]
		var sorteadas := 0
		for semente: int in 40:
			minha = Sorteador.sortear(minha, semente, catalogo)
			_ok(minha.decalques[0] == TATUAGEM and minha.decalques.filter(func(c: Dictionary) -> bool: return not c.get("sorteada", false)).size() == 1 and minha.decalques.size() <= 2,
				"%s: a camada posta à mão fica, e as sorteadas não se acumulam" % base.id)
			sorteadas += minha.decalques.size() - 1
		_ok(sorteadas > 0, "%s: e o bordado ainda sai junto" % base.id)
		minha.travar(ReceitaNpc.TRAVA_DAS_CAMADAS, true)
		var travadas := minha.decalques.duplicate(true)
		for semente: int in 20:
			minha = Sorteador.sortear(minha, 1000 + semente, catalogo)
		_ok(minha.decalques == travadas, "%s: camadas travadas não mudam" % base.id)
	blocos += 1


func _bola(lado: Vector2i, fundo: Color = Color(0, 0, 0, 0)) -> Image:
	var imagem := Image.create_empty(lado.x, lado.y, false, Image.FORMAT_RGBA8)
	imagem.fill(fundo)
	imagem.fill_rect(Rect2i(lado / 4, lado / 2), Color(1.0, 0.2, 0.1))
	return imagem


func _gravar(caminho: String, bytes: PackedByteArray) -> void:
	var arquivo := FileAccess.open(caminho, FileAccess.WRITE)
	arquivo.store_buffer(bytes)
	arquivo.close()


## O PNG da pessoa: serve sem código, e o que não serve diz por quê.
func _testar_png() -> void:
	var pasta := OS.get_temp_dir().path_join("fabrica_desenhos_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(pasta)
	_bola(Vector2i(80, 40)).save_png(pasta.path_join("rosa_azul.png"))
	_bola(Vector2i(64, 64)).save_png(pasta.path_join("brasao.png"))
	_gravar(pasta.path_join("brasao.json"), "{\"nome\": \"Brasão da vila\", \"tipo\": \"bordado\", \"tamanho_cm\": 6, \"lugares\": [\"costas\"], \"tingir\": true, \"crianca\": true}".to_utf8_buffer())
	_bola(Vector2i(2000, 40)).save_png(pasta.path_join("grande.png"))
	_bola(Vector2i(4, 4)).save_png(pasta.path_join("minimo.png"))
	_bola(Vector2i(64, 64), Color.WHITE).save_png(pasta.path_join("sem_transparencia.png"))
	_bola(Vector2i(64, 64)).save_png(pasta.path_join("Nome Ruim.png"))
	_bola(Vector2i(64, 64)).save_png(pasta.path_join("tatuagem_lua.png"))
	_gravar(pasta.path_join("falso.png"), "isto não é imagem, é só um texto comprido o bastante para passar do cabeçalho".to_utf8_buffer())
	var zeros := PackedByteArray([0x89, 0x50])
	zeros.resize(Desenhos.PESO_MAXIMO + 1)
	_gravar(pasta.path_join("pesado.png"), zeros)
	_gravar(pasta.path_join("script.gd"), "extends Node".to_utf8_buffer())
	_gravar(pasta.path_join("recurso.tres"), "[gd_resource type=\"Resource\"]".to_utf8_buffer())
	_gravar(pasta.path_join("cortado.png"), FileAccess.get_file_as_bytes(pasta.path_join("rosa_azul.png")).slice(0, 60))
	var d := Desenhos.new(pasta, "res://nada")
	var rosa := d.desenho("rosa_azul")
	_ok(rosa.get("tipo", "") == "tatuagem" and rosa.get("tela", []) == [-5.0, -2.5, 10.0, 5.0] and rosa.get("do_projeto", false), "um PNG na pasta já é um desenho, com a proporção dele")
	var brasao := d.desenho("brasao")
	_ok(brasao.get("nome", "") == "Brasão da vila" and brasao.get("sobre", "") == "roupa" and brasao.get("lugares", []) == ["costas"] and brasao.get("tingir", false), "o .json ao lado diz nome, tipo, tamanho e lugar")
	_ok(not d.camada_de_crianca("brasao") and not d.camada_de_crianca("rosa_azul") and _ids(d.lista("", true)) == DE_CRIANCA, "desenho do projeto não serve a criança, nem dizendo que serve")
	_ok(d.desenho("tatuagem_lua").has("svg"), "PNG com o nome de um desenho do plugin não toma o lugar dele")
	var erros := "\n".join(d.erros)
	for quem: String in ["grande.png", "minimo.png", "sem_transparencia.png", "Nome Ruim.png", "tatuagem_lua.png", "falso.png", "pesado.png", "cortado.png"]:
		_ok(quem in erros, "%s é recusado com o motivo" % quem)
	_ok(d.erros.size() == 8 and not d.dados["desenhos"].has("script") and not d.dados["desenhos"].has("recurso"), "só PNG é olhado; o resto da pasta nem é aberto (%s)" % erros)
	# O que o jogo leva: um arquivo só, lido sem o plugin.
	var para_o_jogo := pasta.path_join("desenhos_e_marcas.json")
	_ok(d.para_o_jogo(para_o_jogo) == OK, "o arquivo do jogo é gravado")
	var lido: Dictionary = MarcasVivas.ler([para_o_jogo])
	_ok(lido["desenhos"].size() == d.dados["desenhos"].size() and lido["marcas"].size() == d.dados["marcas"].size() and lido["desenhos"].get("rosa_azul", {}).get("png", "") == rosa.get("png"),
		"o jogo lê todos os desenhos e marcas de um arquivo só, com o PNG dentro")
	_apagar(pasta)
	blocos += 1


static func _apagar(pasta: String) -> void:
	for arquivo: String in DirAccess.get_files_at(pasta):
		DirAccess.remove_absolute(pasta.path_join(arquivo))
	DirAccess.remove_absolute(pasta)


static func _contar(npc: Node3D) -> Vector2i:
	var n := Vector2i.ZERO
	for no: Node in npc.find_children("*", "MeshInstance3D", true, false):
		n += Vector2i(1, no.mesh.get_surface_count())
	return n


static func _repousos(npc: Node3D) -> Dictionary:
	var saida := {}
	for no: Node in npc.find_children("*", "MeshInstance3D", true, false):
		for s: int in no.mesh.get_surface_count():
			if no.mesh.surface_get_format(s) & Mesh.ARRAY_FORMAT_CUSTOM0:
				saida["%s %d" % [no.name, s]] = no.mesh.surface_get_arrays(s)[Mesh.ARRAY_CUSTOM0]
	return saida


## Quantos pontos pintados há numa área do papel de uma parte (sem tela não dá para ler a textura de volta).
static func _pontos(marcas: Node, parte: String, area: Rect2) -> int:
	var svg: String = marcas._por_parte.get(parte, "")
	if svg.is_empty():
		return 0
	var imagem := MarcasVivas.desenhar(svg, 1.0)
	imagem.clear_mipmaps()
	return _quantos(imagem.get_region(Rect2i(area)))


static func _quantos(imagem: Image) -> int:
	imagem.clear_mipmaps()
	var bytes := imagem.get_data()
	var n := 0
	for i: int in range(3, bytes.size(), 4):
		n += int(bytes[i] > 8)
	return n


static func _no_das_marcas(npc: Node3D) -> MarcasVivas:
	return npc.get_node_or_null(NodePath(MarcasVivas.NOME_DO_NO)) as MarcasVivas


func _testar_montagem(bases: Array[PerfilDeBase]) -> void:
	var desenhos: Desenhos = Desenhos.do_projeto()
	# O que o jogo leva não puxa nada do plugin nem abre imagem de arquivo.
	var texto := ""
	for linha: String in FileAccess.get_file_as_string("res://addons/fabrica_personagens/execucao/marcas_vivas.gd").split("\n"):
		if not linha.strip_edges().begins_with("#"):
			texto += linha + "\n"
	_ok(not "preload(" in texto and not "res://addons" in texto and not "EditorInterface" in texto and not "ReceitaNpc" in texto and not "Configuracao" in texto
		and not "load_from_file" in texto and not "_process(" in texto, "marcas_vivas.gd é sozinho, não abre imagem de arquivo e não gasta nada por quadro")
	for base: PerfilDeBase in bases:
		var catalogo := _com_modelos(base)
		if catalogo == null:
			continue
		var montador := Montador.new(catalogo)
		var r := Sorteador.sortear(_vazia(base, 8), 5, catalogo)
		var liso := montador.montar(r)
		_ok(_no_das_marcas(liso) == null and liso.has_meta(Camadas.META_MAPA), "%s: sem camada, nenhum nó a mais; o mapa vai junto" % base.id)
		var com := _copia(r)
		com.decalques = [TATUAGEM.duplicate(), {"desenho": "tatuagem_bracelete", "lugar": "braco_d"}, {"desenho": "bordado_estrela", "lugar": "peito_e"}, {"desenho": "nao_existe"}, {"desenho": "tatuagem_sol", "lugar": "lua"}]
		_ok(not montador.muda(r, com), "%s: camada não pede montagem nova" % base.id)
		var npc := montador.montar(com)
		_raiz.add_child(npc)
		_ok(_contar(npc) == _contar(liso), "%s: nenhuma malha nem material a mais" % base.id)
		_ok("nao_existe" in "\n".join(montador.avisos) and "\"lua\"" in "\n".join(montador.avisos), "%s: desenho e lugar que não existem viram aviso" % base.id)
		var marcas := _no_das_marcas(npc)
		_ok(_pontos(marcas, "pele", MarcasVivas.BRACO_E) > 200 and _pontos(marcas, "pele", MarcasVivas.BRACO_D) > 1500 and _pontos(marcas, "pele", MarcasVivas.TRONCO) == 0, "%s: cada tatuagem fica no braço dela" % base.id)
		_ok(_pontos(marcas, "roupa", MarcasVivas.TRONCO) > 100 and _pontos(marcas, "roupa", MarcasVivas.BRACO_E) == 0, "%s: o bordado fica só na roupa" % base.id)
		for no: Node in npc.find_children("*", "MeshInstance3D", true, false):
			for s: int in no.mesh.get_surface_count():
				var parte := MarcasVivas.parte_da_superficie(no.mesh, s, base.dados_das_camadas()["materiais"])
				if parte.is_empty():
					continue
				var material := no.get_active_material(s) as ShaderMaterial
				var original := (liso.find_child(String(no.name), true, false) as MeshInstance3D).get_active_material(s) as ShaderMaterial
				# Em texto: a mesma cor pode vir como Color (do pintor) ou Vector4 (do arquivo da peça).
				var mesma_cor := str(material.get_shader_parameter(&"_Color")) == str(original.get_shader_parameter(&"_Color"))
				if parte == "rosto":
					_ok(material.get_shader_parameter(&"camada_textura") == null and mesma_cor, "%s: rosto sem desenho fica como estava" % base.id)
					continue
				# Na base própria o shader do pano já lê camadas para ter cor; o que muda é haver o que pintar.
				_ok(material.get_shader_parameter(&"camada_textura") != null and "camadas.gdshaderinc" in material.shader.code
					and mesma_cor and original.get_shader_parameter(&"camada_textura") == null
					and (base.entrega or not "camadas.gdshaderinc" in original.shader.code),
					"%s: %s %d lê as camadas e guarda a cor que tinha" % [base.id, no.name, s])
		# A posição de repouso não muda com forma.
		var gordo := _copia(com)
		gordo.formas = {"peso_geral": 0.9}
		var npc_gordo := montador.montar(gordo)
		var iguais := true
		var a := _repousos(npc)
		var b := _repousos(npc_gordo)
		for chave: String in a:
			iguais = iguais and b.get(chave) == a[chave]
		_ok(a.size() >= 2 and iguais, "%s: engordar não tira o desenho do lugar" % base.id)
		npc_gordo.free()
		# Marcas: todas, uma a uma; a receita não muda; tirar volta ao que era.
		var antes := com.para_dicionario()
		var svg_da_pele: String = marcas._por_parte["pele"]
		for m: Dictionary in desenhos.lista_de_marcas():
			if m["id"] == "choro":
				continue
			_ok(marcas.marcar(m["id"], 1.0).is_empty() and marcas.estado().has(m["id"]), "%s: a marca %s entra" % [base.id, m["id"]])
			marcas.tirar(m["id"])
		_ok(marcas.estado().is_empty() and marcas._por_parte["pele"] == svg_da_pele and com.para_dicionario() == antes, "%s: tirar as marcas volta ao que era; a receita não muda" % base.id)
		marcas.marcar("cicatriz", 1.0, {"lugar": "braco_e"})
		var no_braco: String = marcas._por_parte["pele"]
		marcas.marcar("cicatriz", 1.0, {"lugar": "antebraco_e"})
		_ok(no_braco != marcas._por_parte["pele"] and no_braco != svg_da_pele, "%s: a cicatriz vai para o lugar pedido" % base.id)
		marcas.por_estado({"sujeira": 0.3})
		var pouca := _pontos(marcas, "roupa", Rect2(0, 0, 1024, 1024))
		marcas.por_estado({"sujeira": 1.0})
		_ok(_pontos(marcas, "roupa", Rect2(0, 0, 1024, 1024)) > pouca * 1.2, "%s: mais sujeira, mais mancha" % base.id)
		# Repintar guarda as marcas e as camadas.
		com.cores["roupa"] = Color(0.3, 0.5, 0.4)
		montador.repintar(npc, com)
		marcas = _no_das_marcas(npc)
		_ok(marcas.estado().has("sujeira") and not marcas._por_parte["roupa"].is_empty(), "%s: trocar a cor não tira as marcas" % base.id)
		# Luto: recolore a roupa, e só ela.
		marcas.por_estado({"luto": 1.0})
		var tingidos := 0
		for alvo: Dictionary in marcas._alvos["roupa"]:
			tingidos += int((alvo["material"].get_shader_parameter(&"camada_tecido") as Color).a > 0.5)
		_ok(tingidos == marcas._alvos["roupa"].size() and tingidos > 0, "%s: o luto escurece todas as peças" % base.id)
		# Caído: deita, resiste a uma pose nova e levanta como estava.
		EstudioFotos.compor(npc, base, com, montador.itens)
		var esqueleto := npc.find_child(base.nome_esqueleto, true, false) as Skeleton3D
		var cabeca := esqueleto.find_bone(base.osso_cabeca)
		marcas.por_estado({})
		var de_pe := esqueleto.get_bone_global_pose(cabeca)
		marcas.por_estado({"caido": 1.0})
		_ok(esqueleto.get_bone_global_pose(cabeca).origin.y < 0.35, "%s: caído, a cabeça fica perto do chão (%.2f m)" % [base.id, esqueleto.get_bone_global_pose(cabeca).origin.y])
		EstudioFotos.compor(npc, base, com, montador.itens)
		_ok(esqueleto.get_bone_global_pose(cabeca).origin.y < 0.35, "%s: posar de novo não levanta quem está caído" % base.id)
		marcas.por_estado({})
		_ok(esqueleto.get_bone_global_pose(cabeca).is_equal_approx(de_pe), "%s: ao tirar, levanta na pose que tinha" % base.id)
		# Custo: a troca de uma marca, com o desenho num fio à parte.
		marcas.em_segundo_plano = true
		var comeco := Time.get_ticks_usec()
		marcas.marcar("sujeira", 0.85)
		var pedir := Time.get_ticks_usec() - comeco
		custo[base.id] = {"pedir a troca": pedir}
		for tarefa: int in marcas._tarefas:
			WorkerThreadPool.wait_for_task_completion(tarefa)
		marcas._tarefas.clear()
		marcas.em_segundo_plano = false
		marcas.marcar("sujeira", 0.7)
		custo[base.id]["desenhar uma parte no fio"] = marcas.ultimo_custo_us["fio"]
		custo[base.id]["entregar a textura"] = marcas.ultimo_custo_us["jogo"]
		comeco = Time.get_ticks_usec()
		Camadas.por(npc, com, base, montador.cores_da(com))
		custo[base.id]["pôr as camadas num NPC"] = Time.get_ticks_usec() - comeco
		_ok(pedir < 20000, "%s: pedir a troca não trava o jogo (%.1f ms)" % [base.id, pedir / 1000.0])
		# O modelo que vai para o jogo: o arquivo de execução acha tudo no próprio modelo.
		var copia := montador.montar(com)
		Camadas.preparar_para_o_jogo(copia, base)
		var mapa: Dictionary = copia.get_meta(Camadas.META_MAPA)
		_ok(JSON.stringify(str_to_var(var_to_str(mapa))) == JSON.stringify(mapa) and mapa.has("brilho") and mapa.has("barra"), "%s: o mapa é só dado, e cabe no arquivo do modelo" % base.id)
		var no_jogo := MarcasVivas.para(copia, desenhos.dados, 0.5, false) as MarcasVivas
		_ok(no_jogo != null and no_jogo.marcar("festa", 1.0).is_empty() and not no_jogo._por_parte["roupa"].is_empty(), "%s: no jogo, com o modelo pronto, as marcas funcionam" % base.id)
		copia.free()
		# Criança: a trava também está no arquivo de execução.
		var crianca := montador.montar(Infancia.virar_crianca(_copia(r), catalogo))
		Camadas.preparar_para_o_jogo(crianca, base)
		var da_crianca := MarcasVivas.para(crianca, desenhos.dados, 1.0, false) as MarcasVivas
		for id: String in ["cicatriz", "cicatriz_costurada", "desgaste", "caido", "choro"]:
			_ok(not da_crianca.marcar(id, 1.0).is_empty(), "%s: no jogo, criança não recebe %s" % [base.id, id])
		da_crianca.por_estado({"cicatriz": 1.0, "caido": 1.0})
		_ok(da_crianca.estado().is_empty(), "%s: nem pelo estado inteiro" % base.id)
		da_crianca.por_camadas([TATUAGEM.duplicate()])
		_ok(da_crianca._por_parte.get("pele", "").is_empty() and "criança" in "\n".join(da_crianca.avisos), "%s: no jogo, tatuagem em criança não aparece" % base.id)
		da_crianca.por_camadas([])
		for id: String in ["luto", "festa", "ferido", "sujeira"]:
			_ok(da_crianca.marcar(id, 1.0).is_empty() and da_crianca.avisos.is_empty(), "%s: criança recebe %s (%s)" % [base.id, id, ", ".join(da_crianca.avisos)])
		crianca.free()
		liso.free()
		npc.free()
	blocos += 1


static func _linha_da_marca(marcas: Node, id: String) -> Node:
	for linha: Node in marcas.get_children():
		if linha.get_meta(&"marca", "") == id:
			return linha
	return null


static func _indice(lista: OptionButton, id: String) -> int:
	for i: int in lista.item_count:
		if lista.get_item_metadata(i) == id:
			return i
	return -1


func _testar_aba(bases: Array[PerfilDeBase]) -> void:
	if _raiz == null or bases.any(func(p: PerfilDeBase) -> bool: return _com_modelos(p) == null):
		blocos += 1
		return
	var pasta := OS.get_temp_dir().path_join("fabrica_painel_camadas_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(pasta)
	var painel := Painel.new()
	painel.arquivo_historico = pasta.path_join("historico.json")
	painel.arquivo_favoritos = pasta.path_join("favoritos.json")
	var desfazer: Variant = load("res://testes/testar.gd").DesfazerFalso.new()
	painel.undo = desfazer
	_raiz.add_child(painel)
	painel.ao_abrir()
	painel.mudar_camadas("limpar", [])
	var c: Dictionary = painel.camadas_aba.controles()
	# O rosto da base própria tem onde pôr mais 5 tipos de desenho, e a marca de choro. A última linha das marcas é o botão que tira todas.
	var propria: bool = painel._perfil.entrega
	var marcas_do_adulto := 10 if propria else 9
	_ok(c["tipo"].item_count == (7 if propria else 2) and c["desenho"].item_count >= 6 and c["marcas"].get_child_count() == marcas_do_adulto,
		"a aba lista só o que esta base tem onde pôr: %d tipos e %d marcas" % [c["tipo"].item_count, c["marcas"].get_child_count() - 1])
	var montado := painel.previa.personagem()
	var passos: int = desfazer.historico.size()
	c["desenho"].select(_indice(c["desenho"], "tatuagem_lua"))
	c["por"].pressed.emit()
	_ok(painel.receita.decalques.size() == 1 and painel.receita.decalques[0]["desenho"] == "tatuagem_lua" and desfazer.historico.size() == passos + 1, "pôr uma camada é um passo do Ctrl+Z")
	_ok(painel.previa.personagem() == montado and _no_das_marcas(montado) != null, "a prévia mostra sem montar de novo")
	c["lugar"].item_selected.emit(_indice(c["lugar"], "antebraco_d"))
	c["sliders"]["tamanho"].value = 1.5
	c["cores"]["cor"].color_changed.emit(Color("#aa2222"))
	c["espelhar"].button_pressed = true
	var camada: Dictionary = painel.receita.decalques[0]
	_ok(camada["lugar"] == "antebraco_d" and is_equal_approx(camada["tamanho"], 1.5) and camada["cor"] == "#aa2222" and camada["espelhar"], "lugar, tamanho, cor e espelho vão para a receita")
	c["sliders"]["tamanho"].value = 1.0
	_ok(not painel.receita.decalques[0].has("tamanho"), "o valor padrão não fica escrito")
	desfazer.desfazer()
	_ok(is_equal_approx(painel.receita.decalques[0].get("tamanho", 0.0), 1.5) and is_equal_approx(c["sliders"]["tamanho"].value, 1.5), "Ctrl+Z volta o tamanho e o controle")
	c["tipo"].select(_indice(c["tipo"], "bordado"))
	c["tipo"].item_selected.emit(c["tipo"].selected)
	c["por"].pressed.emit()
	_ok(painel.receita.decalques.size() == 2 and c["lista"].item_count == 2 and c["lista"].is_selected(0), "a camada nova fica por cima, no alto da lista e escolhida")
	c["descer"].pressed.emit()
	_ok(painel.receita.decalques[1]["desenho"] == "tatuagem_lua" and c["lista"].is_selected(1), "descer troca a ordem e a escolhida continua escolhida")
	c["tirar"].pressed.emit()
	_ok(painel.receita.decalques.size() == 1 and painel.receita.decalques[0]["desenho"] == "tatuagem_lua", "tirar tira a escolhida")
	# Marcas: só na prévia.
	var receita_antes := painel.receita.para_dicionario()
	passos = desfazer.historico.size()
	var luto := _linha_da_marca(c["marcas"], "luto").get_meta(&"slider") as HSlider
	luto.value = 1.0
	(_linha_da_marca(c["marcas"], "festa").get_meta(&"slider") as HSlider).value = 0.8
	(_linha_da_marca(c["marcas"], "sujeira").get_meta(&"slider") as HSlider).value = 0.5
	var estado := _no_das_marcas(painel.previa.personagem()).estado()
	_ok(estado.size() == 2 and estado.has("festa") and is_zero_approx(luto.value), "a festa tira o luto, e a sujeira fica junto")
	_ok(painel.receita.para_dicionario() == receita_antes and desfazer.historico.size() == passos, "as marcas não mudam a receita nem o Ctrl+Z")
	painel.sortear()
	_ok(_no_das_marcas(painel.previa.personagem()).estado().has("festa"), "o NPC seguinte da prévia mostra as mesmas marcas")
	(_linha_da_marca(c["marcas"], "caido").get_meta(&"slider") as HSlider).value = 1.0
	painel.mudar_pose("firme")
	var esqueleto := painel.previa.personagem().find_child(painel._perfil.nome_esqueleto, true, false) as Skeleton3D
	var cabeca := esqueleto.find_bone(painel._perfil.osso_cabeca)
	_ok(esqueleto.get_bone_global_pose(cabeca).origin.y < 0.35, "caído na prévia, mesmo trocando a pose")
	painel.camadas_aba.tirar_marcas()
	_ok(esqueleto.get_bone_global_pose(cabeca).origin.y > 0.9, "tirar as marcas levanta o NPC")
	# Trava e criança.
	painel.mudar_camadas("de novo", [TATUAGEM.duplicate()])
	c["trava"].button_pressed = true
	var travadas := painel.receita.decalques.duplicate(true)
	for i: int in 4:
		painel.sortear()
	_ok(painel.receita.decalques == travadas and painel.receita.travado(ReceitaNpc.TRAVA_DAS_CAMADAS), "com o cadeado, sortear não troca as camadas")
	painel._mudar("criança", Infancia.virar_crianca(_copia(painel.receita), painel._catalogo))
	_ok(painel.receita.e_crianca() and painel.receita.decalques.is_empty() and c["marcas"].get_child_count() == 5, "criança: sem camadas, e só as 4 marcas dela")
	# Só a base própria tem onde pôr o que é de criança: sardas e pintas.
	var tipos := range(c["tipo"].item_count).map(func(i: int) -> String: return c["tipo"].get_item_metadata(i))
	_ok(c["por"].disabled != propria and tipos == (["sardas", "pintas"] if propria else []), "criança: só sardas e pintas para pôr: %s" % [tipos])
	painel.mudar_camadas("à força", [TATUAGEM.duplicate(), {"desenho": "barba_cheia", "lugar": "queixo"}])
	_ok(painel.receita.decalques.is_empty(), "criança: nem pedindo direto")
	desfazer.desfazer()
	_ok(painel.receita.decalques == travadas and c["marcas"].get_child_count() == marcas_do_adulto, "Ctrl+Z volta o adulto com as camadas dele")
	painel.reler_desenhos()
	_ok(_no_das_marcas(painel.previa.personagem()) != null, "reler os desenhos não tira as camadas da prévia")
	_raiz.remove_child(painel)
	painel.free()
	_apagar(pasta)
	blocos += 1
