# Fase 26: A vila do RPG

**Status:** feita (2026-12-27), na `main` pelo PR #22, com o [Release 0.26.0](https://github.com/guitavaress/game-hub/releases/tag/v0.26.0). As decisões saíram da entrevista de 2026-12-26 (duas rodadas, "sim para todas" nas duas).
**Branch:** `fase-26`, criada de `docs/inicio-de-fase` em `67c89c7`.

## Para o dono (até 10 linhas)
- **O que você vai ver:** o RPG sai da grade de ruas e vira uma vila na neve, entre a cidade e a montanha. Um portão, um caminho em curva, 24 casas de jogos e um castelo no fim.
- **As casas:** a acesa abre o jogo, com fumaça na chaminé e tabuleta colorida. A apagada é um RPG seu para instalar, com geada na tabuleta e neve na porta.
- **Instalar:** você segura E na porta apagada e confirma na janela da Steam. Três robozinhos lampiões chegam, trabalham e enchem a barriga de luz junto com o download. No fim, a casa acende.
- **O castelo:** uma estante com todos os outros RPGs da sua conta.
- **Agora:** a fase está pronta. Falta a sua noite jogando pela vila. As fotos finais estão em `C:\Projetos\game-hub-referencias\fase-26\final\`.
- **O vídeo de 30 segundos:** `C:\Projetos\game-hub-referencias\fase-26\release\vila-30s.mp4`.
- **Decisões que esperam você:** uma, que não para a fase: o que fazer com a [casa de um jogo que some da conta](#decisões-que-esperam-você).

## Contexto
É o [item 13 da ROADMAP](../ROADMAP.md#13-o-mundo-novo--feita-na-fase-26) com a menor versão do [item 7](../ROADMAP.md#7-instalar-jogos-pelo-hub). O RPG é o piloto do mundo novo: um bairro com arquitetura e planta próprias, que mostra a conta inteira e não só o disco.

- **O spec** (o que a fase entrega, do ponto de vista de quem joga): [fase-26-spec.md](fase-26-spec.md).
- **As palavras** (vila, morador, casa do jogo, tabuleta, castelo, largo do portão): [GLOSSARIO.md](../GLOSSARIO.md#a-vila).
- **As ideias e o estudo:** [mundo-novo](../ideias/mundo-novo.md), [instalar-jogos-pelo-hub](../ideias/instalar-jogos-pelo-hub.md) e [estudo-instalar-jogos](../design/estudo-instalar-jogos-2026-11-15.md).
- **Fora do repositório,** em `C:\Projetos\game-hub-referencias\`:
  - `mundo-2026-12-23\` tem o mock, o kit baixado e a `PASSAGEM.md`;
  - `fase-26\rodada-2\` tem as fotos que o dono viu, e `fase-26\conceito\` tem o robô (`robos.py`, desenho A);
  - `fase-26\prototipo\` tem o código do protótipo, que é ponto de partida e nunca vai para a `main`;
  - `fase-26\download\` tem o observador do download e o registro de um download de verdade.
  - O `casas.json` e as fotos mostram jogos do dono: ficam fora do repositório.

## Pronto quando
- **A vila:** o RPG não tem mais quarteirão na grade. Com 0, 1, 8 e 200 jogos de RPG, a cidade monta sem erro, e a vila tem sempre o mesmo tamanho (sem nenhum RPG, ela não existe).
- **A noite:** com 2 portas acesas e 22 apagadas, as fotos das 13h e das 22h ficam iguais ou melhores que as da rodada 2, e a acesa se distingue da apagada nas duas horas.
- **Instalar:** você para numa porta apagada, manda instalar, vê a equipe trabalhar com a porcentagem e, ao terminar, a luz acende e a porta abre o jogo, sem reabrir o hub. O caminho inteiro passa num teste com um download simulado a partir do registro real.
- **A porcentagem:** no replay do download real, o erro fica em até 10 pontos nos momentos em que o manifesto diz a verdade (a pausa, a volta e o fim). Ela nunca anda para trás e só chega a 100% com o jogo pronto.
- **Os moradores:** mudar as horas, desinstalar ou reabrir o hub não tira nenhum jogo da casa dele.
- **O castelo:** a estante mostra todos os RPGs da conta que não têm casa. O que está no disco abre dali, e o que não está se instala dali.
- **Achar o caminho:** o mapa, o minimapa, a rota, a busca, o metrô e a volta do jogo funcionam para uma casa e para o castelo.
- **A medida:** na vila, no desktop, na Alta, em 2560 x 1440, às 13h e às 22h, a caminhada fica em 120 FPS ou mais. A caminhada da cidade perde no máximo 5% contra a medida de antes, feita no mesmo dia.
- **O tamanho:** as peças da vila somam até 12 MB no repositório, e o pacote cresce no máximo 20 MB.
- **O vídeo:** existe um vídeo de 30 segundos da vila, fora do repositório.
- **Os testes:** a bateria completa e a `--matriz` passam, e cada recurso novo tem o seu `check_*`.
- **Só o dono:** uma noite jogando pela vila e, depois, jogos abertos por ela em 4 de 7 dias.

## A conferência do "Pronto quando" (2026-12-27)

| Item | Resultado | A prova |
|---|---|---|
| A vila | Passou | `check_village_plan` (0, 1, 8 e 200 jogos, com e sem outros bairros), `check_village` (a cidade de verdade, e sem RPG não há vila) e `check_village_account` |
| A noite | Passou | `final\comparacao-rodada-2.png`, lado a lado com a rodada 2: a acesa e a apagada se distinguem às 13h, às 17h30 e às 22h. Da praça, às 22h, a vila é pequena, e quem a marca é o farol da torre |
| Instalar | Passou | `check_install_watch`, `check_portal_state`, `check_light_crew` e `check_village`, com o download simulado a partir do registro real |
| A porcentagem | Passou: o maior erro foi de 7,7 pontos (a meta é 10) | `check_install_watch` |
| Os moradores | Passou | `check_village_residents`, inclusive com o disco cheio e o arquivo quebrado |
| O castelo | Passou | `check_castle` e `check_shelf` |
| Achar o caminho | Passou | `check_city_map`, `check_search`, `check_metro` e `check_village` |
| A medida | Passou: a vila em 193 FPS às 13h e 162 às 22h (a meta é 120), e a cidade mais rápida que antes | a tabela da 26.15 |
| O tamanho | Passou: 3,7 MB de peças (a meta é 12), e o zip cresceu 9 MB (a meta é 20) | o pacote do Windows |
| O vídeo | Passou: 31 segundos | `release\vila-30s.mp4`, só com jogos falsos |
| Os testes | Passou: a bateria completa, 146 de 146, e nenhum instável; a `--matriz`, nas 8 combinações, com um teste que só passou na segunda tentativa (`check_luz_de_cinema`) | a saída da bateria |
| Só o dono | Espera você | a noite jogando e os 4 de 7 dias |

## O que as provas mostraram (2026-12-26)

### O protótipo da vila
- Fora da grade, com 182 m entre a mureta e a montanha, cabem as 24 casas, o portão, o castelo e a trilha. A cidade do teste tinha 8 jogos (meia largura de 62 m).
- A vila não fica escura com 22 portas apagadas: as janelas e os lampiões da rua seguram a noite.
- Com todas as janelas iguais, a acesa e a apagada se confundem. A janela da apagada fica em brasa (0,42 contra 2,4 de força), e a acesa ganha um segundo lampião sobre a tabuleta.
- A geada só na borda da tabuleta deixa a capa legível. Na primeira versão ela cobria tudo.
- Da praça, o castelo quase some. Ele precisa de uma torre mais alta e do quarteirão do norte livre.
- **O peso (medido no mock, janela de 1924 x 1061, 200 jogos falsos):** de 214 a 251 FPS com a vila, contra 326 a 381 sem ela. São cerca de 2 ms de GPU a mais. A estimativa em 2560 x 1440 é de uns 130 FPS, então a folga é pequena.
- **Quem pesa são os pinheiros da vila,** e não as casas. Desligando um item por vez, às 22h, em 2560 x 1440 simulado (tempo de GPU na entrada e no meio da vila):

| O que mudou | Entrada | Meio |
|---|---|---|
| Nada (12 milhões de triângulos) | 7,10 ms | 6,95 ms |
| Sem os pinheiros da vila (1 milhão e meio) | 5,16 ms | 4,69 ms |
| Sem as casas | 5,42 ms | 5,49 ms |
| Sem a luz dos lampiões | 6,44 ms | 6,76 ms |
| Casas sem sombra | 6,78 ms | 6,52 ms |
| Oclusão com caixas; malha mais simples longe; peças pequenas sem sombra | quase igual | quase igual |
| **Pinheiro vira foto a 35 m, e não a 70 m** | **5,99 ms** | **5,76 ms** |

- **O pinheiro a 35 m só presta com uma correção na foto da árvore.** Hoje ela vira para o plano da câmera, e nas bordas da tela fica bem mais magra que o modelo. O defeito já existe na cidade, a 70 m. Virada para o jogador, ela volta à largura certa, com o mesmo ganho (5,76 a 6,00 ms). Provado numa foto parada, às 13h; falta ver andando.
- **Lotes por área de 30 m** rendem 9% de GPU (de 165 para 181 FPS andando às 22h, em 1920 x 1080). A tabela acima já foi medida com eles. Um lote só para a vila inteira é desenhado inteiro, mesmo com um pedaço à vista.
- **O protótipo já não tinha sombra nos lampiões.** Cortar essa sombra não devolve FPS nenhum.
- **A medida de antes** (26.1, em 2026-12-26: Alta, 200 jogos falsos, tela de 1920 x 1080 com o 3D em 2560 x 1440, sem vsync, média de três rodadas):

| Caminhada pela cidade | FPS médio | De quanto a quanto |
|---|---|---|
| 13h | 178,7 | 175,5 a 181,8 |
| 22h | 163,5 | 160,8 a 165,6 |

### O download de verdade
Um jogo de 9,3 GB, 3 min 18 s, observado do pedido ao fim.
- **O manifesto quase não muda durante o download.** Ele foi gravado no começo (0,1%), na pausa (91,4%), na volta (88,8%) e no fim. Ler só ele deixa a barra parada.
- **A velocidade sai no `logs/content_log.txt`** cerca de 10 s depois do começo e depois a cada 60 s ("Current download rate"). A conta velocidade x tempo deu 86,3% quando a verdade era 91,4%.
- **O número pode cair** na volta de uma pausa, porque a Steam joga fora pedaços pela metade.
- **`Installed` vale 1 no registro desde o começo.** Só o bit 4 do `StateFlags` diz que o jogo está pronto.
- **`Updating` do registro** vira 0 na pausa e volta a 1. O `StateFlags` fica em 1026 nos dois casos.
- **Pausas de 1 a 4 s acontecem sozinhas** ("Priority"). Só uma pausa de mais de 15 s é do jogador.
- **Cancelar** apaga o manifesto em 2 a 4 s (visto em 5 cancelamentos antigos do log).
- **O tamanho da pasta não serve:** a Steam reserva o espaço todo no começo.
- **O que não foi observado:** uma pausa longa ao vivo (a do teste durou 1 s) e um download no Linux.

### A conta
- Os arquivos locais da Steam dão a conta inteira, os nomes e as tags, sem chave. As categorias bateram com as do hub em 195 de 195 jogos.
- Na conta do dono, as 24 casas cobrem 96,8% das horas de RPG.

## Decisões de arquitetura
- **O lugar do bairro é dado.** O `DistrictProfile` ganha `place: PlaceSpec` (vazio = o bairro mora na grade). O `PlaceSpec` traz a profundidade, a curva do caminho, o número de casas e a luz da porta (`lantern`). O código pergunta pelo dado, e nunca por "rpg".
  Descartado: pôr a vila dentro da fatia da grade. Com poucos jogos, a fatia tem 62 m, e a vila pede 182.
- **A planta da vila é uma conta sem nós (`VillagePlan`).** Entra a borda da cidade; saem o portão, a curva, os 24 lugares, o castelo e o começo da trilha. A mesma entrada dá sempre a mesma vila. Tudo o que precisa saber onde as coisas ficam pergunta a ela: a construção, o mapa, a rota, a busca e os testes.
- **A cidade só abre o vão.** O `SectorLayout` reserva a coluna do norte (o largo do portão), e a montanha recebe a borda somada à profundidade da vila. A vila inteira mora em `worlds/city/village/` e se monta aos pedaços (`build_next()`), como a montanha. O `city.gd` ganha poucas linhas.
- **A conta é um sistema novo, o autoload `OwnedGames`.** Por fora: `get_games()`, `get_game(app_id)`, `get_tags(app_id)` e o sinal `loaded`. Por dentro: um leitor do formato binário da Steam, numa thread, com cache em `user://cache/`, refeito só quando o arquivo da Steam muda.
  - Se o formato mudar, ele devolve só o disco, com um aviso no log. O hub abre igual, com menos casas.
  - O `SteamLibrary` continua sendo só o disco. Nada do que hoje usa `get_installed_games()` muda.
