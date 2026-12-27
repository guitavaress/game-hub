---
name: Game Hub — painel do cofre
description: A estante das fases e os workers ao vivo, com leitura editorial.
colors:
  gh-void: "#07121e"
  gh-navy: "#0d1c2e"
  gh-surface: "#132d49"
  gh-blue: "#1269b7"
  gh-electric: "#168eea"
  gh-cyan: "#24baf5"
  gh-glow: "#67e8f9"
  fundo-dark: "#07121e"
  painel-dark: "#0d1c2e"
  painel-2-dark: "#102640"
  elevado-dark: "#1b2f49"
  borda-dark: "#21384f"
  borda-forte-dark: "#2b4660"
  texto-dark: "#eaf6ff"
  suave-dark: "#a5b9cd"
  fraco-dark: "#7f95ab"
  destaque-dark: "#67e8f9"
  destaque-2-dark: "#24baf5"
  perigo-dark: "#ff8a8a"
  fundo-light: "#f6fafe"
  painel-light: "#ffffff"
  painel-2-light: "#eef4fa"
  elevado-light: "#ffffff"
  borda-light: "#dbe6f0"
  borda-forte-light: "#c4d5e5"
  texto-light: "#132d49"
  suave-light: "#4a647d"
  fraco-light: "#587189"
  destaque-light: "#0b5fa7"
  destaque-2-light: "#168eea"
  perigo-light: "#c23b3b"
  acao: "#1269b7"
  acao-texto: "#ffffff"
  acao-hover: "#1576cb"
typography:
  display:
    fontFamily: "Archivo, Segoe UI, system-ui, sans-serif"
    fontSize: "72px"
    fontWeight: 800
    lineHeight: 0.86
    letterSpacing: "-0.04em"
  headline:
    fontFamily: "Archivo, Segoe UI, system-ui, sans-serif"
    fontSize: "clamp(1.6rem, 2.4vw, 2.15rem)"
    fontWeight: 600
    lineHeight: 1.12
    letterSpacing: "-0.03em"
  title:
    fontFamily: "Archivo, Segoe UI, system-ui, sans-serif"
    fontSize: "19px"
    fontWeight: 600
    lineHeight: 1.4
    letterSpacing: "-0.03em"
  body:
    fontFamily: "Archivo, Segoe UI, system-ui, sans-serif"
    fontSize: "15.5px"
    fontWeight: 400
    lineHeight: 1.6
  reading:
    fontFamily: "Literata, Georgia, serif"
    fontSize: "16px"
    fontWeight: 400
    lineHeight: 1.8
  label:
    fontFamily: "Archivo, Segoe UI, system-ui, sans-serif"
    fontSize: "12px"
    fontWeight: 500
    lineHeight: 1.6
rounded:
  spine: "3px"
  image: "4px"
  md: "6px"
  lg: "8px"
  button: "10px"
  field: "12px"
  pill: "99px"
spacing:
  compact: "8px"
  item: "12px"
  grid: "16px"
  inset: "20px"
  group: "24px"
  section-inner: "28px"
  block: "32px"
  page: "36px"
  section: "88px"
components:
  button-secondary:
    textColor: "{colors.texto-dark}"
    rounded: "{rounded.button}"
    padding: "8px 14px"
  field-dark:
    backgroundColor: "{colors.painel-dark}"
    textColor: "{colors.texto-dark}"
    rounded: "{rounded.field}"
    padding: "0 14px"
    height: "42px"
  chip-dark:
    textColor: "{colors.suave-dark}"
    rounded: "{rounded.pill}"
    padding: "2px 9px"
  spine-current:
    backgroundColor: "{colors.gh-glow}"
    textColor: "{colors.gh-void}"
    rounded: "{rounded.image}"
    padding: "14px 18px"
    width: "250px"
    height: "202px"
---

# Design System: Game Hub — painel do cofre

## Overview

**Creative North Star: "A estante das fases"**

Cada fase do projeto é uma lombada numa prateleira. A fase em andamento está puxada para fora, em ciano, e logo abaixo aparecem os workers de agora, lado a lado. O nome, o símbolo e a paleta do Game Hub são compromissos de marca; o escuro é o tema padrão.

