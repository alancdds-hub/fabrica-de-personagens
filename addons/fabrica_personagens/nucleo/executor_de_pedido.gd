@tool
extends RefCounted
## O que o comando `pedir.gd` faz, sem depender da linha de comando: recebe os argumentos e devolve {"codigo", "texto", "json"}.
## Assim os testes chamam esta classe direto, e o terminal só imprime o que ela devolve.
##
## Código de saída (como em ferramentas/godot/assar.gd): 0 = tudo certo; 1 = algum NPC não saiu (falta de peças, ou não assou);
## 2 = pedido errado ou recusado (nada foi gravado).
##
## Tudo o que o comando diz está em docs/PEDIDOS.md.

const Pedido := preload("pedido.gd")
const Vocabulario := preload("vocabulario.gd")
const Gerador := preload("gerador_de_pedido.gd")
const Cidade := preload("cidade.gd")
const Parecido := preload("parecido.gd")
const Configuracao := preload("configuracao.gd")
const Assador := preload("assador.gd")
const CarregadorModelo := preload("carregador_modelo.gd")
const EstudioFotos := preload("../painel/estudio_fotos.gd")
const Lote := preload("lote.gd")
const Dados := preload("dados.gd")

const FORMATO := "fabrica_pedido"
const VERSAO := 1
const TEMAS: Dictionary = {
	"perfis": "os perfis de sorteio (camponês, guarda, herói...) e as classes",
	"regioes": "as regiões que mudam as cores e as peças",
	"pecas": "as peças de cada base, com os nomes que a descrição entende (cabelo, roupa)",
	"cores": "as cores que a descrição entende, com o código de cada uma",
	"formas": "as formas do corpo e do rosto, o mínimo e o máximo de cada uma, e as palavras para pedi-las",
	"palavras": "as palavras de tamanho, idade, altura, peso, beleza, sexo e quantidade",
	"itens": "os itens (arma, escudo, chapéu...) e em que lugar ficam",
	"etiquetas": "a personalidade e a fama que se pode pedir",
	"trajes": "os trajes extras que se pode pedir (festa, trabalho)",
	"idades": "as idades (jovem, adulto, velho) e as faixas em anos",
	"cidades": "as cidades já criadas e quantos moradores têm",
}
## Opções que levam um valor (aceitam --opcao=valor e --opcao valor).
const COM_VALOR: Array[String] = ["--cidade", "--semente", "--json", "--descricao", "--receitas", "--pasta", "--cidades", "--pacote",
	"--saida", "--relatorio", "--parecido"]
const SEM_VALOR: Array[String] = ["--so-mostrar", "--so-gravar", "--teste", "--estrito", "--sem-evitar", "--ajuda", "--limpar", "--sem-conferir"]
const USO := "Uso: godot --headless --path . --script ferramentas/godot/pedir.gd -- \"12 camponeses e 2 guardas\" [--cidade=vila_do_moinho] " \
	+ "[--semente=7] [--teste] [--so-mostrar] [--saida=json]   (todas as opções: --ajuda; o que se pode pedir: --listar)"

var _linhas: PackedStringArray = []
var _como_texto := true
var _arvore: SceneTree


