@tool
extends RefCounted
## Assa o NPC: da receita sai uma cena pronta, que o jogo abre só com a pasta execucao/ e os shaders do MToon.
##
##   var assador := Assador.new()                                          # grava em Configuracao.pasta_npcs()
##   var r := await assador.assar_arquivo("res://receitas/ana.npc.json")   # o que a linha de comando chama
##   print(r.texto(), r.cena)
##
## Cada NPC tem uma pasta, `<nome>_<id>/`, achada pelo id: mudar a receita e assar de novo cai no mesmo caminho, e quem usa a
## cena não quebra. Nela ficam `<nome>.scn`, a receita, a ficha com os módulos, `trajes/` e `retratos/`. Malhas, texturas e
## shaders ficam em `_comum/`, com o resumo do conteúdo no nome do arquivo: o que dois NPCs têm igual é gravado uma vez, e fica
## uma vez na memória do jogo. A mesma receita dá os mesmos arquivos.
##
## Base com `entrega = true` sai por Entrega.gravar, que confere a origem; as outras viram boneco de teste (`.teste.scn`, com
## `_comum_teste/` e `estoque.teste.json`), que nunca entra num pacote de entrega.

const Configuracao := preload("configuracao.gd")
const PerfilDeBase := preload("perfil_de_base.gd")
const CatalogoPecas := preload("catalogo_pecas.gd")
const ReceitaNpc := preload("receita_npc.gd")
const Montador := preload("montador.gd")
const DefinicaoModulo := preload("definicao_modulo.gd")
const Dados := preload("dados.gd")
const Camadas := preload("camadas.gd")
const Desenhos := preload("desenhos.gd")
const Expressoes := preload("expressoes.gd")
const Poses := preload("poses.gd")
const Itens := preload("itens.gd")
const Procedencia := preload("procedencia.gd")
const Conferencia := preload("conferencia_de_origem.gd")
const Entrega := preload("entrega.gd")
const ConferenciaDeRoupa := preload("conferencia_de_roupa.gd")
const MolasDoJogo := preload("molas_do_jogo.gd")
const RostoVivo := preload("../execucao/rosto_vivo.gd")
const MarcasVivas := preload("../execucao/marcas_vivas.gd")
const ItensVivos := preload("../execucao/itens_vivos.gd")
const Npc := preload("../execucao/npc.gd")
const Retratos := preload("../painel/retratos.gd")
const FotosDaConferencia := preload("../painel/fotos_da_conferencia.gd")
const EstudioFotos := preload("../painel/estudio_fotos.gd")

const VERSAO := 1
## A cada tantos NPCs, varios() chama esquecer().
const ESQUECER_A_CADA := 10
const COMUM := "_comum"
const COMUM_DE_TESTE := "_comum_teste"
const ESTOQUE := "estoque.json"
const ESTOQUE_DE_TESTE := "estoque.teste.json"
const DESENHOS_E_MARCAS := "desenhos_e_marcas.json"
const FICHA := ".ficha.json"
const FOLHA := "folha_"
const LADO_DA_MAO := {"mao_direita": "Right", "mao_esquerda": "Left"}
const LICENCAS := {"res://addons/Godot-MToon-Shader/LICENSE": "MToon (shader)", "res://addons/vrm/LICENSE": "godot-vrm (importador)"}


class Resultado:
	extends RefCounted
	var passa := false
	## É só um boneco de teste (a base não serve para entrega)?
	var teste := false
	var id := ""
	var nome := ""
	## Caminho da cena gravada, ou "".
	var cena := ""
	var trajes: PackedStringArray = []
	var retratos: PackedStringArray = []
	## Por que não saiu.
	var motivos: PackedStringArray = []
	var avisos: PackedStringArray = []
	## Peça que atravessa peça (nucleo/conferencia_de_roupa.gd): é aviso, e não impede o NPC de sair.
	var roupa: PackedStringArray = []
	## As fotos da conferência: uma por roupa.
	var fotos: PackedStringArray = []
	var milissegundos := 0
	## Parou porque pediram, e não por problema.
	var cancelou := false

	func barrar(motivo: String) -> RefCounted:
		passa = false
		motivos.append(motivo)
		return self

	func texto() -> String:
		var quem := nome if not nome.is_empty() else (id if not id.is_empty() else "NPC")
		if not passa:
			return "NÃO SAIU: %s\n  %s" % [quem, "\n  ".join(motivos)]
		var linhas := PackedStringArray(["%s: %s -> %s" % ["BONECO DE TESTE (não pode ir num jogo)" if teste else "PRONTO", quem, cena]])
		linhas.append("  trajes: %d, retratos: %d, %.1f s" % [trajes.size(), retratos.size(), milissegundos / 1000.0])
		for aviso: String in avisos:
			linhas.append("  aviso: " + aviso)
		linhas.append_array(texto_da_roupa())
		return "\n".join(linhas)

	func texto_da_roupa() -> PackedStringArray:
		var linhas := PackedStringArray()
		for aviso: String in roupa:
			linhas.append("  aviso: " + aviso)
		if not roupa.is_empty() and not fotos.is_empty():
			linhas.append("  veja em: %s" % ", ".join(fotos))
		return linhas


## Onde os NPCs são gravados.
var pasta: String
## Pede para parar: o NPC que está no meio não sai, e os prontos ficam. varios() começa sempre com false.
var cancelado := false
## Onde ficam as fotos da conferência de roupa. Fora da pasta dos NPCs: elas não vão para o jogo.
var pasta_da_conferencia := Configuracao.pasta_fotos().path_join("conferencia")
var bases: Array[PerfilDeBase] = Configuracao.carregar_bases()
var conferencia: Conferencia
var _conferencia_de_roupa: ConferenciaDeRoupa
## As tiras desta rodada, já reduzidas, para gravar_folhas().
var _tiras: Array[Image] = []
var _montadores: Dictionary[String, Montador] = {}
## O que já virou arquivo nesta rodada, para não refazer a conta: [recurso original, pasta comum...] -> recurso do arquivo.
var _feitos: Dictionary = {}
## Arquivos de _comum criados pelo NPC de agora: se ele não passar, saem.
var _novos: PackedStringArray = []
var _comum := ""
var _comum_pronto: Dictionary = {}


func _init(pasta_: String = "") -> void:
	pasta = pasta_ if not pasta_.is_empty() else Configuracao.pasta_npcs()


# --- Por onde se pede ---

## Assa a receita de um arquivo. `opcoes`: as de assar(). É a porta da linha de comando.
func assar_arquivo(caminho: String, opcoes: Dictionary = {}) -> Resultado:
	var r := Resultado.new()
	r.nome = caminho.get_file()
	if not FileAccess.file_exists(caminho):
		return r.barrar("não existe o arquivo %s" % caminho)
	var lida := ReceitaNpc.de_texto(FileAccess.get_file_as_string(caminho))
	if lida["receita"] == null:
		return r.barrar("%s não é uma receita de NPC: %s" % [caminho, lida["erro"]])
	var receita: ReceitaNpc = lida["receita"]
	if receita.id.is_empty() and receita.salvar(caminho) != OK:
		return r.barrar("a receita não tem id, e não consegui gravar um em %s" % caminho)
	return await assar(receita, opcoes)


