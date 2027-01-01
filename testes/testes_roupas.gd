extends RefCounted
## Testes da A18.0: sementes antigas iguais, trajes por época do catálogo, as peças feitas por nós, os itens nos
## pontos de encaixe e o emblema de guilda.
## Chamado pelo testar.gd, ou sozinho por testar_roupas.gd.

const Apoio := preload("res://testes/apoio.gd")
const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const PerfilDeBase := preload("res://addons/fabrica_personagens/nucleo/perfil_de_base.gd")
const PerfilDeSorteio := preload("res://addons/fabrica_personagens/nucleo/perfil_de_sorteio.gd")
const CatalogoPecas := preload("res://addons/fabrica_personagens/nucleo/catalogo_pecas.gd")
const ReceitaNpc := preload("res://addons/fabrica_personagens/nucleo/receita_npc.gd")
const Sorteador := preload("res://addons/fabrica_personagens/nucleo/sorteador.gd")
const CarregadorModelo := preload("res://addons/fabrica_personagens/nucleo/carregador_modelo.gd")
const Montador := preload("res://addons/fabrica_personagens/nucleo/montador.gd")
const AjusteCabelo := preload("res://addons/fabrica_personagens/nucleo/ajuste_cabelo.gd")
const Itens := preload("res://addons/fabrica_personagens/nucleo/itens.gd")
const Emblemas := preload("res://addons/fabrica_personagens/nucleo/emblemas.gd")
const Dna := preload("res://addons/fabrica_personagens/nucleo/dna.gd")

const BLOCOS := 5
## O que o catálogo 1 dava antes da A18.0 (200 sementes, livre + os 8 perfis de então), por base. Se isto
## mudar, o NPC salvo só com a semente vira outro: não troque o número, ache o que mudou.
const RESUMO_DO_CATALOGO_1 := {
	"vroid_feminino": "1800 c858163a1fb408533956c8a2532b67bf",
	"vroid_masculino": "1800 7b03c130a21cd92efe7f2b92d9459ee3",
}
const PERFIS_DO_CATALOGO_1: Array[String] = ["campones", "artesao", "nobre", "guarda", "heroi guerreiro",
	"heroi arqueiro", "heroi mago", "heroi sacerdote"]

var total := 0
var falhas := 0
var blocos := 0


func rodar(bases: Array[PerfilDeBase]) -> void:
	await Apoio.com_os_bonecos(_testar_sementes_antigas)
	_testar_pecas_proprias(bases)
	_testar_cabelo_no_chapeu(bases)
	_testar_itens(bases)
	_testar_emblemas(bases)


func _ok(condicao: bool, texto: String) -> void:
	total += 1
	if not condicao:
		falhas += 1
		print("FALHOU: ", texto)


func _testar_sementes_antigas(bases: Array[PerfilDeBase]) -> void:
	for base: PerfilDeBase in bases:
		var resumo := resumo_das_sementes(base)
		_ok(resumo == RESUMO_DO_CATALOGO_1[base.id], "%s: as sementes do catálogo 1 mudaram (%s)" % [base.id, resumo])
	blocos += 1


static func resumo_das_sementes(base: PerfilDeBase) -> String:
	var catalogo := CatalogoPecas.new(base, "res://pasta_que_nao_existe")
	var perfis: Array[PerfilDeSorteio] = [null]
	for nome: String in PERFIS_DO_CATALOGO_1:
		for p: PerfilDeSorteio in Configuracao.carregar_perfis_de_sorteio():
			if " ".join([p.id, p.classe]).strip_edges() == nome:
				perfis.append(p)
	var tudo := PackedStringArray()
	for p: PerfilDeSorteio in perfis:
		for semente: int in 200:
			var r := ReceitaNpc.new()
			r.usar_base(base)
			r.catalogo = 1
			var d: Dictionary = Sorteador.sortear(r, semente * 7919, catalogo, p).para_dicionario()
			tudo.append(JSON.stringify([d.get("pecas"), d.get("cores"), d.get("ficha")], "", true))
	return "%d %s" % [tudo.size(), "\n".join(tudo).md5_text()]


