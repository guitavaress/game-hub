# Planos das fases

Cada fase do [roadmap](../ROADMAP.md) ganha um plano aqui **antes** de qualquer código. O plano também é a **memória entre sessões**: uma sessão nova lê o arquivo, vê quais subetapas estão marcadas `[x]` e continua da primeira em aberto.

## Regras
- O arquivo se chama `fase-N.md` (ex.: `fase-7.md`). Planeje no modo plano do Claude Code e obtenha **aprovação do dono** antes de implementar. Modelos, esforço e revisão em [FLUXO.md](../FLUXO.md#modelos-e-esforço).
- **Subetapas curtas:** cada uma cabe numa sessão e termina num commit. Se uma subetapa precisa de mais de ~5 arquivos novos ou de dois sistemas diferentes, divida.
- **Cada subetapa tem um tamanho, grande ou pequena**, e ele decide a cerimônia (testes, captura, revisão). A definição está no [AGENTS.md](../../AGENTS.md#fluxo-de-uma-fase).
- **A subetapa grande de risco** tem a revisão de risco (um segundo Opus, só de leitura), que começa por [INVARIANTES.md](../INVARIANTES.md).
- **O prompt de cada worker** parte do [modelo do FLUXO.md](../FLUXO.md#modelo-de-prompt-de-worker): o plano diz os arquivos, o contrato e o teste, e o prompt aponta para o item com `bash tools/plano_item.sh <id>`.
- **O plano pode ser detalhado**, porque os agentes precisam do detalhe. O dono lê **só o bloco "Para o dono"** no topo, e esse bloco tem que caber em 10 linhas.
- **A ordem importa:** primeiro o que não muda nada visível (estrutura, dados), depois o que usa a estrutura nova, e o visual por último.
- **Durante a execução:**
  - marque a subetapa feita com `bash tools/marcar_subetapa.sh docs/plans/fase-N.md <id> [hash]`, que põe o `[x]`, o hash curto e a data (a trilha A marca; o worker não);
  - decisão nova ou mudança de rumo vai para "Decisões tomadas durante a fase", com data;
  - se a decisão mudar a arquitetura, volte ao modo plan antes de seguir.
- **Ao fim da fase:** o plano fica no repositório como registro. O README e o ROADMAP são atualizados.

## Como uma fase começa
Toda fase começa igual, com **dois textos que o dono cola**: o de abertura (a entrevista e o plano) e o `/goal` (a execução inteira). O padrão é de 2026-12-26, tirado da Fase 25.

**Quem escreve os dois é o agente, já preenchidos, num bloco pronto para copiar:** o de abertura na entrega que fecha a fase anterior, e o `/goal` na entrega do plano.

1. **A abertura.** Sessão nova, no checkout principal, com a `main` em dia. O dono cola o texto 1.
2. **As skills.** As do Matt Pocock: `grilling` e `domain-modeling` na entrevista, `research`, `prototype` e `codebase-design` quando o plano pedir. As do projeto (`.claude/skills/`): só as que servem ao assunto da fase. `grill-with-docs` e `to-spec` não abrem pela ferramenta Skill: leia o `SKILL.md` delas em `~/.claude/skills/` e siga o roteiro.
3. **A entrevista,** em rodadas numeradas, com uma recomendação em cada pergunta, para o dono poder responder "sim para todas". O que dá para descobrir no código ou na internet, o agente descobre. As palavras novas vão para o [glossário](../GLOSSARIO.md).
4. **A prova,** se sobrar dúvida de visual ou de técnica: um protótipo descartável, que nunca vai para a `main`, com foto para o dono.
5. **O plano** (`fase-N.md`, pelo modelo abaixo) e o spec (`fase-N-spec.md`), na branch `fase-N`. No mesmo commit, a fase ganha no [Início](../Início.md) um item próprio no topo do "Agora", com o link do plano e o subitem **Agora:** citando as subetapas em andamento (o painel lê dali). O que o dono lê cabe numa página, e a fase termina com uma noite jogando (decisão de 2026-12-24).
6. **Nada pendente antes do `/goal`.** Com ele ligado, a sessão não para para perguntar. Tudo o que precisa do sim do dono sai junto com o plano: o que baixar (nome, origem, versão e tamanho), os desenhos de conceito e as escolhas de gosto. "Decisões que esperam você" fica em "nenhuma".
7. **O `/goal`.** O dono aprova o plano e cola o texto 2. Isso vale como o "pode disparar" da fase inteira. **A frase do merge e do Release é a autorização dele:** se ele a tirar, a fase para na branch pronta e espera o "pode juntar".

### Texto 1: a abertura
```text
Iniciar a Fase <N>: <nome> (item <X> da ROADMAP). Siga o roteiro "Como uma fase começa" do docs/plans/README.md. Esta sessão é a orquestradora, no Orca.

Use as skills do Matt Pocock e todas as do projeto que servirem a esta fase, em especial: <as skills>.

Leia antes: <as ideias, os estudos e a passagem da fase>.

Comece pela entrevista, em rodadas, com a sua recomendação em cada pergunta. O que já sabemos que está em aberto:
- <dúvida>

Traga junto tudo o que vai precisar do meu sim: o que baixar (com origem, versão, tamanho e licença) e os desenhos de conceito. Não escreva código do hub antes de eu aprovar o plano. No fim, me mande o /goal preenchido.
```

### Texto 2: o `/goal`
Vai num parágrafo só (o limite é de 4.000 letras). Quem confere o `/goal` é um modelo que só lê a conversa: ele não abre arquivo nem roda teste. Por isso o texto pede as provas **na conversa**, e deixa de fora o que só o dono pode fazer, como jogar por sete dias.

```text
/goal Concluir a Fase <N> (<nome>) inteira, como está no docs/plans/fase-<N>.md. Ela está concluída quando você mostrar nesta conversa, com a saída dos comandos: todas as subetapas marcadas com [x] no plano; cada item do "Pronto quando" conferido com foto, número ou teste, menos os que só eu posso fazer jogando; a bateria completa no GitHub com "RESULTADO GERAL: TUDO OK" <e a --matriz, se a fase mexe em qualidade, horas de jogo, vista, montanha, casa ou espelho>; o README, a ROADMAP e o Início atualizados; a branch fase-<N> juntada na main com o GitHub verde; e o Release <versão> publicado, com o exe do zip testado. Use todas as skills e ferramentas que precisar e dispare os workers pelo Orca, com os modelos e o esforço do docs/FLUXO.md. Siga de uma subetapa para a outra sem esperar o meu "pode disparar", e junte as pequenas numa bateria só. Eu autorizo o merge na main e o Release quando o resto acima estiver verde. Não baixe nada que não esteja aprovado no plano e não gaste dinheiro. Se faltar uma decisão que é só minha, anote em "Decisões que esperam você" e siga com o que não depende dela. O /goal também termina se só restar o que depende de mim: aí me diga o que falta, em português simples.
```

## Modelo

Copie o bloco abaixo para um `fase-N.md` novo e preencha. O plano é lido no início de cada sessão: detalhe o que os agentes precisam, sem repetir o AGENTS.md.

```markdown
# Fase N: <nome>

**Status:** em planejamento | aprovado | em andamento | concluída
**Branch:** `fase-N`

## Para o dono (até 10 linhas)
- **O que você vai ver quando a fase acabar:** uma ou duas frases, do ponto de vista de quem joga.
- **Agora:** a subetapa em andamento e o que já dá para testar.
- **Para testar:** o que abrir e o que deve acontecer (o checklist completo fica no fim).
- **Decisões que esperam você:** a lista, ou "nenhuma".

## Contexto
Por que a fase existe, o que ela resolve e como o hub fica quando ela acabar
(3 a 6 linhas). Link para a seção da fase no ROADMAP.

## Pronto quando
- Critério verificável 1 (ex.: "criar um bairro novo não exige mexer em nenhum match").
- Critério verificável 2.

## Decisões de arquitetura
- **<decisão>:** escolha feita e o motivo, em uma ou duas linhas.
  Alternativa descartada e por quê.

## Subetapas
- [ ] **N.1 <nome>** (pequena · Sonnet, worker · medium · trilha B, worktree `<nome>`)
  - Faz: o que muda, em uma ou duas frases.
  - Arquivos: `caminho/novo.gd` (novo), `caminho/existente.gd` (muda X).
  - Teste: `tests/check_<nome>.gd` verifica Y (na pequena, roda só os testes do que mudou).
  - Manual: o que o dono abre e vê.
  - Commit: `Fase N.1: <mensagem>`
- [ ] **N.2 <nome>** (grande: <por quê> · Opus, worker · high · trilha A · revisão de risco: segundo Opus, só leitura, se for de risco)
  - ...

## Riscos
- O que pode dar errado e como percebemos cedo.

## Fora do escopo
- O que parece fazer parte, mas fica para depois (e onde foi anotado).

## Decisões tomadas durante a fase
- AAAA-MM-DD: <decisão> (subetapa N.x).

## Checklist de teste manual (fim da fase)
1. O que abrir.
2. O que apertar.
3. O que deve acontecer.
```
