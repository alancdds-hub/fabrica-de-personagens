@tool
extends RefCounted
## Ajudas para os arquivos .json do plugin: gravar sem deixar pela metade e arrumar o que foi lido.

## Mais fundo que isto, um dado volta como veio (o GDScript tem limite de chamadas).
const FUNDO := 32


## Cópia do que veio do JSON com os números inteiros de volta a inteiros: o leitor do Godot devolve
## tudo com vírgula, e sem isto um 3 de um módulo desconhecido voltaria para o arquivo como 3.0.
static func arrumar(valor: Variant, nivel: int = 0) -> Variant:
	if nivel >= FUNDO:
		return valor
	if valor is float and is_finite(valor) and valor == floorf(valor) and absf(valor) <= 9007199254740991.0:
		return int(valor)
	if valor is Dictionary:
		var d := {}
		for chave: Variant in valor:
			d[str(chave)] = arrumar(valor[chave], nivel + 1)
		return d
	if valor is Array:
		return valor.map(func(item: Variant) -> Variant: return arrumar(item, nivel + 1))
	return valor


## O dado tem mais níveis (lista dentro de lista...) que o máximo?
static func fundo_demais(valor: Variant, maximo: int) -> bool:
	if not (valor is Dictionary or valor is Array):
		return false
	if maximo <= 0:
		return true
	for item: Variant in (valor.values() if valor is Dictionary else valor):
		if fundo_demais(item, maximo - 1):
			return true
	return false


## {"dados": Dictionary ou null, "erro": texto com a linha}. Só lê JSON: nada do arquivo é executado.
static func de_texto(texto: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(texto) != OK:
		return {"dados": null, "erro": "linha %d: %s" % [json.get_error_line() + 1, json.get_error_message()]}
	if not json.data is Dictionary:
		return {"dados": null, "erro": "não é um objeto { }"}
	return {"dados": json.data, "erro": ""}


## Grava num arquivo temporário e só depois troca, para nunca deixar um arquivo pela metade.
static func gravar(caminho: String, dados: Dictionary) -> Error:
	var err := DirAccess.make_dir_recursive_absolute(caminho.get_base_dir())
	if err != OK:
		return err
	var temporario := caminho + ".novo"
	var arquivo := FileAccess.open(temporario, FileAccess.WRITE)
	if arquivo == null:
		return FileAccess.get_open_error()
	var gravou := arquivo.store_string(JSON.stringify(dados, "\t", false) + "\n")
	arquivo.close()
	if not gravou:
		DirAccess.remove_absolute(temporario)
		return ERR_FILE_CANT_WRITE
	return DirAccess.rename_absolute(temporario, caminho)


## Só letras minúsculas sem acento, números e os sinais dados. Serve para ids que viram nome de arquivo.
static func id_simples(id: String, minimo: int, maximo: int, sinais: String = "_") -> bool:
	if id.length() < minimo or id.length() > maximo:
		return false
	for letra: String in id:
		if not ("abcdefghijklmnopqrstuvwxyz0123456789" + sinais).contains(letra):
			return false
	return true