## Roda um pedido. `arvore` só é usada para abrir a janela dos retratos (sem --headless).
func executar(argumentos: PackedStringArray, arvore: SceneTree = null) -> Dictionary:
	_arvore = arvore
	_linhas = PackedStringArray()
	var opcoes := _ler_argumentos(argumentos)
	if not opcoes["erro"].is_empty():
		return _errado(opcoes["erro"], opcoes)
	_como_texto = opcoes["saida"] != "json"
	if opcoes["ajuda"]:
		return _resposta(0, {"ok": true, "ajuda": true}, opcoes, _ajuda())
	if opcoes["listar"]:
		return _listar(opcoes)
	var texto: String = opcoes["frase"]
	var origem := "frase"
	if not opcoes["json"].is_empty():
		if not texto.is_empty():
			return _errado("use a frase ou o arquivo de pedido (--json=), não os dois", opcoes)
		if not FileAccess.file_exists(opcoes["json"]):
			return _errado("não existe o arquivo de pedido %s" % opcoes["json"], opcoes)
		texto = FileAccess.get_file_as_string(opcoes["json"])
		origem = "json"
	if texto.strip_edges().is_empty():
		return _errado("faltou dizer o que pedir: uma frase entre aspas (\"12 camponeses e 2 guardas\") ou --json=arquivo", opcoes)

	var voc: Vocabulario = Vocabulario.do_projeto(true)
	if voc.dados.is_empty():
		return _errado("não achei o dicionário de palavras (pedidos/palavras.pedidos.json): %s" % "; ".join(voc.erros), opcoes)
	var analise := Pedido.de_frase(texto, voc) if origem == "frase" else Pedido.de_json(texto, voc)
	var base := {"formato": FORMATO, "versao": VERSAO, "pedido": texto if origem == "frase" else opcoes["json"], "origem": origem}
	for erro_do_dicionario: String in voc.erros:
		analise["avisos"].append("dicionário: %s" % erro_do_dicionario)
	if not analise["recusa"].is_empty():
		_dizer(analise["recusa"])
		base.merge({"ok": false, "recusado": true, "recusa": analise["recusa"], "gravado": false}, true)
		return _resposta(2, base, opcoes)
	if not analise["erro"].is_empty():
		return _errado(analise["erro"], opcoes, base)
	if opcoes["estrito"] and not analise["nao_entendi"].is_empty():
		for linha: String in analise["nao_entendi"]:
			_dizer("não entendi: %s" % linha)
		_dizer("PEDIDO ERRADO: com --estrito, o que não foi entendido para tudo. Nada foi gravado.")
		base.merge({"ok": false, "recusado": false, "nao_entendi": analise["nao_entendi"], "gravado": false}, true)
		return _resposta(2, base, opcoes)

	var cidade_id: String = opcoes["cidade"] if not opcoes["cidade"].is_empty() else analise["cidade"]
	var cidade: Cidade = null
	if not cidade_id.is_empty():
		var pasta_cidades: String = opcoes["cidades"] if not opcoes["cidades"].is_empty() else Configuracao.pasta_cidades()
		cidade = Cidade.abrir(cidade_id, pasta_cidades) as Cidade
		if not cidade.erro.is_empty():
			return _errado(cidade.erro, opcoes, base)
	var semente := int(opcoes["semente"]) if opcoes["semente"] != null else int(analise["semente"])
	var era_de_teste := Configuracao.bonecos_de_teste
	Configuracao.bonecos_de_teste = era_de_teste or opcoes["teste"]
	var gerador := Gerador.new(voc)
	Configuracao.bonecos_de_teste = era_de_teste
	var antes := cidade.moradores.size() if cidade != null else 0
	var limite := 0 if opcoes["sem_evitar"] else int(opcoes["parecido"])
	var gerou := gerador.gerar(analise, {"semente": semente, "limite": limite, "cidade": cidade})
	var avisos: PackedStringArray = PackedStringArray(analise["avisos"]) + gerador.avisos
	var pedidos := 0
	for g: Dictionary in analise["grupos"]:
		pedidos += int(g["quantidade"])

	_dizer("PEDIDO: %s" % (texto.strip_edges() if origem == "frase" else "arquivo %s" % opcoes["json"]))
	_dizer("SEMENTE: %d%s" % [gerador.semente_usada, " (sorteada; para repetir o mesmo pedido use --semente=%d)" % gerador.semente_usada if gerador.semente_sorteada else ""])
	if cidade != null:
		_dizer("CIDADE: %s (já morava gente: %d)" % [cidade.nome, antes])
	_entendido(analise)
	_listar_avisos("NÃO ENTENDI", analise["nao_entendi"])
	_listar_avisos("AVISOS", avisos)
	var assados: Array[Dictionary] = []
	var gravou := false
	var caminhos := PackedStringArray()
	var erro_de_gravar := ""
	var codigo := 0
	if not gerou:
		_dizer("NENHUM NPC SAIU: %s" % gerador.erro)
		codigo = 1
	else:
		_dizer("NPCs (%d de %d pedidos):" % [gerador.receitas.size(), pedidos])
		for i: int in gerador.resumos.size():
			_dizer("  %d. %s" % [i + 1, _linha_do_npc(gerador.resumos[i])])
		if gerador.receitas.size() < pedidos:
			codigo = 1
		if not opcoes["so_mostrar"]:
			var pasta_receitas: String = opcoes["receitas"] if not opcoes["receitas"].is_empty() else Configuracao.pasta_receitas()
			var gravado := gerador.gravar(pasta_receitas)
			caminhos = gravado["caminhos"]
			gravou = not caminhos.is_empty()
			erro_de_gravar = gravado["erro"]
			if not erro_de_gravar.is_empty():
				_dizer("NÃO GRAVEI TUDO: %s" % erro_de_gravar)
				codigo = 1
			if gravou:
				_dizer("GRAVADO: %d receitas em %s" % [caminhos.size(), pasta_receitas])
				if cidade != null and erro_de_gravar.is_empty():
					_dizer("CIDADE %s: agora com %d moradores (%s)" % [cidade.nome, cidade.moradores.size(), cidade.caminho()])
			if gravou and not opcoes["so_gravar"]:
				var cod_assar := await _assar(caminhos, gerador, opcoes, assados)
				codigo = maxi(codigo, cod_assar)
		else:
			_dizer("SÓ MOSTREI: nada foi gravado nem assado (tire --so-mostrar para gravar).")
	var dados := base.duplicate()
	dados.merge({
		"ok": codigo == 0, "recusado": false, "semente": gerador.semente_usada, "semente_sorteada": gerador.semente_sorteada,
		"cidade": cidade.id if cidade != null else "", "moradores_antes": antes,
		"moradores_depois": cidade.moradores.size() if cidade != null else 0,
		"so_mostrar": opcoes["so_mostrar"], "gravado": gravou, "receitas": Array(caminhos), "pedidos": pedidos,
		"feitos": gerador.receitas.size(), "grupos": _grupos(analise), "npcs": gerador.resumos, "nao_entendi": analise["nao_entendi"],
		"avisos": Array(avisos), "parecidos_inevitaveis": gerador.parecidos_inevitaveis, "incompletos": gerador.incompletos,
		"assados": assados, "erro_de_gravar": erro_de_gravar,
	}, true)
	_dizer("RESULTADO: %d NPCs%s" % [gerador.receitas.size(), "" if codigo == 0 else " (algo não saiu: veja acima)"])
	return _resposta(codigo, dados, opcoes)


