extends RefCounted
## O que os testes dividem: com que base rodar e que peça usar nela.
##
## Desde a BP2.7 os testes rodam na base própria, a dos NPCs que vão para o jogo. A do VRoid, que é só boneco de teste (`--teste` do
## pedido, receita antiga), roda com a mesma suíte e a opção --vroid:
##   godot --headless --path . --script testes/testar.gd -- --vroid
## O que só existe numa delas (sementes dos catálogos 1 a 9, a conferência que barra o VRoid) liga a chave sozinho, com
## `com_os_bonecos`, e roda nos dois jeitos.

const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const PerfilDeBase := preload("res://addons/fabrica_personagens/nucleo/perfil_de_base.gd")
const CatalogoPecas := preload("res://addons/fabrica_personagens/nucleo/catalogo_pecas.gd")
const ReceitaNpc := preload("res://addons/fabrica_personagens/nucleo/receita_npc.gd")
const VersoesCatalogo := preload("res://addons/fabrica_personagens/nucleo/versoes_catalogo.gd")
const Conversor := preload("res://addons/fabrica_personagens/nucleo/conversor_de_receita.gd")
const Dados := preload("res://addons/fabrica_personagens/nucleo/dados.gd")

static var _tabela: Dictionary = {}


## As bases dos testes, mulher e homem. Acerta a chave dos bonecos de teste conforme a linha de comando.
static func bases_dos_testes() -> Array[PerfilDeBase]:
	Configuracao.bonecos_de_teste = OS.get_cmdline_user_args().has("--vroid")
	var bases := bases_da_vez()
	print("TESTES NA BASE: %s" % ", ".join(bases.map(func(b: PerfilDeBase) -> String: return b.id)))
	for base: PerfilDeBase in bases:
		var erro := CatalogoPecas.new(base, Configuracao.pasta_personagens()).erro
		if not erro.is_empty():
			print("AVISO: %s: o que monta modelo é pulado. %s" % [base.id, erro])
	return bases


## As duas bases que valem com a chave como está: as próprias ou, com os bonecos ligados, as do VRoid.
static func bases_da_vez() -> Array[PerfilDeBase]:
	return Configuracao.carregar_bases().filter(func(b: PerfilDeBase) -> bool: return b.entrega != Configuracao.bonecos_de_teste)


## Chama `teste` com as bases do VRoid e a chave ligada, e a devolve como estava.
static func com_os_bonecos(teste: Callable) -> void:
	var antes := Configuracao.bonecos_de_teste
	Configuracao.bonecos_de_teste = true
	await teste.call(bases_da_vez())
	Configuracao.bonecos_de_teste = antes


## A peça de um teste escrito com número do VRoid ("cabelo", "05"): ela mesma ou, na base própria, a que o conversor põe no lugar.
static func peca(base: PerfilDeBase, encaixe: String, numero: String) -> String:
	var id := "%s_%s%s" % [encaixe, base.sexo, numero]
	if not base.entrega:
		return id
	if _tabela.is_empty():
		_tabela = Dados.de_texto(FileAccess.get_file_as_string(Conversor.ARQUIVO))["dados"]["bases"]
	for antiga: Dictionary in _tabela.values():
		if antiga["para"] == base.id and antiga["pecas"].has(id):
			return antiga["pecas"][id]["vira"][encaixe][0]
	return id


## O catálogo de uma receita de teste: o de hoje na base própria, que antes do 10 não tinha roupa no sorteio; 1 na do VRoid.
static func catalogo(base: PerfilDeBase) -> int:
	return VersoesCatalogo.new().atual() if base.entrega else 1


## As duas receitas são a mesma no arquivo? O número lido do texto pode diferir na última casa (0.57), e isso não é outra receita.
static func mesma_receita(a: Dictionary, b: Dictionary) -> bool:
	return JSON.stringify(a) == JSON.stringify(b)


## Veste o que falta para montar sem aviso: na base própria ninguém aparece sem roupa, e o montador avisa quando a põe sozinho.
static func vestir_o_que_falta(r: ReceitaNpc, base: PerfilDeBase) -> void:
	if r.e_crianca():
		return
	for encaixe: String in base.pecas_fixas:
		if not r.pecas.has(encaixe) and not r.pecas.keys().any(func(outro: String) -> bool: return base.conflitam(encaixe, outro)):
			r.pecas[encaixe] = base.pecas_fixas[encaixe]
