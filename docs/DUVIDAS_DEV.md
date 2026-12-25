# Dúvidas para o Alan

O que precisa de uma resposta do dono. A fila segue com o que não depende disso.

| # | Etapa | Dúvida | O que foi feito enquanto isso | Resposta |
|---|---|---|---|---|
| 1 | A12.1 | Salvar um NPC com outro nome, com o arquivo antigo ainda na pasta: é outro NPC ou o mesmo? | Virou outro NPC, com outro id, para dois arquivos nunca dividirem o mesmo estado no jogo. Renomear o arquivo mantém o id | |
| 2 | A13 | O filho guarda os ids dos pais, mas o arquivo dos pais não ganha a lista de filhos. Quer que salvar os filhos também escreva `filhos` na receita dos pais? | Os filhos de um NPC são achados varrendo a pasta de receitas (`nucleo/parentesco.gd`); uma lista `filhos` escrita à mão também vale. Assim nenhum arquivo de NPC muda sem o Alan pedir (e não briga com a prévia aberta) | |
| 3 | A13 | Quanto o filho se parece com os pais: hoje cada cor (pele, olhos, cabelo) sai de um, do outro ou do meio, com a mesma chance, e o penteado vem de um dos pais em 7 de cada 10. Está bom? | Valores fixos em `nucleo/familia.gd` (`CHANCE_DE_PENTEADO`, variação de brilho); fácil de mudar depois de ver a folha de fotos | |
| 4 | A13 | Criança: a receita usa `"idade": "crianca"` e o catálogo marca peça infantil com `"infantil": true`. A A16 pode trocar esses nomes se preferir outros | A trava funciona com esses nomes e tem teste; mudar o nome é mexer em `nucleo/trava_crianca.gd` e `catalogo_pecas.gd` | |
