# Testes automáticos

Cada `check_<nome>.gd` é um script que a Godot roda **sem janela** (`--headless -s`). Ele monta a cidade de verdade, confere uma lista de coisas e imprime o resultado. Nenhum teste abre jogo de verdade.

## Rodar

```bash
bash tests/run_tests.sh                          # todos (alguns minutos)
bash tests/run_tests.sh check_gates check_trees  # só estes
```

Primeiro o script importa o projeto (erro de script para tudo). Depois roda cada teste e termina com `RESULTADO GERAL: TUDO OK` ou com a lista do que falhou. O script acha a Godot em `C:\Godot` (Windows) ou no `PATH`/`~/.local/bin/godot` (Linux); para outra, rode `GODOT=/caminho/godot bash tests/run_tests.sh`.

**PowerShell no Windows:** chame explicitamente o Git Bash, pois o `bash` do PATH pode ser o WSL e procurar a Godot do Linux:

```powershell
& 'C:\Program Files\Git\bin\bash.exe' tests/run_tests.sh
& 'C:\Program Files\Git\bin\bash.exe' tests/run_tests.sh check_terrain check_textures
```

**O compositor (Rust, só Linux):** na bateria inteira, depois dos testes da Godot, roda o `cargo test` de `native/compositor/` e a checagem de licenças dos crates (`tools/linux/checar_licencas.sh`). Sem Rust, fora do Linux ou antes da primeira `bash tools/linux/compilar_compositor.sh`, aparece "cargo test: pulado". O `check_compositor` passa com e sem a extensão compilada (sem ela, pula a parte que liga um compositor de verdade).