# --- Argumentos ---

func _ler_argumentos(argumentos: PackedStringArray) -> Dictionary:
	var o := {"erro": "", "frase": "", "json": "", "cidade": "", "semente": null, "receitas": "", "pasta": "", "cidades": "", "pacote": "",
		"saida": "texto", "relatorio": "", "parecido": Parecido.LIMITE_PADRAO, "so_mostrar": false, "so_gravar": false, "teste": false,
		"estrito": false, "sem_evitar": false, "ajuda": false, "limpar": false, "sem_conferir": false, "listar": false, "tema": ""}
	var frases := PackedStringArray()
	var i := 0
	while i < argumentos.size():
		var a := argumentos[i]
		i += 1
		if not a.begins_with("--"):
			frases.append(a)
			continue
		var nome := a.get_slice("=", 0)
		var tem_valor := a.contains("=")
		var valor := a.substr(nome.length() + 1) if tem_valor else ""
		if nome == "--listar":
			o["listar"] = true
			o["tema"] = valor.strip_edges().to_lower() if tem_valor else (argumentos[i] if i < argumentos.size() and not argumentos[i].begins_with("-") and TEMAS.has(argumentos[i].to_lower()) else "")
			if not tem_valor and not o["tema"].is_empty():
				i += 1
		elif SEM_VALOR.has(nome):
			if tem_valor:
				o["erro"] = "a opção %s não leva valor" % nome
				return o
			o[nome.trim_prefix("--").replace("-", "_")] = true
		elif COM_VALOR.has(nome):
			if not tem_valor:
				if i >= argumentos.size():
					o["erro"] = "faltou o valor de %s (use %s=valor)" % [nome, nome]
					return o
				valor = argumentos[i]
				i += 1
			var chave := nome.trim_prefix("--")
			if chave == "descricao":
				frases.append(valor)
			elif chave == "semente":
				if not valor.is_valid_int() or int(valor) < 0:
					o["erro"] = "--semente tem de ser um número inteiro, de 0 para cima (veio \"%s\")" % valor
					return o
				o["semente"] = int(valor)
			elif chave == "parecido":
				if not valor.is_valid_int() or int(valor) < 3 or int(valor) > 6:
					o["erro"] = "--parecido tem de ser de 3 a 6 (quantos dos 6 traços iguais bastam para dizer que são parecidos; o padrão é %d)" % Parecido.LIMITE_PADRAO
					return o
				o["parecido"] = int(valor)
			elif chave == "saida":
				if valor != "json" and valor != "texto":
					o["erro"] = "--saida é \"texto\" ou \"json\" (veio \"%s\")" % valor
					return o
				o["saida"] = valor
			else:
				o[chave] = valor
		else:
			o["erro"] = "não conheço a opção %s (veja --ajuda)" % nome
			return o
	o["frase"] = " ".join(frases).strip_edges()
	for chave: String in ["receitas", "pasta", "cidades"]:
		if not o[chave].is_empty() and not o[chave].begins_with("res://"):
			o["erro"] = "--%s tem de ser dentro do projeto (res://...): os arquivos guardam esse caminho" % chave
			return o
	if o["so_mostrar"] and o["so_gravar"]:
		o["erro"] = "--so-mostrar e --so-gravar não combinam: um não grava nada, o outro grava e não assa"
	return o