O conteúdo se divide em cinco telas curtas (Agora, Rumo, Ideias, Leitura e Histórico), cada uma com o seu endereço. O azul em massa mora só na estante; o resto fica plano e quieto. As ilustrações da visão ficam no Rumo, e o futuro perde saturação.

**Key Characteristics:**

- Azul-noite e papel, com a estante como única massa de cor.
- Archivo em títulos e interface, estreitada nas lombadas; Literata na leitura longa.
- Linhas finas e listas abertas organizam o conteúdo; caixa só quando separa algo de verdade.
- Estados também são escritos.
- Movimento só quando algo muda; nada do conteúdo depende de animação para aparecer.

Fonte normativa: implementação em `src/tema.css`, `src/App.jsx` e componentes; linguagem confirmada em `PRODUCT.md` e no contrato de direção. Os valores do frontmatter registram o código, inclusive quando a implementação se afasta do contrato.

## Colors

A paleta combina profundidade azul-noite, texto frio e ciano luminoso; no claro, o papel preserva o mesmo parentesco azul.

### Primary

As lombadas usam quatro azuis fixos (`#1269b7`, `#0e4f8a`, `#168eea`, `#1c6e9e`), iguais nos dois temas; a cor delas não significa nada, só separa uma da outra. A atual é glow com texto void. O destaque é glow no escuro e azul legível no claro; os links acompanham esse destaque. O segundo destaque colore bordas de interação e dados.

**The Estado e Dado Rule.** Use ciano para estado, progresso, foco e mudança; mantenha as superfícies de leitura calmas.

### Neutral

No escuro, fundo void, painel navy, painel secundário e superfície elevada criam degraus de tom. Texto, suave e fraco distinguem conteúdo, apoio e metadados. Borda e borda forte separam regiões e controles.

No claro, fundo paper, painel branco e painel secundário azul muito claro substituem essas camadas. Elevado também é branco; a borda, o véu e a sombra comunicam a sobreposição. Os tokens com sufixos de tema são o registro portátil; o código seleciona seus equivalentes semânticos por `data-theme`. Não aplique as cores escuras fixas a uma nova superfície que precise alternar tema.

Perigo indica falha de conexão. Seleção de texto usa destaque translúcido no escuro e electric translúcido no claro. Não há uma paleta secundária de âmbar para controles: o âmbar pertence às imagens.

## Typography

**Display e Body Font:** Archivo (largura de 75 a 100), com Segoe UI e sans-serif do sistema como fallback.
**Reading Font:** Literata, com Georgia e serif como fallback.
**Code Font:** ui-monospace, Cascadia Code, JetBrains Mono, Consolas e monospace.

Uma família só, com peso e largura fazendo a hierarquia: 85% de largura nas lombadas, normal no resto. Literata muda o ritmo na gaveta de leitura.

- **Display:** o número da fase em andamento, 72px. É o maior elemento da página.
- **Headline:** títulos de seção fluidos.
- **Title:** títulos das próximas fases; as versões usam títulos menores (15px, linha 1.4; 14px no celular).
- **Body:** interface geral; em até 600px passa a 14px.
- **Reading:** documento até 72ch; parágrafos e itens usam mistura de texto e suave, com títulos ainda em Archivo.
- **Label:** chips, selos e metadados compactos. **12px é o piso.** A lombada "Linux" cabe estreitada a 75%.
- **Números:** variantes tabulares em contagens e eixos. Os identificadores de versão têm tamanho fluido e entreletra negativa.
- **Código:** tamanho relativo de 0.86em, com fundo e borda próprios no Markdown.

**The Leitura com Espaço Rule.** Texto longo ocupa a gaveta editorial; resumos de cartões servem de entrada para essa leitura.

## Layout

Cinco telas, trocadas pela barra de cima e pelo endereço (`#agora`, `#rumo`, `#ideias`, `#leitura`, `#historico`). Os endereços antigos (`#fase`, `#docs`, `#falta`, `#tempo`, `#atividade`) levam à tela certa. O conteúdo e o cabeçalho medem até 1600px, com margem de 36px; o cabeçalho tem 60px, e o intervalo entre seções é de 88px.

