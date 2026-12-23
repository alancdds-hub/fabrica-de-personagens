@tool
extends Resource
## Descreve uma base (corpo + peças) sem amarrar o plugin ao VRoid.
## Cada base é um .tres em addons/fabrica_personagens/bases/.

@export var id: String = ""
@export var nome: String = ""
## Origem da arte: vroid, quaternius, makehuman, propria.
@export var fonte: String = "vroid"
@export var estilo: String = "anime"
@export var sexo: String = "f"

@export_group("Arquivos")
## Pasta das peças, relativa à pasta de personagens (ajuste do projeto).
@export var pasta: String = ""
@export var arquivo_corpo: String = "corpo_careca.vrm"
@export var arquivo_catalogo: String = "catalogo.json"
@export var formato_peca: String = "{tipo}/{nome}.vrm"
@export var formato_previa: String = "_previas/{nome}.png"

@export_group("Encaixes")
## Ordem em que aparecem no painel. O nome do encaixe é o "tipo" do catálogo.
@export var encaixes: PackedStringArray = []
## Rótulo mostrado no painel: encaixe -> texto.
@export var rotulos: Dictionary = {}
## Encaixes que não podem ser usados juntos: encaixe -> lista de encaixes.
@export var conflitos: Dictionary = {}

@export_group("Esqueleto")
@export var nome_esqueleto: String = "GeneralSkeleton"


func rotulo(encaixe: String) -> String:
	return str(rotulos.get(encaixe, encaixe.capitalize()))


## Vale nos dois sentidos, mesmo que o .tres só liste um deles.
func conflitam(a: String, b: String) -> bool:
	return (conflitos.get(a, []) as Array).has(b) or (conflitos.get(b, []) as Array).has(a)
