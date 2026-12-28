# Game Hub — instruções para agentes

Um launcher em forma de mundo 3D em primeira pessoa, inspirado no PlayStation Home. Cada jogo da Steam é um prédio, e os prédios formam bairros por categoria. Entrar na porta abre o jogo, e o hub volta na mesma porta quando ele fecha. Os amigos aparecem em pessoa na porta do jogo que estão jogando.
**Norte:** um launcher e um lugar para encontrar os amigos. O hub já é rápido; **o que falta é o "uau"**, e o dono quer ver mudança visível com frequência. A biblioteca decide o mundo, e **sistemas e cenário ficam separados**.

**Sessão orquestradora.** No Orca, a sessão do coordenador planeja e **dispara os workers ela mesma** pelo CLI `orca`, inclusive as subetapas grandes do Opus: a "sessão nova" é o worker. **Com a variável `ORCA_CLI_COMMAND` preenchida, todo trabalho delegado vai para um worker, também onde o hábito seria um subagente,** com o modelo e o esforço da tabela do [docs/FLUXO.md](docs/FLUXO.md). Ela termina cada entrega dizendo qual é a próxima subetapa e espera o "pode disparar" do dono, a menos que ele já tenha aprovado o lote inteiro; com o ok, dispara, nomeia a aba e acompanha até o merge.

