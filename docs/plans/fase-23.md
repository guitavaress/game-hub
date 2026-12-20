# Fase 23: A janela de verdade

**Status:** aprovado em 2026-12-19 (o grilling com o dono, em três rodadas). A próxima é a 23.1, o protótipo.
**Branch:** `fase-23`, criada da `main` em `0418ac8` (depois do Release 0.22.0 e do registro do "Pronto para VR").

## Para o dono (até 10 linhas)
- **O que você vai ver:** a casa passa a morar na cidade. O loft fica no alto de uma torre na praça: você entra no saguão, sobe de elevador e chega à sala sem tela preta. A cabana fica no pé da trilha do RPG, na neve.
- **A janela:** na Alta e na Média, ela mostra a cidade ao vivo, com a chuva, o céu e as luzes. Ao sair de casa, a imagem leva uns 2 s para se acertar, como o olho.
- **O que muda junto:** a luz de dentro é refeita (você aprova pelas folhas), a chuva para no telhado, e trocar o tema leva a casa, e você junto, ao outro endereço. Na Leve, a janela mostra a foto.
- **A ordem:** primeiro um protótipo descartável (o custo, a aparência e o lugar da torre), que você aprova. Depois vêm duas trilhas: A (endereço → torre → vidro e luz → chuva → cabana no lugar) e B (elevador → amostra da cabana → neve no vidro). A fase fecha com a medida e a rodada final de folhas.
- **Agora:** o plano está aprovado, e a próxima é a 23.1.
- **Decisões que esperam você:** nenhuma. A fase para nos quatro marcos: o protótipo, a amostra da cabana, as folhas da luz da casa e a rodada final.

