extends RefCounted
## Testes das formas de corpo e rosto (A15 e A18): o que a base oferece, os arquivos de cada peça, o zero intocado
## e o corpo, a roupa, o rosto e os itens andando juntos.
## Chamado pelo testar.gd, ou sozinho por testar_formas.gd. As fotos ficam em foto_formas.gd.

const Apoio := preload("res://testes/apoio.gd")
const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const PerfilDeBase := preload("res://addons/fabrica_personagens/nucleo/perfil_de_base.gd")
const CatalogoPecas := preload("res://addons/fabrica_personagens/nucleo/catalogo_pecas.gd")
const ReceitaNpc := preload("res://addons/fabrica_personagens/nucleo/receita_npc.gd")
const CarregadorModelo := preload("res://addons/fabrica_personagens/nucleo/carregador_modelo.gd")
const Montador := preload("res://addons/fabrica_personagens/nucleo/montador.gd")
const Formas := preload("res://addons/fabrica_personagens/nucleo/formas.gd")
const Dna := preload("res://addons/fabrica_personagens/nucleo/dna.gd")

const BLOCOS := 4
## Quantas formas de corpo e de rosto cada base tem.
const DO_VROID: Array[int] = [9, 6]
const DA_PROPRIA: Array[int] = [11, 13]

var total := 0
var falhas := 0
var blocos := 0


func rodar(bases: Array[PerfilDeBase]) -> void:
	_testar_perfil(bases)
	_testar_valores(bases)
	_testar_arquivos(bases)
	_testar_montagem(bases)


func _ok(condicao: bool, texto: String) -> void:
	total += 1
	if not condicao:
		falhas += 1
		print("FALHOU: ", texto)


func _testar_perfil(bases: Array[PerfilDeBase]) -> void:
	for base: PerfilDeBase in bases:
		var do_rosto := 0
		for forma: String in base.formas:
			var dados: Dictionary = base.formas[forma]
			_ok(dados.has_all(["nome", "grupo", "minimo", "maximo", "menos", "mais"]), "%s: %s completa" % [base.id, forma])
			_ok(forma.begins_with(str(dados["grupo"]) + "_") and str(dados["grupo"]) in ["corpo", "rosto"], "%s: grupo de %s" % [base.id, forma])
			_ok(not str(dados["nome"]).is_empty() and not str(dados["nome"]).contains("_")
				and dados["menos"] != dados["mais"], "%s: %s tem nome para mostrar" % [base.id, forma])
			var limites := base.limites_da_forma(forma)
			_ok(limites.x < 0.0 and limites.y > 0.0 and limites.x >= -1.0 and limites.y <= 1.0, "%s: limites de %s" % [base.id, forma])
			do_rosto += int(dados["grupo"] == "rosto")
		var esperadas := DA_PROPRIA if base.entrega else DO_VROID
		_ok(do_rosto == esperadas[1] and base.formas.size() - do_rosto == esperadas[0], "%s: %d formas de corpo e %d de rosto: %d" % ([base.id] + esperadas + [base.formas.size()]))
		_ok(base.limites_da_forma("nada") == Vector2.ZERO, "%s: forma que não existe não anda" % base.id)
	blocos += 1


func _testar_valores(bases: Array[PerfilDeBase]) -> void:
	for base: PerfilDeBase in bases:
		var r := ReceitaNpc.new()
		r.usar_base(base)
		_ok(Formas.valores_de(r, base).is_empty(), "%s: receita sem forma" % base.id)
		r.formas = {"corpo_peso": -1.0, "corpo_quadril": 0.0, "rosto_fino": 0.5, "peso": 0.25}
		_ok(Formas.valores_de(r, base) == ({"corpo_peso": base.limites_da_forma("corpo_peso").x, "rosto_fino": 0.5} as Dictionary[String, float]),
			"%s: prende no limite e pula a zerada e a desconhecida: %s" % [base.id, Formas.valores_de(r, base)])
		var volta: ReceitaNpc = ReceitaNpc.de_dicionario(r.para_dicionario())
		_ok(volta.formas == r.formas and volta.avisos.is_empty(), "%s: a receita guarda todas, até a desconhecida" % base.id)
		var do_dna: ReceitaNpc = Dna.decodificar(Dna.codificar(r, bases), bases)["receita"]
		_ok(do_dna != null and Formas.valores_de(do_dna, base).keys() == Formas.valores_de(r, base).keys()
			and absf(do_dna.formas["rosto_fino"] - 0.5) < 0.01, "%s: o DNA leva as formas" % base.id)
		r.idade = "crianca"
		_ok(Formas.valores_de(r, base).is_empty(), "%s: criança não usa forma de adulto" % base.id)
	blocos += 1