## Onde ler, e quando
- **Para planejar ou retomar uma fase:** [docs/plans/README.md](docs/plans/README.md) e o `docs/plans/fase-N.md`. Um item só: `bash tools/plano_item.sh <id>`.
- **Para iniciar uma fase** (ou quando o dono disser "iniciar a fase N"): o roteiro e os dois textos, a abertura e o `/goal`, em [docs/plans/README.md](docs/plans/README.md#como-uma-fase-começa).
- **Para disparar workers**, escolher modelo e esforço, usar a fila da Godot, revisar risco ou trazer asset, addon ou modelo 3D: [docs/FLUXO.md](docs/FLUXO.md).
- **Ao implementar uma subetapa grande ou revisar risco:** [docs/INVARIANTES.md](docs/INVARIANTES.md).
- **Para achar um script:** [docs/MAPA.md](docs/MAPA.md), uma linha por `.gd`. Ao criar ou renomear scripts, refaça com `bash tools/gerar_mapa.sh`.
- **Ao mexer em Steam, Windows ou Linux:** [docs/PLATAFORMA.md](docs/PLATAFORMA.md).
- **Ao escrever ou rodar teste:** [tests/README.md](tests/README.md).
- **Para saber o que está feito, o que vem e o que está parado:** [docs/ROADMAP.md](docs/ROADMAP.md). Nada do "Horizonte" nem de "Parados" vira código sem virar fase antes.

## O dono
- Tem conhecimento **básico** de programação. Explique as decisões em português simples e comente o código em português.
- Testa no editor da Godot, no Windows (desktop) e no Linux (notebook com Omarchy). Ele lê mais do que testa: o resumo começa pelo que ele vai ver e termina com um **checklist de teste manual** curto (o que abrir, o que apertar, o que deve acontecer).
- O que precisar ser feito à mão no editor ganha o passo a passo.

## Stack e desempenho
- **Godot 4.7.2** padrão (não .NET): `C:\Godot\Godot_v4.7.2-stable_win64_console.exe` no Windows e `~/.local/bin/godot` no Linux. **GDScript com tipagem estática** (`var x: int`), Forward+, física Jolt.
- **Windows 11** no desktop (Ryzen 5 5600, RTX 4070) e **Linux** (Omarchy: Hyprland, Wayland) no notebook fraco, na qualidade Leve.
- **A meta de desempenho é o desktop, na Alta.** No notebook, uma medida só compara o mesmo código antes e depois; sem o desktop à mão, a meta fica pendente para a trilha do desktop.

## As pastas de cima
```
autoload/     sistemas globais (Steam, jogos, amigos, config); platform/ é o único lugar com código de SO
components/   peças reutilizáveis em qualquer mundo (portal do jogo, amigo, avatar, telas 3D)
worlds/       os mundos: city/ (cidade, bairros, metrô) e home/ (a casa)
profiles/     os dados dos mundos em .tres (bairros, casa, avatar, biomas)
player/ ui/   o jogador (1ª e 3ª pessoa) e a interface, com o tema único (ui/hub_theme.gd)
tests/ tools/ a bateria; as ferramentas rodadas à mão (blender/, jev/, linux/)
native/       o compositor em Rust (só Linux; só autoload/platform/app_compositor.gd usa)
docs/         o cofre do Obsidian do dono; ideia em docs/ideias/ só vira trabalho quando entra na ROADMAP
painel/       o painel do cofre (React, Docker), fora do hub; a skill de design dele abre numa sessão dentro de painel/
```

## Regras de arquitetura
1. **Sistemas não conhecem mundos:** `autoload/` conversa com os mundos só por sinais e grupos (`game_portal`, `route_guide`, `city_night`).
2. **Mundos só posicionam e decoram portais;** a lógica da Steam mora nos sistemas.
3. **`GamePortal` é genérico:** serve à porta de um prédio, a um arco de pedra ou a um boxe de corrida.
4. **Dados de mundo moram em perfis** (`profiles/`): cor, som, enfeite, clima e arquitetura de um bairro são dados lidos pelo código, e não um `match` por categoria.
5. **Código de sistema operacional só em `autoload/platform/`** (o `check_platform` confere).
6. **Nós criados por código;** o `.tscn` é só casca simples, e a lógica fica no `.gd`.
7. **`.tres` é só dado,** com um `Resource` tipado (`class_name`) por trás; o código lê e não escreve nele. Gere `.tres` e `.tscn` pelo editor ou por um script em `tools/`, e preserve os `uid://`.

## Segurança e privacidade
O gancho `.githooks/pre-commit` recusa sozinho: autor fora do e-mail noreply, `config.cfg`/`opencode.json`/`.env`, algo com cara de chave da Steam ou de SteamID64 numa linha nova, imagem nova fora de `assets/`, `addons/`, `painel/public/` e `tests/fixtures/`, arquivo novo solto na raiz e `.gd` sem o `.uid`. Ele é instalado uma vez por clone: `bash tools/instalar_ganchos.sh`. O que a máquina não confere:
- A chave da Steam Web API mora só em `user://config.cfg`. O dono a digita no hub; ela fica fora do chat, de log, aviso, teste, doc e mensagem de commit.
- Antes do commit, leia o `git status` e o diff, e adicione só os arquivos da subetapa, pelo nome (`git add <arquivo>`).
- Capturas (mostram capas de jogos) ficam na pasta temporária da sessão: o repositório é público.
- Push e merge na `main` só quando o dono pedir; commits locais em branch são livres.
- As invariantes do produto (microfone, dado de rede, nada pessoal, a chave no código) estão em [docs/INVARIANTES.md](docs/INVARIANTES.md).

## Assets e addons
- Assets só **CC0**; addons e crates só com licença permissiva (MIT, Apache-2.0, BSD, zlib). O `LICENSE` vai na pasta e o crédito no README.
- **Antes de baixar** qualquer coisa (asset, addon, crate, modelo), peça permissão ao dono dizendo o nome, a origem, a versão e o tamanho.
- O Blender, as regras dos modelos 3D e as exceções de licença estão no [docs/FLUXO.md](docs/FLUXO.md#assets-addons-e-modelos).

## Fluxo de uma fase
1. **Plano primeiro**, no modo plano e pelo roteiro ["Como uma fase começa"](docs/plans/README.md#como-uma-fase-começa), aprovado pelo dono e registrado em `docs/plans/fase-N.md`. Uma branch por fase (`fase-N`), subetapas numeradas, um commit por subetapa, e o dono aprova uma a uma.
2. **O tamanho decide a cerimônia.** **Grande** (geometria, shader, compositor, dado salvo como `config.cfg`/`.tres`/cache, contrato entre sistemas, integração difícil): os testes de tudo o que a mudança alcança, captura se for visual e revisão de risco se for de risco. **Pequena:** só os testes do que mudou e uma captura se algo visível mudou. **Só de docs:** sem bateria.
3. **Volte ao modo plano** diante de uma decisão de arquitetura que o plano não previa, ou do mesmo erro duas vezes seguidas.
4. **Ao fim de cada subetapa:** `bash tools/marcar_subetapa.sh docs/plans/fase-N.md <id>` e as mudanças em `docs/ROADMAP.md` e `docs/Início.md`, no mesmo commit ou num "Docs:" logo depois. Ideia nova vai para `docs/ideias/`.
5. **Ao fim da fase:** README e ROADMAP atualizados; o merge na `main` espera o dono pedir (a frase do merge no `/goal` dele já é o pedido). A entrega traz o texto de abertura da próxima fase, preenchido.

## Testes
- **Bateria completa:** roda **no GitHub**, sozinha, no pull request para a `main`, em uns 10 minutos. Vale o job **resultado**, com `RESULTADO GERAL: TUDO OK`; a `--matriz` entra junto quando a mudança pede ([tests/README.md](tests/README.md#a-bateria-no-github)). **Uma vez, no fim da fase**, e de novo só se o código mudar.
- **No PC, no meio da fase** (subetapa grande, pequena e ao juntar trilhas): `bash tests/run_tests.sh check_<a> check_<b>`, com os testes do que mudou. Sem argumentos, ele roda a bateria inteira aqui, para quando o GitHub estiver fora do ar. No PowerShell, chame `& 'C:\Program Files\Git\bin\bash.exe'`: o `bash` do PATH pode ser o WSL.
- A bateria já usa uma Steam de teste (E.9) e um `user://` só dela (E.4). O `--biblioteca-real` serve para quando a mudança mexe na própria leitura da Steam.
- Recurso novo ganha um `tests/check_<nome>.gd`.
- Bateria com falha: a triagem `python tools/jev/triar_falhas.py <saída>` (skill `triagem-falhas`) roda de novo só o que falhou e diz a causa. É opcional, só código, e o log inteiro continua sendo lido.

## Hábitos de trabalho
- **Mensagem de commit:** escreva num arquivo fora do repositório com a ferramenta Write e rode `git commit -F <arquivo>`. Todo texto com `\` ou aspas vai pelo Write/Edit.
- **Comando longo** (bateria, captura, medida) roda em segundo plano, e você espera o aviso de fim.
- **Captura, medida e qualquer `godot -s` à mão** entram na fila da Godot: `bash tools/com_trava.sh <comando...>`.
- **Para ver capturas,** junte numa folha com `tools/folha_capturas.gd` e leia a folha uma vez.
- **Para o estado de tudo** (branch, worktrees, Godot, abas do Orca): `bash tools/status.sh`.
- **Antes da bateria,** `bash tools/checar_scripts.sh` confere a digitação dos `.gd` em segundos.
- **Para rodar um teste à mão no ambiente da bateria:** `bash tools/godot_da_bateria.sh`.
- **Antes de imitar algo que o hub já faz,** abra o arquivo do hub e copie o critério. "Não toca X" se afirma com prova de execução.
- **Achado de revisão se corrige tirando código** quando der, em vez de pôr maquinaria nova.
- **Ferramenta com API ou modo sem janela,** você mesmo roda.
- **Ferramenta de IA nova serve aos agentes no desenvolvimento;** o hub fica determinístico, offline e leve.
- **Antes de basear uma fase num projeto aberto,** conte os commits de código por ano (a data de push engana).

## Definição de pronto
1. Os testes do que mudou passaram (a bateria completa fica para antes do merge na `main`), e recurso novo tem o seu `check_<nome>.gd`.
2. As regras de arquitetura continuam valendo.
3. A mudança visual foi conferida por captura, fora do repositório.
4. O dono recebeu o resumo (começando pelo que ele vai ver) e o checklist de teste manual.
5. O commit passou pelo gancho, e o `[x]` com o hash está no plano.
6. O cofre foi atualizado (plano, ROADMAP, Início); se o código de `painel/` mudou, o painel foi reconstruído.
7. A entrega diz qual é a próxima subetapa.
8. No fim da fase: README e ROADMAP atualizados.
