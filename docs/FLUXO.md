# O fluxo de trabalho dos agentes

O processo muda com o tempo; por isso ele mora aqui, e não no [AGENTS.md](../AGENTS.md). Leia este arquivo para disparar workers, escolher modelo e esforço, rodar a fila da Godot, revisar risco ou trazer asset, addon e modelo 3D.

## Modelos e esforço
O projeto usa o **Claude Code (assinatura Claude Pro)**. Os nomes são os modelos de verdade:

| Nome | Modelo | Papel |
|---|---|---|
| **Opus** | Claude Opus 5.6 (`claude-opus-5-6`) | coordenar a fase, planejar, fazer as subetapas grandes (integração, geometria, shader), a revisão visual e a revisão de risco |
| **Sonnet** | Claude Sonnet 5.6 (`claude-sonnet-5-6`) | as subetapas pequenas, de escopo fechado |
| **Haiku** | Claude Haiku 5.5 (`claude-haiku-5-5`) | o mecânico e a leitura: explorar arquivos, rodar a bateria e relatar, texto de README e ROADMAP, licenças e créditos |

| Momento | Quem | Esforço | Onde |
|---|---|---|---|
| Planejar uma fase, arquitetura | Opus, no modo plano | high | sessão nova |
| Coordenar a fase | Opus | medium | uma sessão por fase; nova quando ficar longa |
| Subetapa grande | Opus | high | worker próprio |
| Subetapa pequena | Sonnet | medium | worker |
| Revisão de risco (só nas grandes de risco) | um segundo Opus, só de leitura, sem o contexto de quem escreveu | high | worker próprio, depois da entrega |
| Pesquisa de escopo fechado | Sonnet | medium | worker só de leitura |
| Revisão visual com capturas | Opus | medium | a da coordenadora |
| Explorar e ler | Haiku | low | worker só de leitura (fora do Orca, o subagente Explore) |
| Rodar e relatar testes, texto mecânico | Haiku | low | worker (fora do Orca, um subagente) |

- O Haiku fica com o que não pede julgamento: shader, geometria, integração, revisão visual, arquitetura, `.tres` e revisão de risco vão para o Opus. Ele edita só texto que nenhum outro agente esteja mexendo, e quem o chamou confere o que ele entrega.
- `xhigh`/`max` servem só a um bloqueio isolado, com hipótese e reprodução. Dois erros iguais pedem replanejamento, e não mais esforço.
- **Sessão nova** ao planejar uma fase, ao começar uma subetapa grande e quando a sessão ficou longa (o Claude Code resumiu a conversa) ou mudou de assunto. O plano em `docs/plans/` é a memória entre sessões.
- **Cota:** só o Claude Pro tem cota (janelas de 5 h). No máximo **dois workers grandes por vez**, em arquivos diferentes, cada um na sua trilha. A revisão de risco roda depois da entrega. Se a cota esgotar, a fase pausa.

