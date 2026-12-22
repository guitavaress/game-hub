# Mapa dos scripts

> gerado por tools/gerar_mapa.sh; não edite à mão.

## autoload/

- `autoload/app_config.gd` — AppConfig: lê as preferências do usuário em user://config.cfg (autoload).
- `autoload/app_launcher.gd` — AppLauncher: abre um app comum (navegador, terminal...) e percebe quando ele
- `autoload/app_library.gd` — AppLibrary: a lista dos programas instalados (autoload), a "estante de apps".
- `autoload/app_sessions.gd` — AppSessions: liga "app aberto" a "janela do compositor" (autoload, Fase 14.21)
- `autoload/desk_layout.gd` — O ARRANJO DAS JANELAS nos monitores da mesa (Fase 14.29). GDScript puro, sem
- `autoload/desktop_app.gd` — Ficha de um programa instalado (um app comum, não um jogo da Steam).
- `autoload/feedback_report.gd` — Resumo local: só lê os campos permitidos; nunca envia nem grava dados.
- `autoload/friends_service.gd` — FriendsService: descobre quais amigos da Steam estão online e o que jogam (autoload).
- `autoload/game_art.gd` — GameArt: arranja a imagem de capa de cada jogo (autoload).
- `autoload/game_categories.gd` — GameCategories: decide a CATEGORIA de cada jogo (autoload).
- `autoload/game_launcher.gd` — GameLauncher: abre jogos pela Steam e percebe quando eles fecham (autoload).
- `autoload/graphics_quality.gd` — As três qualidades do 3D (ajudante estático, NÃO é autoload):
- `autoload/hub_window.gd` — HubWindow: cuida da JANELA do hub (autoload).
- `autoload/input_device.gd` — QUAL APARELHO ESTÁ EM USO (Fase 12.7): teclado e mouse, ou controle (Xbox).
- `autoload/meeting.gd` — Meeting: o encontro com os amigos (Fase 21, autoload).
- `autoload/meeting/meeting_protocol.gd` — O protocolo do encontro (Fase 21.3): o formato de cada pacote e a conferência
- `autoload/meeting/meeting_session.gd` — A lógica do encontro (Fase 21.3): abrir a casa, entrar, sair e quem está
- `autoload/meeting/meeting_transport.gd` — O transporte do encontro (Fase 21.3): o "cano" por onde os pacotes passam.
- `autoload/meeting/meeting_transport_enet.gd` — O transporte do encontro na mesma rede (Fase 21.3), pelo ENet que vem com a
- `autoload/platform/app_compositor.gd` — AppCompositor: a ÚNICA porta para o compositor Wayland do hub (Fase 14, parte 2).
- `autoload/platform/autostart.gd` — Abrir o hub sozinho quando a sessão começa (Fase 14.10), e a linha do atalho
- `autoload/platform/desktop_apps.gd` — DesktopApps: a ÚNICA porta para perguntar "quais programas estão instalados?".
- `autoload/platform/desktop_apps_backend.gd` — O "contrato" de cada sistema para listar os programas instalados.
- `autoload/platform/desktop_apps_linux.gd` — Os programas no Linux: lê os arquivos .desktop das pastas do padrão XDG.
- `autoload/platform/desktop_apps_windows.gd` — Os programas no Windows: os atalhos (.lnk) do Menu Iniciar.
- `autoload/platform/omarchy_binds.gd` — Os ATALHOS DO OMARCHY (Fase 14.30): o que o Hyprland faria com cada combinação
- `autoload/platform/steam_client.gd` — SteamClient: a ÚNICA porta para perguntar coisas à Steam deste computador.
- `autoload/platform/steam_client_backend.gd` — O "contrato" que cada sistema operacional cumpre para falar com a Steam.
- `autoload/platform/steam_client_linux.gd` — A Steam no Linux: arquivos da pasta da Steam e os processos em /proc.
- `autoload/platform/steam_client_test_library.gd` — A Steam de TESTE (Fase Ambiente, E.9): uma pasta fixa no lugar da Steam do PC.
- `autoload/platform/steam_client_windows.gd` — A Steam no Windows: tudo vem do registro (via WinRegistry) e do tasklist.
- `autoload/platform/system_info.gd` — SystemInfo: a ÚNICA porta para perguntar "como está o computador?"
- `autoload/platform/system_info_backend.gd` — O "contrato" de cada sistema para contar o estado do computador:
- `autoload/platform/system_info_linux.gd` — O estado do computador no Linux (Omarchy):
- `autoload/platform/win_registry.gd` — Ajudante para ler valores do Registro do Windows.
- `autoload/platform/window_host.gd` — Quem esconde e mostra a JANELA do hub quando um jogo abre e fecha.
- `autoload/platform/window_host_hyprland.gd` — A janela do hub no Hyprland (Linux), usando workspaces pelo "hyprctl":
- `autoload/steam_friend.gd` — Ficha de um amigo da Steam, como a Web API descreve (GetPlayerSummaries).
- `autoload/steam_game.gd` — Ficha de um jogo instalado, lida do appmanifest_<appid>.acf.
- `autoload/steam_library.gd` — SteamLibrary: lê os jogos instalados neste PC (autoload).
- `autoload/store_info.gd` — StoreInfo: busca na loja da Steam as TAGS e os endereços das CAPAS dos jogos (autoload).
- `autoload/system_status.gd` — SystemStatus: o estado do computador (bateria, rede, volume) para quem
- `autoload/vdf.gd` — Leitor de arquivos VDF/ACF da Steam (o formato "KeyValues" da Valve).
- `autoload/voice.gd` — Voice: a voz no encontro (Fase 21.8, autoload).
- `autoload/voice/voice_capture.gd` — A CAPTURA DA VOZ (Fase 21.8): abre e fecha o microfone, comprime a fala e
- `autoload/voice/voice_speaker.gd` — O ALTO-FALANTE DE UMA PESSOA (Fase 21.8): toca a voz dela no lugar onde ele

