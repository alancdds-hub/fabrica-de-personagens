# Fila da Fábrica de Personagens

Diário da fila, para outra sessão continuar se esta cair. Detalhes de cada etapa: [CAMINHO.md](../CAMINHO.md). Dúvidas do dono: [DUVIDAS_DEV.md](DUVIDAS_DEV.md).

## Onde estamos

- **Fazendo agora:** nada; BP0 (plano da base própria) entregue: [PLANO_BASE_PROPRIA.md](PLANO_BASE_PROPRIA.md)
- **Rumo novo (25/12):** nada do VRoid será usado; base própria e beta no Bosque passam na frente. Ver "Decisão do dono em 25/12" no CAMINHO
- **Sobra da A18.0 para depois:** modelos bonitos de arma e as peças da tabela "Peças que faltam para os perfis" do CAMINHO; a prévia da aba já não é em T (A19), e a folha de silhuetas continua com a pose própria de `testes/foto_silhuetas.gd`
- **Próxima:** BP1.1 (rosto, olhos e cabelo). A BP1 virou três sessões: BP1.1, BP1.2 e BP1.3

## Ordem

- [x] **A12.1** receita base + módulos (Opus alto)
- [x] **A12.2** tela de módulos (Sonnet alto)
- [x] **A13** famílias (Sonnet alto)
- [x] **A18.0** roupas que faltam e perfis novos (Opus alto)
- [x] **A15** formas de corpo e rosto (a escultura do Alan é opcional; seguir com as do script)
- [x] **A18** copiar formas para as roupas
- [x] **A16** sliders, peso e idades; parte 2, criança
- [x] **A19** expressões, piscar, olhar, poses, retratos (Sonnet alto)
- [x] **A20, parte 1** decalques e estado, sem depender do rosto nem do UV do VRoid (Opus alto)
- [x] **BP0** plano da base própria e da ordem até o beta (Opus extra alto)
- [ ] **BP1.1** rosto, olhos e cabelo de uma mulher e um homem nossos (Opus alto). Em 25/12, 16:32, o dono viu as primeiras fotos e pediu uma rodada só de **proporção e beleza do rosto**. **Avisar e esperar a aprovação do rosto antes do corpo**; enquanto isso, seguir com A22.0, A22, A22.1 e A22.4
- [ ] **A22.0** teste que barra o VRoid num NPC de entrega (Opus alto)
- [ ] **A22** assar NPC (Opus alto)
- [ ] **A22.1** pedido em uma linha e por descrição (Sonnet alto)
- [ ] **A22.4** prova em projeto vazio, só com a base própria, e medição de 60 cópias (Opus alto). Abaixo de 60 FPS, a A31 sobe para antes da A24. Antes do corpo próprio, a prova é só técnica; a prova de verdade é repetida depois da BP1.3, com a base própria
- [ ] **BP1.2** corpo, mãos, formas de adulto e roupa de vila (Opus alto), **só depois da aprovação do rosto**
- [ ] **BP1.3** ligar no plugin e folha de fotos (Opus alto). **Avisar o dono e esperar a aprovação do visual**
- [ ] **BP2.1** feições e olhos, com o que o dono pedir, **só depois da aprovação das fotos** (Opus alto). Sem resposta ainda: adiantar A22.2 e A22.3
- [ ] **BP2.2** cabelos (Opus alto)
- [ ] **BP2.3** recosturar as nossas 24 peças (Sonnet alto)
- [ ] **BP2.4** roupas novas do povo (Opus alto)
- [ ] **BP2.5** perfis, trajes conferidos e lote de 60 moradores (Sonnet alto)
- [ ] **A22.2** guia para os jogos (Sonnet alto)
- **AQUI O BETA ESTÁ PRONTO DO NOSSO LADO: pedir ao dono o ok da A24.** Sem o ok, seguir com as de baixo
- [ ] **BP2.6** corpo infantil próprio e roupas infantis (Opus alto)
- [ ] **A20, parte 2** o que depende do rosto novo: rugas, barba, maquiagem, sardas (Opus alto)
- [ ] **A21** encaixe de roupa, já na base própria (Opus alto)
- [ ] **A22.3** conferência automática (Opus alto)
- [ ] **BP2.7** conversor de receita antiga (Sonnet alto)
- [ ] **BP2.8** mais rostos, cabelos e roupas (Opus alto)
- [ ] **A31** malhas juntas e atlas (Opus alto)
- [ ] **A32** 4 níveis de qualidade (Opus extra alto)
- [ ] **B1 a B7** monstros (Sonnet alto e Opus alto, conforme o CAMINHO)
- [ ] **C1** animações prontas (Sonnet alto)
- [ ] **A23** ajustes depois da aprovação (Opus médio)
- **PARAR antes da A24** (só com o ok do dono): ela mexe nos repositórios dos jogos.