# --- Saída ---

func _dizer(texto: String) -> void:
	_linhas.append(texto)


func _errado(motivo: String, opcoes: Dictionary, base: Dictionary = {}) -> Dictionary:
	_linhas = PackedStringArray()
	_como_texto = opcoes.get("saida", "texto") != "json"
	_dizer("PEDIDO ERRADO: %s" % motivo)
	_dizer(USO)
	var dados := base.duplicate()
	dados.merge({"formato": FORMATO, "versao": VERSAO, "ok": false, "recusado": false, "erro": motivo, "gravado": false}, true)
	return _resposta(2, dados, opcoes)


func _resposta(codigo: int, dados: Dictionary, opcoes: Dictionary, texto_proprio: String = "") -> Dictionary:
	dados["codigo"] = codigo
	var json := JSON.stringify(dados)
	var texto := texto_proprio if not texto_proprio.is_empty() else "\n".join(_linhas)
	var relatorio: String = opcoes.get("relatorio", "")
	if not relatorio.is_empty():
		var f := FileAccess.open(relatorio, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(dados, "\t"))
			f.close()
	return {"codigo": codigo, "texto": texto, "json": json, "dados": dados,
		"saida": json if opcoes.get("saida", "texto") == "json" else texto}


func _entendido(analise: Dictionary) -> void:
	var grupos: Array = analise["grupos"]
	_dizer("ENTENDI (%d %s):" % [grupos.size(), "grupo" if grupos.size() == 1 else "grupos"])
	for g: Dictionary in grupos:
		var partes := PackedStringArray(g["entendido"])
		_dizer("  - %d× «%s»%s" % [g["quantidade"], g["texto"], (": " + "; ".join(partes)) if not partes.is_empty() else " (sorteio puro)"])


func _listar_avisos(titulo: String, lista: Array) -> void:
	if lista.is_empty():
		return
	_dizer("%s:" % titulo)
	for item: Variant in lista:
		_dizer("  - %s" % item)