A estante vai de borda a borda da janela, com as lombadas alinhadas ao conteúdo. A largura da lombada segue o número de subetapas. No celular a estante rola de lado e abre na fase atual. Abaixo dela ficam os workers (`auto-fit`, mínimo de 300px) e uma coluna de 280px com "Espera você" e "Últimas entregues". Um worker sozinho mede até 860px.

O quadro de versões usa seis colunas; em até 1250px, três; em até 600px, duas.

- **Até 1550px:** cabeçalho mais compacto; rótulos de busca e detalhes auxiliares somem.
- **Até 1100px:** a coluna lateral de Agora desce.
- **Até 1250px:** a navegação horizontal dá lugar ao menu; versões em três colunas e atividade em uma.
- **Até 900px:** margem interna de 24px; fase atual e pares ficam em uma coluna.
- **Até 600px:** margem interna de 20px; no Rumo, a imagem fica acima do texto; o leitor ocupa a tela inteira.

A gaveta de documentos tem até 880px, afastada 12px das bordas. A busca tem até 680px e margens laterais mínimas de 16px. Tabelas e linhas do tempo preservam rolagem horizontal quando necessário; não comprima os dados até perder sua leitura.

## Elevation & Depth

A separação normal é tonal, com bordas de 1px. Superfícies comuns não têm sombra. Sombras estruturais ficam nas sobreposições e avisos, acompanhadas de véu: a gaveta usa desfoque de fundo de 3px e a busca, 4px. A busca fica acima do leitor; avisos ficam acima de ambos.

### Shadow Vocabulary

- **Leitor:** `0 30px 90px rgb(0 0 0 / 0.45)`.
- **Busca:** `0 30px 90px rgb(0 0 0 / 0.5)`.
- **Aviso escuro:** `0 22px 60px rgb(0 0 0 / 0.32), 0 2px 6px rgb(0 0 0 / 0.25)`.
- **Aviso claro:** `0 22px 50px rgb(19 45 73 / 0.12), 0 2px 6px rgb(19 45 73 / 0.08)`.
- **Aba escolhida:** borda interna e sombra curta, sem elevar o conjunto de filtros.

**The Superfície Calma Rule.** Superfícies comuns ficam planas; sombra estrutural identifica conteúdo sobreposto.

O único halo que resta é o realce de mudança ao vivo, que dura 2,6 s. A trilha, o progresso e a linha do tempo não têm brilho.

## Shapes

Controles e recipientes têm cantos suaves, sem uma única curvatura aplicada a tudo. Superfícies usam 6 ou 8px; botões, 10px; campos e grupos de abas, 12px; imagens e selos, 4px. A lombada só arredonda em cima (3px). Chips são pílulas; nós da trilha são circulares.

Linhas separadoras organizam blocos abertos e versões. O futuro e estados parados usam também borda tracejada em elementos próprios. Não transforme cada região textual em cartão.

## Components

### Buttons

Contidos e claros. Fundo transparente, borda forte e texto, com preenchimento de 8px 14px e altura mínima de 38px. Hover muda fundo e borda; active desce 1px e reduz para 0.98. Pressionado recebe painel secundário, borda de segundo destaque e texto de destaque. Desabilitado reduz opacidade a 0.5.

### Chips e selos

Chips usam contorno forte e texto suave, com preenchimento compacto; o destaque acrescenta tintura de 9% e borda de 45% do destaque. São rótulos, sem hover inventado. Selos de estado são mais retos e usam texto explícito; estados feitos ou atuais recebem tintura de destaque, parados ou horizonte recebem contorno tracejado.

### Estante

Uma lombada por barra da linha do tempo do Início, na ordem de início. Mostra o número em pé e o nome deitado; clicar abre o plano. A fase atual tem 250px, o nome, a contagem e uma marca por subetapa, acesa quando fica pronta. Fase sem data é tracejada; fase esperando leva o ícone de pausa. No hover a lombada sobe 10px.

### Worker (bloco de obra)

Um bloco por subetapa citada no "Agora" do Início e ainda aberta no plano. Na ordem: foto e miniaturas (no celular, botões numerados de 44px, para não baixar todas; sem a pasta de fotos, só o texto), número e nome, o "Faz" do plano, a trilha com a idade da última foto, e o último commit. Sem caixa em volta. Sem foto ou sem commit, o bloco diz isso ou encolhe; nada é inventado.

