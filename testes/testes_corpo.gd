extends RefCounted
## Testes da A16 (parte 1): sliders de corpo e rosto, peso, altura e idades (jovem, adulto, velho), sorteio e famílias
## com formas e idade, sementes antigas iguais e a aba "Corpo".
## Chamado pelo testar.gd, ou sozinho por testar_corpo.gd.

const Apoio := preload("res://testes/apoio.gd")
const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const PerfilDeBase := preload("res://addons/fabrica_personagens/nucleo/perfil_de_base.gd")
const PerfilDeSorteio := preload("res://addons/fabrica_personagens/nucleo/perfil_de_sorteio.gd")
const CatalogoPecas := preload("res://addons/fabrica_personagens/nucleo/catalogo_pecas.gd")
const ReceitaNpc := preload("res://addons/fabrica_personagens/nucleo/receita_npc.gd")
const Sorteador := preload("res://addons/fabrica_personagens/nucleo/sorteador.gd")
const Familia := preload("res://addons/fabrica_personagens/nucleo/familia.gd")
const Formas := preload("res://addons/fabrica_personagens/nucleo/formas.gd")
const Idades := preload("res://addons/fabrica_personagens/nucleo/idades.gd")
const Dna := preload("res://addons/fabrica_personagens/nucleo/dna.gd")
const Lote := preload("res://addons/fabrica_personagens/nucleo/lote.gd")
const Montador := preload("res://addons/fabrica_personagens/nucleo/montador.gd")
const CarregadorModelo := preload("res://addons/fabrica_personagens/nucleo/carregador_modelo.gd")
const TravaCrianca := preload("res://addons/fabrica_personagens/nucleo/trava_crianca.gd")
const Painel := preload("res://addons/fabrica_personagens/painel/painel_personagens.gd")
const Resumo := preload("res://testes/resumo_antigo.gd")

const BLOCOS := 8
## O que o sorteio e as famílias davam antes da A16, tirado do código de então (testes/resumo_antigo.gd). Se isto
## mudar, o NPC salvo só com a semente vira outro: não troque o número, ache o que mudou.
const SORTEIOS_ANTIGOS: Dictionary[int, String] = {
	1: "2000 8536aa9c3a83d6ab09bc7e0a78345edf",
	3: "2000 13a0bd6ad304fb1007d311edb7b70cd5",
	4: "2000 feb85d12667f188913d78224b63ed828",
	5: "2000 ed66b40215a4e64c665e62c9c4b98a1f",
}
const FAMILIAS_ANTIGAS: Dictionary[int, String] = {
	1: "60 8346d7aa89fef0971ab9f793210323f0",
	5: "60 4fce1c3246e9f8a33bbcef2e3576c24d",
}

var total := 0
var falhas := 0
var blocos := 0
var _raiz: Node
var _catalogos: Dictionary[String, CatalogoPecas] = {}


func _init(raiz: Node = null) -> void:
	_raiz = raiz


func rodar(bases: Array[PerfilDeBase]) -> void:
	_testar_dados(bases)
	await Apoio.com_os_bonecos(_testar_sementes_antigas)
	_testar_valores(bases)
	_testar_cores_e_receita(bases)
	_testar_sorteio(bases)
	_testar_familia_e_lote(bases)
	_testar_montagem(bases)
	_testar_aba(bases)


func _ok(condicao: bool, texto: String) -> void:
	total += 1
	if not condicao:
		falhas += 1
		print("FALHOU: ", texto)


func _catalogo(base: PerfilDeBase) -> CatalogoPecas:
	if not _catalogos.has(base.id):
		_catalogos[base.id] = CatalogoPecas.new(base, "res://pasta_que_nao_existe")
	return _catalogos[base.id]


func _com_modelos(base: PerfilDeBase) -> CatalogoPecas:
	var catalogo := CatalogoPecas.new(base, Configuracao.pasta_personagens())
	if not catalogo.erro.is_empty() or not CarregadorModelo.falta_importador().is_empty():
		return null
	return catalogo


func _vazia(base: PerfilDeBase, versao: int = 6, perfil: PerfilDeSorteio = null) -> ReceitaNpc:
	var r := ReceitaNpc.new()
	r.usar_base(base)
	r.catalogo = versao
	if perfil != null:
		r.perfil = perfil.id
		r.classe = perfil.classe
	return r


func _perfil_chamado(nome: String) -> PerfilDeSorteio:
	for p: PerfilDeSorteio in Configuracao.carregar_perfis_de_sorteio():
		if " ".join([p.id, p.classe]).strip_edges() == nome:
			return p
	return null


