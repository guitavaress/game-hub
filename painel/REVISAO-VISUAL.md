# A Estante (redesign de 2026-12-27)

O dono escolheu a "Estante" na página de decisão. A página única virou cinco telas, e a primeira passou a mostrar os workers da fase. A revisão foi feita num contexto só, sem revisores independentes.

**Conferido** no Chrome sem janela: as cinco telas, voltar do navegador, endereços antigos, lombadas, leitor, Esc, Ctrl K, "Pular para o conteúdo", menu do celular, troca de foto, contraste de todo texto nos dois temas (mínimo de 4,5) e rolagem lateral em 390, 900, 1440 e 1920 px. As fotos foram testadas com cópias, num servidor à parte: no painel do dono elas estão desligadas.

# Os 10 achados do critique de 2026-12-27

O critique (28/40, num contexto só) apontou 10 pontos, e os 10 foram corrigidos: o "Agora" velho do plano, o leitor sem voltar nem índice, o documento fora do endereço, a Fase 18 com dois estados, as próximas fases repetidas, as colunas vazias em Ideias, os nomes cortados e as linhas baixas na linha do tempo, os termos sem explicação e os ícones sem nome. A nota não foi refeita.

**Conferido** no Chrome sem janela: voltar e avançar do navegador, recarregar, endereço direto, endereço de um documento que não existe, Esc duplo, índice, ponto de leitura devolvido, dicas pelo teclado, e de novo toda a lista da rodada abaixo.

# Rodada de design de 2026-12-27

Na branch `fase-26`, com a Impeccable 4.13.21. O conceito não mudou: mesmos nome, logo, paleta, ilustrações e tema escuro como padrão. Mudaram a ordem, a hierarquia e os textos. A revisão foi feita num contexto só, sem revisores independentes.

| Ponto | Antes | Depois |
|---|---|---|
| Fase em andamento (1400 × 900) | começava em 1027 px, fora da tela | começa em 251 px e termina em 545 px |
| Fase em andamento (390 × 844) | 1961 px | 305 px a 721 px |
| Altura da página (1400 px) | 13.374 px | cerca de 10.400 px |
| "Próxima subetapa" | mostrava a 26.5, já em execução | "Primeira em aberto na ordem do plano", com o "Agora" do Início ao lado |
| Rumo | número do item do ROADMAP | "Fase 26", "Fase 18" ou "Sem plano" |
| Do Início | 14 itens, quase todos de fases feitas | só o que não é de fase já feita |
| Linha do tempo | da mais antiga para a mais nova | em andamento, depois, e feitas da mais nova para a mais antiga |

Três defeitos corrigidos no caminho: um link para uma nota não lida travava a página; o painel aberto antes do servidor não se recuperava; e o leitor colava listas numeradas de subitens no texto do item.

**Conferido** no Chrome sem janela, contra o Docker: 1400, 1920 e 390 px nos dois temas; 320, 768, 1024, 1250 e 1551 px sem transbordar; 45 paradas de Tab com foco visível; Ctrl+K, setas, Enter e Esc; foco preso nos diálogos e devolvido ao fechar; animações reduzidas pelo sistema e pelo botão; servidor fora e de volta; console sem erros; `npm test` com 12 testes. O detector foi de 34 para 5 avisos em 1400 px e de 15 para 6 em 390 px; os que restam são palavra sozinha na última linha, largura de linha e a cor da marca.

**Não conferido:** Firefox, Safari, leitor de tela, celular de verdade e um evento ao vivo provocado de propósito.

# Fechamento do redesenho V1–V6

Revisão em 2026-11-07, na branch `fase-17`. Escopo: concluir a implementação existente do painel, preservar a direção aprovada e todas as alterações anteriores. Nenhuma alteração no mundo da Godot ou nos documentos do cofre.

## Resultado visual

A abertura apresenta o horizonte ilustrado, as três etapas do produto e o quadro V1–V6. Versões feitas e futuras se distinguem por imagem, texto e selo; o andamento leva à próxima subetapa. Navegação superior, Sora/Manrope/Literata e temas escuro/claro foram preservados.

A revisão independente considerou a direção e a composição compatíveis com `PRODUCT.md` e o contrato em `.impeccable/surfaces/src-app-jsx.md`. Trata-se de uma implementação guiada pelo código e pelo esboço escolhido pelo dono; não havia comp aprovada para comparação pixel a pixel nem QUALITY BAR card no estado persistido.

## Validação no navegador