## As duas trilhas
- **A, a principal:** o checkout na branch da fase (`C:\Projetos\game-hub` no desktop; `~/git/game-hub` no notebook). É dona do mundo (`city.gd`, builders, `.tres`), do plano e do status, e faz os merges.
- **B, a paralela:** um worktree e uma sessão próprios (branch `worktree/<nome>`), só com os arquivos que o plano dá a ela. Ela entrega à A o hash-base, os arquivos, a API, o comando e o resultado dos testes, e as pendências. Um contrato compartilhado só muda combinado com a A.
- Subagente sozinho não isola arquivos: quem edita confere a base antes.
- **A bateria nas trilhas:** quem trabalha num worktree roda só os testes do que mudou, mesmo numa grande, e faz as próprias capturas e medidas. Ao juntar trilhas, a coordenadora roda os testes do que mudou dos dois lados. A **bateria completa roda uma vez, antes do merge na `main`**, feita pela coordenadora com a máquina livre: junto com uma medida ou com os testes de um worker, ela já levou 118 minutos, em vez de uns 17. Ela roda também **no GitHub**, sem ocupar o PC, em todo pull request para a `main`: vale o job "resultado", com `RESULTADO GERAL: TUDO OK` ([tests/README.md](../tests/README.md#a-bateria-no-github)).
- A **trilha grátis do OpenCode está parada:** a 19.11 reprovou o modelo e não houve uso depois. O período OpenCode/OpenAI é histórico, em [OPENCODE.md](OPENCODE.md). Sem ela, a trilha paralela é um segundo worker do Claude num worktree.

## O Orca
Os botões de Commit e Merge do Orca ficam sem uso: o Commit pode pegar o e-mail pessoal e o Merge pula a bateria e o plano. O commit é do agente, e o merge é da trilha A, depois da revisão e com a bateria.

Com o Orca aberto (`orca status` confere), escreva o prompt num arquivo fora do repositório e dispare:

```bash
# worker num worktree novo, sempre a partir da branch da fase
orca worktree create --repo path:C:/Projetos/game-hub --name <nome> --branch worktree/<nome> \
  --base-branch fase-N --agent claude --model claude-sonnet-5-6 --effort medium \
  --prompt "$(cat <arquivo>)" --json
# worker no checkout principal (trilha A)
orca agent launch --agent claude --worktree path:C:/Projetos/game-hub \
  --model claude-opus-5-6 --effort medium --prompt "$(cat <arquivo>)" --json
```

- **Nome da aba,** logo depois de disparar: `orca terminal rename --terminal <handle> --title "<trilha> · <subetapa> <assunto> (<modelo>)"`, ex.: `B · E.7 AGENTS enxuto (Opus)`.
- **Acompanhar:** `orca terminal read --terminal <handle>`. **Responder:** `orca terminal send --terminal <handle> --text "..." --enter`.
- **Trocar o modelo de um worker no meio do trabalho:** Esc (`--text $'\x1b'`, sem `--enter`), depois `MSYS_NO_PATHCONV=1 orca terminal send --terminal <handle> --text "/model <id>" --enter`, Enter (`--text $'\r'`) para confirmar a troca e uma mensagem dizendo que ele pode continuar de onde parou. Sem o `MSYS_NO_PATHCONV=1`, o Git Bash troca o `/model` por um caminho do Windows, e o worker recebe texto em vez do comando. O Esc corta o passo da vez no meio (uma edição ou uma medida pode ficar pela metade): na mensagem, peça que ele confira os arquivos e o que está rodando antes de repetir.
- O Orca abre o Claude com `--dangerously-skip-permissions`; a tela de confirmação é aceita **pelo dono**.
- **Antes de abrir sessões novas, feche as que já entregaram:** `orca terminal list` e `orca terminal close --terminal <handle> --tab`. Só as deste projeto, e nunca a da coordenadora. O worktree fica até o merge.
- **Subetapa nova para a B depois de um merge:** um worktree novo (`<nome>2`, `<nome>3`...) a partir da branch da fase.
- **Limpeza, depois do merge:** confira `git merge-base --is-ancestor worktree/<nome> fase-N` e `git -C <pasta> status --short` vazio, e rode `orca worktree rm --worktree name:<nome> --delete-branch`. Worktree com trabalho em andamento fica.
- **Sobras em `C:/Users/gui_t/orca/workspaces/.orca-preparing/`** (travadas, com HEAD solto) saem só se o processo do Orca que as travou não existe mais (o número depois de `orca-create-preparation:v1:` em `.git/worktrees/*/locked`) e se estão limpas: `git worktree unlock <pasta>`, `git worktree remove <pasta>`, `git worktree prune`.

## A fila da Godot
Os testes da bateria rodam em **até 6 pistas ao mesmo tempo** (4 até a Fase 27), somando todos os worktrees, cada uma com o seu `user://`; o `run_tests.sh` e o `godot_da_bateria.sh --headless` entram nelas sozinhos. Capturas, medidas e todo `godot -s` à mão rodam por `bash tools/com_trava.sh <comando...>`, com a máquina só para eles: esperam só os testes que já começaram, e não a bateria inteira. Quem chega com a vez ocupada avisa e espera. Quem mexe na fila roda `bash tools/testar_pistas.sh`. Detalhes em [tests/README.md](../tests/README.md).

**A prova com janela da troca de casa (Fase 24.1).** A bateria roda sem janela, e sem janela a Godot não acusa o defeito de camada e luz que fecha o hub ao trocar a casa. Por isso, **no desktop, antes de cada merge que mexe em corpo (`AvatarBody`, `PlayerAvatar`), luz da casa ou camada de desenho**, rode `bash tools/provar_troca_de_casa.sh` (com janela, ~1 minuto, na fila, sempre às 22h do hub: de dia as luzes da praça estão apagadas e o defeito não aparece). Ela termina com `PROVA OK` ou com `FALHOU` e o motivo (aviso "did not unpair", queda, praça sem luz acesa ou falta da linha final).

## Modelo de prompt de worker
O prompt vai num arquivo fora do repositório. Ele nunca leva nada de `user://`, do `config.cfg`, chave, SteamID, nome de amigo ou caminho pessoal.

```markdown
BASE: <hash> (git merge-base --is-ancestor <hash> HEAD).

Você é um worker do Game Hub, num worktree do Orca. Subetapa **<id> <nome>** da Fase <N>
(<tamanho>). Leia `bash tools/plano_item.sh <id>` e <os docs que ela pede>.
<Grande: leia antes docs/INVARIANTES.md e diga, na entrega, como cada uma foi tratada.>

## Antes de tudo
- Confira a base. Os ganchos de commit estão ligados.
- Os seus arquivos, incluindo os testes: <lista>. O resto é de outra trilha.
- O primeiro `--import` num worktree novo reescreve o `project.godot`: `git restore project.godot` antes do commit.

## O que fazer
<o que muda, o contrato com a trilha A, os critérios de pronto>

## Como conferir
- `bash tools/checar_scripts.sh`, depois `bash tests/run_tests.sh <check_...>` em segundo plano.
- <capturas pela fila, juntas numa folha com tools/folha_capturas.gd>

## Regras
- Mensagem de commit num arquivo escrito com a ferramenta Write, fora do repositório,
  e `git commit -F <arquivo>`. Mensagem: `<Fase> <id>: <assunto>`, corpo curto, e
  termina com a linha `Co-Authored-By` do modelo.
- `git add` só dos seus arquivos, pelo nome. Sem push. O plano é marcado pela trilha A.

## Entrega (a sua última mensagem)
- o hash-base e o hash do commit;
- os arquivos e a API que mudaram;
- o comando dos testes e o resultado;
- o resumo para o dono e o checklist de teste manual;
- as pendências.
```

## Roteiro da revisão de risco
O revisor é um segundo Opus, num worker só de leitura, sobre o commit ou o diff da branch.
1. Leia [INVARIANTES.md](INVARIANTES.md) e confira cada item contra o diff.
2. Leia o item do plano (`bash tools/plano_item.sh <id>`) e confira o "Faz" e o "Teste".
3. Para cada achado: o arquivo e a linha, o cenário que quebra (entrada → resultado errado) e a gravidade (grave, leve, de antes).
4. Diga também o que foi conferido e está certo, para o dono confiar no "nada grave".
5. Sem edição: os achados voltam à coordenadora, que dispara a correção (uma subetapa `.1`).

## Assets, addons e modelos
- **Addons** ficam em `addons/<nome>/`, com versão fixada e testada na Godot 4.7.2, atrás de um ponto único do projeto (ex.: o Sky3D só no `DayNight`), para as regras de arquitetura continuarem valendo. GDExtension só com binários de Windows e Linux x86_64. A adoção começa com um spike numa branch, medido no notebook (Leve). Avaliação e candidatos: [design/addons-2026-10-13.md](design/addons-2026-10-13.md).
- **Exceção de licença:** o godot-rust (gdext, MPL-2.0) entra como biblioteca do `native/compositor/`, baixado pelo Cargo; nenhum crate GPL. O Waylandcraft é GPL-3.0: só as ideias, nenhuma linha copiada.
- **Arquivos-fonte pesados** (ex.: um glTF de centenas de MB) ficam fora do repositório; entra só o que o jogo usa.
- **Modelos 3D: o Blender faz a forma, a Godot faz o resto.** A posição de cada peça, o que depende de dados (capas, tamanho da sala, biblioteca), luzes, chamas e shaders ficam em código; o Blender só gera malhas.
  - Um script refazível por modelo em `tools/blender/` (peças comuns em `comum.py`), sem `.blend` no repositório. O `.glb` vai para `assets/models/<grupo>/`, com o `.import` que a Godot gerar.
  - Uma malha por material, com o nome dele (`stone`, `wood`...), para a Godot juntar as peças. As texturas PBR do projeto servem a todos.
  - Orçamento: cerca de 300 KB por peça pequena e 800 KB por peça grande. **A qualidade vem antes:** se reduzir piora a forma visível, o orçamento cede, e isso fica no plano.
  - Árvores por script (`tools/blender/gerar_arvore.py`); as outras plantas, de preferência de modelos CC0 prontos (Poly Haven), pedidos antes ao dono.
  - Prédios da cidade e terreno ficam fora do Blender até virarem fase própria.
- O Blender é a LTS do winget (`BlenderFoundation.Blender`), fora do repositório e só no desktop, rodado sem janela (`blender --background --python`). A API Python dele é GPL: por isso `tools/blender/` tem o `LICENSE` GPL-3.0, e os `.glb` gerados são nossos (MIT).

## Ferramentas só do desenvolvimento
O REA (engenharia reversa, só no que existe apenas compilado e nunca em programa cujos termos a proíbam), o Blender e o painel do cofre (`painel/`, ver [painel/README.md](../painel/README.md)) ajudam os agentes e nunca entram no hub. O painel lê `docs/` e o git sozinho; ele só precisa de `docker compose -f painel/compose.yaml up -d --build` quando o código de `painel/` muda, e, com o contêiner parado, avise o dono. O Jev está parado (ROADMAP, "Parados"); dele fica só a triagem de falhas da bateria.
