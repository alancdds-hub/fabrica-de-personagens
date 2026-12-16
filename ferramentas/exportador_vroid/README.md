# Exportador automático do VRoid

Programa separado (não faz parte do plugin nem do jogo). Clica sozinho no **VRoid Studio 2.17** (Windows),
escolhe cada preset da lista aberta (cabelo ou roupa) e exporta em **VRM 1.0** seguindo
[docs/F1_REGRAS_EXPORTACAO.md](../../docs/F1_REGRAS_EXPORTACAO.md).

O VRoid não tem API, então o script acha os botões **por imagem** (`referencias/*.png`, comparação com OpenCV),
e não por coordenadas fixas.

## Instalar (uma vez)

```powershell
cd D:\fabrica-de-personagens\ferramentas\exportador_vroid
python -m venv .venv
.venv\Scripts\python -m pip install -r requirements.txt
```

Bibliotecas: `opencv-python`, `numpy`, `pillow`, `pynput` (só dentro do `.venv`, que fica fora do git).

## Usar

1. Abra o `corpo.vroid` do sexo certo no VRoid, em **inglês**, janela **maximizada**.
2. Abra a lista de presets que quer exportar:
   - cabelos: aba **Hairstyle** → **Hairstyle Sets**;
   - roupas: aba **Outfit** → categoria (ex.: Tops) → **Presets**.
3. Feche o app do Claude e outras janelas que pulam na frente (o script não clica se outra janela estiver por cima).
4. Rode:

```powershell
.venv\Scripts\python exportador.py exportar --sexo f --tipo cabelo --teste       # só 1 item, para testar
.venv\Scripts\python exportador.py exportar --sexo f --tipo cabelo               # a lista toda
.venv\Scripts\python exportador.py exportar --sexo m --tipo roupa --grupo tops   # roupas: diga qual lista
```

Opções: `--max 5` (no máximo 5 nesta rodada), `--desde 7` (começa no preset 7),
`--pular 0,3` (padrão `0`, o primeiro quadrado, que é o "nenhum"), `--sem-vroid` (não salva o `.vroid`).

**Parar na hora:** aperte **ESC** ou jogue o mouse num **canto da tela**.
**Continuar:** rode o mesmo comando; ele pula o que já fez (`estado/*.json`).

## O que ele faz em cada peça

1. Clica no preset e confere a borda azul; espera o modelo parar de mudar.
2. Salva a prévia `cabelo_f02.png` (print da área 3D).
3. Menu ≡ → **Save As** → `cabelo_f02.vroid` (o `corpo.vroid` nunca é salvo por cima).
4. **Export as VRM**: fecha os painéis abertos; em **Reduce Polygons** desmarca *Edit Hair Cross-Section* e
   *Delete Transparent Meshes* e confere os sliders em 0; em **Reduce Materials** desmarca *Combine Hair Mesh* e
   confere *Default* / *Original*; em **Reduce Bones** confere 0.
5. **VRM Settings**: VRM1.0, título = nome do arquivo, *Redistribution: Prohibited*, *Alterations allowed*.
6. Salva `cabelo_f02.vrm` (escreve o caminho direto na janela do Windows), fecha a tela de exportação.
7. Abre o `.vrm` e confere: VRM 1.0, título, redistribuição proibida, modificação permitida, malha do corpo.
8. Escreve a linha no `lista.txt` e guarda o print em `capturas/`.

Tempo: ~35 s por peça (a conferência completa dos painéis Reduce só acontece na 1ª peça de cada rodada,
porque o VRoid guarda essas opções; o `.vrm` de toda peça é conferido sempre).

Os nomes seguem a numeração livre da pasta (`cabelo_f01` fica reservado ao antigo `cabelof1.vrm`).

## Contra erro

Todo clique é um **passo conferido**: print novo antes (o alvo tem que estar inteiro na tela),
conferência da tela esperada depois, mais 2 tentativas e, se ainda falhar, **para e avisa**
(print do erro em `capturas/erro_*.png`, registro em `capturas/log.txt`). Ele não sai clicando a esmo.

## Se o VRoid mudar de aparência (outra versão, resolução ou idioma)

Refaça a referência que falhou: `exportador.py capturar NOME` (ex.: `export_fechar`) e siga as instruções
(F8 no canto superior esquerdo, F8 no inferior direito, F8 no ponto do clique).
A lista de referências e o que cada uma é estão em `referencias/referencias.json`.

Outras ajudas: `exportador.py print` (salva um print) e `verificar_vrm.py arquivo.vrm [titulo]`.

Arquivos `.vrm`, `.vroid` e `.png` exportados ficam em `personagens/` (fora do git, licença do VRoid).