- **As instalações são outro sistema, o autoload `InstallWatch`.** Por fora: `request(app_id)`, `state_of(app_id)`, `progress_of(app_id)` e os sinais `state_changed` e `progress_changed`. Os estados são: nada, pedido, na fila, baixando, pausado e pronto.
  - Ele olha a pasta dos manifestos a cada 2 s, e assim vê também o download começado direto na Steam. Com o hub dormindo, para, e confere tudo ao acordar.
  - A porcentagem é a velocidade do log vezes o tempo, corrigida a cada gravação do manifesto. Ela nunca anda para trás e para em 99% até o bit 4 chegar. Sem velocidade ainda, o cartão diz só "Baixando". Parada em 99%, ele diz "Quase pronto".
  - Pedir, saber se está atualizando e achar o log passam pelo `SteamClient` (`autoload/platform/`).
- **O `GamePortal` ganha um estado (`READY`, `NOT_INSTALLED`, `INSTALLING`) e continua genérico.** Só o pronto carrega a porta. O apagado aceita segurar E, com o mesmo contrato do HUD que a estante já usa. O portal não sabe o que é casa, tabuleta nem robô.
- **A casa é uma casca (`VillageHouse`, uma `PortalShell`).** Ela escuta o estado do portal e troca a luz, a tabuleta, a neve e a fumaça na hora.
- **Os moradores são dado do mundo:** `user://village.json`, lido e gravado só por `VillageResidents`, com cada campo conferido. Arquivo quebrado vira lista nova, sem aviso ao jogador.
  - **A primeira lista:** os RPGs do disco, dos mais jogados aos menos, e depois os outros da conta. O mais jogado fica perto do portão.
  - **Um jogo do castelo que se instala** fica com a casa do apagado menos jogado, e este vai para a estante. A troca só é gravada quando o download termina. Se for cancelado, a tabuleta antiga volta.
  - **Com as 24 acesas,** o jogo do castelo abre direto da estante, e a equipe trabalha na porta do castelo.
  - **RPG novo na conta** ocupa uma casa de cenário, se houver; senão, vai para o castelo. Um jogo que saiu da conta e do disco deixa a casa vazia.
