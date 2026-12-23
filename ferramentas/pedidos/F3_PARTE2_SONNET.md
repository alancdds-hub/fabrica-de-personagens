# Pedido: F3 parte 2 (sorteio, travas, cores e acabamento da aba)

**Onde:** Claude Code no VS Code, sessão nova, modelo **Sonnet**. Cole o texto abaixo.

---

Fábrica de Personagens, F3 parte 2 (Godot 4.7). A parte 1 está pronta e na main. Leia `CLAUDE.md`, `docs/RECEITA_NPC.md` e, no `CAMINHO.md`, só as linhas A5 e A6. Confira o `git status` antes de mexer e não apague nada não commitado.

## O que já existe (em `addons/fabrica_personagens/`)
- `nucleo/perfil_de_base.gd` + `bases/*.tres`: encaixes, conflitos e pastas de cada base.
- `nucleo/catalogo_pecas.gd`: lê `catalogo.json`; `do_encaixe(encaixe)` e `peca(id)`; cada peça tem `caminho_previa` (PNG).
- `nucleo/receita_npc.gd`: já tem e já salva `semente`, `cores` e `travas`. Não mude o formato; se precisar de campo novo, acrescente sem quebrar receita antiga.
- `nucleo/montador.gd`: `montar(receita)` devolve o personagem novo; `avisos` diz o que deu errado.
- `painel/painel_personagens.gd` e `painel/previa_3d.gd`: a aba. `log/registro_execucao.gd`: log de queda.

## Faça só isto
1. **Sorteio por semente** (`nucleo/sorteador.gd`): mesma semente + mesmas travas + mesmo catálogo = mesma receita. Use um `RandomNumberGenerator` próprio com a semente (nunca `randi()` global) e semente entre 0 e 4294967295 (o JSON não guarda inteiros maiores que 2^53). Percorra encaixes e peças em ordem fixa. Escolha primeiro o tipo de traje (conjunto, vestido, ou cima + baixo) para não cair em conflito; cabelo e calçado sempre, menos quando o conjunto já traz o calçado.
2. **Travas**: um cadeado por encaixe e por cor. O que está travado não muda no sorteio. Se a peça travada briga com o traje sorteado, a trava vence.
3. **Cores**: pele, cabelo, olhos, sobrancelha e roupa, com paletas prontas e cor livre. Sorteio de cor sai das paletas.
4. **Acabamento da aba**: miniaturas das peças (`caminho_previa`), botões de anterior/próxima, "Sortear", campo da semente, botão de enquadrar o corpo e o rosto, desfazer/refazer pelo `EditorUndoRedoManager`, aviso ao trocar de base ou abrir outra receita sem salvar.

## Cuidados (medidos na parte 1)
- **Cor por parâmetro não basta.** A cor do VRoid está dentro da textura (cabelo médio ≈ 0,43/0,29/0,23) e o `_Color` do MToon só multiplica: castanho não vira loiro. Faça uma versão da textura em cinza, clareada até o ponto mais claro ficar perto do branco, e tinja com `_Color`. A `_ShadeTexture` é a mesma imagem da `_MainTex`: troque as duas e ajuste `_ShadeColor` junto. Guarde a textura cinza em cache, são até 2048×2048.
- **Pele e roupa:** a pele da base é clara, então multiplicar funciona para tons médios e escuros. Na roupa, tingir tudo de cinza apaga os detalhes dourados: comece por uma mudança de matiz leve ou só multiplicar.
- **Não altere o material original.** Malhas e materiais são compartilhados com o cache do montador. Duplique o material e ponha com `set_surface_override_material`; o contorno é o `next_pass` e também precisa da cópia.
- Alvo pela parte final do nome do material: `_SKIN` (corpo e rosto), `_HAIR` (cabelo), `EyeIris`, `FaceBrow`, `_CLOTH`. Ponha essa tabela no `PerfilDeBase`, não no código, para a base continuar neutra.
- No editor o `Skeleton3D` e os nós são recriados a cada mudança: não guarde referência ao personagem antigo.
- A pele do pé atravessa calçado e a do braço atravessa algumas mangas. É a máscara de pele (A17), de outra sessão: não tente resolver aqui.

## Testar
```
Godot --headless --path . --script testes/testar.gd          # núcleo (6.482 verificações hoje)
Godot --path . --script testes/foto.gd -- <pasta>             # fotos com MToon (precisa de tela)
powershell -File testes\testar_log.ps1 -Godot <Godot_console.exe>
```
Acrescente testes de: mesma semente = mesma receita; 500 sementes sem conflito nem aviso; travas respeitadas; receita com cores salva e volta igual; pintar um NPC não muda o próximo. Olhe as fotos antes de dizer que as cores estão boas.
O Godot fica em `D:\Desenvolvedor\Executavel do godot\Godot_v4.7.2-stable_win64_console.exe`. Outros jogos podem estar com o Godot aberto: não encerre processos que você não abriu.

## No fim
Commits pequenos ao longo do caminho, push na main, marque A5 e A6 no `CAMINHO.md` e termine com um resumo curto do que ficou pronto e do que falta.
