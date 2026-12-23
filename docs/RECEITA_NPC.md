# Receita do NPC (`.npc.json`)

Um arquivo de texto por NPC, só com ids, cores e números: nenhuma arte vai dentro. O código é `addons/fabrica_personagens/nucleo/receita_npc.gd`. A pasta padrão é `res://receitas` (muda em Projeto > Configurações do Projeto > Fabrica Personagens).

```json
{
	"versao": 1,
	"tipo": "personagem",
	"fonte": "vroid",
	"estilo": "anime",
	"base": "vroid_feminino",
	"sexo": "f",
	"semente": 0,
	"perfil": "",
	"classe": "",
	"regiao": "",
	"pecas": { "cabelo": "cabelo_f05", "vestido": "vestido_f01", "calcado": "calcado_f01" },
	"cores": { "cabelo": "#a03010" },
	"formas": { "peso": 0.25 },
	"decalques": [],
	"travas": [],
	"ficha": { "nome": "Ana", "profissao": "", "frase": "" },
	"animacoes": []
}
```

| Campo | O que é | Já muda a prévia? |
|---|---|---|
| `base` | id de um `.tres` em `addons/fabrica_personagens/bases/` | sim |
| `pecas` | encaixe → id da peça; sem o encaixe, fica sem a peça | sim |
| `ficha.nome` | nome do NPC (aparece no painel) | — |
| `cores`, `semente`, `travas` | guardados; quem usa é a F3 parte 2 | não |
| `formas` (−1 a 1), `decalques`, `perfil`, `classe`, `regiao`, `animacoes` | guardados; etapas futuras | não |

**Neutra de base:** a receita não supõe nada sobre o VRoid. Encaixes, conflitos (vestido tira cima e baixo; conjunto tira tudo menos o cabelo), pastas e nome do esqueleto ficam no `PerfilDeBase`. Base nova = um `.tres` novo na pasta `bases/`.

**Editada à mão ou por IA:** campo que falta fica no padrão, valor errado vira aviso no painel e o resto carrega. Campo que o plugin não conhece volta igual ao salvar. O arquivo é gravado em `.novo` e só depois trocado, para nunca ficar pela metade.
