extends RefCounted
## Testes da A19: expressões, piscar, olhar, poses de repouso, sorteio de pose e expressão pelas etiquetas, sementes
## antigas iguais, o arquivo de execução sozinho e o custo por NPC.
## Chamado pelo testar.gd, ou sozinho por testar_expressao.gd.

const Apoio := preload("res://testes/apoio.gd")
const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const PerfilDeBase := preload("res://addons/fabrica_personagens/nucleo/perfil_de_base.gd")
const CatalogoPecas := preload("res://addons/fabrica_personagens/nucleo/catalogo_pecas.gd")
const CarregadorModelo := preload("res://addons/fabrica_personagens/nucleo/carregador_modelo.gd")
const ReceitaNpc := preload("res://addons/fabrica_personagens/nucleo/receita_npc.gd")
const Montador := preload("res://addons/fabrica_personagens/nucleo/montador.gd")
const Sorteador := preload("res://addons/fabrica_personagens/nucleo/sorteador.gd")
const Infancia := preload("res://addons/fabrica_personagens/nucleo/infancia.gd")
const TravaCrianca := preload("res://addons/fabrica_personagens/nucleo/trava_crianca.gd")
const Dna := preload("res://addons/fabrica_personagens/nucleo/dna.gd")
const Poses := preload("res://addons/fabrica_personagens/nucleo/poses.gd")
const Expressoes := preload("res://addons/fabrica_personagens/nucleo/expressoes.gd")
const Postura := preload("res://addons/fabrica_personagens/nucleo/postura.gd")
const RostoVivo := preload("res://addons/fabrica_personagens/execucao/rosto_vivo.gd")
const ValoresModulos := preload("res://addons/fabrica_personagens/nucleo/valores_modulos.gd")
const Painel := preload("res://addons/fabrica_personagens/painel/painel_personagens.gd")
const Resumo := preload("res://testes/resumo_antigo.gd")

const BLOCOS := 7
## O que o sorteio e as famílias davam no catálogo 7, tirado do código de antes da A19. Se isto mudar, o NPC salvo só
## com a semente vira outro: não troque o número, ache o que mudou.
const SORTEIO_DO_7 := "2000 76778e0546eb5fbefa0d883160e82ec8"
const FAMILIA_DO_7 := "60 39f2dc0cd6916bf1024b624ee4f14d2d"
const POSES_DO_PLUGIN: Array[String] = ["natural", "firme", "altivo", "timido", "cansado", "relaxado", "recatado"]
const EXPRESSOES_DO_PLUGIN: Array[String] = ["neutro", "feliz", "triste", "cansado", "assustado", "chorando", "rindo", "bravo"]

var total := 0
var falhas := 0
var blocos := 0
var custo_por_npc: Dictionary = {}
var _catalogos: Dictionary[String, CatalogoPecas] = {}
var _raiz: Node


func _init(raiz: Node = null) -> void:
	_raiz = raiz


func rodar(bases: Array[PerfilDeBase]) -> void:
	_testar_dados(bases)
	_testar_receita(bases)
	_testar_sorteio(bases)
	await Apoio.com_os_bonecos(_testar_sementes_antigas)
	_testar_poses(bases)
	_testar_rosto_vivo(bases)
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


func _vazia(base: PerfilDeBase, versao: int = 8) -> ReceitaNpc:
	var r := ReceitaNpc.new()
	r.usar_base(base)
	r.catalogo = versao
	return r


func _copia(r: ReceitaNpc) -> ReceitaNpc:
	return ReceitaNpc.de_dicionario(r.para_dicionario())


## As expressões que valem no rosto deste NPC: as do plugin ou, na base própria, as dela.
func _da_base(npc: Node3D, base: PerfilDeBase) -> Dictionary:
	return _expressoes().para_o_rosto() if base.rosto.is_empty() else _expressoes().para_a_base(base.rosto, Expressoes.formas_do_modelo(npc, base.rosto))


## A forma que mais mexe no rosto feliz, e o quanto.
func _do_feliz(expressoes: Dictionary) -> Array:
	var formas: Dictionary = expressoes["feliz"]["formas"]
	var maior: String = formas.keys().reduce(func(a: String, b: String) -> String: return a if formas[a] >= formas[b] else b)
	return [maior, float(formas[maior])]


func _valor(rosto: MeshInstance3D, forma: String) -> float:
	return rosto.get_blend_shape_value(rosto.find_blend_shape_by_name(forma))


func _poses() -> Poses:
	return Poses.do_projeto() as Poses


func _expressoes() -> Expressoes:
	return Expressoes.do_projeto() as Expressoes


