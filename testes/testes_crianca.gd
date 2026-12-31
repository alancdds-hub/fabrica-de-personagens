extends RefCounted
## Testes da versão criança dos NPCs de vila (A16, parte 2), com o corpo e as roupas infantis de verdade: o que o corpo
## tem e não tem, a roupa completa como parte da criança, a mesma pessoa em criança e adulta, e a trava em cada caminho.
## Chamado pelo testar.gd, ou sozinho por testar_crianca.gd, com as bases do VRoid; testes_propria.gd roda os mesmos com as
## nossas. O catálogo sem roupa infantil está em testes_familia.gd.

const Apoio := preload("res://testes/apoio.gd")
const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const PerfilDeBase := preload("res://addons/fabrica_personagens/nucleo/perfil_de_base.gd")
const PerfilDeSorteio := preload("res://addons/fabrica_personagens/nucleo/perfil_de_sorteio.gd")
const CatalogoPecas := preload("res://addons/fabrica_personagens/nucleo/catalogo_pecas.gd")
const CarregadorModelo := preload("res://addons/fabrica_personagens/nucleo/carregador_modelo.gd")
const ReceitaNpc := preload("res://addons/fabrica_personagens/nucleo/receita_npc.gd")
const Montador := preload("res://addons/fabrica_personagens/nucleo/montador.gd")
const Sorteador := preload("res://addons/fabrica_personagens/nucleo/sorteador.gd")
const Infancia := preload("res://addons/fabrica_personagens/nucleo/infancia.gd")
const TravaCrianca := preload("res://addons/fabrica_personagens/nucleo/trava_crianca.gd")
const Dna := preload("res://addons/fabrica_personagens/nucleo/dna.gd")
const Lote := preload("res://addons/fabrica_personagens/nucleo/lote.gd")
const Painel := preload("res://addons/fabrica_personagens/painel/painel_personagens.gd")
const Resumo := preload("res://testes/resumo_antigo.gd")

const BLOCOS := 7
## O que o sorteio e as famílias davam no catálogo 6, tirado do código de antes da versão criança. Se isto mudar, o NPC
## salvo só com a semente vira outro: não troque o número, ache o que mudou.
const SORTEIO_DE_ANTES := "2000 4f862bc184ed8b83a2e890c37c06d09d"
const FAMILIA_DE_ANTES := "60 e3371c537766eae6f164015f19e04aea"
## O que é da pessoa em qualquer idade.
const CORES_DA_PESSOA: Array[String] = ["pele", "olhos", "cabelo", "sobrancelha"]
## Uma peça de adulto que existe em cada base ("%s" é o sexo).
const DE_ADULTO := {"vroid": "%s_%s02", "propria": "%s_%s101"}

var total := 0
var falhas := 0
var blocos := 0
var _raiz: Node
var _montadores: Dictionary[String, Montador] = {}


func _init(raiz: Node = null) -> void:
	_raiz = raiz


func rodar(bases: Array[PerfilDeBase]) -> void:
	# As da base própria são conferidas em testes_propria.gd.
	await Apoio.com_os_bonecos(_testar_sementes_antigas)
	for base: PerfilDeBase in bases:
		var montador := Montador.new(CatalogoPecas.new(base, Configuracao.pasta_personagens()))
		montador.lado_maximo_textura = 64
		_montadores[base.id] = montador
		if not montador.catalogo.erro.is_empty() or not CarregadorModelo.falta_importador().is_empty():
			print("PULEI os testes de criança: sem modelos")
			blocos = BLOCOS
			return
	_testar_corpo(bases)
	_testar_sem_formas(bases)
	_testar_roupa_completa(bases)
	_testar_mesma_pessoa(bases)
	_testar_caminhos(bases)
	_testar_arquivo_a_mao(bases)
	await _testar_aba(bases)
	_montadores.clear()


func _ok(condicao: bool, texto: String) -> void:
	total += 1
	if not condicao:
		falhas += 1
		print("FALHOU: ", texto)


func _vazia(base: PerfilDeBase, crianca: bool = true) -> ReceitaNpc:
	var r := ReceitaNpc.new()
	r.usar_base(base)
	r.catalogo = _montadores[base.id].catalogo.versoes.atual() if _montadores.has(base.id) else 0
	r.idade = TravaCrianca.IDADE if crianca else ""
	return r


static func _de_adulto(base: PerfilDeBase, encaixe: String) -> String:
	return DE_ADULTO["propria" if base.entrega else "vroid"] % [encaixe, base.sexo]


func _vestida(base: PerfilDeBase) -> ReceitaNpc:
	var r := _vazia(base)
	r.pecas = {"cabelo": base.cabelos_infantis[0], "cima": "cima_%s71" % base.sexo, "baixo": "baixo_%s71" % base.sexo,
		"calcado": "calcado_%s71" % base.sexo}
	return r


func _perfil(id: String, classe: String = "") -> PerfilDeSorteio:
	for p: PerfilDeSorteio in Configuracao.carregar_perfis_de_sorteio():
		if p.id == id and p.classe == classe:
			return p
	return null


