@tool
extends RefCounted
## Regra do dono sobre crianças: só vestem peça que o catálogo marca como infantil ("infantil": true no
## catalogo.json), ficam fora dos perfis de sorteio e das formas de adulto, e nunca recebem peça de
## adulto como quebra-galho. Também não levam etiqueta de personalidade e fama, nem arma ou outro item que não
## seja infantil. Sem peça infantil no catálogo, a criança fica sem roupa e a tela avisa.
##
## A trava vale em todos os caminhos, porque está no que todos usam: ler uma receita (arquivo editado à
## mão, DNA, histórico, favoritos, modo conversa), sortear, gerar lote, montar o modelo e editar na tela.
## Quem sabe aplicar é ReceitaNpc.aplicar_trava_de_crianca(); aqui fica só a lista de peças infantis.

const Configuracao := preload("configuracao.gd")
const CatalogoPecas := preload("catalogo_pecas.gd")
const PerfilDeBase := preload("perfil_de_base.gd")
const ValoresModulos := preload("valores_modulos.gd")

## Valor do campo "idade" da receita que liga a trava. Vazio (ou "adulto") = adulto.
const IDADE := "crianca"
const EXPLICACAO := "Ainda não há peças infantis no catálogo (corpo e roupa de criança chegam na etapa A16). " + \
	"Até lá o NPC gerado é adulto; criança só veste peça marcada como infantil."

const ARQUIVO_DOS_ITENS := "res://addons/fabrica_personagens/nucleo/itens.gd"

## base -> {"hora": data do catalogo.json, "ids": {id: true}}
static var _guardadas: Dictionary = {}
static var _itens: RefCounted
## base -> {id: true}. Só para teste: faz de conta que o catálogo tem estas peças infantis.
static var _de_teste: Dictionary = {}


## As peças infantis do catálogo da base (id -> true). Base que não existe, ou sem catálogo: nenhuma.
static func infantis_da_base(base_id: String) -> Dictionary:
	if _de_teste.has(base_id):
		return _de_teste[base_id]
	for base: PerfilDeBase in Configuracao.carregar_bases():
		if base.id != base_id:
			continue
		var pasta := Configuracao.pasta_personagens()
		var arquivo := pasta.path_join(base.pasta).path_join(base.arquivo_catalogo)
		var hora := FileAccess.get_modified_time(arquivo) if FileAccess.file_exists(arquivo) else 0
		if not _guardadas.has(base_id) or _guardadas[base_id]["hora"] != hora:
			_guardadas[base_id] = {"hora": hora, "ids": CatalogoPecas.new(base, pasta).infantis()}
		return _guardadas[base_id]["ids"]
	return {}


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


## Para os testes: diz quais peças da base contam como infantis. Sem o segundo argumento, volta ao catálogo.
static func fingir_infantis(base_id: String, ids: Variant = null) -> void:
	if ids == null:
		_de_teste.erase(base_id)
	else:
		_de_teste[base_id] = ids

