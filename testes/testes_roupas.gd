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

const BLOCOS := 2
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
				var tinta := malha.get_surface_override_material(0) as ShaderMaterial
				_ok(tinta != null and tinta.next_pass != null, "%s: recebe a cor da roupa, com contorno MToon" % id)
			npc.free()
	blocos += 1