## Assa vários. `ao_andar(feitos, total, resultado)` é chamado depois de cada um. Para no meio com `cancelado = true`.
func varios(receitas: Array, opcoes: Dictionary = {}, ao_andar: Callable = Callable()) -> Array[Resultado]:
	cancelado = false
	var lista: Array[Resultado] = []
	for receita: ReceitaNpc in receitas:
		if cancelado:
			break
		lista.append(await assar(receita, opcoes))
		if ao_andar.is_valid():
			ao_andar.call(lista.size(), receitas.size(), lista[-1])
		if lista.size() % ESQUECER_A_CADA == 0:
			esquecer()
		await _respirar()
	return lista


## Solta os modelos lidos: com muitos NPCs, todas as peças ficariam na memória.
func esquecer() -> void:
	_montadores.clear()
	_feitos.clear()


## Assa um NPC. `opcoes`:
##   "teste": true faz o boneco de teste; false exige a entrega; sem ele, a base decide (PerfilDeBase.entrega).
##   "estudio": um EstudioFotos na árvore, para os retratos. Sem ele, ou sem tela, sai sem retratos novos, com aviso.
##   "montador": o Montador a usar (o da aba, com as peças já lidas), com as texturas inteiras.
##   "conferir_roupa": false não procura peça atravessando. Sem ele, confere todo NPC de entrega; o boneco de teste, não.
func assar(receita: ReceitaNpc, opcoes: Dictionary = {}) -> Resultado:
	var comeco := Time.get_ticks_msec()
	var r := Resultado.new()
	r.id = receita.id
	r.nome = str(receita.ficha.get("nome", ""))
	if not ReceitaNpc.id_valido(receita.id):
		return r.barrar("a receita ainda não foi salva: é ao salvar que ela ganha o id que liga o NPC ao jogo")
	var montador: Montador = opcoes.get("montador")
	if montador == null:
		montador = _montador(receita.base)
	if montador == null:
		return r.barrar("a base \"%s\" não existe" % receita.base)
	if montador.catalogo.perfil.id != receita.base or montador.lado_maximo_textura > 0:
		return r.barrar("este montador não serve: é de outra base ou tem as texturas reduzidas")
	r.teste = opcoes.get("teste", not montador.catalogo.perfil.entrega)
	# O que a trava ou a leitura mudarem não volta para quem pediu.
	receita = ReceitaNpc.de_dicionario(receita.para_dicionario())
	r.avisos.append_array(receita.avisos)
	_comum = pasta.path_join(COMUM_DE_TESTE if r.teste else COMUM)
	_novos = []
	if conferencia == null:
		conferencia = Conferencia.new()
	conferencia.bases = bases
	var palco := Node3D.new()
	palco.position.y = -1000.0
	(Engine.get_main_loop() as SceneTree).root.add_child(palco)
	await _assar_no_palco(receita, montador, palco, opcoes, r)
	palco.queue_free()
	if not r.passa:
		for arquivo: String in _novos:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(arquivo))
		if not _novos.is_empty():
			_feitos.clear()
	r.milissegundos = Time.get_ticks_msec() - comeco
	return r


func _assar_no_palco(receita: ReceitaNpc, montador: Montador, palco: Node3D, opcoes: Dictionary, r: Resultado) -> void:
	var perfil := montador.catalogo.perfil
	var personagem := await _montar(receita, montador, palco, r, "")
	if personagem == null:
		return
	var problema := _preparar_comum(perfil, r.teste)
	if not problema.is_empty():
		r.barrar(problema)
		return
	if _conferir_a_roupa(r.teste, opcoes):
		await _conferir(personagem, receita, montador, "", pasta_do_npc(receita).get_file(), opcoes.get("estudio"), r)
	var afastou: float = (Poses.do_projeto() as Poses).aplicar(personagem, receita, perfil, montador.itens).get("afastou", 0.0)
	var dir := pasta_do_npc(receita)
	var nome := dir.get_file().trim_suffix("_" + receita.id)
	var cena := dir.path_join(nome + (Entrega.FIM_DE_TESTE if r.teste else ".scn"))
	var dados := _dados_do_npc(receita, montador, personagem, cena, afastou)
	await _virar_modelo(personagem, receita, perfil, "", dados["rosto"], r)
	var npc := Node3D.new()
	npc.name = nome.to_pascal_case()
	npc.set_script(Npc)
	palco.remove_child(personagem)
	npc.add_child(personagem)

	for id: String in receita.trajes:
		var arquivo := await _assar_traje(receita, id, montador, palco, dir, dados["rosto"], opcoes, r)
		if not arquivo.is_empty():
			dados["trajes"][id] = {"nome": str(receita.trajes[id].get("nome", id.capitalize())), "cena": arquivo}
			r.trajes.append(id)
	dados["retratos"] = await _retratos(receita, montador, dir, nome, opcoes, r)
	npc.set(&"dados", dados)
	_gravar(npc, receita, cena, "", r)
	npc.free()
	if not r.motivos.is_empty():
		return
	var ficha := _ficha_ao_lado(dados, receita, r.teste)
	for erro: Error in [Dados.gravar(dir.path_join(nome + "." + ReceitaNpc.EXTENSAO), receita.para_dicionario()),
			Dados.gravar(dir.path_join(nome + FICHA), ficha), _anotar_no_estoque(ficha, r.teste)]:
		if erro != OK:
			r.barrar("não consegui gravar a ficha em %s (%s)" % [dir, error_string(erro)])
			return
	_tirar_trajes_velhos(dir, dados["trajes"], r.teste)
	r.cena = cena
	r.passa = true


## O personagem no palco, já conferido (se for entrega): o que não passa não deixa nada gravado. Null e o motivo se não deu;
## o traje que não dá para montar só fica de fora, com aviso.
func _montar(receita: ReceitaNpc, montador: Montador, palco: Node3D, r: Resultado, traje: String) -> Node3D:
	while not cancelado and montador.preparar_um(receita):
		await _respirar()
	if _parar(r):
		return null
	var personagem := montador.montar(receita)
	var de := "" if traje.is_empty() else "traje %s: " % traje
	for aviso: String in montador.avisos:
		if not r.avisos.has(aviso):
			r.avisos.append(de + aviso)
	if personagem == null:
		if traje.is_empty():
			r.barrar("não deu para montar: %s" % "; ".join(montador.avisos))
		else:
			r.avisos.append(de + "ficou de fora")
		return null
	if not r.teste:
		var primeira := conferencia.conferir(personagem, receita)
		if not primeira.passa:
			for motivo: String in primeira.motivos:
				r.barrar(de + motivo)
			personagem.free()
			return null
	palco.add_child(personagem)
	await _respirar()
	return null if _parar(r) else personagem


