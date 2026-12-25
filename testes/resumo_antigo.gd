extends RefCounted
## Impressão digital do que o sorteio e as famílias davam ANTES da A16 (formas, idade e altura no sorteio), para
## provar que semente, receita e DNA antigos continuam dando exatamente o mesmo NPC. Usado por testes_corpo.gd e por
## gerar_resumo_antigo.gd (que tirou os números do código de antes).

const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const PerfilDeBase := preload("res://addons/fabrica_personagens/nucleo/perfil_de_base.gd")
const PerfilDeSorteio := preload("res://addons/fabrica_personagens/nucleo/perfil_de_sorteio.gd")
const CatalogoPecas := preload("res://addons/fabrica_personagens/nucleo/catalogo_pecas.gd")
const ReceitaNpc := preload("res://addons/fabrica_personagens/nucleo/receita_npc.gd")
const Sorteador := preload("res://addons/fabrica_personagens/nucleo/sorteador.gd")
const Familia := preload("res://addons/fabrica_personagens/nucleo/familia.gd")
const Dna := preload("res://addons/fabrica_personagens/nucleo/dna.gd")


## Todos os perfis do plugin (e o livre), com e sem região, etiquetas e travas, numa versão do catálogo.
static func sorteios(bases: Array[PerfilDeBase], versao: int) -> String:
	var perfis: Array[PerfilDeSorteio] = [null]
	perfis.append_array(Configuracao.carregar_perfis_de_sorteio())
	var regioes := Configuracao.carregar_regioes()
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	var n := 0
	for base: PerfilDeBase in bases:
		var catalogo := CatalogoPecas.new(base, "res://pasta_que_nao_existe")
		for p: PerfilDeSorteio in perfis:
			for semente: int in 40:
				var r := ReceitaNpc.new()
				r.usar_base(base)
				r.catalogo = versao
				if p != null:
					r.perfil = p.id
					r.classe = p.classe
				if semente % 4 == 1:
					r.por_etiqueta("vaidosa")
				if semente % 5 == 2:
					r.pecas["cabelo"] = "cabelo_%s05" % base.sexo
					r.travar("cabelo", true)
				var regiao = regioes[semente % 3] if semente % 2 == 0 else null
				var s := Sorteador.sortear(r, semente * 7919 + 3, catalogo, p, regiao)
				ctx.update((JSON.stringify(s.para_dicionario(), "", true) + Dna.codificar(s, bases)).to_utf8_buffer())
				n += 1
	return "%d %s" % [n, ctx.finish().hex_encode()]


## Filhos de dois pais (com e sem formas, mesmo sexo e sexos diferentes) numa versão do catálogo.
static func familias(bases: Array[PerfilDeBase], versao: int) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	var n := 0
	for base: PerfilDeBase in bases:
		var catalogo := CatalogoPecas.new(base, "res://pasta_que_nao_existe")
		for semente: int in 30:
			var pais: Array = []
			for i: int in 2:
				var pai := ReceitaNpc.new()
				pai.usar_base(bases[(semente + i) % bases.size()])
				pai.catalogo = versao
				var feito := Sorteador.sortear(pai, semente * 31 + i, CatalogoPecas.new(bases[(semente + i) % bases.size()], "res://pasta_que_nao_existe"))
				if semente % 2 == 0:
					feito.formas = {"corpo_peso": 0.3 - 0.4 * i, "rosto_fino": 0.2 * (semente % 5 - 2)}
				feito.id = "npc_pai%d_%d" % [i, semente]
				pais.append(feito)
			var vazia := ReceitaNpc.new()
			vazia.usar_base(base)
			vazia.catalogo = versao
			var filho := Familia.gerar(vazia, pais, semente * 977 + 5, catalogo, bases)
			ctx.update((JSON.stringify(filho.para_dicionario(), "", true) + Dna.codificar(filho, bases)).to_utf8_buffer())
			n += 1
	return "%d %s" % [n, ctx.finish().hex_encode()]