# ---------------------------------------------------------------------------------------------------------------------
## Os arquivos de dados: as poses e as expressões do plugin, com nome, dica, peso e só formas e ossos que existem.
func _testar_dados(bases: Array[PerfilDeBase]) -> void:
	var poses := _poses()
	var expressoes := _expressoes()
	_ok(poses.erros.is_empty(), "poses lidas sem erro: %s" % ", ".join(poses.erros))
	_ok(expressoes.erros.is_empty(), "expressões lidas sem erro: %s" % ", ".join(expressoes.erros))
	for id: String in POSES_DO_PLUGIN:
		_ok(poses.conhece(id), "o plugin traz a pose %s" % id)
	for id: String in EXPRESSOES_DO_PLUGIN:
		_ok(expressoes.conhece(id), "o plugin traz a expressão %s" % id)
	var base := bases[0]
	for p: Dictionary in poses.lista():
		var id := str(p["id"])
		_ok(not poses.nome_de(id, "f").is_empty() and not str(p.get("dica", "")).is_empty(), "pose %s tem nome e dica" % id)
		_ok(float(p.get("peso", 1.0)) >= 0.0 and p.get("ossos", {}) is Dictionary and not p["ossos"].is_empty(), "pose %s: peso e ossos" % id)
		for osso: String in p.get("ossos", {}):
			var nome := osso.trim_prefix("*").trim_prefix("Left").trim_prefix("Right")
			_ok(Poses.OSSOS_DA_POSE.has(nome), "pose %s: o osso %s é um dos que a pose volta ao repouso" % [id, osso])
			var graus: Array = p["ossos"][osso]
			_ok(graus.size() == 3 and graus.all(func(g: Variant) -> bool: return (g is int or g is float) and absf(float(g)) <= 120.0),
				"pose %s: %s são 3 ângulos de no máximo 120 graus" % [id, osso])
	_ok(poses.lista(true).size() < poses.lista(false).size() and not poses.serve_a_crianca("firme") and poses.serve_a_crianca("natural"),
		"criança não usa as poses de peito aberto, e usa as comuns")
	for e: Dictionary in expressoes.lista():
		var id := str(e["id"])
		_ok(not expressoes.nome_de(id, "m").is_empty() and not str(e.get("dica", "")).is_empty(), "expressão %s tem nome e dica" % id)
		for forma: String in e.get("formas", {}):
			_ok(forma.begins_with("Fcl_") and float(e["formas"][forma]) >= 0.0 and float(e["formas"][forma]) <= 1.0, "%s: %s de 0 a 1" % [id, forma])
	_ok(expressoes.achar("neutro")["formas"].is_empty(), "neutro não mexe em forma nenhuma")
	_ok(float(expressoes.achar("chorando").get("lagrima", 0.0)) > 0.0 and float(expressoes.achar("chorando").get("peso", 1.0)) == 0.0,
		"chorando tem lágrima e não sai no sorteio")
	_ok(expressoes.lista(true).size() == 8 and expressoes.lista()[0]["id"] == "neutro", "criança usa as 8 expressões; neutro é a primeira")
	# O rosto de cada base tem todas as formas que as expressões pedem.
	for b: PerfilDeBase in bases:
		var catalogo := _com_modelos(b)
		if catalogo == null:
			continue
		var r := _vazia(b)
		r.vestir("cabelo", Apoio.peca(b, "cabelo", "05"), b)
		var npc := Montador.new(catalogo).montar(r)
		var nomes := Expressoes.formas_do_modelo(npc)
		_ok(nomes.size() >= 20 if b.entrega else nomes.size() == 57, "%s: o rosto tem todas as formas (tem %d)" % [b.id, nomes.size()])
		var desta := Expressoes.new([])
		desta.expressoes.assign(_da_base(npc, b))
		_ok(desta.expressoes.size() == 8, "%s: as 8 expressões servem no rosto" % b.id)
		for id: String in desta.expressoes:
			_ok(desta.conferir(id, nomes).is_empty(), "%s: %s" % [b.id, desta.conferir(id, nomes)])
		npc.free()
	# Expressão nova é só dado: um arquivo com 3 linhas, sem código.
	var pasta := "user://a19_expressoes"
	DirAccess.make_dir_recursive_absolute(pasta)
	var arq := FileAccess.open(pasta.path_join("meu.expressoes.json"), FileAccess.WRITE)
	arq.store_string('{"expressoes": [{"id": "soneca", "nome": "Soneca", "formas": {"Fcl_EYE_Close": 0.8}}, {"id": "feliz", "nome": "Alegre", "formas": {"Fcl_ALL_Fun": 0.4}}]}')
	arq.close()
	var nova := Expressoes.new([Configuracao.PASTA_EXPRESSOES_DO_PLUGIN, pasta])
	_ok(nova.conhece("soneca") and nova.nome_de("feliz", "m") == "Alegre" and nova.conhece("bravo"),
		"expressão do projeto: o id novo entra, o repetido vale o do projeto, as do plugin ficam")
	DirAccess.remove_absolute(pasta.path_join("meu.expressoes.json"))
	DirAccess.remove_absolute(pasta)
	blocos += 1


# ---------------------------------------------------------------------------------------------------------------------
## Pose, expressão e força na receita: gravar, ler, DNA, receita antiga e a trava de criança.
func _testar_receita(bases: Array[PerfilDeBase]) -> void:
	var base := bases[0]
	var r := _vazia(base)
	_ok(r.pose.is_empty() and r.expressao.is_empty() and r.expressao_forca == 1.0, "receita nova: sem pose e sem expressão")
	var d := r.para_dicionario()
	_ok(not d.has("pose") and not d.has("expressao") and not d.has("expressao_forca"), "sem pose e expressão, o arquivo não ganha campo novo")
	r.pose = "firme"
	r.expressao = "feliz"
	r.expressao_forca = 0.5
	var lida := _copia(r)
	_ok(lida.pose == "firme" and lida.expressao == "feliz" and lida.expressao_forca == 0.5 and lida.avisos.is_empty(), "pose e expressão fazem a volta no arquivo")
	_ok(JSON.stringify(lida.para_dicionario()) == JSON.stringify(r.para_dicionario()), "a volta dá o mesmo arquivo")
	var estranha := ReceitaNpc.de_dicionario({"pose": "tango", "expressao": "careta", "expressao_forca": 4})
	_ok(estranha.pose == "tango" and estranha.expressao == "careta" and estranha.expressao_forca == 1.0 and estranha.desconhecidos.is_empty(),
		"id que ninguém conhece fica anotado (o plugin usa a natural e o neutro) e a força passa de 1 vira 1")
	_ok(_poses().id_de(estranha) == "natural" and _poses().id_de(r) == "firme", "pose desconhecida cai na natural")
	var ruim := ReceitaNpc.de_dicionario({"expressao_forca": "muita"})
	_ok(not ruim.avisos.is_empty() and ruim.expressao_forca == 1.0, "força que não é número dá aviso")
	# DNA leva pose e expressão.
	var dna := Dna.decodificar(Dna.codificar(r, bases), bases)
	var volta: ReceitaNpc = dna["receita"] if dna.has("receita") else null
	_ok(volta != null and volta.pose == "firme" and volta.expressao == "feliz" and volta.expressao_forca == 0.5, "o DNA leva pose, expressão e força")
	# Criança: nada de pose de peito aberto, e as comuns ficam (precisa do corpo infantil: o catálogo com modelos).
	var com_modelos := _com_modelos(base)
	if com_modelos != null:
		var catalogo := com_modelos
		var adulta := Sorteador.sortear(_vazia(base), 11, catalogo)
		adulta.pose = "firme"
		adulta.expressao = "bravo"
		var crianca := Infancia.virar_crianca(adulta, catalogo)
		_ok(crianca.e_crianca() and crianca.pose.is_empty() and crianca.guardado.get("adulto", {}).get("pose", "") == "firme",
			"criança não fica com a pose firme; ela vai para o guardado do adulto")
		var volta_adulta := Infancia.virar_adulto(crianca, catalogo)
		_ok(volta_adulta.pose == "firme", "ao crescer, a pose volta")
		var comum := _copia(adulta)
		comum.pose = "timido"
		comum.expressao = "feliz"
		var filha := Infancia.virar_crianca(comum, catalogo)
		_ok(filha.pose.is_empty() and filha.guardado["adulto"]["pose"] == "timido" and filha.expressao == "feliz",
			"a pose é de cada idade (a criança começa na natural e a do adulto fica guardada); a expressão comum fica")
		filha.pose = "timido"
		_ok(Infancia.virar_adulto(Infancia.virar_crianca(Infancia.virar_adulto(filha, catalogo), catalogo), catalogo).pose == "timido" and TravaCrianca.serve_a_pose(filha.pose),
			"pose comum de criança é aceita na trava")
	_ok(TravaCrianca.serve_a_pose("timido") and not TravaCrianca.serve_a_pose("altivo") and TravaCrianca.serve_a_expressao("rindo"), "a trava sabe quais servem")
	blocos += 1


