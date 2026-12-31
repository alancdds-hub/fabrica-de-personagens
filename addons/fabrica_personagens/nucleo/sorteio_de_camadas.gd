@tool
extends RefCounted
## Camadas no sorteio (tatuagem, bordado e, no rosto, rugas, sardas, pintas, maquiagem e barba), com moderação: a chance de
## cada tipo está nos desenhos ("chances"), o perfil pode trocá-la (PerfilDeSorteio.camadas) e as etiquetas, a idade e o sexo
## pesam. Sai no máximo uma camada de cada tipo. Desenho que diz "idades" só é sorteado nelas (a ruga funda é de velho).
##
## Só a partir do catálogo 9 (CATALOGO_DESDE), e as do rosto, do 17: receita de versão anterior sorteia como sempre. Os
## números são próprios (não saem do gerador das peças), então nada mais muda com isto. O sorteio só troca a camada que ele
## mesmo pôs ("sorteada"): a escrita à mão fica, e a trava "camadas" segura todas. Criança não sorteia nenhuma. Desenho do
## projeto não entra no sorteio, para a mesma semente dar o mesmo NPC em qualquer projeto.
##
## A roupa não entra na conta (travar ou trocar uma peça não muda a camada): bordado de barra numa roupa sem barra só não
## aparece, sem aviso, e volta a aparecer se a roupa mudar.

const PerfilDeBase := preload("perfil_de_base.gd")
const PerfilDeSorteio := preload("perfil_de_sorteio.gd")
const ReceitaNpc := preload("receita_npc.gd")
const Etiquetas := preload("etiquetas.gd")
const Desenhos := preload("desenhos.gd")
const Dados := preload("dados.gd")

const CATALOGO_DESDE := 9
## Ordem fixa: a primeira fica por baixo.
const TIPOS: Array[String] = ["tatuagem", "bordado", "rugas", "sardas", "pintas", "maquiagem", "barba"]
## Tipo -> a primeira versão do catálogo que o sorteia, se não for a CATALOGO_DESDE.
const TIPO_DESDE := {"rugas": 17, "sardas": 17, "pintas": 17, "maquiagem": 17, "barba": 17}


static func sortear(r: ReceitaNpc, perfil: PerfilDeBase, perfil_npc: PerfilDeSorteio) -> void:
	if r.catalogo < CATALOGO_DESDE or r.travado(ReceitaNpc.TRAVA_DAS_CAMADAS):
		return
	r.decalques = r.decalques.filter(func(c: Variant) -> bool: return not (c is Dictionary and c.get("sorteada", false) == true))
	if r.e_crianca():
		return
	var lugares: Dictionary = perfil.dados_das_camadas().get("lugares", {})
	var desenhos: Desenhos = Desenhos.do_projeto()
	var etiquetas: Array[Dictionary] = []
	if not r.etiquetas.is_empty():
		etiquetas = Etiquetas.do_projeto().conhecidas(r.etiquetas)
	for tipo: String in TIPOS:
		if r.catalogo < int(TIPO_DESDE.get(tipo, CATALOGO_DESDE)):
			continue
		var chance := float(desenhos.chances.get(tipo, 0.0))
		if perfil_npc != null and (perfil_npc.camadas.get(tipo) is float or perfil_npc.camadas.get(tipo) is int):
			chance = float(perfil_npc.camadas[tipo])
		chance *= float(desenhos.chances_por_idade.get(r.idade, {}).get(tipo, 1.0))
		chance *= float(desenhos.chances_por_sexo.get(r.sexo, {}).get(tipo, 1.0))
		if not etiquetas.is_empty():
			chance *= Etiquetas.do_projeto().peso_do_jeito(etiquetas, "camadas", tipo)
		if _fracao(r.semente, tipo) >= minf(chance, 0.9):
			continue
		# Quem já tem uma camada deste tipo, posta à mão, não ganha outra.
		if r.decalques.any(func(c: Variant) -> bool: return c is Dictionary and desenhos.desenho(str(c.get("desenho", ""))).get("tipo", "") == tipo):
			continue
		var opcoes: Array[Dictionary] = []
		for d: Dictionary in desenhos.lista(tipo):
			if d.has("idades") and not d["idades"].has(r.idade if not r.idade.is_empty() else "adulto"):
				continue
			if d.get("do_projeto", false) != true and d.get("lugares", []).any(func(l: String) -> bool: return lugares.has(l)):
				opcoes.append(d)
		if opcoes.is_empty():
			continue
		opcoes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["id"]) < str(b["id"]))
		var d := opcoes[mini(int(_fracao(r.semente, tipo + ":desenho") * opcoes.size()), opcoes.size() - 1)]
		var cabem: Array = d["lugares"].filter(func(l: String) -> bool: return lugares.has(l))
		r.decalques.append(Dados.arrumar({"desenho": d["id"], "lugar": cabem[mini(int(_fracao(r.semente, tipo + ":lugar") * cabem.size()), cabem.size() - 1)],
			"forca": snappedf(lerpf(0.7, 1.0, _fracao(r.semente, tipo + ":forca")), 0.05), "sorteada": true}))


static func _fracao(semente: int, campo: String) -> float:
	return ("%d camada:%s" % [semente, campo]).md5_buffer().decode_u32(0) / 4294967296.0