# ---------------------------------------------------------------------------------------------------------------------
## Os arquivos de dados: idades, o peso e a altura da base, as faixas do sorteio e o que cada perfil pede.
func _testar_dados(bases: Array[PerfilDeBase]) -> void:
	var idades: Idades = Idades.new()
	_ok(idades.erros.is_empty(), "idades lidas sem erro: %s" % ", ".join(idades.erros))
	var ids: Array[String] = []
	for d: Dictionary in idades.lista():
		ids.append(str(d["id"]))
	_ok(ids == ["jovem", "adulto", "velho"], "as três idades, da mais nova à mais velha: %s" % [ids])
	for base: PerfilDeBase in bases:
		for id: String in ids:
			var d := idades.achar(id)
			_ok(not str(d.get("dica", "")).is_empty() and not idades.nome_de(id, base.sexo).is_empty(), "%s tem nome e dica" % id)
			for forma: String in idades.formas_de(id, base.sexo):
				_ok(base.formas.has(forma), "%s: a idade %s mexe em %s, que a base tem" % [base.id, id, forma])
				_ok(absf(idades.formas_de(id, base.sexo)[forma]) <= 0.35, "%s: %s mexe pouco em %s" % [base.id, id, forma])
			var limites := base.limites_da_altura()
			_ok(idades.altura_de(id) >= limites.x and idades.altura_de(id) <= limites.y, "%s: a altura de %s cabe na base" % [base.id, id])
	_ok(idades.formas_de("adulto", "f").is_empty() and idades.altura_de("adulto") == 1.0, "adulto não muda nada")
	_ok(idades.achar("velho").has("cabelo") and idades.achar("velho").has("roupa"), "velho: cabelo e roupa")
	for id: String in ids:
		var gera := idades.gera_de(id)
		_ok(not gera.is_empty() and gera.keys().all(func(filho: String) -> bool: return idades.ordem_de(filho) <= idades.ordem_de(id)),
			"o filho de %s nunca é mais velho: %s" % [id, gera])
	_ok(idades.id_de("") == "adulto" and idades.id_de("marciano") == "adulto" and idades.id_de("crianca") == "adulto",
		"idade vazia, desconhecida ou de criança vale como adulta nas contas")

	for base: PerfilDeBase in bases:
		_ok(base.conjuntos.has("peso_geral") and base.limites_do_conjunto("peso_geral").x < 0.0
			and base.limites_do_conjunto("peso_geral").y > 0.0, "%s: tem o peso" % base.id)
		for id: String in base.conjuntos:
			for forma: String in base.conjuntos[id]["formas"]:
				_ok(base.formas.has(forma), "%s: o conjunto %s mexe em %s, que existe" % [base.id, id, forma])
			_ok(not base.formas.has(id), "%s: o conjunto %s não tem o nome de uma forma" % [base.id, id])
		for id: String in base.sorteio_do_corpo:
			var faixa: Array = base.sorteio_do_corpo[id]
			var limites := base.limites_da_altura() if id == "altura" else (
				base.limites_do_conjunto(id) if base.conjuntos.has(id) else base.limites_da_forma(id))
			_ok(base.formas.has(id) or base.conjuntos.has(id) or id == "altura", "%s: faixa de sorteio de %s é de algo que existe" % [base.id, id])
			_ok(faixa.size() == 2 and faixa[0] < faixa[1] and faixa[0] >= limites.x and faixa[1] <= limites.y, "%s: faixa de %s dentro dos limites: %s" % [base.id, id, faixa])
		_ok(base.limites_da_altura().x < 1.0 and base.limites_da_altura().y > 1.0, "%s: altura aceita acima e abaixo de 1" % base.id)
		for forma: String in base.formas:
			_ok(base.sorteio_do_corpo.has(forma) or forma == "corpo_peso", "%s: o sorteio sabe variar %s" % [base.id, forma])

	var perfis := Configuracao.carregar_perfis_de_sorteio()
	_ok(perfis.size() >= 24, "os 24 perfis do plugin: %d" % perfis.size())
	for p: PerfilDeSorteio in perfis:
		for id: String in p.formas:
			var faixa: Array = p.formas[id]
			_ok(faixa.size() == 2 and faixa[0] < faixa[1], "%s: faixa de %s" % [p.nome, id])
			_ok(bases.all(func(b: PerfilDeBase) -> bool: return b.sorteio_do_corpo.has(id)), "%s: %s é uma forma, o peso ou a altura" % [p.nome, id])
		for id: String in p.idades:
			_ok(ids.has(id) and float(p.idades[id]) >= 0.0, "%s: idade %s conhecida" % [p.nome, id])

	# Idade nova é só um arquivo: uma pasta com mais um .idades.json.
	var pasta := OS.get_temp_dir().path_join("fabrica_idades_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(pasta)
	var arquivo := FileAccess.open(pasta.path_join("extra.idades.json"), FileAccess.WRITE)
	arquivo.store_string(JSON.stringify({"idades": [
		{"id": "ancia", "nome": "Ancião", "ordem": 4, "peso": 0.5, "altura": 0.94, "formas": {"corpo_musculo": -0.4}, "gera": {"adulto": 1.0}},
		{"id": "velho", "nome": "Velho do projeto", "ordem": 3, "peso": 1.0, "altura": 0.9},
		{"id": "Errada!", "nome": "x"}]}))
	arquivo.close()
	var com_extra: Idades = Idades.new([Configuracao.PASTA_IDADES_DO_PLUGIN, pasta])
	_ok(com_extra.achar("ancia").get("nome") == "Ancião" and com_extra.altura_de("ancia") == 0.94
		and com_extra.formas_de("ancia", "f") == ({"corpo_musculo": -0.4} as Dictionary[String, float]), "idade nova pelo arquivo do projeto")
	_ok(com_extra.nome_de("velho", "m") == "Velho do projeto" and com_extra.altura_de("velho") == 0.9, "com o mesmo id, vale a do projeto")
	_ok(com_extra.erros.size() == 1 and com_extra.lista().size() == 4, "id feio é recusado com aviso: %s" % [com_extra.erros])
	_ok(com_extra.lista().back()["id"] == "ancia", "a nova vai para o lugar da ordem")
	DirAccess.remove_absolute(pasta.path_join("extra.idades.json"))
	DirAccess.remove_absolute(pasta)
	blocos += 1


# ---------------------------------------------------------------------------------------------------------------------
## Semente, receita e DNA antigos dão exatamente o que davam: o sorteio só varia o corpo a partir do catálogo 6.
func _testar_sementes_antigas(bases: Array[PerfilDeBase]) -> void:
	for versao: int in SORTEIOS_ANTIGOS:
		var resumo := Resumo.sorteios(bases, versao)
		_ok(resumo == SORTEIOS_ANTIGOS[versao], "os sorteios do catálogo %d mudaram (%s)" % [versao, resumo])
	for versao: int in FAMILIAS_ANTIGAS:
		var resumo := Resumo.familias(bases, versao)
		_ok(resumo == FAMILIAS_ANTIGAS[versao], "as famílias do catálogo %d mudaram (%s)" % [versao, resumo])
	# E o catálogo 6 é de fato diferente (senão a prova acima não provaria nada).
	_ok(Resumo.sorteios(bases, 6) != SORTEIOS_ANTIGOS[5], "o catálogo 6 varia o corpo")
	# O sorteio do 6, tirando o corpo, é o do 5: peças, cores, ficha, itens e emblema não mudam.
	for base: PerfilDeBase in bases:
		var catalogo := _catalogo(base)
		for p: PerfilDeSorteio in [null, _perfil_chamado("guarda"), _perfil_chamado("heroi mago"), _perfil_chamado("chama lider")]:
			for semente: int in 25:
				var seis := Sorteador.sortear(_vazia(base, 6, p), semente, catalogo, p).para_dicionario()
				var cinco := Sorteador.sortear(_vazia(base, 5, p), semente, catalogo, p).para_dicionario()
				for campo: String in ["formas", "idade", "altura", "catalogo"]:
					seis.erase(campo)
					cinco.erase(campo)
				_ok(seis == cinco, "%s: o corpo não mexe em peças, cores, ficha nem itens (semente %d)" % [base.id, semente])
	# Receita antiga: sem idade nem altura, igual ao que era, e o arquivo não ganha campos.
	for base: PerfilDeBase in bases:
		var antiga := _vazia(base, 3)
		antiga.formas = {"corpo_peso": 0.25, "rosto_fino": 0.4, "peso": 0.9}
		antiga.pecas = {"cabelo": "cabelo_%s05" % base.sexo}
		var texto := JSON.stringify(antiga.para_dicionario())
		var lida: ReceitaNpc = ReceitaNpc.de_texto(texto)["receita"]
		_ok(lida != null and lida.avisos.is_empty() and lida.altura == 1.0 and lida.idade.is_empty()
			and lida.para_dicionario() == antiga.para_dicionario() and not lida.para_dicionario().has("altura"),
			"%s: receita antiga abre igual, sem idade nem altura" % base.id)
		_ok(Formas.valores_de(lida, base) == ({"corpo_peso": 0.25, "rosto_fino": 0.4} as Dictionary[String, float]),
			"%s: as formas de uma receita antiga valem como sempre" % base.id)
		_ok(Formas.escala_de(lida, base) == 1.0, "%s: sem altura, escala 1" % base.id)
		var recodificada: ReceitaNpc = Dna.decodificar(Dna.codificar(lida, bases), bases)["receita"]
		_ok(recodificada != null and recodificada.para_dicionario() == lida.para_dicionario(), "%s: o DNA de uma receita antiga volta igual" % base.id)
		var com_um := ReceitaNpc.de_texto(texto.replace("\"versao\":1", "\"versao\":1,\"altura\":1.0"))["receita"] as ReceitaNpc
		_ok(com_um.para_dicionario() == antiga.para_dicionario() and com_um.desconhecidos.is_empty(), "%s: altura 1 escrita à mão não vira campo estranho" % base.id)
	blocos += 1


# ---------------------------------------------------------------------------------------------------------------------
## O que cada controle soma em cada forma: ajuste fino, peso e idade, sem brigar e voltando igual.
func _testar_valores(bases: Array[PerfilDeBase]) -> void:
	for base: PerfilDeBase in bases:
		var r := _vazia(base)
		_ok(Formas.valores_de(r, base).is_empty(), "%s: receita limpa não tem forma" % base.id)
		var quanto: Dictionary = base.conjuntos["peso_geral"]["formas"]
		# Peso sozinho: cada forma do conjunto anda coeficiente x valor, as outras ficam paradas.
		r.formas = {"peso_geral": 0.5}
		var so_peso := Formas.valores_de(r, base)
		for forma: String in base.formas:
			var esperado := clampf(0.5 * float(quanto.get(forma, 0.0)), base.limites_da_forma(forma).x, base.limites_da_forma(forma).y)
			_ok(is_equal_approx(so_peso.get(forma, 0.0), esperado if absf(esperado) >= 0.001 else 0.0), "%s: peso 0,5 em %s: %s" % [base.id, forma, so_peso.get(forma)])
		_ok(not so_peso.has("corpo_musculo") and not so_peso.has("peso_geral"), "%s: o peso não mexe no que não é dele" % base.id)
		# Peso e ajuste fino juntos: somam, e o fino fica como está (nada é reescrito).
		r.formas = {"peso_geral": 0.5, "corpo_barriga": 0.2, "corpo_musculo": 0.3}
		var juntos := Formas.valores_de(r, base)
		_ok(is_equal_approx(juntos["corpo_barriga"], 0.2 + 0.5 * float(quanto["corpo_barriga"])) and is_equal_approx(juntos["corpo_musculo"], 0.3),
			"%s: peso e barriga fina se somam; músculo fica: %s" % [base.id, juntos])
		_ok(r.formas == {"peso_geral": 0.5, "corpo_barriga": 0.2, "corpo_musculo": 0.3}, "%s: calcular não mexe na receita" % base.id)
		# Soma passando do limite é presa, sem erro.
		r.formas = {"peso_geral": 1.0, "corpo_peso": 1.0, "corpo_barriga": 1.0}
		var estourado := Formas.valores_de(r, base)
		_ok(estourado["corpo_peso"] == base.limites_da_forma("corpo_peso").y and estourado["corpo_barriga"] == base.limites_da_forma("corpo_barriga").y,
			"%s: a soma é presa nos limites" % base.id)
		r.formas = {"peso_geral": 9.0}
		_ok(Formas.valores_de(r, base) == Formas.valores_de(_com_formas(base, {"peso_geral": base.limites_do_conjunto("peso_geral").y}), base),
			"%s: peso além do limite é preso" % base.id)
		r.formas = {"peso_geral": 0.0005, "corpo_musculo": 0.0}
		_ok(Formas.valores_de(r, base).is_empty(), "%s: peso e forma zerados não pedem nada" % base.id)

		# Idades: soma por cima, nunca na receita, e volta igual.
		r.formas = {"corpo_musculo": 0.3, "rosto_fino": -0.2, "peso_geral": 0.25}
		var adulto := Formas.valores_de(r, base)
		var formas_antes := r.formas.duplicate()
		r.idade = "velho"
		var velho := Formas.valores_de(r, base)
		r.idade = "jovem"
		var jovem := Formas.valores_de(r, base)
		_ok(velho != adulto and jovem != adulto and jovem != velho, "%s: jovem, adulto e velho são três corpos" % base.id)
		_ok(r.formas == formas_antes, "%s: a idade não escreve nas formas da pessoa" % base.id)
		var idades: Idades = Idades.do_projeto()
		for forma: String in base.formas:
			var limites := base.limites_da_forma(forma)
			var base_do_adulto: float = adulto.get(forma, 0.0)
			var delta: float = idades.formas_de("velho", base.sexo).get(forma, 0.0)
			_ok(is_equal_approx(velho.get(forma, 0.0), clampf(base_do_adulto + delta, limites.x, limites.y)) or absf(velho.get(forma, 0.0)) < 0.001,
				"%s: velho = adulto + o que a idade pede em %s" % [base.id, forma])
		# Jovem é adulto jovem: nada que passe do tom de um adulto comum.
		for forma: String in jovem:
			_ok(absf(jovem[forma] - adulto.get(forma, 0.0)) <= 0.15, "%s: jovem mexe pouco em %s" % [base.id, forma])
		r.idade = ""
		_ok(Formas.valores_de(r, base) == adulto, "%s: trocar a idade e voltar dá exatamente o mesmo corpo" % base.id)
		r.idade = "adulto"
		_ok(Formas.valores_de(r, base) == adulto, "%s: 'adulto' escrito é o mesmo que vazio" % base.id)
		r.idade = "marciano"
		_ok(Formas.valores_de(r, base) == adulto, "%s: idade que ninguém conhece não muda nada" % base.id)
		# A pessoa continua reconhecível: o rosto dela (as formas que não são de idade) segue o mesmo na ordem de grandeza.
		r.idade = "velho"
		var maior_delta := 0.0
		for forma: String in velho:
			maior_delta = maxf(maior_delta, absf(velho[forma] - adulto.get(forma, 0.0)))
		_ok(maior_delta <= 0.35, "%s: velho não vira outra pessoa (maior mudança %.2f)" % [base.id, maior_delta])
		r.idade = "crianca"
		_ok(Formas.valores_de(r, base).is_empty() and Formas.escala_de(r, base) == 1.0, "%s: criança não usa forma nem altura de adulto" % base.id)

		# Altura: escala o personagem inteiro, presa à base; a idade multiplica.
		var a := _vazia(base)
		a.altura = 1.05
		_ok(Formas.escala_de(a, base) == 1.05, "%s: altura 1,05" % base.id)
		a.altura = 1.4
		_ok(is_equal_approx(Formas.escala_de(a, base), base.limites_da_altura().y), "%s: altura presa no limite da base" % base.id)
		a.altura = 1.0
		a.idade = "velho"
		_ok(is_equal_approx(Formas.escala_de(a, base), idades.altura_de("velho")) and Formas.escala_de(a, base) < 1.0, "%s: velho é um pouco mais baixo" % base.id)
		a.idade = ""
		_ok(Formas.escala_de(a, base) == 1.0, "%s: voltou à altura de antes" % base.id)
	blocos += 1


func _com_formas(base: PerfilDeBase, formas: Dictionary) -> ReceitaNpc:
	var r := _vazia(base)
	for k: String in formas:
		r.formas[k] = formas[k]
	return r


# ---------------------------------------------------------------------------------------------------------------------
## Cabelo grisalho ou branco e roupa sóbria na idade velha; receita, DNA e trava de criança com altura e idade.
func _testar_cores_e_receita(bases: Array[PerfilDeBase]) -> void:
	var idades: Idades = Idades.do_projeto()
	for base: PerfilDeBase in bases:
		var r := _vazia(base)
		r.cores = {"cabelo": Color("3d2a22"), "sobrancelha": Color("3d2a22"), "roupa": Color("cf8378"), "pele": Color("bd8a64")}
		r.semente = 11
		var montador := Montador.new(_catalogo(base))
		_ok(montador.cores_da(r) == r.cores, "%s: adulto: as cores são as da receita" % base.id)
		r.idade = "jovem"
		_ok(montador.cores_da(r) == r.cores, "%s: jovem não mexe nas cores" % base.id)
		r.idade = "velho"
		var velha := montador.cores_da(r)
		_ok(r.cores["cabelo"] == Color("3d2a22") and r.cores["roupa"] == Color("cf8378"), "%s: a receita guarda as cores de adulto" % base.id)
		_ok(velha["cabelo"].v > 0.5 and velha["cabelo"].s < 0.2, "%s: cabelo grisalho ou branco: %s" % [base.id, velha["cabelo"]])
		_ok(velha["sobrancelha"].v > 0.45 and velha["sobrancelha"].s < 0.2, "%s: sobrancelha também" % base.id)
		_ok(velha["roupa"].s < r.cores["roupa"].s * 0.7 and velha["roupa"].v < r.cores["roupa"].v, "%s: roupa mais sóbria: %s" % [base.id, velha["roupa"]])
		_ok(velha["roupa"].h == r.cores["roupa"].h or absf(velha["roupa"].h - r.cores["roupa"].h) < 0.001, "%s: a roupa continua da mesma cor" % base.id)
		_ok(velha["pele"].s <= r.cores["pele"].s and velha["pele"].v <= r.cores["pele"].v and absf(velha["pele"].v - r.cores["pele"].v) < 0.1, "%s: a pele quase não muda" % base.id)
		_ok(montador.cores_da(r) == velha, "%s: a mesma pessoa envelhece sempre igual" % base.id)
		r.idade = ""
		_ok(montador.cores_da(r) == r.cores, "%s: voltar a adulto traz as cores de antes" % base.id)
		# Cores que a receita não tem: cabelo da textura vira grisalho; roupa sem cor ganha um tom sóbrio.
		var nua := _vazia(base)
		nua.idade = "velho"
		var nua_velha := montador.cores_da(nua)
		_ok(nua_velha.has("cabelo") and nua_velha["cabelo"].v > 0.5 and nua_velha.has("roupa"), "%s: sem cor na receita, o velho fica grisalho e sóbrio" % base.id)
		_ok(nua.cores.is_empty(), "%s: e a receita continua sem cor" % base.id)
		# Grisalho e branco aparecem entre pessoas diferentes.
		var claros := 0
		var medios := 0
		for semente: int in 60:
			var s := _vazia(base)
			s.cores = {"cabelo": Color("221c1b")}
			s.semente = semente
			s.idade = "velho"
			if montador.cores_da(s)["cabelo"].v > 0.85:
				claros += 1
			else:
				medios += 1
		_ok(claros > 5 and medios > 5, "%s: há velho de cabelo branco (%d) e de cabelo grisalho (%d)" % [base.id, claros, medios])

		# Altura na receita e no DNA.
		var d := _vazia(base)
		d.altura = 1.05
		d.idade = "velho"
		d.formas = {"peso_geral": 0.4, "rosto_nariz": 0.1}
		var lida: ReceitaNpc = ReceitaNpc.de_texto(JSON.stringify(d.para_dicionario()))["receita"]
		_ok(lida.altura == 1.05 and lida.idade == "velho" and lida.formas == d.formas and lida.avisos.is_empty(), "%s: altura, idade e peso vão e voltam no arquivo" % base.id)
		var do_dna: ReceitaNpc = Dna.decodificar(Dna.codificar(d, bases), bases)["receita"]
		_ok(do_dna != null and do_dna.altura == 1.05 and do_dna.idade == "velho" and absf(do_dna.formas["peso_geral"] - 0.4) < 0.001,
			"%s: o DNA leva altura, idade e peso" % base.id)
		var ruim: ReceitaNpc = ReceitaNpc.de_dicionario({"base": base.id, "altura": "alta"})
		_ok(ruim.altura == 1.0 and not ruim.avisos.is_empty(), "%s: altura que não é número vira aviso" % base.id)
		var absurda: ReceitaNpc = ReceitaNpc.de_dicionario({"base": base.id, "altura": 30})
		_ok(absurda.altura == ReceitaNpc.ALTURA_MAXIMA, "%s: altura absurda é presa" % base.id)
		d.idade = "crianca"
		var avisos := d.aplicar_trava_de_crianca({})
		_ok(d.altura == 1.0 and d.formas.is_empty() and not avisos.is_empty(), "%s: a trava de criança tira altura e formas" % base.id)
	blocos += 1


# ---------------------------------------------------------------------------------------------------------------------
## O sorteio varia formas, peso, altura e idade com moderação, por perfil, com travas, e criança fica de fora.
func _testar_sorteio(bases: Array[PerfilDeBase]) -> void:
	for base: PerfilDeBase in bases:
		var catalogo := _catalogo(base)
		var contagem := {"": 0, "jovem": 0, "velho": 0}
		var com_formas := 0
		var maior := 0.0
		var alturas: Array[float] = []
		var faixa_altura: Array = base.sorteio_do_corpo["altura"]
		var vistos := {}
		for semente: int in 300:
			var s := Sorteador.sortear(_vazia(base), semente, catalogo)
			contagem[s.idade] += 1
			com_formas += int(not s.formas.is_empty())
			for id: String in s.formas:
				var limites := base.limites_do_conjunto(id) if base.conjuntos.has(id) else base.limites_da_forma(id)
				_ok(s.formas[id] >= limites.x and s.formas[id] <= limites.y and absf(s.formas[id]) >= 0.01, "%s: %s dentro dos limites: %s" % [base.id, id, s.formas[id]])
				maior = maxf(maior, absf(s.formas[id]))
			alturas.append(s.altura)
			vistos[JSON.stringify(s.formas)] = true
			_ok(s.altura >= faixa_altura[0] and s.altura <= faixa_altura[1], "%s: altura %s dentro da faixa" % [base.id, s.altura])
			_ok(Formas.valores_de(s, base).keys().all(func(id: String) -> bool: return base.formas.has(id)), "%s: o corpo sorteado é montável" % base.id)
		_ok(contagem["jovem"] > 30 and contagem[""] > 120 and contagem["velho"] > 20, "%s: jovens, adultos e velhos: %s" % [base.id, contagem])
		_ok(contagem[""] > contagem["jovem"] and contagem["jovem"] > contagem["velho"], "%s: mais adultos que jovens, mais jovens que velhos: %s" % [base.id, contagem])
		_ok(com_formas >= 290 and vistos.size() > 250, "%s: cada NPC tem o seu corpo (%d de 300 com forma, %d corpos)" % [base.id, com_formas, vistos.size()])
		# As feições da base própria são feitas para ir mais longe: até 0.9 (`sorteio_do_corpo` da base).
		_ok(maior <= (0.9 if base.entrega else 0.5), "%s: com moderação: a maior forma sorteada é %.2f" % [base.id, maior])
		_ok(alturas.min() < 0.99 and alturas.max() > 1.0 and alturas.max() - alturas.min() >= 0.05, "%s: alturas variam" % base.id)

		# Mesma semente, mesmo corpo; outra semente, outro.
		var a := Sorteador.sortear(_vazia(base), 77, catalogo)
		var b := Sorteador.sortear(_vazia(base), 77, catalogo)
		_ok(a.para_dicionario() == b.para_dicionario(), "%s: a mesma semente dá o mesmo corpo" % base.id)
		_ok(Sorteador.sortear(_vazia(base), 78, catalogo).formas != a.formas, "%s: outra semente, outro corpo" % base.id)
		var do_dna_a: ReceitaNpc = Dna.decodificar(Dna.codificar(a, bases), bases)["receita"]
		var sem_travas_a := a.para_dicionario()
		sem_travas_a.erase("travas")
		var dna_a := do_dna_a.para_dicionario()
		_ok(dna_a["idade"] == sem_travas_a.get("idade", "") if dna_a.has("idade") else not sem_travas_a.has("idade"), "%s: o DNA do sorteado leva a idade" % base.id)
		_ok(do_dna_a.altura == a.altura and do_dna_a.formas.size() == a.formas.size(), "%s: e o corpo" % base.id)

		# Travas: cada uma segura o seu e não mexe nas outras.
		var livre := Sorteador.sortear(_vazia(base), 123, catalogo).para_dicionario()
		var presa := _vazia(base)
		presa.formas = {"corpo_musculo": 0.77, "inventada": 0.3}
		presa.travar("forma:corpo_musculo", true)
		presa.altura = 1.03
		presa.travar("altura", true)
		presa.idade = "velho"
		presa.travar("idade", true)
		var s := Sorteador.sortear(presa, 123, catalogo)
		_ok(s.formas["corpo_musculo"] == 0.77 and s.altura == 1.03 and s.idade == "velho", "%s: forma, altura e idade travadas ficam" % base.id)
		_ok(s.formas.get("inventada") == 0.3, "%s: forma que a base não conhece fica guardada" % base.id)
		var s_dict := s.para_dicionario()
		var sem_travas: Dictionary = livre.duplicate(true)
		for campo: String in ["formas", "idade", "altura", "travas"]:
			s_dict.erase(campo)
			sem_travas.erase(campo)
		_ok(s_dict == sem_travas, "%s: travar o corpo não muda peças, cores nem ficha" % base.id)
		var formas_livres: Dictionary = livre["formas"]
		for id: String in s.formas:
			if id not in ["corpo_musculo", "inventada"]:
				_ok(s.formas[id] == formas_livres.get(id), "%s: travar o músculo não muda %s" % [base.id, id])
		# Forma solta de um sorteio anterior é refeita; a travada não.
		var antes := _vazia(base)
		antes.formas = {"corpo_peso": 0.9, "rosto_nariz": 0.9}
		antes.travar("forma:rosto_nariz", true)
		var depois := Sorteador.sortear(antes, 5, catalogo)
		_ok(depois.formas["rosto_nariz"] == 0.9 and depois.formas.get("corpo_peso", 0.0) != 0.9, "%s: o que está solto é sorteado de novo, o travado não" % base.id)
		# Catálogo velho e criança: sem corpo novo.
		var velha := Sorteador.sortear(_vazia(base, 5), 9, catalogo)
		_ok(velha.formas.is_empty() and velha.idade.is_empty() and velha.altura == 1.0, "%s: semente do catálogo 5 não ganha corpo" % base.id)
		var crianca := _vazia(base)
		crianca.idade = "crianca"
		var c := Sorteador.sortear(crianca, 9, catalogo)
		_ok(c.formas.is_empty() and c.idade == "crianca" and c.altura == 1.0 and c.perfil.is_empty(), "%s: criança sorteada não recebe formas, idade nem altura de adulto" % base.id)
		var sem_corpo := Sorteador.sortear(_vazia(base), 9, catalogo, null, null, false)
		_ok(sem_corpo.formas.is_empty() and sem_corpo.idade.is_empty() and sem_corpo.altura == 1.0, "%s: sem_corpo deixa o corpo para quem chama" % base.id)

		# Cada perfil puxa o corpo e a idade para o seu lado.
		var ferreiro := _perfil_chamado("ferreiro")
		var mago := _perfil_chamado("heroi mago")
		var nobre := _perfil_chamado("nobre")
		var guerreiro := _perfil_chamado("heroi guerreiro")
		var soma_f := 0.0
		var soma_m := 0.0
		var velhos_nobre := 0
		var velhos_guerreiro := 0
		for semente: int in 200:
			soma_f += Sorteador.sortear(_vazia(base, 6, ferreiro), semente, catalogo, ferreiro).formas.get("corpo_musculo", 0.0)
			soma_m += Sorteador.sortear(_vazia(base, 6, mago), semente, catalogo, mago).formas.get("corpo_musculo", 0.0)
			velhos_nobre += int(Sorteador.sortear(_vazia(base, 6, nobre), semente, catalogo, nobre).idade == "velho")
			velhos_guerreiro += int(Sorteador.sortear(_vazia(base, 6, guerreiro), semente, catalogo, guerreiro).idade == "velho")
		_ok(soma_f / 200.0 > soma_m / 200.0 + 0.4, "%s: ferreiro é mais forte que mago (%.2f e %.2f)" % [base.id, soma_f / 200.0, soma_m / 200.0])
		_ok(velhos_nobre > velhos_guerreiro + 20, "%s: nobre é mais velho que guerreiro (%d e %d de 200)" % [base.id, velhos_nobre, velhos_guerreiro])
	blocos += 1


# ---------------------------------------------------------------------------------------------------------------------
## Famílias: filho herda formas e altura, e nunca é mais velho que os pais; o lote aceita a idade e as travas.
func _testar_familia_e_lote(bases: Array[PerfilDeBase]) -> void:
	for base: PerfilDeBase in bases:
		var catalogo := _catalogo(base)
		var idades: Idades = Idades.do_projeto()
		for combinacao: Array in [["velho", "velho"], ["jovem", "jovem"], ["", ""], ["velho", ""], ["jovem", "velho"]]:
			var contagem := {"": 0, "jovem": 0, "velho": 0}
			var mais_novo_dos_pais := mini(idades.ordem_de(combinacao[0]), idades.ordem_de(combinacao[1]))
			for semente: int in 60:
				var pais: Array = []
				for i: int in 2:
					var pai := Sorteador.sortear(_vazia(base), 500 + i + semente * 3, catalogo)
					pai.idade = combinacao[i]
					pai.formas = {"peso_geral": 0.3 + 0.2 * i, "corpo_musculo": 0.1}
					pai.altura = 1.04 if i == 0 else 1.0
					pai.id = "npc_pai%d_%d" % [i, semente]
					pais.append(pai)
				var filho := Familia.gerar(_vazia(base), pais, semente, catalogo, bases)
				contagem[filho.idade] += 1
				_ok(idades.ordem_de(filho.idade) <= mais_novo_dos_pais,
					"%s: o filho de %s não é mais velho que os pais" % [base.id, combinacao])
				_ok(filho.idade != "velho", "%s: filho nunca é velho (pais %s)" % [base.id, combinacao])
				_ok(filho.formas["peso_geral"] >= 0.3 - 0.09 and filho.formas["peso_geral"] <= 0.5 + 0.09 and filho.formas["corpo_musculo"] > 0.0,
					"%s: o filho herda o peso e os músculos dos pais: %s" % [base.id, filho.formas])
				_ok(filho.altura >= 1.0 - 0.021 and filho.altura <= 1.04 + 0.021, "%s: a altura do filho fica entre as dos pais: %s" % [base.id, filho.altura])
			if combinacao == ["jovem", "jovem"]:
				_ok(contagem["jovem"] == 60, "%s: filho de jovens é jovem: %s" % [base.id, contagem])
			if combinacao == ["velho", "velho"] or combinacao == ["", ""]:
				_ok(contagem["jovem"] > 5 and contagem[""] > 5, "%s: filhos de %s: jovens e adultos: %s" % [base.id, combinacao, contagem])
		# Sem formas nos pais, nada é inventado; pais sem altura própria dão filho sem altura própria.
		var p1 := Sorteador.sortear(_vazia(base, 6), 1, catalogo, null, null, false)
		var p2 := Sorteador.sortear(_vazia(base, 6), 2, catalogo, null, null, false)
		var f := Familia.gerar(_vazia(base), [p1, p2], 3, catalogo, bases)
		_ok(f.formas.is_empty() and f.altura == 1.0, "%s: pais sem corpo próprio, filho sem corpo inventado" % base.id)
		# Trava de idade e de altura do filho, e criança.
		var vazia := _vazia(base)
		vazia.idade = "velho"
		vazia.travar("idade", true)
		var pais_velhos: Array = [p1, p2]
		_ok(Familia.gerar(vazia, pais_velhos, 3, catalogo, bases).idade == "velho", "%s: a idade travada do filho fica" % base.id)
		var vazia_crianca := _vazia(base)
		vazia_crianca.idade = "crianca"
		var pai_forte := _com_formas(base, {"peso_geral": 0.4})
		pai_forte.altura = 1.05
		var filho_crianca := Familia.gerar(vazia_crianca, [pai_forte, pai_forte], 3, catalogo, bases)
		_ok(filho_crianca.formas.is_empty() and filho_crianca.altura == 1.0 and filho_crianca.idade == "crianca", "%s: filho criança não herda formas, altura nem idade de adulto" % base.id)
		var s := Familia.gerar(_vazia(base, 5), [pai_forte, pai_forte], 3, catalogo, bases)
		_ok(s.idade.is_empty() and s.altura == 1.0, "%s: família do catálogo 5 não ganha idade nem altura" % base.id)

	# Lote.
	if _com_modelos(bases[0]) == null:
		blocos += 1
		return
	var lote := Lote.new()
	var velhos := lote.gerar({"quantidade": 12, "semente": 5, "idade": "velho"})
	_ok(velhos.size() == 12 and velhos.all(func(r: ReceitaNpc) -> bool: return r.idade == "velho" and r.travado("idade")), "lote só de velhos")
	var adultos := lote.gerar({"quantidade": 8, "semente": 5, "idade": "adulto"})
	_ok(adultos.size() == 8 and adultos.all(func(r: ReceitaNpc) -> bool: return r.idade.is_empty()), "lote só de adultos")
	var mistos := lote.gerar({"quantidade": 40, "semente": 6})
	var idades_do_lote := {}
	for r: ReceitaNpc in mistos:
		idades_do_lote[r.idade] = true
	_ok(mistos.size() == 40 and idades_do_lote.size() == 3 and mistos.all(func(r: ReceitaNpc) -> bool: return not r.formas.is_empty()),
		"lote sem idade: três idades e cada um com o seu corpo: %s" % [idades_do_lote.keys()])
	var antigos := lote.gerar({"quantidade": 10, "semente": 6, "catalogo": 5})
	_ok(antigos.size() == 10 and antigos.all(func(r: ReceitaNpc) -> bool: return r.formas.is_empty() and r.idade.is_empty() and r.altura == 1.0),
		"lote do catálogo 5 sai sem corpo novo")
	var modelo := _com_formas(bases[0], {"corpo_musculo": 0.55})
	modelo.altura = 1.02
	modelo.travar("forma:corpo_musculo", true)
	modelo.travar("altura", true)
	var mantidos := lote.gerar({"quantidade": 10, "semente": 7, "modelo": modelo, "sexo": "f"})
	_ok(mantidos.size() == 10 and mantidos.all(func(r: ReceitaNpc) -> bool: return r.formas.get("corpo_musculo") == 0.55 and r.altura == 1.02)
		and mantidos.any(func(r: ReceitaNpc) -> bool: return r.formas.get("peso_geral", 0.0) != mantidos[0].formas.get("peso_geral", 0.0)),
		"o lote mantém a forma e a altura travadas, e o resto varia")
	var criancas := lote.gerar({"quantidade": 3, "semente": 7, "idade": "crianca"})
	_ok(criancas.all(func(r: ReceitaNpc) -> bool: return r.e_crianca() and r.formas.is_empty() and r.altura == 1.0), "lote de criança sem corpo de adulto")
	blocos += 1


# ---------------------------------------------------------------------------------------------------------------------
## Montado de verdade: escala com o pé no chão, o salto junto, o corpo de cada idade, o emblema no lugar do corpo.
func _testar_montagem(bases: Array[PerfilDeBase]) -> void:
	for base: PerfilDeBase in bases:
		var catalogo := _com_modelos(base)
		if catalogo == null:
			continue
		var montador := Montador.new(catalogo)
		var r := _vazia(base)
		for par: Array in [["cabelo", "05"], ["cima", "05"], ["baixo", "02"], ["calcado", "03"]]:
			r.vestir(par[0], Apoio.peca(base, par[0], par[1]), base)
		Apoio.vestir_o_que_falta(r, base)
		r.cores = {"cabelo": Color("3d2a22"), "roupa": Color("cf8378")}
		var normal := montador.montar(r)
		_ok(normal.scale == Vector3.ONE and not montador.muda(r, _copia(r)), "%s: sem altura, escala 1 e nada a montar de novo" % base.id)
		var chao := _pe(normal)
		# Altura: só escala; pé no chão; salto junto.
		var alta := _copia(r)
		alta.altura = 1.08
		_ok(not montador.muda(r, alta), "%s: só a altura não pede montar de novo" % base.id)
		var grande := montador.montar(alta)
		_ok(is_equal_approx(grande.scale.y, 1.08) and is_equal_approx(grande.get_meta(&"escala"), 1.08), "%s: escala da altura" % base.id)
		_ok(absf(_pe(grande) - chao * 1.08) < 0.0006, "%s: o pé continua no chão e o salto cresce junto (%.4f e %.4f)" % [base.id, _pe(grande), chao * 1.08])
		_ok(absf(_topo(grande) / _topo(normal) - 1.08) < 0.002, "%s: o personagem inteiro cresce 8%%" % base.id)
		var rapido := montador.montar(r)
		montador.ajustar_altura(rapido, alta)
		_ok(is_equal_approx(rapido.scale.y, 1.08), "%s: ajustar a altura já montado" % base.id)
		for npc: Node3D in [rapido]:
			npc.free()
		# Idade: três corpos, e voltar traz o mesmo.
		var velha := _copia(r)
		velha.idade = "velho"
		_ok(montador.muda(r, velha), "%s: trocar de idade pede montar de novo" % base.id)
		var velho_npc := montador.montar(velha)
		var jovem := _copia(r)
		jovem.idade = "jovem"
		var jovem_npc := montador.montar(jovem)
		var de_volta := montador.montar(_copia(r))
		_ok(_vertices(de_volta) == _vertices(normal) and _vertices(velho_npc) != _vertices(normal) and _vertices(jovem_npc) != _vertices(normal),
			"%s: jovem, adulto e velho são malhas diferentes, e voltar a adulto dá a mesma de antes" % base.id)
		_ok(velho_npc.scale.y < 1.0 and velho_npc.scale.y > 0.9 and jovem_npc.scale.y == 1.0, "%s: velho um pouco mais baixo" % base.id)
		_ok(_pe(velho_npc) <= chao + 0.0006 and absf(_pe(velho_npc) - chao * velho_npc.scale.y) < 0.0006, "%s: velho de pé no chão" % base.id)
		var cabelo := _cor_do_cabelo(montador, velho_npc)
		var cabelo_adulto := _cor_do_cabelo(montador, normal)
		_ok(cabelo.v > cabelo_adulto.v + 0.2, "%s: o cabelo da velha aparece claro: %s e %s" % [base.id, cabelo, cabelo_adulto])
		_ok(montador.avisos.is_empty(), "%s: montou sem aviso: %s" % [base.id, montador.avisos])
		# Repintar um NPC velho mantém o grisalho.
		montador.repintar(velho_npc, velha)
		_ok(_cor_do_cabelo(montador, velho_npc).is_equal_approx(cabelo), "%s: repintar mantém o grisalho" % base.id)
		# Emblema acompanha o corpo: o centro dele anda com o peito.
		var com_emblema := _copia(r)
		com_emblema.pecas.erase("cima")
		com_emblema.vestir("vestido", "vestido_%s51" % base.sexo, base)
		com_emblema.emblema = {"desenho": "lua", "lugar": "peito"}
		var reto := montador.montar(com_emblema)
		var com_peito := _copia(com_emblema)
		com_peito.formas = {"peso_geral": 1.0, "corpo_busto": 1.0}
		var largo := montador.montar(com_peito)
		var e1 := reto.find_child("Emblema", true, false) as MeshInstance3D
		var e2 := largo.find_child("Emblema", true, false) as MeshInstance3D
		_ok(e1 != null and e2 != null, "%s: emblema nos dois" % base.id)
		if e1 != null and e2 != null:
			var c1 := e1.mesh.get_aabb().get_center()
			var c2 := e2.mesh.get_aabb().get_center()
			_ok(c1.distance_to(c2) > 0.004, "%s: o emblema acompanha o corpo que mudou (andou %.3f m)" % [base.id, c1.distance_to(c2)])
			_ok(e2.mesh.get_aabb().size.x > 0.02 and e2.mesh.get_aabb().size.y > 0.02, "%s: e continua inteiro" % base.id)
		for npc: Node3D in [normal, grande, velho_npc, jovem_npc, de_volta, reto, largo]:
			npc.free()
	blocos += 1


func _copia(r: ReceitaNpc) -> ReceitaNpc:
	return ReceitaNpc.de_dicionario(r.para_dicionario())


## O ponto mais baixo de qualquer malha, em metros do chão (a raiz já escalada), sem contar o salto do esqueleto: o
## chão é y = 0 e o pé fica no salto.
func _pe(npc: Node3D) -> float:
	var menor := INF
	for no: MeshInstance3D in npc.find_children("*", "MeshInstance3D", true, false):
		if str(no.name).begins_with("Item_") or no.mesh == null:
			continue
		var esqueleto := no.get_parent() as Node3D
		var salto := esqueleto.position.y if esqueleto != null else 0.0
		menor = minf(menor, (no.get_aabb().position.y + salto) * npc.scale.y)
	return menor


func _topo(npc: Node3D) -> float:
	var maior := -INF
	for no: MeshInstance3D in npc.find_children("*", "MeshInstance3D", true, false):
		if str(no.name).begins_with("Item_") or no.mesh == null:
			continue
		var esqueleto := no.get_parent() as Node3D
		var salto := esqueleto.position.y if esqueleto != null else 0.0
		maior = maxf(maior, (no.get_aabb().end.y + salto) * npc.scale.y)
	return maior


func _vertices(npc: Node3D) -> int:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_MD5)
	for no: MeshInstance3D in npc.find_children("*", "MeshInstance3D", true, false):
		if str(no.name).begins_with("Item_") or no.mesh == null:
			continue
		for s: int in no.mesh.get_surface_count():
			h.update((no.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array).to_byte_array())
	return h.finish().decode_u32(0)