## Toda peça do catálogo tem o arquivo de formas, da mesma versão e feito para a malha que está em uso.
func _testar_arquivos(bases: Array[PerfilDeBase]) -> void:
	for base: PerfilDeBase in bases:
		var catalogo := CatalogoPecas.new(base, Configuracao.pasta_personagens())
		if not catalogo.erro.is_empty() or not CarregadorModelo.falta_importador().is_empty():
			continue
		var formas := Formas.new()
		var corpo: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(catalogo.caminho_formas_do_corpo()))
		# O arquivo da base própria não traz limites: os dela saem do mesmo lugar que os da tela (medidas_corpo.py).
		for forma: String in base.formas if not base.entrega else {}:
			var limites: Array = corpo["limites"].get(forma, [0.0, 0.0])
			_ok(limites[0] <= base.limites_da_forma(forma).x + 0.0001 and limites[1] >= base.limites_da_forma(forma).y - 0.0001,
				"%s: %s conferida na cópia até os limites da tela: %s" % [base.id, forma, limites])
		var lugares := {catalogo.caminho_formas_do_corpo(): catalogo.caminho_corpo()}
		for encaixe: String in base.encaixes:
			for peca: CatalogoPecas.Peca in catalogo.do_encaixe(encaixe):
				# As formas são de adulto: peça infantil não tem (na base própria, o arquivo pode existir, sem nenhuma dentro).
				if peca.infantil:
					_ok(not FileAccess.file_exists(peca.caminho_formas) or (base.entrega and formas._ler(peca.caminho_formas).is_empty()), "%s: peça infantil sem formas" % peca.id)
				elif peca.forma.is_empty():
					lugares[peca.caminho_formas] = peca.caminho
		_ok(lugares.size() >= 33 if base.entrega else lugares.size() == 53, "%s: as peças de adulto e o corpo: %d" % [base.id, lugares.size()])
		for caminho: String in lugares:
			var nome := caminho.get_file()
			_ok(FileAccess.file_exists(caminho), "%s: tem formas" % nome)
			var lidas := formas._ler(caminho)
			# Na base própria, chapéu e cabelo curto que nenhuma forma empurra têm o arquivo vazio.
			var nada_anda := base.entrega and lidas.is_empty() and (nome.begins_with("cabeca_") or nome.begins_with("cabelo_"))
			var modelo := CarregadorModelo.carregar(lugares[caminho], caminho == catalogo.caminho_formas_do_corpo(), 64)
			if modelo == null:
				_ok(false, "%s: abre" % nome)
				continue
			for no: MeshInstance3D in modelo.find_children("*", "MeshInstance3D", true, false):
				for s: int in no.mesh.get_surface_count():
					var chave := Formas._chave(no.mesh, s)
					_ok(lidas.has(chave) or nada_anda, "%s: serve na malha %s" % [nome, chave])
					for forma: String in lidas.get(chave, {}):
						var m: Formas.Movimento = lidas[chave][forma]
						var maior := 0.0
						for p: Vector3 in m.posicoes:
							maior = maxf(maior, p.length())
						# is_finite: um número estragado some com a peça inteira.
						_ok(m.quais.size() == m.posicoes.size() and m.quais.size() == m.normais.size() and is_finite(maior) and maior < (0.14 if base.entrega else 0.12)
							and (m.quais.is_empty() or m.quais[-1] < no.mesh.surface_get_array_len(s)), "%s: %s de até %.3f m" % [nome, forma, maior])
			modelo.free()
	blocos += 1


