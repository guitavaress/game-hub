# Fase Ambiente: o que a retro das fases 1 a 21 pediu

**Status:** concluída (2026-12-13)
**Branch:** `fase-ambiente` (criada da `fase-21`)

## Para o dono (até 10 linhas)
- **O que você vai ver quando a fase acabar:** nada muda no hub. Muda o ambiente dos agentes:
  - o git recusa sozinho o commit errado: e-mail pessoal, `config.cfg`, chave, print, `.gd` sem `.uid`;
  - a bateria acha erro de digitação em segundos, repete sozinha o teste instável e nunca mais toca no seu `config.cfg`;
  - o AGENTS.md fica curto.
- **Agora:** a fase está feita (E.1 a E.9), na branch `fase-ambiente`. Ela vai para a `main` junto com a `fase-21`, quando você pedir.
- **Para testar:** no notebook, `bash tools/instalar_ganchos.sh` uma vez e `bash tests/run_tests.sh check_test_library` (prova o `user://` isolado no Linux). Em qualquer PC, `bash tools/status.sh` mostra o estado de tudo.
- **Decisões que esperam você:** a próxima fase de produto (ROADMAP: 5, 6, 7 ou 9).

## Contexto
A retro de 2026-12-13 leu o git (569 commits), os planos, as revisões, o OpenCode e cerca de 60 conversas do Claude. O resultado foi um só: **as regras são texto no AGENTS.md, e as que se repetem são as que dependem de o agente lembrar**. A única que virou ferramenta, a fila da Godot (`tools/com_trava.sh`), parou de dar problema. Esta fase transforma as regras repetidas em conferências de máquina e enxuga o AGENTS.md.

O resumo da retro, com a evidência de cada achado, está em "Decisões tomadas durante a fase".

## Pronto quando
- Um commit com autor fora do noreply, com `config.cfg`, com algo que pareça chave da Steam ou SteamID, com imagem fora das pastas permitidas, com arquivo novo solto na raiz ou com `.gd` sem `.uid` é **recusado pelo git** (`.githooks/pre-commit`), e um teste prova cada recusa.
- `bash tools/checar_scripts.sh` acha um erro de digitação num `.gd` alterado em segundos, sem rodar a bateria.
- A bateria repete uma vez o teste que falhou e marca `INSTÁVEL`. Ela conta as instabilidades num registro e, na 3ª do mesmo teste, falha de vez. `ERRO DE SCRIPT` nunca é tratado como instável.
- A bateria roda num `user://` isolado, com uma configuração padrão: o `config.cfg` do dono não é lido nem escrito. Ela acusa o teste que mudou a configuração.
- Um grupo pequeno de testes roda em matriz: qualidade Leve/Alta × sem/com horas de jogo × 1ª/3ª pessoa.
- O `check_theme` confere toda camada de UI.
- O AGENTS.md cabe em cerca de 100 linhas, com a regra da sessão orquestradora no topo. O fluxo vai para `docs/FLUXO.md`, e as invariantes do revisor ficam em `docs/INVARIANTES.md`.
- `tools/status.sh`, `tools/marcar_subetapa.sh`, `tools/plano_item.sh`, `tools/folha_capturas.gd` e `tools/gerar_mapa.sh` existem, e um teste confere se os hashes dos planos existem no git.

## Decisões de arquitetura
- **Conferência por máquina antes de texto.** Regra mecânica (nome de arquivo, padrão no diff, par `.gd`/`.uid`) vira gancho ou teste. Só o julgamento fica em `docs/INVARIANTES.md`, que o revisor lê.
- **Ganchos em `.githooks/`, no repositório**, ligados por `git config core.hooksPath .githooks` (`tools/instalar_ganchos.sh`). A configuração vale para todos os worktrees do mesmo clone; no notebook, o dono roda o instalador uma vez. Os ganchos são rápidos e não abrem a Godot.
- **O e-mail noreply também vai para a configuração local do repositório** (`git config user.email`), além de o gancho conferir.
- **O registro dos instáveis fica fora do repositório:** em `$(git rev-parse --git-common-dir)`, um arquivo só para todos os worktrees.
- **O `user://` isolado** troca a pasta de dados da Godot só no processo do teste (`APPDATA` no Windows, `XDG_DATA_HOME` no Linux; a E.4 confirma se a Godot respeita isso). A configuração inicial é um arquivo fixo do repositório, sem chave.
- **Ondas no Orca:** no máximo dois workers grandes por vez, e cada worker com arquivos só seus. Quem mexe em `tests/run_tests.sh` (E.2, depois E.4, depois E.5) vai em sequência.