## Cada peça feita por nós: está no catálogo e no registro, veste sem aviso no esqueleto da base, recebe a cor
## da roupa, esconde pele e não repete número de peça do VRoid.
func _testar_pecas_proprias(bases: Array[PerfilDeBase]) -> void:
	var lista: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://ferramentas/blender/pecas_proprias.json"))
	for base: PerfilDeBase in bases:
		var catalogo := CatalogoPecas.new(base, Configuracao.pasta_personagens())
		var minhas: Array = lista["pecas"].filter(func(p: Dictionary) -> bool:
			return p["nome"].contains("_" + base.sexo) and not p.get("so_propria", false))
		for p: Dictionary in minhas:
			_ok(catalogo.versoes.conhece_peca(base.id, p["nome"]), "%s: fora do versoes.json" % p["nome"])
		if not catalogo.erro.is_empty() or not CarregadorModelo.falta_importador().is_empty():
			continue
		var montador := Montador.new(catalogo)
		for p: Dictionary in minhas:
			var id: String = p["nome"]
			var peca := catalogo.peca(id)
			_ok(peca != null, "%s: não está no catálogo (rode costura.py)" % id)
			if peca == null:
				continue
			var r := ReceitaNpc.new()
			r.usar_base(base)
			# Peça infantil só aparece na criança, e com a roupa completa.
			if peca.infantil:
				r.idade = "crianca"
				for encaixe: String in ["cima", "baixo", "calcado"]:
					r.vestir(encaixe, "%s_%s71" % [encaixe, base.sexo], base)
			r.vestir(peca.encaixe, id, base)
			r.cores["roupa"] = Color("8fa6cc")
			Apoio.vestir_o_que_falta(r, base)
			var npc := montador.montar(r)
			_ok(npc != null and montador.avisos.is_empty(), "%s: montou sem aviso: %s" % [id, montador.avisos])
			var malha := npc.find_child(id, true, false) as MeshInstance3D
			_ok(malha != null and malha.skin != null, "%s: malha com pesos" % id)
			if malha != null:
				var esqueleto := malha.get_parent() as Skeleton3D
				var faltam := range(malha.skin.get_bind_count()).filter(func(i: int) -> bool:
					return esqueleto.find_bone(malha.skin.get_bind_name(i)) < 0)
				_ok(faltam.is_empty(), "%s: ossos fora da base: %d" % [id, faltam.size()])
				# O pano recebe a cor da roupa; metal, couro e palha ("_FIXO") ficam da própria cor.
				for s: int in malha.mesh.get_surface_count():
					var original := malha.mesh.surface_get_material(s)
					var tinta := malha.get_surface_override_material(s) as ShaderMaterial
					if original.resource_name.contains("_CLOTH"):
						_ok(tinta != null and tinta.next_pass != null, "%s: recebe a cor da roupa, com contorno MToon" % id)
					else:
						# Na base própria a cor pode vir numa cópia do material, com a tinta que ele já tinha.
						_ok(original.resource_name.contains("_FIXO") and (tinta == null or (base.entrega and tinta.get_shader_parameter(&"_Color")
							== (original as ShaderMaterial).get_shader_parameter(&"_Color"))), "%s: %s não muda de cor" % [id, original.resource_name])
			npc.free()
	blocos += 1