## Regras da fila

1. Uma etapa por vez, cada uma num subagente novo, com o modelo e o esforço do CAMINHO, passados de forma explícita (não herdar os da sessão). Subir de nível só na dúvida real. Opus extra alto só em planejamento e na A32. Nunca Haiku. Coordenação breve: poucas leituras, respostas curtas.
2. Etapa pronta = testes passando, commit e push na `main`, CAMINHO marcado e este arquivo em dia.
3. Dúvida do dono vai para `DUVIDAS_DEV.md` e a fila segue com o que não depende dela.
4. Não mexer nas pastas do Bosque Errante e da Lumeria, fora o arquivo de trava abaixo. Não apagar nem descartar arquivos que não são nossos.
5. Se o limite do Pro acabar: deixar este arquivo em dia e programar a retomada para depois da renovação.

## Rodízio de testes no PC

**Volta a valer desde 25/12, 11:32:** a fila do Bosque voltou a trabalhar. Conferir a trava antes de todo teste pesado. A regra do `AVISO MOUSE:` também volta (a liberação de mouse e teclado era enquanto só a Fábrica rodava).

Três filas dividem a máquina, pelo relógio do PC, toda hora: **:00 a :18 Bosque, :20 a :38 Lumeria, :40 a :58 Fábrica**. Os 2 minutos finais servem para fechar tudo.

- **Teste pesado, com janela, com mouse ou de FPS:** só na nossa vez, criando `D:\Bosque Errante\PC_EM_TESTE.txt` (linha 1 `FABRICA`, depois a hora e o que roda). Só o dono da trava apaga, no fim ou se falhar. FPS só quando os Godots dos outros terminarem; não fechar nenhum deles.
- Se o dono da vez não criar a trava em 3 minutos, a vez fica livre para quem precisar, até ela acabar.
- Precisa de mais tempo: escrever `MAIS TEMPO` na trava e usar também a vez seguinte, uma única vez. Depois, quem cedeu vai primeiro.
- Trava dizendo **FPS** ou **JANELA**: não iniciar nada, só código e planejamento; o que já roda pode terminar.
- Fora isso, testes leves sem janela a qualquer hora, **um Godot por vez**, conferindo a RAM livre (16 GB para as três filas).
- Trava de outro com mais de 1 hora: não apagar, avisar o dono.
- Teste que use o mouse e o teclado de verdade: terminar a resposta com `AVISO MOUSE:` e esperar o ok do dono só para esse teste, seguindo com o resto.
- Fechar só os programas que a própria sessão abriu, pelo número do processo.

## Diário

