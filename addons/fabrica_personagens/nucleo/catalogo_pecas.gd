@tool
extends RefCounted
## Lista as peças de uma base, lendo o catalogo.json feito por ferramentas/blender/separar.py.

const PerfilDeBase := preload("perfil_de_base.gd")
const PerfilDeSorteio := preload("perfil_de_sorteio.gd")
const VersoesCatalogo := preload("versoes_catalogo.gd")


class Peca:
	extends RefCounted
	var id: String
	var encaixe: String
	var caminho: String
	var caminho_previa: String
	var caminho_mascara: String
	var caminho_formas: String
	## Quanto a sola levanta o personagem, em milímetros.
	var salto_mm: float
	var avisos: PackedStringArray
	## O que serve para achar uma peça parecida (nucleo/versoes_catalogo.gd).
	var medidas: Dictionary
	## O catálogo marca a peça como infantil ("infantil": true no catalogo.json): só veste criança
	## (nucleo/trava_crianca.gd).
	var infantil: bool = false
	## Em que corpo a peça foi feita, quando o catálogo diz.
	var corpo: String = ""
	## Chapéu, capuz e elmo: o espaço que sobra para o cabelo por dentro (nucleo/ajuste_cabelo.gd).
	var cabelo: Dictionary = {}
	## De onde a peça veio (nucleo/procedencia.gd). Vazio = o catálogo não diz, e aí não serve para entrega.
	var procedencia: String = ""
	## Pedaços da textura com cor própria: [{"alvo", "de" (a cor pintada, em hex), "uv": [x0, y0, x1, y1]}].
	var zonas: Array = []
	## Peça sem malha (o tipo de olho): a forma que ela liga no rosto, a textura que ela traz e o material que a recebe.
	var forma: String = ""
	var caminho_textura: String = ""
	var material: String = ""
	## Peça de rosto: quanto a feição usa de cada forma de largura (forma -> valor). O cabelo, feito no rosto de base, vai junto.
	var largura: Dictionary[String, float] = {}
	## Nome para mostrar. Vazio = o id.
	var rotulo: String = ""


var perfil: PerfilDeBase
var pasta: String
var erro: String = ""
## Que peças existiam em cada versão do catálogo.
var versoes: VersoesCatalogo
var _pecas: Dictionary[String, Peca] = {}
var _por_encaixe: Dictionary[String, Array] = {}
## O que criança pode vestir: as infantis e os cabelos que servem aos dois.
var _infantis := {}
## De onde veio cada corpo: nome do arquivo, sem a extensão -> origem.
var _procedencia_dos_corpos: Dictionary[String, String] = {}


func _init(perfil_: PerfilDeBase, pasta_personagens: String, versoes_: VersoesCatalogo = null) -> void:
	perfil = perfil_
	versoes = versoes_ if versoes_ != null else VersoesCatalogo.do_plugin()
	pasta = pasta_personagens.path_join(perfil.pasta)
	recarregar()


