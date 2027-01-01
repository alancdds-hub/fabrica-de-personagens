# Pedir NPCs por uma linha ou por descrição (A22.1)

Um comando de terminal comum sorteia, grava as receitas e assa. Não abre a aba, não usa rede nem IA, e qualquer programa que rode comandos (Claude Code, Sonnet, Antigravity, um script) pode usá-lo do mesmo jeito. O sorteio é o do lote (`nucleo/lote.gd`); não há outro.

```
godot --headless --path . --script ferramentas/godot/pedir.gd -- "12 camponeses e 2 guardas" --cidade=vila_do_moinho
```

Funciona igual no PowerShell e no Git Bash (aspas duplas em volta da frase; acento vale). Tudo depois do `--` é do comando.

## Comandos que mais servem

| Quero | Comando (depois do `--`) |
|---|---|
| Ver o que sairia, sem gravar nada | `"12 camponeses e 2 guardas" --so-mostrar` |
| Gravar as receitas, sem assar | `"12 camponeses e 2 guardas" --cidade=vila_do_moinho --so-gravar` |
| Gravar e assar um boneco de teste | `"12 camponeses e 2 guardas" --cidade=vila_do_moinho --teste` |
| Repetir exatamente o mesmo pedido | o mesmo texto com `--semente=7` (a semente usada aparece no resultado) |
| Pedido por descrição | `"uma mulher alta e gorda, de busto grande, cabelo ruivo comprido e roupa de festa"` |
| Pedido num arquivo JSON | `--json=pedido.json` |
| Resultado para um programa ler | `--saida=json` (uma linha só) ou `--relatorio=resultado.json` |
| O que posso pedir | `--listar` (temas) e `--listar=perfis`, `regioes`, `pecas`, `cores`, `formas`, `palavras`, `itens`, `etiquetas`, `trajes`, `idades`, `cidades` |
| Todas as opções | `--ajuda` |

Opções: `--cidade=nome`, `--semente=N`, `--so-mostrar`, `--so-gravar`, `--teste`, `--estrito`, `--parecido=3..6`, `--sem-evitar`, `--saida=json`, `--relatorio=arq.json`, `--receitas=res://pasta`, `--pasta=res://pasta` (onde assar), `--cidades=res://pasta`, `--pacote=pasta`, `--limpar`, `--sem-conferir`. Aceita também `--opcao valor`. Mais de uma frase solta é juntada numa só.

**Código de saída** (como em `assar.gd`): `0` tudo certo (aviso e "não entendi" não mudam o código); `1` algum NPC não saiu (faltou peça, ou a quantidade pedida não coube) ou não assou; `2` pedido errado ou **recusado** (nada foi gravado).

**Origem:** desde a BP1.3 o pedido usa a **base própria**, e o que sai pode ir para um jogo: `pedir.gd -- "6 camponeses e 2 guardas" --cidade=Vila` assa, confere a origem e termina com código 0. Com `--teste` ele usa as peças do VRoid e faz o boneco de teste, que não pode ir num jogo. A conferência de origem não foi afrouxada.

