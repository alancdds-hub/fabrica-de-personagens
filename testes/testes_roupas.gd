extends RefCounted
## Testes da A18.0: sementes antigas iguais, trajes por época do catálogo e as peças feitas por nós.
## Chamado pelo testar.gd, ou sozinho por testar_roupas.gd.

const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const PerfilDeBase := preload("res://addons/fabrica_personagens/nucleo/perfil_de_base.gd")
const PerfilDeSorteio := preload("res://addons/fabrica_personagens/nucleo/perfil_de_sorteio.gd")
const CatalogoPecas := preload("res://addons/fabrica_personagens/nucleo/catalogo_pecas.gd")
const ReceitaNpc := preload("res://addons/fabrica_personagens/nucleo/receita_npc.gd")
const Sorteador := preload("res://addons/fabrica_personagens/nucleo/sorteador.gd")
const CarregadorModelo := preload("res://addons/fabrica_personagens/nucleo/carregador_modelo.gd")
const Montador := preload("res://addons/fabrica_personagens/nucleo/montador.gd")
const AjusteCabelo := preload("res://addons/fabrica_personagens/nucleo/ajuste_cabelo.gd")

const BLOCOS := 3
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
	_testar_sementes_antigas(bases)
	_testar_pecas_proprias(bases)
	_testar_cabelo_no_chapeu(bases)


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
		var minhas: Array = lista["pecas"].filter(func(p: Dictionary) -> bool: return p["nome"].contains("_" + base.sexo))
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
			r.vestir(peca.encaixe, id, base)
			r.cores["roupa"] = Color("8fa6cc")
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
						_ok(original.resource_name.contains("_FIXO") and tinta == null, "%s: %s não muda de cor" % [
							id, original.resource_name])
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
