# F1: como fazer e exportar cabelos e roupas no VRoid Studio

Este guia é a etapa F1.1. Ele diz como montar e exportar cada peça (cabelo ou roupa) para que a F2 (scripts do Blender) e a F3 (importação no Godot) funcionem sem retrabalho.

Regra de ouro: **o corpo nunca muda**. Toda peça sai do mesmo corpo base, com o mesmo esqueleto, a mesma altura e as mesmas proporções. Só muda a peça.

## 1. Pastas e nomes

Tudo fica em `D:\fabrica-de-personagens\personagens\` (fora do GitHub, por causa da licença do VRoid).

```
personagens/
  female/
    corpo.vroid            <- base careca, NÃO editar
    corpo.vrm
    cabelos/
      cabelo_f01.vroid
      cabelo_f01.vrm
      cabelo_f01.png       <- prévia (print da tela do VRoid)
      cabelo_f02.vroid ...
    roupas/
      roupa_f01.vroid
      roupa_f01.vrm
      roupa_f01.png
    lista.txt              <- uma linha por peça: nome + descrição curta
  male/
    (mesma coisa, com _m01, _m02 ...)
```

- Números sempre com dois dígitos: `f01`, `f02`, `m01`.
- Só letras minúsculas, sem acento e sem espaço no nome do arquivo.
- Exemplo de `lista.txt`: `cabelo_f01: longo ondulado, franja lateral`.
- Os arquivos que já existem viram: `cabelof1.vrm` → `cabelos/cabelo_f01.vrm`, `conjuntof1.vrm` → `roupas/roupa_f01.vrm` (o mesmo para o masculino). As pastas `classes/` e o `personagem.json` ficam como estão.

## 2. Como montar cada peça

1. Abra o `corpo.vroid` do sexo certo.
2. **Antes de mexer em qualquer coisa**, use "Salvar como" com o nome da peça (ex.: `cabelos/cabelo_f02.vroid`). Assim o `corpo.vroid` nunca é alterado.
3. Mexa **só** na peça:
   - Arquivo de cabelo: só cabelo. Deixe a roupa igual à do corpo base.
   - Arquivo de roupa: só roupa (e sapatos, meias, acessórios dessa roupa). Deixe o personagem careca.
4. Não mexa em: altura, proporções do corpo, formato do rosto, olhos, pele, maquiagem, expressões. Se mexer sem querer, feche sem salvar e comece de novo pelo passo 1.
5. Um cabelo ou uma roupa por arquivo. Nada de dois cabelos no mesmo arquivo.

Estilo combinado: mulheres mais femininas (vestidos, bonitas e atraentes, sem ser vulgar); homens robustos e bonitos.

Quantidade: o CAMINHO prevê 5 cabelos e 4 roupas por sexo. Comece com 2 ou 3 de cada, cabelo primeiro. Quando a F2 estiver funcionando, faça o resto.

## 3. Configurações de exportação (Exportar → VRM)

Use **sempre as mesmas** em todas as peças e no corpo.

| Opção | Escolha | Por quê |
|---|---|---|
| Versão do VRM | **VRM 1.0** | Os arquivos atuais já são 1.0, e o importador do Godot espera isso. |
| Redução de polígonos (sliders) | **Desligada / sem redução** | Cada redução muda a malha de um jeito; a F2 precisa da malha igual em todos. Se o jogo precisar de menos polígonos, a gente reduz depois, em lote. |
| Excluir malhas transparentes ("Delete transparent meshes") | **Desmarcado** | Pode apagar partes do corpo ou da roupa de forma diferente em cada exportação. A F2 esconde a pele debaixo da roupa sozinha. |
| Redução de materiais (número de materiais / atlas de textura) | **Desligada** | Precisamos de cada parte (pele, roupa, sapato) em um material separado. É assim que o Blender separa a roupa do corpo. |
| Juntar malha do cabelo ("Combine hair mesh") | **Desmarcado** | Deixa o cabelo como o VRoid gera normalmente. |
| Redução de ossos (se aparecer) | **Desligada** | O esqueleto tem que ser igual em todas as peças. |
| Resolução de textura (se aparecer) | **2048** em todas | Mesma qualidade em todas as peças. |
| Pose | A padrão do VRoid | Não mude a pose antes de exportar. |

Não tenho certeza dos nomes exatos de algumas opções na sua versão do VRoid (eles mudam entre versões e idiomas). Na dúvida, a regra é: **qualquer opção de reduzir, juntar, otimizar ou apagar fica desligada.**

## 4. Licença e dados do avatar (meta)

Na tela de exportação há os dados do avatar (título, autor, versão) e as permissões. Preencha igual em todos os arquivos:

- **Título**: o nome do arquivo (ex.: `cabelo_f02`).
- **Autor**: o seu nome.
- **Modificação**: **"Permitir modificação"** (sem redistribuição). Hoje o VRM masculino está como "modificação proibida". Abra o `corpo.vroid` masculino, mude para "Permitir modificação" e exporte o `corpo.vrm` de novo; faça o mesmo nas peças masculinas.
- **Redistribuição**: **não permitir**.
- Uso comercial e o resto: deixe como está, a decisão comercial é sua e vem depois.

Lembrete da licença do VRoid: as peças são para uso interno nos seus jogos. O plugin e esta pasta continuam privados.

## 5. Corpo junto com a peça: está certo assim

O VRoid sempre exporta o corpo inteiro; não existe opção de exportar só a roupa. Por isso:

- O **cabelo** já vem como uma malha separada. Ótimo.
- A **roupa** vem dentro da malha do corpo, mas com **materiais separados**. A F2 usa isso para cortar a roupa do corpo no Blender. Por isso a redução de materiais tem que ficar desligada.
- Ossos extras que balançam (cabelo, saia, capa) vêm junto com a peça. Tudo bem: os ossos principais do corpo são iguais em todas, e os extras ficam com a peça.

Exportar corpo + peça juntos é o jeito certo. Não precisa procurar outro.

## 6. Checklist antes de me entregar

Para cada peça:

- [ ] Saiu de "Salvar como" a partir do `corpo.vroid` certo (female ou male).
- [ ] O arquivo tem só uma peça nova (só um cabelo, ou só uma roupa).
- [ ] Altura, corpo, rosto e pele não foram mexidos.
- [ ] Nome no padrão (`cabelo_f02`, `roupa_m01`...) e na pasta certa.
- [ ] Exportado em VRM 1.0, com tudo de reduzir/juntar/apagar desligado.
- [ ] Modificação = "Permitir modificação"; redistribuição = não.
- [ ] `.vroid`, `.vrm` e `.png` de prévia na pasta, com o mesmo nome.
- [ ] Linha nova no `lista.txt`.

Uma vez só:

- [ ] `corpo.vrm` masculino exportado de novo com "Permitir modificação".
- [ ] Arquivos antigos renomeados para o padrão novo.

Quando terminar, me avise que a F1.2 está pronta, e a gente parte para a F2.