- **A equipe da luz é uma peça genérica (`components/light_crew/`).** Ela recebe um portal e segue o estado dele. Há um trio só na cidade. Os movimentos são código, sem esqueleto.
- **A estante sai da casa:** `LibraryShelf` vai para `components/` e recebe de fora a lista de jogos. A casa do jogador continua com o disco, e o castelo usa os que não têm casa.
- **As peças do kit entram com os materiais do hub** e se juntam em lotes (`MultiMesh`), um por área de uns 30 m. Cada casa liga só o que muda: a tabuleta, o vidro, o lampião e a fumaça.
- **O que sai** (só do RPG): os arcos, o letreiro néon flutuante, o pórtico néon e o terreno que crescia com as horas. O `ArchShell` continua: a Aventura e a Sobrevivência o usam (corrigido em 2026-12-27). **O que fica:** a neve, a montanha, a trilha com os estandartes dos jogos, a torre do mirante que cresce com as horas e a cabana no pé da trilha, atrás do castelo.

## Subetapas
A coordenadora dispara cada subetapa quando a anterior passa nos testes e nomeia a aba (`<trilha> · 26.N <assunto> (<modelo>)`). No máximo dois workers grandes ao mesmo tempo. A trilha A é o checkout principal, e a B, um worktree. As trilhas se juntam na `fase-26`, com a bateria completa a cada junção.

- **Trilha A (o mundo):** 26.1 → 26.3 → 26.5 → 26.8 → 26.9 → 26.10 → 26.14 → 26.15 → 26.16.
- **Trilha B (a Steam e a equipe):** 26.2 → 26.4 → 26.6 → 26.7 → 26.11 → 26.12 → 26.13.
- **As esperas:** a 26.5 espera a 26.3; a 26.7 espera a 26.2 e a 26.1; a 26.8 espera a 26.5, a 26.6 e a 26.7; a 26.10 espera a 26.7; a 26.12 espera a 26.4, a 26.8 e a 26.11; a 26.13 espera a 26.9 e a 26.10.