## Pediram para cancelar? O personagem que ficou no palco sai com ele.
func _parar(r: Resultado) -> bool:
	if cancelado and not r.cancelou:
		r.cancelou = true
		r.barrar("cancelado")
	return cancelado


func _assar_traje(receita: ReceitaNpc, id: String, montador: Montador, palco: Node3D, dir: String, do_rosto: Dictionary, opcoes: Dictionary, r: Resultado) -> String:
	var vestida := receita_do_traje(receita, id, montador.catalogo.perfil)
	var personagem := await _montar(vestida, montador, palco, r, id)
	if personagem == null:
		return ""
	if _conferir_a_roupa(r.teste, opcoes):
		await _conferir(personagem, vestida, montador, id, dir.get_file(), opcoes.get("estudio"), r)
	(Poses.do_projeto() as Poses).aplicar(personagem, vestida, montador.catalogo.perfil, montador.itens)
	await _virar_modelo(personagem, vestida, montador.catalogo.perfil, id, do_rosto, r)
	palco.remove_child(personagem)
	var arquivo := dir.path_join("trajes").path_join(id + (Entrega.FIM_DE_TESTE if r.teste else ".scn"))
	_gravar(personagem, vestida, arquivo, "traje %s: " % id, r)
	personagem.free()
	return arquivo


func _gravar(no: Node3D, receita: ReceitaNpc, caminho: String, de: String, r: Resultado) -> void:
	if not r.motivos.is_empty():
		return
	if r.teste:
		if Entrega.gravar_teste(no, receita, caminho, _comum).is_empty():
			r.barrar(de + "não consegui gravar %s" % caminho)
			return
		for falta: String in Entrega.o_que_falta_no_jogo(caminho, _comum):
			r.barrar(de + falta)
		return
	var gravado := Entrega.gravar(no, receita, caminho, conferencia, _comum)
	for motivo: String in gravado.motivos:
		r.barrar(de + motivo)
	for aviso: String in gravado.avisos:
		if not r.avisos.has(aviso):
			r.avisos.append(aviso)


## A receita do NPC com a roupa do traje: as peças dele no lugar das da receita, menos o cabelo, o rosto e os olhos, e o resto igual. Itens nas
## mãos e nas costas não são do traje: o jogo os guarda ao trocar.
static func receita_do_traje(receita: ReceitaNpc, id: String, perfil: PerfilDeBase) -> ReceitaNpc:
	var traje: Dictionary = receita.trajes[id]
	var d := receita.para_dicionario()
	var pecas := {}
	for encaixe: String in [perfil.encaixe_do_cabelo, perfil.encaixe_do_rosto, perfil.encaixe_dos_olhos]:
		if receita.pecas.has(encaixe):
			pecas[encaixe] = receita.pecas[encaixe]
	pecas.merge(traje["pecas"], true)
	d["pecas"] = pecas
	if traje.get("cores") is Dictionary:
		d["cores"].merge(traje["cores"], true)
	if traje.get("emblema") is Dictionary:
		d["emblema"] = traje["emblema"]
	d.erase("trajes")
	return ReceitaNpc.de_dicionario(d)


## A pasta deste NPC: a que já tem o id dele no fim, ou uma nova com o nome de agora.
func pasta_do_npc(receita: ReceitaNpc) -> String:
	for dir: String in DirAccess.get_directories_at(pasta) if DirAccess.dir_exists_absolute(pasta) else PackedStringArray():
		if dir.ends_with("_" + receita.id):
			return pasta.path_join(dir)
	var nome := DefinicaoModulo.simplificar(str(receita.ficha.get("nome", ""))).left(30).trim_suffix("_")
	return pasta.path_join("%s_%s" % [nome if not nome.is_empty() else "npc", receita.id])


func _montador(base: String) -> Montador:
	if not _montadores.has(base):
		for perfil: PerfilDeBase in bases:
			if perfil.id == base:
				_montadores[base] = Montador.new(CatalogoPecas.new(perfil, Configuracao.pasta_personagens()))
	return _montadores.get(base)


## Um quadro para o editor respirar.
func _respirar() -> void:
	await (Engine.get_main_loop() as SceneTree).process_frame


# --- Peça atravessando peça ---

## Só confere a roupa de uma receita, a do NPC e a de cada traje, sem assar nem gravar o NPC. `opcoes`: "estudio" e "montador",
## como em assar(). `passa` diz se deu para conferir; o que achou está em `roupa` e em `fotos`.
func conferir_roupa(receita: ReceitaNpc, opcoes: Dictionary = {}) -> Resultado:
	var r := Resultado.new()
	r.id = receita.id
	r.nome = str(receita.ficha.get("nome", ""))
	var montador: Montador = opcoes.get("montador")
	if montador == null:
		montador = _montador(receita.base)
	if montador == null:
		return r.barrar("a base \"%s\" não existe" % receita.base)
	receita = ReceitaNpc.de_dicionario(receita.para_dicionario())
	var palco := Node3D.new()
	palco.position.y = -1000.0
	(Engine.get_main_loop() as SceneTree).root.add_child(palco)
	r.teste = true  # A origem é conferida ao assar, e aqui não sai NPC nenhum.
	for traje: String in [""] + receita.trajes.keys():
		var vestida := receita if traje.is_empty() else receita_do_traje(receita, traje, montador.catalogo.perfil)
		var personagem := await _montar(vestida, montador, palco, r, traje)
		if personagem != null:
			await _conferir(personagem, vestida, montador, traje, pasta_do_npc(receita).get_file(), opcoes.get("estudio"), r)
			personagem.free()
	r.teste = false
	palco.queue_free()
	r.passa = r.motivos.is_empty()
	return r


## Grava as tiras desta rodada em folhas de muitas pessoas, para olhar o lote de uma vez, no lugar das folhas da rodada
## anterior. Devolve os arquivos; vazio se foi uma tira só (ela já é a foto do NPC) ou nenhuma.
func gravar_folhas() -> PackedStringArray:
	var caminhos := PackedStringArray()
	if _tiras.size() > 1:
		for arquivo: String in DirAccess.get_files_at(pasta_da_conferencia):
			if arquivo.begins_with(FOLHA) and arquivo.ends_with(".png") and arquivo.get_basename().trim_prefix(FOLHA).is_valid_int():
				DirAccess.remove_absolute(pasta_da_conferencia.path_join(arquivo))
		for folha: Image in FotosDaConferencia.folhas(_tiras):
			var caminho := pasta_da_conferencia.path_join("%s%d.png" % [FOLHA, caminhos.size() + 1])
			if folha.save_png(caminho) == OK:
				caminhos.append(caminho)
	_tiras.clear()
	return caminhos