## Contexto
É o [item 5 da ROADMAP](../ROADMAP.md#5-a-janela-de-verdade), pedido pelo dono em 2026-11-14 e escolhido como Fase 23 em 2026-12-19, durante a 22. Hoje a casa fica a 1,5 km da cidade (`HOME_ORIGIN`), a porta "Casa" da praça é um teletransporte com tela preta, e a janela mostra um retrato da cidade tirado de um ponto alto. A revisão de risco da 22.2 achou o problema de fundo: dentro de casa, a câmera troca para o ambiente da casa, a Godot para de medir a luz, e a saída não mostra o "olho se acostumando".

Esta fase põe a casa dentro da cidade: o vidro é transparente, a sala usa o céu, a névoa e a exposição da cidade, e o tema decide o endereço (o loft na torre da praça, a cabana no pé da trilha). Também vale a regra nova [Pronto para VR](../INVARIANTES.md#pronto-para-vr): na VR, um retrato chapado parece infinitamente longe, e o vidro dá a profundidade certa a cada olho.

**O spec** (as histórias de usuário e a costura de teste): [fase-23-spec.md](fase-23-spec.md). **As palavras** (casa, prédio da casa, endereço, retrato, vidro): [GLOSSARIO.md](../GLOSSARIO.md).

**Referências fora do repositório:** `C:\Projetos\game-hub-referencias\fase-23\` (uma pasta por subetapa).

## Pronto quando
- **A torre:** com o loft, você sai da praça, entra no saguão, sobe de elevador e chega à sala sem a tela escurecer, e volta pelo mesmo caminho.
- **A cabana:** com a cabana e uma montanha na cidade, você entra e sai pela porta, na neve, no pé da trilha. Sem montanha (biblioteca sem RPG, ou com mais de ~600 jogos), a cabana mora na cobertura da torre.
- **A janela:** na Alta e na Média, você vê pela janela a chuva cair, o céu mudar e as luzes acenderem, e a vista não deforma quando você anda. Na Leve, a janela mostra o retrato tirado do próprio vidro.
- **O olho se acostumando:** na Alta e na Média, ao sair da casa (e do saguão), a imagem leva uns 2 s para se acertar.
- **O clima:** a chuva e a neve não caem dentro da sala, e a névoa da cidade não entra.
- **A abertura:** o vidro mostra a vista de reserva até "A cidade está pronta", e então a cidade aparece devagar.
- **O tema e a visita:** trocar o tema leva a casa, e você, ao outro endereço; a visita continua funcionando.
- **A medida:** o `medir_desempenho` no desktop (Alta, 200 jogos, 13h e 22h; casa, espelho, rua e montanha), na `main` e na `fase-23`, com o número mostrado ao dono. Não há teto fixo: o dono decide vendo.
- **Os testes:** a bateria completa e o `--matriz` passam, e cada recurso novo tem o seu `check_*`.
- **As folhas:** o dono aprova a rodada final.

## Decisões de arquitetura
- **O endereço é dado do tema, e o lugar é da cidade.**
  - O perfil do tema (`HomeProfile`) ganha o campo `address`: `"torre"` no loft e `"trilha"` na cabana, escrito pelos geradores (`gerar_perfis_casa.gd`, `gerar_cabana.gd`), nunca à mão.
  - A cidade tem uma tabela "tipo de endereço → onde fica", no padrão do `_shells` (nenhum `match` por tema). Endereço desconhecido, ou `"trilha"` sem montanha, cai em `"torre"`.
  - **A torre:** na beira da praça, do lado oposto à montanha, com o andar da casa a uns 30 m (acima das placas dos bairros). A janela olha a praça e, atrás, a montanha; sem montanha, olha para o norte. O lugar exato sai do protótipo, porque a praça tem só 28 m de lado.
  - **A trilha:** no pé da trilha do RPG, na neve, junto do vão da mureta, com a janela virada para a praça. O `BackdropTerrain` passa a oferecer esse lugar (o worker escolhe o nome do método).
  Descartado: um endereço fixo por tema no código (quebraria a regra 4) e a casa numa colina fora da cidade (toda abertura começaria com uma caminhada).
- **`Home.move_to(endereço: Transform3D)` é o único jeito de a casa mudar de lugar.**
  - Ele leva junto, no mesmo quadro de física, o jogador que estiver dentro e os avatares da visita, mantendo a pose de cada um em relação à sala.
  - A câmera não dá tranco: a suavização (`camera_feel`) e o braço da 3ª pessoa recebem o mesmo deslocamento.
  - **A casa nasce antes de a cidade ter forma:** a casa monta antes de a biblioteca ser lida, e a primeira leitura das categorias da loja pode levar até 8 s. Por isso a casa nasce no endereço provisório (a torre, virada para o norte), e a cidade chama `move_to` quando sabe a forma dela, enquanto o vidro ainda mostra a reserva. Por dentro nada muda, então não se vê nada.
  - **As outras portas de entrada:**
    - a troca de tema, com a casa refeita: dentro de casa, a tela escurece por ~0,5 s (ScreenFade); fora, a casa só muda de lugar;
    - a visita, que veste a sala com o tema de quem convidou (`set_choices`);
    - a troca de qualidade, que refaz a montanha e, com ela, recalcula a trilha;
    - a viagem rápida, que continua com o escurecer e chega pelo `get_spawn_transform`.
  - A cidade nunca move o jogador por causa da casa; quem move é a casa.
  Descartado: refazer a casa no lugar novo (perde o estado da sala e da visita) e esperar a cidade antes de abrir a casa (a abertura ficaria até 8 s parada).
- **O elevador é uma peça genérica: `components/elevator/`.**
  - Ele não conhece a casa nem a cidade: recebe duas cabines (embaixo e em cima), fecha as portas sozinho ~1 s depois de o jogador entrar, viaja ~4 s (zumbido, "plim" e o número do andar) e abre as portas do outro lado.
  - **A viagem:** com as portas fechadas, o jogador passa da cabine de baixo para a de cima, que é igual, com a mesma pose em relação à cabine. A câmera não é girada nem levada (Pronto para VR).
  - **O painel:** fica à altura da mão (de 1,0 a 1,3 m), com o botão e o número do andar no mundo. O botão é opcional; a viagem não pede que se aperte nada.
  - **Trancado:** com um motivo (`locked_reason`, como no `TravelDoor`), que o painel mostra. Enquanto a cidade monta, o painel diz "Montando a cidade… N%".
  - **Os sons:** os que já existem (`assets/kenney/interface-sounds`, `sci-fi-sounds`, ou um gerado por `assets/generated/make_sounds.py`, como o `metro_ride.wav`). Baixar algo novo pede permissão.
- **A sala é da casa; o prédio por fora é cenário da cidade.**
  - A `Home` continua sendo o interior: a sala, a janela, a porta e os móveis. A torre (`worlds/city/home_tower.gd`, novo) e a cabana por fora são montadas pela cidade em volta dela (regra 2: o mundo posiciona e decora).
  - **A torre:** feita por código, como os prédios da cidade (o `building_facade.gdshader`), com o néon "CASA" no alto. Ela só existe quando o endereço é `"torre"`.
  - **A cabana por fora:** um modelo do Blender por script (`tools/blender/`), no padrão das árvores e da lareira, com uma amostra aprovada pelo dono antes.
  - **A porta da casa vira passagem de verdade:** dá para o patamar do elevador, na torre, ou para a neve, na cabana. O teletransporte da porta da rua e o quiosque da praça (`HomeDoorFacade` e o `HomeDoor`) saem, e com eles o `HOME_ORIGIN`.
- **Um ambiente só, o do mundo.**
  - Dentro de casa, a câmera usa o mesmo `Environment` e os mesmos `CameraAttributes` da cidade, em todas as qualidades. É isso que dá o "olho se acostumando".
  - O `set_indoors` deixa de trocar o ambiente e passa a ligar só o que é "estar dentro": o HUD, o som abafado, o eco dos passos, o braço da 3ª pessoa e o mapa. A assinatura nova é decisão do worker da 23.5.
  - **O que sai (corrigir tirando código):** o `Environment` próprio da casa, os atributos neutros da casa (22.2) e o `INDOOR_CAMERA_FAR`. O retrato e o espelho continuam com os atributos neutros deles (22.2).
  - **Nenhum booleano do Environment muda ao entrar ou sair** (regra da 22: troca de variante de shader dá tranco). Como o ambiente não troca mais, isso sai de graça.
- **A luz da sala vem de luzes e de uma sonda.**
  - Uma `ReflectionProbe` com `interior = true` cobre a sala e dá a ela a luz ambiente do tema (as cores de dia e de noite do perfil), para o céu não iluminar a sala por igual.
  - As luminárias são recalibradas, e o sol de verdade entra pela janela, com a mancha no chão andando com a hora. As paredes e o teto fazem a sombra.
  - O "sol falso" e a luz do dia falsa da casa saem, se o sol de verdade fizer o papel deles. O SSAO e o SSIL seguem o ambiente da cidade em cada qualidade.
  - Onde não houver sombra (a conferir na Leve), o sol continua fora da camada do interior, como hoje.
- **O retrato fica só para a Leve e para a reserva.**
  - Na Alta e na Média, o vidro é transparente, e as gotas no vidro (19.6.1) continuam.
  - Na Leve, o vidro mostra o retrato, tirado agora do próprio vidro (o ponto de vista fica na janela, virado para fora). O ponto alto da cidade (`_add_window_view_point`) sai.
  - Na abertura, a reserva do shader fica até o `city_ready`; depois o vidro aparece em ~1,5 s, junto do som "A cidade está pronta".
- **Tampas de oclusão:** as paredes, o chão e o teto da casa viram `OccluderInstance3D` de caixa, com a janela aberta na Alta e na Média e fechada na Leve. Elas só entram se o protótipo mostrar que a oclusão compensa: ela custa CPU em toda a cidade.
- **O espelho** mostra a cidade pela janela se o protótipo mostrar que o custo cabe. Se não couber, a câmera do espelho vê o retrato no lugar do vidro.
- **A chuva para no telhado:** quando você está dentro, a chuva e a neve não somem mais (hoje elas têm a `INDOOR_PRESENCE`). As gotas que entrariam na sala morrem no telhado: o worker escolhe entre um `GPUParticlesCollisionBox3D` que esconde as gotas ao tocar e o shader da chuva descartando o que fica dentro da caixa, e fica com a que o teste consegue conferir. A névoa volumétrica fica fora com um `FogVolume` de densidade negativa do tamanho da sala (só na Média e na Alta). O som continua abafado como hoje.
- **A neve no vidro vem do que cai lá fora**, e não de um campo no perfil. A cidade já passa o tempo à casa: quando o que cai no endereço é neve (a zona do RPG), o vidro mostra flocos. A cabana na torre, sem montanha, mostra gotas.
  Descartado: o `rain_kind` no perfil, da nota da ideia (daria flocos na cabana mesmo com chuva lá fora).
- **Pronto para VR** ([invariantes](../INVARIANTES.md#pronto-para-vr)):
  - a escala de gente real na torre, no elevador e na cabana: portas, degraus e corrimões;
  - a câmera nunca é levada: o elevador e o `move_to` trocam o lugar sem mover a vista, e a troca de tema usa o escurecer;
  - o painel do elevador, a maçaneta e o aviso "Montando a cidade…" ficam no mundo, à altura da mão.
- **Os testes novos** (a costura do spec, "onde a casa está e o que o jogador recebe"): `check_endereco_casa.gd` (23.2), `check_elevador.gd` (23.3), `check_torre_casa.gd` (23.4) e `check_janela_de_verdade.gd` (23.5). O `check_endereco_casa` e o `check_janela_de_verdade` entram no `GRUPO_MATRIZ`, porque dependem da qualidade e das horas (a montanha cresce com as horas).

## Subetapas
O portão é a 23.1: depois dela o dono diz "segue" (ou pede ajuste), e o resto anda com o lote aprovado. A coordenadora dispara cada subetapa assim que a anterior passa nos testes, nomeia a aba (`<trilha> · 23.N <assunto> (<modelo>)`) e manda as folhas a cada entrega. No máximo dois workers grandes ao mesmo tempo. As trilhas se juntam na `fase-23`, e a coordenadora roda a bateria completa a cada junção.

- **Trilha A (o mundo, em sequência):** 23.2 → 23.4 → 23.5 → 23.6 → 23.8 → 23.10.
- **Trilha B (peças separadas, num worktree):** 23.3 → 23.7 → 23.9.
- **As esperas:** a 23.4 espera a 23.3 juntada; a 23.8 espera a amostra da 23.7 aprovada; a 23.9 espera a 23.5 juntada, porque mexe no shader do vidro.

**O portão**
- [ ] **23.1 O protótipo da janela de verdade** (tamanho: grande, mas descartável · quem: Opus, worker novo · esforço: high · worktree `prototipo-23`, branch local `prototipo/fase-23`, que nunca entra na `main`)
  - Faz: um protótipo para aprender rápido, sem testes e sem polimento (skill `prototype`):
    - o loft de hoje num lugar candidato da beira da praça, com o andar a ~30 m. Uma caixa embaixo basta como torre;
    - a janela virada para a montanha, do outro lado da praça;
    - o vidro aberto, com o quad do retrato escondido ou transparente;
    - a sala com o ambiente e os atributos da cidade, uma `ReflectionProbe` interior com a luz ambiente do tema, o sol da cidade acendendo a camada do interior e as paredes como `OccluderInstance3D`.
  - Responde, com números e folhas:
    1. **O custo:** o `medir_desempenho` no desktop (Alta, 200 jogos, 13h e 22h), na `main` e no protótipo, para a casa, o espelho e a rua, com e sem a oclusão ligada. A Média uma vez, para referência.
    2. **A aparência:** folhas "antes | protótipo" da sala às 13h, 17h30 e 22h, no loft e na cabana (a cabana por dentro, no mesmo lugar), com a janela à vista.
    3. **O olho se acostumando:** capturas da saída a 0 s, 1 s e 3 s, ou o valor da exposição medido nesses instantes.
    4. **O lugar exato da torre na praça (28 m):** livre do chafariz, da torre do relógio, da estação Central, da roda de amigos e dos trechos reservados, com a altura que deixa a janela acima das placas.
    5. **O espelho:** quanto custa ele ver a cidade pela janela.
    6. **A luz vazando:** se o sol passa nas emendas das paredes, e como fica a sombra dentro da sala na Média e na Leve.
  - Arquivos: livres, só no worktree. Nada vai para a `fase-23`.
  - Entrega: o veredito por pergunta, os números, as folhas em `game-hub-referencias/fase-23/23.1/` e os trechos que fixam uma decisão (o lugar e a altura da torre, os valores da sonda e da exposição). A coordenadora os registra neste plano, e o protótipo fica na branch local como fonte.
  - **Marco do dono:** aprova a aparência, o custo e o lugar, e diz "segue".

**Trilha A: o mundo**
- [ ] **23.2 O endereço da casa** (tamanho: grande, contrato entre sistemas e `.tres` · quem: Opus, worker novo · esforço: high · trilha A · revisão de risco: segundo Opus, só leitura)
  - Faz:
    - **O campo `address`:** no `HomeProfile`, nos dois geradores e nos dois `.tres`, refeitos pelos geradores.
    - **A tabela de endereços da cidade:** `"torre"`, com o lugar da 23.1, e `"trilha"`, com o pé da trilha. Sem montanha, `"trilha"` cai em `"torre"`.
    - **O `Home.move_to`:** leva junto o jogador e a visita, sem tranco de câmera.
    - **As portas de entrada:** a casa nasce na torre virada para o norte e vai ao endereço certo quando a cidade sabe a forma dela; a troca de tema (com o escurecer, se você estiver dentro); a visita; a troca de qualidade, que refaz a montanha.
    - **O marco "Casa":** no mapa e no minimapa, fica na porta da casa e acompanha a mudança.
    - **O `HOME_ORIGIN` sai.**
    - **O quiosque fica até a 23.4,** levando ao `get_spawn_transform` no endereço novo. Até a 23.4, a porta da casa ainda leva à praça, e o retrato ainda vem do ponto alto da cidade. Até a 23.8, a cabana na trilha se alcança pela viagem rápida.
  - Arquivos: `profiles/home_profile.gd`, `tools/gerar_perfis_casa.gd`, `tools/gerar_cabana.gd`, `profiles/homes/loft.tres`, `profiles/homes/cabana.tres`, `worlds/home/home.gd`, `worlds/city/city.gd`, `worlds/city/biome/backdrop_terrain.gd` (o pé da trilha), `worlds/city/city_map.gd` (o marco que anda), `player/player.gd` (se o `move_to` precisar de um ajudante de deslocamento), `worlds/home/home_visit.gd` e `ui/meeting_view.gd` (se preciso), `tests/check_endereco_casa.gd` (novo), `tests/run_tests.sh` (`GRUPO_MATRIZ`), e os testes que usam o `HOME_ORIGIN` ou o quiosque (`check_home.gd`, `check_input_device.gd`).
  - Teste:
    - **`check_endereco_casa`**, com a biblioteca de teste (com montanha) e com 1000 jogos falsos (sem montanha, como o `check_mountain_fallback`):
      - o loft fica na torre, virado para a montanha, ou para o norte sem ela;
      - a cabana fica no pé da trilha, virada para a praça, e cai na torre sem montanha;
      - o `move_to` mantém a pose do jogador em relação à sala, e ele continua "dentro";
      - a troca de tema dentro de casa leva o jogador junto;
      - a visita com o tema de quem convidou muda o endereço;
      - a troca de qualidade (que refaz a montanha) deixa a cabana no pé da trilha;
      - o marco do mapa acompanha a casa.
    - Sabotar uma cópia para ver o teste ficar vermelho (padrão 4 das invariantes).
    - `check_home`, `check_home_start`, `check_home_visit`, `check_meeting_view`, `check_city_map`, `check_mountain_fallback`, `check_footsteps`, a bateria completa e o `--matriz` do `check_endereco_casa`.
  - Manual: na aba CASA, troque o tema dentro de casa: a tela escurece rápido e você continua no mesmo lugar da sala. Pelo mapa, o marco "Casa" está na torre da praça (loft) ou no pé da trilha (cabana).
  - Commit: `Fase 23.2: o endereço da casa`
- [ ] **23.4 A torre da casa** (tamanho: grande, geometria · quem: Opus, worker novo · esforço: high · trilha A, depois da 23.3 juntada)
  - Faz:
    - **A torre por código** (`worlds/city/home_tower.gd`) no endereço `"torre"`: a fachada como os prédios da cidade, o néon "CASA" no alto e o saguão térreo aberto para a praça.
    - **O elevador** (23.3) liga o saguão ao patamar da casa.
    - **A porta da casa vira passagem** para o patamar; o teletransporte dela sai.
    - **O elevador trancado** com "Montando a cidade… N%" enquanto a cidade monta.
    - **O quiosque sai:** o `HomeDoorFacade`, o `HomeDoor` e o arquivo `home_door_facade.gd`.
    - **A torre segue o endereço:** ela só existe com o endereço `"torre"`, e a troca de tema a põe e a tira.
    - **A tua janela acende à noite** e aparece da praça.
    - A escala é de gente real: portas, degraus e corrimões.
  - Arquivos: `worlds/city/home_tower.gd` (novo), `worlds/city/city.gd`, `worlds/home/home.gd` (a porta), `worlds/city/home_door_facade.gd` (sai), `tests/check_torre_casa.gd` (novo), `tests/check_endereco_casa.gd`.
  - Teste:
    - **`check_torre_casa`:** o caminho praça → saguão → elevador → sala e a volta, com o jogador andando por código; o elevador trancado durante a montagem; a torre some com a cabana e volta com o loft; o néon e o painel no mundo.
    - `check_city_map`, `check_theme`, `check_home_start` e a bateria completa.
  - Captura: a torre da praça de dia e à noite, o saguão e o patamar.
  - Manual: saia de casa pela porta, desça de elevador e saia na praça sem tela preta; volte pelo mesmo caminho.
  - Commit: `Fase 23.4: a torre da casa`
- [ ] **23.5 O vidro e a luz de dentro** (tamanho: grande, integração entre câmera, ambiente, luz e shader · quem: Opus, worker novo · esforço: high · trilha A · revisão de risco: segundo Opus, só leitura)
  - Faz:
    - **Um ambiente só:** a sala usa o ambiente e os atributos da cidade; o `set_indoors` só liga o "estar dentro"; saem o `Environment` da casa, os atributos neutros da casa e o `INDOOR_CAMERA_FAR`.
    - **A luz refeita:** a sonda interior, as luminárias recalibradas, o sol de verdade pela janela e o fim do sol falso (pelos achados da 23.1).
    - **O vidro:** transparente na Alta e na Média, com as gotas; o retrato tirado do próprio vidro na Leve; sai o ponto alto da cidade.
    - **As tampas de oclusão,** se a 23.1 mostrar que compensam.
    - **A abertura:** a reserva até o `city_ready`, e depois o vidro aparece em ~1,5 s.
    - **O espelho,** pelo achado da 23.1.
  - Arquivos: `player/player.gd`, `worlds/home/home.gd`, `worlds/home/home_window.gdshader` (ou um shader novo de vidro), `components/window_view/window_view.gd`, `worlds/home/home_mirror.gd`, `worlds/city/city.gd` (a máscara do sol, o ponto da janela), `autoload/graphics_quality.gd` (se preciso), `project.godot` (só se a oclusão entrar), `tests/check_janela_de_verdade.gd` (novo), `tests/check_luz_de_cinema.gd`, `tests/run_tests.sh` (`GRUPO_MATRIZ`).
  - Teste:
    - **`check_janela_de_verdade`:**
      - na Alta e na Média: dentro de casa a câmera recebe o ambiente e os atributos da cidade, com o automático ligado, e o vidro está transparente;
      - na Leve: o vidro mostra o retrato tirado do vidro;
      - nenhum booleano do Environment muda ao entrar ou sair;
      - a abertura mostra a reserva até o `city_ready`;
      - o espelho fica na camada certa.
    - **O `check_luz_de_cinema`:** as checagens "atributos neutros na casa" viram "a casa usa os atributos da cidade". O retrato e o espelho seguem neutros. A revisão confere que a checagem mudou de sentido, e não sumiu.
    - `check_home`, `check_home_start`, `check_home_view`, `check_window_view`, `check_mirror`, `check_footsteps`, `check_sky3d`, a bateria completa e o `--matriz`.
  - Captura: a sala às 13h, 17h30 e 22h, no loft (na torre) e na cabana (por dentro, na torre, até a 23.8), na Alta, na Média e na Leve; a saída de casa a 0 s, 1 s e 3 s; o espelho.
  - **Marco do dono:** as folhas "antes | depois" da luz da casa.
  - Manual: de dentro de casa, ande olhando a janela: a vista não deforma. Ponha a noite e veja as luzes acenderem lá fora. Saia e veja a imagem se acertar em ~2 s.
  - Commit: `Fase 23.5: o vidro e a luz de dentro`
- [ ] **23.6 A chuva para no telhado** (tamanho: pequena · quem: Sonnet, worker · esforço: medium · trilha A)
  - Faz:
    - dentro de casa, a chuva e a neve continuam caindo lá fora; sai a `INDOOR_PRESENCE` que as escondia;
    - as gotas morrem no telhado (a caixa da casa: colisão das partículas ou descarte no shader);
    - um `FogVolume` negativo do tamanho da sala, na Média e na Alta;
    - o som abafado continua como hoje.
  - Arquivos: `worlds/city/district_weather.gd`, `worlds/city/rain_streak.gdshader` (se for pelo shader), `worlds/home/home.gd`, `tests/check_weather.gd`.
  - Teste: `check_weather` (dentro de casa, com chuva, a chuva emite e a caixa da casa existe; o volume negativo existe na Média e na Alta), `check_weather_director`, `check_home`.
  - Captura: a janela na chuva forte, de dentro, na Alta.
  - Commit: `Fase 23.6: a chuva para no telhado`
- [ ] **23.8 A cabana no pé da trilha** (tamanho: grande, geometria e integração com a montanha · quem: Opus, worker novo · esforço: high · trilha A, depois da amostra da 23.7 aprovada)
  - Faz:
    - o modelo da 23.7 em volta da sala, no endereço `"trilha"`, sobre um chão plano na neve;
    - a porta de verdade para a neve, trancada enquanto a cidade monta;
    - o caminho até a entrada da trilha;
    - os pinheiros e as rochas da encosta longe da cabana (a folga do `BiomeScatter`);
    - a cabana sobrevive à montanha refeita na troca de qualidade;
    - o marco do mapa;
    - a janela virada para a praça.
  - Arquivos: `worlds/city/biome/backdrop_terrain.gd`, `worlds/city/city.gd`, `worlds/city/home_cabin.gd` (novo, o nome final é do worker), `worlds/home/home.gd` (a porta), `tests/check_endereco_casa.gd`, `tests/check_backdrop_scatter.gd`.
  - Teste: `check_endereco_casa` (sair pela porta para a neve e voltar), `check_backdrop_scatter` (nada nasce dentro da cabana), `check_mountain_trail`, `check_mountain_fallback` e a bateria completa.
  - Captura: a cabana de fora, de dia e à noite; a vista da janela da cabana.
  - Manual: com a cabana, saia pela porta, ande na neve até a trilha e volte.
  - Commit: `Fase 23.8: a cabana no pé da trilha`

**Trilha B: as peças** (num worktree, em paralelo com a A)
- [ ] **23.3 O elevador** (tamanho: grande, uma peça nova com o jogador e a física · quem: Opus, worker novo · esforço: high · trilha B, worktree `elevador`)
  - Faz: `components/elevator/`, a peça genérica das decisões de arquitetura:
    - as duas cabines, com as portas fechando sozinhas;
    - a viagem de ~4 s com zumbido, "plim" e número do andar;
    - a troca de cabine que mantém a pose e não mexe na vista;
    - o painel à altura da mão, com o motivo do tranco;
    - a 3ª pessoa dentro da cabine.
    Ele não conhece a casa nem a cidade.
  - Arquivos: `components/elevator/*` (novo), os sons (os que já existem, ou um gerado por `assets/generated/make_sounds.py`), `tests/check_elevador.gd` (novo).
  - Teste:
    - **`check_elevador`,** numa cena própria:
      - entrar → as portas fecham → depois da viagem o jogador está na cabine de cima, com a mesma pose em relação à cabine e a mesma direção do olhar;
      - trancado, não viaja e mostra o motivo;
      - o painel fica entre 1,0 e 1,3 m;
      - nenhum giro de câmera.
    - Sabotar uma cópia para ver o teste ficar vermelho.
    - `check_theme`, se o painel usar texto de UI.
  - Captura: a cabine por dentro, com as portas abertas e fechadas, em 1ª e 3ª pessoa.
  - Commit: `Fase 23.3: o elevador`
- [ ] **23.7 A amostra da cabana por fora** (tamanho: grande, modelo 3D · quem: Opus, worker novo · esforço: high · trilha B, worktree `cabana`)
  - Faz:
    - um script de Blender refazível (`tools/blender/gerar_cabana_fora.py`, com as peças comuns de `comum.py`) que gera a casca de fora da cabana: troncos, telhado com neve, varanda e chaminé;
    - as medidas casam com a sala da `Home` (`ROOM_SIZE`, a janela e a porta);
    - uma malha por material e um orçamento de ~800 KB (FLUXO);
    - uma folha de amostra, com a cabana de frente, de lado e à noite, com a janela acesa.
  - Arquivos: `tools/blender/gerar_cabana_fora.py` (novo), `assets/models/casa/cabana_fora.glb` (e o `.import`), `tests/check_home_models.gd` (o modelo carrega e cabe no orçamento).
  - Teste: `check_home_models`.
  - **Marco do dono:** aprova a amostra antes da 23.8. Sem aprovação, a amostra volta para ajuste.
  - Commit: `Fase 23.7: a amostra da cabana por fora`
- [ ] **23.9 A neve no vidro da cabana** (tamanho: pequena · quem: Sonnet, worker · esforço: medium · trilha B, worktree `neve-vidro`, depois da 23.5 juntada)
  - Faz:
    - quando o que cai no endereço é neve, o vidro mostra flocos grudados e flocos caindo de lado, sem gota escorrendo nem lente;
    - quando é chuva, continuam as gotas;
    - quem diz é o tempo que a cidade já passa à casa, e não um campo no perfil.
  - Arquivos: o shader do vidro da 23.5, `worlds/home/home.gd` (o tipo do tempo), `worlds/city/city.gd` (se a casa ainda não recebe o tipo), `tests/check_weather.gd` ou `tests/check_home.gd`.
  - Teste: com neve no endereço, o vidro recebe "neve"; com chuva, "chuva".
  - Captura: o vidro da cabana na neve e o do loft na chuva.
  - Commit: `Fase 23.9: a neve no vidro da cabana`

**Fechamento**
- [ ] **23.10 Ajuste fino e conferência** (tamanho: pequena · quem: a coordenadora; o ajuste de valor, se houver, por Sonnet, worker · esforço: medium)
  - Faz:
    - **a rodada final de folhas para o dono:**
      - o loft na torre e a cabana na trilha, às 13h, 17h30 e 22h;
      - a chuva e a neve;
      - a Alta, a Média e a Leve;
      - a 1ª e a 3ª pessoa;
      - a saída com o olho se acostumando;
      - o elevador;
      - a praça com a torre;
    - o `medir_desempenho` no desktop, na `main` e na `fase-23`, em rodadas alternadas;
    - a bateria completa e o `--matriz`;
    - o README, a ROADMAP e o `docs/Início.md` atualizados;
    - a ideia "neve no vidro da cabana" marcada como feita.
  - Commit: `Fase 23.10: ajuste fino da janela de verdade`, ou só `Docs:` se não houver ajuste.
- O PR para a `main` e o Release 0.23.0 ficam para quando o dono pedir.

## Riscos
- **O `move_to` com o jogador dentro:** o tranco da câmera suavizada, o braço da 3ª pessoa batendo em algo no meio do caminho, ou o jogador caindo um quadro fora da sala. Pega-se no `check_endereco_casa` e em captura; a 23.2 tem revisão de risco.
- **A luz vazando:** o sol de verdade pode passar nas emendas de paredes de 0,3 m (sombra descolada). O protótipo mostra; as saídas são paredes mais grossas, o viés da sombra, ou o sol fora do interior onde não há sombra.
- **O custo lá de cima:** a 30 m se vê mais cidade que da rua, e o espelho desenha mais uma vez. A oclusão custa CPU em toda a cidade. O protótipo mede tudo antes de decidir.
- **A sala escura de dia:** com a exposição da cidade, o vidro claro faz a sala parecer escura (como numa câmera de verdade). A calibragem vem da sonda, das luminárias e da sensibilidade mínima, conferida nas folhas da 23.5.
- **A praça pequena (28 m):** a torre pode brigar com o chafariz, a torre do relógio, a estação Central, a roda de amigos e o lugar onde quem sai aparece. O protótipo acha o canto.
- **A montanha refeita na troca de qualidade:** a cabana tem de continuar no pé da trilha, e os pinheiros não podem nascer dentro dela.
- **A visita numa cidade sem montanha:** quem visita veste a cabana e vai para a torre dele. O `check_endereco_casa` cobre esse caso.
- **Os testes da 22 que mudam de sentido** ("atributos neutros na casa" no `check_luz_de_cinema`): a mudança é de propósito, e a revisão de risco da 23.5 confere que ela não virou uma checagem vazia.
- **O vidro transparente e a chuva:** a ordem dos transparentes e a sobreposição (overdraw) das gotas lá fora vistas pelo vidro. Pega-se na captura da 23.6.
- **Código 139 ao fechar o `capturar_pontos`:** já acontecia antes da fase, depois de salvar as fotos. Não bloqueia.

## Fora do escopo
- A vista ao vivo em baixa taxa (o retrato redesenhado algumas vezes por segundo), descartada em 2026-12-19 pelo vidro.
- Um som novo de chuva batendo no vidro.
- Mostrar a cidade de quem convidou na visita: pediria mandar a cidade pela rede (Horizonte).
- Os prédios da cidade no Blender ([ideia](../ideias/predios-no-blender.md)); a torre é por código, como eles.
- Temas novos de casa, móveis novos e uma sacada para sair da sala.
- A VR de verdade (Horizonte). Esta fase só segue o "Pronto para VR".

## Decisões tomadas durante a fase
- 2026-12-19: o plano saiu do grilling com o dono, em três rodadas, todas aprovadas:
  - **Rodada 1:**
    - o protótipo no lugar real substitui a comparação de dois caminhos;
    - o loft numa cobertura com elevador;
    - a luz de dentro refeita, com aprovação pelas folhas;
    - o vidro na Alta e na Média, e o retrato na Leve;
    - a reserva até a cidade ficar pronta;
    - a chuva para no telhado;
    - nenhum teto fixo de desempenho;
    - cada visita vê a própria cidade;
    - o espelho mostra a cidade se couber.
  - **Rodada 2 (o dono acrescentou: "a escolha do tipo de casa muda sua localização"):**
    - o "tema" continua, e nasce o "endereço";
    - o glossário em `docs/GLOSSARIO.md`;
    - o loft na torre da praça, do lado oposto à montanha;
    - a cabana no pé da trilha, e na torre sem montanha;
    - a casa muda de lugar com você dentro;
    - a troca de tema leva você junto;
    - a torre por código e a cabana pelo Blender, com amostra; o quiosque sai;
    - o elevador automático;
    - a viagem rápida como hoje;
    - a neve no vidro entra;
    - a visita vai ao endereço do tema de quem convidou.
  - **Rodada 3:**
    - o protótipo como portão;
    - as duas trilhas;
    - o lote aprovado depois do portão, com quatro marcos do dono;
    - a revisão de risco na 23.2 e na 23.5;
    - a costura de teste "onde a casa está e o que o jogador recebe";
    - os papéis e os commits.
  - **Na escrita do plano,** a tabela da rodada 3 virou dez itens: o elevador (23.3, trilha B) e a torre (23.4) ficaram separados, assim como a amostra da cabana (23.7) e o lugar dela (23.8). A neve no vidro passou a vir do tempo do endereço, e não do perfil.

## Checklist de teste manual (fim da fase)
1. Abra o hub na Alta com o loft. Você nasce em casa, e a janela mostra a vista desenhada até "A cidade está pronta". Aí a cidade de verdade aparece no vidro.
2. Ande pela sala olhando a janela: a vista não deforma. Em Vídeo → Hora, ponha a noite e veja as luzes acenderem lá fora.
3. Saia pela porta, desça de elevador (sozinho, ~4 s) e atravesse o saguão até a praça, sem tela preta. Lá fora, a imagem leva ~2 s para se acertar.
4. Na praça, olhe para cima: a torre com o néon "CASA", e à noite a sua janela acesa. Volte pelo elevador.
5. Ponha o tempo em chuva forte: de dentro, a chuva cai lá fora e não dentro, e há gotas no vidro.
6. Na aba CASA, troque para a cabana: a tela escurece rápido, e você está na cabana, no pé da trilha, com neve lá fora e flocos no vidro. Saia pela porta para a neve e volte.
7. Ponha na Leve: a janela mostra a foto, e a porta e o elevador funcionam igual. Confira também no notebook.
8. Abra o mapa (M) e a busca: "Casa" leva para dentro da casa.
9. Abra uma visita com duas janelas (`bash tools/abrir_segunda_janela.sh`): quem visita entra na sala com o tema de quem convidou.
10. Olhe o espelho: ele reflete a sala e a janela.
