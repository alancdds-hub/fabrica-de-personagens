@tool
extends Resource
## Uma região da vila: só paletas. Um .tres por região em addons/fabrica_personagens/regioes/.
##
## No sorteio, a paleta da região vale mais que a do perfil, e a do perfil mais que a da base. O alvo
## que a região não define segue o perfil. A trava continua vencendo tudo. Peças não mudam.

## Vai para o campo "regiao" da receita.
@export var id: String = ""
@export var nome: String = ""
## Ordem na lista do painel.
@export var ordem: int = 0
## alvo ("pele", "cabelo", "olhos", "roupa") -> PackedColorArray.
@export var paletas: Dictionary = {}