static func _conferir_a_roupa(teste: bool, opcoes: Dictionary) -> bool:
	return opcoes.get("conferir_roupa", not teste)


func _conferir(personagem: Node3D, receita: ReceitaNpc, montador: Montador, traje: String, nome: String, estudio: EstudioFotos, r: Resultado) -> void:
	if _conferencia_de_roupa == null:
		_conferencia_de_roupa = ConferenciaDeRoupa.new()
	var achou := _conferencia_de_roupa.conferir(personagem, receita, montador)
	for aviso: String in achou.avisos():
		r.roupa.append(aviso if traje.is_empty() else "traje %s: %s" % [traje, aviso])
	if estudio == null or DisplayServer.get_name() == "headless":
		return
	var quem := r.nome if traje.is_empty() else "%s, %s" % [r.nome, traje]
	# A foto monta outro igual: o que o montador diz tem de continuar sendo deste.
	var mover := montador.mover_ponto
	var tira := await FotosDaConferencia.tira(estudio, montador, receita, _conferencia_de_roupa, achou, quem)
	montador.mover_ponto = mover
	var caminho := pasta_da_conferencia.path_join(nome + ("" if traje.is_empty() else "__" + traje) + ".png")
	if tira == null or DirAccess.make_dir_recursive_absolute(pasta_da_conferencia) != OK or tira.save_png(caminho) != OK:
		r.avisos.append("não consegui gravar a foto da conferência em %s" % caminho)
		return
	r.fotos.append(caminho)
	_tiras.append(FotosDaConferencia.reduzir(tira))


# --- O que o jogo lê ---

func _dados_do_npc(receita: ReceitaNpc, montador: Montador, personagem: Node3D, cena: String, afastou: float) -> Dictionary:
	var perfil := montador.catalogo.perfil
	var expressoes := (Expressoes.do_projeto() as Expressoes).para_a_base(perfil.rosto,
		Expressoes.formas_do_modelo(personagem, perfil.rosto), receita.e_crianca())
	var das_expressoes := {}
	for id: String in expressoes:
		das_expressoes[id] = {}
		for campo: String in ["formas", "olhar", "piscar", "lagrima"]:
			if expressoes[id].has(campo):
				das_expressoes[id][campo] = expressoes[id][campo]
	var expressao := receita.expressao if expressoes.has(receita.expressao) else Expressoes.NEUTRO
	return {
		"versao": VERSAO,
		"cena": cena,
		"comum": _comum,
		"crianca": receita.e_crianca(),
		"semente": receita.semente,
		"esqueleto": perfil.nome_esqueleto,
		"ficha": {
			"id": receita.id, "nome": receita.ficha.get("nome", ""), "profissao": receita.ficha.get("profissao", ""),
			"frase": receita.ficha.get("frase", ""), "tipo": receita.tipo, "sexo": receita.sexo,
			"idade": receita.idade if not receita.idade.is_empty() else "adulto", "perfil": receita.perfil, "classe": receita.classe,
			"regiao": receita.regiao, "etiquetas": Array(receita.etiquetas), "parentesco": receita.parentesco.duplicate(true),
			"pose": receita.pose if not receita.pose.is_empty() else Poses.PADRAO, "expressao": expressao,
			"animacoes": Array(receita.animacoes), "semente": receita.semente,
		},
		"modulos": receita.modulos.duplicate(true),
		"rosto": {
			"regras": (perfil.rosto if not perfil.rosto.is_empty() else RostoVivo.REGRAS_DO_VROID).duplicate(true),
			"expressoes": das_expressoes,
			"expressao": expressao,
			"forca": receita.expressao_forca,
		},
		"itens": _dados_dos_itens(receita, montador, personagem, afastou),
		"trajes": {},
		"retratos": {},
	}


## Onde cada item vai neste corpo, e como fica o braço de quem segura.
func _dados_dos_itens(receita: ReceitaNpc, montador: Montador, personagem: Node3D, afastou: float) -> Dictionary:
	var perfil := montador.catalogo.perfil
	var esqueleto := personagem.find_child(perfil.nome_esqueleto, true, false) as Skeleton3D
	var lugares := {}
	for campo: String in perfil.campos_com_item:
		lugares[campo.get_slice("/", 1)] = {"campo": campo, "ponto": perfil.campos_com_item[campo]}
	var pontos := {}
	for ponto: String in perfil.pontos_de_encaixe:
		var osso: String = perfil.pontos_de_encaixe[ponto]["osso"]
		if esqueleto.find_bone(osso) < 0:
			continue
		var lugar := Itens.no_osso(perfil, esqueleto, ponto)
		if montador.mover_ponto.is_valid():
			var repouso := esqueleto.get_bone_global_rest(esqueleto.find_bone(osso))
			lugar.origin += repouso.basis.inverse() * (montador.mover_ponto.call(repouso * lugar.origin) as Vector3)
		pontos[ponto] = {"osso": osso, "transform": lugar}
	var postos := {}
	var mostrados := montador.itens.mostrados(receita, perfil)
	for campo: String in mostrados:
		if esqueleto.has_node(NodePath(ItensVivos.COMECO_DO_NO + campo.get_slice("/", 1))):
			postos[campo.get_slice("/", 1)] = mostrados[campo]
	return {"lugares": lugares, "pontos": pontos, "postos": postos, "maos": _bracos(receita, montador, esqueleto, afastou)}


## Os giros do braço e dos dedos em cada jeito de segurar, na pose deste NPC, medidos com um item de cada jeito.
func _bracos(receita: ReceitaNpc, montador: Montador, esqueleto: Skeleton3D, afastou: float) -> Dictionary:
	var perfil := montador.catalogo.perfil
	var poses: Poses = Poses.do_projeto()
	var pose := poses.achar(poses.id_de(receita))
	var agora: Array[Quaternion] = []
	for i: int in esqueleto.get_bone_count():
		agora.append(esqueleto.get_bone_pose_rotation(i))
	var quadril := esqueleto.find_bone("Hips")
	var onde := esqueleto.get_bone_pose_position(quadril) if quadril >= 0 else Vector3.ZERO
	var maos := {}
	for ponto: String in LADO_DA_MAO:
		if not perfil.dedos_ao_segurar.has(ponto):
			continue
		var modelos := {"nada": ""}
		for id: String in montador.itens.itens:
			var jeito := jeito_na_mao(montador.itens.itens[id], ponto)
			if not jeito.is_empty() and not modelos.has(jeito):
				modelos[jeito] = id
		var lado: String = LADO_DA_MAO[ponto]
		var bracos := {}
		for jeito: String in modelos:
			var mostrados := {} if jeito == "nada" else {"x/" + ponto: modelos[jeito]}
			Poses.liberar_ossos(esqueleto)
			poses._pose_nos_ossos(esqueleto, pose, afastou)
			esqueleto.force_update_all_bone_transforms()
			poses._bracos_com_item(esqueleto, perfil, pose, mostrados, montador.itens, afastou)
			bracos[jeito] = _giros(esqueleto, [lado + "UpperArm", lado + "LowerArm", lado + "Hand"])
		var dedos: Array = perfil.dedos_ao_segurar[ponto].keys()
		poses._curvar_dedos(esqueleto, perfil, pose, {}, montador.itens)
		var abertos := _giros(esqueleto, dedos)
		Itens.fechar_mao(perfil, esqueleto, ponto)
		maos[ponto] = {"bracos": bracos, "dedos": {"aberta": abertos, "fechada": _giros(esqueleto, dedos)}}
	for i: int in agora.size():
		esqueleto.set_bone_pose_rotation(i, agora[i])
	if quadril >= 0:
		esqueleto.set_bone_pose_position(quadril, onde)
	return maos


