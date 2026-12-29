# Fase 27: Amigos vivos

**Status:** feita (2026-12-28), na `main` pelo PR #23, com o [Release 0.27.0](https://github.com/guitavaress/game-hub/releases/tag/v0.27.0). O dono aprovou o plano no `/goal` de 2026-12-27. As decisões saíram da entrevista do mesmo dia (duas rodadas).
**Branch:** `fase-27`, criada de `docs/proximas-fases` em `a21ed19`.

## Para o dono (até 10 linhas)
- **O que você vai ver:** os amigos online deixam de ser hologramas parados. Eles andam pela vila com o corpo de verdade, sentam nos bancos, conversam em dupla e acenam para você.
- **O que acontece na Steam acontece no mundo:** quem abre um jogo vai até a porta dele. Quem sai some aos poucos.
- **O rastro:** ao lado da porta, os retratos de quem jogou ali há pouco, mesmo com o amigo offline.
- **A ficha:** falar com um amigo abre um painel ao lado dele, com "Conversar na Steam", "Ir até a porta do jogo" e "Esconder este amigo".
- **Os robozinhos soltos:** um varre a neve, e o outro cuida das lanternas.
- **O resultado:** com 17 amigos online, a vila faz 153 FPS às 13h e 132 às 22h, e a cidade está tão rápida quanto antes da fase. O vídeo de 30 segundos: `C:\Projetos\game-hub-referencias\fase-27\release\amigos-30s.mp4`. Falta só o que é seu: uma noite jogando com amigos de verdade.
- **Para testar:** o [checklist](#checklist-de-teste-manual-fim-da-fase), no fim.
- **Decisões que esperam você:** nenhuma.

## Contexto
É o [item 6 da ROADMAP](../ROADMAP.md#6-amigos-vivos). O mundo tem lugares bonitos e ninguém neles: os amigos aparecem parados na praça e nas portas. O corpo já sabe andar, acenar e sentar, e a vila já tem caminho; falta quem decida aonde cada um vai.

- **O spec** (o que a fase entrega, para quem joga): [fase-27-spec.md](fase-27-spec.md).
- **As palavras** (amigo, passeio, parada, rastro, ficha do amigo, robozinho): [GLOSSARIO.md](../GLOSSARIO.md#o-corpo).
- **O estudo dos dados:** [estudo-dados-dos-amigos](../design/estudo-dados-dos-amigos-2026-12-27.md).
- **Fora do repositório,** em `C:\Projetos\game-hub-referencias\fase-27\`:
  - `holograma\`: o protótipo e as fotos que o dono viu (`solido.jpg`, `rastro.jpg`, `ficha.jpg`). É ponto de partida e nunca vai para a `main`;
  - `conversa\`: a prova da conversa na Steam e a contagem dos lugares;
  - `clipes\`: os clipes de sentar, que **não** serão usados.

## Pronto quando
- **O corpo:** não há mais holograma em lugar nenhum do hub. Fotos às 13h e às 22h na vila, na praça, no castelo e numa porta da grade.
- **O passeio:** num teste de 10 minutos simulados, com 12 amigos andando, você parado no caminho e a equipe da luz trabalhando, ninguém entra em casa, banco, poste ou carroça. Dois corpos nunca ficam a menos de 0,6 m, e ninguém fica preso por mais de 20 s.
- **Um corpo por amigo:** com 0, 1, 17, 40 e 64 amigos online, com vila e sem vila, cada amigo tem um corpo só, até o limite de 56.
- **A Steam no mundo:** entrar, abrir um jogo, trocar de jogo, fechar, ficar ausente, sair, ser escondido e o hub acordar levam cada amigo ao lugar certo.
- **O rastro:** aparece na porta acesa, na apagada e na estante do castelo, com 1, 3 e 8 amigos. Nada do que os amigos jogaram vai para o disco.
- **A ficha:** funciona no teclado e no controle. "Conversar na Steam" abre a janela certa com o hub em tela cheia, no Windows.
- **Achar um amigo:** o mapa mostra a foto dele, e a busca leva até ele.
- **Os robozinhos:** trabalham sem download nenhum, não cruzam com a equipe da luz e comemoram quando uma luz acende.
- **Sem chave ou sem amigos:** a vila tem os robozinhos e os bancos, sem amigo inventado e sem aviso novo.
- **A medida:** no desktop, na Alta, em 2560 x 1440, às 13h e às 22h, com 17 amigos online, a caminhada da vila fica em 120 FPS ou mais. A da cidade perde no máximo 5% contra a de antes, no mesmo dia.
- **O vídeo:** 30 segundos, fora do repositório, só com amigos e jogos falsos.
- **Os testes:** a bateria completa, a `--matriz` e a `provar_troca_de_casa.sh` passam, e cada recurso novo tem o seu `check_*`.
- **Só o dono:** uma noite jogando com amigos de verdade online.

## O que as provas mostraram (2026-12-27)
- **O corpo sólido custa pouco.** Na vila, na Alta, em 2560 x 1440, às 22h, uma rodada cada:

| Amigos andando | Holograma | Corpo sólido, com sombra |
|---|---|---|
| 0 | 153 FPS | 154 FPS |
| 10 | 145 FPS | |
| 12 | | 146 FPS |
| 20 | 125 FPS | |

- **Sentar já existe.** A pose da cama (`AvatarRest`, em 1,0 e com o assento a 0,44 m) senta bem os dez personagens testados no `bench_long`. O clipe da Mesh2Motion muda de altura com a perna de cada um (o quadril fica entre 0,28 e 0,74 m) e não serviu.
- **Os bancos cabem.** Há 45 pontos livres na beira do caminho da vila, a 3,95 m do meio dele, longe de porta, lampião, caixote e do caminho da equipe da luz.
- **A conversa na Steam abre** por `steam://friends/message/<SteamID64>`, com o amigo online ou offline, e nada é enviado. Vista no cliente instalado (que registra `friends/message` e `friends/joinchat`) e ao vivo, a partir da Godot. Falta provar com o hub em tela cheia e no Linux.
- **A leitura dos jogos recentes** de 64 amigos levou 3,5 s, em 8 filas.
- **Onde cada um passearia** (domingo, 21h40, 17 online): pelo jogo mais jogado, 4 iriam para a vila; por qualquer RPG das duas semanas, 8.
- **Onde há rastro:** 34 jogos da conta do dono, e só 4 na vila. São de 1 a 8 amigos por porta.
- **Cópias:** o sorteio de hoje tem 16 personagens. Com 17 amigos, uns 6 seriam iguais a outro.

## Decisões de arquitetura
- **O `FriendCrowd` é o dono dos corpos.** Hoje a praça, cada porta e o castelo criam e apagam os seus a cada consulta. Assim um amigo não consegue andar da rua até a porta. Passa a haver um corpo por amigo, do momento em que ele entra até sair.
  - Mora em `components/friend_walk/`, e a cidade cria um só.
  - Por fora: `where_is(steam_id)`, `hold(steam_id, segundos)` e `body_of(steam_id)`, pelo grupo `friend_crowd`. O resto é interno.
  - A porta e o castelo deixam de criar corpo e só respondem onde o amigo número N fica (`friend_spot_at(n)`).
- **O lugar publica, e a peça decide.** O `FriendPlace` é o contrato do lugar: as categorias dele, as **paradas** (banco, vista, dupla), a rota entre dois pontos e se um ponto é dele. A vila e a praça são os dois primeiros; o centro e os outros lugares nascem com o seu.
  - Descartado: o `FriendCrowd` conhecer a vila. Seria refeito em cada fase da 28 à 32.
- **A conta do passo é pura** (`FriendSteps`, sem nós): recebe o tempo e quem está em volta, e devolve a posição. O teste roda 10 minutos em poucos segundos.
  - **Mão direita:** cada um anda no seu lado do caminho, e por isso ninguém se encontra de frente. Quem chega perto de outro corpo, de você ou de um robô desacelera, espera ou desvia. Ninguém é empurrado.
- **Os jogos recentes são outro sistema, o autoload `FriendRecents`.** Por fora: `get_recent(steam_id)`, `who_played(app_id)`, `phrase(app_id)` e o sinal `changed`.
  - Lê na abertura, a cada 3 horas e, de um amigo só, quando ele fecha um jogo. Para com o hub dormindo.
  - Tudo fica na memória. A tag de um jogo que o dono não tem vem da loja por um caminho que também não grava (`StoreInfo`).
  - Erro não imprime o endereço, porque a chave vai nele. Cada campo da resposta é conferido: tipo, tamanho e faixa.
- **Quem está escondido some na origem.** O `FriendsService` tira o amigo escondido de `get_online_friends()` e de `get_friends_playing()`, e o `FriendRecents`, dos rastros. Assim ele some do mundo, do mural e da tela "Jogando" sem que cada um pergunte. `get_friend()` continua respondendo, para uma visita de verdade ser reconhecida.
  - A lista mora no `config.cfg`, só pelo `AppConfig`. É a única coisa gravada nesta fase.
- **O holograma sai de vez.** Saem o shader, o projetor, o disco e o zumbido. O corpo usa o acabamento e a sombra de sempre; na Leve, sem sombra. A classe continua `FriendNpc`, para não refazer à toa os testes que já a usam.
- **Aparecer e sumir é o mesmo da visita.** O esmaecer do `RemoteAvatar` vira uma peça usada pelos dois.
- **O personagem repetido:** `Avatars` recebe quem já está em uso e devolve a próxima opção do próprio amigo. A escolha dura até ele sair, e volta à primeira quando estiver livre. O avatar que veio de um encontro nunca é trocado.
- **A ficha é um painel no mundo** (`FriendSheet`), no tema do hub, ao lado do amigo e virado para você. Quem abre é o `interact()` de sempre. Nenhuma câmera se mexe.
- **A conversa passa pelo `SteamClient`** (`autoload/platform/`), que confere os 17 números antes de montar o endereço. Na Steam de teste, o pedido só fica anotado.
- **Os robozinhos soltos usam o `CrewRobot`** e moram em `components/caretakers/`. O lugar publica as tarefas como dado: o tipo e o ponto. Eles não conhecem download: só ouvem que uma luz acendeu.

## As regras do passeio
- **Onde:** quem jogou qualquer RPG nas duas semanas vai para a vila. Os outros ficam na praça, até 8; quem não couber vai para a vila. Sem vila, os que sobram ficam parados em volta da praça, como hoje.
- **Quantos andam ao mesmo tempo:** 12 na Alta, 8 na Média e 4 na Leve. Os outros ficam sentados ou parados, e a vez roda.
- **O ausente** senta e baixa a cabeça. Sem banco livre, fica parado.
- **A dupla:** dois quaisquer do mesmo lugar, sem jogar, uma dupla por vez, só com gestos.
- **A porta:**
  - até 40 m pelo caminho, ele vai andando;
  - de mais longe, some aos poucos e surge a 15 m da porta;
  - nos bairros da grade, ainda não refeitos, ele surge já na porta, porque ali não há caminho publicado;
  - ao fechar o jogo, volta a passear.
- **Com você:** a até 4 m, ele olha e acena uma vez, como hoje. Quem está andando não para.
- **Ao acordar o hub,** cada um já aparece no lugar final. Ninguém sai andando em fila.
- **A plaquinha** aparece a até 8 m no amigo. Na visita, continua em 5 m.

## Subetapas
A coordenadora dispara cada subetapa quando a anterior passa nos testes e nomeia a aba (`<trilha> · 27.N <assunto> (<modelo>)`). São no máximo dois workers grandes ao mesmo tempo. A trilha A é o checkout principal, e a B, um worktree. A bateria completa roda a cada junção, uma só para várias pequenas.

- **Trilha A (o mundo):** 27.1 → 27.4 → 27.5 → 27.7 → 27.9 → 27.12 → 27.13.
- **Trilha B (os dados, os painéis e os robôs):** 27.2 → 27.3 → 27.6 → 27.8 → 27.10 → 27.11.
- **As esperas:** a 27.5 espera a 27.2; a 27.8 e a 27.10 esperam a 27.5; a 27.11 espera a 27.4 e a 27.5; a 27.12 espera todas.

**Parte 1: o corpo e os dados**
- [x] **27.1 O corpo de verdade** — `4a5956b`, 2026-12-28 (grande: corpo e luz · Opus, worker · high · trilha A · revisão de risco)
  - Faz: mede a vila e a cidade de antes. Tira o holograma da cidade toda: corpo sólido com sombra, sem projetor nem zumbido. Aparece e some aos poucos. A plaquinha vai a 8 m. Dois amigos não usam o mesmo personagem.
  - Arquivos: `components/friend_npc/friend_npc.gd`, `components/friend_npc/hologram.gdshader` (sai), `components/avatar/avatar_fade.gd` (novo, tirado do `remote_avatar.gd`), `components/remote_avatar/remote_avatar.gd`, `components/name_plate/name_plate.gd`, `autoload/avatars.gd`, `README.md` e `AGENTS.md` (a palavra "holograma").
  - Teste: `check_holograms` vira `tests/check_friend_body.gd`: sombra na Alta e na Média, e não na Leve; esmaece e volta; 16 amigos, 16 personagens; o avatar do encontro não muda. Mais `check_name_plate`, `check_avatar*`, `check_home_visit` e a `provar_troca_de_casa.sh`.
  - Skills: `godot-animation`, `tecnicas-visuais`.
  - Manual: na praça, os amigos têm cor de verdade e fazem sombra.
  - Commit: `Fase 27.1: Os amigos com corpo de verdade`
- [x] **27.2 O que os amigos jogaram** — `9621e76`, 2026-12-28 (grande: dado de fora e privacidade · Opus, worker · high · trilha B · revisão de risco)
  - Faz: o autoload `FriendRecents` e a tag de jogo lida sem gravar.
  - Arquivos: `autoload/friend_recents.gd` (novo), `autoload/store_info.gd`, `project.godot`.
  - Teste: `tests/check_friend_recents.gd` (novo): resposta certa, vazia, cortada, gigante e com tipo errado; perfil fechado; erro 401, 403 e 429; o hub que dorme no meio; quem fecha um jogo é relido sozinho. Depois de tudo, nenhum arquivo novo em `user://` e nenhuma linha de log com endereço, nome ou SteamID.
  - Skills: `godot-gdscript-headless-testing`.
  - Commit: `Fase 27.2: O que os amigos jogaram há pouco`
- [x] **27.3 Esconder e conversar** — `b854a45`, 2026-12-28 (pequena · Sonnet, worker · medium · trilha B)
  - Faz: a lista de escondidos no `AppConfig`, o filtro no `FriendsService` e no `FriendRecents`, a lista para desfazer em Configurações › Amigos e o `SteamClient.open_chat()`.
  - Arquivos: `autoload/app_config.gd`, `autoload/friends_service.gd`, `autoload/friend_recents.gd`, `autoload/platform/steam_client.gd` e os backends, `ui/settings_view.gd`.
  - Teste: `tests/check_friend_hide.gd` (novo): some da lista, da porta, do mural e do rastro; uma visita dele ainda tem nome; desfazer traz de volta; `config.cfg` quebrado não trava. `check_platform`: SteamID com letra, curto ou vazio é recusado.
  - Commit: `Fase 27.3: Esconder um amigo e abrir a conversa`

**Parte 2: eles andam**
- [x] **27.4 As paradas e os bancos** — `3f50456`, 2026-12-28 (grande: contrato e geometria · Opus, worker · high · trilha A)
  - Faz: o contrato `FriendPlace`. A vila publica o caminho, 6 bancos de 2 lugares, as vistas para o castelo e pelo menos 24 pontos para ficar em pé. A praça publica 8 pontos em volta do obelisco. O lugar do banco é conta, e não enfeite sorteado.
  - Arquivos: `components/friend_walk/friend_place.gd` (novo), `worlds/city/village/village_stops.gd` e `worlds/city/plaza_stops.gd` (novos), `worlds/city/village/village.gd`, `profiles/place_spec.gd`, `worlds/city/city.gd`.
  - Teste: `tests/check_friend_places.gd` (novo), com 0, 1, 8 e 200 RPGs: nenhuma parada em porta, poste, caixote, carroça, saída do metrô ou caminho da equipe; a rota entre duas paradas não atravessa nada; a mesma entrada dá as mesmas paradas.
  - Skills: `level-design`, `codebase-design`.
  - Manual: seis bancos na beira do caminho da vila.
  - Commit: `Fase 27.4: Os bancos da vila e as paradas do passeio`
- [x] **27.5 O passeio** — `6fe03fb`, 2026-12-28 (grande: contrato entre sistemas · Opus, worker · high · trilha A · revisão de risco)
  - Faz: o `FriendCrowd` assume os corpos da praça, das portas e do castelo. Os amigos andam, param, olham o castelo e sentam, sem atravessar nada.
  - Arquivos: `components/friend_walk/friend_crowd.gd` e `friend_steps.gd` (novos), `components/friend_npc/friend_npc.gd`, `components/game_portal/game_portal.gd`, `worlds/city/village/village_hall.gd`, `worlds/city/city.gd`.
  - Teste: `tests/check_friend_walk.gd` (novo): os 10 minutos simulados do "Pronto quando", a 4, 60 e 144 FPS. `tests/check_friend_crowd.gd` (novo): 0, 1, 17, 40 e 64 amigos, com e sem vila, nas três qualidades; a consulta que chega igual não recria nenhum corpo.
  - Skills: `godot-animation`, `game-feel`, `performance-optimization`.
  - Manual: amigos andando pela vila, de dia e à noite.
  - Commit: `Fase 27.5: Os amigos passeiam`
- [x] **27.7 A porta, a chegada e a saída** — `e3d6fb6`, 2026-12-28 (grande: um estado com muitas entradas · Opus, worker · high · trilha A · revisão de risco)
  - Faz: as regras da porta, de quem entra, de quem sai e do hub que acorda.
  - Arquivos: `components/friend_walk/friend_crowd.gd`, `components/friend_npc/friend_npc.gd`.
  - Teste: `tests/check_friend_events.gd` (novo): cada mudança do status, a partir de cada estado (andando, sentado, em dupla, na porta, com a ficha aberta, esmaecendo). A porta a 30 m, a 100 m, no castelo, na grade e a de um jogo que não está no hub. Dois avisos seguidos no meio do caminho.
  - Commit: `Fase 27.7: O amigo que joga vai até a porta`
- [x] **27.9 A dupla, o ausente e os passos** — `a9fa7a7`, 2026-12-28 (pequena · Sonnet, worker · medium · trilha A)
  - Faz: a conversa em dupla com gestos, o ausente de cabeça baixa e os passos baixinhos, na neve e na pedra, só de perto.
  - Arquivos: `components/friend_walk/friend_crowd.gd`, `components/friend_npc/friend_npc.gd`.
  - Teste: `check_friend_crowd`: uma dupla por vez, cada um virado para o outro; quem começa a jogar desfaz a dupla; o ausente senta. Um vídeo de 10 s da dupla para a coordenadora.
  - Skills: `godot-animation`, `godot-audio`.
  - Commit: `Fase 27.9: A conversa em dupla e o ausente`

**Parte 3: o que se lê neles**
- [x] **27.6 O rastro** — `a80db09`, 2026-12-28 (grande: visual e muitas portas · Opus, worker · high · trilha B)
  - Faz: até 3 retratos emoldurados ao lado da porta, com o nome embaixo e "+N" se houver mais. Olhar para eles diz "Fulano e mais 2 jogaram aqui há pouco". Vale em todas as portas. Na estante do castelo, a frase vai no cartão do jogo.
  - Arquivos: `components/friend_trace/friend_trace.gd` (novo), `components/game_portal/game_portal.gd` (o ponto do rastro), `components/portal_shell/`, `worlds/city/city_building.gd`, `worlds/city/village/village_house.gd`, `components/library_shelf/library_shelf.gd`.
  - Teste: `tests/check_friend_trace.gd` (novo): 0, 1, 3 e 8 amigos; porta acesa e apagada; nas 24 casas e nos prédios, o retrato não bate em sacada, janela, lampião nem quina; o nome comprido cabe; sem foto, fica a inicial.
  - Manual: na porta de um jogo que um amigo jogou, o retrato dele.
  - Commit: `Fase 27.6: O rastro na porta`
- [x] **27.8 A ficha do amigo** — `ec58eaf`, 2026-12-28 (grande: interface no mundo · Opus, worker · high · trilha B · revisão de risco)
  - Faz: o painel ao lado do amigo, com foto, nome, status, até 3 jogos recentes com as horas e as três ações. O amigo para e olha para você, e você fica parado enquanto ela está aberta. "Ir até a porta do jogo" só aparece se o jogo tiver lugar no hub.
  - Arquivos: `ui/friend_sheet.gd` e `components/friend_sheet/friend_sheet_3d.gd` (novos), `components/friend_npc/friend_npc.gd` (o `interact()`), `player/player.gd`, `ui/controls_hint.gd`.
  - Teste: `tests/check_friend_sheet.gd` (novo): teclado e controle; Esc e B fecham; o amigo que sai, abre um jogo ou é escondido com a ficha aberta; o hub que dorme; HUD escondido; `check_theme`. O painel não entra em parede, com o amigo sentado, na porta e no castelo.
  - Prova à mão da coordenadora: a janela da conversa por cima do hub em tela cheia.
  - Skills: `game-ui-ux`, `godot-ui-control`.
  - Commit: `Fase 27.8: A ficha do amigo`
- [x] **27.10 O mapa e a busca** — `5b8fcff`, 2026-12-28 (pequena · Sonnet, worker · medium · trilha B)
  - Faz: a foto do amigo no mapa (M) e no minimapa. Na busca, o nome dele, onde está, e a rota até ele. Ele espera por até 2 minutos.
  - Arquivos: `ui/map_view.gd`, `ui/game_search.gd`, `worlds/city/city_map.gd`.
  - Teste: `check_city_map` e `check_search`: o ponto segue quem anda; amigo e jogo com o mesmo nome; o amigo que sai com a busca aberta; de dentro de casa, a busca leva você até perto dele.
  - Commit: `Fase 27.10: O amigo no mapa e na busca`
- [x] **27.11 Os robozinhos soltos** — `cd8ec37`, 2026-12-28 (grande: movimento e cena · Opus, worker · high · trilha B)
  - Faz: dois robozinhos na vila. Um varre a neve do caminho, e o outro limpa os lampiões. Dão passagem a você, aos amigos e à equipe da luz. Quando uma luz acende perto, param e comemoram.
  - Arquivos: `components/caretakers/caretakers.gd` (novo), `components/light_crew/crew_robot.gd` (as duas poses novas), `worlds/city/village/village_stops.gd` (as tarefas), `worlds/city/village/village.gd`.
  - Teste: `tests/check_caretakers.gd` (novo): 10 minutos simulados com um download no meio, sem cruzar com a equipe; longe de você, não gastam nada; sem chave e sem amigos, estão lá. `check_light_crew` continua igual.
  - Skills: `game-feel`, `tecnicas-visuais`.
  - Manual: um robô varrendo a neve sem nenhum download.
  - Commit: `Fase 27.11: Os robozinhos que cuidam da vila`

**Parte 4: o fim**
- [x] **27.12 O acabamento e a medida** — `c9c29b0`, 2026-12-28 (grande: visual e desempenho · Opus, worker · high · trilha A)
  - Faz: as fotos de tudo, às 13h, às 17h30 e às 22h, nas três qualidades. A medida do "Pronto quando". Conserta o que as fotos mostrarem.
  - Se faltar FPS, os cortes vêm nesta ordem, um por vez e medidos: a sombra dos amigos a mais de 25 m; a pose de longe em metade dos quadros; 10 andando em vez de 12.
  - Skills: `performance-optimization`, `revisao-do-hub`.
  - Commit: `Fase 27.12: O acabamento dos amigos`
- [x] **27.13 O fim da fase** — `9b067d0`, 2026-12-28 (grande · a coordenadora · trilha A)
  - Faz: a conferência do "Pronto quando", item por item. A bateria completa, a `--matriz` e a `provar_troca_de_casa.sh`. O vídeo. README, ROADMAP, Início e MAPA. O merge com o GitHub verde. O Release 0.27.0, com o exe do zip testado também a 4 FPS. O texto de abertura da Fase 28.
  - Commit: `Fase 27.13: O fim da fase`

## Riscos
- **Um estado com muitas entradas.** O amigo muda de status em qualquer momento. O código pergunta "como ele está agora?" a cada aviso, em vez de reagir ao evento. A 27.7 testa cada par de estados.
- **Dois donos do mesmo corpo.** Na passagem da 27.5, a porta e o `FriendCrowd` poderiam criar o mesmo amigo. O teste conta um corpo por amigo na árvore inteira.
- **A equipe da luz divide a rua com os amigos.** O caminho dela passa a 2,3 m do meio. O teste do passeio roda com um download em andamento.
- **O computador lento.** O passo e o desvio são testados também a 4 FPS, por causa do que a Fase 26 achou no fim.
- **O endereço da conversa não é documentado pela Valve.** Se um dia mudar, o botão abre a Steam e nada quebra.
- **O limite da Steam.** São uns 64 pedidos por abertura, contra 100.000 por dia. Um erro 429 espera a próxima leitura.
- **Amigos de verdade nas fotos.** Toda captura usa `tests/quiet_friends.gd` e amigos falsos. A prova da conversa em tela cheia é a única com um amigo de verdade: sem captura, sem nome no registro e sem enviar nada.

## Fora do escopo
- Internet, convite, voz e tudo que traga a pessoa de verdade ([item 9](../ROADMAP.md#9-visitar-amigos-pela-internet)).
- Passeio pelas ruas da grade. Cada lugar novo publica as suas paradas na própria fase.
- A praça bonita: ela é refeita na [Fase 28](../ROADMAP.md#14-o-centro). Aqui ela ganha só os 8 pontos.
- Entrar na casa do jogo, seguir você ou visitar a sua casa.
- Escolher o personagem de um amigo e reagir a conquistas.
- A conferência no notebook: os 4 da Leve são um palpite até lá.

## O que baixar
**Nada.** Os bancos, os robôs, os gestos e os sons já estão no repositório. Os desenhos de conceito não foram precisos: as fotos do protótipo fizeram esse papel.

## Decisões tomadas durante a fase
- 2026-12-27: **rodada 1 da entrevista.** O dono respondeu "sem hologramas" e "sim" ao resto:
  - qualquer RPG das duas semanas leva à vila, até os outros lugares ficarem prontos (ajusta o "jogo que mais jogou");
  - 8 na praça; 12, 8 e 4 andando ao mesmo tempo; o ausente senta; a dupla é de quaisquer dois;
  - a porta a 40 e a 15 m; o rastro em todas as portas; a ficha no mundo; 6 bancos;
  - dois robozinhos novos, e não os três da luz; sem chave, nenhum amigo inventado; esconder um amigo entra na fase.
- 2026-12-27: **"sem hologramas" troca a decisão do mesmo dia** ("continuam hologramas"). Vale para a cidade toda. A visita não se confunde: hoje ela só aparece na casa do jogador, onde os amigos não entram. Como distinguir os dois na rua fica para a fase da internet.
- 2026-12-27: **rodada 2** ("sim para todas"): o status só na plaquinha, a até 8 m; aparecer e sumir aos poucos, sem luz; a segunda opção para o personagem repetido; os quadrinhos em vez da tábua; a ficha da foto; o amigo no mapa e na busca; desviar sem empurrar; só os passos.
- 2026-12-27: **pessoa montada fica fora do sorteio.** O hub escolheria corpo de homem ou de mulher para alguém de verdade, e poderia errar.

- 2026-12-28: **a loja que falha é perguntada de novo no aviso seguinte** (27.2.1), depois da revisão de risco. Antes, a categoria de um jogo só voltava a ser pedida em 3 horas, e o amigo podia passear no lugar errado.
- 2026-12-28: **dois postes da Fase 26 saíram de cima do lugar do amigo na porta,** e a vila na Alta ficou com 11 caixotes em vez de 16, porque eles desviam das paradas (27.4).
- 2026-12-28: **anda no máximo um amigo a cada 8 m de rua** (27.5). Na praça dá três de cada vez; com oito dando a volta juntos, eles se trancavam. A volta da praça passou de 2,0 para 2,4 m de largura, para eles passarem por você.
- 2026-12-28: **quem fica preso tem saída certa** (27.5): aos 5 s tenta outro caminho, e aos 14 s some aos poucos e reaparece na parada dele.
- 2026-12-28: **quem fica colado em outro volta um pouco** (27.5, dois testes instáveis): aos 2 s ele se vira e anda até 0,9 m por onde veio. Em 60 rodadas na praça, os que sumiam caíram de 36 para 4. A tentativa dos 5 s agora acontece aos 5 s; antes era aos 6.
- 2026-12-28: **os retratos do rastro ficam em coluna,** do lado da tabuleta, em 23 das 24 casas e nos prédios (27.6). O triângulo da foto aprovada só cabe numa casa: nas outras há uma janela a meio metro da porta.
- 2026-12-28: **a ficha fica mais perto de você do que na foto aprovada** (27.8), para o texto sair do tamanho do resto do hub, e "Conversar na Steam" perdeu o fundo branco, que apagava o próprio texto à noite.
- 2026-12-28: **a ficha que fecha sozinha não prende o mouse** (27.8.1), depois da revisão de risco. O amigo podia mudar de estado enquanto você escrevia na conversa da Steam, e o hub, atrás, tomava o cursor.
- 2026-12-28: **a conversa foi provada com a Steam de verdade e o hub em tela cheia** (27.8): a janela certa abre na frente, o hub não minimiza, e o Esc devolve o controle. Nada foi enviado.
- 2026-12-28: **quem ficou online surge a 4 m ou mais de você,** e quem encontra você parado no lugar dele na porta para no lugar seguinte (27.7).
- 2026-12-28: **a conversa em dupla só acontece na vila,** porque a praça não tem parada para dois. Só é chamado quem está a até 40 m: de mais longe, ele não chegava a tempo (27.9).
- 2026-12-28: **a equipe da luz dá a volta em quem está parado na porta** (27.11.1), a 0,64 m ou mais nas 24 casas.
- 2026-12-28: **a tabuleta das casas para a câmera de trás e a ficha** (27.11.1). A ficha entrava na madeira quando você falava com um amigo na porta, em 3ª pessoa.
- 2026-12-28: **a cidade se compara com os mesmos 17 amigos** (27.12), por decisão do dono. A versão de antes também mostrava os 17, como hologramas. Assim a cidade não perde nada (0,9% mais rápida); contra a de antes sem nenhum amigo, perde 5,6%, com margem de 1,9% a 9,2%. Por isso o corte de 12 para 10 andando não foi feito.
- 2026-12-28: **quem está longe gasta menos conta, sem mudança visível** (27.12): a pose muda mais devagar quanto mais longe ou fora da tela, e além de 35 m o passo junta até 1/30 s. A perda contra a cidade sem amigos caiu de 17% para 5,6%.
- 2026-12-28: **a equipe da luz dá a volta em você e no amigo com quem você conversa na porta** (27.12.1). Antes, um robô passava entre os dois, a 0,46 m, ou encostava ao sair correndo. Entre duas pessoas a menos de 1,4 m uma da outra ele não passa mais, e o caixote com seis amigos na porta também se resolveu.
- 2026-12-28: **a bateria completa e a `--matriz` rodam no GitHub,** em 8 máquinas ao mesmo tempo, em uns 10 minutos e de graça, por pedido do dono. No PC ficam a medida, a janela e o exe do Release.

## Decisões que esperam você
Nenhuma.

## Checklist de teste manual (fim da fase)
1. Abra o hub com amigos online e saia na praça. Eles têm cor de verdade, fazem sombra e andam entre os pontos.
2. Entre na vila, de dia e às 22h. Veja alguém andar, sentar e conversar em dupla. Fique no meio do caminho: ele desvia ou espera.
3. Chegue perto de um amigo: ele olha, acena, e a plaquinha diz a verdade.
4. Fale com ele (E, ou o botão de entrar no controle). Escolha "Conversar na Steam": a janela dele abre por cima do hub.
5. Num amigo que está jogando, escolha "Ir até a porta do jogo" e siga a faixa.
6. Peça a um amigo para abrir um RPG. Em até 1 minuto, ele vai para a porta.
7. Pare na porta de um jogo que um amigo jogou há pouco e leia os retratos.
8. Abra o mapa (M) e ache um amigo. Busque o nome dele (Tab) e siga a faixa: ele espera.
9. Esconda um amigo pela ficha. Ele some. Desfaça em Configurações › Amigos.
10. Sem nenhum download, ache o robô que varre e o que cuida dos lampiões.
11. Uma noite jogando, com os amigos de verdade.
