@tool
extends RefCounted
## Sorteia nome, profissão e frase pela semente. Usa um gerador próprio, separado do das peças e cores:
## a ficha não muda o que uma semente antiga dá de aparência.

const PerfilDeSorteio := preload("perfil_de_sorteio.gd")
const BancoDeFicha := preload("banco_de_ficha.gd")

const CAMPOS: Array[String] = ["nome", "profissao", "frase"]
## Afasta a semente da ficha da das peças: as sementes de receita vão só até 2^32.
const DESVIO := 1 << 32


## Muda a ficha recebida, menos os campos em "travados". Todo campo tira um número, travado ou não:
## travar o nome e sortear a mesma semente não muda a profissão nem a frase.
static func sortear(ficha: Dictionary, travados: PackedStringArray, semente: int, sexo: String,
		perfil_npc: PerfilDeSorteio, banco: BancoDeFicha, crianca: bool = false) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = semente + DESVIO
	for campo: String in CAMPOS:
		var numero := rng.randi()
		if travados.has(campo):
			continue
		var lista := opcoes(campo, sexo, perfil_npc, banco, crianca)
		if not lista.is_empty():
			ficha[campo] = lista[numero % lista.size()]
			if campo == "nome" and perfil_npc != null and not perfil_npc.sobrenomes.is_empty():
				var sobrenome := perfil_npc.sobrenomes[numero / lista.size() % perfil_npc.sobrenomes.size()]
				ficha[campo] = ("%s %s" % [ficha[campo], sobrenome]).strip_edges()


## O que pode sair num campo. Perfil sem lista própria usa a do banco. Criança tem afazeres, e não profissão.
static func opcoes(campo: String, sexo: String, perfil_npc: PerfilDeSorteio, banco: BancoDeFicha,
		crianca: bool = false) -> PackedStringArray:
	var masculino := sexo == "m"
	if crianca and campo != "nome":
		return banco.afazeres_de_crianca if campo == "profissao" else banco.frases_de_crianca
	match campo:
		"nome":
			return banco.nomes_m if masculino else banco.nomes_f
		"profissao":
			if perfil_npc != null:
				var do_perfil := perfil_npc.profissoes_m if masculino else perfil_npc.profissoes_f
				if not do_perfil.is_empty():
					return do_perfil
			return banco.profissoes_m if masculino else banco.profissoes_f
		"frase":
			if perfil_npc != null and not perfil_npc.frases.is_empty():
				return perfil_npc.frases
			return banco.frases
	return PackedStringArray()
