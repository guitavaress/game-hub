---
version: 1
slug: "src-app-jsx"
primary_target: "src/App.jsx"
related_targets: ["src/tema.css"]
---

# Painel do cofre (a página inteira)

Escopo: o painel inteiro em `src/` (as cinco telas, leitor, busca, avisos). Modo: Operate nas telas; Read no leitor de documentos.

Público e tarefa: o dono, no desktop, acompanha a fase ao vivo: o que cada worker está fazendo, com as fotos do avanço quando ele ligar a leitura delas, e quanto falta. Depois lê planos, ideias e o ROADMAP e decide. Celular é secundário (funciona e lê bem).

Recusado pelo dono: prédios e trilha/montanha no centro (o mundo já implementado), cara de painel genérico, neon e brilho demais, texto espremido em cartão. Fica do painel atual: o nível de acabamento e de animação, e o escuro como padrão.

Momento memorável: a estante com uma lombada por fase, a atual puxada para fora em ciano, e os workers logo abaixo.

Em aberto: o ok do dono para ler a pasta de fotos dos workers (podem mostrar capas de jogos). Até lá, desligado.

## Direction contract

THESIS: O projeto é uma estante: cada fase é uma lombada com a largura do trabalho que deu, e a de agora está puxada para fora. Embaixo dela, quem está trabalhando e no quê. Recusa a página única que rola sem fim e a fileira de cartões com números.

OWN-WORLD: Chão void #07121E; quatro azuis do brand kit só nas lombadas; glow #67E8F9 na fase atual, em estado e em foco. Archivo em tudo, estreitada nas lombadas; Literata no texto longo. Linha de 1 px e lista aberta em vez de caixa. As ilustrações da visão ficam no Rumo.

STORY: O dono vê de relance quantas fases já estão na prateleira e quanto falta da atual, lê o que cada worker faz agora, confere se algo espera por ele, e desce para o passo a passo ou troca de tela para ler.

FIRST VIEWPORT: Barra de cima com o logo, as cinco telas, busca (Ctrl K), tema, animações e "ao vivo". Estante de borda a borda, com a prateleira. Abaixo, um bloco por worker e, à direita, "Espera você" e "Últimas entregues".

FORM: Estante, escolhida pelo dono em 2026-12-27 entre as opções da página de decisão; construção direta em código a partir do esboço aprovado. Interação-assinatura: a lombada atual sai da prateleira ao abrir, e a marca da subetapa acende quando um [x] é marcado ao vivo. Substitui o quadro V1–V6, que passou para a tela Rumo.

FINISH: unreviewed and undocumented is unfinished; this build ends with the finish review, the verdict, DESIGN.md, and every shipping raster carrying its provenance