## Monta e já solta. Devolve se havia o que mostrar.
func _aparece(r: ReceitaNpc) -> bool:
	var npc := _montadores[r.base].montar(r)
	if npc == null:
		return false
	npc.free()
	return true


## O que uma criança tem de ser, venha de onde vier. Texto vazio = tudo certo.
func _problema(r: ReceitaNpc) -> String:
	var catalogo := _montadores[r.base].catalogo
	if not r.e_crianca():
		return "não é criança"
	for id: String in r.pecas.values():
		if not catalogo.serve(id, true):
			return "peça de adulto: " + id
	if not catalogo.perfil.falta_na_roupa_infantil(r.pecas.keys()).is_empty():
		return "roupa incompleta: %s" % [r.pecas]
	if not (r.perfil.is_empty() and r.classe.is_empty() and r.formas.is_empty() and r.altura == 1.0):
		return "perfil, forma ou altura de adulto"
	if not (r.emblema.is_empty() and r.etiquetas.is_empty() and r.sorteados.is_empty()):
		return "emblema, etiqueta ou item sorteado"
	if not TravaCrianca.itens_de_adulto(r.modulos).is_empty():
		return "item de adulto: %s" % [r.modulos]
	if TravaCrianca.e_profissao_de_adulto(r.ficha["profissao"]):
		return "profissão de adulto: %s" % r.ficha["profissao"]
	return ""


func _testar_sementes_antigas(bases: Array[PerfilDeBase]) -> void:
	var sorteio := Resumo.sorteios(bases, 6)
	_ok(sorteio == SORTEIO_DE_ANTES, "os sorteios do catálogo 6 mudaram (%s)" % sorteio)
	var familia := Resumo.familias(bases, 6)
	_ok(familia == FAMILIA_DE_ANTES, "as famílias do catálogo 6 mudaram (%s)" % familia)
	blocos += 1


## Só existe a pele que a roupa mostra, igual para menino e menina, com o pé no chão.
func _testar_corpo(bases: Array[PerfilDeBase]) -> void:
	var repousos: Array[Dictionary] = []
	for base: PerfilDeBase in bases:
		var montador := _montadores[base.id]
		var npc := montador.montar(_vestida(base))
		_ok(npc != null, "%s: criança vestida aparece: %s" % [base.id, montador.avisos])
		if npc == null:
			continue
		_ok(montador.avisos.is_empty(), "%s: sem avisos: %s" % [base.id, montador.avisos])
		_ok(npc.scale == Vector3.ONE and npc.get_meta(&"salto_mm") == 0.0, "%s: sem escala nem salto" % base.id)
		var esqueleto := npc.find_child(base.nome_esqueleto, true, false) as Skeleton3D
		var repouso := {}
		var do_busto := 0
		for i: int in esqueleto.get_bone_count():
			var nome := esqueleto.get_bone_name(i)
			do_busto += int(nome.contains("Bust"))
			if esqueleto.get_bone_parent(i) >= 0 and not nome.begins_with("cabelo_") and not nome.contains("Eye"):
				repouso[nome] = esqueleto.get_bone_global_rest(i).origin
		repousos.append(repouso)
		_ok(do_busto == 0, "%s: o esqueleto da criança não tem os ossos do busto" % base.id)
		for osso: String in ["Hips", "Spine", "Head", "LeftHand", "RightFoot", "LeftUpperArm", "RightLowerLeg"]:
			_ok(esqueleto.find_bone(osso) >= 0, "%s: mesmo esqueleto humanoide: %s" % [base.id, osso])
		var cabeca := esqueleto.get_bone_global_rest(esqueleto.find_bone("Head")).origin.y
		_ok(cabeca > 0.95 and cabeca < 1.1, "%s: tamanho de uns 9 anos (cabeça em %.2f m)" % [base.id, cabeca])
		var no_meio := 0
		var pontos := 0
		var chao := 9.0
		for no: Node in esqueleto.get_children():
			var malha := no as MeshInstance3D
			if malha == null:
				continue
			for s: int in malha.mesh.get_surface_count():
				var material := malha.mesh.surface_get_material(s).resource_name
				var v: PackedVector3Array = malha.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
				if material.contains(base.material_pele_do_corpo):
					pontos += v.size()
					for p: Vector3 in v:
						# Tronco, ombros, quadril e coxas: da coxa à base do pescoço, até o começo do antebraço.
						no_meio += int(p.y > 0.43 and p.y < 0.925 and absf(p.x) < 0.165)
				elif not malha.name.begins_with("cabelo"):
					for p: Vector3 in v:
						chao = minf(chao, p.y)
		_ok(pontos > 500 and no_meio == 0, "%s: debaixo da roupa não há corpo (%d pontos de %d)" % [base.id, no_meio, pontos])
		_ok(absf(chao) < 0.004, "%s: o calçado pisa no chão (%.4f)" % [base.id, chao])
		npc.free()
	if repousos.size() == 2:
		var diferentes := PackedStringArray()
		for osso: String in repousos[0]:
			# Só altura e largura: a posição para a frente e para trás segue a grossura do corpo de origem.
			var d: Vector3 = repousos[0][osso] - repousos[1].get(osso, Vector3.INF)
			if Vector2(d.x, d.y).length() > 0.02:
				diferentes.append("%s %.3f" % [osso, Vector2(d.x, d.y).length()])
		_ok(diferentes.is_empty(), "menino e menina com as mesmas medidas: %s" % ", ".join(diferentes))
	blocos += 1