static func _giros(esqueleto: Skeleton3D, ossos: Array) -> Dictionary:
	var saida := {}
	for osso: String in ossos:
		var i := esqueleto.find_bone(osso)
		if i >= 0:
			saida[osso] = esqueleto.get_bone_pose_rotation(i)
	return saida


## Como o braço segura este item: "escudo" (preso ao antebraço), "pendurado" ou "de_pe"; "" se o item é uma peça de vestir.
static func jeito_na_mao(item: Dictionary, ponto: String) -> String:
	if not item.has("partes"):
		return ""
	if item.has("ponto_no_lugar_de"):
		return "escudo"
	return "pendurado" if item.get("ajustes", {}).has(ponto) else "de_pe"


func _ficha_ao_lado(dados: Dictionary, receita: ReceitaNpc, teste: bool) -> Dictionary:
	var ficha := {"formato": "fabrica_ficha", "versao": VERSAO}
	if teste:
		ficha["so_teste"] = Entrega.AVISO_DE_TESTE
	ficha.merge(dados["ficha"].duplicate(true))
	ficha["cena"] = dados["cena"]
	ficha["trajes"] = dados["trajes"].duplicate(true)
	ficha["retratos"] = dados["retratos"].duplicate(true)
	ficha["modulos"] = receita.modulos.duplicate(true)
	return ficha


## A lista que o estoque do jogo lê: uma linha por NPC, em ordem de id.
func _anotar_no_estoque(ficha: Dictionary, teste: bool) -> Error:
	var arquivo := pasta.path_join(ESTOQUE_DE_TESTE if teste else ESTOQUE)
	var linha := {}
	for campo: String in ["id", "cena", "nome", "profissao", "tipo", "perfil", "classe", "sexo", "idade", "regiao", "etiquetas", "trajes", "retratos", "semente"]:
		linha[campo] = ficha[campo]
	var npcs := ler_estoque(arquivo).filter(func(n: Dictionary) -> bool: return n.get("id") != ficha["id"] and FileAccess.file_exists(str(n.get("cena", ""))))
	npcs.append(linha)
	npcs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["id"]) < str(b["id"]))
	return Dados.gravar(arquivo, {"formato": "fabrica_estoque", "versao": VERSAO, "npcs": npcs})


static func ler_estoque(arquivo: String) -> Array:
	var lido: Variant = Dados.arrumar(JSON.parse_string(FileAccess.get_file_as_string(arquivo))) if FileAccess.file_exists(arquivo) else null
	return Array(lido["npcs"]).filter(func(n: Variant) -> bool: return n is Dictionary) if lido is Dictionary and lido.get("npcs") is Array else []


## Só apaga o que este plugin gravou: os .scn da pasta trajes/ deste NPC que a receita não tem mais.
func _tirar_trajes_velhos(dir: String, trajes: Dictionary, teste: bool) -> void:
	var dos_trajes := dir.path_join("trajes")
	if not DirAccess.dir_exists_absolute(dos_trajes):
		return
	for arquivo: String in DirAccess.get_files_at(dos_trajes):
		if arquivo.ends_with(".scn") and arquivo.ends_with(Entrega.FIM_DE_TESTE) == teste \
				and not trajes.has(arquivo.trim_suffix(Entrega.FIM_DE_TESTE if teste else ".scn")):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(dos_trajes.path_join(arquivo)))


func _retratos(receita: ReceitaNpc, montador: Montador, dir: String, nome: String, opcoes: Dictionary, r: Resultado) -> Dictionary:
	var estudio: EstudioFotos = opcoes.get("estudio")
	var onde := dir.path_join("retratos")
	var saida := {}
	if not r.motivos.is_empty():
		return saida
	if estudio == null or DisplayServer.get_name() == "headless":
		# Assar de novo sem tela não joga fora os retratos que já existem, mas eles podem ser de antes da mudança.
		for arquivo: String in DirAccess.get_files_at(onde) if DirAccess.dir_exists_absolute(onde) else PackedStringArray():
			if arquivo.begins_with(nome + "_") and arquivo.ends_with(".png"):
				saida[arquivo.trim_prefix(nome + "_").trim_suffix(".png")] = onde.path_join(arquivo)
		r.avisos.append("sem tela não há foto: %s" % ("saiu sem retratos" if saida.is_empty() else "os retratos são os da última vez"))
		return saida
	for arquivo: String in Retratos.salvar(await Retratos.gerar(estudio, montador, receita, Retratos.TODAS), onde, nome):
		saida[arquivo.get_file().trim_prefix(nome + "_").trim_suffix(".png")] = arquivo
		r.retratos.append(arquivo)
	return saida


# --- Do personagem montado ao modelo do jogo ---

## Deixa o personagem só com o que o jogo usa: sem scripts, com as molas do Godot, as formas do rosto que alguma expressão
## pede, e malhas, texturas e shaders apontando para a pasta comum.
func _virar_modelo(personagem: Node3D, receita: ReceitaNpc, perfil: PerfilDeBase, traje: String, do_rosto: Dictionary, r: Resultado) -> void:
	var esqueleto := personagem.find_child(perfil.nome_esqueleto, true, false) as Skeleton3D
	var rosto := RostoVivo.achar_rosto(personagem, perfil.rosto)
	_pintar_camadas(personagem, perfil, r)
	MolasDoJogo.converter(personagem, esqueleto)
	personagem.set_script(null)
	personagem.name = Npc.NOME_DO_MODELO
	personagem.transform = Transform3D(Basis.from_scale(personagem.scale), Vector3.ZERO)
	for no: Node in personagem.get_children():
		if no != esqueleto:
			no.free()
	for no: Node in esqueleto.get_children(true):
		var item := no is BoneAttachment3D and str(no.name).begins_with(ItensVivos.COMECO_DO_NO)
		if not (no is SpringBoneSimulator3D or (no is MeshInstance3D and no.mesh != null) or (item and traje.is_empty())):
			no.free()
		elif not item:
			no.set_meta(Npc.META_DO_TRAJE, true)
	for no: Node in [personagem] + personagem.find_children("*", "", true, false):
		for meta: StringName in no.get_meta_list():
			if not meta in Npc.METAS_DO_TRAJE + [Procedencia.META, MarcasVivas.META_ENCAIXE, &"caixa"]:
				no.remove_meta(meta)
	personagem.set_meta(Npc.META_DO_NPC, receita.id)
	personagem.set_meta(Npc.META_DE_CRIANCA, receita.e_crianca())
	personagem.set_meta(Npc.META_DO_TRAJE, traje)
	if rosto != null:
		_malha_do_jogo(rosto, _formas_usadas(do_rosto))
		var pesos: Dictionary = do_rosto["expressoes"].get(do_rosto["expressao"], {}).get("formas", {}).duplicate()
		for forma: String in pesos:
			pesos[forma] = float(pesos[forma]) * float(do_rosto["forca"])
		RostoVivo.pesos_no_rosto(rosto, pesos)
	for no: MeshInstance3D in personagem.find_children("*", "MeshInstance3D", true, false):
		var item := _comum.path_join(ItensVivos.PASTA).path_join(str(no.name).trim_prefix("Item_") + ".res")
		if str(no.name).begins_with("Item_") and FileAccess.file_exists(item):
			no.mesh = load(item)
		elif no != rosto:
			_malha_do_jogo(no, {})
		await _respirar()