## Chapéu, capuz e elmo não brigam com o cabelo: todo penteado cabe dentro da peça, a malha original não muda e
## o que está fora do alcance dela (as pontas do cabelo comprido) fica igual.
func _testar_cabelo_no_chapeu(bases: Array[PerfilDeBase]) -> void:
	for base: PerfilDeBase in bases:
		var catalogo := CatalogoPecas.new(base, Configuracao.pasta_personagens())
		if not catalogo.erro.is_empty() or not CarregadorModelo.falta_importador().is_empty():
			continue
		var montador := Montador.new(catalogo)
		var chapeus := catalogo.do_encaixe("cabeca")
		_ok(chapeus.size() >= 4, "%s: chapéus no catálogo: %d" % [base.id, chapeus.size()])
		for i: int in chapeus.size():
			var chapeu: CatalogoPecas.Peca = chapeus[i]
			if chapeu.id in ["cabeca_f56", "cabeca_m56"]:  # o lenço só cobre o rosto: não aperta o cabelo
				_ok(chapeu.cabelo.is_empty() and not chapeu.rotulo.is_empty(), "%s: tem nome e deixa o cabelo como está" % chapeu.id)
				continue
			_ok(AjusteCabelo.serve(chapeu.cabelo), "%s: diz o espaço do cabelo" % chapeu.id)
			_ok(not chapeu.rotulo.is_empty(), "%s: tem nome para mostrar" % chapeu.id)
			for cabelo: CatalogoPecas.Peca in catalogo.do_encaixe("cabelo"):
				var antes := _cabelo_vestido(montador, base, [cabelo.id])
				var depois := _cabelo_vestido(montador, base, [cabelo.id, chapeu.id])
				# Na passagem macia junto da borda, uns poucos fios ficam no meio do caminho.
				var sobras := _sobras(depois, chapeu.cabelo)
				_ok(sobras <= depois.size() * 0.01, "%s com %s: %d de %d pontos do cabelo para fora" % [
					chapeu.id, cabelo.id, sobras, depois.size()])
				var de_novo := _cabelo_vestido(montador, base, [cabelo.id])
				_ok(antes == de_novo, "%s com %s: o cabelo sem chapéu mudou" % [chapeu.id, cabelo.id])
	blocos += 1


## Pontos visíveis do cabelo do NPC montado com estas peças.
func _cabelo_vestido(montador: Montador, base: PerfilDeBase, ids: Array[String]) -> PackedVector3Array:
	var r := ReceitaNpc.new()
	r.usar_base(base)
	for id: String in ids:
		r.vestir(montador.catalogo.peca(id).encaixe, id, base)
	var npc := montador.montar(r)
	var pontos := PackedVector3Array()
	for malha: MeshInstance3D in npc.find_children("*", "MeshInstance3D", true, false):
		if not str(malha.name).to_lower().contains("hair") and not str(malha.name).begins_with(ids[0]):
			continue
		for s: int in malha.mesh.get_surface_count():
			var partes := malha.mesh.surface_get_arrays(s)
			for i: int in partes[Mesh.ARRAY_INDEX]:
				pontos.append(partes[Mesh.ARRAY_VERTEX][i])
	npc.free()
	return pontos


static func _sobras(pontos: PackedVector3Array, ajuste: Dictionary) -> int:
	var fora := 0
	var centro := AjusteCabelo._vetor(ajuste["centro"])
	var raios := AjusteCabelo._vetor(ajuste["raios"])
	var ponto := AjusteCabelo._vetor(ajuste["plano"][0])
	var normal := AjusteCabelo._vetor(ajuste["plano"][1]).normalized()
	# Abaixo da borda da peça o cabelo já saiu dela: ali ele cai solto.
	var borda: float = ajuste["some"][0][1] if ajuste.has("some") else -INF
	for p: Vector3 in pontos:
		if p.y > borda and (p - ponto).dot(normal) > 0.02 and ((p - centro) / raios).length() > 1.02:
			fora += 1
	return fora