## Pedir uma forma de adulto, de qualquer jeito, não muda um ponto da criança.
func _testar_sem_formas(bases: Array[PerfilDeBase]) -> void:
	for base: PerfilDeBase in bases:
		var montador := _montadores[base.id]
		var antes := _pontos(montador.montar(_vestida(base)))
		var formas: Array = base.formas.keys() + base.conjuntos.keys()
		_ok(not antes.is_empty() and not formas.is_empty(), "%s: há malha e há formas para pedir" % base.id)
		for nome: String in formas:
			for valor: float in [-1.0, 1.0]:
				var r := _vestida(base)
				r.formas = {nome: valor}
				r.altura = 1.06
				_ok(_pontos(montador.montar(r)) == antes, "%s: %s em %.0f não muda a criança" % [base.id, nome, valor])


## Tudo o que decide a silhueta: os pontos das malhas, os valores das formas delas, os ossos e a escala. Solta o personagem.
static func _pontos(npc: Node3D) -> Dictionary:
	if npc == null:
		return {}
	var saida := {"escala": npc.scale}
	for no: Node in npc.find_children("*", "", true, false):
		if no is Skeleton3D:
			for i: int in no.get_bone_count():
				saida["osso " + no.get_bone_name(i)] = [no.get_bone_rest(i), no.get_bone_pose(i)]
		elif no is MeshInstance3D and no.mesh != null:
			for s: int in no.mesh.get_surface_count():
				saida["%s %d" % [no.name, s]] = no.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			saida["formas de %s" % no.name] = range(no.get_blend_shape_count()).map(func(i: int) -> float: return no.get_blend_shape_value(i))
	npc.free()
	return saida


## A roupa é parte da criança: sem ela completa, nada é montado nem lido para mostrar.
func _testar_roupa_completa(bases: Array[PerfilDeBase]) -> void:
	for base: PerfilDeBase in bases:
		var montador := _montadores[base.id]
		var catalogo := montador.catalogo
		_ok(catalogo.tem_infantis(), "%s: o catálogo tem roupa infantil completa" % base.id)
		for falta: Array in [["cima"], ["baixo"], ["calcado"], ["cima", "baixo"], ["cima", "calcado"], ["baixo", "calcado"]]:
			var r := _vestida(base)
			for encaixe: String in falta:
				r.pecas.erase(encaixe)
			_ok(montador.montar(r) == null and montador.avisos[-1].contains("roupa infantil completa"),
				"%s: sem %s não aparece" % [base.id, falta])
			_ok(not montador.preparar_um(r) and not montador.falta_na_crianca(r).is_empty(), "%s: sem %s nem é lida do disco" % [
				base.id, falta])
		_ok(montador.montar(_vazia(base)) == null, "%s: criança sem nada não aparece" % base.id)
		var sem_cabelo := _vestida(base)
		sem_cabelo.pecas.erase("cabelo")
		_ok(_aparece(sem_cabelo), "%s: cabelo não faz parte da roupa" % base.id)
		# Uma peça de adulto no lugar da infantil conta como faltando, em cada encaixe da roupa.
		for encaixe: String in ["cima", "baixo", "calcado"]:
			for peca: CatalogoPecas.Peca in catalogo.do_encaixe(encaixe):
				if peca.infantil:
					_ok(peca.corpo == base.arquivo_corpo_infantil, "%s: %s foi costurada no corpo infantil" % [base.id, peca.id])
					continue
				var r := _vestida(base)
				r.pecas[encaixe] = peca.id
				_ok(montador.montar(r) == null, "%s: %s em criança não é montada" % [base.id, peca.id])
		for encaixe: String in ["vestido", "conjunto", "cabeca", "ombros"]:
			for peca: CatalogoPecas.Peca in catalogo.do_encaixe(encaixe):
				if peca.infantil:
					continue
				var r := _vestida(base)
				r.pecas[encaixe] = peca.id
				var npc := montador.montar(r)
				_ok(npc == null or npc.find_child(peca.id + "*", true, false) == null, "%s: %s em criança fica de fora" % [base.id, peca.id])
				if npc != null:
					npc.free()
		# Peça infantil que nunca existiu.
		var inventada := _vestida(base)
		inventada.pecas["cima"] = "cima_%s99" % base.sexo
		_ok(montador.montar(inventada) == null, "%s: peça que não existe conta como faltando" % base.id)
		# E o contrário: adulto não veste peça infantil.
		var adulto := _vazia(base, false)
		adulto.pecas = {"cima": "cima_%s71" % base.sexo, "calcado": "calcado_%s71" % base.sexo}
		var npc := montador.montar(adulto)
		_ok(npc != null and npc.find_child("cima_%s71*" % base.sexo, true, false) == null and npc.find_child("calcado_%s71*" % base.sexo, true, false) == null
			and Array(montador.avisos).filter(func(a: String) -> bool: return a.contains("adulto não a veste")).size() == 2,
			"%s: adulto não veste peça infantil: %s" % [base.id, montador.avisos])
		if npc != null:
			npc.free()
		for semente: int in 150:
			for id: String in Sorteador.sortear(_vazia(base, false), semente, catalogo).pecas.values():
				if not catalogo.serve(id, false):
					_ok(false, "%s: o sorteio de adulto deu %s" % [base.id, id])
		# Todas as peças infantis abrem e fecham uma roupa.
		for id: String in catalogo.infantis():
			var peca := catalogo.peca(id)
			var r := _vestida(base)
			if peca.encaixe == "vestido":
				r.pecas.erase("cima")
				r.pecas.erase("baixo")
			r.pecas[peca.encaixe] = id
			_ok(_aparece(r) and montador.avisos.is_empty(), "%s: %s veste sem aviso: %s" % [base.id, id, montador.avisos])
	blocos += 1


