# Fase 23: A janela de verdade

**Status:** aprovado em 2026-12-19 (o grilling com o dono, em três rodadas). O portão (a 23.1) passou em 2026-12-20. **Feita: o dono aprovou a rodada final de folhas em 2026-12-22**, sem ajuste, e pediu o merge na `main` (PR #14).
**Branch:** `fase-23`, criada da `main` em `74f891b` (o PR #13, com o "Pronto para VR", depois do Release 0.22.0).

## Para o dono (até 10 linhas)
- **O que você vai ver:** a casa passa a morar na cidade. O loft fica no alto de uma torre na praça: você entra no saguão, sobe de elevador e chega à sala sem tela preta. A cabana fica no pé da trilha do RPG, na neve.
- **A janela:** na Alta e na Média, ela mostra a cidade ao vivo, com a chuva, o céu e as luzes. Ao sair de casa, a imagem leva uns 2 s para se acertar, como o olho.
- **O que muda junto:** a luz de dentro é refeita (você aprova pelas folhas), a chuva para no telhado, e trocar o tema leva a casa, e você junto, ao outro endereço. Na Leve, a janela mostra a foto.
- **A ordem:** primeiro um protótipo descartável (o custo, a aparência e o lugar da torre), que você aprova. Depois vêm duas trilhas: A (endereço → torre → vidro e luz → chuva → cabana no lugar) e B (elevador → amostra da cabana → neve no vidro). A fase fecha com a medida e a rodada final de folhas.
- **Agora:** tudo pronto, com a bateria completa (121 testes) e a matriz passando. Na Alta, a rua custa ~1% a mais e a casa roda a ~360–390 FPS (era ~700, porque não desenhava a cidade).
- **A cama (pedida por você):** em todas as versões da casa, deitar e deixar os olhos fecharem fecha o hub (23.11 e 23.12).
- **Decisões que esperam você:** nenhuma. A fase está na `main` e no [Release 0.23.0](https://github.com/guitavaress/game-hub/releases/tag/v0.23.0).

## Contexto
É o [item 5 da ROADMAP](../ROADMAP.md#5-a-janela-de-verdade--feita-na-fase-23), pedido pelo dono em 2026-11-14 e escolhido como Fase 23 em 2026-12-19, durante a 22. Hoje a casa fica a 1,5 km da cidade (`HOME_ORIGIN`), a porta "Casa" da praça é um teletransporte com tela preta, e a janela mostra um retrato da cidade tirado de um ponto alto. A revisão de risco da 22.2 achou o problema de fundo: dentro de casa, a câmera troca para o ambiente da casa, a Godot para de medir a luz, e a saída não mostra o "olho se acostumando".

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
- **A cama:** nos dois temas, deitar na cama e deixar os olhos fecharem fecha o hub; mexer-se antes cancela.
- **As folhas:** o dono aprova a rodada final.

## Decisões de arquitetura
- **O endereço é dado do tema, e o lugar é da cidade.**
  - O perfil do tema (`HomeProfile`) ganha o campo `address`: `"torre"` no loft e `"trilha"` na cabana, escrito pelos geradores (`gerar_perfis_casa.gd`, `gerar_cabana.gd`), nunca à mão.
  - A cidade tem uma tabela "tipo de endereço → onde fica", no padrão do `_shells` (nenhum `match` por tema). Endereço desconhecido, ou `"trilha"` sem montanha, cai em `"torre"`.
  - **A torre (os números da 23.1):**
    - um núcleo de 6 x 6 m com o centro em `(sx·9, 0, sz·9)` a partir do centro da praça, no canto oposto à montanha: `sx = −sinal(para.x)`, `sz = −sinal(para.z)`, com `para` = a direção da praça até o `tower_spot()` da montanha, no chão. Com 200 jogos, é o canto sudoeste, (−9, 0, 9);
    - o chão da sala a **30 m**; a sala fica em balanço em cima do núcleo, girada com a janela;
    - a guinada: `rotation.y = atan2(−para.x, −para.z)`, e a janela olha a praça e, atrás, a montanha; sem montanha, `para = (0, −1)` e a janela olha o norte. Com 200 jogos, dá −20,2°;
    - **as placas dos bairros** ficam de 40,7 a 51,2 m (o prédio mais alto mais 5 m), acima da janela. Em vez de subir a casa (mais de ~56 m, e o número muda com a biblioteca), **a câmera do jogador não desenha a camada das placas (`DistrictSign.RENDER_LAYER`) enquanto ele está em casa**, o mesmo critério do retrato (`hidden_layers`).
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
  - **A sonda (os números da 23.1):** `size = ROOM_SIZE + 0,4`, o centro em `y = ROOM_SIZE.y / 2`, `interior = true`, `box_projection = true`, `ambient_mode = COLOR` (as cores e forças de dia e de noite do perfil, com fator 1,0), `update_mode = ONCE` e `cull_mask` só na camada do interior.
  - **As luminárias** ficam com a força de hoje de dia e com ~0,5x à noite (com o ambiente da cidade e o glow largo da noite, elas estouram); o valor final sai das folhas da 23.5.
  - **O sol continua fora da sala, e o sol falso fica (mudou na 23.1).** O sol de verdade quase nunca entra: no céu de fotos ele passa pelo sul, e a janela olha a montanha. E a sombra da cidade tem opacidade de 0,5 a 0,85 (`day_cycle.tres`), então ele atravessaria as paredes com 15% a 50% da força; pôr 1 deixaria a rua com sombras pretas. Por isso o sol da cidade continua fora da camada do interior (`_setup_sky_light`), e o `SpotLight3D` com sombra da casa fica, **apontado pela direção do sol de verdade e aceso só quando o sol está do lado da janela**. A luz do dia falsa da casa sai, porque a sonda faz o papel dela. O SSAO e o SSIL seguem o ambiente da cidade em cada qualidade.
- **O olho se acostumando (a 23.1 mediu):** com os números da 22 (velocidade 2,0, sensibilidade de 50 a 400), o olho se acerta em menos de 0,25 s e às 13h trava no mesmo limite dentro e fora. Com a **velocidade 0,7 e a sensibilidade de 25 a 1600**, a saída de dia começa clara e assenta em ~3 s. A faixa larga escurece um pouco a rua de dia (o brilho médio vai de 0,456 para 0,396), e a 23.5 confere a rua de novo nas folhas.
- **O retrato fica só para a Leve e para a reserva.**
  - Na Alta e na Média, o vidro é transparente, e as gotas no vidro (19.6.1) continuam.
  - Na Leve, o vidro mostra o retrato, tirado agora do próprio vidro (o ponto de vista fica na janela, virado para fora). O ponto alto da cidade (`_add_window_view_point`) sai.
  - Na abertura, a reserva do shader fica até o `city_ready`; depois o vidro aparece em ~1,5 s, junto do som "A cidade está pronta".
- **Tampas de oclusão (entram; a 23.1 mediu):** as paredes, o chão e o teto da casa viram `OccluderInstance3D` de caixa, com a janela aberta na Alta e na Média e fechada na Leve. O `project.godot` liga `rendering/occlusion_culling/use_occlusion_culling`, mas o viewport só usa a oclusão (`use_occlusion_culling`) **com o jogador em casa**: lá dentro ela leva a casa de ~150 para ~200–220 FPS (os desenhos por quadro vão de ~3.000 para ~1.500–1.900); na rua ela custa 1,5–2,5% e não ajuda.
- **O espelho não vê a cidade (a 23.1 mediu):** vendo a cidade, mesmo com as tampas, ele cobra ~70 FPS a mais e sai estourado. A câmera do espelho vê o retrato no lugar do vidro.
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

- **Trilha A (o mundo, em sequência):** 23.2 → 23.4 → 23.5 → 23.6 → 23.5.1 (o ajuste da luz) → 23.8 → 23.12 (a cama, pedida pelo dono) → 23.10.
- **Trilha B (peças separadas, num worktree):** 23.3 → 23.7 → 23.7.1 (o ajuste pedido pelo dono) → 23.11 (o modelo da cama) → 23.9 → 23.5.2 (a sonda da sala, achado da 23.5.1).
- **As esperas:** a 23.4 espera a 23.3 juntada; a 23.8 espera a amostra da 23.7 aprovada; a 23.9 espera a 23.5 juntada, porque mexe no shader do vidro; a 23.12 espera a 23.8 juntada e a amostra da 23.11 aprovada; a 23.10 espera a 23.5.2 juntada, porque as folhas da rodada final precisam do olho assentado.

**O portão**
- [x] **23.1 O protótipo da janela de verdade** — `c896258`, 2026-12-20 (tamanho: grande, mas descartável · quem: Opus, worker novo · esforço: high · worktree `prototipo-23`, branch local `prototipo/fase-23`, que nunca entra na `main`)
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
  - **Resultado (2026-12-20):** o dono disse "pode continuar", com as recomendações do protótipo. O relatório, as folhas e as medidas estão em `game-hub-referencias/fase-23/23.1/`, e o código, na branch local `prototipo/fase-23` (`c896258`), com tudo ligado por variáveis de ambiente (`PROTO_*`). Os números que fixam decisão entraram nas decisões de arquitetura. Na Alta, com 200 jogos, sem vsync:

    | trecho | hora | hoje | vidro sem oclusão | vidro com oclusão |
    |---|---|---|---|---|
    | rua | 13h | 172,6 | 174,0 | 171,3 |
    | rua | 22h | 157,1 | 156,3 | 153,2 |
    | casa | 13h | 251,4 | 153,8 | 219,8 |
    | casa | 22h | 262,0 | 144,0 | 200,9 |
    | espelho | 13h | 285,7 | 170,5 | 246,8 |
    | espelho | 22h | 296,7 | 153,5 | 223,0 |
    | montanha | 13h | 176,7 | 176,8 | 175,7 |

    - Ao entrar e sair, a imagem não pisca: nenhum booleano do ambiente muda.
    - Nas emendas das paredes, a luz não vaza; o que vaza é a opacidade da sombra do sol (veja "A luz da sala").
    - O `medir_desempenho` mede a casa pelo `get_spawn_transform()`, então segue a casa no lugar novo sem adaptação.

**Trilha A: o mundo**
- [x] **23.2 O endereço da casa** — `5954c4a`, 2026-12-21 (tamanho: grande, contrato entre sistemas e `.tres` · quem: Opus, worker novo · esforço: high · trilha A · revisão de risco: segundo Opus, só leitura)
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
  - **Resultado (2026-12-21):** juntada na `fase-23` (`cd19aae`), com a bateria completa TUDO OK e a matriz do `check_endereco_casa` 8 de 8.
    - **A API:** `HomeProfile.address`; `City.home_address(tipo)` com a tabela `_home_addresses`; `BackdropTerrain.trailhead_spot(medidas)`; `Home.move_to`, o sinal `moved`, `holds(ponto)` e `outer_footprint()`; `Player.shift_by`, `get_travel_target` e `retarget_travel`.
    - **Os geradores dos perfis da casa** estavam defasados dos `.tres`, que tinham sido afinados à mão nas 17.x. Eles foram reescritos com os valores de hoje, e uma comparação campo a campo deu 0 diferenças.
    - **O Jolt** dá uma saída e uma entrada falsas na área "em casa" no quadro seguinte ao `move_to`. A área agora confere `holds` antes de aceitar a saída, porque sem isso a visita acabava sozinha.
    - **A troca de tema dentro de casa:** a sala troca de tema na hora, como hoje, e o escurecer cobre a mudança de lugar, que é quando a vista da janela pula. Escurecer antes de trocar a sala quebraria a troca imediata da visita.
    - **Com a biblioteca de teste,** a montanha fica do outro lado, e o canto da torre é (9, 9). O quiosque e o ponto de chegada da porta caem dentro do núcleo: os dois saem na 23.4.
    - **Para a 23.8:** a cabana flutua 12 a 30 cm acima da neve, e a janela dela fica a ~1 m da mureta. A névoa e os postes do bioma perto dela ainda não foram conferidos.
    - **A revisão de risco (segundo Opus, só leitura): nada grave.**
      - Os `.tres` foram regravados pelos geradores e comparados: 0 diferenças.
      - **Um achado leve, provado:** com o jogador no provador (o corpo em pose diante do espelho), o `move_to` deixava o corpo no lugar velho, e a visita parava de ver o jogador. Ele virou a 23.2.1.
      - **Leve, sem efeito hoje:** a troca de qualidade chama `_place_home()` sem escurecer, mas o pé da trilha não depende da qualidade.
      - **Nota de produto:** a sala troca de tema um instante antes de a tela escurecer. Vai para o dono na rodada final.
- [x] **23.2.1 O corpo do provador vai junto no `move_to`** — `7ccaca5`, 2026-12-21 (tamanho: pequena, o achado da revisão de risco · quem: Sonnet, worker · esforço: medium · trilha A, worktree `provador`)
  - Fez: `PlayerAvatar.shift_by(motion)`, chamado pelo `Player.shift_by`, leva o corpo em pose; e um caso novo no `check_endereco_casa` (o provador e o `move_to` com giro). A sabotagem deu vermelho, e a matriz deu 8 de 8. Juntada em `17a677f`.
- [x] **23.4 A torre da casa** — `4f775fc`, 2026-12-21 (tamanho: grande, geometria · quem: Opus, worker novo · esforço: high · trilha A, depois da 23.3 juntada)
  - Faz:
    - **A torre por código** (`worlds/city/home_tower.gd`) no endereço `"torre"`: a fachada como os prédios da cidade, o néon "CASA" no alto e o saguão térreo aberto para a praça.
    - **O elevador** (23.3) liga o saguão ao patamar da casa.
    - **A porta da casa vira passagem** para o patamar; o teletransporte dela sai.
    - **O elevador trancado** com "Montando a cidade… N%" enquanto a cidade monta.
    - **O quiosque sai:** o `HomeDoorFacade`, o `HomeDoor` e o arquivo `home_door_facade.gd`.
    - **A torre segue o endereço:** ela só existe com o endereço `"torre"`, e a troca de tema a põe e a tira.
    - **A tua janela acende à noite** e aparece da praça.
    - A escala é de gente real: portas, degraus e corrimões.
    - **O canto da praça (achado da 23.1):** a floreira do canto (−10, 10) fica dentro do núcleo e sai do canto da torre; o núcleo entra em `_plaza_reserved`, porque o 3º anel da roda de amigos (8,5 m de raio) encosta nele; a sala passa ~0,8 m da borda da praça, a 30 m de altura, e a 23.4 confere que nada da rua a atravessa.
  - Arquivos: `worlds/city/home_tower.gd` (novo), `worlds/city/city.gd`, `worlds/home/home.gd` (a porta), `worlds/city/home_door_facade.gd` (sai), `tests/check_torre_casa.gd` (novo), `tests/check_endereco_casa.gd`.
  - Teste:
    - **`check_torre_casa`:** o caminho praça → saguão → elevador → sala e a volta, com o jogador andando por código; o elevador trancado durante a montagem; a torre some com a cabana e volta com o loft; o néon e o painel no mundo.
    - `check_city_map`, `check_theme`, `check_home_start` e a bateria completa.
  - Captura: a torre da praça de dia e à noite, o saguão e o patamar.
  - Manual: saia de casa pela porta, desça de elevador e saia na praça sem tela preta; volte pelo mesmo caminho.
  - Commit: `Fase 23.4: a torre da casa`
  - **Resultado (2026-12-21):** juntada na `fase-23` (`b4d53eb`), com a bateria completa TUDO OK. Folha em `game-hub-referencias/fase-23/23.4/`.
    - **O patamar fica num anexo colado à porta da casa** (decisão da coordenadora): a sala, com 9,6 × 7,6 m, cobre o núcleo inteiro, e não cabe uma cabine dentro do núcleo lá em cima. A cabine de cima fica no anexo, no nível do chão da sala.
    - **As medidas:** o núcleo tem 6 × 6 m e 29,6 m de altura, com o centro alinhado ao da sala. O saguão tem 3,6 m de pé-direito. O patamar tem 3,9 × 2,5 m, com corrimão a 0,9 m. A porta da casa tem um vão de 1,1 × 2,25 m. O néon "CASA" tem letras de 1,4 m, a ~35 m de altura.
    - **O canto da estação Central:** se o canto oposto à montanha cair no da Central (noroeste), `City.tower_corner` escolhe o canto vizinho mais longe da montanha.
    - **A porta da rua da casa virou passagem:** a folha corre sozinha quando o jogador chega perto, e trancada ela não abre. O travamento "Montando a cidade… N%" foi para o elevador. O marco "Casa" fica na entrada do saguão.
    - **Saíram** o quiosque, o `home_door_facade.gd`, a porta `HomeDoor` da praça, o `HOME_DOOR_SPOT`, o `HOME_DOOR_ARRIVAL` e o teletransporte da porta.
    - **A floreira do canto da torre** virou um nó separado, que sai e volta com a torre. Um vazamento dela ao fechar a cidade foi corrigido.
    - **O `check_phase6_audio`** ganhou outra linha de corrida de passos (z = 4), porque a de antes batia no núcleo.
    - **Para conferir no fim:** o saguão parece escuro à noite, de longe, e o canto da floreira solta é escolhido uma vez, quando a praça é montada. Fica para as folhas da 23.10.
- [x] **23.5 O vidro e a luz de dentro** — `6dc874f`, 2026-12-21 (tamanho: grande, integração entre câmera, ambiente, luz e shader · quem: Opus, worker novo · esforço: high · trilha A · revisão de risco: segundo Opus, só leitura)
  - Faz:
    - **Um ambiente só:** a sala usa o ambiente e os atributos da cidade; o `set_indoors` só liga o "estar dentro"; saem o `Environment` da casa, os atributos neutros da casa e o `INDOOR_CAMERA_FAR`.
    - **A luz refeita (pelos números da 23.1):** a sonda interior; as luminárias a ~0,5x à noite; o sol falso apontado pelo sol de verdade e aceso só do lado da janela; o sol da cidade fora da sala; sai a luz do dia falsa.
    - **O olho:** a velocidade 0,7 e a sensibilidade de 25 a 1600, conferindo a rua de dia de novo.
    - **O vidro:** transparente na Alta e na Média, com as gotas; o retrato tirado do próprio vidro na Leve; sai o ponto alto da cidade.
    - **As placas escondidas em casa:** a câmera do jogador tira a camada das placas ao entrar e a devolve ao sair.
    - **As tampas de oclusão,** com o viewport usando a oclusão só com o jogador em casa.
    - **A abertura:** a reserva até o `city_ready`, e depois o vidro aparece em ~1,5 s.
    - **O espelho** vê o retrato no lugar do vidro.
  - Arquivos: `player/player.gd`, `worlds/home/home.gd`, `worlds/home/home_window.gdshader` (ou um shader novo de vidro), `components/window_view/window_view.gd`, `worlds/home/home_mirror.gd`, `worlds/city/city.gd` (a máscara do sol, o ponto da janela), `autoload/graphics_quality.gd` (se preciso), `project.godot` (a oclusão), `tests/check_janela_de_verdade.gd` (novo), `tests/check_luz_de_cinema.gd`, `tests/run_tests.sh` (`GRUPO_MATRIZ`).
  - Teste:
    - **`check_janela_de_verdade`:**
      - na Alta e na Média: dentro de casa a câmera recebe o ambiente e os atributos da cidade, com o automático ligado, e o vidro está transparente;
      - na Leve: o vidro mostra o retrato tirado do vidro;
      - nenhum booleano do Environment muda ao entrar ou sair;
      - a abertura mostra a reserva até o `city_ready`;
      - em casa, a câmera não vê a camada das placas e o viewport usa a oclusão; na rua, as duas coisas voltam;
      - o sol falso só acende com o sol do lado da janela;
      - o espelho fica na camada certa e vê o retrato no lugar do vidro.
    - **O `check_luz_de_cinema`:** as checagens "atributos neutros na casa" viram "a casa usa os atributos da cidade". O retrato e o espelho seguem neutros. A revisão confere que a checagem mudou de sentido, e não sumiu.
    - `check_home`, `check_home_start`, `check_home_view`, `check_window_view`, `check_mirror`, `check_footsteps`, `check_sky3d`, a bateria completa e o `--matriz`.
  - Captura: a sala às 13h, 17h30 e 22h, no loft (na torre) e na cabana (por dentro, na torre, até a 23.8), na Alta, na Média e na Leve; a saída de casa a 0 s, 1 s e 3 s; o espelho.
  - **Marco do dono:** as folhas "antes | depois" da luz da casa.
  - Manual: de dentro de casa, ande olhando a janela: a vista não deforma. Ponha a noite e veja as luzes acenderem lá fora. Saia e veja a imagem se acertar em ~2 s.
  - Commit: `Fase 23.5: o vidro e a luz de dentro`
  - **Resultado (2026-12-21):** `6dc874f` e `2877c4e` (o atlas de reflexos), juntados na `fase-23` em `00d674f`. A bateria completa e a matriz (`check_janela_de_verdade` e `check_endereco_casa`) deram TUDO OK. **O dono aprovou as folhas, com o halo da noite mais calmo** (a 23.5.1). A revisão de risco está rodando.
    - **O que saiu:**
      - da casa: o `Environment` e os atributos próprios, a luz do dia falsa (`Daylight`, `COVERED_DAYLIGHT`) e o `set_framing`;
      - do jogador: o `INDOOR_CAMERA_FAR`;
      - da cidade: o `_add_window_view_point` e as `WINDOW_VIEW_*`;
      - da qualidade: o `GraphicsQuality.apply_indoor_light`.
    - **A assinatura nova:** `set_indoors(on: bool, hidden_layers: int = 0)`.
    - **Os valores finais:**
      - o olho: de 25 a 1600, com velocidade 0,7;
      - `SUN_FACING_FADE` 0,12 e `LAMP_NIGHT_SCALE` 0,5;
      - `PROBE_MARGIN` 0,4 e `GLASS_FADE_SECONDS` 1,5;
      - `WindowView.FADE_IN_SECONDS` 1,5 (era 3,5).
    - **O atlas de reflexos (decisão da coordenadora):** uma sonda só criava o atlas padrão da Godot, com 64 lugares e ~490 MB de memória de vídeo. Com `rendering/reflections/reflection_atlas/reflection_count=8` no `project.godot`, a sonda custa ~67 MB: a casa vai de 535 MB na base para 602 MB. A sonda da casa é a única do projeto, e o `check_janela_de_verdade` confere os 8 lugares.
    - **A medida** (desktop, Alta, 200 jogos, sem vsync, três rodadas alternadas; FPS médio):

      | trecho | 13h antes → depois | 22h antes → depois |
      |---|---|---|
      | rua | 305 → 296 | 281 → 280 |
      | casa | 381 → 336 | 375 → 273 |
      | espelho | 377 → 346 | 384 → 307 |
      | montanha | 390 → 390 | 354 → 354 |

      A casa desenha ~600 objetos a mais por quadro, e o pior quadro dela é de 10 ms.
    - **Para a 23.8:** pela janela da cabana, no pé da trilha, aparece a mureta, uma grade escura a ~1 m, bem na frente da vista.
    - **Para as folhas do dono:** às 22h, na Alta, as luminárias ganham um halo forte, principalmente na cabana, porque o olho abre na sala escura e o glow da noite entra. Às 13h, o lado de fora fica estourado.
    - **Para a 23.10:** os campos do perfil que ninguém lê mais (`window_view_zoom`, `window_view_pitch_degrees`, `daylight_energy`, `daylight_color`) saem pelos geradores. O retrato continua sendo tirado na Alta e na Média, só para o espelho.
- [x] **23.5.1 A luz da noite mais calma** — `965dc6b`, 2026-12-22 (tamanho: pequena, ajuste de valor · quem: Sonnet, worker; ou Opus, se a revisão de risco da 23.5 pedir correção de código · esforço: medium · trilha A)
  - Faz:
    - às 22h, na Alta e na Média, as luminárias e a lareira com menos halo dentro de casa, principalmente na cabana: a força delas à noite e, se preciso, o glow dentro de casa;
    - às 13h, o lado de fora um pouco menos claro visto de dentro, pela sensibilidade mínima ou pela sonda, sem escurecer a rua;
    - os achados da revisão de risco da 23.5, se houver.
  - Teste: `check_janela_de_verdade`, `check_luz_de_cinema`, `check_home` e a matriz do `check_janela_de_verdade`.
  - Captura: a folha "antes | depois" da sala às 13h e às 22h, no loft e na cabana, na Alta. O dono confere na rodada final.
  - Commit: `Fase 23.5.1: a luz da noite mais calma`
  - **Resultado (2026-12-22):** `965dc6b`, juntado na `fase-23` em `5c1c8b2`. Os testes do pedido, a matriz do `check_janela_de_verdade` e a bateria completa (já com a 23.9) deram TUDO OK; as folhas estão em `game-hub-referencias/fase-23/23.5.1/`.
    - **Os valores:**
      - as luminárias de dia (`lamp_day_scale`, pelos geradores) foram de 0,5 para 0,9, e as da noite ficaram em 0,5 (`LAMP_NIGHT_SCALE`);
      - à noite, o que brilha na sala baixa: o emissivo a 0,35 (`GLOW_NIGHT_SCALE`), as cúpulas sem sombra do loft a 0,6 (`SHADE_NIGHT_SCALE`) e o fogo da lareira a 0,5 (`FIRE_NIGHT_SCALE`);
      - o olho e a sonda ficaram como estavam.
    - **Por quê:** baixar as luminárias à noite piorava, porque o olho abre mais na sala escura. Quem vira halo é o que brilha, e é isso que desce. A sala mais clara de dia faz o olho abrir menos às 13h.
    - **A medida:** o halo às 22h foi de 1,6% para 0,5% da tela no loft e de 4,8% para 3,9% na cabana. Às 13h, o brilho da janela do loft caiu ~7%. A rua ficou igual.
    - **Os achados da revisão da 23.5:** o `check_weather_director` repõe o sol depois de cada `force` e confere a proporção exata; a sabotagem ficou vermelha em qualquer hora. O `check_janela_de_verdade` confere o sol falso depois do `move_to` e com o Sky3D.
    - **Os achados para a 23.5.2:** a sonda da sala quase não ilumina a sala (com a luz ambiente em 0 ou em 5, as capturas saem quase iguais); o halo que sobra na cabana é a chama da lareira, cujo shader não tem força regulável; o `capturar_casa.gd` não espera o olho se acertar (90 quadros, com o olho a meio caminho).
- [x] **23.5.2 A sonda que ilumina a sala** — `71e6fee`, 2026-12-22 (tamanho: pequena, diagnóstico e ajuste · quem: Opus, worker · esforço: high · trilha B, worktree `sonda`, em paralelo com a 23.8)
  - Faz:
    - acha por que a `ReflectionProbe` da sala (`_build_probe`, interior, `AMBIENT_COLOR`) quase não muda a luz da sala, e conserta; ou, se a sonda não serve à luz ambiente aqui, diz por quê e decide com a coordenadora se ela fica só para os reflexos;
    - a chama da lareira da cabana (`cabin_decor.gd`, aditiva, `ALBEDO * 4`) ganha uma força regulável, e baixa à noite com o `FIRE_NIGHT_SCALE`;
    - o `capturar_casa.gd` espera o olho se acertar antes de cada foto, para as folhas da rodada final compararem o olho assentado.
  - Teste: `check_janela_de_verdade` (a luz ambiente da sonda muda a sala, medida), `check_home_profile`, `check_home`, `check_luz_de_cinema` e a matriz do `check_janela_de_verdade`.
  - Captura: a sala às 13h e às 22h, no loft e na cabana, na Alta, antes e depois.
  - Commit: `Fase 23.5.2: a sonda que ilumina a sala`
  - **Resultado (2026-12-22):** `71e6fee`, juntado na `fase-23`. Os testes do pedido e a matriz do `check_janela_de_verdade` deram TUDO OK; as folhas estão em `game-hub-referencias/fase-23/23.5.2/`.
    - **A causa:** a borda da sonda (`blend_distance`), que a Godot põe em 1 m. As paredes, o chão e o teto ficam a 20 cm da borda da caixa, então quem iluminava a sala era o céu da cidade. O conserto é `blend_distance = 0.0`.
    - **A prova** (brilho médio no loft às 13h, com a luz ambiente em 0 e em 5): no sofá, 89,0 → 92,0 com a borda de 1 m e 55,1 → 98,8 com a borda 0. O `tools/medir_sonda.gd` (novo) repete a medida.
    - **Os valores:** a luz ambiente do loft foi para 3,0 de dia e 0,9 à noite, e a da cabana para 2,5 e 0,9. A chama da lareira baixa à noite junto com a luz do fogo.
    - **O que se vê:** de dia, some o brilho cinza do céu no chão e nos móveis; o sofá fica 13% mais escuro no loft e 16% na cabana. À noite, a lareira tem chama com desenho, em vez de um clarão. A rua ficou igual.
    - **O teste:** a bateria roda sem janela e não mede brilho; ela confere que a sala inteira cabe na parte da caixa onde a sonda vale por completo.
    - **Para a 23.10:** o `capturar_casa.gd` já espera o olho; o `capturar_pontos.gd` (a rua) ainda não. O `capturar_casa.gd` cai ao fechar, depois de salvar as fotos (já era assim).
- [x] **23.6 A chuva para no telhado** — `9f857e9`, 2026-12-21 (tamanho: pequena · quem: Sonnet, worker · esforço: medium · trilha A)
  - Faz:
    - dentro de casa, a chuva e a neve continuam caindo lá fora; sai a `INDOOR_PRESENCE` que as escondia;
    - as gotas morrem no telhado (a caixa da casa: colisão das partículas ou descarte no shader);
    - um `FogVolume` negativo do tamanho da sala, na Média e na Alta;
    - o som abafado continua como hoje.
  - Arquivos: `worlds/city/district_weather.gd`, `worlds/city/rain_streak.gdshader` (se for pelo shader), `worlds/home/home.gd`, `tests/check_weather.gd`.
  - Teste: `check_weather` (dentro de casa, com chuva, a chuva emite e a caixa da casa existe; o volume negativo existe na Média e na Alta), `check_weather_director`, `check_home`.
  - Captura: a janela na chuva forte, de dentro, na Alta.
  - Commit: `Fase 23.6: a chuva para no telhado`
  - **Resultado (2026-12-21):** `9f857e9`, juntado na `fase-23` em `47abe6b`; a bateria completa deu TUDO OK.
    - **A escolha:** a colisão das partículas, e não o shader. Uma caixa `GPUParticlesCollisionBox3D` (`RainRoof`, filha da casa, 3 m acima do teto) serve à chuva, à neve, às folhas e à poeira; a partícula some ao tocar nela, e a cidade não conhece a casa. O teste confere o nó e o lugar dele, inclusive depois do `move_to`.
    - **O que mudou:** saíram a `INDOOR_PRESENCE` e o "não emite em casa" do `DistrictWeather`; em casa, só os respingos do chão ficam desligados, porque nascem na altura dos pés. O `RoomFogCut` (um `FogVolume` negativo do tamanho da sala) existe na Alta e na Média e sai na Leve. A torre ganhou as caixas `CoreRainRoof` e `LandingRainRoof`, porque a chuva atravessava o saguão e o patamar.
    - **A folga de 3 m** veio da captura: com 0,7 m ainda passavam gotas sob o teto. Fica uma coluna seca de ~3 m acima do telhado, que não se nota de fora.
    - **Para a 23.8:** a caixa da cabana tem de cobrir também a varanda, e a chuva no endereço da trilha não foi capturada. O volume negativo foi conferido só pelo teste.
- [x] **23.8 A cabana no pé da trilha** — `b4c2f62`, 2026-12-22 (tamanho: grande, geometria e integração com a montanha · quem: Opus, worker novo · esforço: high · trilha A, depois da amostra da 23.7 aprovada)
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
  - **Resultado (2026-12-22):** `b4c2f62`, juntado na `fase-23` em `5a55c7e`. No worktree, a bateria completa (120 testes) e a matriz do `check_endereco_casa` e do `check_cabana_trilha` deram TUDO OK; quatro sabotagens ficaram vermelhas. As folhas estão em `game-hub-referencias/fase-23/23.8/`.
    - **Como funciona:** a cidade cria a cabana por fora (`worlds/city/home_cabin.gd`, `_sync_home_cabin`) quando a casa está em `"trilha"` e a tira quando ela sai: troca de tema, visita e troca de qualidade. A montanha reserva uma clareira plana de 19 × 22 m (`BackdropTerrain.reserve_trailhead`), sem pinheiro nem rocha, com o chão da sala 0,51 m acima da neve. A parede invisível da trilha ganhou um portão que só abre com a cabana lá.
    - **A janela** ficou a ~8 m da mureta: a grade aparece embaixo, e a cidade fica livre. O vão da casca deixa o retrato da Leve e o espelho verem a cidade.
    - **Corrigido no caminho:** quem saísse da cabana de um amigo ficaria preso no quintal ao fim da visita (agora entra em casa, como na torre); a luz de dentro da porta vazava para o forro da varanda.
    - **Fora da lista de arquivos:** `heightfield.gd`, `terrain_mesh.gd` e `trail_dressing.gd`, porque a clareira e o portão dependem deles.
    - **Para a 23.10:** a cabana na chuva e na neve não foi capturada; o custo dela na Alta não foi medido; o `check_cabana_trilha` entra no `GRUPO_MATRIZ`. A Godot cai se o tema muda no mesmo quadro em que o programa fecha (só visto em script; a saída normal deu certo em 3 de 3).
- [x] **23.8.1 O buraco na neve do portão** — `f059132`, 2026-12-22 (tamanho: pequena, achado da coordenadora nas folhas da 23.8 · quem: Opus, o mesmo worker da 23.8 · esforço: high · em paralelo com a 23.12)
  - Faz: na entrada da trilha, à esquerda de quem passa o portão, falta um pedaço do terreno, e aparece o chão cinza (grande na Leve, um canto na Alta); a neve cobre tudo até a mureta, nas três qualidades; o `check_cabana_trilha` entra no `GRUPO_MATRIZ`.
  - Teste: uma checagem que fica vermelha com o buraco de volta, `check_cabana_trilha`, `check_backdrop_scatter`, `check_mountain_trail`, `check_mountain_fallback`.
  - Captura: o portão na Leve, na Média e na Alta, antes e depois.
  - Commit: `Fase 23.8.1: o buraco na neve do portão`
  - **Resultado (2026-12-22):** `f059132`, juntado em `8e0bf66`. As folhas estão em `game-hub-referencias/fase-23/23.8.1/`.
    - **A causa** era antiga, de antes da 23.8: a faixa plana entre a mureta e a montanha ficava 25 cm embaixo do chão cinza de fora da cidade. Só a trilha e a clareira da cabana escapavam.
    - **O conserto** (`heightfield.gd`, `foot_snow`): a neve cobre o pé da montanha até a mureta, nas três qualidades, sem plantar mais árvores.
    - **O teste** (`check_mountain_trail`) olha os triângulos da malha nas três qualidades, e ficou vermelho com o terreno antigo de volta. O `check_cabana_trilha` entrou no `GRUPO_MATRIZ`.
    - **O risco escuro atrás da cerca** (`7882935`, juntado em `335b848`): nasceu na 23.8. O corte da clareira no morro ficava tão íngreme que o shader trocava a neve por rocha. Agora o barranco sobe no máximo 0,64 m por metro, só até 30 m da clareira. O `check_terrain` cobra o contrato novo do pé da montanha. Os 29 testes que tocam o terreno deram TUDO OK, e cada checagem nova ficou vermelha com o defeito de volta.

**Trilha B: as peças** (num worktree, em paralelo com a A)
- [x] **23.3 O elevador** — `e099b75`, 2026-12-21 (tamanho: grande, uma peça nova com o jogador e a física · quem: Opus, worker novo · esforço: high · trilha B, worktree `elevador`)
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
  - **Resultado (2026-12-21):** juntada na `fase-23` (`50c7516`), com a bateria completa TUDO OK.
    - **A API:** `Elevator.setup(cabine_de_baixo, cabine_de_cima, "T", "10")`, `locked_reason`, os sinais `departed`/`arrived` e o estático `Elevator.carry(corpo, de, para)`.
    - **As medidas:** a cabine tem 1,6 × 1,6 m por dentro (~2,2 × 1,9 m por fora), com a porta virada para +Z e o painel a 1,15 m. O poço da torre não pode ter piso embaixo da cabine.
    - **Os sons:** `elevator_hum.wav` e `elevator_chime.wav`, gerados pelo `make_sounds.py`. Folha em `game-hub-referencias/fase-23/23.3/`.
    - **Pendência:** o `Player` não tem um "mover mantendo a pose". O `carry` usa o `teleport_to` e devolve o olhar e a velocidade. Um `Player.carry_by()` único serviria ao elevador e ao `move_to` da casa: fica com a 23.2/23.4. O `teleport_to` também zera o giro do avatar na 3ª pessoa "livre".
- [x] **23.7 A amostra da cabana por fora** — `ef0efa0`, 2026-12-21 (tamanho: grande, modelo 3D · quem: Opus, worker novo · esforço: high · trilha B, worktree `cabana`)
  - Faz:
    - um script de Blender refazível (`tools/blender/gerar_cabana_fora.py`, com as peças comuns de `comum.py`) que gera a casca de fora da cabana: troncos, telhado com neve, varanda e chaminé;
    - as medidas casam com a sala da `Home` (`ROOM_SIZE`, a janela e a porta);
    - uma malha por material e um orçamento de ~800 KB (FLUXO);
    - uma folha de amostra, com a cabana de frente, de lado e à noite, com a janela acesa.
  - Arquivos: `tools/blender/gerar_cabana_fora.py` (novo), `assets/models/home/cabin_exterior.glb` (e o `.import`; na pasta e no padrão de nome dos modelos da casa, como o `fireplace.glb`), `tests/check_home_models.gd` (o modelo carrega e cabe no orçamento).
  - Teste: `check_home_models`.
  - **Marco do dono:** aprova a amostra antes da 23.8. Sem aprovação, a amostra volta para ajuste.
  - Commit: `Fase 23.7: a amostra da cabana por fora`
  - **Resultado (2026-12-21):** juntada na `fase-23` (`ef0efa0`). O modelo tem 794 KiB e 17.473 triângulos, em cinco malhas (`wood`, `stone`, `roof`, `snow`, `chinking`). A folha está em `game-hub-referencias/fase-23/23.7/`. **O dono pediu "mais rústica"**, e o ajuste é a 23.7.1.
- [x] **23.7.1 A cabana mais rústica** — `71f334b`, 2026-12-21 (tamanho: pequena, ajuste do modelo · quem: Opus, worker novo · esforço: high · trilha B, worktree `cabana2`)
  - Faz, no `gerar_cabana_fora.py`:
    - troncos mais tortos e variados, com as pontas dos cantos de comprimentos diferentes;
    - a massa entre os troncos mais larga e irregular;
    - a chaminé de pedras de rio, maiores e mais redondas;
    - mais neve e mais pingentes;
    - uma tora de rachar lenha com um machado.
    As medidas que casam com a sala não mudam.
  - **O orçamento cede para ~1 MB** (decisão da coordenadora, 2026-12-21): o modelo tinha só 6 KiB de folga, e o pedido acrescenta peças.
  - Teste: `check_home_models`. Captura: a mesma folha, "antes | depois".
  - **Marco do dono:** aprova a amostra nova antes da 23.8.
  - Commit: `Fase 23.7.1: a cabana mais rústica`
  - **Resultado (2026-12-21):** juntada na `fase-23` (`9a7d898`) e **aprovada pelo dono**. O modelo tem 1.001 KiB e 25.427 triângulos, nas mesmas cinco malhas; a cabeça do machado mora na malha `chinking`. A folha "antes | depois" está em `game-hub-referencias/fase-23/23.7.1/`.
    - **Para a 23.8:** o close do machado à noite sai preto, porque a cena de amostra não tem luz ali; a luz da cabana na cidade é da 23.8. A face norte da chaminé fica na sombra, e o tom final da pedra é escolhido na 23.8.
- [x] **23.9 A neve no vidro da cabana** — `645ea13`, 2026-12-21 (tamanho: pequena · quem: Sonnet, worker · esforço: medium · trilha B, worktree `neve-vidro`, depois da 23.5 juntada)
  - Faz:
    - quando o que cai no endereço é neve, o vidro mostra flocos grudados e flocos caindo de lado, sem gota escorrendo nem lente;
    - quando é chuva, continuam as gotas;
    - quem diz é o tempo que a cidade já passa à casa, e não um campo no perfil.
  - Arquivos: o shader do vidro da 23.5, `worlds/home/home.gd` (o tipo do tempo), `worlds/city/city.gd` (se a casa ainda não recebe o tipo), `tests/check_weather.gd` ou `tests/check_home.gd`.
  - Teste: com neve no endereço, o vidro recebe "neve"; com chuva, "chuva".
  - Captura: o vidro da cabana na neve e o do loft na chuva.
  - Commit: `Fase 23.9: a neve no vidro da cabana`
  - **Resultado (2026-12-21):** `645ea13`, juntado na `fase-23` em `431018f`; os testes do que mudou (`check_weather`, `check_weather_director`, `check_home`, `check_janela_de_verdade`, `check_endereco_casa`) deram TUDO OK.
    - **O caminho do tipo:** a cidade acha o `DistrictWeather` que cobre a casa (`covers_point`) e passa o `current_kind()` pelo `Home.set_weather_kind`, a cada `Home.moved` e logo depois de o clima nascer. A força continua pelo `set_weather_rain`, e o `WeatherDirector` não mudou. A casa só sabe que é `"neve"`; não conhece o bioma.
    - **O vidro:** com o uniform `snow`, a força da chuva vira a da nevasca: flocos grudados e flocos caindo de lado, em três planos, sem gota escorrendo nem lente. Vale no vidro transparente e no retrato da Leve.
    - **O teste** (`check_weather`, `_check_glass_kind`): o loft na torre recebe `"garoa"`, a cabana no pé da trilha recebe `"neve"`, e o `move_to` de ida e volta acompanha. A sabotagem (o tipo forçado a `"garoa"`) ficou vermelha.
    - **Para a rodada final:** a nevasca forte ficou densa (as constantes `presence` e `many` do shader); de perto, os flocos também cobrem a parede do vão da janela, como a chuva do loft já fazia.

**A cama (pedida pelo dono em 2026-12-21)**
- [x] **23.11 A amostra da cama** — `93eabad`, 2026-12-21 (tamanho: grande, modelo 3D · quem: Opus, worker novo · esforço: high · trilha B, worktree `cama`)
  - Faz:
    - um script de Blender refazível (`tools/blender/gerar_cama.py`, com as peças comuns de `comum.py`), no padrão da poltrona e da lareira;
    - **duas camas de casal** (~1,4 × 1,9 m, a cabeceira a ~1 m), uma por tema:
      - a do loft: baixa, de plataforma;
      - a da cabana: de madeira rústica, com colcha (no tom da cabana mais rústica da 23.7.1);
    - o colchão, o travesseiro e a roupa de cama em malhas próprias, para o corpo deitar no lugar certo;
    - uma malha por material, ~300 KiB por cama;
    - uma folha de amostra com as duas camas, com a pessoa de 1,75 m para a escala.
  - Arquivos: `tools/blender/gerar_cama.py` (novo), `assets/models/home/bed_loft.glb` e `assets/models/home/bed_cabin.glb` (e os `.import`), `assets/models/home/README.md`, `tools/blender/README.md`, `tests/check_home_models.gd`.
  - Teste: `check_home_models` (carrega, cabe no orçamento, as malhas, a altura do colchão).
  - **Marco do dono:** aprova a amostra antes da 23.12.
  - Commit: `Fase 23.11: a amostra da cama`
  - **Resultado (2026-12-21):** juntada na `fase-23` (`06aac10`) e **aprovada pelo dono**. A folha está em `game-hub-referencias/fase-23/23.11/`.
    - **Os arquivos:** `bed_loft.glb` (214 KiB) e `bed_cabin.glb` (273 KiB). Os tampos dos colchões ficam a 0,45 e 0,55 m, e o topo dos travesseiros a (±0,335; 0,586; −1,76) e (±0,335; 0,686; −1,825).
    - **O contrato** fica no README dos modelos: a origem no chão, no meio do pé da cama, e a cabeceira no −Z. As malhas são `wood`, `fabric`, `mattress`, `sheet`, `pillow`, `blanket` e `quilt`, e o `home_models.gd` não precisou mudar.
    - **Os tons definitivos** de cada peça ficam nos `*_decor.gd`, pela 23.12.
- [x] **23.12 Dormir para fechar o hub** — `9668f4b`, 2026-12-22 (tamanho: grande, uma interação nova com o corpo, a câmera e o fechar do hub · quem: Opus, worker novo · esforço: high · trilha A, depois da 23.8 juntada e da 23.11 aprovada)
  - Faz:
    - **a cama em todas as versões da casa:** no loft e na cabana, em todas as disposições do catálogo, num lugar livre que não tape a janela nem o caminho da porta. Se nenhum lugar fixo couber, nasce uma âncora nova no `HomeLayout`, pelos geradores;
    - **a interação:** olhar a cama e apertar E ("E para dormir"):
      - **na 3ª pessoa:** o corpo vai até a beirada, senta e deita, com a cabeça no travesseiro. O modelo de hoje (Quaternius) não tem um clipe de deitar: as poses são feitas por código no esqueleto, e a fase do corpo (item 11) refina. A câmera fica com o jogador;
      - **na 1ª pessoa:** uma piscada (a tela escurece rápido) e o jogador abre os olhos já deitado, olhando o teto e a janela. A câmera nunca é levada até o travesseiro: ela troca de lugar no escuro (Pronto para VR);
      - **os olhos fechando:** as pálpebras (duas faixas escuras, de cima e de baixo, com uma piscada no meio) fecham devagar em ~3 s, e o hub fecha pelo mesmo caminho do menu (`HubWindow.quit_hub`);
    - **para não fechar sem querer:** mexer-se (andar, olhar, Esc) enquanto os olhos fecham levanta o jogador e cancela. Com apps abertos, o cartão avisa "N apps abertos vão fechar", como o menu, e pede um segundo E;
    - **a visita:** os amigos veem o seu avatar deitado (a pose vai na receita da visita); fechar o hub encerra a visita como o menu já faz.
  - Arquivos: `worlds/home/home.gd`, `worlds/home/themes/*_decor.gd`, `worlds/home/home_bed.gd` (novo, o nome final é do worker), `profiles/home_layout.gd` e o catálogo (se nascer âncora, pelos geradores), `player/player.gd` e `player/player_avatar.gd` (deitar), `components/avatar/avatar_body.gd` (as poses), `ui/screen_fade.gd` ou um efeito novo de pálpebras, `worlds/home/home_visit.gd` (a pose deitada), `tests/check_cama.gd` (novo).
  - Teste:
    - **`check_cama`:**
      - a cama existe nos dois temas e em todas as disposições, sem tapar a janela nem a porta;
      - olhar e apertar E deita o jogador;
      - na 1ª pessoa, a câmera só troca de lugar com a tela escura;
      - mexer-se durante os olhos fechando cancela e nada fecha;
      - sem cancelar, o caminho do `quit_hub` é chamado (com um gancho de teste, sem fechar a bateria);
      - com apps abertos, o primeiro E só avisa.
    - Sabotar uma cópia para ver o teste ficar vermelho.
    - `check_home`, `check_home_visit`, `check_mirror`, `check_input_device` e a bateria completa.
  - Captura: a cama no loft e na cabana; o deitar em 3ª pessoa; a vista deitada em 1ª pessoa; os olhos fechando.
  - Manual: em casa, olhe a cama e aperte E: o personagem deita e os olhos fecham devagar. Mexa o mouse antes de fecharem: ele levanta. Repita sem mexer: o hub fecha.
  - Commit: `Fase 23.12: dormir para fechar o hub`
  - **Resultado (2026-12-22):** `9668f4b`, juntado na `fase-23` em `dffbaa6`. As folhas estão em `game-hub-referencias/fase-23/23.12/`.
    - **O lugar:** solta no meio da sala, igual nas três disposições e nos dois temas, no vão entre a passagem da janela e a do computador, com a cabeceira para o sul. As paredes já são todas dos móveis; não nasceu âncora, e o catálogo não mudou.
    - **Como funciona:** o `HomeBed` (`worlds/home/home_bed.gd`) conduz tudo, e o enfeite de cada tema a veste. O `AvatarRest` faz as poses por código (0 em pé, 1 sentado, 2 deitado). Na 3ª pessoa o corpo contorna, senta e deita em 2,7 s, com a câmera parada; na 1ª, a câmera troca de lugar uma vez, no escuro. As pálpebras fecham em 3 s, e o hub fecha pelo `quit_hub`, com código 0 no loft e na cabana.
    - **Desistir:** andar, pular, olhar em volta com os olhos fechando, Esc ou trocar de janela. Um jogo que abre ou uma viagem tiram o jogador da cama.
    - **A visita** vê o amigo deitado pelo lugar dele na cama: nenhum campo novo na rede.
    - **Os testes:** o `check_cama` e os outros seis da lista deram TUDO OK; três sabotagens ficaram vermelhas. A bateria completa, já com a 23.8.1, deu 119 de 120: o `check_terrain` ainda cobrava o pé da montanha antigo (acertado na 23.8.1).
    - **Fica como está:** duas pessoas deitadas do mesmo lado ficam uma por cima da outra; em VR, as pálpebras precisam ir para a frente da câmera.

**Fechamento**
- [x] **23.10.1 A faxina antes da conferência** — `26cd79c`, 2026-12-22 (tamanho: pequena · quem: Sonnet, worker · esforço: medium · trilha B, worktree `faxina`, em paralelo com a 23.8)
  - Faz:
    - saem do perfil da casa os campos que ninguém lê mais (`window_view_zoom`, `window_view_pitch_degrees`, `daylight_energy`, `daylight_color`), pelos geradores;
    - o `capturar_pontos.gd` e o `capturar_terceira.gd` esperam o olho se acertar, como o `capturar_casa.gd` (23.5.2);
    - o `capturar_casa.gd` deixa de cair ao fechar.
  - Teste: `check_home_profile`, `check_home`, `check_janela_de_verdade`.
  - Commit: `Fase 23.10.1: a faxina antes da conferência`
  - **Resultado (2026-12-22):** `26cd79c`, juntado em `cbca311`. Os testes do pedido deram TUDO OK. Nos `.tres`, só saíram as linhas dos quatro campos. As três ferramentas de captura caíam ao fechar (código 139) com a cidade montada; agora desmontam a cidade antes e saem com 0. Na rua e na 3ª pessoa, as fotos paradas esperam o olho; as de movimento ficam como estavam.
- [x] **23.10.2 O som de porta de verdade** — `594ca33`, 2026-12-22 (tamanho: pequena, pedido do dono · quem: a coordenadora · worktree `som-porta`)
  - Faz: a porta da rua da casa (loft e cabana) troca o som de porta de nave pelo de uma porta de madeira: o trinco ao abrir e a batida quando a folha encosta. O elevador e a entrada dos jogos ficam como estão.
  - Os sons: `doorOpen_1.ogg` e `doorClose_4.ogg`, do RPG Audio da Kenney (CC0, 2014), que o dono mandou baixar e aprovou de ouvido.
  - Teste: `check_home` (o trinco e a batida na hora certa), `check_torre_casa`.
  - Commit: `Fase 23.10.2: o som de porta de verdade`
  - **Resultado (2026-12-22):** `594ca33`, juntado em `8740a1c`. `check_home`, `check_torre_casa` e `check_elevador` deram TUDO OK, e a sabotagem (a batida cedo demais) ficou vermelha. A batida começa 0,12 s antes de a folha encostar; quem volta no meio do caminho não ouve o trinco nem a batida.
- [x] **23.10 Ajuste fino e conferência** — `766d8a2`, 2026-12-22 (tamanho: pequena · quem: a coordenadora; o ajuste de valor, se houver, por Sonnet, worker · esforço: medium)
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
  - **Resultado (2026-12-22):** `766d8a2`. **O dono aprovou as folhas, sem ajuste.**
    - **O ajuste fino** (achado nas folhas):
      - o saguão da torre às 22h: a luz foi de 1,4 para 7,0 (`LOBBY_NIGHT`), porque as paredes escuras sumiam;
      - a janela na Leve às 13h: o brilho extra das luzes do retrato (`view_glow`) agora vale só à noite; de dia ele estourava a neve, e a janela ficava quase branca;
      - o `capturar_casa.gd` devolve o tema só depois de desmontar a cidade, e deixa de cair ao fechar com a cabana.
    - **Os testes:** a bateria completa (121 testes) e a matriz padrão (8 combinações) deram TUDO OK no código final.
    - **A medida** (desktop, Alta, 200 jogos, janela de 1280 × 720, sem vsync; loft em três rodadas alternadas, FPS médio):

      | trecho | 13h `main` → `fase-23` | 22h `main` → `fase-23` |
      |---|---|---|
      | rua | 364 → 359 (−1%) | 339 → 336 (−1%) |
      | casa (loft) | 715 → 387 | 683 → 363 |
      | espelho (loft) | 741 → 408 | 712 → 386 |
      | montanha | 420 → 427 (+2%) | 386 → 392 (+2%) |

      Com a cabana (uma rodada): a rua foi de 358 para 326 às 13h e de 333 para 304 às 22h (−9%), e a casa, de 663 para 348 e de 644 para 329. A casa passa a custar o mesmo que a rua, porque desenha a cidade ao vivo; o pior quadro dentro dela foi de 11 ms. A cidade monta em ~7,2 s (eram ~6,1), e a memória de textura sobe ~55 MB. O monitor estava desligado durante a medida: os números servem para comparar as duas versões, e não com medidas antigas.
    - **As folhas** (`game-hub-referencias/fase-23/23.10/`): 1 a torre, 2 a casa por dentro, 3 a cabana por fora, 4 a chuva e a neve, 5 as qualidades, 6 o olho se acostumando, 7 a 3ª pessoa e o espelho, 8 dormir para fechar.
    - **O dono viu e aprovou como está:** a cama no meio da sala; a nevasca densa no vidro da cabana, que de perto também cobre a parede do vão; a sala troca de tema um instante antes de a tela escurecer.
    - **Conhecido:** a Godot escreve avisos internos ao fechar com a casa montada; a `main` faz igual, e com o hub aberto a troca de tema (8 vezes seguidas) não deu erro.
- O PR para a `main` é o #14 (2026-12-22), e o [Release 0.23.0](https://github.com/guitavaress/game-hub/releases/tag/v0.23.0) saiu no mesmo dia, a pedido do dono.

## Riscos
- **O `move_to` com o jogador dentro:** o tranco da câmera suavizada, o braço da 3ª pessoa batendo em algo no meio do caminho, ou o jogador caindo um quadro fora da sala. Pega-se no `check_endereco_casa` e em captura; a 23.2 tem revisão de risco.
- **A luz vazando:** resolvida pela 23.1. As emendas não vazam; o que vazava era a opacidade da sombra do sol, e o sol da cidade fica fora da sala.
- **O custo lá de cima:** medido pela 23.1. A casa cai de ~255 para ~200–220 FPS na Alta com as tampas, e a rua não muda. A 23.10 mede de novo com tudo pronto.
- **A rua de dia com o olho novo:** a faixa de 25 a 1600 escurece um pouco a rua às 13h. A 23.5 confere nas folhas, e a 23.10 na rodada final.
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
- 2026-12-20: **o portão passou.** O dono disse "pode continuar", com as recomendações do protótipo:
  - **a altura:** a casa a 30 m, com as placas escondidas da câmera em casa, em vez de subir a torre;
  - **o sol:** o falso fica, guiado pelo de verdade, e a luz do dia falsa sai;
  - **o espelho:** vê o retrato no lugar do vidro;
  - **a oclusão:** entra, só com o jogador em casa;
  - **o olho:** a velocidade 0,7 e a faixa de 25 a 1600.
- 2026-12-20: **as duas trilhas rodam em worktrees do Orca.** O checkout `C:\Projetos\game-hub` é dividido com outras sessões, que podem trocar a branch dele. A coordenadora junta cada entrega na `fase-23` nesse checkout, conferindo a branch no mesmo comando, e roda lá a bateria completa.
- 2026-12-20: **as capturas da fase rodam sempre pelo `tools/godot_da_bateria.sh`.** Com o `user://` normal, a praça mostra amigos de verdade com nome. A primeira rodada do protótipo saiu assim, e as imagens foram apagadas antes de qualquer folha.
- 2026-12-21: **o dono aprovou as folhas da luz da casa (23.5)**, pedindo menos halo à noite e o lado de fora menos claro às 13h: é a 23.5.1, junto com os achados da revisão de risco da 23.5.
- 2026-12-22: **a 23.5.1 achou que a sonda da sala quase não ilumina a sala.** A decisão "A luz da sala" conta com ela, então nasce a 23.5.2 (diagnóstico e ajuste), na trilha B, em paralelo com a 23.8. Ela leva junto a força da chama da lareira e a espera do olho no `capturar_casa.gd`, de que a rodada final precisa.
- 2026-12-22: **o dono aprovou a rodada final de folhas** e pediu o merge.
- 2026-12-22: **o som da porta da casa (pedido do dono)** entra na fase como 23.10.2, só na porta da rua da casa. Ele autorizou baixar o RPG Audio da Kenney (CC0), do OpenGameArt.
- 2026-12-22: **o dono atualizou para o Opus 5.6.** Os workers Opus passam ao `claude-opus-5-6`: a 23.8 e a 23.5.2 trocaram no meio do trabalho (pelo `/model`; cada uma repetiu só o passo interrompido), e a 23.12 e as próximas já nascem nele. O Sonnet continua no 5.5.
- 2026-12-21: **a cota de 5 h do Claude esgotou às ~13h e voltou às 16h.** Os workers da 23.6 e da revisão da 23.5 pararam e seguiram sozinhos, sem perder trabalho.
- 2026-12-21: **a cama entra na fase (pedido do dono).** Em todas as versões da casa, deitar na cama e fechar os olhos fecha o hub. O modelo é a 23.11 (trilha B, com amostra) e a interação é a 23.12 (trilha A, depois da 23.8), antes do fechamento. O corpo deita por poses feitas por código, porque o modelo da Quaternius não tem um clipe de deitar. Na 1ª pessoa, a câmera troca de lugar numa piscada, sem ser levada (Pronto para VR).
- 2026-12-21: **a amostra da cabana (23.7) voltou para ajuste.** O dono pediu "mais rústica", e o ajuste é a 23.7.1. O orçamento do modelo cede para ~1 MB.
- 2026-12-20: o modelo da 23.7 vai para `assets/models/home/cabin_exterior.glb`, na pasta e no padrão de nome dos modelos da casa, em vez de `assets/models/casa/cabana_fora.glb`.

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
11. Olhe a cama e aperte E: o personagem deita e os olhos fecham devagar. Mexa o mouse antes: ele levanta. Repita sem mexer: o hub fecha.
