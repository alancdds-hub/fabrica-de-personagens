@tool
extends RefCounted
## Regra do dono sobre crianças: só vestem peça que o catálogo marca como infantil ("infantil": true no
## catalogo.json) ou um dos cabelos que a base diz que servem aos dois (PerfilDeBase.cabelos_infantis), ficam fora dos
## perfis de sorteio e das formas de adulto, e nunca recebem peça de adulto como quebra-galho. Também não levam
## profissão de adulto, emblema de guilda, etiqueta de personalidade e fama, nem arma ou outro item que não seja
## infantil. SEM ROUPA INFANTIL COMPLETA o montador não monta nem mostra nada (Montador.montar devolve null): a roupa
## faz parte da criança, e o corpo dela nem tem tronco.
##
## A trava vale em todos os caminhos, porque está no que todos usam: ler uma receita (arquivo editado à
## mão, DNA, histórico, favoritos, modo conversa), sortear, gerar lote, montar o modelo e editar na tela.
## Quem sabe aplicar é ReceitaNpc.aplicar_trava_de_crianca(); aqui ficam as listas do que é infantil. O que a pessoa
## tem de adulta não se perde: vai para "guardado" na receita, e volta igual com nucleo/infancia.gd.

const Configuracao := preload("configuracao.gd")
const CatalogoPecas := preload("catalogo_pecas.gd")
const PerfilDeBase := preload("perfil_de_base.gd")
const ValoresModulos := preload("valores_modulos.gd")

## Valor do campo "idade" da receita que liga a trava. Vazio (ou "adulto") = adulto.
const IDADE := "crianca"
const EXPLICACAO := "Falta a roupa infantil completa no catálogo (faça com ferramentas/blender/costura.py --infantis). " + \
	"Sem ela o NPC é adulto: criança só aparece com a roupa infantil completa."

## Na base própria a roupa infantil ainda nem foi feita.
const SEM_CRIANCA_NA_BASE := "Esta base ainda não tem criança nem roupa infantil: chegam na etapa BP2.6 (CAMINHO.md). " + \
	"Até lá, nela só há adultos. A criança existe na base do VRoid, que é só para teste."

const ARQUIVO_DOS_ITENS := "res://addons/fabrica_personagens/nucleo/itens.gd"
const ARQUIVO_DAS_POSES := "res://addons/fabrica_personagens/nucleo/poses.gd"
const ARQUIVO_DOS_DESENHOS := "res://addons/fabrica_personagens/nucleo/desenhos.gd"
const ARQUIVO_DAS_EXPRESSOES := "res://addons/fabrica_personagens/nucleo/expressoes.gd"

## base -> {"selo": o catalogo.json, com a data e o tamanho dele, "ids": {id: true}}
static var _guardadas: Dictionary = {}
static var _itens: RefCounted
static var _profissoes: Dictionary = {}


## Por que a opção Criança está desligada nesta base.
static func explicacao(base: PerfilDeBase) -> String:
	return SEM_CRIANCA_NA_BASE if base != null and base.entrega else EXPLICACAO


## As peças infantis do catálogo da base (id -> true). Base que não existe, ou sem catálogo: nenhuma.
static func infantis_da_base(base_id: String) -> Dictionary:
	for base: PerfilDeBase in Configuracao.carregar_bases():
		if base.id != base_id:
			continue
		var pasta := Configuracao.pasta_personagens()
		var arquivo := pasta.path_join(base.pasta).path_join(base.arquivo_catalogo)
		var selo := arquivo
		if FileAccess.file_exists(arquivo):
			selo += "|%d|%d" % [FileAccess.get_modified_time(arquivo), FileAccess.get_size(arquivo)]
		if not _guardadas.has(base_id) or _guardadas[base_id]["selo"] != selo:
			_guardadas[base_id] = {"selo": selo, "ids": CatalogoPecas.new(base, pasta).infantis()}
		return _guardadas[base_id]["ids"]
	return {}


## A pose serve a criança? Só as poses comuns de criança (poses.gd: "crianca": false as barra). Pose que ninguém conhece
## fica como está: quem pede a pose vê o aviso, e o padrão vale.
static func serve_a_pose(id: String) -> bool:
	var poses: RefCounted = (load(ARQUIVO_DAS_POSES) as GDScript).call(&"do_projeto")
	return not poses.call(&"conhece", id) or poses.call(&"serve_a_crianca", id)


## A expressão serve a criança? Só as comuns de criança (expressoes.gd: "crianca": false as barra).
static func serve_a_expressao(id: String) -> bool:
	var expressoes: RefCounted = (load(ARQUIVO_DAS_EXPRESSOES) as GDScript).call(&"do_projeto")
	return not expressoes.call(&"conhece", id) or expressoes.call(&"serve_a_crianca", id)


## A camada serve a criança? Só as de tipo permitido (sardas e pintas), com desenho do plugin marcado "crianca": true. O que
## ninguém conhece, o que é do projeto e o que está em formato estranho é tratado como de adulto.
static func serve_a_camada(camada: Variant) -> bool:
	return camada is Dictionary and (load(ARQUIVO_DOS_DESENHOS) as GDScript).call(&"do_projeto").call(&"camada_de_crianca", str(camada.get("desenho", "")))


## Os campos de módulo ("modulo/campo") que falam de um item não marcado como infantil: arma, frasco, moedas...
static func itens_de_adulto(modulos: Dictionary) -> PackedStringArray:
	var lista := PackedStringArray()
	if modulos.is_empty():
		return lista
	if _itens == null:
		# load(), e não preload: itens.gd já usa a receita, que usa este arquivo.
		_itens = (load(ARQUIVO_DOS_ITENS) as GDScript).new()
	for base: PerfilDeBase in Configuracao.carregar_bases():
		for campo: String in base.campos_com_item:
			var texto: Variant = ValoresModulos.valor(modulos, campo.get_slice("/", 0), campo.get_slice("/", 1))
			if texto is String and not lista.has(campo):
				var item: Dictionary = _itens.achar(texto)
				if not item.is_empty() and item.get("infantil", false) != true:
					lista.append(campo)
	return lista


## A profissão está nas listas de adulto (as do banco e as dos perfis)? Criança tem afazeres, não ofício.
static func e_profissao_de_adulto(texto: String) -> bool:
	if _profissoes.is_empty():
		var banco := Configuracao.carregar_banco_de_ficha()
		var listas: Array[PackedStringArray] = [banco.profissoes_f, banco.profissoes_m]
		for perfil: Configuracao.PerfilDeSorteio in Configuracao.carregar_perfis_de_sorteio():
			listas.append_array([perfil.profissoes_f, perfil.profissoes_m])
		for lista: PackedStringArray in listas:
			for profissao: String in lista:
				_profissoes[profissao.to_lower()] = true
	return _profissoes.has(texto.strip_edges().to_lower())


## Os módulos que dizem o que a pessoa carrega (equipamento): são da idade, e não da pessoa.
static func modulos_de_item() -> PackedStringArray:
	var ids := PackedStringArray()
	for base: PerfilDeBase in Configuracao.carregar_bases():
		for campo: String in base.campos_com_item:
			if not ids.has(campo.get_slice("/", 0)):
				ids.append(campo.get_slice("/", 0))
	return ids