func _testar_montagem(bases: Array[PerfilDeBase]) -> void:
	for base: PerfilDeBase in bases:
		var catalogo := CatalogoPecas.new(base, Configuracao.pasta_personagens())
		if not catalogo.erro.is_empty() or not CarregadorModelo.falta_importador().is_empty():
			continue
		var montador := Montador.new(catalogo)
		var r := ReceitaNpc.new()
		r.usar_base(base)
		for par: Array in [["cabelo", "05"], ["cima", "05"], ["baixo", "02"], ["calcado", "03"]]:
			r.vestir(par[0], Apoio.peca(base, par[0], par[1]), base)
		Apoio.vestir_o_que_falta(r, base)
		r.modulos["equipamento"] = {"versao": 1, "campos": {"acessorio_1": "Espada"}}
		var limpo := montador.montar(r)
		var antes := _malhas(limpo)
		# Zero, e forma que a base não tem: as mesmas malhas, e nem os arquivos são lidos.
		var zerada: ReceitaNpc = ReceitaNpc.de_dicionario(r.para_dicionario())
		zerada.formas = {"corpo_peso": 0.0, "rosto_nariz": 0.0, "peso": 0.7}
		_ok(not montador.muda(r, zerada), "%s: zero não pede montar de novo" % base.id)
		var zero := montador.montar(zerada)
		_ok(_malhas(zero) == antes and montador.formas._lidas.is_empty(), "%s: com tudo em zero nada muda" % base.id)
		var gorda: ReceitaNpc = ReceitaNpc.de_dicionario(r.para_dicionario())
		gorda.formas = {"corpo_peso": 1.0, "rosto_nariz": 1.0}
		_ok(montador.muda(r, gorda), "%s: forma nova pede montar de novo" % base.id)
		var gordo := montador.montar(gorda)
		var depois := _malhas(gordo)
		_ok(montador.avisos.is_empty() and depois.keys() == antes.keys(), "%s: as mesmas partes: %s" % [base.id, montador.avisos])
		for nome: String in antes:
			_comparar(base, nome, antes[nome], depois.get(nome))
		_ok(_barriga(depois) > _barriga(antes) + 0.01, "%s: a roupa cresce com o corpo: %.3f e %.3f" % [base.id, _barriga(antes), _barriga(depois)])
		var item := limpo.find_child("Item_espada", true, false) as Node3D
		var item_do_gordo := gordo.find_child("Item_espada", true, false) as Node3D
		_ok(item != null and item_do_gordo != null and item.position.distance_to(item_do_gordo.position) > 0.005
			and item.basis.is_equal_approx(item_do_gordo.basis), "%s: a bainha acompanha a cintura" % base.id)
		# A malha guardada continua inteira: quem vem depois sem forma sai igual ao primeiro.
		var de_novo := montador.montar(r)
		_ok(_malhas(de_novo) == antes, "%s: depois do gordo, o de sempre sai igual" % base.id)
		var outro := montador.montar(gorda)
		_ok(_malhas(outro) == depois, "%s: dois NPCs com as mesmas formas dividem as malhas" % base.id)
		for npc: Node3D in [limpo, zero, gordo, de_novo, outro]:
			npc.free()
		_testar_chapeu_e_emblema(montador, base)
	blocos += 1


static func _malhas(npc: Node3D) -> Dictionary[String, Mesh]:
	var malhas: Dictionary[String, Mesh] = {}
	for no: MeshInstance3D in npc.find_children("*", "MeshInstance3D", true, false):
		if not str(no.name).begins_with("Item_"):
			malhas[str(no.name)] = no.mesh
	return malhas


