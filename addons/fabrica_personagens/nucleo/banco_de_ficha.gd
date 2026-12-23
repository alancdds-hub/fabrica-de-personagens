@tool
extends Resource
## Nomes, profissões e frases que o sorteio usa. Os nomes valem para todos os perfis; as profissões e
## frases daqui são as do "Livre" (cada perfil de sorteio tem as suas no próprio .tres).
##
## Acrescentar um item muda a ficha que uma semente dá; a receita salva guarda o texto e não muda.

@export var nomes_f: PackedStringArray = []
@export var nomes_m: PackedStringArray = []
@export var profissoes_f: PackedStringArray = []
@export var profissoes_m: PackedStringArray = []
## Sem marca de gênero ("cansado", "obrigada"): a mesma lista serve para todos.
@export var frases: PackedStringArray = []
