# Dúvidas para o Alan

O que precisa de uma resposta do dono. A fila segue com o que não depende disso.

| # | Etapa | Dúvida | O que foi feito enquanto isso | Resposta |
|---|---|---|---|---|
| 1 | A12.1 | Salvar um NPC com outro nome, com o arquivo antigo ainda na pasta: é outro NPC ou o mesmo? | Virou outro NPC, com outro id, para dois arquivos nunca dividirem o mesmo estado no jogo. Renomear o arquivo mantém o id | |
| 2 | A13 | O filho guarda os ids dos pais, mas o arquivo dos pais não ganha a lista de filhos. Quer que salvar os filhos também escreva `filhos` na receita dos pais? | Os filhos de um NPC são achados varrendo a pasta de receitas (`nucleo/parentesco.gd`); uma lista `filhos` escrita à mão também vale. Assim nenhum arquivo de NPC muda sem o Alan pedir (e não briga com a prévia aberta) | |
| 3 | A13 | Quanto o filho se parece com os pais: hoje cada cor (pele, olhos, cabelo) sai de um, do outro ou do meio, com a mesma chance, e o penteado vem de um dos pais em 7 de cada 10. Está bom? | Valores fixos em `nucleo/familia.gd` (`CHANCE_DE_PENTEADO`, variação de brilho); fácil de mudar depois de ver a folha de fotos | |
| 4 | A13 | Criança: a receita usa `"idade": "crianca"` e o catálogo marca peça infantil com `"infantil": true`. A A16 pode trocar esses nomes se preferir outros | A trava funciona com esses nomes e tem teste; mudar o nome é mexer em `nucleo/trava_crianca.gd` e `catalogo_pecas.gd` | |
| 5 | A18.0 | Chama e Maré: o pedido fala em "dois arquivos de exemplo de religião". Cada arquivo de perfil é uma classe, então fiel e líder são dois arquivos por religião. Pode ficar assim? | São quatro arquivos (`chama_fiel`, `chama_lider`, `mare_fiel`, `mare_lider`), todos só dado; apagar os quatro tira as religiões sem mexer em mais nada | |
| 6 | A18.0 | Os 8 perfis antigos passam a sair com itens (guarda de lança, guerreiro de espada e escudo...), e o mago sempre de chapéu. Está bom? | Só vale para NPC sorteado do catálogo 5 em diante; sementes antigas seguem iguais. Para tirar, apague `itens` do `.tres` do perfil | |
| 7 | A15 | Formas na tela: 9 de corpo por base. Ficaram de fora `corpo_peito` no feminino (quase não se vê) e `corpo_busto` no masculino. Os limites para menos são curtos (peso e músculos −0,6; barriga −0,3), para ninguém parecer doente. Está bom? | É só dado: `formas` no `.tres` da base. As formas de fora continuam no `.blend` e nas peças; pôr de volta é acrescentar uma entrada | |
| 8 | A15 | Olhos e maçãs do rosto mudam pouco, para o rosto do VRoid não quebrar. Se quiser mais, vale esculpir essas duas primeiro | Ficaram as do script; o roteiro diz como esculpir e copiar de novo | |
