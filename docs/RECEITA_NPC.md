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
	"ficha": { "nome": "Ana", "profissao": "padeira", "frase": "Volte amanhã, ainda falta o acabamento." },
	"animacoes": []
}
```

| Campo | O que é | Já muda a prévia? |
|---|---|---|
| `base` | id de um `.tres` em `addons/fabrica_personagens/bases/` | sim |
| `pecas` | encaixe → id da peça; sem o encaixe, fica sem a peça | sim |
| `ficha.nome`, `ficha.profissao`, `ficha.frase` | ficha do NPC; aparece na aba, nas listas e na folha | — |
| `cores` | alvo → cor: `pele`, `cabelo`, `olhos`, `sobrancelha`, `roupa`; sem o alvo, fica a cor da textura | sim |
| `semente` | 0 a 4294967295; é o último sorteio usado | só ao sortear |
| `travas` | o que o sorteio não muda: nome do encaixe (`"cabelo"`), `cor:` + alvo (`"cor:cabelo"`) ou `ficha:` + campo (`"ficha:nome"`, `"ficha:profissao"`, `"ficha:frase"`) | só ao sortear |
| `perfil`, `classe` | perfil de sorteio: `campones`, `artesao`, `nobre`, `guarda` ou `heroi` com classe `guerreiro`, `arqueiro`, `mago` ou `sacerdote`; vazio = livre | só ao sortear |
| `regiao` | `floresta`, `litoral` ou `montanha`; vazio = sem região. Muda as cores do sorteio | só ao sortear |
| `formas` (−1 a 1), `decalques`, `animacoes` | guardados; etapas futuras | não |

**Neutra de base:** a receita não supõe nada sobre o VRoid. Encaixes, conflitos (vestido tira cima e baixo; conjunto tira tudo menos o cabelo), pastas e nome do esqueleto ficam no `PerfilDeBase`. Base nova = um `.tres` novo na pasta `bases/`.

**Sorteio:** mesma semente + mesmo perfil + mesma região + mesmas travas (com o que está travado) + mesmo catálogo = mesma receita. Peça nova no catálogo muda o resultado de uma semente, mas a receita salva guarda as peças e não muda. Travar o que saiu e sortear a mesma semente não mexe no resto; se a peça travada briga com o traje, a trava vence. Trajes, pesos, peças fora do sorteio (`fora_do_sorteio`), paletas e a tabela de materiais que recebem cor ficam no `PerfilDeBase`.

**Perfis de sorteio:** um `.tres` por perfil em `addons/fabrica_personagens/perfis/` (`nucleo/perfil_de_sorteio.gd`), com os trajes, as peças de cada encaixe (ids de todas as bases juntos) e as paletas de roupa e cabelo. A trava vence o perfil, e o `fora_do_sorteio` da base continua valendo.

**Ficha sorteada:** o sorteio também dá nome, profissão e frase, em português e conforme o sexo e o perfil. Os nomes ficam em `fichas/banco.tres` (com as profissões e frases do "Livre") e cada perfil tem as suas profissões e frases no próprio `.tres`. A ficha usa um gerador separado (`nucleo/ficha.gd`): semente antiga dá a mesma aparência de antes, e travar o nome não muda a profissão nem a frase. Escrever num campo da aba já o trava; apagar tudo destrava. Receita antiga sem profissão e frase continua sem elas até sortear ou apertar **Preencher o que falta**. Acrescentar item numa lista muda a ficha que uma semente dá; a receita salva guarda o texto.

**Regiões:** um `.tres` por região em `addons/fabrica_personagens/regioes/` (`nucleo/regiao.gd`), só com `id`, `nome`, `ordem` e `paletas`. A paleta da região vale mais que a do perfil, e a do perfil mais que a da base; o alvo que a região não define segue o perfil. Peças e ficha não mudam, e a trava vence. Região nova = um arquivo novo na pasta.

**Lote e variações** (`nucleo/lote.gd`, aba **Lote**): gera muitos NPCs sem repetir no mesmo lote (mesmas peças e mesmas cores de pele, cabelo e roupa contam como repetido) e, enquanto houver, sem repetir nome. Mesma semente de lote + mesmas opções + mesmo catálogo = mesmo lote, e os 10 primeiros de um lote de 100 são o lote de 10. Cada NPC guarda a própria semente, que o recria na aba. Com "Manter o travado", as cores travadas valem para todos e as peças, para o mesmo sexo; nome e frase travados não se copiam. **Variações** mudam uma ou duas coisas do NPC da tela (cabelo, uma peça, cor do cabelo ou da roupa), nunca pele, olhos, ficha nem o que está travado. **Salvar marcados** grava `<nome>.npc.json` na pasta de receitas, com `_2`, `_3` se já houver. O núcleo não depende da aba: `Lote.new().gerar({"quantidade": 12, "perfil": "guarda", "semente": 7})`.

**Código DNA:** a receita num texto curto (`DNA1-...`, umas 80 letras, ou perto de 200 com a ficha), em `nucleo/dna.gd`. Leva tudo menos as travas e não depende do catálogo. Na aba: copie pelo botão, ou cole no campo DNA e aperte Enter. Código cortado ou alterado é recusado.

**Histórico e favoritos:** cada sorteio entra no histórico (os 100 últimos, em `user://fabrica_personagens/historico.json`). Favoritar guarda uma cópia do NPC como está naquele momento em `favoritos.json`, na pasta de receitas. Trazer um deles, ou um DNA, abre um NPC ainda não salvo; Ctrl+Z volta.

**Cores:** em `cabelo`, `olhos` e `sobrancelha` a textura vira cinza clara e é tingida (castanho vira loiro). Em `pele` e `roupa` a cor só multiplica a textura: os detalhes continuam, mas roupa escura não clareia. O material original nunca é alterado.

**Modo conversa:** com a receita aberta ou salva na aba, o arquivo é olhado a cada meio segundo (com a aba na tela). Se mudar por fora, a prévia recarrega e Ctrl+Z volta. Se houver mudança não salva na aba, nada é trocado sem perguntar. JSON inválido ou pela metade, ou base que não existe, só mostra um aviso. Para começar: salve o NPC na aba e peça ao Claude Code para mudar esse `.npc.json`.

**Fotos:** **Retrato** salva o busto do NPC da tela; **Folha de 20** sorteia 20 NPCs com a base, o perfil, a região e as travas da tela (cada um com seu nome), sem mexer no NPC atual, e grava ao lado um `.txt` com o DNA de cada um. A pasta padrão é `res://fotos_npcs` (muda nos ajustes do projeto) e leva um `.gdignore`, para as fotos não entrarem na exportação do jogo.

**Editada à mão ou por IA:** campo que falta fica no padrão, valor errado vira aviso no painel e o resto carrega. Campo que o plugin não conhece volta igual ao salvar. O arquivo é gravado em `.novo` e só depois trocado, para nunca ficar pela metade.