**Parte 1: por dentro (nada muda na tela)**
- [x] **26.1 A medida de antes e a planta da vila** — `8ce43c5`, 2026-12-27 (grande: planta · Opus, worker · high · trilha A)
  - Faz: mede a cidade de hoje no desktop (a base do "Pronto quando"). Cria o `PlaceSpec` e o `VillagePlan`. O `SectorLayout` aprende a reservar a coluna do norte. O perfil do RPG ainda não usa nada disso.
  - Arquivos: `profiles/place_spec.gd` e `worlds/city/village/village_plan.gd` (novos), `profiles/district_profile.gd`, `worlds/city/sector_layout.gd`, `tools/medir_desempenho.gd` (o trecho `MEDIDA_VILA`, que diz "sem vila" enquanto ela não existe).
  - Teste: `tests/check_village_plan.gd` (novo):
    - nas bordas dos anéis 1 a 5, 24 lugares que não se cruzam, não pisam no caminho e olham para ele;
    - o portão fica na mureta, e a trilha começa depois do castelo;
    - a mesma entrada dá a mesma planta. Com a reserva, nenhum bairro perde quarteirão; sem ela, `check_planta` e `check_sector_layout` continuam iguais.
  - Commit: `Fase 26.1: A planta da vila e a medida de antes`
- [x] **26.2 A conta inteira** — `7226a9f`, 2026-12-27 (grande: dado de fora, formato fechado · Opus, worker · high · trilha B · revisão de risco)
  - Faz: o leitor binário, o autoload `OwnedGames`, o cache e a queda para "só o disco". As categorias dos jogos fora do disco usam as tags locais, sem rede. A Steam de teste ganha uma conta inventada.
  - Arquivos: `autoload/vdf_binary.gd` e `autoload/owned_games.gd` (novos), `autoload/game_categories.gd`, `components/game_portal/game_info.gd`, `tools/gerar_steam_bateria.gd`, `tests/fixtures/steam_bateria/`, `project.godot`.
  - Teste: `tests/check_owned_games.gd` (novo): a conta inventada inteira; as ferramentas e os jogos escondidos ficam fora; arquivo cortado, vazio, com número gigante ou de versão desconhecida volta ao disco sem travar; o cache é refeito quando o arquivo muda.
  - Mede: o tempo da primeira leitura no desktop. Ela não pode segurar nenhum quadro.
  - Commit: `Fase 26.2: A conta inteira, lida dos arquivos da Steam`
  - **Correções da revisão (26.2.1, `49335c0`):** a cidade espera a conta antes de agrupar os jogos (de 89 a 120 ms, sem quadro a mais), o aviso da loja só conta quem ficou mesmo em "Outros", e o hub relê a conta ao acordar.
- [x] **26.3 As peças da vila** — `65c961f`, 2026-12-27 (grande: modelos e shader · Opus, worker · high · trilha A)
  - Faz: escolhe as peças do kit que a vila usa, reduz as texturas e aplica os materiais do hub, com a neve por cima. Monta uma casa a partir de largura, fundo, andares e semente. Cria a tabuleta (acesa e com geada), o lampião, a fumaça e o monte de neve.
  - Arquivos: `assets/quaternius/medieval_village/` (novo, com `LICENSE`), `worlds/city/village/village_kit.gd`, `worlds/city/village/village_house.gd` e dois shaders (novos), `README.md` (o crédito).
  - Teste: `tests/check_village_house.gd` (novo): as 24 combinações montam, a porta tem a medida de gente, nada passa do lugar da casa, a colisão fecha as paredes, e a pasta cabe em 12 MB.
  - Manual: uma folha com oito casas, acesas e apagadas, às 13h e às 22h.
  - Commit: `Fase 26.3: As peças da vila`
- [x] **26.4 O vigia das instalações** — `fc3c197`, 2026-12-27 (grande: contrato e dado de fora · Opus, worker · high · trilha B · revisão de risco)
  - Faz: o `InstallWatch`, com os seis estados e a porcentagem, e o pedido pelo `SteamClient`.
  - Arquivos: `autoload/install_watch.gd` (novo), `autoload/platform/steam_client.gd` e os backends dele, `project.godot`.
  - Teste: `tests/check_install_watch.gd` (novo), com o download real transformado em dado inventado:
    - do pedido ao pronto, com o erro da porcentagem dentro da meta;
    - pausa curta que não conta e pausa longa que conta; cancelamento; jogo que falha; download começado fora do hub;
    - atualização de um jogo já instalado, que continua pronto;
    - o hub que dorme no meio e acorda com o jogo pronto; o manifesto lido pela metade.
  - Commit: `Fase 26.4: O vigia das instalações`
  - **Correções da revisão (26.4.1, `8c5025c`):** um jogo que esperou na fila atrás da atualização de outro pulava para 99%. Um jogo instalado num disco novo já abre sem reabrir o hub (`SteamLibrary.reload_folders()`).