func _grupos(analise: Dictionary) -> Array:
	var saida := []
	for g: Dictionary in analise["grupos"]:
		saida.append({"texto": g["texto"], "quantidade": g["quantidade"], "sexo": g["sexo"], "perfil": g["perfil"], "classe": g["classe"],
			"idade": g["idade"], "entendido": g["entendido"], "nao_entendi": g["nao_entendi"], "avisos": g["avisos"], "descritivo": g["descritivo"]})
	return saida


func _linha_do_npc(r: Dictionary) -> String:
	var formas: Array = []
	for forma: String in r["corpo"]:
		formas.append([forma, float(r["corpo"][forma])])
	for forma: String in r["rosto"]:
		formas.append([forma, float(r["rosto"][forma])])
	formas.sort_custom(func(a: Array, b: Array) -> bool: return absf(a[1]) > absf(b[1]))
	var corpo := PackedStringArray()
	for par: Array in formas.slice(0, 4):
		corpo.append("%s %s" % [str(par[0]).trim_prefix("corpo_").trim_prefix("rosto_"), par[1]])
	var partes := PackedStringArray([
		"%s (%s%s, %s)" % [r["nome"], "mulher" if r["sexo"] == "f" else "homem", ", " + r["perfil"] if not r["perfil"].is_empty() else "", r["idade"]],
		"cabelo %s %s" % [str(r["cabelo"]).trim_prefix("cabelo_") if not str(r["cabelo"]).is_empty() else "(nenhum)", r["cor_cabelo"]],
		"pele %s" % r["pele"], "roupa %s" % str(r["roupa"]).replace("=", ":"), "altura %s" % r["altura"]])
	if not corpo.is_empty():
		partes.append("forma: %s" % ", ".join(corpo))
	if not r["itens"].is_empty():
		partes.append("itens: %s" % ", ".join(PackedStringArray(r["itens"])))
	if not r["trajes"].is_empty():
		partes.append("trajes extras: %s" % ", ".join(PackedStringArray(r["trajes"])))
	if not str(r["receita"]).is_empty():
		partes.append(str(r["receita"]).get_file())
	return " | ".join(partes)


# --- Assar ---

func _assar(caminhos: PackedStringArray, gerador: Gerador, opcoes: Dictionary, assados: Array[Dictionary]) -> int:
	var falta := CarregadorModelo.falta_importador()
	if not falta.is_empty():
		_dizer("NÃO ASSEI: %s (as receitas já estão gravadas)" % falta)
		return 1
	var assador := Assador.new(opcoes["pasta"])
	var teste: bool = opcoes["teste"]
	var assar_opcoes := {"teste": teste}
	if opcoes["sem_conferir"]:
		assar_opcoes["conferir_roupa"] = false
	if DisplayServer.get_name() != "headless" and _arvore != null:
		assar_opcoes["estudio"] = EstudioFotos.new()
		_arvore.root.add_child(assar_opcoes["estudio"])
	var ids := PackedStringArray()
	var motivos: Dictionary = {}
	for i: int in caminhos.size():
		var r := await assador.assar_arquivo(caminhos[i], assar_opcoes)
		assados.append({"receita": caminhos[i], "passa": r.passa, "cena": r.cena, "motivos": Array(r.motivos), "avisos": Array(r.avisos),
			"roupa": Array(r.roupa), "fotos": Array(r.fotos)})
		if not r.roupa.is_empty():
			_dizer("%s:\n%s" % [r.nome, "\n".join(r.texto_da_roupa())])
		if r.passa:
			ids.append(r.id)
		else:
			for motivo: String in r.motivos:
				motivos[motivo] = int(motivos.get(motivo, 0)) + 1
	if assar_opcoes.has("estudio"):
		(assar_opcoes["estudio"] as Node).queue_free()
	for folha: String in assador.gravar_folhas():
		_dizer("FOLHA DA CONFERÊNCIA: %s" % folha)
	if opcoes["limpar"]:
		_dizer("Sobras apagadas: %d" % assador.limpar_sobras())
	if not opcoes["pacote"].is_empty() and not ids.is_empty():
		var levado := assador.pacote(opcoes["pacote"], ids, teste)
		_dizer("PACOTE: %s" % ("%d arquivos, %.1f MB em %s" % [levado["arquivos"], levado["bytes"] / 1048576.0, opcoes["pacote"]]
			if levado["erro"].is_empty() else "NÃO SAIU: %s" % levado["erro"]))
	_dizer("ASSADOS: %d de %d%s" % [ids.size(), caminhos.size(), " (boneco de teste: não vai para um jogo)" if teste and not ids.is_empty() else ""])
	for motivo: String in motivos:
		_dizer("  não assou (%d): %s" % [motivos[motivo], motivo])
		if not teste and motivo.contains("VRoid"):
			_dizer("  (esta receita é da base do VRoid: serve só de boneco de teste, com --teste; o NPC para o jogo sai da base própria)")
	return 0 if ids.size() == caminhos.size() else 1