func recarregar() -> void:
	erro = ""
	_pecas.clear()
	_por_encaixe.clear()
	_infantis = {}
	var caminho := pasta.path_join(perfil.arquivo_catalogo)
	if not FileAccess.file_exists(caminho):
		erro = "Catálogo não encontrado: %s (rode ferramentas/blender/separar.py)" % caminho
		return
	var dados: Variant = JSON.parse_string(FileAccess.get_file_as_string(caminho))
	if not (dados is Dictionary and dados.get("pecas") is Array):
		erro = "Catálogo ilegível: %s" % caminho
		return
	for item: Variant in dados["pecas"]:
		if not item is Dictionary:
			continue
		var tipo := str(item.get("tipo", ""))
		var nome := str(item.get("nome", ""))
		if tipo == "corpo":
			_procedencia_dos_corpos[nome] = str(item.get("procedencia", ""))
		if nome.is_empty() or not perfil.encaixes.has(tipo):
			continue  # O próprio corpo também aparece na lista.
		var campos := {"tipo": tipo, "nome": nome}
		var peca := Peca.new()
		peca.id = nome
		peca.encaixe = tipo
		# "arquivo" é para a peça que divide o arquivo ou tem outro nome (o rosto da base própria está em cabeca.vrm).
		peca.caminho = pasta.path_join(str(item.get("arquivo", perfil.formato_peca.format(campos))))
		peca.caminho_previa = pasta.path_join(perfil.formato_previa.format(campos))
		peca.caminho_mascara = pasta.path_join(perfil.formato_mascara.format(campos))
		peca.caminho_formas = pasta.path_join(perfil.formato_formas.format(campos))
		peca.salto_mm = float(item.get("salto_mm", 0.0))
		peca.avisos = PackedStringArray(item.get("avisos", []))
		peca.medidas = _medidas(item)
		if item.get("cabelo") is Dictionary:
			peca.cabelo = item["cabelo"]
		if item.get("zonas") is Array:
			peca.zonas = item["zonas"]
		peca.rotulo = str(item.get("rotulo", ""))
		peca.forma = str(item.get("forma", ""))
		peca.material = str(item.get("material", ""))
		if item.get("largura") is Dictionary:
			for forma: String in item["largura"]:
				peca.largura[forma] = float(item["largura"][forma])
		if item.has("textura"):
			peca.caminho_textura = pasta.path_join(str(item["textura"]))
		peca.corpo = str(item.get("base", ""))
		peca.procedencia = str(item.get("procedencia", ""))
		peca.infantil = item.get("infantil", false) == true
		if peca.infantil or (tipo == perfil.encaixe_do_cabelo and perfil.cabelos_infantis.has(nome)):
			_infantis[nome] = true
		_pecas[nome] = peca
		if not _por_encaixe.has(tipo):
			_por_encaixe[tipo] = []
		_por_encaixe[tipo].append(peca)


## As peças que criança pode vestir (id -> true): as que o catálogo marca como infantis e os cabelos que a base diz que
## servem aos dois. Fora destas, criança não veste nada.
## Não mude o que volta: é o mesmo dicionário nas próximas chamadas.
func infantis() -> Dictionary:
	return _infantis


## Dá para vestir uma criança por inteiro? Se não, a opção Criança fica desligada.
func tem_infantis() -> bool:
	var encaixes := []
	for id: String in _infantis:
		if _pecas.has(id) and not encaixes.has(_pecas[id].encaixe):
			encaixes.append(_pecas[id].encaixe)
	return FileAccess.file_exists(caminho_corpo_infantil()) and perfil.falta_na_roupa_infantil(encaixes).is_empty()


## A peça serve para esta idade? Peça infantil é só de criança, e criança só usa peça infantil (ou um cabelo dos dois).
func serve(id: String, crianca: bool) -> bool:
	if crianca:
		return _infantis.has(id)
	return not (_pecas[id].infantil if _pecas.has(id) else versoes.e_infantil(perfil.id, id))


func caminho_corpo_infantil() -> String:
	return pasta.path_join(perfil.arquivo_corpo_infantil)


func caminho_corpo() -> String:
	return pasta.path_join(perfil.arquivo_corpo)


## De onde veio o corpo, ou "" se o catálogo não diz.
func procedencia_do_corpo(crianca: bool = false) -> String:
	return _procedencia_dos_corpos.get((perfil.arquivo_corpo_infantil if crianca else perfil.arquivo_corpo).get_basename(), "")


func caminho_formas_do_corpo() -> String:
	return pasta.path_join(perfil.formato_formas.format({"tipo": "corpo", "nome": "corpo"}))


func peca(id: String) -> Peca:
	return _pecas.get(id)


func do_encaixe(encaixe: String) -> Array[Peca]:
	var lista: Array[Peca] = []
	lista.assign(_por_encaixe.get(encaixe, []))
	return lista