func _cor_do_cabelo(montador: Montador, npc: Node3D) -> Color:
	for no: MeshInstance3D in npc.find_children("*", "MeshInstance3D", true, false):
		if no.mesh == null:
			continue
		for s: int in no.mesh.get_surface_count():
			var m := no.get_surface_override_material(s) as ShaderMaterial
			var original := no.mesh.surface_get_material(s) as ShaderMaterial
			if m != null and original != null and montador.catalogo.perfil.alvo_do_material(original.resource_name) == "cabelo":
				return m.get_shader_parameter(&"_Color")
	return Color.BLACK


# ---------------------------------------------------------------------------------------------------------------------
## A aba Corpo na tela: os sliders da base, o que cada controle faz, o Ctrl+Z (arrastar é um passo), as travas, o zero
## e a montagem com calma enquanto se arrasta.
func _testar_aba(bases: Array[PerfilDeBase]) -> void:
	if _raiz == null or bases.any(func(p: PerfilDeBase) -> bool: return _com_modelos(p) == null):
		blocos += 1
		return
	var pasta := OS.get_temp_dir().path_join("fabrica_painel_corpo_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(pasta)
	var painel := Painel.new()
	painel.arquivo_historico = pasta.path_join("historico.json")
	painel.arquivo_favoritos = pasta.path_join("favoritos.json")
	var desfazer: Variant = load("res://testes/testar.gd").DesfazerFalso.new()
	painel.undo = desfazer
	_raiz.add_child(painel)
	painel.ao_abrir()
	var corpo := painel.corpo
	var base: PerfilDeBase = painel._perfil
	var perfil_de_formas := base.formas.keys() + base.conjuntos.keys() + ["altura"]
	_ok(Array(corpo.ids()) == perfil_de_formas or corpo.ids().size() == perfil_de_formas.size(), "um controle para cada forma, o peso e a altura: %d" % corpo.ids().size())
	for id: String in corpo.ids():
		var linha := corpo.linha(id)
		var slider: HSlider = linha["slider"]
		_ok(not slider.scrollable and slider.step == 0.01, "%s: a roda do mouse não mexe no corpo" % id)
		if id != "altura":
			var dados: Dictionary = base.conjuntos[id] if base.conjuntos.has(id) else base.formas[id]
			_ok(slider.min_value == (base.limites_do_conjunto(id) if base.conjuntos.has(id) else base.limites_da_forma(id)).x
				and not str(dados["menos"]).is_empty(), "%s: limites e textos das pontas vêm da base" % id)
	var idade: OptionButton = corpo._idade
	_ok(idade.item_count == 3 and idade.get_item_text(0) == "Jovem" and idade.get_item_text(2) == ("Velha" if base.sexo == "f" else "Velho"),
		"idades na lista: %s" % idade.get_item_text(2))

	# Um valor no slider: a receita muda e o NPC é montado de novo.
	var antes := painel.previa.personagem()
	var passos: int = desfazer.historico.size()
	var slider: HSlider = corpo.linha("corpo_musculo")["slider"]
	slider.value = 0.4
	_ok(is_equal_approx(painel.receita.formas.get("corpo_musculo", 0.0), 0.4) and painel.previa.personagem() != antes, "slider muda a receita e remonta")
	_ok(desfazer.historico.size() == passos + 1, "uma mudança é um passo do Ctrl+Z")
	var numero: SpinBox = corpo.linha("corpo_musculo")["numero"]
	_ok(is_equal_approx(numero.value, 0.4), "o número acompanha o slider")
	numero.value = 0.25
	_ok(is_equal_approx(painel.receita.formas["corpo_musculo"], 0.25) and is_equal_approx(slider.value, 0.25), "digitar o número muda a forma e o slider")
	desfazer.desfazer()
	_ok(is_equal_approx(painel.receita.formas["corpo_musculo"], 0.4) and is_equal_approx(slider.value, 0.4) and is_equal_approx(numero.value, 0.4),
		"Ctrl+Z volta o valor e os controles")
	desfazer.desfazer()
	_ok(painel.receita.formas.is_empty() and is_zero_approx(slider.value), "Ctrl+Z de novo volta ao zero, e a receita fica limpa")
	desfazer.refazer()
	desfazer.refazer()

	# Arrastar: muitos valores, um passo só; a montagem não acompanha cada valor.
	painel.zerar_formas()
	passos = desfazer.historico.size()
	var montagens := {"n": 0, "ultimo": painel.previa.personagem()}
	slider = corpo.linha("corpo_peso")["slider"]
	slider.drag_started.emit()
	_ok(painel._arrastando_forma and corpo.esta_arrastando(), "o painel sabe que está arrastando")
	var t0 := Time.get_ticks_msec()
	for i: int in 40:
		slider.value = -0.5 + i * 0.02
		if painel.previa.personagem() != montagens["ultimo"]:
			montagens["n"] += 1
			montagens["ultimo"] = painel.previa.personagem()
	var gasto := Time.get_ticks_msec() - t0
	_ok(desfazer.historico.size() == passos + 1, "arrastar 40 valores é um passo só do Ctrl+Z (%d)" % (desfazer.historico.size() - passos))
	_ok(montagens["n"] < 20 and montagens["n"] >= 1, "montou %d vezes para 40 valores, em %d ms" % [montagens["n"], gasto])
	_ok(painel._montagem_pendente or montagens["n"] > 0, "o que ficou esperando monta ao soltar")
	slider.drag_ended.emit(true)
	_ok(not painel._arrastando_forma and not painel._montagem_pendente, "soltar monta o último valor")
	_ok(is_equal_approx(painel.receita.formas["corpo_peso"], 0.28), "a receita guarda o último valor da arrastada: %s" % painel.receita.formas.get("corpo_peso"))
	var montado := painel.previa.personagem()
	_ok(montado != null, "personagem na tela depois de soltar")
	desfazer.desfazer()
	_ok(not painel.receita.formas.has("corpo_peso") and is_zero_approx(slider.value), "um Ctrl+Z desfaz a arrastada inteira")
	desfazer.refazer()
	# Dois arrastos do mesmo slider são dois passos.
	passos = desfazer.historico.size()
	for vez: int in 2:
		slider.drag_started.emit()
		slider.value = 0.1 + vez * 0.2
		slider.value = 0.15 + vez * 0.2
		slider.drag_ended.emit(true)
	_ok(desfazer.historico.size() == passos + 2, "duas arrastadas do mesmo slider são dois passos")

	# Peso: mexe nas formas certas sem tocar nas finas.
	painel.zerar_formas()
	var fino: HSlider = corpo.linha("corpo_barriga")["slider"]
	fino.value = 0.2
	var peso: HSlider = corpo.linha("peso_geral")["slider"]
	peso.value = 0.5
	_ok(is_equal_approx(painel.receita.formas["corpo_barriga"], 0.2) and is_equal_approx(painel.receita.formas["peso_geral"], 0.5)
		and painel.receita.formas.size() == 2, "o peso é um valor só na receita e deixa a barriga fina como estava: %s" % [painel.receita.formas])
	var efetivo := Formas.valores_de(painel.receita, base)
	_ok(efetivo["corpo_barriga"] > 0.2 and efetivo.has("corpo_peso") and efetivo.has("rosto_fino"), "e o corpo montado tem o peso somado nas formas certas: %s" % [efetivo])

	# Trava e zero.
	var trava: Button = corpo.linha("corpo_barriga")["trava"]
	trava.button_pressed = true
	_ok(painel.receita.travado("forma:corpo_barriga"), "o cadeado trava a forma")
	painel.sortear_com(31)
	_ok(is_equal_approx(painel.receita.formas["corpo_barriga"], 0.2) and not is_equal_approx(painel.receita.formas.get("rosto_nariz", 0.0), 0.0), "sortear mantém a forma travada e varia as outras")
	desfazer.desfazer()
	_ok(is_equal_approx(painel.receita.formas["corpo_barriga"], 0.2) and painel.receita.semente != 31, "Ctrl+Z do sorteio")
	var um_zero: Button = corpo.linha("corpo_barriga")["zerar"]
	um_zero.pressed.emit()
	_ok(not painel.receita.formas.has("corpo_barriga") and painel.receita.formas.has("peso_geral"), "o zero de uma forma só mexe nela")
	desfazer.desfazer()
	_ok(painel.receita.formas.has("corpo_barriga"), "e dá para desfazer")
	corpo._zerar_tudo.pressed.emit()
	_ok(painel.receita.formas.is_empty() and painel.receita.altura == 1.0 and corpo._zerar_tudo.disabled, "voltar tudo ao zero")
	desfazer.desfazer()
	_ok(not painel.receita.formas.is_empty(), "e dá para desfazer o zero de tudo")
	painel.receita.formas["forma_do_futuro"] = 0.3
	painel.zerar_formas()
	_ok(painel.receita.formas == {"forma_do_futuro": 0.3}, "zero de tudo guarda a forma que a base não conhece")

	# Altura.
	var alt: HSlider = corpo.linha("altura")["slider"]
	alt.value = 1.06
	_ok(is_equal_approx(painel.receita.altura, 1.06) and is_equal_approx(painel.previa.personagem().scale.y, 1.06), "a altura escala o NPC sem montar de novo")
	corpo.linha("altura")["zerar"].pressed.emit()
	_ok(painel.receita.altura == 1.0 and painel.previa.personagem().scale.y == 1.0, "o zero da altura é 1")
	desfazer.desfazer()
	_ok(is_equal_approx(painel.receita.altura, 1.06) and is_equal_approx(alt.value, 1.06), "Ctrl+Z da altura")
	corpo.linha("altura")["trava"].button_pressed = true
	_ok(painel.receita.travado("altura"), "cadeado da altura")

	# Idade: a mesma pessoa em outra idade, e volta igual.
	var pessoa := painel.receita.para_dicionario()
	var p0 := painel.previa.personagem()
	idade.select(2)
	idade.item_selected.emit(2)
	_ok(painel.receita.idade == "velho" and painel.previa.personagem() != p0, "escolher Velho muda a receita e remonta")
	_ok(painel.receita.pecas == pessoa["pecas"] and painel.receita.cores.size() == (pessoa["cores"] as Dictionary).size()
		and painel.receita.formas == (pessoa["formas"] as Dictionary), "a pessoa é a mesma: peças, cores e formas ficam")
	_ok(painel.previa.personagem().scale.y < 1.06, "velho é mais baixo")
	idade.select(0)
	idade.item_selected.emit(0)
	_ok(painel.receita.idade == "jovem", "Jovem")
	idade.select(1)
	idade.item_selected.emit(1)
	var de_volta := painel.receita.para_dicionario()
	_ok(de_volta == pessoa, "voltar a Adulto traz a receita exatamente igual")
	desfazer.desfazer()
	_ok(painel.receita.idade == "jovem", "Ctrl+Z da idade")
	corpo._trava_idade.button_pressed = true
	_ok(painel.receita.travado("idade"), "cadeado da idade")
	painel.sortear_com(40)
	_ok(painel.receita.idade == "jovem", "sortear mantém a idade travada")

	# Criança: nada de formas, altura nem idade de adulto.
	painel.receita.formas.clear()
	painel.receita.altura = 1.0
	painel.receita.idade = "crianca"
	painel._atualizar_controles()
	_ok(corpo._aviso.visible and not slider.editable and corpo._idade.disabled, "com criança os controles de adulto ficam desligados")
	painel.mudar_forma("corpo_peso", 0.5)
	painel.mudar_altura(1.05)
	painel.mudar_idade("velho")
	_ok(painel.receita.formas.is_empty() and painel.receita.altura == 1.0 and painel.receita.e_crianca(), "criança não recebe forma, altura nem idade de adulto")

	painel.free()
	DirAccess.remove_absolute(pasta.path_join("historico.json"))
	DirAccess.remove_absolute(pasta.path_join("favoritos.json"))
	DirAccess.remove_absolute(pasta)
	blocos += 1