func _comparar(base: PerfilDeBase, nome: String, antes: Mesh, depois: Mesh) -> void:
	if antes == depois:
		return
	_ok(antes.get_surface_count() == depois.get_surface_count(), "%s: %s: superfícies" % [base.id, nome])
	_ok(antes.get_blend_shape_count() == depois.get_blend_shape_count(), "%s: %s: expressões" % [base.id, nome])
	for i: int in antes.get_blend_shape_count():
		if antes.get_blend_shape_name(i) != depois.get_blend_shape_name(i):
			_ok(false, "%s: %s: expressão %d mudou de nome" % [base.id, nome, i])
	for s: int in antes.get_surface_count():
		var a := antes.surface_get_arrays(s)
		var b := depois.surface_get_arrays(s)
		_ok(a[Mesh.ARRAY_INDEX] == b[Mesh.ARRAY_INDEX] and a[Mesh.ARRAY_TEX_UV] == b[Mesh.ARRAY_TEX_UV]
			and a[Mesh.ARRAY_BONES] == b[Mesh.ARRAY_BONES] and a[Mesh.ARRAY_WEIGHTS] == b[Mesh.ARRAY_WEIGHTS]
			and antes.surface_get_material(s) == depois.surface_get_material(s), "%s: %s: só a posição e a normal mudam" % [base.id, nome])
	if antes.get_blend_shape_count() > 0:
		_comparar_expressoes(base, nome, antes as ArrayMesh, depois as ArrayMesh)


## Piscar com o nariz grande: a expressão move cada ponto o mesmo tanto que movia no rosto de sempre.
func _comparar_expressoes(base: PerfilDeBase, nome: String, antes: ArrayMesh, depois: ArrayMesh) -> void:
	_ok(antes.blend_shape_mode == depois.blend_shape_mode, "%s: %s: modo das expressões" % [base.id, nome])
	var maior := 0.0
	var andou := 0.0
	for s: int in antes.get_surface_count():
		var parado_a: PackedVector3Array = antes.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		var parado_b: PackedVector3Array = depois.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		var alvos_a := antes.surface_get_blend_shape_arrays(s)
		var alvos_b := depois.surface_get_blend_shape_arrays(s)
		for i: int in parado_a.size():
			andou = maxf(andou, parado_a[i].distance_to(parado_b[i]))
		for e: int in range(0, alvos_a.size(), 8):
			var alvo_a: PackedVector3Array = alvos_a[e][Mesh.ARRAY_VERTEX]
			var alvo_b: PackedVector3Array = alvos_b[e][Mesh.ARRAY_VERTEX]
			for i: int in parado_a.size():
				maior = maxf(maior, ((alvo_a[i] - parado_a[i]) - (alvo_b[i] - parado_b[i])).length())
	_ok(andou > 0.002 and maior < 0.0001, "%s: %s: o rosto anda %.4f m e a expressão erra %.6f m" % [base.id, nome, andou, maior])


## O ponto da blusa mais para a frente, na altura da barriga.
static func _barriga(malhas: Dictionary[String, Mesh]) -> float:
	var frente := -INF
	for nome: String in malhas:
		if nome.begins_with("cima_"):
			for s: int in malhas[nome].get_surface_count():
				for p: Vector3 in malhas[nome].surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
					if p.y < 1.0:
						frente = maxf(frente, p.z)
	return frente


func _testar_chapeu_e_emblema(montador: Montador, base: PerfilDeBase) -> void:
	var r := ReceitaNpc.new()
	r.usar_base(base)
	for par: Array in [["cabelo", "05"], ["vestido", "51"], ["cabeca", "51"]]:
		r.vestir(par[0], Apoio.peca(base, par[0], par[1]), base)
	Apoio.vestir_o_que_falta(r, base)
	r.emblema = {"desenho": "lua", "lugar": "peito"}
	var limpo := montador.montar(r)
	r.formas = {"corpo_peso": 1.0, "corpo_barriga": 1.0, "rosto_fino": -1.0}
	var gordo := montador.montar(r)
	_ok(montador.avisos.is_empty(), "%s: chapéu e emblema com formas: %s" % [base.id, montador.avisos])
	var antes := limpo.find_child("Emblema", true, false) as MeshInstance3D
	var depois := gordo.find_child("Emblema", true, false) as MeshInstance3D
	_ok(antes != null and depois != null and depois.mesh.get_aabb().end.z > antes.mesh.get_aabb().end.z + 0.002,
		"%s: o emblema vai na roupa que cresceu" % base.id)
	limpo.free()
	gordo.free()