## Os ids do encaixe na versão pedida do catálogo (0 = a de hoje), em ordem, instalados ou não. Base sem
## registro: os instalados.
func ids_da_versao(encaixe: String, versao: int) -> PackedStringArray:
	if versoes.conhece_base(perfil.id):
		return versoes.ids(perfil.id, encaixe, versao)
	var ids := PackedStringArray()
	for p: Peca in do_encaixe(encaixe):
		ids.append(p.id)
	ids.sort()
	return ids


## A peça já saiu do sorteio nesta versão do catálogo (0 = a de hoje)? Ela continua no painel e nas receitas que a usam.
func aposentada(id: String, versao: int) -> bool:
	return perfil.ate_catalogo.has(id) and (versao if versao > 0 else versoes.atual()) > int(perfil.ate_catalogo[id])


## O sorteio já usa a peça nesta versão do catálogo (0 = a de hoje)? Antes disso ela só se escolhe à mão.
func liberada(id: String, versao: int) -> bool:
	return (versao if versao > 0 else versoes.atual()) >= int(perfil.desde_catalogo.get(id, 0))


## Esta base já tinha peças naquela versão do catálogo? Base sem registro, sim.
func existia_na_versao(versao: int) -> bool:
	return versao <= 0 or not versoes.conhece_base(perfil.id) or Array(perfil.encaixes).any(
		func(encaixe: String) -> bool: return not versoes.ids(perfil.id, encaixe, versao).is_empty())


## Encaixe que ainda não tinha peça nenhuma naquela versão não existia para o sorteio.
func tem_encaixe(encaixe: String, versao: int) -> bool:
	return not versoes.conhece_base(perfil.id) or not versoes.ids(perfil.id, encaixe, versao).is_empty()


## A peça que veste este id: ela mesma ou, se saiu do catálogo, a substituta. Null se o id nunca existiu
## nesta base ou não há o que pôr no lugar. A substituta serve a quem vai vestir: adulto ou criança.
func para_vestir(encaixe: String, id: String, crianca: bool = false) -> Peca:
	var p := peca(id)
	if p == null:
		var instaladas: Array[String] = []
		instaladas.assign(_pecas.keys().filter(func(outra: String) -> bool: return serve(outra, crianca)))
		p = peca(versoes.substituta(perfil.id, id, instaladas, perfil.fora_do_sorteio))
	return p if p != null and p.encaixe == encaixe else null


## O que o registro de versões guarda desta base.
func para_registro(perfis: Array[PerfilDeSorteio]) -> Dictionary:
	var pecas := {}
	for id: String in _pecas:
		var dados := {"encaixe": _pecas[id].encaixe}
		dados.merge(_pecas[id].medidas)
		if _pecas[id].infantil:
			dados["infantil"] = true
		dados["perfis"] = []
		for perfil_npc: PerfilDeSorteio in perfis:
			if str(perfil_npc.pecas).contains('"%s"' % id) or str(perfil_npc.trajes).contains('"%s"' % id):
				dados["perfis"].append(" ".join([perfil_npc.id, perfil_npc.classe]).strip_edges())
		pecas[id] = dados
	return {"base": perfil.id, "pecas": pecas, "fora": perfil.fora_do_sorteio}


static func _medidas(item: Dictionary) -> Dictionary:
	var vertices := 0
	var materiais := {}
	var malhas: Variant = item.get("malhas")
	if malhas is Dictionary:
		for malha: Variant in malhas.values():
			vertices += int(malha.get("vertices", 0))
			for material: Variant in malha.get("materiais", []):
				materiais[str(material).trim_suffix(" (Instance)")] = true
	return {"salto_mm": item.get("salto_mm", 0.0), "molas": int(item.get("molas", 0)),
		"pele": item.get("pele_coberta_pct", 0.0), "vertices": vertices, "materiais": materiais.keys()}


func total() -> int:
	return _pecas.size()