**Parte 2: a vila aparece**
- [x] **26.5 A vila no lugar** — `7560d85`, 2026-12-27 (grande: geometria e integração · Opus, worker · high · trilha A · revisão de risco)
  - Faz: o RPG sai da grade. Entram o largo, o portão na mureta, o caminho, os lampiões, as casas dos RPGs do disco com o portal, as casas de cenário e o castelo por fora, com a torre alta. A montanha, a trilha e a cabana recuam. Saem os arcos, o néon e os estandartes dos postes, que vão para o portão e o castelo.
  - Desempenho: lotes de uns 30 m e pinheiro que vira foto a 35 m, só na vila. Hoje a distância do `TreeModel` vale para a cidade toda, porque o material é um só; a vila precisa do seu. A foto da árvore passa a virar para o jogador (na sombra, continua como está).
  - Arquivos: `worlds/city/village/village.gd` e `worlds/city/village/village_castle.gd` (novos), `worlds/city/city.gd`, `worlds/city/tree_model.gd`, `worlds/city/tree_impostor.gdshader`, `profiles/districts/rpg.tres`, `profiles/biomes/montanha.tres`.
  - Teste: `tests/check_village.gd` (novo): 0, 1, 8 e 200 RPGs; o jogador anda da praça ao mirante sem parar em nada; a volta do jogo cai na mesma porta; trocar a qualidade refaz a montanha no lugar certo. Mais os testes da grade, do bioma, da montanha, da cabana e da escala, atualizados com o motivo escrito.
  - Manual: a volta da praça ao castelo, com fotos nas câmeras da rodada 2, e as árvores trocando na borda da tela, andando e girando a câmera.
  - Commit: `Fase 26.5: A vila entre a cidade e a montanha`
  - **Medida ao terminar** (Alta, 2560 x 1440, 200 jogos falsos, uma rodada por hora): cidade 187 FPS às 13h e 189 às 22h; vila 190 e 156. A medida que vale é a da 26.15.
- [x] **26.6 O portal com estado** — `f399e62`, 2026-12-27 (grande: contrato · Opus, worker · high · trilha B)
  - Faz: os três estados do `GamePortal`, segurar E na porta apagada e os textos do cartão ("Segure E para instalar", "Confirme na janela da Steam", "Baixando, cerca de 42%", "Download pausado").
  - Arquivos: `components/game_portal/game_portal.gd`, `components/game_portal/game_info.gd`, `components/portal_shell/portal_shell.gd`.
  - Teste: `tests/check_portal_state.gd` (novo): a porta apagada nunca abre o jogo, nem com o jogador parado nela; soltar o E no meio não pede nada; pedir duas vezes faz um pedido só; o pronto abre sem reabrir o hub. Conferir a 1ª e a 3ª pessoa, o controle e o HUD escondido.
  - Commit: `Fase 26.6: A porta acesa e a porta apagada`
- [x] **26.7 Os moradores** — `639f0bb`, 2026-12-27 (grande: dado salvo · Opus, worker · high · trilha B · revisão de risco)
  - Faz: quem mora em cada casa, a regra da troca e o arquivo salvo.
  - Arquivos: `worlds/city/village/village_residents.gd` (novo).
  - Teste: `tests/check_village_residents.gd` (novo): a primeira lista; mudar horas, desinstalar e reabrir não mexem em ninguém; a troca de um jogo do castelo, o cancelamento no meio e as 24 acesas; RPG novo; jogo que saiu da conta; arquivo quebrado, repetido ou com lixo.
  - Commit: `Fase 26.7: Os moradores da vila`
  - **Correções da revisão (26.7.1, `fb2dc1c`):** o disco cheio e um arquivo preso por outro programa não apagam mais a vila.
- [x] **26.8 A casa acesa e a casa apagada** — `94d5f88`, 2026-12-27 (grande: visual e integração · Opus, worker · high · trilha A)
  - Faz: as 24 casas com os moradores de verdade. A apagada tem geada, neve na porta, lampião frio e janela em brasa. A luz acende na hora em que o jogo fica pronto, sem reabrir o hub.
  - Arquivos: `worlds/city/village/village.gd`, `worlds/city/village/village_house.gd`.
  - Teste: `tests/check_village.gd` cresce: o estado do portal muda a casa na hora, nos dois sentidos, e nada sobra na cena depois de dez trocas.
  - Manual: fotos com 2, 12 e 24 acesas, às 13h e às 22h.
  - Commit: `Fase 26.8: As 24 casas, acesas e apagadas`
- [x] **26.9 O mapa, a rota e o metrô** — `0919e38`, 2026-12-27 (grande: contrato entre sistemas · Opus, worker · high · trilha A)
  - Faz: a vila no mapa e no minimapa, com o caminho, o castelo e um ponto por casa (cheio ou vazado). A rota segue as ruas até o portão e depois a curva. A estação do RPG fica no largo.
  - Arquivos: `worlds/city/city_map.gd`, `worlds/city/city_route_guide.gd`, `ui/map_view.gd`, `worlds/city/city.gd`.
  - Teste: `check_city_map`, `check_metro` e `check_search` crescem: da praça, de outro bairro, de dentro da vila e da cabana, a rota chega à porta certa sem atravessar casa nem mureta.
  - Manual: fotos do mapa com cidade pequena e com 200 jogos.
  - Commit: `Fase 26.9: A vila no mapa, na rota e no metrô`
  - **Correções da revisão da 26.5, feitas aqui:** com só RPGs instalados, a estação do bairro nascia embaixo da montanha; agora fica sempre no largo. A planta da vila caiu de 53 para 9,5 ms, e a primeira rota, de 15 para 3 ms (26.9.1, `f286667`).
- [x] **26.10 O castelo e a estante** — `f003379`, 2026-12-27 (grande: interior e integração · Opus, worker · high · trilha A)
  - Faz: o salão coberto na passagem do castelo, com tochas, e a estante nas paredes. A capa colorida abre o jogo, e a apagada pede a instalação.
  - Arquivos: `components/library_shelf/` (a estante muda de pasta), `worlds/home/` (passa a lista do disco), `worlds/city/village/village_castle.gd`.
  - Teste: `tests/check_castle.gd` (novo): a estante tem quem não tem casa, e só eles; a volta do jogo cai na frente dela; ela se refaz quando um morador muda. A estante da casa continua igual.
  - Commit: `Fase 26.10: O castelo e a estante`
  - **Em duas partes** (2026-12-27): a estante virou peça genérica, com a lista de fora e a capa apagada (`8fbac4d`), e já está na `fase-26`. O salão veio depois (`f003379`). A regra de segurar E para instalar mora no `InstallHold`, usada pela porta e pela estante.

