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
| `cores` | alvo → cor: `pele`, `cabelo`, `olhos`, `sobrancelha`, `roupa`; sem o alvo, fica a cor da textura | sim |
| `semente` | 0 a 4294967295; é o último sorteio usado | só ao sortear |
| `travas` | o que o sorteio não muda: nome do encaixe (`"cabelo"`) ou `cor:` + alvo (`"cor:cabelo"`) | só ao sortear |
| `perfil`, `classe` | perfil de sorteio: `campones`, `artesao`, `nobre`, `guarda` ou `heroi` com classe `guerreiro`, `arqueiro`, `mago` ou `sacerdote`; vazio = livre | só ao sortear |
| `formas` (−1 a 1), `decalques`, `regiao`, `animacoes` | guardados; etapas futuras | não |

**Neutra de base:** a receita não supõe nada sobre o VRoid. Encaixes, conflitos (vestido tira cima e baixo; conjunto tira tudo menos o cabelo), pastas e nome do esqueleto ficam no `PerfilDeBase`. Base nova = um `.tres` novo na pasta `bases/`.

**Sorteio:** mesma semente + mesmo perfil + mesmas travas (com o que está travado) + mesmo catálogo = mesma receita. Peça nova no catálogo muda o resultado de uma semente, mas a receita salva guarda as peças e não muda. Travar o que saiu e sortear a mesma semente não mexe no resto; se a peça travada briga com o traje, a trava vence. Trajes, pesos, peças fora do sorteio (`fora_do_sorteio`), paletas e a tabela de materiais que recebem cor ficam no `PerfilDeBase`.

**Perfis de sorteio:** um `.tres` por perfil em `addons/fabrica_personagens/perfis/` (`nucleo/perfil_de_sorteio.gd`), com os trajes, as peças de cada encaixe (ids de todas as bases juntos) e as paletas de roupa e cabelo. A trava vence o perfil, e o `fora_do_sorteio` da base continua valendo.

**Código DNA:** a receita num texto curto (`DNA1-...`, umas 80 letras), em `nucleo/dna.gd`. Leva tudo menos as travas e não depende do catálogo. Na aba: copie pelo botão, ou cole no campo DNA e aperte Enter. Código cortado ou alterado é recusado.

**Histórico e favoritos:** cada sorteio entra no histórico (os 100 últimos, em `user://fabrica_personagens/historico.json`). Favoritar guarda uma cópia do NPC como está naquele momento em `favoritos.json`, na pasta de receitas. Trazer um deles, ou um DNA, abre um NPC ainda não salvo; Ctrl+Z volta.

**Cores:** em `cabelo`, `olhos` e `sobrancelha` a textura vira cinza clara e é tingida (castanho vira loiro). Em `pele` e `roupa` a cor só multiplica a textura: os detalhes continuam, mas roupa escura não clareia. O material original nunca é alterado.

**Modo conversa:** com a receita aberta ou salva na aba, o arquivo é olhado a cada meio segundo (com a aba na tela). Se mudar por fora, a prévia recarrega e Ctrl+Z volta. Se houver mudança não salva na aba, nada é trocado sem perguntar. JSON inválido ou pela metade, ou base que não existe, só mostra um aviso. Para começar: salve o NPC na aba e peça ao Claude Code para mudar esse `.npc.json`.

**Fotos:** **Retrato** salva o busto do NPC da tela; **Folha de 20** sorteia 20 NPCs com a base, o perfil e as travas da tela, sem mexer no NPC atual, e grava ao lado um `.txt` com o DNA de cada um. A pasta padrão é `res://fotos_npcs` (muda nos ajustes do projeto) e leva um `.gdignore`, para as fotos não entrarem na exportação do jogo.

**Editada à mão ou por IA:** campo que falta fica no padrão, valor errado vira aviso no painel e o resto carrega. Campo que o plugin não conhece volta igual ao salvar. O arquivo é gravado em `.novo` e só depois trocado, para nunca ficar pela metade.