## Criança e adulta são a mesma pessoa: as escolhas de cada idade ficam guardadas e voltam iguais.
func _testar_mesma_pessoa(bases: Array[PerfilDeBase]) -> void:
	for base: PerfilDeBase in bases:
		var catalogo := _montadores[base.id].catalogo
		var perfis: Array = [null, _perfil("guarda"), _perfil("heroi", "guerreiro"), _perfil("chama", "lider"), _perfil("nobre")]
		for semente: int in 25:
			var p: PerfilDeSorteio = perfis[semente % perfis.size()]
			var vazia := _vazia(base, false)
			if p != null:
				vazia.perfil = p.id
				vazia.classe = p.classe
				vazia.por_etiqueta("temida")
			if semente % 3 == 0:
				vazia.catalogo = base.infantil_desde_catalogo - 1
			var adulta := Sorteador.sortear(vazia, semente * 101 + 7, catalogo, p)
			adulta.id = "npc_teste"
			adulta.idade = ["", "velho", "jovem"][semente % 3]
			adulta.travar("cor:pele", semente % 2 == 0)
			adulta.travar("cima", semente % 4 == 0)
			adulta.travar("emblema", semente % 5 == 0)
			adulta.modulos["equipamento"] = {"versao": 1, "campos": {"mao_direita": "Espada", "acessorio_1": "Lanterna velha"}}
			adulta.modulos["vida"] = {"versao": 1, "campos": {"familia": "Silva"}}
			adulta.parentesco = {"pais": ["npc_avo_um", "npc_avo_dois"]}
			adulta.sorteados.clear()
			var antes := adulta.para_dicionario()
			var crianca := Infancia.virar_crianca(adulta, catalogo)
			var nome := "%s semente %d" % [base.id, semente]
			_ok(adulta.para_dicionario() == antes, "%s: virar criança não mexe na receita recebida" % nome)
			_ok(_problema(crianca).is_empty(), "%s: %s" % [nome, _problema(crianca)])
			_ok(CORES_DA_PESSOA.all(func(alvo: String) -> bool: return _mesma_cor(crianca, adulta, alvo))
				and crianca.ficha["nome"] == adulta.ficha["nome"] and crianca.id == adulta.id and crianca.parentesco == adulta.parentesco
				and crianca.modulos.get("vida") == adulta.modulos["vida"], "%s: a criança é a mesma pessoa" % nome)
			_ok(not crianca.ficha["profissao"].is_empty() and not crianca.ficha["frase"].is_empty(), "%s: ficha de criança" % nome)
			_ok(Infancia.virar_crianca(adulta, catalogo).para_dicionario() == crianca.para_dicionario(), "%s: sempre a mesma criança" % nome)
			# Passando pelo arquivo e pelo DNA também volta igual.
			var do_arquivo := ReceitaNpc.de_texto(JSON.stringify(crianca.para_dicionario()))["receita"] as ReceitaNpc
			_ok(do_arquivo.avisos.is_empty() and _sem_ordem(do_arquivo.para_dicionario()) == _sem_ordem(crianca.para_dicionario()),
				"%s: abrir a criança não muda nada: %s" % [nome, do_arquivo.avisos])
			var de_volta := Infancia.virar_adulto(do_arquivo, catalogo)
			var guardou: Variant = de_volta.guardado.get("crianca")
			de_volta.guardado.clear()
			_ok(_sem_ordem(de_volta.para_dicionario()) == _sem_ordem(antes), "%s: a adulta volta igual:\n%s\n%s" % [
				nome, _sem_ordem(antes), _sem_ordem(de_volta.para_dicionario())])
			_ok(guardou is Dictionary and guardou["pecas"] == crianca.para_dicionario()["pecas"], "%s: a roupa de criança fica guardada" % nome)
			var do_dna: ReceitaNpc = Dna.decodificar(Dna.codificar(crianca, [base]), [base])["receita"]
			_ok(do_dna != null and _problema(do_dna).is_empty() and do_dna.pecas == crianca.pecas
				and Infancia.virar_adulto(do_dna, catalogo).pecas == adulta.pecas, "%s: o DNA leva as duas idades" % nome)
			# Criança de novo: a mesma roupa, mesmo que a adulta tenha mudado de roupa no meio.
			var adulta_2 := Infancia.virar_adulto(crianca, catalogo)
			adulta_2.pecas.erase("cima")
			var de_novo := Infancia.virar_crianca(adulta_2, catalogo)
			_ok(de_novo.pecas == crianca.pecas and de_novo.para_dicionario()["cores"] == crianca.para_dicionario()["cores"] and de_novo.ficha == crianca.ficha, "%s: criança de novo, igual" % nome)
			_ok(not de_novo.guardado["adulto"].get("pecas", {}).has("cima"), "%s: e a mudança da adulta ficou guardada" % nome)
		# Quem nasceu criança: ao crescer, ganha roupa de adulto e fica com o rosto dela.
		var nascida := Sorteador.sortear(_vazia(base), 77, catalogo)
		var crescida := Infancia.virar_adulto(nascida, catalogo)
		_ok(not crescida.e_crianca() and crescida.pecas.has("calcado") and crescida.pecas.values().all(func(id: String) -> bool: return catalogo.serve(id, false))
			and CORES_DA_PESSOA.all(func(alvo: String) -> bool: return _mesma_cor(crescida, nascida, alvo))
			and crescida.ficha["nome"] == nascida.ficha["nome"], "%s: a criança cresce: %s" % [base.id, crescida.pecas])
		_ok(_aparece(crescida), "%s: e a adulta aparece" % base.id)
	blocos += 1