**Quando rodar:** a bateria inteira roda uma vez, no fim da fase, [no GitHub](#a-bateria-no-github), no pull request para a `main`. Antes de cada commit, rode os testes ligados ao que mudou.

**O `user://` da bateria (Fase Ambiente, E.4).** A bateria **nunca lê nem grava o `config.cfg` de quem roda**. Cada teste roda num `user://` só dela, e antes de cada teste o `config.cfg` desse `user://` volta a ser a cópia fixa `tests/config_da_bateria.cfg`:
- **a configuração fixa** é a de quem acabou de instalar o hub (o texto que o `AppConfig` escreve), sem chave e sem SteamID, com qualidade Alta, primeira pessoa e a casa padrão (tema, disposição e cores vazios). Só a seção `[ui]` foge disso: o cartão de controles e o aviso de PC fraco já vistos, como para quem volta ao hub (senão eles abririam em todo teste). Teste que precisa de outra coisa a pede (`app.set_view("third")`, `app.set_quality("leve")`...);
- **como a troca funciona:** a Godot monta o `user://` a partir de `APPDATA` (Windows) ou `XDG_DATA_HOME` (Linux). Só os processos dos testes recebem essas variáveis trocadas; a importação e o resto ficam com as de sempre. A pasta é `<git-common-dir>/game-hub-bateria-dados/` (no desktop, `C:/Projetos/game-hub/.git/game-hub-bateria-dados/`), comum a todos os worktrees, fora do repositório e estável entre rodadas. Cada pista da bateria tem a sua, com `-p1` a `-p4` no fim. Com `--biblioteca-real`, é a `game-hub-bateria-dados-real/`, para as capas e tags baixadas da rede nunca aparecerem numa rodada com a Steam de teste. Antes dos testes, a bateria pergunta à própria Godot onde ficou o `user://`, por um projeto vazio com o mesmo nome do hub e sem autoloads, criado em `<pasta>/sonda/` (nenhum código do hub roda antes da conferência). Se o `user://` não estiver dentro da pasta, ela para sem rodar nada. Se a cópia do `config.cfg` fixo falhar antes de um teste, ela também para;
- **efeito colateral:** com a variável trocada, a lista de apps do Windows não vê o Menu Iniciar do usuário (só o comum), e a do Linux não vê `~/.local/share/applications`. Os testes de apps usam pastas de exemplo, então nada muda neles;
- **amigos:** sem chave, o `FriendsService` não consulta a Steam Web API (fica em "precisa da chave"), e nenhum teste faz pedido de rede com chave;
- **o teste que muda o `config.cfg` falha:** depois de cada teste, a bateria compara o `config.cfg` com a cópia fixa. Se mudou, o teste sai como `FALHOU (mudou o config.cfg)`, mesmo que as conferências dele tenham passado. Na E.4, nenhum teste fazia isso (todos os que gravam uma opção a devolvem no fim). Por isso é falha, e não aviso: rodado à mão fora da bateria, o teste mudaria o `config.cfg` de quem roda. **Teste novo que grava uma opção guarda o `config.cfg` no começo e o devolve no fim**, como os de hoje (veja `check_settings_view`);
- **o ambiente mora num lugar só:** `tests/ambiente_da_bateria.sh` (a Godot, a Steam de teste, o `user://` e a cópia do `config.cfg`). O `run_tests.sh`, o `tools/godot_da_bateria.sh` e a triagem (`tools/jev/triar_falhas.py`) o usam.

**Rodar um teste à mão no ambiente da bateria:** `bash tools/godot_da_bateria.sh <argumentos da Godot>`. Ele entra na fila da Godot, liga a Steam de teste e o `user://` da bateria, copia o `config.cfg` fixo e roda a Godot com os argumentos (`--biblioteca-real` como primeiro argumento usa a Steam do PC). Não importa o projeto: se mudou algum recurso, rode a bateria antes.

```bash
bash tools/godot_da_bateria.sh --headless --path . -s res://tests/check_home.gd
```

Um `godot -s` rodado à mão **sem** esse script (inclusive as capturas e medidas com `tools/com_trava.sh`) continua usando o seu `user://`, com o seu `config.cfg` e a Steam do PC.

**A fila da Godot e as pistas.** Vale para todos os worktrees ao mesmo tempo, no Git Bash do Windows e no Linux. Há dois jeitos de rodar, e as travas dos dois moram em `tools/trava.sh`:
- **numa pista:** os testes da bateria e da matriz, e o `tools/godot_da_bateria.sh` com `--headless`. Cabem 6 pistas num PC de 12 threads ou mais (o desktop) e, nos outros, uma para cada 3 threads, cada uma com o seu `user://`. `GAME_HUB_PISTAS=1` volta a rodar um por um. As linhas saem na ordem em que os testes acabam;
- **sozinho:** as capturas, as medidas, a importação do projeto e tudo o que passa pelo `tools/com_trava.sh`. Uma série de testes sem janela não entra nele: ela seguraria a fila de todos. Quem quer ficar sozinho fecha o portão e espera só os testes que já começaram. A bateria continua depois.

Os poucos testes que medem o tempo do PC (a lista `SOZINHOS` do `run_tests.sh`) rodam sozinhos, no fim da bateria. Um teste que só falha com o PC cheio entra nessa lista. Quem chega com a vez ocupada avisa uma vez ("outra Godot de teste está rodando; esperando"). A trava se solta no fim, em erro, em Ctrl+C e em kill, e a de um processo que não existe mais é tomada. `bash tools/testar_pistas.sh` prova isso sem abrir a Godot.

Capturas e medidas (que são `godot -s` à mão) entram na fila assim:

```bash
bash tools/com_trava.sh "$GODOT" --path . -s tools/capturar_pontos.gd -- ...
```

O `com_trava.sh` roda qualquer comando dentro da trava e devolve o código de saída dele. Chamar o `run_tests.sh` por dentro dele funciona (não trava duas vezes).

**Conferência rápida dos scripts.** `bash tools/checar_scripts.sh` confere em segundos (sem rodar a bateria) se os `.gd` compilam, com os autoloads e os `class_name` no lugar. Sem argumentos, pega os `.gd` novos ou alterados contra o `HEAD`; `BASE=fase-N` inclui os commits desde o merge-base com essa ref; ou passe os arquivos. Imprime `ok` ou os erros com arquivo e linha, e sai com 1 se houver erro. Entra na fila da Godot como a bateria. (O `godot --check-only` não serve: não enxerga autoloads nem arquivos importados e acusa erro falso.)

**Testes instáveis.** Se um teste dá `FALHOU`, a bateria o roda de novo uma vez, no fim e sozinho. Se passar, conta como ok, mas sai como `INSTÁVEL (passou na 2ª)`, aparece na lista do fim e vira uma linha em `game-hub-instaveis.tsv` (dentro do `.git` comum, um só para todos os worktrees, fora do repositório). A conta vale desde o último commit que mudou `tests/<teste>.gd`; na **3ª** instabilidade o teste falha de vez (`instável pela 3ª vez: vira correção`). `ERRO DE SCRIPT` nunca é repetido.

**A matriz (Fase Ambiente, E.5).** A bateria comum roda numa configuração só: Alta, primeira pessoa e a Steam de teste com horas. Dois erros já passaram por isso: na 19.3, os pinheiros ignoravam a qualidade (a bateria rodava na Alta); na 19.9, o mirante perdia a plataforma com horas de jogo (os testes da montanha só rodavam sem horas). A matriz roda um **grupo** de testes em 8 combinações:

```bash
bash tests/run_tests.sh --matriz                          # o grupo padrão
bash tests/run_tests.sh --matriz check_trees check_mirror # só estes, nas 8
```

- **As combinações:** qualidade **Leve** e **Alta** × horas de jogo **sem** e **com** × vista **1ª** e **3ª** pessoa. Cada combinação parte de uma cópia fixa própria, que é a `config_da_bateria.cfg` com só a `quality` e a `view` trocadas (escrita na pasta da rodada, fora do repositório). A bateria confere o `config.cfg` contra essa cópia, como na bateria comum.
- **Sem horas e com horas:** "com horas" é a Steam de teste de sempre. "Sem horas" é uma cópia dela, fora do repositório (na pasta da rodada, `<git-common-dir>/game-hub-rodada.*/`), sem a pasta `userdata/` (onde mora o `localconfig.vdf`). Sem ele, a Steam responde "horas desconhecidas" para todo jogo, como num PC sem usuário logado; é o mesmo "sem horas" da `FakeLibrary`. A cópia é refeita a cada rodada. Os testes também recebem a variável `GAME_HUB_MATRIZ_HORAS` (`sem` ou `com`), para um teste que monte a própria biblioteca poder seguir a combinação.
- **O grupo padrão** fica no `GRUPO_MATRIZ` do `run_tests.sh`, com o motivo de cada teste: a montanha, o mirante e a trilha; as árvores e o bioma; a qualidade gráfica e a chuva; a 3ª pessoa; a casa e o espelho. Teste novo de um desses sistemas entra lá.
- **Pular uma combinação:** quando ela daria a mesma rodada de outra (o teste força as próprias horas, por exemplo), o `motivo_para_pular` do `run_tests.sh` diz por quê, e a tabela mostra `-`. Hoje, o `check_mountain_trail` e o `check_lookout` pulam o "com horas" (o par `_horas` deles cobre), e os pares `_horas` pulam o "sem horas".
- **A saída:** cada rodada, depois uma tabela teste × combinação (`ok`, `FALHOU`, `INSTÁVEL` ou `-`), as falhas com as linhas do teste, o tempo e o `RESULTADO GERAL`. A coluna `Ls3` é Leve, sem horas, 3ª pessoa. Os instáveis seguem a regra de cima, com a combinação junto do nome.
- **Quando rodar:** ela **não** entra na bateria comum (o grupo padrão leva uns 20 minutos no desktop). Roda antes do merge de quem mexe em qualidade, horas, vista, montanha, casa ou espelho.

## A bateria no GitHub

A bateria inteira roda também no GitHub Actions, de graça e sem ocupar o PC: [`bateria.yml`](../.github/workflows/bateria.yml), aba **Actions → Bateria**. Uma máquina importa o projeto uma vez; 8 máquinas Windows rodam um pedaço cada, ao mesmo tempo; e o job **resultado** junta tudo.

**Rodar:**
- **Pull request para a `main`:** roda sozinha. A matriz entra junto quando a mudança mexe nos mundos (`worlds/`), em qualidade, horas, vista, casa ou espelho (a lista de pastas está no job `importar`).
- **À mão** (depois que o `bateria.yml` estiver na `main`): botão **Run workflow** na aba Actions, ou `gh workflow run bateria.yml --ref fase-N -f matriz=true`.
- **Push na branch `ci-bateria`:** para mexer na própria bateria. Com `[matriz]` na mensagem do último commit, a matriz entra junto.

Uma rodada nova na mesma branch cancela a velha.

**Ler:** só o job **resultado** vale como prova. O resumo dele começa por `RESULTADO GERAL: TUDO OK`, ou por quantos testes têm problema, e traz a tabela com teste, resultado e segundos, com os problemas em cima. Ele não acredita nos pedaços: confere que cada `tests/check_*.gd` da branch tem um resultado, e só um (`tests/juntar_pedacos.sh`). Teste que sumiu, pedaço que caiu ou job cancelado é falha.

- `INSTÁVEL (passou na 2ª)`: a mesma regra do PC, mas sem a conta da 3ª vez, porque o registro não passa de uma rodada para a outra.
- `só no PC`: o teste se pulou inteiro lá. Só o `check_exported_build` pode (ele abre o `.pck` do Release); qualquer outro é falha.

**Um teste caiu lá:** baixe a saída inteira dele, que fica 14 dias guardada: `gh run download <id da rodada> -D <pasta>`, e procure `saidas/<teste>.txt` (a primeira tentativa é a `.primeira.txt`). As máquinas de lá são mais lentas, usam o relógio UTC e não têm placa de vídeo: teste que só cai lá costuma depender da hora, da velocidade ou de algo deste PC. Conserte essa dependência, sem afrouxar a conferência.

**O que ela não prova:** janela, placa de vídeo e desempenho continuam sendo conferidos no PC.

**A divisão** sai de `tests/tempos.txt` (teste e segundos; quem não está lá vale 30 s), com `bash tests/run_tests.sh --pedaco 3/8`. Se um pedaço demorar muito mais que os outros, troque o arquivo pelo `tempos.txt` da rodada (`gh run download <id> -n tempos`). O tempo máximo de cada teste é 240 s no PC e 600 s lá (`GAME_HUB_LIMITE_TESTE`).

## Escrever um teste novo

Um teste por recurso: `tests/check_<recurso>.gd`, que o `run_tests.sh` encontra sozinho.

```gdscript
extends SceneTree
## Teste de <recurso> (Fase N.x).

var failures := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = false  # sem janela: tela preta, jogador na praça e montagem direta
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	await process_frame

	var launcher := root.get_node("GameLauncher")  # autoloads: sempre assim
	_check("descrição do que deve ser verdade", 1 + 1 == 2)

	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
```

**O contrato com o `run_tests.sh`:** cada conferência imprime `[ok]` ou `[FALHOU]`, e a última linha é `RESULTADO: TUDO OK` (ou `N FALHA(S)`). Sem essa linha, o teste conta como falha.

## Armadilhas conhecidas
- **Autoloads** se acessam com `root.get_node("Nome")`. Escrever `GameLauncher.algo` direto num script `-s` não compila.
- **Classes que usam autoloads** (ex.: `CityBuilding`) não podem aparecer como tipo no teste. Use `Node` ou acesse pelos métodos do objeto.
- **Espere a cidade:** use `while not city.is_city_ready()`. Um número fixo de frames dá resultado diferente em cada máquina.
- **Nada de Steam ou internet de verdade no que importa.** O launcher aceita uma Steam falsa (`state_reader` e `url_opener`). Se algo do mundo real puder estar em andamento (ex.: a consulta de amigos com a chave do usuário), espere terminar antes de testar.
- **Arquivos do usuário:** se o teste mexe em `user://config.cfg` ou no cache, guarde uma cópia no começo e devolva no fim (veja `check_pause_menu.gd`).
- **Amigos de verdade:** com uma chave salva no `config.cfg`, o hub consulta a Steam ao abrir e de 60 em 60 s, e os amigos online de verdade aparecem na praça (no caminho de quem anda) e trocam os amigos falsos de um teste. Teste que põe amigos falsos ou anda pela praça chama `load("res://tests/quiet_friends.gd").install(root)` logo no começo: a consulta para e a cidade fica sem amigos (nada é gravado). Esperas pela rede contam **tempo** (`Time.get_ticks_msec()`), e não quadros: sem janela, a Godot roda centenas de quadros por segundo.
- **Controle (Fase 12):** `check_gamepad` e `check_input_device` simulam o controle com eventos falsos. Para o jogo ler (`Input.is_action_pressed`, andar, olhar), use `Input.parse_input_event` com `InputEventJoypadMotion`/`InputEventJoypadButton`. Para um painel (`_input`), use `root.push_input`. O `InputDevice` só vê o evento pelo sinal `window_input`, que sai de `Input.parse_input_event`, e não de `push_input`. Para teclas, `root.push_input(InputEventKey)` (veja `check_menu_keyboard`). Sem janela, o modo do mouse não muda.
- **Classes que usam autoload** (como `KeyHint`) não podem ser citadas pelo nome num teste: carregue com `load("res://ui/key_hint.gd")`.
- **Tema:** `check_theme` confere que as telas não têm cor, fonte, tamanho ou caixa soltos (só o tema; a cor que vem de dado passa por `HubTheme.tint`). Tela nova entra na lista dele.
- **Casa (Fase 13):** `check_home_profile` confere o catálogo e o loft, a luz do loft (Fase 17.2: os cones dos pendentes, quem faz sombra e o SSIL só na Alta) e varre o código atrás de ids de tema fora de `profiles/`. O "retrato" fixo da casa (`casa_atual.json`) saiu na 17.2: ele impediria toda mudança de propósito na casa. **Todo teste que monta a casa começa pondo tema, disposição e cores no padrão** (`set_home_theme("")` etc.) e devolve o `config.cfg` no fim: o do dono pode ter outra escolha. Os nomes de nó repetidos viram `@Classe@N`; ache peças por `meta`, não por nome. `check_perf_tool` roda `tools/medir_desempenho.gd` sem janela só para conferir o formato das linhas `MEDIDA*`.
- **Nunca** use uma chave ou um ID real. Use valores falsos, como `76561190000000001`.
- **A prova com janela da troca de casa (Fase 24.1):** `bash tools/provar_troca_de_casa.sh` abre a cidade com janela, começa em casa, sai andando, vai à praça e troca o tema 4 vezes, sempre às 22h do hub (as luzes da praça só acendem no escuro, e com elas apagadas o defeito não aparece). O script `.sh` julga: falha com "did not unpair" no log, com saída diferente de 0, sem a linha `FIM SEM CAIR` ou sem luz da praça acesa. Rode no desktop antes de cada merge que mexe em corpo, luz ou camada: a bateria (sem janela) não vê esse defeito. O `check_avatar` confere que ninguém escreve `layers` direto (só o `_swap` do `AvatarBody`), e o `check_home_models`, que nada da casa usa `free()` na hora.

- **Capturas de tela** precisam de janela (sem `--headless`). Elas ficam fora deste diretório e fora do repositório, porque mostram capas de jogos.
- **A Steam da bateria é de mentira (Fase Ambiente, E.9).** O `run_tests.sh` exporta `GAME_HUB_STEAM_ROOT` apontando para `tests/fixtures/steam_bateria/`, e o `SteamClient` (só ele lê a variável) responde com essa pasta no lugar da Steam do PC, em qualquer sistema. Por isso a bateria dá o mesmo resultado em qualquer PC, com ou sem jogos instalados, e no CI.
  - **O que tem lá:** 33 jogos de verdade (nome e App ID públicos), de 2 a 5 por bairro, para a cidade ter ruas, postes e prédios variados (o `check_variants` e o `check_night_life` precisam de uma cidade cheia). Entre eles, os 4 de antes: Balatro (2379780, Cartas), Skyrim (489830, RPG), Valheim (892970, Sobrevivência) e Stardew Valley (413150, Simulação); a lista inteira está na tabela de `tools/gerar_steam_bateria.gd`. Mais uma ferramenta da Steam (228980, fica fora da lista) e o Portal 2 (620) baixando (não instalado). Os jogos têm horas (de uma conta de mentira, sem nenhum SteamID de verdade; alguns com zero), capa, hero e logo de cor lisa e as tags da loja (`loja.json`).
  - **A conta inventada (Fase 26.2):** `appcache/packageinfo.vdf` e `appcache/appinfo.vdf`, no formato binário da Steam, com jogos que estão na conta e não no disco. O gerador (`tools/gerar_steam_bateria.gd`) escreve os dois. A `FakeLibrary` troca só o disco: a conta continua a da Steam de teste. `tests/fixtures/download_da_steam.json` é a linha do tempo de um download (tempos reais, jogo e tamanhos inventados), que o `check_install_watch` repete.
  - **Sem rede:** com a variável, o `GameArt` começa com os downloads desligados e o `StoreInfo` lê as tags do `loja.json`, não salva no `user://cache` e não chama a loja (um teste que troca o `api_url`, como o `check_first_run`, ainda faz o pedido dele). A Steam de teste está sempre aberta e sem jogo rodando; quem abre jogo troca o `state_reader` do `GameLauncher`, como antes.
  - **Mudar a fixture:** edite a tabela de `tools/gerar_steam_bateria.gd` e rode `godot --headless --path . -s tools/gerar_steam_bateria.gd`. Teste que precisa de um jogo novo ganha o jogo lá, e não no PC. Cuidado com os que os testes usam como **não** instalados (o CS2, 730, no `check_phase5`) e com nomes que disputam uma busca (o "bal" do `check_search`). **Teste novo:** prefira achar o prédio pela categoria (`GameCategories.get_category_id`) a fixar um app id. `check_test_library` confere a pasta, o hub sem ela e uma pasta vazia.
  - **`--biblioteca-real`** (sempre o primeiro argumento: `bash tests/run_tests.sh --biblioteca-real check_gates check_home`) volta ao jeito antigo: a Steam deste PC, com as capas e as tags baixadas da rede. Use para conferir uma mudança no próprio `SteamLibrary`, no `GameArt`, no `StoreInfo` ou nos backends de plataforma contra uma Steam de verdade. Aí os testes que procuram prédios pedem os 4 jogos de antes instalados: **Balatro, Skyrim, Valheim e Stardew Valley**. Um `godot -s` rodado à mão, fora da bateria, também usa a Steam do PC.
- **Depois de um `SCRIPT ERROR`**, o teste não chega ao `quit()` e fica parado até o `timeout` (240 s). Uma bateria com muitas falhas demora.
- **Testes de plataforma** (`check_platform`, `check_steam_linux`, `check_window_host`) usam pastas e comandos falsos em `tests/fixtures/` (com `.gdignore`, para a Godot não importar nada dali), então rodam igual no Windows e no Linux.
- **`check_steam_windows`** só roda no Windows (nos outros sistemas, "pulado"): usa o `reg.exe` e o `tasklist` de verdade, mas numa chave de mentira (`HKCU\Software\GameHubTest`) que ele cria e apaga. Não toca na chave real da Steam.
- **`check_weather`** (Fase 7.6) confere a garoa: só o Terror, só à noite e dentro do bairro, e a quantidade por qualidade. **`check_portal_shell`** confere o prédio e o arco como cascas de portal.
- **Biblioteca falsa (Fase 8):** `tests/fake_library.gd` monta N jogos falsos só na memória (com capas reais da cache da Steam, sem rede) e desliga os downloads do `GameArt`. `check_scale`, `check_city_map`, `check_minimap` e `check_metro` a usam. Instale-a **antes** de criar a cidade e use `root.get_node("...")` para os autoloads (o script de teste não os enxerga direto). Se o teste **abre** um jogo falso, troque também o `launcher.install_checker` (os falsos não têm `appmanifest` no disco; veja `check_shelf`).
- **`play_intro` (Fase 9):** ligado (padrão com janela), o jogador nasce em casa e a cidade monta por orçamento de tempo; desligado, tudo fica como antes da Fase 9 (jogador na praça). Quase todos os testes desligam; só o `check_home_start` liga. Os testes da casa (`check_home`, `check_shelf`, `check_friends_wall`, `check_screen_3d`, `check_home_overlays`, `check_settings_view`) levam o jogador para dentro com `player.teleport_to(home.get_spawn_transform())` e `player.set_indoors(true)`.
- **A visão do jogador (Fase 20.5):** o jogador nasce na visão gravada no `config.cfg` (`[controls] view`). Na bateria, ela é sempre a primeira pessoa (a da configuração fixa; o `tests/visao_da_bateria.gd`, que guardava e devolvia a do usuário, saiu na E.4). Teste que precisa da terceira pessoa a pede (`app.set_view("third")`) e devolve o `config.cfg` no fim. Um `godot -s` rodado à mão, fora da bateria e do `tools/godot_da_bateria.sh`, usa a visão do usuário.
- **Desempenho:** nenhum teste mede FPS. `tools/medir_desempenho.gd -- <jogos> <qualidade> <hora>` roda **com janela** e imprime uma linha `MEDIDA` (a caminhada) e uma `MEDIDA_CASA` (girando dentro de casa). O notebook só serve para comparar antes e depois; a régua absoluta é o desktop.
- **Painéis (menu, busca, mapa, metrô):** só um abre de cada vez, pelo `player.is_overlay_open()`. Um teste que corre por um vão entre prédios pode cair numa estação de metrô.
- **Fase 10:** `check_textures` lê os `.import` das texturas (VRAM + mipmaps; sem janela, `has_mipmaps()` responde sempre `false`, então o número de mipmaps vem do cabeçalho do `.ctex`). `check_graphics_quality` aplica as três qualidades e confere MSAA, SMAA/FXAA, escala do 3D e sombra do sol, e devolve a qualidade do usuário. `check_first_time` (cartão de controles da primeira vez) e `check_home_start` mexem no `config.cfg` e o devolvem no fim.
- **Fase 11:** `check_transitions` (curvas: a cortina, o cartão e a vinheta não são lineares), `check_camera_feel` (balanço, pouso, FOV, opção que desliga, sensibilidade; guarda e devolve o `config.cfg`), `check_landmarks` (torre do relógio e marcos por bairro), `check_footsteps` (superfície do chão, canal "Passos" e eco) e `check_district_title` (título do bairro). Em testes `-s`, uma classe nova com `class_name` só é vista depois de `godot --headless --import`, e quem usa autoload não pode ser tipada no teste (crie com `load(...).new()`).
- **UI que escala (Fase 10.3):** com o stretch `canvas_items`, as coordenadas da UI (as do `unproject_position`) não são os pixels da janela. Um clique de mentira em pixel da janela se converte com `root.get_final_transform() * posição` (veja `check_screen_3d`).
- **`check_profiles`** (Fase 7) compara os perfis e o `GameCategories` com o retrato do comportamento de antes (`tests/fixtures/profiles_atuais.json`). O JSON devolve números como decimais: compare tags e ids convertendo para `int`.
- **Fase 15.1:** `check_profiles` também carrega os biomas, confere assets, IDs e herança dos ajudantes, mantendo todos os bairros sem bioma. `check_terrain` aplica o `TerrainSpec` salvo e uma cópia com valores diferentes dos padrões; nenhum teste modifica o perfil compartilhado.
- **Fase 15.2:** `check_planta` compara 6, 40 e 200 jogos com `fixtures/planta_atual.json`, capturado antes da refatoração em planos por bairro. Usa `FakeLibrary.install(root, count, false, true)` para IDs inventados fixos, independentes da cache Steam. `planta_snapshot.gd` captura posições, bairros, estações e variantes; `tools/retrato_planta.gd` recusa sobrescrever o retrato histórico. Não regenere o JSON para acomodar regressões.
- **Horas na biblioteca falsa (Fase 19.9):** desde que as horas mudam a planta (o bairro cresce com as horas), `FakeLibrary.install(root, n)` deixa as horas **desconhecidas** (a Steam responde -1), e não lê mais o `localconfig.vdf` de verdade: as horas reais dos App IDs da cache mudariam a cidade de um PC para outro. `install(root, n, true)` dá horas falsas desiguais por bairro (`HOUR_WEIGHTS`: RPG no nível 3, Ação no 2, Aventura no 1, o resto no 0); `set_playtimes` dá casos exatos. As ferramentas `capturar_pontos.gd` e `medir_desempenho.gd` ganharam o argumento `horas` (`-` ou `falsas`).
- **Build exportado (Fase 18.2):** `check_exported_build` **pula** sem `build/windows/GameHub.pck`. Com o build (de `bash tools/empacotar_windows.sh`), abre outra Godot com `--main-pack` e o próprio script, monta a cidade a partir do pck e confere que `tests/`, `tools/`, `docs/` e as sobras da raiz ficaram de fora. Falha também se a versão do pck não for a do `project.godot` (build velho: refaça). **Armadilha:** com `--main-pack`, o `FileAccess` procura no disco o que não acha no pck; para saber o que está *dentro* do pck, use o `DirAccess`. O `GameHub.exe` de release ignora `-s`: medir o desempenho do conteúdo exportado é com a Godot e `--main-pack`.
- **Primeira abertura (Fase 18.3):** `check_first_run` faz o "PC limpo" sem mexer na pasta de dados: esvazia o cache da loja só na memória e troca o `StoreInfo.api_url` por `127.0.0.1:9` (o "sem internet"), e guarda e devolve o `config.cfg` e o `store_info.json`. **Armadilhas:** neste Windows, a conexão a `127.0.0.1:9` não é recusada na hora: ela espera o tempo-limite (10 s na loja e 15 s nas capas), e o teste demora uns 30 s por isso. Com `play_intro = true`, a cidade sem jogos fica pronta antes de a abertura sumir: os avisos ficam na fila até o HUD aparecer, então espere o `hud.visible` antes de ler `get_messages()`. Não cite a classe `Hud` no teste (ela compila antes dos autoloads, e dá "Identifier not found: InputDevice"): chame as funções estáticas pela instância. O teste do `.exe` com a pasta de dados vazia de verdade é à mão, com `tools/pc_limpo.ps1` (guardar → abrir → devolver).
- **GitHub Actions** (`.github/workflows/testes.yml`): a cada push em `fase-*` e em cada Pull Request, roda os testes de plataforma num Windows e num Linux do GitHub. A bateria completa é outro arquivo, o `bateria.yml` ([A bateria no GitHub](#a-bateria-no-github)).
