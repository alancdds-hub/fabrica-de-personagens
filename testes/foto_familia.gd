extends SceneTree
## Folha de família: os dois pais na primeira linha e os filhos nas outras, para ver se parecem da mesma
## família. Precisa de tela. Grava um PNG por família e um .txt com o DNA de cada um.
##   godot --path . --script testes/foto_familia.gd -- <pasta de saída> [filhos por família] [criancas]
## Com "criancas", os filhos saem crianças (sempre com a roupa infantil completa; sem ela não sai foto).

const Configuracao := preload("res://addons/fabrica_personagens/nucleo/configuracao.gd")
const PerfilDeBase := preload("res://addons/fabrica_personagens/nucleo/perfil_de_base.gd")
const CatalogoPecas := preload("res://addons/fabrica_personagens/nucleo/catalogo_pecas.gd")
const ReceitaNpc := preload("res://addons/fabrica_personagens/nucleo/receita_npc.gd")
const Montador := preload("res://addons/fabrica_personagens/nucleo/montador.gd")
const Sorteador := preload("res://addons/fabrica_personagens/nucleo/sorteador.gd")
const Dna := preload("res://addons/fabrica_personagens/nucleo/dna.gd")
const Lote := preload("res://addons/fabrica_personagens/nucleo/lote.gd")
const EstudioFotos := preload("res://addons/fabrica_personagens/painel/estudio_fotos.gd")

## Cada família: a mãe (base feminina) e o pai (base masculina), com cores bem diferentes.
const FAMILIAS: Array[Dictionary] = [
	{
		"mae": {"nome": "Helena Duarte", "semente": 11, "cabelo": "cabelo_f05", "cores": {"pele": "#f7e3d4", "cabelo": "#a8452a", "olhos": "#5f9457"}},
		"pai": {"nome": "Bento Lima", "semente": 12, "cabelo": "cabelo_m07", "cores": {"pele": "#a0704c", "cabelo": "#221c1b", "olhos": "#8a5a34"}},
		"semente": 3,
	},
	{
		"mae": {"nome": "Luzia Prado", "semente": 21, "cabelo": "cabelo_f08", "cores": {"pele": "#5f3d2b", "cabelo": "#221c1b", "olhos": "#8a5a34"}},
		"pai": {"nome": "Caio Prado", "semente": 22, "cabelo": "cabelo_m03", "cores": {"pele": "#f2d5c0", "cabelo": "#f0ddab", "olhos": "#4f86c6"}},
		"semente": 8,
	},
]

var _montadores: Dictionary = {}
var _estudio: EstudioFotos


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var saida := args[0] if args.size() > 0 else "fotos_npcs"
	var filhos_por_familia := int(args[1]) if args.size() > 1 else 10
	var criancas := args.size() > 2 and args[2] == "criancas"
	DirAccess.make_dir_recursive_absolute(saida)
	await process_frame
	_estudio = EstudioFotos.new()
	root.add_child(_estudio)
	var bases := Configuracao.carregar_bases()
	var agora := Time.get_datetime_string_from_system().replace(":", "").replace("-", "").replace("T", "_")
	for i: int in FAMILIAS.size():
		var familia := FAMILIAS[i]
		var mae := _pai(bases[0], familia["mae"])
		var pai := _pai(bases[1], familia["pai"])
		var lote := Lote.new()
		var filhos := lote.gerar({"quantidade": filhos_por_familia, "semente": familia["semente"], "pais": [mae, pai],
			"idade": "crianca" if criancas else ""})
		if filhos.is_empty():
			print("ERRO ", lote.erro)
			continue
		var fotos: Array[Image] = []
		var linhas := PackedStringArray(["Família %d: mãe %s, pai %s" % [i + 1, mae.ficha["nome"], pai.ficha["nome"]], ""])
		fotos.append(await _foto(mae, "Mãe · %s" % mae.ficha["nome"]))
		fotos.append(await _foto(pai, "Pai · %s" % pai.ficha["nome"])) 
		for vazio: int in EstudioFotos.COLUNAS - 2:
			fotos.append(Image.create_empty(EstudioFotos.CELULA.x, EstudioFotos.CELULA.y, false, Image.FORMAT_RGB8))
		linhas.append("mãe  %s" % Dna.codificar(mae, bases))
		linhas.append("pai  %s" % Dna.codificar(pai, bases))
		for j: int in filhos.size():
			var filho := filhos[j]
			fotos.append(await _foto(filho, "%s %d · %s" % ["Filha" if filho.sexo == "f" else "Filho", j + 1, filho.ficha["nome"]]))
			linhas.append("%02d  %s" % [j + 1, Dna.codificar(filho, bases)])
		var caminho := ProjectSettings.globalize_path(saida).path_join("familia%s_%d_%s.png" % ["_com_criancas" if criancas else "", i + 1, agora])
		EstudioFotos.juntar(fotos).save_png(caminho)
		var arquivo := FileAccess.open(caminho.get_basename() + ".txt", FileAccess.WRITE)
		arquivo.store_string("\n".join(linhas) + "\n")
		arquivo.close()
		print("FOLHA ", caminho)
	_estudio.limpar()
	quit()


func _pai(base: PerfilDeBase, dados: Dictionary) -> ReceitaNpc:
	var catalogo := CatalogoPecas.new(base, Configuracao.pasta_personagens())
	var vazia := ReceitaNpc.new()
	vazia.usar_base(base)
	var pai: ReceitaNpc = Sorteador.sortear(vazia, dados["semente"], catalogo)
	pai.pecas["cabelo"] = dados["cabelo"]
	for alvo: String in dados["cores"]:
		pai.cores[alvo] = Color(dados["cores"][alvo])
	pai.cores["sobrancelha"] = pai.cores["cabelo"]
	pai.ficha["nome"] = dados["nome"]
	pai.id = "npc_%s" % str(dados["nome"]).to_snake_case().replace(" ", "_").replace("_", "")
	return pai


func _foto(r: ReceitaNpc, legenda: String) -> Image:
	if not _montadores.has(r.base):
		for base: PerfilDeBase in Configuracao.carregar_bases():
			if base.id == r.base:
				_montadores[r.base] = Montador.new(CatalogoPecas.new(base, Configuracao.pasta_personagens()))
	var montador: Montador = _montadores[r.base]
	var personagem := montador.montar(r)
	for aviso: String in montador.avisos:
		print("AVISO ", aviso)
	if personagem == null:
		return Image.create_empty(EstudioFotos.CELULA.x, EstudioFotos.CELULA.y, false, Image.FORMAT_RGB8)
	return await _estudio.foto_corpo(personagem, montador.catalogo.perfil, legenda)