# --- Listar ---

func _listar(opcoes: Dictionary) -> Dictionary:
	var tema: String = opcoes["tema"]
	var voc: Vocabulario = Vocabulario.do_projeto(true)
	var dados := {"formato": FORMATO, "versao": VERSAO, "ok": true, "tema": tema}
	if tema.is_empty():
		_dizer("O que se pode pedir (use --listar=tema):")
		for t: String in TEMAS:
			_dizer("  %-10s %s" % [t, TEMAS[t]])
		dados["temas"] = TEMAS
		return _resposta(0, dados, opcoes)
	var lista: Array = []
	match tema:
		"perfis":
			for p in voc.perfis:
				lista.append({"id": p.id, "classe": p.classe, "nome": p.nome})
				_dizer("  %s%s: %s" % [p.id, "/" + p.classe if not p.classe.is_empty() else "", p.nome])
		"regioes":
			for r in voc.regioes:
				lista.append({"id": r.id, "nome": r.nome})
				_dizer("  %s: %s" % [r.id, r.nome])
		"pecas":
			lista = _pecas(voc)
		"cores":
			var cores := voc.mapa("cores")
			for nome: String in cores:
				lista.append({"nome": nome, "hex": cores[nome].get("hex", ""), "palavras": cores[nome].get("palavras", [])})
				_dizer("  %s %s: %s" % [nome, cores[nome].get("hex", ""), ", ".join(PackedStringArray(cores[nome].get("palavras", [])))])
			_dizer("  Também vale um código: cabelo #aa5522, roupa #8fa6cc. A pele fica no tom mais próximo da paleta da base.")
		"formas":
			lista = _formas(voc)
		"palavras":
			lista = _palavras(voc)
		"itens":
			for id: String in voc.itens.itens:
				var campo := str(voc.dados.get("item_campo_padrao", ""))
				var campos := voc.mapa("itens_campos")
				for c: String in campos:
					if campos[c] is Array and campos[c].has(id):
						campo = c
				lista.append({"id": id, "nome": voc.itens.itens[id].get("nome", id), "campo": campo})
				_dizer("  %s (%s): fica em %s" % [id, voc.itens.itens[id].get("nome", id), campo])
		"etiquetas":
			for id: String in voc.etiquetas.etiquetas:
				lista.append({"id": id, "nome": voc.etiquetas.etiquetas[id].get("nome", id)})
				_dizer("  %s" % id)
		"trajes":
			var trajes := voc.mapa("trajes_extras")
			for id: String in trajes:
				lista.append({"id": id, "nome": trajes[id].get("nome", id), "palavras": trajes[id].get("palavras", [])})
				_dizer("  %s (%s): diga, por exemplo, \"%s\"" % [id, trajes[id].get("nome", id), trajes[id].get("palavras", [""])[0]])
		"idades":
			var faixas := voc.mapa("idade_por_anos")
			for id: String in faixas:
				lista.append({"id": id, "de": faixas[id][0], "ate": faixas[id][1], "palavras": voc.mapa("idades").get(id, [])})
				_dizer("  %s: de %s a %s anos (palavras: %s)" % [id, faixas[id][0], faixas[id][1], ", ".join(PackedStringArray(voc.mapa("idades").get(id, [])))])
			_dizer("  Só se pede adulto (18 anos ou mais) por descrição. \"Jovem\" é adulto jovem.")
		"cidades":
			var pasta: String = opcoes["cidades"] if not opcoes["cidades"].is_empty() else Configuracao.pasta_cidades()
			for c: Dictionary in Cidade.resumo_das_cidades(pasta):
				lista.append(c)
				_dizer("  %s (%s): %d moradores" % [c["id"], c["nome"], c["moradores"]])
			if lista.is_empty():
				_dizer("  (nenhuma cidade em %s; ela nasce no primeiro pedido com --cidade=nome)" % pasta)
		_:
			return _errado("não conheço o tema «%s» (temas: %s)" % [tema, ", ".join(TEMAS.keys())], opcoes)
	dados["lista"] = lista
	_linhas.insert(0, "%s (%s):" % [tema.to_upper(), TEMAS[tema]])
	return _resposta(0, dados, opcoes)