## As cores são gravadas em hexadecimal: é nele que se compara.
static func _mesma_cor(a: ReceitaNpc, b: ReceitaNpc, alvo: String) -> bool:
	return a.cores.has(alvo) == b.cores.has(alvo) and (not a.cores.has(alvo) or a.cores[alvo].to_html(false) == b.cores[alvo].to_html(false))


static func _sem_ordem(d: Dictionary) -> String:
	if d.has("travas"):
		d["travas"].sort()
	return JSON.stringify(d, "", true)


## Todo caminho que faz uma criança dá uma criança vestida, sem nada de adulto.
func _testar_caminhos(bases: Array[PerfilDeBase]) -> void:
	for base: PerfilDeBase in bases:
		var catalogo := _montadores[base.id].catalogo
		var problemas := PackedStringArray()
		var vistas := {}
		var tristes := 0
		for semente: int in 300:
			var r := Sorteador.sortear(_vazia(base), semente, catalogo, _perfil("heroi", "guerreiro"))
			if not _problema(r).is_empty():
				problemas.append(_problema(r))
			vistas[str(r.pecas.values())] = true
			tristes += int(not Array(base.paletas_infantis["roupa"]).any(func(cor: Color) -> bool: return cor.to_html(false) == r.cores["roupa"].to_html(false)))
		_ok(tristes == 0, "%s: roupa só nas cores de criança (%d fora)" % [base.id, tristes])
		_ok(problemas.is_empty(), "%s: sorteio: %d problemas, ex.: %s" % [base.id, problemas.size(), problemas.slice(0, 2)])
		_ok(vistas.size() > 60, "%s: o sorteio varia (%d)" % [base.id, vistas.size()])
		# Travas que deixariam a criança sem roupa.
		var travada := _vazia(base)
		for encaixe: String in base.encaixes:
			travada.travar(encaixe, true)
		_ok(_problema(Sorteador.sortear(travada, 5, catalogo)).is_empty(), "%s: travar encaixe vazio não deixa a criança sem roupa" % base.id)
		var com_cima := _vazia(base)
		com_cima.pecas["cima"] = "cima_%s72" % base.sexo
		com_cima.travar("cima", true)
		var s := Sorteador.sortear(com_cima, 5, catalogo)
		_ok(_problema(s).is_empty() and s.pecas.get("cima") == "cima_%s72" % base.sexo, "%s: a peça infantil travada fica: %s" % [base.id, s.pecas])
		# Semente de receita antiga (de quem já foi adulto) também acha a roupa.
		var antiga := _vazia(base)
		antiga.catalogo = 2
		_ok(_problema(Sorteador.sortear(antiga, 5, catalogo)).is_empty(), "%s: criança de catálogo antigo" % base.id)

	# Lote, com e sem um modelo adulto cheio de travas.
	var modelo := Sorteador.sortear(_vazia(bases[0], false), 3, _montadores[bases[0].id].catalogo, _perfil("chama", "lider"))
	modelo.perfil = "chama"
	modelo.classe = "lider"
	for chave: String in ["cima", "baixo", "calcado", "vestido", "cabelo", "emblema", "altura", "idade", "forma:peso_geral", "cor:roupa",
			"cor:cabelo", "ficha:profissao", "item:equipamento/mao_direita"]:
		modelo.travar(chave, true)
	for pedido: Dictionary in [{}, {"modelo": modelo}, {"sexo": "m", "etiquetas": ["temida"]}, {"regiao": "litoral"}]:
		var completo := {"quantidade": 24, "semente": 8, "idade": "crianca"}
		completo.merge(pedido)
		var lote := Lote.new()
		var criancas := lote.gerar(completo)
		var ruins := Array(criancas).map(_problema).filter(func(p: String) -> bool: return not p.is_empty())
		_ok(criancas.size() == 24 and ruins.is_empty(), "lote %s: %d crianças, %s %s" % [pedido.keys(), criancas.size(), ruins.slice(0, 2), lote.erro])
		if pedido.is_empty() and not criancas.is_empty():
			_ok(criancas.slice(0, 6).all(_aparece), "as do lote aparecem")
			var variacoes := Lote.new()
			_ok(variacoes.iniciar_variacoes(criancas[0], 15, 4), "variar uma criança: %s" % variacoes.erro)
			var feitas := 0
			var v := variacoes.proximo()
			while v != null:
				feitas += 1
				_ok(_problema(v).is_empty(), "variação: %s" % _problema(v))
				v = variacoes.proximo()
			_ok(feitas == 15, "15 variações de criança: %d" % feitas)

	# Família: pais adultos (velhos, com emblema, arma e formas), filhos crianças.
	var pais: Array = []
	for i: int in 2:
		var pai := Sorteador.sortear(_vazia(bases[i], false), 50 + i, _montadores[bases[i].id].catalogo, _perfil("chama", "lider"))
		pai.id = "npc_pai_%d" % i
		pai.idade = "velho"
		pai.cores["pele"] = Color("#c98d62")
		pai.cores["olhos"] = Color("#3f7d4c")
		pai.formas = {"corpo_peso": 0.4}
		pais.append(pai)
	var filhos := Lote.new().gerar({"quantidade": 24, "semente": 2, "pais": pais, "idade": "crianca"})
	var ruins := Array(filhos).map(_problema).filter(func(p: String) -> bool: return not p.is_empty())
	_ok(filhos.size() == 24 and ruins.is_empty(), "família: %d filhos crianças, %s" % [filhos.size(), ruins.slice(0, 2)])
	_ok(filhos.all(func(f: ReceitaNpc) -> bool: return _perto(f.cores["pele"], pais[0].cores["pele"]) and _perto(f.cores["olhos"], pais[0].cores["olhos"])),
		"os filhos herdam pele e olhos")
	_ok(filhos.all(func(f: ReceitaNpc) -> bool: return Array(f.parentesco["pais"]) == ["npc_pai_0", "npc_pai_1"]), "e o parentesco")
	_ok(filhos.slice(0, 4).all(_aparece), "e aparecem")
	blocos += 1