### Listas abertas

Ideias agrupa por estágio, com o nome do estágio à esquerda e as notas à direita, separadas por linha. "Para começar", em Leitura, tem quatro links com linha de cima. Versões são pranchas abertas com imagem e linha inferior.

### Inputs / Fields

Campo de busca com altura de 42px, raio de 12px, fundo de painel e borda forte. O foco dentro colore a borda e acrescenta anel translúcido de 3px. Na paleta, o campo mede 58px, perde cantos e mantém apenas a linha inferior.

### Navigation

Links de 15px, texto suave em repouso e texto principal em hover ou ativo. A tela atual recebe uma barra de destaque de 3px na base do cabeçalho.

### Trilha

Na trilha da fase, cada passo acende sozinho, porque as subetapas ficam prontas fora de ordem.

### Linha do tempo

Três grupos, nesta ordem: em andamento, depois (sem data) e feitas, da mais nova para a mais antiga. Tracejado quer dizer que ainda não aconteceu, inclusive o resto da barra da fase em andamento. O selo "hoje" fica no eixo, no alto.

### Endereço e índice do leitor

O documento aberto mora no endereço (`?doc=...&trecho=...`): recarregar mantém o lugar, e o voltar do navegador anda de documento em documento. "Voltar" aparece a partir do segundo documento e devolve o ponto de leitura. A barra "Neste documento" fica fora do texto que rola, mostra o título atual e abre a lista; Esc fecha primeiro a lista e depois o documento.

### Dicas dos ícones

Botão só com ícone leva `data-dica`: o nome aparece ao passar o mouse e ao chegar pelo teclado. Não usar `title` junto.

### Leitor e paleta

Diálogos com fundo de painel e borda forte. Leitor abre pela direita, com cabeçalho persistente e corpo rolável; paleta entra perto do topo com campo e resultados. Busca por Ctrl+K ou /; setas escolhem resultado e Enter abre. Tab permanece no diálogo da frente, Esc o fecha, foco retorna à origem; o conteúdo de fundo fica inerte.

### Foco e movimento

O foco global usa contorno de 2px em destaque, afastado 2px, com cantos de 6px. Componentes que limpam estilos precisam manter o foco visível. O link de pular conteúdo aparece ao receber foco.

Transições de estado usam 150ms ou 220ms com `cubic-bezier(0.16, 1, 0.3, 1)`. A lombada atual sai da prateleira em 700ms ao abrir, e a marca de uma subetapa acende em 600ms quando o `[x]` chega; o leitor entra em 420ms. A preferência do sistema e o botão manual reduzem animações e transições CSS; Motion recebe a mesma preferência.

## Do's and Don'ts

### Do:

- **Do** preservar nome, símbolo e paleta do Game Hub.
- **Do** usar tokens semânticos para manter claro e escuro coerentes.
- **Do** identificar fase como "Fase N"; o número do item do ROADMAP não aparece sozinho.
- **Do** escrever o estado junto da cor e conservar números tabulares.
- **Do** reservar Literata e largura confortável para documentos.
- **Do** manter foco visível, fundo inerte em diálogos e redução de movimento pelos dois controles.
- **Do** guardar a proveniência das ilustrações junto aos rasters de publicação.

### Don't:

- **Don't** transformar texto longo em resumo espremido num cartão.
- **Don't** usar prédios como centro da linguagem visual do painel.
- **Don't** espalhar neon ou sombras de elevação em superfícies comuns.
- **Do** usar o texto do Início quando ele e o plano falam da mesma coisa ("Agora", "Espera você", o estado de uma fase que não é a atual).
- **Don't** repetir as próximas fases: o detalhe fica no Rumo, e a estante só mostra a lombada tracejada.
- **Don't** esconder conteúdo até ele entrar na tela.
- **Don't** voltar com caixas de números soltos: a contagem entra numa frase.
- **Don't** pôr link dentro de botão nem prender a página quando um link não abre.
- **Don't** inventar dados, datas ou progresso para preencher a composição.
- **Don't** retirar os estados de teclado ao reproduzir um componente.