## As camadas da receita, pintadas pelo mesmo caminho que o jogo usa, e todo material de rosto, pele e roupa já pronto para
## receber marca: o jogo não prepara shader nenhum.
func _pintar_camadas(personagem: Node3D, perfil: PerfilDeBase, r: Resultado) -> void:
	if not personagem.has_meta(MarcasVivas.META_MAPA):
		return
	Camadas.preparar_para_o_jogo(personagem, perfil)
	var no := MarcasVivas.para(personagem, MarcasVivas.ler([_comum.path_join(DESENHOS_E_MARCAS)]), 1.0, false)
	no.preparar_materiais()
	for aviso: String in no.avisos:
		if not r.avisos.has(aviso):
			r.avisos.append(aviso)
	personagem.set_meta(MarcasVivas.META_PRONTAS, no.resumo_das_camadas())
	personagem.remove_child(no)
	no.free()


static func _formas_usadas(do_rosto: Dictionary) -> Dictionary:
	var usadas := {}
	for e: Dictionary in do_rosto["expressoes"].values():
		usadas.merge(e.get("formas", {}))
	for lista: String in ["piscar", "fecham"]:
		for forma: Variant in do_rosto["regras"].get(lista, []):
			usadas[str(forma)] = true
	return usadas


## A malha fica só com os pontos e as formas usados, e sem material (vai o nome dele, que diz de que parte a superfície é). Os
## materiais de verdade ficam no nó, porque mudam de um NPC para outro com a mesma malha.
func _malha_do_jogo(no: MeshInstance3D, formas: Dictionary) -> void:
	var de := no.mesh
	var materiais: Array[Material] = []
	for s: int in de.get_surface_count():
		materiais.append(_material(no.get_active_material(s)))
	var chave := [de, _comum, formas.keys()]
	if not _feitos.has(chave):
		_feitos[chave] = _enxugar(de, formas)
	no.mesh = _feitos[chave]
	if no.material_override != null:
		no.material_override = materiais[0]
		return
	for s: int in materiais.size():
		no.set_surface_override_material(s, materiais[s])


func _enxugar(de: Mesh, formas: Dictionary) -> Mesh:
	var nova := ArrayMesh.new()
	var ficam: Array[int] = []
	var conta := HashingContext.new()
	conta.start(HashingContext.HASH_MD5)
	if de is ArrayMesh:
		nova.blend_shape_mode = de.blend_shape_mode
		for i: int in de.get_blend_shape_count():
			if formas.has(str(de.get_blend_shape_name(i))):
				ficam.append(i)
				nova.add_blend_shape(de.get_blend_shape_name(i))
	for s: int in de.get_surface_count():
		var partes := de.surface_get_arrays(s)
		var formato: int = de.surface_get_format(s) if de is ArrayMesh else 0
		var todos: Array = de.surface_get_blend_shape_arrays(s) if not ficam.is_empty() else []
		var alvos: Array[Array] = []
		for i: int in ficam:
			alvos.append(todos[i])
		_so_os_usados(partes, alvos)
		nova.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, partes, alvos, {}, formato)
		var original := de.surface_get_material(s)
		var marcador := ShaderMaterial.new()
		marcador.resource_name = original.resource_name if original != null else ""
		nova.surface_set_material(s, marcador)
		conta.update(var_to_bytes([marcador.resource_name, formato, partes, alvos]))
	conta.update(var_to_bytes(ficam.map(func(i: int) -> String: return str(de.get_blend_shape_name(i)))))
	return _no_comum("malhas", conta.finish().hex_encode(), nova)


## Tira das listas os pontos que nenhum triângulo usa (a pele escondida debaixo da roupa).
static func _so_os_usados(partes: Array, alvos: Array[Array]) -> void:
	if not partes[Mesh.ARRAY_INDEX] is PackedInt32Array:
		return
	var indices: PackedInt32Array = partes[Mesh.ARRAY_INDEX]
	var quantos: int = partes[Mesh.ARRAY_VERTEX].size()
	var novo := PackedInt32Array()
	novo.resize(quantos)
	for i: int in indices:
		novo[i] = 1
	var ficam := PackedInt32Array()
	for v: int in quantos:
		if novo[v] == 1:
			novo[v] = ficam.size()
			ficam.append(v)
	if ficam.size() == quantos or ficam.is_empty():
		return
	for i: int in indices.size():
		indices[i] = novo[indices[i]]
	partes[Mesh.ARRAY_INDEX] = indices
	for lista: Array in [partes] + alvos:
		for a: int in lista.size():
			if a == Mesh.ARRAY_INDEX or lista[a] == null or lista[a].is_empty():
				continue
			var antes: Variant = lista[a]
			var passo: int = antes.size() / quantos
			var depois: Variant = antes.duplicate()
			depois.resize(ficam.size() * passo)
			for i: int in ficam.size():
				for k: int in passo:
					depois[i * passo + k] = antes[ficam[i] * passo + k]
			lista[a] = depois


func _material(de: Material) -> Material:
	if de == null:
		return null
	var chave := [de, _comum]
	if _feitos.has(chave):
		return _feitos[chave]
	var m := de.duplicate() as Material
	for meta: StringName in m.get_meta_list():
		m.remove_meta(meta)
	m.next_pass = _material(de.next_pass)
	if m is ShaderMaterial and m.shader != null and not m.shader.resource_path.begins_with(Entrega.MTOON):
		m.shader = _shader(m.shader)
	for campo: Dictionary in m.get_property_list():
		if int(campo["type"]) == TYPE_OBJECT and m.get(campo["name"]) is Texture2D:
			m.set(campo["name"], _textura(m.get(campo["name"])))
	_feitos[chave] = m
	return m