func _pecas(voc: Vocabulario) -> Array:
	var saida := []
	var lote := Lote.new()
	var tags_cabelo := voc.tags_de_pecas("cabelos")
	var tags_roupa := voc.tags_de_pecas("roupas")
	for base in lote.bases:
		var cat := lote.catalogo(base)
		_dizer("Base %s (%s)%s:" % [base.id, "feminina" if base.sexo == "f" else "masculina", "" if cat.erro.is_empty() else " SEM PEÇAS: " + cat.erro])
		for encaixe: String in base.encaixes:
			var ids := PackedStringArray()
			for p in cat.do_encaixe(encaixe):
				if cat.serve(p.id, false):
					var tags: Array = tags_cabelo.get(p.id, tags_roupa.get(p.id, []))
					ids.append(p.id + (" [%s]" % ", ".join(PackedStringArray(tags)) if not tags.is_empty() else ""))
			ids.sort()
			if not ids.is_empty():
				_dizer("  %s: %s" % [encaixe, "; ".join(ids)])
				saida.append({"base": base.id, "encaixe": encaixe, "pecas": Array(ids)})
	return saida


func _formas(voc: Vocabulario) -> Array:
	var saida := []
	var lote := Lote.new()
	for base in lote.bases:
		_dizer("Base %s:" % base.id)
		for forma: String in base.formas:
			var lim := base.limites_da_forma(forma)
			saida.append({"base": base.id, "forma": forma, "minimo": snappedf(lim.x, 0.01), "maximo": snappedf(lim.y, 0.01)})
			_dizer("  %s: de %s a %s" % [forma, snappedf(lim.x, 0.01), snappedf(lim.y, 0.01)])
		for conjunto: String in base.conjuntos:
			var lim := base.limites_do_conjunto(conjunto)
			saida.append({"base": base.id, "forma": conjunto, "minimo": snappedf(lim.x, 0.01), "maximo": snappedf(lim.y, 0.01)})
			_dizer("  %s (controle geral): de %s a %s" % [conjunto, snappedf(lim.x, 0.01), snappedf(lim.y, 0.01)])
		var altura := base.limites_da_altura()
		_dizer("  altura: de %s a %s da altura média" % [snappedf(altura.x, 0.01), snappedf(altura.y, 0.01)])
	_dizer("Palavras para as partes do corpo (diga a parte e depois o tamanho: \"busto grande\", \"pernas finas\"):")
	var partes := voc.mapa("partes")
	for parte: String in partes:
		_dizer("  %s: %s -> forma %s" % [parte, ", ".join(PackedStringArray(partes[parte].get("palavras", []))), partes[parte].get("formas", {})])
	return saida