**Parte 3: a equipe da luz**
- [x] **26.11 O robô lampião** — `162efbc`, 2026-12-27 (grande: modelo 3D · Opus, worker · high · trilha B)
  - Faz: o modelo do conceito A (corpo de lampião, barriga de vidro, cerca de 75 cm), a escada e a caixa de ferramentas. As peças que se mexem são malhas separadas. O desenho é do hub, sem copiar personagem nenhum.
  - Arquivos: `tools/blender/gerar_robo_lampiao.py` (novo), `assets/models/light_crew/` (novo).
  - Teste: `tests/check_light_crew_model.gd` (novo): as peças têm os nomes combinados, os pés tocam o chão, e cada arquivo cabe no orçamento.
  - Manual: uma folha com o robô de perto, de longe, de dia e de noite.
  - Commit: `Fase 26.11: O robô lampião`
- [x] **26.12 A equipe trabalha** — `a804ca2`, 2026-12-27 (grande: comportamento e integração · Opus, worker · high · trilha B · revisão de risco)
  - Faz: o trio chega andando quando o download começa. Um sobe a escada, um segura a lâmpada, e um cuida da caixa. A barriga enche com a porcentagem.
    - Na fila, só a escada e a caixa ficam na porta. Na pausa de mais de 15 s, eles sentam na neve e cochilam.
    - No fim, a luz acende, eles comemoram e vão embora. No cancelamento, guardam tudo e saem.
    - Com dois downloads, a equipe fica no que está baixando.
  - Arquivos: `components/light_crew/light_crew.gd` e `components/light_crew/crew_robot.gd` (novos), `worlds/city/village/village.gd`.
  - Teste: `tests/check_light_crew.gd` (novo): cada estado dá a cena certa, também com a ordem trocada, com o hub dormindo no meio e com a qualidade mudada; nada sobra na cena depois.
  - Manual: um vídeo curto com o download simulado, do começo ao fim.
  - Commit: `Fase 26.12: A equipe da luz`
  - **Em duas partes** (2026-12-27): a equipe sozinha (`6f81571`) e as correções da revisão (26.12.1, `f683016`: o trio podia travar no caminho) vieram antes. O encaixe na vila é o `0eed89b`, e a 26.12.2 (`a804ca2`) corrige a revisão dele: no castelo, a escada sobrava sem ninguém, e o segundo jogo da fila tirava a festa do primeiro.
- [x] **26.13 A busca acha a conta** — `314458a`, 2026-12-27 (pequena · Sonnet, worker · medium · trilha B)
  - Faz: a busca mostra todos os RPGs da conta, com os prontos primeiro e a marca "para instalar". O jogo do castelo leva ao castelo, e a estante abre na página dele.
  - Arquivos: `ui/game_search.gd`, `tests/check_search.gd`.
  - Teste: `check_search` cresce com um jogo de cada tipo, pelo teclado e pelo controle.
  - Commit: `Fase 26.13: A busca acha a conta inteira`

**Parte 4: o fechamento**
- [x] **26.14 O acabamento da vila** — `bf69224`, 2026-12-27 (grande: visual e som · Opus, worker · high · trilha A)
  - Faz: o encontro da neve com a rua, a mata larga dos dois lados, a vista da praça com a torre alta, o som (vento, sinos, lareira, os robôs), a Leve e a Média. As fotos são comparadas com as da rodada 2.
  - Arquivos: `worlds/city/village/`, `autoload/graphics_quality.gd`, `profiles/districts/rpg.tres`.
  - Teste: `check_village` nas três qualidades, dentro da matriz.
  - Manual: a folha final, às 13h, 17h30 e 22h.
  - Commit: `Fase 26.14: O acabamento da vila`
- [x] **26.15 A medida e os cortes** — `6993b54`, 2026-12-27 (grande: desempenho · Opus, worker · high · trilha A)
  - Faz: mede em 2560 x 1440, contra a base da 26.1. Se faltar FPS, corta nesta ordem: os pinheiros escondidos atrás das casas, a luz dos lampiões distantes e as casas de fundo. Se a tela for a virtual do acesso remoto (1920 x 1080), mede com `scaling_3d_scale` em 1,3333, que desenha o 3D em 2560 x 1440, e anota isso. Confere também o tempo de abertura e o tamanho do pacote.
  - Arquivos: `worlds/city/village/`, `autoload/graphics_quality.gd`.
  - Teste: `check_scale` com 200 jogos e as medidas no plano.
  - Commits: `Fase 26.15: A vila abre sem travar` (`6993b54`) e `Fase 26.15.1: O portão da trilha abre com a cabana` (`8f91324`).
  - **A medida final** (Alta, 3D em 2560 x 1440, 200 jogos falsos, mediana de três rodadas, contra a `82767de` no mesmo dia). As metas passaram, e nenhum corte foi feito:

    | Trecho | Hora | Antes | Agora |
    |---|---|---|---|
    | A vila, do portão ao castelo | 13h | não existia | 193 FPS |
    | A vila, do portão ao castelo | 22h | não existia | 162 FPS |
    | A caminhada pela cidade | 13h | 233 | 250 FPS (+7%) |
    | A caminhada pela cidade | 22h | 221 | 238 FPS (+8%) |
    | A abertura, com 200 jogos | | 8,6 s, pior quadro de 305 ms | 7,5 s, pior quadro de 93 ms |

    Parte do ganho da cidade vem de ela ter encolhido: os RPGs saíram dos quarteirões, e a borda veio de 176 para 138 m.