# ---------------------------------------------------------------------------------------------------------------------
## O sorteio sugere pose e expressão só no catálogo 8, pesado pelas etiquetas, sem forçar, sem mexer em mais nada.
func _testar_sorteio(bases: Array[PerfilDeBase]) -> void:
	_ok(Postura.CATALOGO_DESDE == 8, "pose e expressão entram no catálogo 8")
	for base: PerfilDeBase in bases:
		var catalogo := _catalogo(base)
		var conta_pose: Dictionary = {}
		var conta_exp: Dictionary = {}
		var outros := 0
		for semente: int in 300:
			var antes := Sorteador.sortear(_vazia(base, 7), semente, catalogo)
			var agora := Sorteador.sortear(_vazia(base, 8), semente, catalogo)
			_ok(antes.pose.is_empty() and antes.expressao.is_empty(), "%s: catálogo 7 não ganha pose nem expressão" % base.id)
			_ok(_poses().conhece(agora.pose) and _expressoes().conhece(agora.expressao), "%s: o sorteio de %d dá pose e expressão que existem" % [base.id, semente])
			conta_pose[agora.pose] = int(conta_pose.get(agora.pose, 0)) + 1
			conta_exp[agora.expressao] = int(conta_exp.get(agora.expressao, 0)) + 1
			# O resto do NPC (peças, cores, formas) é o mesmo do catálogo 7.
			var a := antes.para_dicionario()
			var b := agora.para_dicionario()
			for chave: String in ["pose", "expressao", "expressao_forca", "catalogo"]:
				a.erase(chave)
				b.erase(chave)
			outros += 0 if JSON.stringify(a) == JSON.stringify(b) else 1
			_ok(agora.expressao != "chorando", "chorando não sai no sorteio")
			_ok((agora.expressao == "neutro" and agora.expressao_forca == 1.0) or (agora.expressao_forca >= Postura.FORCA_MINIMA and agora.expressao_forca <= 1.0),
				"%s: a força sorteada fica de %.1f a 1" % [base.id, Postura.FORCA_MINIMA])
			var de_novo := Sorteador.sortear(_vazia(base, 8), semente, catalogo)
			_ok(de_novo.pose == agora.pose and de_novo.expressao == agora.expressao and de_novo.expressao_forca == agora.expressao_forca, "mesma semente, mesma pose e expressão")
		_ok(outros == 0, "%s: pose e expressão não mudam mais nada do sorteio (%d diferentes)" % [base.id, outros])
		_ok(int(conta_pose.get("natural", 0)) > 300 * 0.2 and int(conta_pose.get("natural", 0)) <= 300 * 0.6, "%s: a natural sai mais, sem ser sempre (%d)" % [base.id, int(conta_pose.get("natural", 0))])
		_ok(conta_pose.size() >= 6 and conta_exp.size() >= 6, "%s: várias poses e expressões saem (%d e %d)" % [base.id, conta_pose.size(), conta_exp.size()])
		_ok(int(conta_exp.get("neutro", 0)) > 300 * 0.3, "%s: a maioria fica neutra ou calma (%d)" % [base.id, int(conta_exp.get("neutro", 0))])
		# Etiquetas pesam sem forçar.
		var por_etiqueta: Dictionary = {}
		for etiqueta: String in ["temido", "humilde", "famoso", "desleixado"]:
			var firmes := 0
			var bravos := 0
			var timidos := 0
			var felizes := 0
			var cansados := 0
			for semente: int in 400:
				var r := _vazia(base, 8)
				r.por_etiqueta(etiqueta)
				var s := Sorteador.sortear(r, semente, catalogo)
				firmes += 1 if s.pose in ["firme", "altivo"] else 0
				timidos += 1 if s.pose in ["timido", "recatado"] else 0
				bravos += 1 if s.expressao == "bravo" else 0
				felizes += 1 if s.expressao in ["feliz", "rindo"] else 0
				cansados += 1 if s.expressao == "cansado" or s.pose in ["cansado", "relaxado"] else 0
			por_etiqueta[etiqueta] = {"firmes": firmes, "bravos": bravos, "timidos": timidos, "felizes": felizes, "cansados": cansados}
		var t: Dictionary = por_etiqueta["temido"]
		var h: Dictionary = por_etiqueta["humilde"]
		_ok(t["bravos"] > h["bravos"] * 3 and t["bravos"] > 400 * 0.2 and t["bravos"] < 400 * 0.8, "%s: o temido fica bravo mais vezes, não sempre (%d e %d)" % [base.id, t["bravos"], h["bravos"]])
		_ok(t["firmes"] > h["firmes"] * 2 and t["firmes"] < 400, "%s: o temido fica firme mais vezes (%d e %d)" % [base.id, t["firmes"], h["firmes"]])
		_ok(h["timidos"] > t["timidos"] * 3 and h["timidos"] < 400 * 0.8, "%s: o humilde fica tímido ou recatado mais vezes (%d e %d)" % [base.id, h["timidos"], t["timidos"]])
		_ok(por_etiqueta["famoso"]["felizes"] > h["felizes"] and por_etiqueta["desleixado"]["cansados"] > t["cansados"], "%s: famoso sorri mais, desleixado se larga mais" % base.id)
		# Travas.
		var travada := _vazia(base, 8)
		travada.pose = "relaxado"
		travada.expressao = "assustado"
		travada.expressao_forca = 0.7
		travada.travar(ReceitaNpc.TRAVA_DA_POSE, true)
		travada.travar(ReceitaNpc.TRAVA_DA_EXPRESSAO, true)
		var mesma := true
		for semente: int in 40:
			var s := Sorteador.sortear(travada, semente, catalogo)
			mesma = mesma and s.pose == "relaxado" and s.expressao == "assustado" and s.expressao_forca == 0.7
		_ok(mesma, "%s: pose e expressão travadas não mudam no sorteio" % base.id)
		var so_pose := _vazia(base, 8)
		so_pose.pose = "relaxado"
		so_pose.travar(ReceitaNpc.TRAVA_DA_POSE, true)
		var s1 := Sorteador.sortear(so_pose, 5, catalogo)
		var s2 := Sorteador.sortear(so_pose, 6, catalogo)
		_ok(s1.pose == "relaxado" and s2.pose == "relaxado", "%s: travar só a pose deixa a expressão sortear" % base.id)
		# Criança: só as comuns.
		var com_modelos := _com_modelos(base)
		if com_modelos != null:
			var infantil_ok := true
			var poses_de_crianca: Dictionary = {}
			for semente: int in 120:
				var c := Sorteador.sortear(Infancia.virar_crianca(_vazia(base, 8), com_modelos), semente, com_modelos)
				infantil_ok = infantil_ok and c.e_crianca() and _poses().serve_a_crianca(c.pose) and _expressoes().serve_a_crianca(c.expressao)
				poses_de_crianca[c.pose] = true
			_ok(infantil_ok and poses_de_crianca.size() >= 3, "%s: criança só sorteia pose e expressão de criança (%d poses)" % [base.id, poses_de_crianca.size()])
	blocos += 1