## Itens dos módulos na prévia: os pontos são dado da base, o texto do campo acha o item, e ele vai preso no osso.
func _testar_itens(bases: Array[PerfilDeBase]) -> void:
	var itens := Itens.new()
	_ok(itens.erros.is_empty() and itens.itens.size() >= 18, "itens lidos: %d %s" % [itens.itens.size(), itens.erros])
	for par: Array in [["Espada", "espada"], ["Espada velha do avô, que ainda corta muito bem", "espada"], ["ESCUDO REDONDO", "broquel"],
			["Escudo do sol", "escudo"], ["Chapéu de mago", "chapeu_de_mago"], ["bastão torto", "cajado"], ["Anel", ""], ["", ""],
			["Espadarte", ""]]:
		_ok(itens.achar(par[0]).get("id", "") == par[1], "\"%s\" é %s: %s" % [par[0], par[1], itens.achar(par[0]).get("id", "")])
	for id: String in itens.itens:
		var item := itens.itens[id]
		_ok(item.has("partes") != item.has("peca"), "%s: formas simples ou peça do catálogo" % id)
		if item.has("partes"):
			var tamanho := itens.malha_de(item).get_aabb().size
			_ok(tamanho.length() > 0.1 and tamanho[tamanho.max_axis_index()] < 2.4, "%s: tamanho em metros: %s" % [id, tamanho])
	for base: PerfilDeBase in bases:
		for ponto: String in ["mao_direita", "mao_esquerda", "costas", "cintura", "cintura_direita", "cabeca"]:
			var dados: Dictionary = base.pontos_de_encaixe.get(ponto, {})
			_ok(dados.has_all(["osso", "posicao", "acima", "frente"]) and absf(dados["acima"].dot(dados["frente"])) < 0.001,
				"%s: ponto %s" % [base.id, ponto])
		for campo: String in base.campos_com_item:
			_ok(base.pontos_de_encaixe.has(base.campos_com_item[campo]), "%s: %s aponta para um ponto" % [base.id, campo])
		var catalogo := CatalogoPecas.new(base, Configuracao.pasta_personagens())
		if not catalogo.erro.is_empty() or not CarregadorModelo.falta_importador().is_empty():
			continue
		_testar_itens_presos(Montador.new(catalogo), base)
	blocos += 1


func _testar_itens_presos(montador: Montador, base: PerfilDeBase) -> void:
	var sem := ReceitaNpc.new()
	sem.usar_base(base)
	Apoio.vestir_o_que_falta(sem, base)
	var campos := {"mao_direita": "Espada", "mao_esquerda": "Escudo", "capa": "Mochila", "cabeca_topo": "Elmo", "botas": "Espada"}
	var com := _com_campos(sem, campos)
	_ok(montador.muda(sem, com) and not montador.muda(com, _com_campos(sem, campos)), "%s: item novo pede montar de novo" % base.id)
	_ok(not montador.muda(sem, _com_campos(sem, {"botas": "Botas", "capa": "Xale"})), "%s: o que não aparece não pede" % base.id)
	var limpo := montador.montar(sem)
	_ok(limpo.find_children("Encaixe_*", "BoneAttachment3D", true, false).is_empty(), "%s: sem equipamento, nada preso" % base.id)
	limpo.free()
	var npc := montador.montar(com)
	var esqueleto := npc.find_child(base.nome_esqueleto, true, false) as Skeleton3D
	_ok(montador.avisos.is_empty() and npc.find_child("cabeca_%s53*" % base.sexo, true, false) != null
		and not com.pecas.has("cabeca"), "%s: o elmo é vestido sem entrar na receita: %s" % [base.id, montador.avisos])
	_ok(npc.find_children("Encaixe_*", "BoneAttachment3D", true, false).size() == 3, "%s: três itens presos" % base.id)
	for caso: Array in [["mao_direita", "RightHand", "espada"], ["mao_esquerda", "LeftLowerArm", "escudo"], ["capa", "UpperChest", "mochila"]]:
		var preso := npc.find_child("Encaixe_" + caso[0], true, false) as BoneAttachment3D
		_ok(preso != null and preso.bone_name == caso[1] and preso.get_child(0).name == "Item_" + caso[2], "%s: %s" % [base.id, caso])
	# Em repouso, a espada fica na mão com a ponta para a frente do personagem.
	var mao := esqueleto.find_bone("RightHand")
	var lugar := esqueleto.get_bone_global_rest(mao) * Itens.no_osso(base, esqueleto, "mao_direita")
	_ok(lugar.basis.y.is_equal_approx(Vector3.BACK) and lugar.basis.determinant() > 0.99
		and lugar.origin.distance_to(esqueleto.get_bone_global_rest(mao).origin) < 0.12, "%s: a mão segura no lugar: %s" % [base.id, lugar])
	var dedo := esqueleto.find_bone("RightIndexProximal")
	_ok(not esqueleto.get_bone_pose_rotation(dedo).is_equal_approx(esqueleto.get_bone_rest(dedo).basis.get_rotation_quaternion()),
		"%s: a mão se fecha" % base.id)
	npc.free()
	# O chapéu escolhido na receita vale mais que o do módulo.
	com.pecas["cabeca"] = "cabeca_%s51" % base.sexo
	npc = montador.montar(com)
	_ok(npc.find_child("cabeca_%s51*" % base.sexo, true, false) != null and npc.find_child("cabeca_%s53*" % base.sexo, true, false) == null,
		"%s: o capuz da receita vale mais que o elmo do módulo" % base.id)
	npc.free()
	# Criança: nem arma, nem peça que o catálogo não marca como infantil; o livro pode.
	var crianca := _com_campos(sem, {"mao_direita": "Espada", "mao_esquerda": "Livro", "cabeca_topo": "Elmo"})
	crianca.idade = "crianca"
	crianca.pecas = {"cabelo": base.cabelos_infantis[0], "cima": "cima_%s71" % base.sexo, "baixo": "baixo_%s71" % base.sexo,
		"calcado": "calcado_%s71" % base.sexo}
	npc = montador.montar(crianca)
	_ok(npc.find_child("Encaixe_mao_direita", true, false) == null and npc.find_child("Encaixe_mao_esquerda", true, false) != null
		and npc.find_child("cabeca_*", true, false) == null, "%s: criança só com o livro" % base.id)
	npc.free()