## Subetapas

**Onda 1 (em paralelo)**
- [x] **E.1 A barreira do commit** — `b60b2e0`, 2026-12-13 (pequena · Sonnet, worker, medium · worktree `barreira`)
  - Faz: o gancho `pre-commit`, o instalador e um teste dos ganchos.
  - Arquivos: `.githooks/pre-commit`, `tools/instalar_ganchos.sh`, `tools/testar_ganchos.sh` (novos); o `.uid` que falta (`tools/jev/capturas/gerar_capturas.gd.uid`).
  - Teste: `bash tools/testar_ganchos.sh` monta um repositório temporário e prova cada recusa e um commit bom.
  - Commit: `Ambiente E.1: o git recusa o commit errado`
- [x] **E.2 A bateria mais esperta** — `6e74e1f`, 2026-12-13 (pequena · Sonnet, worker, medium · worktree `bateria`)
  - Faz: `tools/checar_scripts.sh`, que confere só os `.gd` alterados ou os passados. A bateria repete uma vez o teste que falhou, marca `INSTÁVEL`, guarda a conta e falha na 3ª vez.
  - Arquivos: `tools/checar_scripts.sh` (novo), `tests/run_tests.sh`, `tests/README.md` (a seção da bateria).
  - Teste: um `.gd` com erro de propósito, num worktree descartável, é acusado. `bash tests/run_tests.sh check_theme check_home` continua ok.
  - Commit: `Ambiente E.2: conferência rápida e os testes instáveis`
- [x] **E.3 As ferramentas do coordenador** — `f2e7a43`, 2026-12-13 (pequena · Sonnet, worker, medium · worktree `ferramentas`)
  - Faz:
    - `tools/status.sh`: branch, worktrees com à frente/atrás, Godot rodando e abas do Orca;
    - `tools/marcar_subetapa.sh`: marca `[x]` com o hash;
    - `tools/plano_item.sh`: imprime só uma subetapa de um plano;
    - `tools/folha_capturas.gd`: junta capturas numa folha pequena;
    - `tools/gerar_mapa.sh` → `docs/MAPA.md`;
    - `tests/check_plan_hashes.gd`.
  - Teste: `check_plan_hashes`; cada script rodado uma vez.
  - Commit: `Ambiente E.3: as ferramentas do coordenador`

**Onda 2 (depois do merge da E.2)**
- [x] **E.9 Uma biblioteca de teste fixa** — `0cb051e`, 2026-12-13 (grande: integração · Opus, worker, high · worktree `biblioteca` · antes da E.4)
  - Por quê: em 2026-12-13 o PC do dono ficou só com o Skyrim dos 4 jogos que a bateria exige (Balatro, Stardew e Valheim saíram numa limpeza). A bateria dependia do PC de quem roda, e a retro já pedia isso (achado 3).
  - Faz: uma pasta da Steam de mentira em `tests/fixtures/` (com `.gdignore`), com os `appmanifest` dos 4 jogos e dos que os testes usam, e as capas falsas que precisarem. Só no processo de teste, o `SteamClient` lê essa pasta, por um ponto único em `autoload/platform/` (variável de ambiente ou argumento), nunca no hub de verdade. O `run_tests.sh` liga isso por padrão; `--biblioteca-real` volta ao comportamento antigo.
  - Arquivos: `autoload/platform/steam_client*.gd` (o ponto único), `tests/fixtures/steam_bateria/` (novo), `tests/run_tests.sh`, `tests/README.md` ("A biblioteca de verdade importa" muda); testes só se algum fixar coisa que a pasta falsa não tenha.
  - Teste: bateria completa sem os jogos instalados dá `TUDO OK`; `check_platform` continua ok; o hub aberto à mão continua lendo a Steam de verdade.
**Onda 3 (depois do merge da E.9)**
- [x] **E.4 A bateria isolada da configuração do dono** — `e129524`, 2026-12-13 (grande: dados salvos · Opus, worker, high · worktree `isolada` · revisão de risco: segundo Opus, só leitura)
  - Faz: cada teste roda com um `user://` temporário, semeado por `tests/config_da_bateria.cfg` (sem chave). A bateria acusa o teste que mudou a configuração. O `tests/visao_da_bateria.gd` sai, se não for mais preciso.
  - Arquivos: `tests/run_tests.sh`, `tests/config_da_bateria.cfg` (novo), os testes que dependiam do `user://` real (a E.4 lista quais).
  - Teste: bateria completa duas vezes; o hash do `config.cfg` do dono é igual antes e depois.