- [x] **26.16 O vídeo e o Release** — `e6c8750`, 2026-12-27 (pequena · coordenadora, com o Haiku nos textos)
  - Faz: o vídeo de 30 segundos, a bateria completa e a `--matriz`, o README, a ROADMAP e o Início. Depois do merge, o Release 0.26.0, com o exe do zip aberto e fotografado.
  - Commit: `Versão 0.26.0: A vila do RPG`
  - **O que a prova final achou, já consertado:**
    - **a câmera num computador lento** (`0a22cfe`): abaixo de 19 FPS, a mola do pouso explodia, e a tela virava só céu. Vinha da Fase 11 e apareceu no exe do zip, rodando a 4 FPS;
    - **as capas da estante** (`357d073`): o limite de tempo por quadro valia também para as que já estavam na memória;
    - **o teste da encosta** (`71e8fee`) apagava a montanha com a conta ainda rodando.

## Riscos
- **O formato da conta muda numa atualização da Steam.** A queda para "só o disco" é testada na 26.2. A vila fica com menos casas, e o hub abre igual.
- **O log da Steam muda de texto.** A porcentagem some e fica "Baixando"; o fim continua certo, porque vem do manifesto.
- **A folga de FPS é pequena.** A 26.5 já nasce com os lotes por área e com o pinheiro virando foto a 35 m, e mede ao terminar, em vez de esperar a 26.15. Os cortes ficam de reserva.
- **O `city.gd` é grande e muita coisa depende da grade.** A 26.1 separa a planta sem mudar a tela, e a 26.5 tem revisão de risco.
- **Trocar o que o jogador vê sem ele pedir.** A troca de morador só acontece quando ele instala um jogo do castelo, e é gravada no fim.
- **O dono usa o computador durante a fase.** Medida de FPS só roda com a máquina livre; se não der, a subetapa segue e a medida é refeita.
- **A tela cheia e a janela da Steam.** Se o hub em tela cheia tapar a janela, a 26.6 resolve sem minimizar o hub.