static func _com_campos(de: ReceitaNpc, campos: Dictionary) -> ReceitaNpc:
	var r: ReceitaNpc = ReceitaNpc.de_dicionario(de.para_dicionario())
	r.modulos["equipamento"] = {"versao": 1, "campos": campos}
	return r


## Emblema: dado na receita (que sem ele fica igual a antes), desenho nas cores pedidas e remendo preso à roupa.
func _testar_emblemas(bases: Array[PerfilDeBase]) -> void:
	var emblemas := Emblemas.new()
	_ok(emblemas.erros.is_empty() and emblemas.desenhos.size() >= 7, "emblemas lidos: %d %s" % [emblemas.desenhos.size(), emblemas.erros])
	for id: String in emblemas.desenhos:
		var figura := emblemas.imagem({"desenho": id, "cor_1": "#ff0000", "cor_2": "#0000ff"}, 64)
		_ok(figura != null and figura.get_size() == Vector2i(64, 64) and figura.get_pixel(0, 63).a < 0.1, "%s: vira imagem" % id)
		var vistas := {}
		for i: int in 64 * 64 if figura != null else 0:
			var c := figura.get_pixel(i % 64, i / 64)
			if c.a > 0.99:
				vistas[c.to_html(false)] = true
		_ok(vistas.has("ff0000") and vistas.has("0000ff") and not vistas.has("000000"), "%s: nas duas cores pedidas" % id)
	_ok(emblemas.achar("Árvore").get("id") == "arvore" and emblemas.achar("dragão").is_empty(), "acha pelo nome")
	_ok(emblemas.cor({"desenho": "lua"}, "cor_2") == Color.html(emblemas.desenhos["lua"]["cor_2"]), "sem cor na receita, a do desenho")

	for base: PerfilDeBase in bases:
		_ok(base.lugares_de_emblema.has_all(["peito", "ombro", "costas"]), "%s: lugares do emblema" % base.id)
		var r := ReceitaNpc.new()
		r.usar_base(base)
		_ok(not r.para_dicionario().has("emblema"), "sem emblema, o arquivo não ganha campo")
		r.emblema = {"desenho": "lua", "lugar": "costas", "cor_1": "#102030"}
		var volta: ReceitaNpc = ReceitaNpc.de_dicionario(r.para_dicionario())
		_ok(volta.emblema == r.emblema and volta.avisos.is_empty() and volta.desconhecidos.is_empty(), "%s: ida e volta do emblema" % base.id)
		var do_dna: ReceitaNpc = Dna.decodificar(Dna.codificar(r, bases), bases)["receita"]
		_ok(do_dna != null and do_dna.emblema == r.emblema, "%s: o DNA leva o emblema" % base.id)
		var estragada := r.para_dicionario()
		estragada["emblema"] = "lua"
		_ok(ReceitaNpc.de_dicionario(estragada).avisos.size() == 1, "%s: emblema fora do formato avisa" % base.id)
		var catalogo := CatalogoPecas.new(base, Configuracao.pasta_personagens())
		if catalogo.erro.is_empty() and CarregadorModelo.falta_importador().is_empty():
			_testar_emblema_na_roupa(Montador.new(catalogo), base, r)
	blocos += 1