func _textura(de: Texture2D) -> Texture2D:
	var chave := [de, _comum]
	if not _feitos.has(chave):
		var imagem := de.get_image()
		var conta := HashingContext.new()
		conta.start(HashingContext.HASH_MD5)
		conta.update(var_to_bytes([imagem.get_width(), imagem.get_height(), imagem.get_format(), imagem.has_mipmaps()]))
		conta.update(imagem.get_data())
		_feitos[chave] = _no_comum("texturas", conta.finish().hex_encode(), ImageTexture.create_from_image(imagem))
	return _feitos[chave]


func _shader(de: Shader) -> Shader:
	var chave := [de, _comum]
	if not _feitos.has(chave):
		var novo := Shader.new()
		novo.code = de.code
		_feitos[chave] = _no_comum("shaders", de.code.md5_text(), novo, ".gdshader")
	return _feitos[chave]


## Grava o recurso na pasta comum, se ainda não está lá, e devolve o do arquivo.
func _no_comum(tipo: String, resumo: String, recurso: Resource, fim: String = ".res") -> Resource:
	var caminho := _comum.path_join(tipo).path_join(resumo + fim)
	if not FileAccess.file_exists(caminho):
		if _gravar_recurso(recurso, caminho) != OK:
			push_error("Não consegui gravar %s" % caminho)
			return recurso
		_novos.append(caminho)
	return load(caminho)


static func _gravar_recurso(recurso: Resource, caminho: String) -> Error:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(caminho.get_base_dir()))
	var fila: Array = [recurso]
	var n := 0
	while not fila.is_empty():
		var de: Resource = fila.pop_front()
		var dele: Array = [de.next_pass] if de is Material else []
		for s: int in de.get_surface_count() if de is Mesh else 0:
			dele.append(de.surface_get_material(s))
		for m: Material in dele:
			if m != null and m.resource_path.is_empty():
				n += 1
				m.resource_scene_unique_id = "material_%d" % n
				fila.append(m)
	var erro := ResourceSaver.save(recurso, caminho, ResourceSaver.FLAG_COMPRESS)
	return Entrega.por_uid(caminho, caminho) if erro == OK and caminho.ends_with(".res") else erro


# --- O que é de todos os NPCs: itens, desenhos e marcas ---

## Grava os itens que o jogo pode pôr em qualquer NPC e os desenhos e marcas. Devolve por que não deu, ou "".
func _preparar_comum(perfil: PerfilDeBase, teste: bool) -> String:
	if _comum_pronto.has(_comum):
		return ""
	var dados: Dictionary = (Desenhos.do_projeto() as Desenhos).dados.duplicate()
	if not teste:
		# Desenho do projeto que não diz de onde veio não vai para jogo nenhum.
		dados["desenhos"] = dados["desenhos"].duplicate()
		for id: String in dados["desenhos"].keys():
			var d: Dictionary = dados["desenhos"][id]
			if d.get("do_projeto", false) and str(d.get("origem", "")).strip_edges().is_empty():
				dados["desenhos"].erase(id)
	if Desenhos.gravar_para_o_jogo(dados, _comum.path_join(DESENHOS_E_MARCAS)) != OK:
		return "não consegui gravar em %s" % _comum
	var pontos := {}
	for base: PerfilDeBase in bases + [perfil]:
		pontos.merge(base.pontos_de_encaixe)
	var arquivo := _comum.path_join(ItensVivos.ARQUIVO_DOS_NOMES)
	var antes := {}
	var lido: Variant = JSON.parse_string(FileAccess.get_file_as_string(arquivo)) if FileAccess.file_exists(arquivo) else null
	for item: Dictionary in lido["itens"] if lido is Dictionary and lido.get("itens") is Array else []:
		antes[item["id"]] = item["resumo"]
	var itens := Itens.new()
	var lista: Array[Dictionary] = []
	var novas := {}
	var vitrine := Node3D.new()
	for id: String in itens.itens:
		var item := itens.itens[id]
		if not item.has("partes"):
			continue
		if id != ItensVivos.simplificar(id):
			push_warning("Item %s: o id tem de ser minúsculo, sem acento nem espaço; ficou de fora do jogo" % id)
			continue
		var resumo := JSON.stringify([VERSAO, item, pontos.keys()]).md5_text()
		var caminho := _comum.path_join(ItensVivos.PASTA).path_join(id + ".res")
		if antes.get(id) != resumo or not FileAccess.file_exists(caminho):
			var malha := itens.malha_de(item)
			for s: int in malha.get_surface_count():
				# Duas cores iguais em dois itens são o mesmo material: cada arquivo leva o dele.
				var m := malha.surface_get_material(s).duplicate() as Material
				m.next_pass = m.next_pass.duplicate()
				malha.surface_set_material(s, m)
			malha.set_meta(Procedencia.META, Procedencia.etiqueta("item %s" % id, "propria_desenho"))
			malha.set_meta(ItensVivos.META, _para_o_jogo(item, pontos.keys()))
			var no := MeshInstance3D.new()
			no.mesh = malha
			vitrine.add_child(no)
			novas[caminho] = malha
		var nomes := {}
		for nome: String in [id, str(item.get("nome", id))] + Array(item.get("nomes", [])):
			nomes[DefinicaoModulo.simplificar(nome)] = true
		lista.append({"id": id, "nome": str(item.get("nome", id)), "nomes": nomes.keys(), "infantil": item.get("infantil", false) == true, "resumo": resumo})
	var problema := ""
	if not teste and not novas.is_empty():
		var conferidos := conferencia.conferir(vitrine)
		problema = "" if conferidos.passa else "itens: " + "; ".join(conferidos.motivos)
	vitrine.free()
	for caminho: String in novas if problema.is_empty() else {}:
		if _gravar_recurso(novas[caminho], caminho) != OK:
			problema = "não consegui gravar %s" % caminho
	if problema.is_empty() and Dados.gravar(arquivo, {"formato": "fabrica_itens", "itens": lista}) != OK:
		problema = "não consegui gravar %s" % arquivo
	if problema.is_empty():
		_comum_pronto[_comum] = true
	return problema


static func _para_o_jogo(item: Dictionary, pontos: Array) -> Dictionary:
	var ajustes := {}
	for ponto: String in pontos:
		var ajuste := Itens._ajuste(item, ponto)
		if ajuste != Transform3D.IDENTITY:
			ajustes[ponto] = ajuste
	var maos := {}
	for ponto: String in LADO_DA_MAO:
		maos[ponto] = jeito_na_mao(item, ponto)
	return {"id": item["id"], "nome": str(item.get("nome", item["id"])), "infantil": item.get("infantil", false) == true,
		"segurar": item.get("segurar", true) == true, "ponto_no_lugar_de": item.get("ponto_no_lugar_de", {}), "ajustes": ajustes, "maos": maos}