## Fora do escopo
- Instalar jogos e a equipe da luz nos outros bairros, e o néon e a tocha no lugar do lampião (o próximo bairro do [item 13](../ROADMAP.md#13-o-mundo-novo--feita-na-fase-26)).
- Amigos andando pela vila ([item 6](../ROADMAP.md#6-amigos-vivos)). O amigo que joga um RPG seu aparece na porta do jogo, acesa ou apagada. Se o jogo mora no castelo, ele fica ao lado da estante.
- Pausar, cancelar ou desinstalar por dentro do hub: isso continua na Steam.
- A conta pela Steam Web API, como segunda fonte.
- A conferência no notebook com Linux: fica no [dia de conferência](conferencia-desktop.md).

## O que baixar
**Nada novo.** O Medieval Village MegaKit (Quaternius, edição Standard, CC0) já está baixado, e o dono aprovou pôr no repositório só as peças usadas, com até 12 MB. Os robôs são feitos por script no Blender. Os sons vêm dos pacotes da Kenney que já estão em `assets/`.

## Decisões tomadas durante a fase
- 2026-12-26: **o dono abriu a fase** antes da semana de uso que a ROADMAP previa entre a 25 e a 26.
- 2026-12-26: **rodada 1 da entrevista** ("sim para todas"): a vila fora da grade; o jogo do castelo ganha a casa do apagado menos jogado; o robô lampião; um trio só, com fila, cochilo e saída; os sinais da porta de dia; o que fica das Fases 15 a 19; o castelo com salão e estante na passagem.
- 2026-12-26: **rodada 2** ("sim para todas"): o largo do portão e a torre alta; a janela em brasa na casa apagada (ajusta o "janelas sempre acesas"); a vila no mapa e na rota; a busca com a conta; uma estação no largo; segurar E com a janela da Steam por cima; casas de cenário para quem tem menos de 24; as peças do kit no repositório; o mínimo de 120 FPS com a ordem dos cortes.
- 2026-12-26: **a porcentagem é uma estimativa** corrigida pelo manifesto, porque a Steam não grava o andamento durante o download. O cartão diz "cerca de".
- 2026-12-26: **a pesquisa na web confirmou a estimativa pelo log.** Provada em 119 trechos de download antigos do log do dono: metade erra até 1 ponto, 85% ficam dentro de 10, e nenhuma se adianta mais de 10. Nas 12 pausas, em que a verdade é conhecida, o pior erro foi de 5,9 pontos. Descartadas:
  - o tamanho da pasta `downloading` ([FamiDrive](https://github.com/anultravioletaurora/FamiDrive/pull/59)): neste PC a Steam reserva o espaço todo no começo;
  - o número exato da interface da Steam ([Millennium/Decky](https://app.unpkg.com/@steambrew/client@5.5.0/files/build/globals/steam-client/Downloads.d.ts)): exige modificar a Steam do dono;
  - a [API oficial](https://partner.steamgames.com/doc/api/ISteamApps): só informa o andamento de DLC.
- 2026-12-26: **o dono aprovou o plano e a nova ordem dos cortes,** que mudou depois da medida. A sombra dos lampiões saiu da lista, porque o protótipo já não a tinha, e os pinheiros vieram para a frente.
- 2026-12-27: **a montanha recua junto com a vila** (achado da 26.1). O raio de fora do terreno é fixo, de 370 m, e a montanha sumiria a partir do anel 3. Ele passa a ser a borda mais a profundidade da vila mais 215 m, como no protótipo. Entra na 26.5.
- 2026-12-27: **as tags da conta valem também para os jogos do disco,** quando a loja não respondeu (26.2). Sem isso, um RPG recém-instalado cairia em "Outros" até a resposta chegar, e perderia a casa na hora de acender.
- 2026-12-27: **duas contas da Steam no mesmo PC** ficam como limite conhecido: o arquivo dos pacotes é da máquina, e não se sabe se ele mistura as contas.

- 2026-12-27: **o jogo que fica pronto não relê a lista de jogos inteira** (26.4.1). O vigia só relê as pastas da Steam. Reler tudo sumiria com o amigo que joga um jogo ainda sem prédio, e tiraria o nome da porta de um jogo desinstalado. A 26.8 acende a casa pelo vigia, e o `city.gd` passa a perguntar "existe um portal com este jogo?".
- 2026-12-27: **o arco sai só do RPG.** O plano mandava apagar o `ArchShell` por ficar sem uso, mas a Aventura e a Sobrevivência também têm arcos, por escolha do dono de 2026-11-15. Ele fica até esses bairros ganharem a arquitetura própria.
- 2026-12-27: **a trilha da montanha mudou de forma** (26.5). Recuada, ela deixava o mirante sem plataforma. O começo plano passou de 8 para 18 m, e o ângulo mínimo do mirante caiu de 18 para 12 graus.
- 2026-12-27: **as peças miúdas da vila somem a mais de 120 m** (26.5): molduras, venezianas e caixotes pesavam vistos da cidade.
- 2026-12-27: **os robôs e a estante foram adiantados,** nas partes que não dependem da vila, para a fase andar em paralelo.
- 2026-12-27: **a primeira lista de moradores espera as horas lidas** (revisão da 26.7). Sem as horas, a ordem sairia errada e ficaria assim para sempre. É a 26.8 que cuida disso.
- 2026-12-27: **a busca lista também as portas apagadas,** porque elas são portas da cidade. A marca "para instalar" vem na 26.13.
- 2026-12-27: **"N jogos perto", no metrô, conta só os jogos prontos.** Entra na 26.10.
- 2026-12-27: **a vila existe quando há RPG no disco ou na conta** (26.8.1, `5bc30d7`). Antes ela só nascia com um RPG instalado, e quem mais precisa das portas de instalar ficava sem ela. Sem RPG nenhum, nem na conta, ela não existe.
- 2026-12-27: **o amigo que joga um RPG do castelo fica ao lado da estante,** e não na praça. O mural da casa leva até lá.
- 2026-12-27: **"onde fica este jogo" tem uma resposta só:** `Village.find_game()`, usada pela busca, pelo mural, pelos amigos e pela volta do jogo.

## Limites conhecidos
Achados nas revisões, provados, e aceitos por serem raros ou pequenos:
- **A internet cai no meio do download:** a barra pode ficar adiantada por até 65 s de download e parada até a verdade alcançá-la. Ela nunca passa de 99% sem o jogo estar pronto.
- **Cancelar e pedir de novo com o hub dormindo:** a barra herda a porcentagem antiga.
- **Um jogo pronto num disco externo que foi desligado,** instalado de novo em outro disco com o hub aberto: continua "pronto" até reabrir o hub.
- **Duas janelas normais do hub ao mesmo tempo:** vale a lista de moradores da última que gravar. Nenhum jogo se perde.
- **Um programa que deixa abrir o `village.json`, mas tranca a leitura:** a vila faria uma lista nova. Não foi testado.
- **Trocar a qualidade no menu** refaz a montanha na hora, mas a quantidade de árvores e de luzes da vila só muda ao reabrir o hub.
- **O robô da escada,** com o jogador parado bem entre ele e o pé dela, às vezes sobe deslizando (3 de 150 lugares testados).
- **Um jogo que sai da conta no meio do download:** a equipe some na hora, sem ir embora andando.
- **Mais de quatro amigos no salão** formam uma segunda fileira, que entra um pouco no caminho.
- **Se a leitura da conta falhar e não houver RPG no disco,** a vila não aparece até reabrir o hub.
- **Nada foi visto no Linux de verdade:** o download, a pausa e o registro da Steam foram testados só com pastas inventadas.

## Decisões que esperam você
Nenhuma impede a fase. Vale a regra de hoje até você responder.
- **A casa de um jogo que some da conta.** Respondido em 2026-12-27: ela fica vazia, como hoje, e o próximo RPG novo pode ocupá-la. Falta confirmar um caso: o jogo que some só por um dia (outra conta entrou na Steam, por exemplo) e volta. Hoje ele pode voltar em outra casa. Sugestão: a casa fica vazia, mas continua dele até alguém ocupar.

## Checklist de teste manual (fim da fase)
1. Abra o hub e saia na praça. Ao norte, você vê o largo, o portão e a torre do castelo.
2. Ande pelo caminho até o castelo, de dia e às 22h. Aponte de longe uma casa acesa e uma apagada: dá para saber qual é qual.
3. Entre numa casa acesa: o jogo abre. Feche o jogo: você volta à mesma porta.
4. Pare numa porta apagada: nada abre. Segure E: a janela da Steam aparece. Feche a janela: nada muda.
5. Segure E de novo e confirme. Os robôs chegam, e a barriga deles enche.
6. Pause o download por meio minuto: eles cochilam. Continue: eles acordam.
7. Espere o fim: a luz acende, eles comemoram, e a porta abre o jogo.
8. No castelo, passe as páginas da estante e instale um jogo dali. Ele ganha uma casa na vila.
9. Abra o mapa (M): a vila está lá, com os pontos cheios e vazados. Busque um jogo do castelo (Tab) e siga a faixa.
10. Feche e abra o hub: cada jogo continua na mesma casa.
11. Uma noite jogando: abra os seus jogos de RPG só pela vila.