## components/

- `components/ambient_emitter/ambient_emitter.gd` — Som ambiente em 3D: ouvido de perto e sumindo com a distância.
- `components/ambient_emitter/category_ambience.gd` — "Categoria de jogo -> som ambiente".
- `components/avatar/avatar_body.gd` — O CORPO de um avatar (Fase 13.6): carrega o modelo, deixa com a altura certa,
- `components/camera_block/camera_block.gd` — VOLUME SÓ DA CÂMERA (Fase 20.5). Há enfeites que o jogador atravessa (ou nem
- `components/camera_finish/camera_finish.gd` — O acabamento de câmera (Fase 22.4): vinheta, grão animado e franja de cor
- `components/desk_monitor_3d/desk_monitor_3d.gd` — UM MONITOR DA MESA (Fase 14.28): uma Screen3D que mostra uma SAÍDA do
- `components/desk_monitor_3d/desk_monitor_source.gd` — FONTE DE MONITOR (Fase 14.28): o que um monitor da mesa (DeskMonitor3D)
- `components/desk_monitor_3d/desk_monitor_view.gd` — O CONTEÚDO de um monitor da mesa (Fase 14.19, 14.28): desenha a imagem da
- `components/elevator/elevator.gd` — O ELEVADOR (Fase 23.3): uma peça genérica, com duas cabines iguais. Ele não
- `components/elevator/elevator_cab.gd` — UMA CABINE DO ELEVADOR (Fase 23.3): a caixa onde o jogador entra, com as
- `components/friend_npc/friend_npc.gd` — Um amigo da Steam "em pessoa", como HOLOGRAMA: um corpo de gente (modelo
- `components/game_portal/game_info.gd` — O CARTÃO de um jogo (Fase 9.4): nome, bairro, horas, última vez e amigos.
- `components/game_portal/game_portal.gd` — GamePortal: qualquer lugar do mundo que "é" um jogo.
- `components/library_stats/library_stats.gd` — Os NÚMEROS da biblioteca (Fase 13.5): horas totais, os mais jogados, horas
- `components/portal_shell/arch_shell.gd` — Casca de ARCO (Fase 7.4): um arco de pedra simples na frente do espaço, com
- `components/portal_shell/portal_shell.gd` — O "INVÓLUCRO" da porta de um jogo (Fase 7.4): o que se vê em volta do
- `components/remote_avatar/remote_avatar.gd` — O AVATAR DE OUTRA PESSOA (Fase 21.4): mostra o corpo de quem está num encontro.
- `components/screen_3d/screen_3d.gd` — TELA 3D CLICÁVEL (Fase 9): um quadro no mundo que mostra uma interface 2D
- `components/transit_stop/transit_stop.gd` — PARADA de transporte (Fase 8): a lógica de uma estação de metrô, sem a
- `components/travel_door/travel_door.gd` — PORTA DE VIAGEM (Fase 9): olhar para ela e apertar E leva o jogador a outro
- `components/window_view/window_view.gd` — A VISTA DE VERDADE de uma janela (Fase 17.3): um "retrato" do mundo, tirado
- `components/window_view/window_view_point.gd` — O PONTO DE VISTA que um mundo oferece às janelas (Fase 17.3).

## player/

- `player/camera_feel.gd` — O "peso" da câmera em primeira pessoa (Fase 11.2): balanço ao andar, afundada
- `player/player.gd` — Jogador em primeira ou terceira pessoa.
- `player/player_avatar.gd` — O SEU CORPO (Fase 20.3): o "rig" do jogador, filho do Player (criado por

## ui/

- `ui/avatar_panel.gd` — O PAINEL DO PROVADOR (Fase 13.11): aparece à direita da tela quando o jogador
- `ui/compass.gd` — BÚSSOLA (Fase 8): uma faixa no topo da tela com os pontos cardeais (N, L,
- `ui/controls_hint.gd` — Cartão de controles da PRIMEIRA VEZ (Fase 10.7): uma faixa no pé da tela
- `ui/district_title.gd` — Título ao entrar num BAIRRO (Fase 11.11): o nome grande, na cor néon, e
- `ui/door_charge.gd` — O que aparece enquanto o jogador espera na porta de um jogo (1,5 s):
- `ui/feedback_view.gd` — Conteúdo para o menu de pausa. O hospedeiro cuida da pausa e do mouse.
- `ui/game_screen.gd` — Tela de um jogo, mostrada por cima de tudo (dentro da "cortina" do ScreenFade)
- `ui/game_search.gd` — Busca de jogos (Tab): um campo de 500 px no alto da tela e, embaixo, os
- `ui/hub_fonts.gd` — Fontes do hub (Barlow, licença OFL, em assets/fonts/barlow).
- `ui/hub_theme.gd` — O TEMA DO HUB (Fase 12): um lugar só para as cores, as fontes, os tamanhos e
- `ui/hud.gd` — HUD mínimo e discreto, montado por código:
- `ui/key_hint.gd` — TECLAS DESENHADAS QUE TROCAM (Fase 12.7): uma dica como "back" mostra "Esc"
- `ui/map_view.gd` — Desenha a PLANTA do mundo vista de cima (Fase 8.5), a partir do que o mundo
- `ui/meeting_view.gd` — A aba "Encontro" do menu de pausa (Fase 21.6): convidar e visitar amigos.
- `ui/mic_badge.gd` — O aviso do microfone aberto (Fase 21.8.1), no canto de baixo à direita (o menu e as telas usam a esquerda): uma
- `ui/pause_menu.gd` — Menu de pausa (Esc): um painel de 580 px à esquerda, com a cidade atrás
- `ui/screen_fade.gd` — ScreenFade: uma "cortina" preta por cima de tudo (autoload).
- `ui/settings_view.gd` — As configurações do hub: três abas (Som e vídeo, Controles, Amigos) com os
- `ui/splash_screen.gd` — Abertura: enquanto a cidade monta, a câmera olha o céu (na hora certa) e
- `ui/toast.gd` — Um AVISO do HUD: painel escuro com uma barrinha colorida à esquerda, um
- `ui/transit_panel.gd` — PAINEL DE LINHAS do metrô (Fase 8.6): abre quando o jogador pisa na entrada
- `ui/world_map.gd` — MAPA GRANDE (tecla M, Fase 8.5): a planta inteira do mundo, com os nomes

## worlds/

- `worlds/city/biome/backdrop_terrain.gd` — A montanha de fundo de um bairro (Fase 15.9), atrás da mureta, na cunha
- `worlds/city/biome/biome_atmosphere.gd` — Névoa e som de fundo de um bioma, sem conhecer a cidade que o montou.
- `worlds/city/biome/biome_builder.gd` — O bioma de um bairro na cidade (Fase 15.6). A cidade só chama isto quando o
- `worlds/city/biome/biome_scatter.gd` — Pinheiros e rochas espalhados no bairro de um bioma (Fase 15.7).
- `worlds/city/biome/campfire.gd` — Uma fogueira de pedra e lenha (Fase 17.7; o modelo é do Blender desde a
- `worlds/city/biome/heightfield.gd` — As alturas da montanha de fundo (Fase 15.8): só contas, nenhum nó.
- `worlds/city/biome/lookout_deck.gd` — O mirante (Fase 15.10; um destino desde a 17.8). No disco plano do alto da
- `worlds/city/biome/lookout_telescope.gd` — A luneta de latão do mirante (Fase 17.8; o modelo é do Blender:
- `worlds/city/biome/mountain_trail.gd` — O traçado da trilha da montanha (Fase 15.8): só contas, nenhum nó.
- `worlds/city/biome/terrain_collision.gd` — Colisão limitada ao retângulo da trilha/mirante, com a geometria desenhada.
- `worlds/city/biome/terrain_mesh.gd` — A malha da montanha (Fase 15.8), em pedaços de ~64 m: só contas, nenhum nó.
- `worlds/city/biome/trail_banner.gd` — Estandarte de tecido com a capa: sem luz própria, física ou processamento.
- `worlds/city/biome/trail_dressing.gd` — Os limites e a sinalização da trilha da montanha (Fase 15.9.3):
- `worlds/city/biome/trail_models.gd` — Os modelos da trilha feitos no Blender (Fase 17.7.1): a fogueira, o
- `worlds/city/biome/trail_props.gd` — Peças da trilha da montanha (Fase 17.7), sem nó: pedras irregulares prontas
- `worlds/city/building_variant.gd` — O "jeito" de cada prédio da cidade, sorteado pelo App ID do jogo (o mesmo
- `worlds/city/city.gd` — Mundo 1: a cidade, gerada a partir da biblioteca Steam.
- `worlds/city/city_building.gd` — Prédio de um jogo na cidade:
- `worlds/city/city_decor.gd` — Decoração da cidade: calçadas, faixas das ruas, postes, praças de bolso,
- `worlds/city/city_layout.gd` — Matemática da grade de ruas da cidade: só contas, nenhum nó.
- `worlds/city/city_map.gd` — A PLANTA da cidade como dado (Fase 8): quem ocupa cada quarteirão, onde
- `worlds/city/city_route_guide.gd` — Faixa de luz no chão até a porta de um jogo (busca com Tab).
- `worlds/city/day_night.gd` — Dia e noite seguindo o RELÓGIO do PC.
- `worlds/city/district_gate.gd` — Pórtico de entrada de um bairro: dois pilares de metal nas calçadas e uma
- `worlds/city/district_landmarks/adventure_lighthouse.gd` — Bairro Aventura: um farol. Torre afinada com faixas de néon, galeria, lanterna
- `worlds/city/district_landmarks/casual_wheel.gd` — Bairro Casual e Festa: uma roda-gigante girando devagar. Duas pernas em A
- `worlds/city/district_landmarks/chess_king.gd` — Bairro Estratégia: o rei do xadrez, gigante, de concreto claro com um filete
- `worlds/city/district_landmarks/district_landmark.gd` — Base dos marcos dos bairros (Fase 11.6): um ponto alto que se vê de longe, no
- `worlds/city/district_landmarks/holo_antenna.gd` — Bairro Outros: uma antena com dois anéis holográficos de néon girando em
- `worlds/city/district_landmarks/neon_die.gd` — Bairro Cartas: um dado gigante de néon girando devagar, inclinado, em cima de
- `worlds/city/district_landmarks/radio_tower.gd` — Bairro Ação: uma torre de rádio. Mastro fino que afina para o alto, com faixas
- `worlds/city/district_landmarks/rpg_tower.gd` — Bairro RPG e Fantasia: uma torre de castelo (fuste de pedra escura, frestas
- `worlds/city/district_landmarks/rusty_water_tank.gd` — Bairro Sobrevivência e Terror: uma caixa d'água enferrujada, alta, sobre
- `worlds/city/district_landmarks/sports_floodlights.gd` — Bairro Esportes: uma torre de refletores de estádio. Um mastro de concreto
- `worlds/city/district_props/action_screens.gd` — Bairro Ação: telões de LED nas quinas dos prédios (3 x 6 m, virados 45°
- `worlds/city/district_props/address_totem.gd` — Totem de endereço: o enfeite padrão de qualquer bairro que não tenha um
- `worlds/city/district_props/adventure_lanterns.gd` — Bairro Aventura e Mistério: os postes do quarteirão viram LAMPIÕES A GÁS
- `worlds/city/district_props/card_marquee.gd` — Bairro Cartas: moldura de lâmpadas em volta do painel de cada prédio, como
- `worlds/city/district_props/construction_site.gd` — Bairro Simulação e Construção: uma OBRA. No prédio mais alto do quarteirão
- `worlds/city/district_props/district_props.gd` — Identidade dos bairros: cada bairro ganha UM elemento seu, feito só com
- `worlds/city/district_props/rpg_banners.gd` — Bairro RPG e Fantasia: um estandarte de tecido escuro (1 x 3 m) preso em cada
- `worlds/city/district_props/sports_scoreboard.gd` — Bairro Esportes: um placar de LED (matriz de pontos) sobre a rua, com o
- `worlds/city/district_props/strategy_table.gd` — Bairro Estratégia: uma MESA HOLOGRÁFICA de 4 x 4 m, como a mesa de guerra de
- `worlds/city/district_props/string_lights.gd` — Bairro Casual e Festa: VARAL DE LÂMPADAS. Fios em curva ("barriga" de 0,8 m)
- `worlds/city/district_props/terror_mood.gd` — Bairro Sobrevivência e Terror: o néon dos prédios FALHA (apaga e pisca em
- `worlds/city/district_sector.gd` — Plano espacial de um bairro. O primeiro bloco recebe o pórtico.
- `worlds/city/district_sign.gd` — Letreiro de um bairro: o nome em néon sobre uma PLACA grafite, com um filete
- `worlds/city/district_weather.gd` — O que CAI num lugar quando o mundo chove (Fase 7.6; chuva refeita na 19.5;
- `worlds/city/home_cabin.gd` — A CABANA POR FORA (Fase 23.8): o prédio da casa da cabana, visto de fora, no
- `worlds/city/home_tower.gd` — A TORRE DA CASA (Fase 23.4): o prédio da casa do loft, visto de fora, na
- `worlds/city/metro_entrance.gd` — Estação de METRÔ da cidade (Fase 8): a BOCA da estação em volta de uma
- `worlds/city/plaza_clock_tower.gd` — A torre do relógio da praça (Fase 11.5): o ponto alto que se vê de longe.
- `worlds/city/sector_layout.gd` — Planta da cidade em SETORES (Fase 15.3): cada bairro ganha uma fatia que vai
- `worlds/city/skyline.gd` — O horizonte da cidade: um anel de silhuetas de prédios a 400 m, que cobre
- `worlds/city/street_light.gd` — Poste de rua moderno, feito por código: haste fina de metal escuro, braço
- `worlds/city/street_sign.gd` — Placa de rua presa num poste de esquina: nome curto do bairro em branco
- `worlds/city/tree_impostor.gd` — As árvores "impostoras": só um retângulo com a foto da árvore
- `worlds/city/tree_model.gd` — Árvores de VERDADE de perto e a foto delas de longe (Fase 19.2; em uso desde a 19.3).
- `worlds/city/weather_director.gd` — O TEMPO da cidade (Fase 19.6): um só para o mundo todo. Ele decide se está
- `worlds/home/computer_desk.gd` — A MESA DO COMPUTADOR da casa: uma mesa larga com TRÊS MONITORES (Fase 14.25),
- `worlds/home/friends_wall.gd` — O MURAL DOS AMIGOS (Fase 9.5): um cartão por amigo online (foto, nome,
- `worlds/home/home.gd` — A CASA (Fase 9): o loft onde o jogador mora. É uma cena própria e não
- `worlds/home/home_decor.gd` — O ENFEITE de um tema da casa (Fase 13): os móveis de enfeite e as luminárias
- `worlds/home/home_materials.gd` — Os materiais da casa (Fase 9.9), num lugar só: a casa e os móveis usam os
- `worlds/home/home_mirror.gd` — O ESPELHO da casa (Fase 13.10): você se vê nele, com o avatar escolhido.
- `worlds/home/home_models.gd` — Os modelos da casa feitos no Blender (Fase 17.9.2): a poltrona e a lareira
- `worlds/home/home_plants.gd` — Plantas em vaso feitas por código (Fase 17.4), sem modelo baixado. Cada
- `worlds/home/home_settings_view.gd` — A aba "CASA" do menu de pausa (Fase 13.8; veio do computador na 14.25): tema, posição dos móveis e as cores
- `worlds/home/home_shapes.gd` — Formas feitas por código para os móveis e objetos da casa (Fase 17.4), sem
- `worlds/home/home_visit.gd` — A CASA RECEBE VISITA (Fase 21.5): liga a casa ao encontro (o autoload Meeting).
- `worlds/home/library_shelf.gd` — A ESTANTE (Fase 9.4): a biblioteca da Steam vira caixas numa parede da casa.
- `worlds/home/stats_wall.gd` — O QUADRO DE ESTATÍSTICAS (Fase 13.7): a sua história de jogador na parede.
- `worlds/home/system_panel.gd` — O PAINEL DO SISTEMA (Fase 14.9): um painel fixo na parede norte, acima do
- `worlds/home/system_settings_view.gd` — A aba "SISTEMA" do menu de pausa (Fase 14.10; veio do computador na 14.25), só onde dá (no Linux):
- `worlds/home/themes/cabin_decor.gd` — O enfeite da CABANA (Fase 13.12): a lareira de pedra, com fogo que tremula,
- `worlds/home/themes/loft_decor.gd` — O enfeite do LOFT (Fase 9.9, virou tema na 13.2): três pendentes quentes nas

## profiles/

- `profiles/ambience_spec.gd` — Um som ambiente de um bairro (parte do DistrictProfile, Fase 7.2).
- `profiles/avatar_catalog.gd` — O CATÁLOGO do provador (Fase 13.11): as cores prontas de cada parte do
- `profiles/avatar_spec.gd` — O AVATAR como dado (Fase 13.6): qual corpo e a cor de cada parte. Vale para
- `profiles/biome_spec.gd` — Aparência e ambiente de um bioma. O perfil só guarda dados.
- `profiles/day_cycle_spec.gd` — O DIA como uma lista de momentos (Fase 19.4): madrugada, nascer do sol,
- `profiles/day_moment.gd` — Um MOMENTO do dia (Fase 19.4): a hora e como a cidade fica nela (o sol, o
- `profiles/district_profile.gd` — O PERFIL de um bairro: tudo o que muda de um bairro para outro, como dado
- `profiles/home_catalog.gd` — O CATÁLOGO da casa (Fase 13): os temas, as disposições dos móveis e as
- `profiles/home_layout.gd` — Uma DISPOSIÇÃO pronta dos móveis da casa (Fase 13): em qual lugar fixo da
- `profiles/home_profile.gd` — O PERFIL de um tema da casa (Fase 13): tudo o que muda de um tema para outro
- `profiles/home_surface.gd` — Uma SUPERFÍCIE da casa (Fase 13): de que é feito o chão, a parede, o teto...
- `profiles/profiles.gd` — Profiles: a porta de entrada para os perfis (Fase 7). NÃO é um autoload:
- `profiles/scatter_spec.gd` — Uma família de elementos espalhados. Alturas e folgas em metros.
- `profiles/terrain_spec.gd` — Dimensões em metros e materiais do terreno. Não conhece o gerador do mundo.
- `profiles/weather_spec.gd` — Como um lugar mostra o tempo do mundo (parte do DistrictProfile, Fase 7.6, e
- `profiles/world_profile.gd` — Um MUNDO: a lista dos bairros, em ordem (Fase 7). Hoje existe um só, a

## tools/

- `tools/ajustar_bioma_postes.gd` — Põe a força dos postes (street_light_scale) no bioma da montanha (15.13.5),
- `tools/amostra_arvore.gd` — As árvores DE PERTO (Fase 19.2, a amostra; 19.3: as duas espécies do jogo).
- `tools/capturar_casa.gd` — Tira as CAPTURAS da casa por pontos (Fase 17.1b). Rode COM JANELA:
- `tools/capturar_corpo.gd` — Tira as CAPTURAS do seu corpo em primeira pessoa (Fase 20.3). Diferente do
- `tools/capturar_pontos.gd` — Tira as CAPTURAS dos pontos de vista de referência de um bairro (Fase 15:
- `tools/capturar_terceira.gd` — Tira as CAPTURAS da terceira pessoa (Fase 20.4), pela CÂMERA DO JOGADOR (a
- `tools/checar_scripts.gd` — Confere se cada .gd passado compila (sintaxe e tipos), com os autoloads e os
- `tools/folha_capturas.gd` — Junta várias capturas numa folha só, em grade, para o agente ler uma imagem
- `tools/gerar_avatar_catalogo.gd` — Gera profiles/avatar_catalog.tres (Fase 13.11) pela própria Godot, para não
- `tools/gerar_bioma.gd` — Gera os biomas como dado (profiles/biomes/<id>.tres), uma função por bioma.
- `tools/gerar_cabana.gd` — Gera profiles/homes/cabana.tres (Fase 13.12) pela própria Godot, do zero,
- `tools/gerar_ciclo_do_dia.gd` — Gera o dia em momentos (Fase 19.4): profiles/day_cycle.tres.
- `tools/gerar_estrelas.gd` — Gera as duas imagens do céu noturno usadas pelo Sky3D, no lugar da Via
- `tools/gerar_layouts_casa.gd` — Acrescenta ao profiles/home_catalog.tres as três disposições dos móveis
- `tools/gerar_lut.gd` — Gera o LUT de cor da cidade (Fase 22.3): assets/generated/lut_cidade.png.
- `tools/gerar_perfis_casa.gd` — Gera profiles/homes/loft.tres (o tema loft) pela própria Godot, para não
- `tools/gerar_steam_bateria.gd` — Gera a Steam de TESTE da bateria (Fase Ambiente, E.9) em
- `tools/jev/capturas/gerar_capturas.gd` — Spike do Jev nas capturas (C.2): as capturas do capturar_pontos.gd com um DEFEITO
- `tools/linux/testar_compositor.gd` — Teste manual do compositor (Fase 14): um quadro 3D com um app dentro.
- `tools/make_tree_impostor.gd` — Gera o ATLAS das árvores impostoras: fotografa uma árvore realista (modelo
- `tools/medir_arvores.gd` — A MEDIDA das árvores (Fase 19.2; 19.3: o jogo como está, com o TreeModel
- `tools/medir_desempenho.gd` — Mede o desempenho da cidade andando (Fase 8). Rode COM JANELA, à mão:
- `tools/medir_encontro_casa.gd` — MEDIDA DO ENCONTRO NA CASA (Fase 21.10): a casa com 3 visitantes custa
- `tools/medir_sonda.gd` — MEDE quanto a luz ambiente da sonda da sala muda a imagem (Fase 23.5.2), para
- `tools/medir_voz_casa.gd` — MEDIDA DA VOZ NA CASA (Fase 21.8): quanto a voz custa no quadro do jogo.
- `tools/pacote/licenca_godot.gd` — Gera a licença da Godot para o pacote do Windows (Fase 18.6).
- `tools/pacote/listar_pck.gd` — Lista tudo o que está dentro de um pck e procura segredos nele (Fase 18.6).
- `tools/retrato_perfis.gd` — Grava o "retrato" de tudo o que hoje muda de um bairro para outro, ANTES de
- `tools/retrato_planta.gd` — Rodar uma vez ANTES da refatoração 15.2. Nunca atualizar para esconder regressões.