static func _perto(a: Color, b: Color) -> bool:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length() < 0.2


## Receita mexida à mão no arquivo ou direto na memória.
func _testar_arquivo_a_mao(bases: Array[PerfilDeBase]) -> void:
	for base: PerfilDeBase in bases:
		var montador := _montadores[base.id]
		var boa := _vestida(base)
		var d := boa.para_dicionario()
		d["perfil"] = "guarda"
		d["emblema"] = {"desenho": "chama", "lugar": "peito"}
		d["etiquetas"] = ["temida"]
		d["formas"] = {"corpo_busto": 1.0}
		d["altura"] = 1.06
		d["ficha"]["profissao"] = "taberneira"
		d["modulos"] = {"equipamento": {"versao": 1, "campos": {"mao_direita": "Espada", "cabeca_topo": "Elmo"}}}
		var lida: ReceitaNpc = ReceitaNpc.de_texto(JSON.stringify(d))["receita"]
		_ok(_problema(lida).is_empty() and lida.ficha["profissao"].is_empty() and lida.avisos.size() >= 6, "%s: arquivo: %s %s" % [base.id, _problema(lida), lida.avisos])
		_ok(lida.guardado.get("adulto", {}).get("perfil") == "guarda", "%s: o que saiu ficou guardado: %s" % [base.id, lida.guardado])
		# Direto na memória, sem passar pela leitura: o montador limpa antes de montar.
		var suja := _vestida(base)
		suja.emblema = d["emblema"]
		suja.formas = {"corpo_busto": 1.0}
		suja.altura = 1.06
		suja.modulos = d["modulos"].duplicate(true)
		var npc := montador.montar(suja)
		_ok(npc != null and npc.scale == Vector3.ONE and npc.find_child("Encaixe_*", true, false) == null and npc.find_child("*mblema*", true, false) == null
			and npc.find_child("cabeca_*", true, false) == null, "%s: o montador não mostra arma, elmo, emblema nem forma" % base.id)
		_ok(not suja.emblema.is_empty(), "%s: e não mexe na receita recebida" % base.id)
		if npc != null:
			npc.free()
		# Arquivo de criança com roupa de adulto, inteira ou em parte: não aparece.
		for quais: Array in [["cima"], ["cima", "baixo", "calcado"]]:
			var errada := boa.para_dicionario()
			for encaixe: String in quais:
				errada["pecas"][encaixe] = _de_adulto(base, encaixe)
			var r: ReceitaNpc = ReceitaNpc.de_texto(JSON.stringify(errada))["receita"]
			_ok(not r.avisos.is_empty() and not _aparece(r), "%s: arquivo com %s de adulto não aparece" % [base.id, quais])
			_ok(_problema(Infancia.completar(r, montador.catalogo)).is_empty(), "%s: e completar veste" % base.id)
		# "guardado" estragado à mão não entra pela porta dos fundos.
		var torta := boa.para_dicionario()
		torta["guardado"] = {"crianca": {"pecas": {"cima": _de_adulto(base, "cima")}}, "adulto": {"idade": "crianca", "pecas": 3, "altura": 99}}
		var t: ReceitaNpc = ReceitaNpc.de_texto(JSON.stringify(torta))["receita"]
		var a := Infancia.virar_adulto(t, montador.catalogo)
		_ok(not a.e_crianca() and a.altura <= ReceitaNpc.ALTURA_MAXIMA, "%s: guardado estragado vira adulto normal" % base.id)
		a.guardado["crianca"] = {"pecas": {"cima": _de_adulto(base, "cima")}, "emblema": {"desenho": "chama"}}
		_ok(_problema(Infancia.virar_crianca(a, montador.catalogo)).is_empty(), "%s: roupa de adulto guardada como de criança não serve" % base.id)
	blocos += 1