# ---------------------------------------------------------------------------------------------------------------------
## Receita, semente e DNA antigos dão exatamente o que davam: o que o sorteio e as famílias davam no catálogo 7.
func _testar_sementes_antigas(bases: Array[PerfilDeBase]) -> void:
	_ok(Resumo.sorteios(bases, 7) == SORTEIO_DO_7, "o sorteio do catálogo 7 é o de antes da A19: %s" % Resumo.sorteios(bases, 7))
	_ok(Resumo.familias(bases, 7) == FAMILIA_DO_7, "as famílias do catálogo 7 são as de antes da A19: %s" % Resumo.familias(bases, 7))
	for versao: int in [1, 3, 4, 5, 6]:
		var r := Sorteador.sortear(_vazia(bases[0], versao), 123, _catalogo(bases[0]))
		_ok(r.pose.is_empty() and r.expressao.is_empty() and not r.para_dicionario().has("pose"), "catálogo %d: o arquivo não ganha pose" % versao)
	# Um NPC antigo, com tudo escrito à mão, abre e volta igual.
	var antigo := ReceitaNpc.de_dicionario({"versao": 1, "base": "vroid_feminino", "semente": 5, "catalogo": 3, "pecas": {"cabelo": "cabelo_f05"}})
	_ok(not antigo.para_dicionario().has("pose") and antigo.pose.is_empty() and _poses().id_de(antigo) == "natural", "receita antiga: sem pose, vale a natural")
	blocos += 1


# ---------------------------------------------------------------------------------------------------------------------
func _osso_mais_baixo(esqueleto: Skeleton3D, de_repouso: bool) -> float:
	var menor := INF
	for nome: String in ["LeftFoot", "RightFoot", "LeftToes", "RightToes"]:
		var i := esqueleto.find_bone(nome)
		if i >= 0:
			menor = minf(menor, (esqueleto.get_bone_global_rest(i) if de_repouso else esqueleto.get_bone_global_pose(i)).origin.y)
	return menor


func _vertices(npc: Node3D) -> int:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_MD5)
	for no: MeshInstance3D in npc.find_children("*", "MeshInstance3D", true, false):
		if str(no.name).begins_with("Item_") or no.mesh == null or no.get_parent().name == "Lagrimas":
			continue
		for s: int in no.mesh.get_surface_count():
			h.update((no.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array).to_byte_array())
	return h.finish().decode_u32(0)


## As poses no modelo montado: braços para baixo, pé no chão e sem torcer, o T volta, nada atravessa o corpo.
func _testar_poses(bases: Array[PerfilDeBase]) -> void:
	for base: PerfilDeBase in bases:
		var catalogo := _com_modelos(base)
		if catalogo == null:
			continue
		var montador := Montador.new(catalogo)
		var semente := 40
		var variantes: Dictionary[String, ReceitaNpc] = {}
		var normal := Sorteador.sortear(_vazia(base, 7), semente, catalogo)
		variantes["normal"] = normal
		var gordo := _copia(normal)
		gordo.formas = {"peso_geral": 0.9}
		variantes["gordo"] = gordo
		var velho := _copia(normal)
		velho.idade = "velho"
		variantes["velho"] = velho
		var com_itens := _copia(normal)
		for par: Array in [["mao_direita", "espada"], ["mao_esquerda", "escudo"], ["acessorio_1", "bolsa_de_moedas"]]:
			ValoresModulos.escrever(com_itens.modulos, "equipamento", par[0], par[1])
		variantes["com itens"] = com_itens
		var com_arco := _copia(normal)
		for par: Array in [["mao_direita", "cajado"], ["mao_esquerda", "lanterna"]]:
			ValoresModulos.escrever(com_arco.modulos, "equipamento", par[0], par[1])
		variantes["com cajado"] = com_arco
		variantes["crianca"] = Infancia.virar_crianca(_copia(normal), catalogo)
		for nome: String in variantes:
			var r := variantes[nome]
			var npc := montador.montar(r)
			# Os ossos só se atualizam com o personagem na árvore.
			_raiz.add_child(npc)
			var antes := _vertices(npc)
			var esqueleto := npc.find_child(base.nome_esqueleto, true, false) as Skeleton3D
			var repouso := _osso_mais_baixo(esqueleto, true)
			var mao_t := esqueleto.get_bone_global_pose(esqueleto.find_bone("LeftHand")).origin.y
			for p: Dictionary in _poses().lista(r.e_crianca()):
				var id := str(p["id"])
				var feito := _poses().aplicar(npc, r, base, montador.itens, id)
				var rotulo := "%s %s %s" % [base.id, nome, id]
				_ok(feito.get("pose") == id and npc.get_meta(&"pose") == id, "%s: a pose ficou" % rotulo)
				var mao := esqueleto.get_bone_global_pose(esqueleto.find_bone("LeftHand")).origin.y
				_ok(mao < mao_t - 0.15, "%s: o braço desce (mão %.2f m abaixo)" % [rotulo, mao_t - mao])
				var pe := _osso_mais_baixo(esqueleto, false)
				_ok(absf(pe - repouso) < 0.002, "%s: o pé fica no chão (%.4f m de diferença)" % [rotulo, pe - repouso])
				for lado: String in ["Left", "Right"]:
					var pe_osso := esqueleto.get_bone_global_pose(esqueleto.find_bone(lado + "Foot"))
					var inclinacao := rad_to_deg(pe_osso.basis.y.angle_to(esqueleto.get_bone_global_rest(esqueleto.find_bone(lado + "Foot")).basis.y))
					_ok(inclinacao < 3.0, "%s: o pé %s fica reto no chão (%.1f graus)" % [rotulo, lado, inclinacao])
				var folga := Poses.folga_dos_bracos(npc, esqueleto, base)
				_ok(folga >= -Poses.TOLERANCIA - 0.0005 or float(feito.get("afastou", 0.0)) >= Poses.AFASTAR_MAXIMO - 0.01,
					"%s: o braço não entra no corpo (folga %.1f mm, afastou %.0f graus)" % [rotulo, folga * 1000.0, float(feito.get("afastou", 0.0))])
				_ok(folga >= -0.012, "%s: mesmo no pior caso, o braço entra no máximo 12 mm (%.1f mm, afastou %.0f graus)" % [rotulo, folga * 1000.0, float(feito.get("afastou", 0.0))])
				# A pose é só osso: a malha não muda.
				_ok(_vertices(npc) == antes, "%s: a pose não mexe na malha" % rotulo)
			# O T volta.
			Poses.liberar_ossos(esqueleto)
			var t_ok := true
			for i: int in esqueleto.get_bone_count():
				var osso := esqueleto.get_bone_name(i)
				for parte: String in Poses.OSSOS_DA_POSE:
					if osso == parte or osso == "Left" + parte or osso == "Right" + parte:
						t_ok = t_ok and esqueleto.get_bone_pose(i).is_equal_approx(esqueleto.get_bone_rest(i))
			_ok(t_ok, "%s %s: liberar os ossos devolve o T" % [base.id, nome])
			var mao_de_volta := esqueleto.get_bone_global_pose(esqueleto.find_bone("LeftHand")).origin.y
			_ok(absf(mao_de_volta - mao_t) < 0.001, "%s %s: a prévia em T volta ao T" % [base.id, nome])
			npc.free()
	blocos += 1