# --- O que vai para o jogo ---

## Copia para `destino` (a pasta de um projeto do Godot) tudo o que o jogo recebe, e nada mais: execucao/, os shaders do MToon
## usados, as licenças, os créditos, o estoque e os NPCs com o que eles usam. `ids` vazio = todos; o que já foi antes fica lá. `teste` leva os bonecos de
## teste (só para provar num projeto vazio), e a pasta sai marcada. Devolve {"arquivos", "bytes", "erro"}.
func pacote(destino: String, ids: PackedStringArray = PackedStringArray(), teste: bool = false) -> Dictionary:
	var falhou := func(erro: String) -> Dictionary: return {"arquivos": 0, "bytes": 0, "erro": erro}
	var comum := pasta.path_join(COMUM_DE_TESTE if teste else COMUM)
	var npcs := ler_estoque(pasta.path_join(ESTOQUE_DE_TESTE if teste else ESTOQUE)).filter(
		func(n: Dictionary) -> bool: return ids.is_empty() or ids.has(str(n["id"])))
	if npcs.is_empty() or (not ids.is_empty() and npcs.size() != ids.size()):
		return falhou.call("não há %s em %s" % ["boneco de teste" if teste else "NPC de entrega com o que foi pedido", pasta])
	var levar := {}
	for arquivo: String in _arquivos_de(Entrega.EXECUCAO) + _arquivos_de(comum.path_join(ItensVivos.PASTA)) + PackedStringArray([comum.path_join(DESENHOS_E_MARCAS)]):
		levar[arquivo] = true
	for npc: Dictionary in npcs:
		var cenas := PackedStringArray([npc["cena"]])
		for traje: Dictionary in npc.get("trajes", {}).values():
			cenas.append(traje["cena"])
		for cena: String in cenas:
			var falta := Entrega.o_que_falta_no_jogo(cena, comum)
			if not falta.is_empty():
				return falhou.call("%s: %s" % [cena, falta[0]])
			levar[cena] = true
		for arquivo: String in _arquivos_de(str(npc["cena"]).get_base_dir()):
			if not arquivo.get_extension() in ["scn", "import", "uid"]:
				levar[arquivo] = true
	var fila := levar.keys()
	while not fila.is_empty():
		for usado: String in Entrega.usados_por(fila.pop_back()):
			if not levar.has(usado):
				levar[usado] = true
				fila.append(usado)
	for arquivo: String in levar.keys():
		if FileAccess.file_exists(arquivo + ".uid"):
			levar[arquivo + ".uid"] = true
	var bytes := 0
	for arquivo: String in levar:
		var para := destino.path_join(arquivo.trim_prefix("res://"))
		DirAccess.make_dir_recursive_absolute(para.get_base_dir())
		var erro := DirAccess.copy_absolute(ProjectSettings.globalize_path(arquivo), ProjectSettings.globalize_path(para))
		if erro != OK:
			return falhou.call("não consegui copiar %s (%s)" % [arquivo, error_string(erro)])
		bytes += FileAccess.get_size(arquivo)
	var no_destino := destino.path_join(pasta.trim_prefix("res://")) if pasta.begins_with("res://") else destino.path_join("npcs")
	# Quem já estava no jogo e não veio agora continua no estoque dele.
	var estoque := no_destino.path_join(ESTOQUE_DE_TESTE if teste else ESTOQUE)
	var agora := npcs.map(func(n: Dictionary) -> String: return n["id"])
	for n: Dictionary in ler_estoque(estoque):
		if not agora.has(n["id"]) and FileAccess.file_exists(destino.path_join(str(n["cena"]).trim_prefix("res://"))):
			npcs.append(n)
	npcs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["id"] < b["id"])
	var erros: Array[Error] = [Dados.gravar(estoque, {"formato": "fabrica_estoque", "versao": VERSAO, "npcs": npcs}),
		_gravar_texto(no_destino.path_join("CREDITOS.txt"), creditos())]
	if teste:
		erros.append(_gravar_texto(no_destino.path_join("SO_TESTE.txt"), Entrega.AVISO_DE_TESTE + "\n"))
	for licenca: String in LICENCAS:
		erros.append(_gravar_texto(destino.path_join(licenca.trim_prefix("res://")), FileAccess.get_file_as_string(licenca)))
	if erros.any(func(e: Error) -> bool: return e != OK):
		return falhou.call("não consegui gravar o estoque e os créditos em %s" % destino)
	return {"arquivos": levar.size() + erros.size(), "bytes": bytes, "erro": ""}


## O que o jogo tem de levar junto: o MToon e o importador são MIT, que pede o aviso de direitos.
static func creditos() -> String:
	var texto := "Personagens feitos com a Fábrica de Personagens.\n\nEles usam trabalhos de outras pessoas, com a licença MIT. Os avisos abaixo têm de ir junto com o jogo,\n" \
		+ "numa tela de créditos ou num arquivo ao lado dele.\n"
	for licenca: String in LICENCAS:
		texto += "\n--- %s ---\n\n%s\n" % [LICENCAS[licenca], FileAccess.get_file_as_string(licenca).replace("\r\n", "\n").strip_edges()]
	return texto


static func _gravar_texto(caminho: String, texto: String) -> Error:
	DirAccess.make_dir_recursive_absolute(caminho.get_base_dir())
	var arquivo := FileAccess.open(caminho, FileAccess.WRITE)
	if arquivo == null:
		return FileAccess.get_open_error()
	arquivo.store_string(texto)
	return OK


static func _arquivos_de(dir: String) -> PackedStringArray:
	var lista := PackedStringArray()
	if DirAccess.dir_exists_absolute(dir):
		for arquivo: String in DirAccess.get_files_at(dir):
			lista.append(dir.path_join(arquivo))
		for sub: String in DirAccess.get_directories_at(dir):
			lista.append_array(_arquivos_de(dir.path_join(sub)))
	return lista


## Apaga de _comum/ as malhas, texturas e shaders que nenhuma cena da pasta usa mais (receita que mudou, NPC apagado).
## Devolve quantos arquivos saíram, ou -1 se alguma cena não deu para ler (aí não apaga nada).
func limpar_sobras() -> int:
	var usados := {}
	for cena: String in _arquivos_de(pasta):
		if cena.ends_with(".scn"):
			var dela := Entrega.usados_por(cena)
			if dela.is_empty():
				return -1
			for usado: String in dela:
				usados[usado] = true
	var sairam := 0
	for comum: String in [COMUM, COMUM_DE_TESTE]:
		for tipo: String in ["malhas", "texturas", "shaders"]:
			for arquivo: String in _arquivos_de(pasta.path_join(comum).path_join(tipo)):
				if not usados.has(arquivo.trim_suffix(".uid")) and DirAccess.remove_absolute(ProjectSettings.globalize_path(arquivo)) == OK:
					sairam += 1
	_feitos.clear()
	return sairam