**Peças da base própria:** nove cabelos por sexo ([quais são](PROPORCOES_ROSTO.md#cabelos-bp22)): peça por "curto", "médio", "comprido", "ondulado", "rabo de cavalo", "coque", "trança", "duas tranças", "preso", "raspado", "cacheado", "calvo", "topete" ou "bagunçado". Roupa (BP2.5): além da de vila, peça por "vestido", "saia", "casaco", "colete", "camisa", "túnica", "sapato", "bota", "avental", "armadura", "hábito", "faixa", "ombreira", "luva", "manopla", "bota de aço", "lenço no rosto", "manto de folhas", "uniforme de guarda", "túnica de monge" ou "avental de alquimista", conforme o sexo. Pedido do que ainda não existe **avisa e usa o mais próximo**, sempre entre as roupas de morador. No cabelo, o comprimento pesa mais que o resto. "Roupa de festa" e "de trabalho" trocam as peças (festa: vestido ou casaco, com sapato; trabalho: avental) e as cores.

**Cor por peça:** na base própria, `calça preta, botas marrons e camisa branca` pinta cada uma. No boneco do VRoid a cor é uma só para a roupa toda.

## O pedido em uma linha

Quantidade e tipo de gente, em grupos: `"12 camponeses e 2 guardas"`, `"uma dúzia de guardas"`, `"3 heróis magos"`, `"5 taverneiras, 2 alquimistas e 1 joalheiro"`. Vale plural e singular, feminino e masculino (`camponesa` pede mulher), com ou sem acento, números em dígitos ou por extenso (`vinte e cinco`, `meia dúzia`). Perfil sem classe que tem várias (herói) sai em rodízio de classes. `"3 crianças"` e `"2 meninas"` seguem pelo caminho que o lote já tem, com a trava de criança inteira, e só assim (veja Limites).

## O pedido por descrição (só adultos)

Frase simples: o que se diz vira valor por um **dicionário em arquivo de dado** (`pedidos/palavras.pedidos.json`), sem rede e sem IA. O projeto pode ter o seu em `res://pedidos/*.pedidos.json` (listas somam, mapas se fundem).

- **Corpo e rosto:** busto/peito, bumbum, pernas, braços, ombros, barriga, cintura, rosto, nariz, queixo, mandíbula, olhos com *enorme, grande, pequeno, fino, grosso, comprido...* e *muito / um pouco*. Peso: *gordo, magro, magricela, robusto, forte, fraco, barrigudo...*. Altura: *altíssimo, alto, médio, baixo, baixinho* ou em metros (`1,90 m`). Rosto: *bonito, feio* (feio = nariz grande, queixo curto, olhos menores, mandíbula pesada).
- **Idade:** `jovem` (adulto jovem), `adulto`, `velho`, ou em anos: 18 a 29 jovem, 30 a 59 adulto, 60 ou mais velho.
- **Cabelo e cores:** estilo (*comprido, curto, médio, liso, cacheado, preso, coque, chiquinhas, franja, careca...*), cor do cabelo, da pele, dos olhos e da roupa por nome (`ruivo`, `azul`) ou código (`cabelo #aa5522`).
- **No rosto:** *barba, barba cheia, barba por fazer, bigode, cavanhaque, costeletas, rugas, olheiras, sardas, pinta, maquiagem, batom, blush...* (`desenhos_do_rosto` no dicionário). A cor vem logo depois (`barba ruiva`, `batom vermelho escuro`); a da barba vai também para o cabelo, se ele não foi dito. `sem barba` tira a que o sorteio poria. No JSON, vai em `descricao`.
- **Roupa e itens:** *vestido, conjunto, camisa, blusa, casaco, colete, túnica, calça, saia, bota, sapato, sandália*; itens como *espada, escudo, cajado, arco, chapéu...* (`--listar=itens`).
- **Personalidade e fama:** *vaidoso, valente, humilde, discreto, temido, famoso...* (`--listar=etiquetas`).
- **Traje a mais:** *roupa de festa*, *roupa de trabalho* viram o campo `trajes` da receita (peças em `trajes_extras` do dicionário). Se as peças não estiverem instaladas, avisa e fica sem.
- **Nome, ofício e frase:** `nome Josué Pereira` na frase; `nome`, `profissao` e `frase` no JSON.
- **O que não foi pedido** sai do sorteio do perfil, como no lote. O que foi pedido fica **travado** na receita.
- Cada valor respeita o mínimo e o máximo da base: `--listar=formas` mostra os limites. Passou do limite: usa o limite e **avisa**.

**O que não se entende aparece**, nunca some calado: `NÃO ENTENDI: «camaleão»: não conheço a palavra`, com sugestão quando é erro de digitação (`«comprdio»: quis dizer «comprido»?`). Peça que o catálogo não tem (óculos) dá **aviso**. Com `--estrito` qualquer "não entendi" para o pedido (código 2).

### O mesmo pedido em JSON (mais seguro para uma IA preencher)

```json
{
  "cidade": "Vila do Moinho",
  "semente": 7,
  "npcs": [
    { "quantidade": 2, "perfil": "guarda" },
    {
      "sexo": "f", "idade": 35, "altura": "alta", "peso": "gorda",
      "busto": "grande", "pernas": "grossas",
      "cabelo": { "estilo": "comprido", "cor": "ruivo" },
      "cores": { "olhos": "verde", "pele": "clara" },
      "roupa": { "tipo": "vestido", "cor": "azul" },
      "itens": ["cajado"], "personalidade": ["vaidosa"], "trajes": ["festa"],
      "nome": "Dalva", "profissao": "parteira", "frase": "Respira fundo."
    }
  ]
}
```

Campos do pedido: `cidade`, `semente`, `npcs` (lista). Campos de cada item: `quantidade`, `sexo` (`f`, `m` ou palavra), `perfil`, `classe`, `regiao`, `idade` (número, `jovem`, `adulto`, `velho`), `altura`, `peso`, `beleza`, `busto`, `bumbum`, `pernas`, `bracos`, `ombros`, `barriga`, `cintura`, `rosto`, `nariz`, `queixo`, `mandibula`, `olhos`, `pele`, `cabelo` (texto ou `{estilo, cor}`), `roupa` (texto ou `{tipo, cor}`), `itens`, `personalidade`, `etiquetas` (livres), `trajes`, `cores`, `nome`, `profissao`, `frase`, `descricao` (uma frase solta), `pecas` (`{"cabelo": "cabelo_f05"}`, por id) e `formas` (`{"corpo_busto": 0.5}`, valor direto). Campo que não existe aparece em "não entendi". Por baixo o JSON vira a mesma frase e passa pelo mesmo leitor: **frase e JSON dão o mesmo NPC** com a mesma semente (há teste disso).

## Cidade e parecidos

`--cidade=Vila do Moinho` abre (ou cria) `cidades/vila_do_moinho.cidade.json`, um texto no projeto com quem mora lá e os traços de cada um. O sorteio compara cada NPC novo com **os que já moram na cidade e com os do próprio pedido**, não só com os de agora. Sem `--cidade` ele compara só dentro do pedido.

**Medida de parecido** (`nucleo/parecido.gd`): seis traços, e dois NPCs são **parecidos se 5 ou mais** forem iguais (de 3 a 6 com `--parecido=N`):

1. mesma peça de cabelo; 2. cor do cabelo próxima; 3. pele próxima; 4. mesma roupa (conjunto, vestido, cima e baixo) com cor próxima; 5. corpo igual (nenhuma forma difere 0,30 ou mais, altura a menos de 0,04 e mesma idade); 6. rosto igual (formas `rosto_*` a menos de 0,30).

Na **base própria** vale mais uma regra: se os quatro primeiros (cabelo, cor do cabelo, pele e roupa) são iguais, já são parecidos, porque é o que se vê de longe. São umas 25 formas: por corpo e rosto quase ninguém sairia repetido na conta, e sairia na tela.

Bases diferentes nunca são parecidas. O lote tenta até 300 vezes achar um NPC não parecido; se não achar (pedido apertado demais, poucas peças), **sai o menos parecido e o resultado avisa**: `não deu para evitar que «X» fique parecido com «Y» (iguais: ...)`. Nunca trava. `--sem-evitar` desliga.

## Limites que não se afrouxam

- **Criança fica fora do pedido por descrição.** Pedido que junte criança, menor de idade, idade abaixo de 18 (em número ou por extenso, anos, meses ou semanas), adolescente, "aparência de criança", uniforme escolar, diminutivos e sinônimos com descrição de corpo, perfil, idade, arma ou item (ou em JSON) é **recusado**: `RECUSADO: ...`, código 2, e **nada é gravado, nem as outras linhas do mesmo pedido**. "Jovem" é adulto jovem. Um grupo com sexo de adulto e a palavra criança (`uma mulher com aparência de criança`) também é recusado.
- **Criança no pedido simples** (`3 crianças`, `2 meninas`) só passa quando é só isso, pelo caminho do lote e com a trava de criança (peça infantil, sem perfil, sem formas). Se o catálogo não tiver a roupa infantil completa, dá erro claro.
- **Nada de nudez, roupa íntima ou texto sexual**: o pedido todo é recusado. A descrição é só proporção de personagem sempre vestido.
- As listas de recusa estão em `pedidos/seguranca.pedidos.json`; o projeto só pode **acrescentar**.

## Arquivos

| Arquivo | O quê |
|---|---|
| `ferramentas/godot/pedir.gd` | o comando (fino: chama o executor e imprime) |
| `nucleo/executor_de_pedido.gd` | opções, texto e JSON da resposta, códigos de saída, `--listar` |
| `nucleo/pedido.gd` | lê a frase ou o JSON e devolve grupos (não sorteia nada) |
| `nucleo/gerador_de_pedido.gd` | monta o modelo de cada NPC e chama o lote; grava receitas e cidade |
| `nucleo/vocabulario.gd` | o dicionário (plural, feminino, acento, diminutivo) |
| `nucleo/parecido.gd`, `nucleo/cidade.gd` | a medida de parecido e o arquivo da cidade |
| `pedidos/palavras.pedidos.json`, `pedidos/seguranca.pedidos.json` | o dicionário e as listas de recusa, em dado |
| `testes/testes_pedido.gd` | os testes (`testes/testar_pedido.gd` roda só eles) |

O resultado em JSON (`--saida=json`) traz `ok`, `codigo`, `semente`, `cidade`, `grupos` (o que se entendeu de cada um), `npcs` (uma linha por NPC), `nao_entendi`, `avisos`, `parecidos_inevitaveis`, `incompletos`, `receitas` (caminhos gravados) e `assados`. Cada um de `assados` traz `roupa` (avisos de peça atravessando, vazio se está limpo) e `fotos` (as tiras da [conferência de roupa](RECEITA_NPC.md#conferência-de-roupa); vazio com `--headless`). Aviso de roupa não muda o código de saída.

## O que a folha de fotos mostra (honestamente)

`fotos_npcs/a22_1_descricoes.png` (`godot --path . --script testes/foto_descricoes.gd -- fotos_npcs/a22_1_descricoes.png 3`, fora do git) tem 8 adultos pedidos por descrição, vestidos. **Se percebe:** sexo, altura (baixa x alta, mas a base só varia de 0,9 a 1,1), cabelo (comprido, curto, espetado, preso, careca), cor do cabelo e da pele, tipo e cor da roupa, o cajado na mão, gordo x magro de frente (discreto). **Quase não se percebe:** "forte" e "ombros largos", busto grande x pequeno (a roupa larga esconde) e "feio" (nariz, queixo e olhos mudam pouco de longe). Os valores estão certos na receita (`--so-mostrar` mostra os números); o que limita é o alcance das formas da base de hoje, que a BP1.2 refaz.

## O que ainda não existe

- Peça nova da base própria precisa das tags dela em `cabelos.pecas` ou `roupas.pecas` do dicionário (as de número 101 em diante); sem tag, ninguém a pede pelo nome.
- Óculos: não há no catálogo. Luva e manopla há desde a BP2.8. Cicatriz é marca do estado, não da receita. Armadura, vestido e avental há desde a BP2.5 (o avental do homem e o da mulher são camisa com avental).
- Peso em quilos e "sem X" (tirar algo, fora barba, rugas, maquiagem, sardas e pintas) não se entendem: o resultado diz.
- Busto e bumbum se pedem como `busto`, `peito` e `bumbum`. Na base própria o bumbum e as panturrilhas têm forma só deles, e dá para pedir boca, orelhas e sobrancelhas; no VRoid o bumbum mexe no quadril.