# ---------------------------------------------------------------------------------------------------------------------
func _angulo_do_osso(esqueleto: Skeleton3D, nome: String) -> float:
	var i := esqueleto.find_bone(nome)
	return rad_to_deg(esqueleto.get_bone_pose_rotation(i).angle_to(esqueleto.get_bone_rest(i).basis.get_rotation_quaternion()))


## Expressões, piscar e olhar: coexistem com as formas do rosto, respeitam os limites e cada NPC pisca em outra hora.
func _testar_rosto_vivo(bases: Array[PerfilDeBase]) -> void:
	# O arquivo do jogo é sozinho.
	var texto := ""
	for linha: String in FileAccess.get_file_as_string("res://addons/fabrica_personagens/execucao/rosto_vivo.gd").split("\n"):
		if not linha.strip_edges().begins_with("#"):
			texto += linha + "\n"
	_ok(not ("preload(" in texto) and not ("load(" in texto.replace("download(", "")) and not ("res://addons" in texto) and not ("EditorInterface" in texto)
		and not ("ReceitaNpc" in texto) and not ("Configuracao" in texto), "rosto_vivo.gd não usa nenhum outro arquivo do plugin nem do editor")
	# Malha que não é ArrayMesh (a prévia do editor põe uma ImmediateMesh no personagem) não derruba a busca do rosto.
	var falso := Node3D.new()
	var imediata := MeshInstance3D.new()
	imediata.mesh = ImmediateMesh.new()
	falso.add_child(imediata)
	_ok(RostoVivo.achar_rosto(falso) == null and RostoVivo.para(falso) == null, "modelo sem rosto do VRoid (com malha imediata): sem rosto vivo e sem erro")
	falso.free()
	var todas := RostoVivo.ler_expressoes(PackedStringArray(["res://addons/fabrica_personagens/expressoes/basicas.expressoes.json"]))
	_ok(todas.size() == 8 and todas["feliz"]["formas"].has("Fcl_ALL_Fun"), "o jogo lê o arquivo de expressões sem o plugin")
	for base: PerfilDeBase in bases:
		var catalogo := _com_modelos(base)
		if catalogo == null:
			continue
		var montador := Montador.new(catalogo)
		var piscam: Array = base.rosto.get("piscar", ["Fcl_EYE_Close"])
		var fecha: String = piscam[0]
		# Os olhos giram até o limite da base, com a folga da diagonal.
		var teto_dos_olhos := Vector2(base.rosto["limite_dos_olhos"][0], base.rosto["limite_dos_olhos"][1]).length() + 0.5 if base.rosto.has("limite_dos_olhos") else 31.0
		var r := Sorteador.sortear(_vazia(base, 7), 40, catalogo)
		var normal := montador.montar(r)
		var deformada := _copia(r)
		deformada.formas = {"rosto_fino": 1.0, ("rosto_olhos" if base.entrega else "rosto_olhos_grandes"): 0.8}
		var npc := montador.montar(deformada)
		var rosto_normal := RostoVivo.achar_rosto(normal, base.rosto)
		var rosto_malha := RostoVivo.achar_rosto(npc, base.rosto)
		var vertices_antes := _vertices(npc)
		if _raiz != null:
			_raiz.add_child(npc)
		var delas := _da_base(npc, base) if base.entrega else todas
		var do_feliz := _do_feliz(delas)
		var quantas: int = rosto_malha.mesh.get_blend_shape_count()
		var vivo := RostoVivo.para(npc, delas, 7, base.rosto) as RostoVivo
		_ok(vivo != null and vivo.get_parent() == npc, "%s: o rosto vivo entra no modelo" % base.id)
		var forma_piscar := rosto_malha.find_blend_shape_by_name(fecha)
		# Expressões: cada uma põe as suas formas, na intensidade pedida.
		for id: String in delas:
			vivo.expressao(id, 1.0, 0.0)
			var certo := true
			for nome: String in delas[id]["formas"]:
				var esperado := float(delas[id]["formas"][nome])
				certo = certo and absf(rosto_malha.get_blend_shape_value(rosto_malha.find_blend_shape_by_name(nome)) - esperado) < 0.001
			_ok(certo, "%s: a expressão %s põe as formas dela" % [base.id, id])
			vivo.expressao(id, 0.5, 0.0)
			var metade := true
			for nome: String in delas[id]["formas"]:
				if nome in piscam:
					continue
				metade = metade and absf(rosto_malha.get_blend_shape_value(rosto_malha.find_blend_shape_by_name(nome)) - float(delas[id]["formas"][nome]) * 0.5) < 0.001
			_ok(metade, "%s: %s pela metade põe a metade" % [base.id, id])
		vivo.expressao("neutro", 1.0, 0.0)
		var soma := 0.0
		for i: int in rosto_malha.mesh.get_blend_shape_count():
			soma += rosto_malha.get_blend_shape_value(i)
		_ok(soma < 0.001, "%s: neutro limpa o rosto" % base.id)
		# Transição: com tempo, chega aos poucos.
		vivo.expressao("feliz", 1.0, 0.2)
		vivo.call(&"_process", 0.05)
		var meio := _valor(rosto_malha, do_feliz[0]) / float(do_feliz[1])
		for passo: int in 20:
			vivo.call(&"_process", 0.05)
		var fim := _valor(rosto_malha, do_feliz[0]) / float(do_feliz[1])
		_ok(meio > 0.05 and meio < 0.95 and absf(fim - 1.0) < 0.01, "%s: a expressão chega aos poucos (%.2f e %.2f)" % [base.id, meio, fim])
		# Piscar: fecha e abre, não desfaz as formas do rosto e não passa de 1.
		vivo.expressao("neutro", 1.0, 0.0)
		var picos := 0
		var maior := 0.0
		var fechado_no_fim := 0.0
		for quadro: int in 60 * 30:
			vivo.call(&"_process", 1.0 / 60.0)
			var valor := rosto_malha.get_blend_shape_value(forma_piscar)
			maior = maxf(maior, valor)
			if valor > 0.95 and fechado_no_fim <= 0.95:
				picos += 1
			fechado_no_fim = valor
		_ok(picos >= 4 and picos <= 16 and maior <= 1.0, "%s: pisca de tempos em tempos (%d vezes em 30 s)" % [base.id, picos])
		_ok(_vertices(npc) == vertices_antes and rosto_malha.mesh.get_blend_shape_count() == quantas, "%s: piscar não desfaz as formas do rosto (a malha deformada é a mesma, com todas as expressões)" % base.id)
		_ok(vertices_antes != _vertices(normal), "%s: e o rosto deformado é mesmo diferente do normal" % base.id)
		# Expressão com olho fechado e piscar juntos não passam de 1; rindo não pisca.
		vivo.expressao("cansado", 1.0, 0.0)
		var passou_de_um := false
		for quadro: int in 60 * 20:
			vivo.call(&"_process", 1.0 / 60.0)
			passou_de_um = passou_de_um or rosto_malha.get_blend_shape_value(forma_piscar) > 1.0
		_ok(not passou_de_um, "%s: olho fechado da expressão e piscar somam sem passar de 1" % base.id)
		vivo.expressao("rindo", 1.0, 0.0)
		var piscou_rindo := false
		for quadro: int in 60 * 20:
			vivo.call(&"_process", 1.0 / 60.0)
			piscou_rindo = piscou_rindo or rosto_malha.get_blend_shape_value(forma_piscar) > 0.01
		_ok(not piscou_rindo, "%s: quem ri de olho fechado não pisca por cima" % base.id)
		# Lágrima só no chorando.
		vivo.expressao("chorando", 1.0, 0.0)
		var lagrimas := npc.find_child("Lagrimas", true, false) as Node3D
		_ok(lagrimas != null and lagrimas.visible and lagrimas.get_child_count() == 2, "%s: chorando mostra duas lágrimas" % base.id)
		vivo.expressao("feliz", 1.0, 0.0)
		_ok(not lagrimas.visible, "%s: parar de chorar tira as lágrimas" % base.id)
		vivo.expressao("neutro", 1.0, 0.0)
		# Olhar: limites.
		var esqueleto := npc.find_child(base.nome_esqueleto, true, false) as Skeleton3D
		var cabeca := esqueleto.global_transform * esqueleto.get_bone_global_pose(esqueleto.find_bone("Head")).origin
		npc.position = Vector3.ZERO
		var maior_olho := 0.0
		var maior_cabeca := 0.0
		for alvo: Vector3 in [Vector3(3, 0, 0), Vector3(-3, 0, 0.5), Vector3(0.5, 3, 1), Vector3(0, -3, 0.5), Vector3(0, 0, 3), Vector3(2, 1, 0.3), Vector3(-0.2, 0.1, 0.1)]:
			vivo.olhar_para(cabeca + alvo)
			vivo.olhar_ja()
			maior_olho = maxf(maior_olho, maxf(_angulo_do_osso(esqueleto, "LeftEye"), _angulo_do_osso(esqueleto, "RightEye")))
			maior_cabeca = maxf(maior_cabeca, _angulo_do_osso(esqueleto, "Head"))
		_ok(maior_olho <= teto_dos_olhos and maior_olho > 5.0, "%s: os olhos giram no máximo %.0f graus (giraram %.1f)" % [base.id, teto_dos_olhos, maior_olho])
		_ok(maior_cabeca <= 17.0 and maior_cabeca > 2.0, "%s: a cabeça acompanha pouco (%.1f graus)" % [base.id, maior_cabeca])
		vivo.olhar_para(cabeca + Vector3(0, 0, -3))
		vivo.olhar_ja()
		_ok(_angulo_do_osso(esqueleto, "LeftEye") < 1.0 and _angulo_do_osso(esqueleto, "Head") < 1.0, "%s: ponto atrás de quem olha: volta ao centro, sem torcer" % base.id)
		vivo.olhar_na_direcao(80.0, 0.0)
		vivo.olhar_ja()
		_ok(_angulo_do_osso(esqueleto, "LeftEye") <= teto_dos_olhos, "%s: olhar numa direção também respeita o limite" % base.id)
		vivo.parar_de_olhar()
		vivo.olhar_ja()
		_ok(_angulo_do_osso(esqueleto, "LeftEye") < 0.1 and _angulo_do_osso(esqueleto, "Head") < 0.1, "%s: parar de olhar devolve os olhos e a cabeça" % base.id)
		# A expressão triste olha um pouco para baixo, e neutro volta.
		vivo.expressao("triste", 1.0, 0.0)
		_ok(_angulo_do_osso(esqueleto, "LeftEye") > 2.0, "%s: o triste olha para baixo" % base.id)
		vivo.expressao("neutro", 1.0, 0.0)
		_ok(_angulo_do_osso(esqueleto, "LeftEye") < 0.1, "%s: neutro volta o olhar ao normal" % base.id)
		# Uma animação que mexe na cabeça não acumula com o olhar.
		var i_cabeca := esqueleto.find_bone("Head")
		esqueleto.set_bone_pose_rotation(i_cabeca, Quaternion.from_euler(Vector3(0.2, 0.0, 0.0)) * esqueleto.get_bone_rest(i_cabeca).basis.get_rotation_quaternion())
		vivo.olhar_para(cabeca + Vector3(2, 0, 2))
		var primeira := Quaternion()
		for quadro: int in 120:
			vivo.call(&"_process", 1.0 / 60.0)
			if quadro == 59:
				primeira = esqueleto.get_bone_pose_rotation(i_cabeca)
		_ok(primeira.angle_to(esqueleto.get_bone_pose_rotation(i_cabeca)) < 0.02, "%s: olhar não acumula quadro a quadro" % base.id)
		vivo.parar_de_olhar()
		# Desligar devolve tudo.
		vivo.desligar()
		var zerado := true
		for i: int in rosto_malha.mesh.get_blend_shape_count():
			zerado = zerado and rosto_malha.get_blend_shape_value(i) == 0.0
		_ok(zerado, "%s: desligar zera o rosto" % base.id)
		# Ninguém pisca junto: 12 NPCs com sementes diferentes.
		var primeiras: Array[float] = []
		var vivos: Array[RostoVivo] = []
		var modelos: Array[Node3D] = []
		for n: int in 12:
			var modelo := montador.montar(r)
			if _raiz != null:
				_raiz.add_child(modelo)
			modelos.append(modelo)
			vivos.append(RostoVivo.para(modelo, delas, 1000 + n * 17, base.rosto) as RostoVivo)
		var malhas: Array[MeshInstance3D] = []
		for v: RostoVivo in vivos:
			malhas.append(RostoVivo.achar_rosto(v.get_parent(), base.rosto))
		var primeiro: Array[float] = []
		for n: int in 12:
			primeiro.append(-1.0)
		for quadro: int in 60 * 12:
			for n: int in 12:
				vivos[n].call(&"_process", 1.0 / 60.0)
				if primeiro[n] < 0.0 and _valor(malhas[n], fecha) > 0.5:
					primeiro[n] = quadro / 60.0
		var distintos: Dictionary = {}
		for n: int in 12:
			distintos[snappedf(primeiro[n], 0.25)] = true
		_ok(distintos.size() >= 8, "%s: 12 NPCs piscam em horas diferentes (%d horas distintas)" % [base.id, distintos.size()])
		# E o mesmo NPC (mesma semente) pisca sempre igual.
		var m1 := montador.montar(r)
		var m2 := montador.montar(r)
		var v1 := RostoVivo.para(m1, delas, 99, base.rosto) as RostoVivo
		var v2 := RostoVivo.para(m2, delas, 99, base.rosto) as RostoVivo
		var f1 := RostoVivo.achar_rosto(m1, base.rosto)
		var f2 := RostoVivo.achar_rosto(m2, base.rosto)
		var igual := true
		for quadro: int in 60 * 10:
			v1.call(&"_process", 1.0 / 60.0)
			v2.call(&"_process", 1.0 / 60.0)
			igual = igual and _valor(f1, fecha) == _valor(f2, fecha)
		_ok(igual, "%s: a mesma semente pisca sempre igual" % base.id)
		# Custo: 132 NPCs (12 personagens e 120 monstros do A32), parados, piscando e olhando.
		var custo := _medir_custo(vivos)
		custo_por_npc[base.id] = custo
		_ok(custo["parado_us"] < 15.0 and custo["olhando_us"] < 60.0 and custo["expressao_us"] < 200.0, "%s: o custo por NPC é pequeno (%s)" % [base.id, custo])
		for m: Node3D in modelos + [m1, m2, npc, normal]:
			m.free()
	blocos += 1


