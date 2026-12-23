@tool
extends Resource
## Orienta o sorteio para um tipo de NPC (camponês, guarda, herói mago...): que peças, cores,
## profissões e frases combinam. Um .tres por perfil em addons/fabrica_personagens/perfis/.
##
## Os ids das peças de todas as bases ficam juntos; cada base usa só os que o catálogo dela tem. As
## travas e o fora_do_sorteio da base continuam valendo. O sorteio está em sorteador.gd.

## Vai para o campo "perfil" da receita.
@export var id: String = ""
## Vai para o campo "classe" da receita. Só os heróis usam.
@export var classe: String = ""
@export var nome: String = ""
## Ordem na lista do painel.
@export var ordem: int = 0
## Como os trajes do PerfilDeBase, mais as peças que servem em cada encaixe:
## {"encaixes": ["cima", "baixo"], "peso": 2.0, "pecas": {"cima": [...], "baixo": [...]}}
@export var trajes: Array[Dictionary] = []
## encaixe -> ids, para o que não está no traje (cabelo e calçado). Encaixe fora daqui usa todas.
@export var pecas: Dictionary = {}
## alvo -> PackedColorArray. Alvo fora daqui usa a paleta da base.
@export var paletas: Dictionary = {}
## Ficha de quem sai com este perfil. Vazio = as listas do "Livre" (fichas/banco.tres).
@export var profissoes_f: PackedStringArray = []
@export var profissoes_m: PackedStringArray = []
## Sem marca de gênero: a mesma lista serve para os dois.
@export var frases: PackedStringArray = []
