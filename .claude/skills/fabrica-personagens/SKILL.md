---
name: fabrica-personagens
description: Regras e mapa da Fábrica de Personagens (plugin Godot, base própria por script no Blender). Use ao criar ou mudar rosto, corpo, cabelo, roupa, receita, pedido ou NPC assado neste projeto, e antes de usar uma skill de Blender ou de Godot de terceiros aqui.
---

# Fábrica de Personagens

**As regras do projeto (`CLAUDE.md`, `docs/`) e as aprovações do dono valem mais que qualquer skill de terceiros.** Se uma skill `blender-*` ou de Godot disser outra coisa, siga o projeto.

## Onde está cada coisa

| Preciso de | Arquivo |
|---|---|
| O que fazer agora e em que ordem | [docs/FILA.md](../../../docs/FILA.md); detalhe das etapas em [CAMINHO.md](../../../CAMINHO.md) |
| Plano da base própria, metas de custo e o que é aceitável em foto | [docs/PLANO_BASE_PROPRIA.md](../../../docs/PLANO_BASE_PROPRIA.md) |
| Gerar rosto, olhos e cabelo; onde mudar cada medida | [ferramentas/blender/propria/README.md](../../../ferramentas/blender/propria/README.md) |
| Medidas aprovadas | [docs/PROPORCOES_ROSTO.md](../../../docs/PROPORCOES_ROSTO.md) e `ferramentas/blender/propria/medidas.py` |
| Pedir NPCs por linha ou descrição | [docs/PEDIDOS.md](../../../docs/PEDIDOS.md) |
| Mudar um NPC que já existe | [docs/COMANDOS_RECEITA.md](../../../docs/COMANDOS_RECEITA.md) |
| Assar o NPC para o jogo | [docs/RECEITA_NPC.md](../../../docs/RECEITA_NPC.md#npc-assado) |
| Origem de cada arte e a conferência | [docs/ORIGEM_ASSETS.md](../../../docs/ORIGEM_ASSETS.md) |

## Já aprovado: não mudar sem pedido do dono

- **Rosto versão 2** (25/12/2026), etiqueta git `rosto-v2`. As medidas estão na seção "Versão 2" de PROPORCOES_ROSTO.
- **Estilo:** anime de adultos, com rosto que parece adulto e nosso. Nenhum personagem conhecido é copiado.
- **Corpo** (26/12/2026), com as três correções do dono já feitas (pescoço da mulher 1,4 cm menor, botas mais finas, gibão assentado no ombro). Mulher de 1,61 m e homem de 1,76 m, 54 ossos, 11 formas de adulto e uma roupa de vila de cada. Medidas em [PROPORCOES_CORPO](../../../docs/PROPORCOES_CORPO.md) e `ferramentas/blender/propria/medidas_corpo.py`; versão guardada em `personagens/propria_corpo_v2/`.
- **No plugin** as bases são `propria_feminino` e `propria_masculino` (catálogo 10; no 11, 5 feições e 4 tipos de olho por sexo; no 12, 6 cabelos por sexo; no 16, a criança: corpo e roupas infantis nossos; no 17, barba, rugas, maquiagem, sardas e pintas no rosto; no 18, mais 2 feições e 3 cabelos por sexo, luvas e as roupas dos ofícios), o padrão para NPC novo. Campos em [RECEITA_NPC](../../../docs/RECEITA_NPC.md#base-própria). O VRoid é só boneco de teste (`--teste`).

## Regras que não afrouxam

**VRoid**
- Serve de molde **só em medidas**: `medir_molde.py` escreve números, e quem escolhe os de `medidas.py` os muda de propósito.
- Malha, UV, textura e pesos são nossos. O gerador não abre arquivo do VRoid.
- A conferência de origem não se afrouxa para uma peça passar; muda-se a peça.
- Nada dele vai para o git: `.vroid`, `.vrm`, `personagens/`, `.blend`, `.glb`.

**Personagem sempre vestido**
- O corpo por baixo é um manequim liso, sem detalhe íntimo, e só aparece em foto com roupa.
- Nada de nudez, roupa íntima ou texto sexual.

**Criança**
- Só roupa infantil comum e completa.
- Sem perfis, sem armas e sem nenhuma forma de corpo de adulto.
- Fora do pedido por descrição. As travas (`nucleo/trava_crianca.gd`, listas de `pedidos/`) só podem ficar mais fortes.

## Paradas para o dono aprovar

1. **Corpo**, no fim da BP1.2: mostrar as fotos e esperar.
2. **Antes da A24**, que mexe nos repositórios dos jogos.

Não mexer nas pastas do Bosque Errante (Nemora) e da Lumeria.

## Blender neste projeto

- O projeto usa o **4.5.18** de `%LOCALAPPDATA%\Programs\Blender\`, onde está o add-on VRM. O 5.3 do PC não tem o add-on, e um `.blend` salvo nele pode não abrir direito no 4.5.
- Não fechar o Blender que já estiver aberto: pode ser do dono.
- As skills `blender-*` pedem o 5.2 ou 5.3 e, sozinhas, escolhem o 5.3. **Fixe o 4.5.18 antes de usá-las** e desconte o que elas disserem ser só do 5.x:

```powershell
$env:BLENDER_EXE = "$env:LOCALAPPDATA\Programs\Blender\blender-4.5.18-windows-x64\blender.exe"
python .claude\skills\blender-core\scripts\run_in_blender.py --list
```

- Onde elas escrevem `skills/blender-core/...`, leia `.claude/skills/blender-core/...`.
- Servem para **conferir** (pesos, dobras, roupa que atravessa, malha). O modelo continua saindo do nosso gerador: não troque o nosso esqueleto pelo do Rigify, nem conserte à mão um arquivo gerado.
- Se elas não estiverem na pasta, é normal: ficam só no PC do dono ([origem e como refazer](../../../docs/ORIGEM_ASSETS.md#skills-de-terceiros)).

## Antes de dar por pronto

- Olhar foto do Godot, com o MToon; prévia do Blender não basta.
- Peça ou base mexida: `testes/testar_propria.gd` e as folhas de `testes/foto_base_propria.gd`; miniatura da peça com `ferramentas/godot/previas.gd`.
- Roupa atravessando em NPC ou receita: `ferramentas/godot/conferir.gd -- <receita ou pasta>`, com foto em `fotos_npcs/conferencia/`. Não vê pano que já nasce furando outro: isso é na folha da peça.
- Rodar os testes da parte mexida e, se a malha mudou, a conferência de origem.
- Marcar a etapa no CAMINHO e na FILA. Escrever sempre em português.