## Microssegundos por NPC e por quadro de `_process`, medidos no mesmo processo (média de muitas voltas).
func _medir_custo(vivos: Array[RostoVivo]) -> Dictionary:
	var lista: Array[RostoVivo] = []
	while lista.size() < 132:
		lista.append(vivos[lista.size() % vivos.size()])
	var saida := {}
	for v: RostoVivo in vivos:
		v.expressao("neutro", 1.0, 0.0)
		v.parar_de_olhar()
		v.set("_proximo_piscar", 1.0e9)
		v.set("_piscando", -1.0)
	var voltas := 300
	var t0 := Time.get_ticks_usec()
	for volta: int in voltas:
		for v: RostoVivo in lista:
			v.call(&"_process", 1.0 / 60.0)
	saida["parado_us"] = snappedf((Time.get_ticks_usec() - t0) / float(voltas * lista.size()), 0.01)
	for v: RostoVivo in vivos:
		v.olhar_na_direcao(20.0, 5.0)
	t0 = Time.get_ticks_usec()
	for volta: int in voltas:
		for v: RostoVivo in lista:
			v.call(&"_process", 1.0 / 60.0)
	saida["olhando_us"] = snappedf((Time.get_ticks_usec() - t0) / float(voltas * lista.size()), 0.01)
	for v: RostoVivo in vivos:
		v.parar_de_olhar()
	t0 = Time.get_ticks_usec()
	for volta: int in voltas:
		for v: RostoVivo in lista:
			v.expressao("feliz" if volta % 2 == 0 else "bravo", 1.0, 0.2)
			v.call(&"_process", 1.0 / 60.0)
	saida["expressao_us"] = snappedf((Time.get_ticks_usec() - t0) / float(voltas * lista.size()), 0.01)
	for v: RostoVivo in vivos:
		v.set("_piscando", 0.03)
	t0 = Time.get_ticks_usec()
	for volta: int in 6:
		for v: RostoVivo in lista:
			v.call(&"_process", 1.0 / 60.0)
	saida["piscando_us"] = snappedf((Time.get_ticks_usec() - t0) / float(6 * lista.size()), 0.01)
	return saida