## Na aba: ligar e desligar, trocar de peça, listas, Ctrl+Z, prévia vazia, comparação e lote.
func _testar_aba(bases: Array[PerfilDeBase]) -> void:
	var pasta := OS.get_temp_dir().path_join("fabrica_teste_crianca_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(pasta)
	var painel := Painel.new()
	painel.arquivo_historico = pasta.path_join("historico.json")
	painel.arquivo_favoritos = pasta.path_join("favoritos.json")
	var desfazer: Variant = load("res://testes/testar.gd").DesfazerFalso.new()
	painel.undo = desfazer
	_raiz.add_child(painel)
	painel.ao_abrir()
	var base := bases[0]
	painel.escolher_perfil("chama", "lider")
	painel.sortear_com(12)
	var adulta := painel.receita.para_dicionario()
	_ok(not painel._caixa_crianca.disabled and not painel._aviso_crianca.visible, "a opção Criança está ligada")
	painel.marcar_crianca(true)
	var crianca := painel.receita.para_dicionario()
	_ok(_problema(painel.receita).is_empty() and painel._caixa_crianca.button_pressed, "marcar: %s" % _problema(painel.receita))
	_ok(painel.previa.personagem() != null and painel._situacao.text.contains("guardadas"), "a criança aparece: %s" % painel._situacao.text)
	_ok(painel._linhas_ficha["profissao"]["texto"].placeholder_text == "Afazer" and painel._lista_emblemas.disabled and painel._lista_perfis.disabled
		and not painel._campo_etiquetas.editable, "afazer no lugar da profissão; emblema, perfil e etiquetas desligados")
	desfazer.desfazer()
	_ok(painel.receita.para_dicionario() == adulta and not painel._caixa_crianca.button_pressed, "um Ctrl+Z volta a adulta igual")
	desfazer.refazer()
	_ok(painel.receita.para_dicionario() == crianca, "refazer")

	# As listas só mostram o que serve; trocar de peça à mão.
	var de_fora := PackedStringArray()
	for encaixe: String in painel._linhas_pecas:
		var lista: OptionButton = painel._linhas_pecas[encaixe]["lista"]
		for i: int in range(1, lista.item_count):
			if not painel._catalogo.serve(lista.get_item_metadata(i), true):
				de_fora.append(lista.get_item_metadata(i))
	_ok(de_fora.is_empty() and painel._linhas_pecas["cima"]["lista"].item_count == 5, "listas só com peça infantil: %s" % ", ".join(de_fora))
	for encaixe: String in ["cima", "baixo", "calcado", "vestido", "conjunto", "cabeca", "ombros"]:
		for peca: CatalogoPecas.Peca in painel._catalogo.do_encaixe(encaixe):
			if peca.infantil:
				continue
			painel.vestir(encaixe, peca.id)
			_ok(painel.receita.para_dicionario() == crianca, "vestir %s à mão é recusado" % peca.id)
	painel.vestir("cima", "cima_f71")
	painel.vestir("baixo", "baixo_f72")
	for encaixe: String in ["cima", "baixo", "calcado", "vestido"]:
		painel.vestir(encaixe, "")
		_ok(_problema(painel.receita).is_empty() and painel.previa.personagem() != null, "tirar %s não deixa a criança sem roupa: %s" % [encaixe, painel.receita.pecas])
	painel.vestir("vestido", "vestido_f71")
	_ok(_problema(painel.receita).is_empty() and painel.receita.pecas.has("vestido") and not painel.receita.pecas.has("cima"), "pôr vestido")
	painel.vestir("cima", "cima_f72")
	_ok(_problema(painel.receita).is_empty() and painel.receita.pecas.get("cima") == "cima_f72" and painel._situacao.text.contains("não fica sem roupa"),
		"cima no lugar do vestido: entra a parte de baixo: %s" % painel._situacao.text)
	for i: int in 6:
		painel.passar_peca("calcado", 1)
		painel.passar_peca("cima", -1)
		_ok(_problema(painel.receita).is_empty(), "passar as peças com as setas")
	painel.vestir("cabelo", "")
	_ok(painel.previa.personagem() != null, "criança sem cabelo escolhido ainda aparece")

	# O resto que é de adulto, à mão.
	painel.mudar_emblema("desenho", "chama")
	painel.escolher_perfil("guarda")
	painel.escrever_etiquetas("temida")
	painel.mudar_forma("corpo_busto", 1.0)
	painel.mudar_altura(1.05)
	painel.mudar_idade("velho")
	painel.usar_modulo("equipamento")
	painel.preencher_modulo("equipamento", "mao_direita", "Espada")
	painel.escrever_ficha("profissao", "mercadora")
	_ok(_problema(painel.receita).is_empty(), "nada de adulto entra à mão: %s" % _problema(painel.receita))
	painel.escrever_ficha("profissao", "aprende a assobiar")
	_ok(painel.receita.ficha["profissao"] == "aprende a assobiar", "o afazer escrito à mão fica")
	for semente: int in 10:
		painel.sortear_com(semente)
		_ok(_problema(painel.receita).is_empty() and painel.previa.personagem() != null, "sortear na aba: %s" % _problema(painel.receita))
	painel.marcar_crianca(false)
	_ok(painel.receita.para_dicionario()["pecas"] == adulta["pecas"] and painel.receita.perfil == "chama"
		and painel.receita.para_dicionario()["emblema"] == adulta["emblema"] and painel.receita.para_dicionario()["formas"] == adulta["formas"],
		"desligar traz a adulta como era")
	painel.vestir("cima", "cima_f71")
	_ok(painel.receita.pecas.get("cima", "") != "cima_f71", "adulto não veste peça infantil à mão")
	var de_adulto: OptionButton = painel._linhas_pecas["cima"]["lista"]
	_ok(de_adulto.item_count > 5 and range(1, de_adulto.item_count).all(func(i: int) -> bool:
		return painel._catalogo.serve(de_adulto.get_item_metadata(i), false)), "nem a vê na lista")

	# Arquivo mexido por fora, com a roupa incompleta: a prévia fica vazia e diz por quê.
	painel.marcar_crianca(true)
	var caminho := pasta.path_join("nina.npc.json")
	painel.salvar_receita(caminho)
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(caminho))
	d["pecas"] = {"cabelo": base.cabelos_infantis[0], "cima": _de_adulto(base, "cima"), "baixo": "baixo_f71"}
	var arquivo := FileAccess.open(caminho, FileAccess.WRITE)
	arquivo.store_string(JSON.stringify(d, "\t"))
	arquivo.close()
	painel.verificar_arquivo()
	_ok(painel.receita.e_crianca() and painel.previa.personagem() == null and painel._situacao.text.contains("roupa infantil completa"),
		"arquivo com roupa incompleta: a prévia fica vazia: %s" % painel._situacao.text)
	# Comparação com uma criança sem roupa de um lado.
	painel.fixar(0)
	painel.comparar(true)
	_ok(painel.comparador.previas[0].personagem() == null and painel.comparador.previas[1].personagem() == null, "nem a comparação mostra")
	painel.comparar(false)
	_ok(await painel.tirar_retrato() == "", "nem foto sai")
	painel.vestir("cima", "cima_f73")
	_ok(_problema(painel.receita).is_empty() and painel.previa.personagem() != null, "vestir uma peça completa o resto e ela volta a aparecer")

	# Aba Lote.
	painel.lote._crianca.button_pressed = true
	_ok(painel.lote._perfil.disabled and not painel.lote._etiquetas.editable, "lote de crianças: sem perfil nem etiquetas")
	painel.lote._quantidade.value = 6
	painel.lote._semente.text = "5"
	painel.lote.gerar()
	if painel.lote.gerando():
		await painel.lote.terminou
	var do_lote: Array = painel.lote.itens().map(func(item: Dictionary) -> String: return _problema(item["receita"]))
	_ok(do_lote.size() == 6 and do_lote.all(func(p: String) -> bool: return p.is_empty()), "aba Lote: %s" % [do_lote])
	await _raiz.get_tree().process_frame
	painel.free()
	for nome: String in DirAccess.get_files_at(pasta):
		DirAccess.remove_absolute(pasta.path_join(nome))
	DirAccess.remove_absolute(pasta)
	blocos += 1