- [x] **E.6 O tema em toda camada de UI** — `24ac522`, 2026-12-13 (pequena · Sonnet, worker, medium · worktree `tema`; na onda 2, em paralelo com a E.9)
  - Faz: o `check_theme` procura toda `CanvasLayer` e todo `ui/*.gd`, em vez de uma lista mantida à mão. O que ele achar sem tema é corrigido.
  - Arquivos: `tests/check_theme.gd`; os `ui/*.gd` que ele acusar.

**Onda 4 (depois do merge da E.4)**
- [x] **E.5 A matriz** — `d2dabd2`, 2026-12-13 (grande · Opus, worker, medium · worktree `matriz`)
  - Faz: `bash tests/run_tests.sh --matriz` roda o grupo da montanha, das árvores, da qualidade e da 3ª pessoa nas 8 combinações (Leve/Alta × sem/com horas × 1ª/3ª pessoa), com a configuração isolada da E.4.

**Onda 5 (depois de tudo)**
- [x] **E.7 O AGENTS.md enxuto** — `1cb51b8`, 2026-12-13 (só de docs · Opus, worker, medium · worktree `agents`)
  - Faz:
    - AGENTS.md com cerca de 100 linhas, escrito pela skill `writing-for-agents`: a regra da orquestradora no topo, as invariantes de segurança e ponteiros;
    - `docs/FLUXO.md`: modelos, Orca, trilhas e cota;
    - `docs/INVARIANTES.md`: a lista do revisor, tirada da retro;
    - fora as linhas velhas (fluxo congelado, teste do Haiku, trilha grátis, Jev, Astra/Sol/Terra, "Windows 10", a conferência à mão da Godot, a permissão de download repetida);
    - as regras novas: mensagem de commit por arquivo (`git commit -F`), espera em segundo plano em vez de `sleep`, as ferramentas da E.1 a E.6;
    - os prompts de revisão partem de `docs/INVARIANTES.md`.
- [x] **E.8 Fechamento** — `52ebe5d`, 2026-12-13 (coordenadora): bateria completa, ROADMAP e `Início.md`. Bateria final: 113 testes, TUDO OK.

## Riscos
- **A Godot não respeitar `APPDATA`/`XDG_DATA_HOME`:** a E.4 começa provando isso num teste de uma linha. A reserva é `application/config/use_custom_user_dir` só no processo de teste, via `--` argumento lido por um autoload de teste.
- **O gancho recusar commit bom** (falso positivo de chave em `.import`, por exemplo): o teste dos ganchos inclui um commit normal com `.import` e `.uid`.
- **A matriz demorar demais:** ela é opcional (`--matriz`), roda antes do merge de quem mexe nesses sistemas, e não roda na bateria comum.

## Fora do escopo
- CI do GitHub rodando a bateria inteira (precisa dos 4 jogos instalados).
- A trilha grátis do OpenCode: fica registrada como parada em `docs/FLUXO.md`.

## Decisões tomadas durante a fase
- 2026-12-13: a retro das fases 1 a 21. Os achados, do mais grave para o menos:
  1. nada confere o commit (5 `.uid` esquecidos, `git add -A` 9 vezes, `opencode.json` commitado na 19.11, e-mail pessoal na Fase 9);
  2. erro de digitação só aparece na bateria;
  3. os testes enxergam o `config.cfg` do dono (19.3, 19.9, 17.2, 20.5);
  4. a revisão de risco acha sempre os mesmos 3 tipos de erro (cerca de 12 subetapas ".1");
  5. os instáveis são triados à mão (`check_look_card` 3 vezes);
  6. o AGENTS.md tem 239 linhas, metade é fluxo, e mudou cerca de 12 vezes;
  7. o gasto à toa: 14 erros de aspas, `sleep` bloqueado, capturas relidas e 130 commits "Docs:";
  8. sem um comando de estado.