# ---------------------------------------------------------------------------------------------------------------------
func _indice(lista: OptionButton, id: String) -> int:
	for i: int in lista.item_count:
		if lista.get_item_metadata(i) == id:
			return i
	return -1


func _mao_esquerda(npc: Node3D, base: PerfilDeBase) -> float:
	var esqueleto := npc.find_child(base.nome_esqueleto, true, false) as Skeleton3D
	return esqueleto.get_bone_global_pose(esqueleto.find_bone("LeftHand")).origin.y


## A aba Expressão no painel: expressão, força, pose, travas, Ctrl+Z, prévia em T, olhar, criança.
func _testar_aba(bases: Array[PerfilDeBase]) -> void:
	if _raiz == null or bases.any(func(p: PerfilDeBase) -> bool: return _com_modelos(p) == null):
		blocos += 1
		return
	var pasta := OS.get_temp_dir().path_join("fabrica_painel_expressao_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(pasta)
	var painel := Painel.new()
	painel.arquivo_historico = pasta.path_join("historico.json")
	painel.arquivo_favoritos = pasta.path_join("favoritos.json")
	var desfazer: Variant = load("res://testes/testar.gd").DesfazerFalso.new()
	painel.undo = desfazer
	_raiz.add_child(painel)
	painel.ao_abrir()
	var aba := painel.expressao_aba
	var c: Dictionary = aba.controles()
	var base: PerfilDeBase = painel._perfil
	_ok(c["expressao"].item_count == 8 and c["pose"].item_count == 7, "a aba lista as 8 expressões e as 7 poses (%d e %d)" % [c["expressao"].item_count, c["pose"].item_count])
	var npc := painel.previa.personagem()
	_ok(npc != null and npc.get_meta(&"pose", "") == "natural", "a prévia já não é um T: fica na pose natural")
	var t_mao := 0.0
	var esqueleto := npc.find_child(base.nome_esqueleto, true, false) as Skeleton3D
	t_mao = esqueleto.get_bone_global_rest(esqueleto.find_bone("LeftHand")).origin.y
	_ok(_mao_esquerda(npc, base) < t_mao - 0.15, "na prévia os braços estão para baixo")
	# Expressão: pelo controle, um passo do Ctrl+Z, e o rosto da prévia muda.
	var passos: int = desfazer.historico.size()
	c["expressao"].item_selected.emit(_indice(c["expressao"], "feliz"))
	_ok(painel.receita.expressao == "feliz" and desfazer.historico.size() == passos + 1, "escolher a expressão muda a receita, em um passo do Ctrl+Z")
	var do_feliz := _do_feliz(_da_base(npc, base))
	var rosto := RostoVivo.achar_rosto(painel.previa.personagem(), base.rosto)
	var divertido := _valor(rosto, do_feliz[0]) / float(do_feliz[1])
	_ok(divertido > 0.9, "a prévia mostra a expressão (%.2f)" % divertido)
	c["forca"].value = 0.5
	_ok(is_equal_approx(painel.receita.expressao_forca, 0.5) and is_equal_approx(c["forca_numero"].value, 0.5), "a força muda a receita e o número")
	rosto = RostoVivo.achar_rosto(painel.previa.personagem(), base.rosto)
	_ok(absf(_valor(rosto, do_feliz[0]) / float(do_feliz[1]) - 0.5) < 0.02, "a prévia acompanha a força")
	desfazer.desfazer()
	_ok(is_equal_approx(painel.receita.expressao_forca, 1.0) and painel.receita.expressao == "feliz" and is_equal_approx(c["forca"].value, 1.0), "Ctrl+Z volta a força e os controles")
	desfazer.desfazer()
	_ok(painel.receita.expressao.is_empty() and c["expressao"].selected == _indice(c["expressao"], "neutro"), "Ctrl+Z volta ao neutro")
	rosto = RostoVivo.achar_rosto(painel.previa.personagem(), base.rosto)
	_ok(_valor(rosto, do_feliz[0]) == 0.0, "e o rosto da prévia volta ao neutro, sem sobra")
	desfazer.refazer()
	desfazer.refazer()
	# Pose: não remonta, o Ctrl+Z volta.
	var montado := painel.previa.personagem()
	c["pose"].item_selected.emit(_indice(c["pose"], "firme"))
	_ok(painel.receita.pose == "firme" and painel.previa.personagem() == montado and montado.get_meta(&"pose") == "firme", "trocar a pose não monta o NPC de novo")
	desfazer.desfazer()
	_ok(painel.receita.pose.is_empty() and painel.previa.personagem().get_meta(&"pose") == "natural" and c["pose"].selected == _indice(c["pose"], "natural"), "Ctrl+Z volta a pose")
	# Travas: pose e expressão travadas sobrevivem ao sortear.
	painel.mudar_pose("recatado")
	painel.mudar_expressao("rindo")
	c["trava_pose"].button_pressed = true
	c["trava_expressao"].button_pressed = true
	_ok(painel.receita.travado("pose") and painel.receita.travado("expressao"), "os cadeados travam a pose e a expressão")
	for i: int in 5:
		painel.sortear()
	_ok(painel.receita.pose == "recatado" and painel.receita.expressao == "rindo", "sortear não muda o que está travado")
	c["trava_pose"].button_pressed = false
	c["trava_expressao"].button_pressed = false
	# Ver em T: só a prévia, a receita fica.
	var receita_antes := painel.receita.para_dicionario()
	c["em_t"].button_pressed = true
	_ok(absf(_mao_esquerda(painel.previa.personagem(), base) - t_mao) < 0.001 and painel.receita.para_dicionario() == receita_antes, "ver em T mostra o T e não mexe na receita")
	painel.sortear()
	_ok(absf(_mao_esquerda(painel.previa.personagem(), base) - t_mao) < 0.001, "o T continua depois de remontar")
	c["em_t"].button_pressed = false
	_ok(_mao_esquerda(painel.previa.personagem(), base) < t_mao - 0.15, "desligar o T volta a pose")
	# Olhar e piscar na prévia.
	painel.mudar_expressao("neutro")
	var esq := painel.previa.personagem().find_child(base.nome_esqueleto, true, false) as Skeleton3D
	c["olhar"].item_selected.emit(_indice(c["olhar"], "esquerda"))
	_ok(_angulo_do_osso(esq, "LeftEye") > 5.0 and _angulo_do_osso(esq, "LeftEye") <= 31.0, "olhar para o lado gira os olhos, dentro do limite (%.1f)" % _angulo_do_osso(esq, "LeftEye"))
	c["olhar"].item_selected.emit(_indice(c["olhar"], "camera"))
	_ok(_angulo_do_osso(esq, "LeftEye") <= 31.0, "olhar para a câmera respeita o limite")
	c["olhar"].item_selected.emit(_indice(c["olhar"], "frente"))
	_ok(_angulo_do_osso(esq, "LeftEye") < 0.1, "olhar para a frente")
	var vivo := painel.previa.personagem().get_node("RostoVivo")
	_ok(not vivo.ativo, "a prévia fica parada, sem gastar, até pedir")
	c["animar"].button_pressed = true
	_ok(vivo.ativo and painel.previa._animando, "piscar e olhar andando liga o rosto vivo")
	c["animar"].button_pressed = false
	_ok(not vivo.ativo and not painel.previa._animando, "e desliga")
	# Criança: só as comuns.
	if painel._catalogo.tem_infantis():
		painel.mudar_pose("firme")
		painel.marcar_crianca(true)
		_ok(painel.receita.e_crianca() and painel.receita.pose.is_empty(), "criança perde a pose de peito aberto")
		_ok(c["pose"].item_count < 7 and _indice(c["pose"], "firme") < 0 and c["expressao"].item_count == 8, "a lista da criança só tem as comuns (%d poses)" % c["pose"].item_count)
		painel.mudar_pose("altivo")
		_ok(painel.receita.pose.is_empty(), "criança não aceita a pose altivo nem à mão")
		painel.mudar_pose("timido")
		painel.mudar_expressao("assustado")
		_ok(painel.receita.pose == "timido" and painel.receita.expressao == "assustado", "pose e expressão comuns valem na criança")
		_ok(painel.previa.personagem().get_meta(&"pose") == "timido", "a prévia da criança fica na pose dela")
		painel.marcar_crianca(false)
	painel.queue_free()
	for arquivo: String in DirAccess.get_files_at(pasta):
		DirAccess.remove_absolute(pasta.path_join(arquivo))
	DirAccess.remove_absolute(pasta)
	blocos += 1
