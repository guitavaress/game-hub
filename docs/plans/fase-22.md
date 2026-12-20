# Fase 22: Luz de cinema

**Status:** feita em 2026-12-19. O dono testou o checklist ("funcionou tudo perfeito") e aprovou sem ajuste. Entrou na `main` pelo PR #11, com o Release 0.22.0.
**Branch:** `fase-22`, criada da `main` depois do Release 0.21.0.

## Para o dono (até 10 linhas)
- **O que você vai ver quando a fase acabar:** na Alta e na Média, a cidade ganha a luz do "combo2" do mock. À noite os néons e os postes ganham halo largo, que começa já no pôr do sol. De dia a neve não estoura e o céu fica mais azul. As cores ficam com tom de filme. A tela ganha vinheta, grão e franja leves (desligáveis em Vídeo → "Efeito de câmera").
- **A exposição se acerta sozinha:** de dia a neve não estoura e à noite a cidade fica mais clara; ao abrir o hub ou voltar de um jogo, não pisca. O "olho se acostumando" ao sair de casa vem com a casa dentro da cidade (Fase 23).
- **O que não muda:** a casa mantém a luz dela (só o acabamento vale lá dentro), e a Leve (o notebook) fica idêntica a hoje.
- **Ordem:** duas trilhas em paralelo. A trilha A cuida da luz da cidade: glow → exposição → LUT. A trilha B cuida do acabamento de câmera e da opção no menu. Por último vêm o ajuste fino, a medida e a sua rodada final de folhas.
- **Agora:** a fase está feita, na `main`, com o Release 0.22.0.
- **Decisões que esperam você:** nenhuma.

## Contexto
É a ideia [luz de cinema](../ideias/luz-de-cinema.md), que virou fase em 2026-12-19. Em 2026-12-15 o dono viu um jogo na Godot 4.7.2 com luz de cinema e perguntou como chegar lá. Um mock descartável (fora do repositório, estendendo `tools/capturar_pontos.gd`) testou cerca de 15 efeitos da Godot comum em 3 levas, com a pesquisa de 3 workers. O vencedor ("combo2", escolhido pelo dono) custou +0,17 ms de GPU no quadro da foto (4070, Alta). Esta fase leva o combo2 para o hub respeitando as regras: dados nos perfis, a Leve igual, os dois céus, a casa e o clima.

**O spec** (o que tem de ser verdade quando a fase acabar, com histórias de usuário e a costura de teste): [fase-22-spec.md](fase-22-spec.md).