| Etapa | Fim | Resumo |
|---|---|---|
| A12.1 | 24/12/2026 | Módulos, id fixo, estado e versões do catálogo com peça substituta. 7736 verificações, 0 falhas. Para a A12.2: `nucleo/biblioteca_modulos.gd` e `nucleo/valores_modulos.gd`. Para a A18.0: registrar as peças novas (`registrar_catalogo.gd`) |
| A12.2 | 24/12/2026 | Aba Módulos do NPC e aba Criar módulos, com desfazer; núcleo completado (tirar, mover, renomear e copiar campo; versão não baixa ao importar). Testes sem janela: 7862 verificações, 0 falhas. Num editor com janela (cópia isolada, plugin de teste): Ctrl+Z real do editor, registro automático de peças e as duas telas, 0 falhas. Para a A13: módulos vão na receita e no DNA, então o filho pode herdá-los pelo mesmo caminho |
| A13 | 24/12/2026 | Núcleo das famílias (filho herda pele, cabelo, olhos, sobrancelha, penteado e formas; roupa e ficha novas), parentesco por id, campo `familia` do módulo Vida, aba Família e trava de criança em todos os caminhos (opção Criança desligada até haver peça `infantil`). Sem janela: 7994 verificações, 0 falhas; 1660 NPCs antigos idênticos. Editor com janela (cópia isolada): 21 conferências, 0 falhas. Folha de pais e filhos: `fotos_npcs/familia_1_20261224_224326.png` e `familia_2_...` (fora do git). Para a A18.0 e a A16: peça infantil se marca com `"infantil": true` no `catalogo.json`; receita de criança usa `idade: "crianca"` (`nucleo/trava_crianca.gd`). Fila em espera a pedido do dono |
| A18.0 | 25/12/2026 | Parte 1: 24 peças por script, pontos de encaixe, itens e emblema. Parte 2: 16 perfis novos, itens e emblema no sorteio com trava por campo, etiquetas, perfis do projeto em `res://perfis`. Sem janela: 11781 verificações, 0 falhas; catálogos 1 a 4 idênticos. Editor real (cópia isolada): 24 conferências, 0 falhas. Folhas: `fotos_npcs/a18_0_combate_f.png`, `a18_0_combate_m.png`, `a18_0_perfis_f.png`, `a18_0_perfis_m.png` (fora do git). Para a A19: `receita.etiquetas` (`nucleo/etiquetas.gd`) já guarda personalidade e fama para a postura. Para a A16: item de criança se marca com `"infantil": true` |
| A15 e A18 | 25/12/2026 | Formas de corpo e rosto por script, copiadas para as 104 peças sem mexer nos `.vrm` (`pecas/_formas/`, fora do git). Sem janela: 14352 verificações, 0 falhas; em zero, 52 de 52 fotos idênticas ao código anterior. O teste novo achou e corrigiu um defeito: ao piscar, o rosto com formas voltava ao original. Folhas: `fotos_npcs/a18_formas_*.png` e `a18_trajes_*.png` (fora do git). Para a A16: a lista do slider é `perfil.formas` (nome, grupo, mínimo, máximo, textos das pontas); gravar em `receita.formas[id]` e montar de novo (`montador.muda` já percebe). Cada valor novo custa ~45 ms: remontar ao soltar, ou no máximo umas 10 vezes por segundo. Criança não recebe forma (`Formas.valores_de`); jovem e velho podem misturar as que existem. Altura não é forma |
| A16 parte 1 | 25/12/2026 | Aba **Corpo** (sliders com nome, pontas, número, zero, cadeado e Ctrl+Z; arrastar vale um passo e a montagem espera 80 ms entre valores), **peso** como conjunto `peso_geral` (soma sobre as formas finas, sem reescrevê-las), **altura** (`receita.altura`, escala do personagem, pés no chão), **idades** jovem/adulto/velho em dado (`idades/*.idades.json`, `nucleo/idades.gd`, somadas só ao montar; voltar a Adulto é idêntico). Sorteio, lote e famílias variam corpo, altura e idade com moderação por perfil, só do catálogo 6 em diante (sementes de 1 a 5 e famílias antigas conferidas por impressão digital: idênticas). Emblema segue o corpo. Sem janela: suíte inteira 27572 verificações, 0 falhas (só o corpo, 13218). Editor real (cópia isolada): Ctrl+Z real, arrasto de 40 valores com mediana de 10 ms por quadro (peso 75 ms, pico 97 ms), 0 falhas. Folhas da mesma pessoa jovem, adulta e velha: `fotos_npcs/a16_idades_f_1.png` e `a16_idades_m_1.png` (fora do git): a idade se lê pelo cabelo; o resto é discreto, de propósito. **Para a parte 2 (criança):** a receita é `idade: "crianca"` (`nucleo/trava_crianca.gd`; peça infantil = `"infantil": true` no catálogo); `Formas.valores_de` devolve `{}` e `Formas.escala_de` devolve 1 para criança, `Sorteador` e `Familia` já não varrem corpo, altura nem idade nela; `CorpoPainel` desliga os controles e mostra o aviso; `Idades.id_de("crianca")` vale adulto; `marcar_crianca` segue barrada por `tem_infantis()` (a opção Criança continua desligada) e o texto "chegam na etapa A16" da aba NPC precisa ser atualizado; a pasta de dados de idade tem a ordem jovem < adulto < velho que a família usa (`ordem`): criança fica fora dela. Dúvidas 9 a 11 em `DUVIDAS_DEV.md` |
| A16 parte 2 | 25/12/2026 | **Criança.** `corpo_infantil.vrm` por base (`ferramentas/blender/infantil.py`: cabeça, pescoço, mãos, antebraços e canelas lisos, mais nada) e 23 peças de número 71 em diante (`costura.py --infantis`), catálogo **7**. Sem roupa completa `Montador.montar` devolve null. `nucleo/infancia.gd` vira criança e volta a adulto com as escolhas de cada idade em `guardado`. Trava com teste em: montador, prévia, comparação, retrato, lote, família, sorteio, troca de peça, receita lida, arquivo à mão e DNA (`testes/testar_crianca.gd`, 7 blocos). Sem janela: suíte inteira 29234 verificações, 0 falhas; sorteios dos catálogos 1 a 6 e famílias conferidos por impressão digital, idênticos. Editor real (cópia isolada): 40 conferências com Ctrl+Z e Ctrl+Y reais, 0 falhas. Folhas (fora do git): `fotos_npcs/familia_com_criancas_1_20261225_090608.png`, `familia_com_criancas_2_...` e `a16_crianca_a_idosa_f.png` e `_m.png`. Sobra pequena: de muito perto, o pescoço do menino encosta na gola (A21). **Para a A19:** o corpo infantil tem o mesmo esqueleto humanoide (sem os ossos do busto) e guarda as expressões do rosto, então pose e expressão servem; a pose usa ângulo de osso, nunca posição, porque os braços e as pernas são menores; o enquadramento do retrato tem de seguir a altura da cabeça (1,02 m); criança sem roupa completa não tem modelo (tratar o null). Dúvidas 12 a 14 em `DUVIDAS_DEV.md` |
| A19 | 25/12/2026 | **Expressões, piscar, olhar, poses e retratos.** `nucleo/expressoes.gd` + `expressoes/basicas.expressoes.json` (8, dado), `nucleo/poses.gd` + `poses/basicas.poses.json` (7, dado), `nucleo/postura.gd` (sorteio pela etiqueta, catálogo **8**, números próprios), `execucao/rosto_vivo.gd` (o único arquivo que o jogo leva: piscar, olhar, expressão, lágrima), `painel/expressao_painel.gd` (aba) e `painel/retratos.gd`. Receita com `pose`, `expressao` e `expressao_forca` (só quando preenchidos; a pose é de cada idade, a expressão não). Sem janela: suíte inteira 33225 verificações, 0 falhas (`testes/testar_expressao.gd`, 7 blocos); sorteios e famílias dos catálogos 1 a 7 idênticos por impressão digital. Editor real (cópia isolada): 55 conferências com Ctrl+Z e Ctrl+Y, 0 falhas. Custo por NPC e quadro: parado 0,6 µs, piscando 8 µs, olhando 5 µs, expressão 14 µs (132 NPCs parados: 0,08 ms). Folhas (fora do git): `fotos_npcs/a19_expressoes.png` (8 expressões em homem, mulher, velho e criança), `a19_poses_pessoas.png`, `a19_poses_itens.png` e `a19_enquadramento.png`. **Para a A22:** `Retratos.gerar(estudio, montador, receita, Retratos.TODAS)` devolve id da expressão -> Image RGBA (precisa de tela e de `await`); `Retratos.salvar(...)` grava os PNGs; o jogo copia só `execucao/rosto_vivo.gd` e `basicas.expressoes.json`. `Poses.aplicar` exige o personagem na árvore. Pose e expressão são estado em jogo, não receita. Dúvidas 15 a 19 em `DUVIDAS_DEV.md`. Pendente: poses de braços cruzados e mão na cintura; textura de lágrima; manchas rosadas do rosto (A21) |
| A20 parte 1 | 25/12/2026 | **Camadas e marcas.** Tatuagem e bordado na receita (`receita.decalques`); luto, festa, cicatriz, sujeira, desgaste, ferido e caído no estado (`marcas`). Núcleo: `nucleo/camadas.gd`, `desenhos.gd`, `sorteio_de_camadas.gd` (catálogo **9**, números próprios); aba **Camadas**; o jogo leva `execucao/marcas_vivas.gd` e `camadas.gdshaderinc`. Tudo o que é da base está em `bases/*.camadas.json`; 28 desenhos próprios por script (`ferramentas/desenhos/`); PNG da pessoa na pasta `desenhos` do projeto. Sem janela: suíte inteira 36231 verificações, 0 falhas; sorteios dos catálogos 1 a 8 idênticos. Editor real (cópia isolada): 9 conferências com arrasto, Ctrl+Z e Ctrl+Shift+Z, 0 falhas. Custo: pôr num NPC 4 a 5 ms; trocar uma marca 2 a 3 ms no jogo e ~14 ms num fio à parte; nada por quadro; ~5,3 MB de textura por parte com camada (1,3 MB em meia escala). Folhas (fora do git): `fotos_npcs/a20_camadas.png` e `a20_marcas.png`. **Fraco:** desenho na coxa estica (as duas pernas dividem a volta do tronco), bordado fino some de longe, sujeira no sapato manchada, curativo da criança quase não se vê. **Para a BP0/BP1:** repouso em T de frente para +Z, em metros, pés em y=0; ossos com nomes do humanoide do Godot; região própria para cada perna; nomes de material que digam pele ou roupa; um `*.camadas.json` da base; shader com `camadas.gdshaderinc` ou um adaptador. **Para a A22 e a A31:** manter o CUSTOM0 de cada malha e os metadados `camadas_mapa`, `camadas` e `encaixe` (`Camadas.preparar_para_o_jogo`) |
| BP0 | 25/12/2026 | **Plano da base própria:** [PLANO_BASE_PROPRIA.md](PLANO_BASE_PROPRIA.md). Caminho recomendado: tudo do zero, por script no Blender, sem baixar nada. Testado em rascunho: cabeça anime, sombra limpa, expressões, variações e corpo vestido com formas por número (`fotos_npcs/bp0_cabeca_do_zero.png`, `bp0_cabeca_variacoes.png`, `bp0_corpo_do_zero.png`); esqueleto nosso exportado em VRM abriu no plugin com os mesmos eixos de repouso. **Para a BP1.1:** código do rascunho em `fotos_npcs/bp0_rascunho/` (fora do git; ponto de partida, com defeitos: topo do cabelo achatado, íris vazando no olho fechado, pescoço comprido); conferir a sombra **no Godot** antes de tudo; a malha é montada uma vez, no rosto neutro, e as formas só movem pontos; proporções decididas do zero em `medidas.py`; o gerador nunca abre arquivo do VRoid. Dúvidas 23 a 27 em `DUVIDAS_DEV.md` |