func _palavras(voc: Vocabulario) -> Array:
	var saida := []
	var grupos := [
		["quantidade", "quantidades", "mapa_de_numeros"], ["sexo", "sexos", "mapa_de_listas"], ["idade", "idades", "mapa_de_listas"],
		["tamanho (nível)", "niveis", "niveis"], ["modificador", "modificadores", "mapa_de_numeros"], ["corpo geral", "gerais", "grupos"],
		["altura", "alturas", "grupos"], ["beleza", "beleza", "grupos"], ["estilo de cabelo", "cabelos", "estilos"],
		["tipo de roupa", "roupas", "tipos"], ["cor", "cores", "grupos"]]
	for g: Array in grupos:
		var mapa := voc.mapa(g[1])
		var linha := PackedStringArray()
		match g[2]:
			"mapa_de_numeros":
				linha = PackedStringArray(mapa.keys())
			"mapa_de_listas":
				for k: String in mapa:
					linha.append("%s (%s)" % [k, ", ".join(PackedStringArray(mapa[k]))] if mapa[k] is Array else k)
			"estilos":
				for k: String in mapa.get("estilos", {}):
					linha.append("%s (%s)" % [k, ", ".join(PackedStringArray(mapa["estilos"][k]))])
			"tipos":
				for k: String in mapa.get("tipos", {}):
					linha.append("%s (%s)" % [k, ", ".join(PackedStringArray(mapa["tipos"][k].get("palavras", [])))])
			_:
				for k: String in mapa:
					var d: Variant = mapa[k]
					linha.append("%s (%s)" % [k, ", ".join(PackedStringArray(d.get("palavras", [])))] if d is Dictionary else k)
		saida.append({"grupo": g[0], "palavras": Array(linha)})
		_dizer("  %s: %s" % [g[0], "; ".join(linha)])
	_dizer("  Não existem no catálogo (a descrição avisa e diz o mais próximo): %s" % ", ".join(PackedStringArray(voc.mapa("roupas").get("nao_existem", {}).keys())))
	return saida


func _ajuda() -> String:
	return "\n".join(PackedStringArray([
		"PEDIR NPCs POR UMA LINHA OU POR DESCRIÇÃO (docs/PEDIDOS.md)",
		"",
		USO,
		"",
		"O pedido:",
		"  \"12 camponeses e 2 guardas\"        quantidade e tipo (sorteio puro)",
		"  \"uma mulher alta, gorda, de busto grande e cabelo ruivo comprido\"   por descrição (só adultos)",
		"  --json=pedido.json                  o mesmo pedido num arquivo JSON simples (formato em docs/PEDIDOS.md)",
		"Opções:",
		"  --cidade=nome      a cidade que guarda quem já mora nela; o pedido evita parecidos com eles",
		"  --semente=N        mesmo pedido + mesma semente (+ mesma cidade) = mesmos NPCs",
		"  --so-mostrar       só mostra o que sairia; não grava nada",
		"  --so-gravar        grava as receitas e a cidade, mas não assa",
		"  --teste            faz bonecos de teste, com as peças do VRoid: servem para olhar, e não podem ir para um jogo",
		"  --estrito          qualquer coisa não entendida para o pedido (código 2)",
		"  --parecido=N       de 3 a 6: quantos dos 6 traços iguais dizem \"parecido\" (padrão %d)" % Parecido.LIMITE_PADRAO,
		"  --sem-evitar       não evita parecidos",
		"  --sem-conferir     não procura peça atravessando peça ao assar",
		"  --saida=json       imprime só uma linha de JSON; --relatorio=arq.json grava o JSON num arquivo",
		"  --receitas=res://x  --pasta=res://x  --cidades=res://x  --pacote=pasta   onde gravar",
		"  --listar[=tema]    o que se pode pedir: %s" % ", ".join(TEMAS.keys()),
		"  --ajuda            este texto",
		"Código de saída: 0 = tudo certo; 1 = algum NPC não saiu ou não assou; 2 = pedido errado ou recusado (nada gravado).",
	]))