**Referências do mock (fora do repositório):** `C:\Projetos\game-hub-referencias\fase-22\mock\`.
- `folha_final_{13h,17h30,22h}.png`: "antes | combo | combo2" em praça, sol, pórtico e mirante.
- `capturas/`: as fotos soltas, `antes_*`, `combo_*` (o combo1) e `combo2_*`.
- `mock_uau.gd.txt`: o script do mock, com os valores e a fórmula do LUT.
- `gpu_*.txt`: o tempo de GPU de cada variante.

**Valores de partida** (são o ponto de partida; o ajuste vem pelas capturas):
- **Glow largo à noite:** força 1,0 → 1,25; nível 4 (índice 3) 0,1 → 1,0; nível 6 (índice 5) 0 → 0,8; bloom 0 → 0,05. Blend Screen e limiar HDR 1,0, como hoje.
- **Exposição automática:** `CameraAttributesPractical`, escala 0,25 de dia, sensibilidade de 50 a 400, velocidade 2,0. No combo2 a noite descia a 0,08 e freou o halo; no combo1, que ficou "sem freio" em 0,25, o halo foi melhor.
- **LUT 33³:** curva em S `lerp(v, smoothstep(0, 1, v), 0,35)`, sombra fria e luz quente, com s = (1 − luz)² e a = luz²:
  - r × (1 − 0,06 s + 0,05 a);
  - g × (1 − 0,01 s + 0,01 a);
  - b × (1 + 0,08 s − 0,07 a).
- **Acabamento:**
  - vinheta: 0,35 × `smoothstep(0,35, 0,95, length(d × vec2(1, 0,7)) × 1,6)`;
  - grão animado: 0,03;
  - franja de cor: 0,003.
- **Debanding:** ligado.

## Pronto quando
- **Capturas:** na Alta e na Média, nos dois céus (fotos e Sky3D), as fotos das 13h, 17h30 e 22h ficam:
  - de dia, iguais ou melhores que o combo2;
  - às 17h30, com a contraluz dourada;
  - às 22h, com o halo igual ou melhor que o do combo1.
- **Chuva:** fica boa, sem regra nova por tempo.
- **Leve:** fica idêntica a hoje, e um teste prova isso (Environment, viewport e câmera iguais aos de antes da fase).
- **Casa:** tem a mesma luz de hoje, com o acabamento de câmera. O retrato da janela sai bem exposto, e o espelho fica igual.
- **"Efeito de câmera":** funciona, é salvo no `config.cfg` e aparece apagado na Leve.
- **Medida:** o `medir_desempenho` rodado no desktop (Alta, 200 jogos, 22h), na `main` e na `fase-22`, com o número mostrado ao dono. Não há teto fixo: o dono decide vendo.
- **Testes:** a bateria completa e o `--matriz` passam.
- **Folhas:** o dono aprovou a rodada final.

## Decisões de arquitetura
- **Uma trava de qualidade só: `GraphicsQuality.cinema_light(quality) -> bool`**, verdadeira na Alta e na Média. Cada efeito pergunta a ela, e a Leve segue o caminho de hoje sem desvio.
  Descartado: espalhar `if quality == ...` por cidade, `DayNight` e jogador.
- **O glow por hora é dado.**
  - Campo novo `DayMoment.glow_spread`: 0 é o glow de hoje, 1 é o glow largo da noite. Ele sai do `tools/gerar_ciclo_do_dia.gd`, também em `hoje()`: tarde 0, pôr do sol cerca de 0,5, anoitecer e noite 1.
  - O `DayNight` converte o `glow_spread` em força, níveis e bloom com as constantes da "forma do glow largo", no mesmo padrão das `OVERCAST_*`, e só quando `cinema_light`.
  - Nenhum nível de glow liga ou desliga ao longo do dia: o nível 6 nunca vai a 0 exato, a não ser que o worker prove por captura e por medida que a troca não dá tranco.
  Descartado: o glow largo fixo (lavava o meio-dia) e o limiar alto de dia (não bastou, segundo o mock).
- **Exposição automática de verdade, só na cidade:**
  - **O dado:** campo `DayMoment.auto_exposure_scale`, 0,25 de dia; a noite é ajustada até bater com o halo do combo1. O `exposure_ev` continua sendo a base.
  - **Os atributos:** a cidade cria um `CameraAttributesPractical` e o põe no WorldEnvironment dos dois céus. No Sky3D ele entra antes do `add_child`, para o addon não criar o dele.
  - **Por hora:** o `DayNight` escreve a escala a cada tique. Na Leve, `auto_exposure_enabled = false`.
  - **Sem piscar:** na abertura e na volta de um jogo, a velocidade fica alta por um instante e depois volta a 2,0.
  - **Atributos neutros, sem automático:**
    - na casa, porque o `set_indoors` passa a receber também os atributos da casa;
    - na câmera do retrato da janela, que é tirado uma vez só e sairia sem adaptação;
    - na câmera do espelho.
  Descartado: só baixar a exposição do meio-dia (perde o "olho se acostumando").
- **Um LUT fixo para a cidade:**
  - **O gerador:** `tools/gerar_lut.gd` grava `assets/generated/lut_cidade.png`, uma faixa de 33 fatias, importada como Texture3D sem perda e sem mipmaps. Segue o padrão do `gerar_estrelas.gd`, com uma nota no `assets/generated/LICENSE.txt`. É um PNG que o dono pode abrir e retocar.
  - **O campo:** `color_lut: Texture3D` no perfil do mundo (`WorldProfile`, ou onde o worker provar que mora o perfil da cidade).
  - **Quem liga:** a cidade liga `adjustment_color_correction` uma vez, quando `cinema_light`.
  - **Onde vale:** a casa fica sem LUT; o retrato herda o da cidade.
  Descartado: gerar o LUT a cada abertura (custa montagem) e o LUT por bairro ou por hora (fica para depois).
- **O acabamento de câmera é um componente: `components/camera_finish/`.**
  - **O shader:** `canvas_item` com `hint_screen_texture`, que faz a vinheta, o grão animado e a franja.
  - **A camada:** uma `CanvasLayer` abaixo do HUD (o HUD está na camada 1, então ela fica na camada ≤ 0, conferida por captura).
  - **Onde vale:** quem cria é o jogador, então vale na cidade e na casa, em 1ª e 3ª pessoa.
  - **Quando aparece:** só se `cinema_light` e a opção estiver ligada. Desligado, não custa nada.
  - **Nas capturas:** o `tools/capturar_pontos.gd` põe o mesmo componente no SubViewport dele, para as folhas mostrarem o que o dono vê.
- **A opção "Efeito de câmera":**
  - a chave `camera_effect` em `[video]`, com padrão `true`;
  - uma caixa de marcar logo abaixo de Qualidade, apagada na Leve com a dica "só na Média e na Alta";
  - ela liga e desliga só o acabamento; a luz nova continua.
- **O debanding fica em `GraphicsQuality.apply_to_viewport`**, ligado na Alta e na Média. Ele acompanha a qualidade, não a opção.
- **Nenhum booleano do Environment muda com a hora:** o `adjustment` fica sempre ligado (já é assim desde a 19.4), o LUT é ligado uma vez e os níveis de glow não cruzam o 0. Trocar o booleano troca a variante do shader e dá tranco.
- **Os testes novos:** `check_luz_de_cinema.gd` (trilha A) e `check_camera_finish.gd` (trilha B). Os dois entram no `GRUPO_MATRIZ`, porque dependem da qualidade.

## Subetapas
São duas trilhas em paralelo, com no máximo 2 workers grandes ao mesmo tempo. Com o lote aprovado, a coordenadora dispara a próxima subetapa assim que a anterior passa nos testes, nomeia a aba (`<trilha> · 22.N <assunto> (<modelo>)`) e manda as folhas a cada entrega. A trilha A anda em sequência, porque mexe no mesmo gerador, no mesmo `.tres` e no `DayNight`. As trilhas se juntam na `fase-22` na ordem A e depois B, e a coordenadora resolve os conflitos (`graphics_quality.gd`, `GRUPO_MATRIZ`).

**Trilha A: a luz da cidade**
- [x] **22.1 Glow que se alarga com a noite** — `b62ef0e`, 2026-12-19 (tamanho: grande, dado salvo · quem: Opus, worker novo · esforço: high · trilha A)
  - Faz:
    - `cinema_light` em `GraphicsQuality`;
    - `glow_spread` no `DayMoment`, no gerador e em `hoje()`;
    - o `day_cycle.tres` refeito com `-- --refazer`;
    - o `DayNight` aplica a forma larga (força, níveis 4 e 6 e bloom) quando `cinema_light`.
    A Leve escreve exatamente o que escreve hoje.
  - Arquivos: `autoload/graphics_quality.gd`, `profiles/day_moment.gd`, `tools/gerar_ciclo_do_dia.gd`, `profiles/day_cycle.tres`, `worlds/city/day_night.gd`, `tests/check_luz_de_cinema.gd` (novo), `tests/run_tests.sh` (`GRUPO_MATRIZ`).
  - Teste:
    - `check_luz_de_cinema`: na Leve, o glow fica igual ao de antes; na Alta e na Média, a forma muda por hora e nenhum nível cruza o 0;
    - `check_day_cycle`, `check_daynight` e `check_weather_director`;
    - a bateria completa.
  - Captura: 13h, 17h30 e 22h, nos dois céus, contra as referências do mock.
  - Manual: na Alta, à noite, os néons e os postes têm halo largo; ao meio-dia, o céu e a neve continuam limpos.
  - Commit: `Fase 22.1: o glow se alarga com a noite`
  - **Entregue:**
    - **Código:** as constantes `WIDE_GLOW_*` no `DayNight`, com o nível 6 num piso de 0,01; a Leve escreve os padrões da Godot.
    - **Testes:** o `check_luz_de_cinema` passou 8 de 8 na matriz, e 3 sabotagens o deixaram vermelho. A bateria completa deu 114 testes, TUDO OK.
    - **Capturas** (`game-hub-referencias/fase-22/22.1/`): às 22h, o halo dos postes e dos néons fica mais largo que o do combo2 e perto do combo1. O brilho que falta é da exposição (22.2). Às 13h fica igual ao antes; às 17h30, a contraluz é sutil no céu de fotos, e no Sky3D o sol ganha halo.
- [x] **22.2 Exposição automática** — `ee5ee03`, 2026-12-19 (tamanho: grande, integração entre cidade, casa, retrato e espelho · quem: Opus, worker novo · esforço: high · trilha A · revisão de risco: segundo Opus, só leitura)
  - Faz:
    - `auto_exposure_scale` por momento, com a noite mirando o combo1;
    - os atributos da cidade nos dois céus;
    - a escala aplicada pelo `DayNight`;
    - a Leve sem o automático;
    - atributos neutros na casa (`set_indoors`), no retrato e no espelho;
    - abertura e volta de jogo sem piscar.
  - Arquivos: `profiles/day_moment.gd`, `tools/gerar_ciclo_do_dia.gd`, `profiles/day_cycle.tres`, `worlds/city/day_night.gd`, `worlds/city/city.gd`, `player/player.gd`, `worlds/home/home.gd`, `components/window_view/window_view.gd`, `worlds/home/home_mirror.gd`, `tests/check_luz_de_cinema.gd`.
  - Teste:
    - os testes da 22.1;
    - `check_home`, `check_window_view`, `check_mirror` e `check_sky3d`;
    - a bateria completa.
  - Captura:
    - 22h comparada com o combo1;
    - 13h comparada com o combo2;
    - a casa, o retrato da janela e o espelho.
  - Manual: entre na casa e saia; dentro, a luz é a de sempre; fora, a rua aparece já com a exposição certa (sem a adaptação de ~2 s, que vem com a Fase 23).
  - Commit: `Fase 22.2: a exposição automática da cidade`
  - **Entregue:**
    - **Exposição:** `auto_exposure_scale`, 0,25 de dia e 0,10 à noite. O `DayNight.settle_exposure()` deixa a velocidade em 30 por 0,5 s na abertura e no `HubWindow.woke_up`, que cobre todo jogo e app.
    - **Casa:** a assinatura passou a ser `set_indoors(environment, attributes = null)`, e a casa entrega `get_camera_attributes()` neutros. Os chamadores (6 ferramentas e 8 testes) passam os atributos.
    - **Testes:** a bateria completa deu 114 testes, TUDO OK, e o `--matriz` (com `check_luz_de_cinema`, `check_home` e `check_mirror`) passou 8 de 8.
    - **Capturas** (`game-hub-referencias/fase-22/22.2/`): a noite fica no nível do combo1 e o dia como o combo2. A Leve, a casa, o retrato e o espelho ficam iguais aos de antes. No Sky3D a noite sai um pouco mais clara que no céu de fotos, e isso fica para o ajuste fino (22.5).
    - **Revisão de risco:** nada grave. Três achados leves e uma nota; o relatório está em `game-hub-referencias/fase-22/22.2/revisao-22.2.md`.
- [x] **22.2.1 Os testes da exposição mais firmes** — `a90c4e2`, 2026-12-19 (tamanho: pequena · quem: Sonnet, worker · esforço: medium · trilha A)
  - Faz: corrige os achados 2 e 3 e a nota da revisão de risco da 22.2, tirando código:
    - **o `set_indoors` sem o `= null`:** os dois argumentos ficam obrigatórios, e quem sai passa `null` nos dois. Os chamadores de um argumento só passam a dar os dois, como o `check_footsteps`;
    - **o `check_home_start`:** confere os atributos da casa logo depois do `add_child`, antes de qualquer quadro de física, porque hoje a área da casa corrige o erro antes da checagem. Se isso não for possível, a checagem sai e o comentário fica honesto;
    - **o `check_luz_de_cinema`:** a checagem "dormindo: a velocidade é a normal", sempre verdadeira, sai, e entra uma que prova que acordar aplica a hora na hora (o `update_now()` no `woke_up`).
  - Arquivos: `player/player.gd` (só a assinatura), os chamadores de um argumento só, `tests/check_home_start.gd`, `tests/check_luz_de_cinema.gd`.
  - Teste: `check_home_start`, `check_luz_de_cinema`, `check_home`, `check_footsteps` e `check_mountain_measure`, com a sabotagem da revisão (o `city.gd`, no `_open_at_home`, sem os atributos) deixando o `check_home_start` vermelho.
  - Commit: `Fase 22.2.1: os testes da exposição mais firmes`
- [x] **22.3 LUT de cor** — `15fc6ea`, 2026-12-19 (tamanho: grande, dado salvo · quem: Opus, worker novo · esforço: high · trilha A)
  - Faz:
    - o gerador do LUT, com o PNG e o `.import` do Texture3D;
    - o campo no perfil;
    - a cidade liga o LUT quando `cinema_light`;
    - a nota no `LICENSE.txt`.
  - Arquivos: `tools/gerar_lut.gd` (novo), `assets/generated/lut_cidade.png` (e o `.import`), `assets/generated/LICENSE.txt`, o perfil do mundo, `worlds/city/city.gd`, `tests/check_luz_de_cinema.gd`.
  - Teste:
    - o LUT existe com 33 fatias;
    - a Leve fica sem LUT e a casa fica sem LUT;
    - `check_textures`;
    - a bateria completa.
  - Captura: 13h, 17h30 e 22h; o tom dourado no fim da tarde.
  - Commit: `Fase 22.3: o LUT de cor da cidade`
  - **Entregue:**
    - **O gerador:** `tools/gerar_lut.gd` grava o PNG (`--identidade` só para a prova; `--perfil` põe o LUT no `world_profile.tres` pelo `ResourceSaver`).
    - **A importação:** o importador certo é o `3d_texture`, e não `texture_3d` como dizia o brief; sem perda e sem mipmaps.
    - **Quem liga:** a cidade liga o LUT no `_apply_color_lut`, na montagem e na troca de qualidade.
    - **A orientação:** provada por captura, com o LUT identidade e sem LUT dando as mesmas médias por canal.
    - **Testes:** a sabotagem deu 7 falhas. A bateria completa e a matriz do `check_luz_de_cinema` deram TUDO OK.
    - **Leve e casa:** a Leve ficou igual à 22.2 pixel a pixel, e a casa e o retrato ficaram sem gradação dobrada.
    - **Capturas** (`game-hub-referencias/fase-22/22.3/`): mais contraste e sombra mais fria, perto do combo2.
    - **Retocar o PNG à mão:** o `check_luz_de_cinema` passa a acusar que o PNG não é mais o do gerador. Nesse caso, a conta do gerador é atualizada junto.

**Trilha B: o acabamento de câmera** (em paralelo com a trilha A)
- [x] **22.4 Vinheta, grão, franja e debanding** — `e28381b`, 2026-12-19 (tamanho: grande, shader e `config.cfg` · quem: Opus, worker novo · esforço: high · trilha B)
  - Faz:
    - o componente `camera_finish` (o shader e a camada abaixo do HUD), criado pelo jogador;
    - a chave `camera_effect` e a caixa "Efeito de câmera" (apagada na Leve);
    - o debanding no `apply_to_viewport`;
    - o acabamento no `capturar_pontos`.
    Se a 22.1 ainda não estiver juntada na `fase-22`, a trilha B traz um `cinema_light` igual ao deste plano (Alta e Média → true); na junção fica um só.
  - Arquivos: `components/camera_finish/*` (novo), `player/player.gd`, `autoload/app_config.gd`, `ui/settings_view.gd`, `autoload/graphics_quality.gd`, `tools/capturar_pontos.gd`, `tests/config_da_bateria.cfg`, `tests/check_camera_finish.gd` (novo), `tests/run_tests.sh` (`GRUPO_MATRIZ`).
  - Teste:
    - `check_camera_finish`: a camada fica abaixo do HUD; aparece só com `cinema_light` e a opção ligada; o padrão é `true`; o debanding acompanha a qualidade;
    - `check_settings_view`, `check_pause_menu`, `check_theme` e `check_graphics_quality`;
    - a bateria completa.
  - Captura: a cidade e a casa, com a opção ligada e desligada, e o HUD nítido por cima.
  - Manual: em Vídeo, desligue "Efeito de câmera" e veja a vinheta e o grão sumirem; na Leve, a caixa fica apagada.
  - Commit: `Fase 22.4: o acabamento de câmera`
  - **Entregue:**
    - **Código:** o `CameraFinish` fica na camada -1 e é criado pelo jogador. A chave é `camera_effect`, com `get_camera_effect()` e `set_camera_effect()`. O `capturar_pontos` ganhou o argumento `efeito` (`-`, `ligado` ou `desligado`).
    - **Testes:** os 8 testes da subetapa passaram, e 2 sabotagens deixaram o `check_camera_finish` vermelho.
    - **Capturas** (`game-hub-referencias/fase-22/22.4/`): o HUD, a bússola e o minimapa ficam nítidos por cima, e os cantos ficam cerca de 33% mais escuros.
    - **Juntada** na `fase-22` em `dff5d96`, depois da 22.2. Ficou uma cópia só do `cinema_light`, e o `MAPA.md` foi refeito. A bateria completa na junção deu 115 testes, TUDO OK.

**Fechamento** (depois das duas trilhas)
- [x] **22.5 Ajuste fino e conferência** — `2e1e192`, 2026-12-19 (tamanho: pequena · quem: a coordenadora; o ajuste de valor, se houver, por Sonnet, worker · esforço: medium)
  - Faz:
    - a rodada final de folhas para o dono: antes, o combo2 do mock e o hub novo, às 13h, 17h30 e 22h, nos dois céus, mais a chuva, a casa e a 3ª pessoa;
    - o ajuste de valores no gerador, se o dono pedir;
    - o `medir_desempenho` no desktop, na `main` e na `fase-22`;
    - a bateria completa e o `--matriz`;
    - o README, a ROADMAP e o `docs/Início.md` atualizados.
  - Commit: `Fase 22.5: ajuste fino da luz de cinema`, ou só `Docs:` se não houver ajuste.
  - **Feito em 2026-12-19, aprovado pelo dono sem ajuste** ("funcionou tudo perfeito", depois do checklist):
    - **A medida** (desktop, RTX 4070, Alta, 200 jogos, 22h; rodadas alternadas `main`, `fase-22`, `main`, `fase-22`):

      | Onde | `main` | `fase-22` | Diferença |
      |---|---|---|---|
      | Cidade, FPS médio | 243,5 e 239,4 | 236,2 e 238,0 | cerca de −2% |
      | Cidade, quadro p99 | 11 ms | 11 ms | igual |
      | Montanha, FPS médio | 334,0 e 333,1 | 326,8 e 327,7 | cerca de −2% |
      | Casa e espelho | 410 a 447 | 428 a 440 | dentro do ruído |
      | Montagem | 8,5 a 8,9 s | 8,5 s | igual |

    - **A matriz:** 8 combinações, TUDO OK (21 min 54 s).
    - **As folhas** (`game-hub-referencias/fase-22/22.5/`): `folha_final_{13h,17h30,22h}` (antes, combo2 e hub), `folha_sky3d`, `folha_chuva`, `folha_casa` e `folha_terceira`.
    - **O que já vinha de antes:** o Sky3D às 17h30 escuro e marrom já estava na 22.1, antes da exposição e do LUT. O cilindro branco da floresta, em 3ª pessoa, já aparecia na Fase 20.4.
- O PR para a `main` e o Release 0.22.0 ficam para quando o dono pedir.

## Riscos
- **A exposição automática brigar com o `exposure_ev`**, deixando o dia escuro ou a noite lavada. Percebe-se nas capturas contra o mock; a correção é a escala por momento.
- **Tranco por troca de variante do shader:**
  - nenhum booleano do Environment muda por hora;
  - a troca de qualidade no menu pode dar um tranco único, e isso é aceito.
- **O retrato da janela, tirado uma vez, mal exposto.** Os atributos neutros na câmera dele resolvem.
- **Conflito entre as trilhas** em `graphics_quality.gd` e no `GRUPO_MATRIZ`. São funções diferentes, e a coordenadora junta na ordem A, depois B.
- **Clarão na abertura do hub** antes de a exposição se acertar. A velocidade fica alta no primeiro instante, e isso é conferido no `check_luz_de_cinema` e à mão.
- **A camada do acabamento por cima do HUD**, ou fora das capturas. A captura com o HUD e o teste da camada pegam isso.
- **Código 139 (falha de segmentação) ao fechar o `capturar_pontos`**: já acontecia no mock, inclusive no "antes", e só depois de salvar todas as fotos. Não bloqueia; se piorar, vira item próprio.

## Fora do escopo
Anotado na [nota da ideia](../ideias/luz-de-cinema.md):
- a sombra suave PCSS (+0,4 ms), o SDFGI, o SSIL na cidade e a névoa no ar;
- o sol a 48°, a bruma de altura e o ambiente frio;
- o LUT por bairro ou por hora e a regra nova por clima;
- os halos falsos, o interior falso nas janelas e o `FogVolume` local;
- o néon com `OmniLight3D` e o asfalto com `clearcoat`;
- os raios de sol e o lens flare, que pedem um addon.

## Decisões tomadas durante a fase
- 2026-12-19: o plano saiu do grilling com o dono:
  - Alta e Média recebem tudo, e a Leve fica igual;
  - a luz nova vale só na cidade; o acabamento, na cidade e na casa;
  - a opção fica em Vídeo, ligada por padrão e apagada na Leve;
  - a exposição automática é de verdade, com adaptação de ~2 s e sem piscar na abertura;
  - a noite mira o combo1, e o glow largo começa no pôr do sol;
  - um LUT fixo;
  - nenhuma regra nova por clima;
  - os dois céus;
  - nenhum teto fixo de desempenho (o dono decide vendo a medida);
  - o lote aprovado, em 2 trilhas.
- 2026-12-19: a revisão de risco da 22.2 não achou nada grave.
  - Os achados leves de teste e a armadilha do `= null` viram a 22.2.1.
  - **O achado 1, decidido pelo dono:** ao sair de casa, a Godot não mostra o "olho se acostumando" de ~2 s.
    - A causa: dentro de casa a câmera tem o automático desligado, e a medida de luz da Godot para.
    - O dono pediu a casa no mesmo ambiente do mundo, que é o item 5 da ROADMAP ("A janela de verdade", com o vidro transparente).
    - Esse item vira a **Fase 23**, logo depois desta. A Fase 22 fecha como está, e a saída de casa fica sem a adaptação até lá.
    - O spec (história 6), o item manual da 22.2 e o checklist dizem isso.
- 2026-12-19 (Release, a pedido do dono): a fase entrou na `main` pelo PR #11. A bateria completa (115 testes) e o CI do GitHub passaram antes. A versão é a **0.22.0** (`project.godot`), e o pacote do Windows sai do `tools/empacotar_windows.sh`, com a tag `v0.22.0` e o Release no GitHub.

## Checklist de teste manual (fim da fase)
1. Abra o hub na Alta. Em Vídeo → Hora, escolha Dia e depois Noite. De dia a neve não estoura; à noite os néons ganham halo largo.
2. Ponha o relógio perto das 17h30 e olhe para o lado do sol: há contraluz dourada.
3. Entre na casa e saia. Dentro, a luz é a de sempre; ao sair, a rua aparece já certa (o "olho se acostumando" ao sair de casa vem com a Fase 23).
4. Em Vídeo, desligue "Efeito de câmera": a vinheta e o grão somem, e o HUD continua nítido.
5. Ponha na Leve: a caixa fica apagada, e a cidade fica igual à de antes da fase. Confira também no notebook.
6. Troque o céu para Sky3D e repita o passo 1.
7. Abra um jogo e volte: a tela não pisca.