Chrome em modo headless, com perfil temporário separado, contra o painel real no Docker em `http://localhost:4170`. O navegador integrado não iniciou por falha na configuração de seu sandbox; a alternativa foi um Chrome local de teste.

| Verificação | Resultado |
|---|---|
| Desktop 1440 × 1000, escuro e claro | Abertura, versões e controles renderizados; imagens carregadas |
| Intermediário 1024 × 900 | Três colunas e navegação recolhida |
| Pequeno 390 × 844 e 320 × 844 | Duas colunas, leitura e menu sem transbordamento horizontal da página |
| Página inteira, desktop e 390 px | Todas as seções capturadas após percorrer a página e concluir as entradas de animação |
| Busca Ctrl+K e `/` | Abre, aceita texto, navega com setas e abre resultado com Enter |
| Busca sem resultado | Mensagem de recuperação visível |
| Leitor desktop e móvel | Documento, links, tabelas e ações renderizados |
| Menu móvel | Abre, navega para Rumo e recolhe |
| Teclado após correção | 80 Tab e 80 Shift+Tab no leitor, 20 de cada na busca, sem fuga de foco |
| Fechamento | Esc funciona inclusive no resultado da busca; foco retorna ao controle anterior |
| Movimento desligado manualmente | Contador mostra o valor final, sem valores intermediários observados |
| Reduzir movimento do sistema | Preferência reconhecida; zero animações em execução ao final da estabilização |
| Dados ao vivo | Canal SSE conectado e indicador “Ao vivo” visível |
| Console no percurso final | Sem erros registrados |

As capturas e os registros de automação ficaram fora do repositório, em `%TEMP%/game-hub-painel-v1-v6-qa/`. Os valores do git variaram entre capturas porque o projeto continuou recebendo commits. Um registro intermediário contém a desconexão esperada do SSE durante a recriação do contêiner; a rodada posterior não registrou erros.

O escopo desta validação é Chrome com tamanhos emulados. Não certifica Firefox, Safari, leitor de tela, toque em aparelho físico ou desempenho. O canal ao vivo foi observado sem editar o cofre para simular eventos.

## Ajustes da revisão independente

1. **Teclado nos diálogos:** criado `useDialogo.js`, compartilhado pela busca e pelo leitor. Tab e Shift+Tab circulam no diálogo da frente; Esc fecha em qualquer elemento; o foco é restaurado. Cabeçalho e conteúdo de fundo recebem `inert` enquanto há diálogo aberto.
2. **Contadores:** o `animate()` imperativo passou a respeitar `MotionConfigContext`, além da preferência do sistema. Desligar as animações também interrompe a contagem animada.

Veredito inicial: `fix`, com esses dois itens. Veredito após o lote e as recapturas: **`ship`**, ambos `resolved`, `remaining: clear`. A segunda avaliação cobre os ajustes listados; não representa uma nova auditoria irrestrita de toda a aplicação.

## Verificações de código e imagens

- `npm test`: 9 testes passaram.
- `npm run build`: passou após as correções.
- `docker compose -f compose.yaml up -d --build`: imagem recompilada e contêiner atualizado.
- `git diff --check`: sem erros de espaços.
- Detector Impeccable, uma execução manual sobre `src/` e `index.html`: `[]`, nenhum finding. Os hooks do Claude não rodam nesta sessão do Codex.
- `impeccable embed-prompt --scan public`: 8 rasters, 0 sem proveniência. Os sete WebP da visão mantêm seus arquivos `.webp.json` de origem/prompt.

O sistema reutilizável está em `DESIGN.md` e `.impeccable/design.json`; a composição desta página permanece no surface brief. O README foi atualizado para descrever o painel entregue.

## Teste manual curto

1. Abra `http://localhost:4170` e confira V1–V6 e a próxima subetapa.
2. Alterne claro/escuro; desligue as animações e confira os números estáveis.
3. Aperte Ctrl+K, busque um documento, navegue com setas e abra com Enter. Use Tab, Shift+Tab e Esc: o foco deve ficar no diálogo e voltar ao fechar.
4. Estreite a janela e abra “Seções”; escolha Rumo e depois uma versão para ler o ROADMAP.

Para eventuais ajustes após o teste do dono, continue nesta sessão do Codex com o modelo e esforço atuais. Prompt: “Use Impeccable para ajustar o ponto observado no redesenho V1–V6. Leia REVISAO-VISUAL.md e DESIGN.md, preserve as demais alterações e valide só o fluxo afetado.” Não há trilha paralela ativa nem nova fase da Godot autorizada por este fechamento.