func _testar_emblema_na_roupa(montador: Montador, base: PerfilDeBase, r: ReceitaNpc) -> void:
	# Na base própria ninguém fica sem roupa: o montador veste antes de pôr o emblema.
	if not base.entrega:
		montador.montar(r).free()
		_ok(montador.avisos.size() == 1 and montador.avisos[0].contains("não há roupa"), "%s: sem roupa, avisa: %s" % [base.id, montador.avisos])
	r.vestir("vestido", "vestido_%s51" % base.sexo, base)
	Apoio.vestir_o_que_falta(r, base)
	for lugar: String in base.lugares_de_emblema:
		r.emblema["lugar"] = lugar
		var npc := montador.montar(r)
		var no := npc.find_child("Emblema", true, false) as MeshInstance3D
		_ok(no != null and montador.avisos.is_empty(), "%s: emblema em %s: %s" % [base.id, lugar, montador.avisos])
		if no == null:
			npc.free()
			continue
		var partes := no.mesh.surface_get_arrays(0)
		var dados: Dictionary = base.lugares_de_emblema[lugar]
		var normal := Vector3.ZERO
		for n: Vector3 in partes[Mesh.ARRAY_NORMAL]:
			normal += n
		_ok(normal.normalized().dot(-dados["olhar"]) > 0.6, "%s: %s: virado para fora" % [base.id, lugar])
		var pesos_certos := true
		for i: int in range(0, partes[Mesh.ARRAY_WEIGHTS].size(), 4):
			var soma: float = partes[Mesh.ARRAY_WEIGHTS][i] + partes[Mesh.ARRAY_WEIGHTS][i + 1] + partes[Mesh.ARRAY_WEIGHTS][i + 2] + partes[Mesh.ARRAY_WEIGHTS][i + 3]
			pesos_certos = pesos_certos and absf(soma - 1.0) < 0.01
		_ok(pesos_certos and no.skin != null and no.skin.get_bind_count() > 0, "%s: %s: anda com a roupa" % [base.id, lugar])
		if lugar == base.lugares_de_emblema.keys()[0]:
			var outra: ReceitaNpc = ReceitaNpc.de_dicionario(r.para_dicionario())
			outra.emblema["cor_1"] = "#aabbcc"
			var antes := no.material_override
			montador.repintar(npc, outra)
			_ok(not montador.muda(r, outra) and no.material_override != antes, "%s: trocar a cor só repinta" % base.id)
			outra.emblema["lugar"] = "costas"
			_ok(montador.muda(r, outra), "%s: trocar o lugar monta de novo" % base.id)
		npc.free()
	r.emblema = {"desenho": "dragão"}
	montador.montar(r).free()
	_ok(montador.avisos.size() == 1 and montador.avisos[0].contains("dragão"), "%s: desenho desconhecido avisa" % base.id)
