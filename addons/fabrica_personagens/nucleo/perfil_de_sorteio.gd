@tool
extends Resource
## Orienta o sorteio para um tipo de NPC (camponês, guarda, herói mago...): que peças, cores,
## itens, emblema, profissões e frases combinam. Um .tres por perfil em addons/fabrica_personagens/perfis/ ou na pasta
## de perfis do projeto (res://perfis). É só dado: perfil novo não mexe em código (docs/RECEITA_NPC.md, "Criar um
## perfil").
##
## Os ids das peças de todas as bases ficam juntos; cada base usa só os que o catálogo dela tem. As
## travas e o fora_do_sorteio da base continuam valendo. O sorteio está em sorteador.gd.

## Vai para o campo "perfil" da receita.
@export var id: String = ""
## Vai para o campo "classe" da receita, quando um id tem mais de um perfil: herói mago, fiel e líder da Chama...
@export var classe: String = ""
@export var nome: String = ""
## Ordem na lista do painel.
@export var ordem: int = 0
## Como os trajes do PerfilDeBase, mais as peças que servem em cada encaixe:
## {"encaixes": ["cima", "baixo"], "peso": 2.0, "pecas": {"cima": [...], "baixo": [...]}}
## Com "fonte" ("propria"), o traje só vale nas bases dessa fonte; havendo algum, os trajes sem fonte não entram nelas.
@export var trajes: Array[Dictionary] = []
## encaixe -> ids, para o que não está no traje (cabelo e calçado). Encaixe fora daqui usa todas.
@export var pecas: Dictionary = {}
## O que ele carrega, um item por campo de módulo: {"campo": "equipamento/mao_direita", "pesos": {"espada": 3.0,
## "machado": 1.0, "": 1.0}}. A chave dos pesos é o id do item (itens/*.itens.json) e "" é ficar sem nada. Aceita
## "desde_catalogo" e "ate_catalogo", como os trajes.
@export var itens: Array[Dictionary] = []
## Emblema na roupa: {"desenho": "chama", "lugar": "peito", "peso": 3.0}, com "cor_1" e "cor_2" se não forem as do
## desenho; {"desenho": "", "peso": 1.0} é ficar sem. Também aceita "desde_catalogo" e "ate_catalogo".
@export var emblemas: Array[Dictionary] = []
## Quanto o sorteio varia o corpo deste perfil: id da forma, do conjunto (peso_geral) ou "altura" -> [menor, maior]. O
## que não está aqui usa a faixa da base (sorteio_do_corpo). Só vale para catálogo 6 em diante.
@export var formas: Dictionary = {}
## Que idades este tipo de NPC costuma ter: id da idade -> peso (jovem, adulto, velho). Vazio = o peso padrão de cada
## idade (idades/*.idades.json); o que está aqui troca o padrão só desta idade. Só vale para catálogo 6 em diante.
@export var idades: Dictionary = {}
## Chance de sair com cada tipo de camada: {"tatuagem": 0.35, "bordado": 0.0}. O tipo que não está aqui usa a chance dos
## desenhos (desenhos/*.desenhos.json). Só vale para catálogo 9 em diante.
@export var camadas: Dictionary = {}
## alvo -> cores, em PackedColorArray ou em textos: ["#8fa6cc", "#ffffff"]. Alvo fora daqui usa a paleta da base.
@export var paletas: Dictionary = {}
## Sobrenomes e apelidos que vêm depois do nome do banco. Sem marca de gênero: servem para os dois sexos. Um texto
## vazio na lista quer dizer "só o nome". Lista vazia: o perfil usa os nomes do banco como estão.
@export var sobrenomes: PackedStringArray = []
## Ficha de quem sai com este perfil. Vazio = as listas do "Livre" (fichas/banco.tres).
@export var profissoes_f: PackedStringArray = []
@export var profissoes_m: PackedStringArray = []
## Sem marca de gênero: a mesma lista serve para os dois.
@export var frases: PackedStringArray = []


## A paleta de um alvo, ou "senao" se o perfil não a define.
func paleta(alvo: String, senao: PackedColorArray) -> PackedColorArray:
	var cores: Variant = paletas.get(alvo)
	if cores == null or cores is PackedColorArray:
		return senao if cores == null else cores
	var lidas := PackedColorArray()
	for cor: Variant in cores:
		if cor is Color or Color.html_is_valid(str(cor)):
			lidas.append(cor if cor is Color else Color.html(str(cor)))
	return senao if lidas.is_empty() else lidas