- 2026-12-13: os arquivos soltos do dono saíram do `git status` por `.git/info/exclude` (local, fora do repositório).
- 2026-12-13: o dono avisou que Balatro, Stardew e Valheim saíram do PC. Em vez de reinstalar, entra a E.9 (biblioteca de teste fixa), antes da E.4. Por isso a E.4 vai para a onda 3, a E.5 para a onda 4 e a E.7 para a onda 5. Até a E.9 entrar, as falhas por falta de jogo são de ambiente: cada worker compara com a base antes de culpar a própria mudança.
- 2026-12-13 (onda 1): o `--check-only` da Godot não serve para conferir scripts do projeto (não enxerga os autoloads e dá erro falso); a E.2 usa `tools/checar_scripts.gd`, que carrega cada script e força a compilação (9 s para acusar um erro). Na junção, a coordenadora trocou os `grep` por linha do gancho por expressões do próprio bash (commit grande ficava lento no Windows) e limitou a folha de capturas também na altura (1600 x 1600).
- 2026-12-13 (onda 1): o primeiro `--import` num worktree novo (sem `.godot/`) reescreve o `project.godot` (o UID do DebugMenu e a ordem das seções). Os workers restauram o arquivo antes do commit; normalizar o `project.godot` uma vez fica para a E.9, que já mexe na bateria.
- 2026-12-13 (onda 2): a E.9 entrou com 33 jogos públicos na Steam de teste (capas de cor lisa, uma conta inventada, 609 KB). Dois testes foram corrigidos de passagem (`check_district_props` supunha um quarteirão por bairro). A reescrita do `project.godot` não se repetiu no worktree dela; a hipótese é o `addons/debug_menu/plugin.gd`, que salva o projeto ao carregar. Ela fica anotada e só volta se reaparecer. Pendências passadas à E.4: o `FriendsService` ainda usa a chave do dono durante a bateria, o `GameArt` ainda lê o `user://cache/art` dele, e a triagem (`tools/jev/triar_falhas.py`) roda de novo o teste sem a Steam de teste.
- 2026-12-13 (onda 1): a bateria completa do merge, ainda com a biblioteca real, deu 2 falhas de ambiente (`check_variants` e `check_night_life` precisam de uma cidade cheia, e o PC tinha 6 jogos). Com a E.9, elas passam.
- 2026-12-13 (onda 3): a E.4 (`e129524`) e a E.4.1 (`f4c8cc8`, as correções da revisão de risco) juntadas. A revisão (`game-hub-referencias/fase-ambiente/E.4/revisao.md`) não achou nada grave e rodou a bateria completa: o hash do `config.cfg` do dono ficou igual. Corrigidos: M1 (a sonda do `user://` roda num projeto vazio, antes de qualquer autoload ler o `config.cfg`), M2 (a triagem reconhece "mudou o `config.cfg`" como regressão), L1 e L6 (a bateria para se a pasta, a sonda ou a cópia falharem).
  - **L2, de propósito:** a pasta da bateria (`.git/game-hub-bateria-dados/`) é estável entre rodadas, e não temporária. Ela guarda os caches (shaders, capas da Steam de teste), e a bateria não fica mais lenta (920 s antes, 912 e 922 s depois). O `config.cfg` dela é recopiado antes de cada teste.
  - **Pendências que ficam:** L3 (um teste instável que também mudou o `config.cfg` deixa uma linha no registro de instáveis); L4 (a triagem de uma rodada `--biblioteca-real` roda o teste de novo com a Steam de teste); L5 (`tools/jev/provocar_falhas.py` ainda usa o `user://` do dono, mas o Jev está parado); a triagem ainda não reconhece "user:// da bateria não isolado"; o `XDG_DATA_HOME` falta provar no notebook (Linux). A bateria para sozinha se a troca não pegar.
- 2026-12-13: a E.7 (`1cb51b8`) deixou o AGENTS.md com 97 linhas. O fluxo foi para `docs/FLUXO.md` e a lista do revisor para `docs/INVARIANTES.md`. A coordenadora acrescentou que a orquestradora segue sozinha quando o dono aprovou o lote inteiro.
- 2026-12-13 (onda 4): a E.5 (`d2dabd2`) juntada. `bash tests/run_tests.sh --matriz` roda 15 testes nas 8 combinações, em cerca de 20 minutos. "Sem horas" é uma cópia da Steam de teste sem o `localconfig.vdf`. A prova: recolocar o erro da 19.3 (as árvores sempre na distância da Alta) faz as 4 colunas Leve falharem. Ficaram fora pelo tempo 9 testes que passam numa rodada comum, e a qualidade Média também ficou fora. Os testes com a `FakeLibrary` montam as próprias horas: para eles, só a qualidade e a vista variam.
- 2026-12-13 (E.8): o primeiro `--import` num worktree novo continuou reescrevendo o `project.godot` (a E.5 viu de novo). A hipótese é o `addons/debug_menu/plugin.gd`, e normalizar o arquivo fica como pendência para uma fase futura. Os workers restauram o arquivo antes do commit, como está no `docs/FLUXO.md`.
- 2026-12-13: a trilha grátis não entra nesta fase. A 19.11 reprovou o modelo, e a retro não achou uso depois.
- 2026-12-14: a fase foi para a `main` junto com a Fase 21 (PR #9), e saiu no Release 0.21.0.
