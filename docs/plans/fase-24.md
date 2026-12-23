# Fase 24: O corpo com peso

**Status:** **feita em 2026-12-23,** com o merge na `main` (PR #17) e o [Release 0.24.0](https://github.com/guitavaress/game-hub/releases/tag/v0.24.0). As decisões foram aprovadas pelo dono no grilling de 2026-12-22 (duas rodadas), e no mesmo dia ele pediu a fase inteira.
**Branch:** `fase-24`, criada da `main` em `a82f06b` (depois do Release 0.23.0).

## Para o dono (até 10 linhas)
- **Primeiro, os seus dois consertos:** trocar loft → cabana na praça não fecha mais o hub, e a casa passa a ter uma janela só, com o vão seco por dentro. Eles saem numa versão 0.23.1, antes do resto.
- **O que você vai ver depois:** o seu corpo anda com peso. Ele acelera, freia, se inclina na curva, pisa em cada degrau e gira parado com os pés. A câmera balança com o passo, e a mão vai até a maçaneta e o botão do elevador.
- **Os gestos:** segurar **G** (↓ no controle) abre uma roda com seis: acenar, apontar, duas danças, comemorar e sentar no chão. O amigo vê o seu gesto e entra na mesma dança no compasso.
- **Os amigos na praça:** olham para você de perto, acenam uma vez e variam a pose.
- **A ordem:** consertos → versão 0.23.1 → protótipo jogável em três pesos. O resto só anda depois do seu "segue".
- **Agora:** os dois consertos saíram no [Release 0.23.1](https://github.com/guitavaress/game-hub/releases/tag/v0.23.1). O protótipo (24.4) foi aprovado, com o peso médio, e as 17 subetapas estão na `main`, no [Release 0.24.0](https://github.com/guitavaress/game-hub/releases/tag/v0.24.0). As três últimas são da luz: três defeitos (24.15), o fim de tarde com cor (24.16) e o dia que passa (24.17). O [spec](fase-24-spec.md) conta o resultado do ponto de vista de quem joga.
- **Decisões que esperam você:** nenhuma. Falta o seu teste manual, no fim deste arquivo.

## Contexto
É o [item 11 da ROADMAP](../ROADMAP.md#11-o-corpo-com-peso), pedido pelo dono em 2026-12-19 com o trailer "Welcome Home!" como referência ([registro](../design/referencia-ps-home-2026-12-19.md)). Hoje o corpo tem 4 animações, anda a 5 m/s e corre a 9 m/s (velocidade de atleta), desliza no chão, atravessa os degraus e vira de uma vez. O analógico do controle só tem "parado" e "tudo". O balanço da câmera é uma onda que não sabe onde o pé está.

Esta fase troca a base do movimento numa peça só (`components/avatar/`), que serve a você, às visitas e aos hologramas. Ela prepara os itens 6 (amigos andando) e 12 (avatares sem limite), e segue o [Pronto para VR](../INVARIANTES.md#pronto-para-vr): os pés, as mãos e a cabeça seguem alvos.

**Dois consertos entram antes**, a pedido do dono (2026-12-22): o hub que fecha ao trocar a casa estando na praça e a janela que parece dupla. O diagnóstico dos dois está pronto e provado (abaixo).

**O spec** (as histórias de usuário e a costura de teste): [fase-24-spec.md](fase-24-spec.md). **As palavras** (peso, passo, contato, giro parado, gesto, roda de gestos, caixilho, vão da janela): [GLOSSARIO.md](../GLOSSARIO.md).

**Referências fora do repositório:** `C:\Projetos\game-hub-referencias\fase-24\`.
- `diagnostico\`: as fotos da janela e da chuva (`folha_janela.png`, `folha_chuva.png`) e, em `provas\`, os roteiros que reproduzem o crash (`crash5.gd`, e `mini\`, um projeto mínimo).
- `fontes\`: as animações baixadas (`ual1\`, `ual2\`, `m2m\`). São dados de fora: abrem com `--disable-autoexec` no Blender e `-I` no Python.
- `medidas\`: os números dos clipes.

## Pronto quando
- **O crash:** abrir em casa, sair andando até a praça e trocar o tema (loft → cabana → loft → cabana) não fecha o hub e não gera nenhum aviso "did not unpair" no log, no editor e no executável.
- **A janela:** de dentro se vê um caixilho só, no loft e na cabana. As gotas ficam no vidro, e nunca por cima do tijolo ou da madeira do vão. De fora, a janela continua no lugar e acesa à noite.
- **O peso:** o dono escolheu o peso no protótipo, e o hub anda como o protótipo.
- **O pé:** no passo assentado, o pé em contato escorrega no máximo **3 cm** e afunda no máximo **2 cm**, no plano, na rampa e nos degraus.
- **A câmera:** na 1ª pessoa ela segue a cabeça do corpo, com o olhar firme. Com "Balanço da câmera" desligado, ela fica parada.
- **As mãos:** a mão toca a maçaneta da casa e o botão do elevador (a palma a até 3 cm), e a porta corre junto com ela. Ninguém espera a mão para passar.
- **Os gestos:** os seis funcionam na 1ª e na 3ª pessoa, no espelho e no encontro, e andar cancela.
- **A rede:** só entra um número, conferido; um hub de outra versão é recusado com o aviso de hoje.
- **Os hologramas:** olham, acenam uma vez e variam a pose.
- **Os vídeos:** o dono aprova um vídeo curto de cada situação (andar, parar, virar parado, curva, degrau, rampa, correr e frear, olhar em volta, porta, elevador e cada gesto), ao lado da abertura do trailer.
- **A medida:** o `medir_desempenho` no desktop (Alta, 200 jogos, 13h e 22h; rua, casa, espelho e montanha) e o `medir_encontro_casa` (4 pessoas), antes e depois, em rodadas alternadas. Não há teto; o número é mostrado. Para comparar, a Fase 23 fechou com a rua a 359/336 FPS, a casa a 387/363, o espelho a 408/386 e a montanha a 427/392.
- **Os testes:** a bateria completa e a `--matriz` passam, e cada recurso novo tem o seu `check_*`.

## O que o diagnóstico provou (2026-12-22)

### O hub que fecha ao trocar a casa
- **A causa é um defeito da Godot 4.7.2** (Forward+). Uma malha pareada com uma luz de máscara restrita, que muda `layers` ainda perto dela para uma camada que a luz não vê, deixa uma ligação velha. Quando a luz sai, a Godot escreve "BUG, indexing did not unpair geometries from light" e depois cai (sinal 11).
- **No hub:** ao sair de casa, o corpo troca a camada 16 pela 17 (`AvatarBody.set_render_layers` e `set_shadow_twin_layers`) perto do `Sunlight`, do `SunBounce` e do `DoorLight`. Trocar o tema refaz a casa (`Home._apply_choices`) e tira essas luzes. São 6 avisos (3 luzes × o corpo da 1ª pessoa e a sombra dele) e a queda.
- **A prova:** com `crash5.gd`, abrindo em casa, saindo andando e trocando o tema na praça, o hub cai na 1ª troca (saída 139). Com a correção em memória, 3 trocas seguidas com saída 0 e 0 avisos.
- **A correção:** esconder a instância no servidor de desenho, trocar a camada e mostrar de novo. Isso desfaz o par antes da troca.
  ```gdscript
  func _swap(mesh: MeshInstance3D, layers: int) -> void:
  	if mesh.layers == layers:
  		return
  	RenderingServer.instance_set_visible(mesh.get_instance(), false)
  	mesh.layers = layers
  	RenderingServer.instance_set_visible(mesh.get_instance(), mesh.is_visible_in_tree())
  ```
- **Por que a bateria não viu:** ela roda sem janela, e sem janela a Godot não acusa nada. Começar o teste fora de casa também não reproduz; só abrindo em casa, como o hub abre. A 23.10 chegou a anotar "avisos internos ao fechar", o mesmo sintoma, e testou a troca pelo caminho errado (padrão 1 das invariantes).

### A janela dupla
- **No loft há dois caixilhos:** o da casa (z ≈ −3,47, `Home._build_window`) e o da torre (z ≈ −3,90, `HomeTower._build_window`), este em `BoxMesh`, visível de dentro. Entre eles ficam ~40 cm de tijolo. Na cabana, o de fora só tem a face de fora (`HomeCabin._build_window_bars`), então de dentro só se vê um.
- **A chuva "entre as janelas"** é a que o shader desenha no vidro de dentro (`home_window.gdshader`): ela aparece por cima do tijolo do vão e do caixilho de fora. A chuva de verdade para no telhado, no lugar certo.

### As animações
- **O grátis da Quaternius tem 43 + 43 clipes**, e não "mais de 250" (o número é do pacote pago). Os úteis: andar, trote, corrida, parado, pulo em três partes, interagir e conversar.
- **O Mesh2Motion** (CC0, 43 arquivos baixados, com o hash conferido) cobre o que falta: andar de ré e de lado, 4 giros, 5 danças, aceno, comemoração, sentar no chão, abrir porta e poses paradas.
- **Os esqueletos batem:** os ossos de deformação do Mesh2Motion têm os mesmos 65 nomes da Quaternius (muda só `Head` para `head`).
- **O buraco de velocidade:** a velocidade natural dos clipes da Quaternius é 0,97 m/s (andar), 5,36 (trote) e 8,25 (corrida). As nossas (1,8, 3,5 e 6,5) caem entre eles. Os clipes do modelo de hoje andam a 1,59 e 3,78 m/s, quase nos nossos números. O protótipo compara as duas receitas.
- **Não existe pronto:** o passo de saída, o passo de parada e o "apontar". Saem de mistura, IK e código.
- **O Movie Maker precisa de janela:** com `--headless`, a Godot 4.7.2 cai ao gravar; com janela, grava certo.

## Decisões de arquitetura
- **O corpo é uma peça só, com uma entrada pequena.** O `AvatarBody` continua sendo o que o jogador, as visitas e os hologramas usam. Por fora, ele passa a oferecer:
  - `move(velocity: Vector3, on_floor: bool)`: a velocidade no espaço do corpo (frente e lado). Substitui o `animate(speed, on_floor)`; não ficam os dois.
  - `look_at_point(point)` e `look_ahead()`: para onde a cabeça olha.
  - `reach(target: Node3D)`, `is_touching() -> bool` e `release_hand()`: a mão que vai a um ponto do mundo.
  - `play_gesture(id: int)`, `stop_gesture()` e `get_gesture() -> int`.
  - `take_step() -> bool`: um pé tocou o chão (sai do `PlayerAvatar`).
  - `set_detail(level)`: o corpo longe desliga o IK.

  Por dentro, ele se divide em `avatar_motion.gd` (a mistura dos clipes, a inclinação, o giro e o pouso), `avatar_feet.gd` (os pés), `avatar_hand.gd` (a mão) e `avatar_gestures.gd` (a tabela). Quem usa o corpo não conhece essas peças. Os nomes podem mudar no worker; o contrato, não.
  Descartado: uma peça de movimento para cada um dos três (o mesmo passo feito três vezes).
- **A ordem dos modificadores do esqueleto é fixa e mora num lugar só:** clipe → pose da cama (`AvatarRest`) → quadril e pés → tronco e cabeça → mão → `HeadHider`. Deitado ou sentado, o IK dos pés e das mãos desliga.
  Quem lê a pose final (a foto do holograma, a câmera, os testes) usa o sinal `modification_processed`. Fora dele, a Godot devolve a pose de antes do IK (medido).
- **O esqueleto fala o padrão humanoide** (os nomes do `SkeletonProfileHumanoid` da Godot, os mesmos do VRM: `Hips`, `Spine`, `Chest`, `UpperChest`, `LeftUpperArm`…). O modelo de hoje ganha os nomes na importação (`BoneMap`), e o corpo novo do item 12 entra sem refazer nada. Os nomes ficam em constantes de um arquivo só.
  Descartado: manter os nomes de hoje e traduzir a cada uso.
- **As animações entram num `.glb` só, gerado por script.** O `tools/blender/juntar_animacoes.py` lê as fontes de fora do repositório, escolhe os clipes da lista, tira a malha e os ossos de controle, acerta a altura e exporta `assets/models/avatar/movimentos.glb`. A Godot passa o esqueleto para o humanoide na importação. Só entram os clipes usados, com o `LICENSE` de cada fonte e o crédito no README.
  Descartado: pôr os pacotes inteiros no repositório (15 MB cada) e converter ao abrir o hub.
- **O passo é uma mistura sincronizada pela fase do pé.**
  - Um espaço de mistura (`AnimationNodeBlendSpace2D`, frente e lado) com os clipes parado, andar, trote, correr, ré e lados. A 4.7.2 já sincroniza ciclos de durações diferentes (`sync_mode` e `cyclic_length`), então os pés não se cruzam no meio da mistura.
  - A cadência acompanha a velocidade real. A tabela de velocidade natural de cada clipe é dado medido, e não palpite.
  - A inclinação sai da aceleração, e o pouso, da velocidade da queda. Os dois são somados depois do clipe.
  - O *motion matching* (addon MIT 0.2, instável) fica só como leitura.
- **O peso mora no jogador, e o corpo só mostra.** O `Player` calcula a velocidade com uma aceleração e uma freada próprias, numa função pura, testável sem cena.
  - **Os números de partida:** em casa 1,8 m/s (Shift 3,5); na rua 3,5 (Shift 6,5). O protótipo acerta.
  - **O analógico** vale o quanto foi inclinado: sai o `.normalized()`, com zona morta radial. Com o teclado, a velocidade é a cheia.
  - **Peso não é atraso:** o corpo começa a se mover no mesmo quadro de física em que se aperta, e a câmera obedece ao mouse na hora, sempre.
- **O giro parado:** a câmera vira na hora, e o corpo espera. Até um limite (partida: 60°) só a cabeça e o tronco acompanham; depois, os pés dão o passo do giro. Vale na 1ª pessoa, na 3ª e no espelho.
- **Os pés acham o chão por raio e ficam onde pisaram.**
  - No contato, o pé trava no ponto do mundo em que tocou e solta quando a perna estica demais. É o que segura o escorregão em 3 cm.
  - O quadril desce para o pé mais baixo alcançar.
  - **A superfície dos pés:** a escada da cabana tem uma rampa invisível para o jogador (`HomeCabin._ramp`), e os degraus são só desenho. Ela ganha uma colisão só para os pés, na camada 5 (valor 16, livre hoje; a 4 é do `CameraBlock`). Onde há superfície dos pés, ela vence o chão. O jogador continua na rampa.
- **A câmera da 1ª pessoa segue a cabeça.** O `CameraFeel` troca a onda pelo deslocamento da cabeça do corpo (só a posição, com teto de poucos centímetros), e uma correção mínima mantém o olhar firme no ponto. O pouso, o FOV da corrida e o da porta ficam. Tudo passa pelo `CameraFeel`, a camada que a VR desliga e que a opção "Balanço da câmera" zera.
  A pose lida é a do corpo inteiro, antes do `HeadHider`.
- **A mão vai sozinha, a pedido de quem abre.** A porta e o elevador pedem ao jogador (`Player.reach_for(ponto: Node3D) -> bool`) e recebem "não" quando ele está longe, correndo, com gesto ou com a mão ocupada. No "não", abrem como hoje.
  - A folha da porta começa a correr quando a mão toca o puxador, ou depois de um prazo curto (partida: 0,35 s), o que vier antes. **A passagem nunca espera a animação.**
  - A maçaneta (a 1 m) e o painel do elevador (de 1,0 a 1,3 m) já estão na altura da mão. Nos portais dos jogos não há folha, então só se entra.
- **O gesto é um número.** A tabela tem o número, o nome, o clipe, se repete e se vale sentado. A roda, o corpo e a rede leem a mesma tabela.
  - **Os números não mudam nunca** (são contrato de rede): 0 nenhum, 1 acenar, 2 apontar, 3 dança 1, 4 dança 2, 5 comemorar, 6 sentar no chão.
  - **Apontar** é feito por código: o braço segue a mira por ~3 s. No hub do amigo ele aponta para onde o corpo está virado, porque a altura do olhar não viaja.
  - **Andar, pular, focar numa tela, viajar, deitar ou o hub dormir** cancelam. O corpo pergunta ao estado, e não ao caminho (padrão 1).
- **A roda de gestos** (`ui/gesture_wheel.gd`): segurar G (↓ no controle) abre; o mouse ou o analógico direito escolhe; soltar faz; soltar no meio não faz nada. Com ela aberta, a câmera não vira. Ela usa o tema do hub, some com o HUD e não abre com um painel aberto, na viagem, na abertura, no foco nem na cama. Na 1ª pessoa, a visão não muda, e a roda mostra a dica "V para se ver".
- **O gesto viaja como estado, dentro da pose.** A pose ganha o campo `g` (inteiro, 0 a 15). Como ela vai 20 vezes por segundo, um pacote perdido se conserta sozinho, e quem chega depois já vê a dança.
  - A `VERSION` sobe de 2 para 3, e o `MAX_FIELDS`, de 6 para 7: a pose repassada (`peer_pose`) já usa os 6 campos.
  - Fora da faixa ou de outro tipo, a pose é jogada fora, como hoje. Um número que o corpo não conhece vale 0.
  - Andar de lado e de ré não precisa de rede: a visita tira a direção das posições que já recebe.
- **Dançar junto se resolve em cada hub, sem rede:** um corpo que começa uma dança a até ~4 m de outro que já faz a mesma entra no compasso dele. Cada um vê os dois juntos na própria tela.
- **Os hologramas são o mesmo corpo, com pouca coisa ligada:** pose parada variada, a cabeça que olha para você a até ~4 m e um aceno por aproximação. Sem IK dos pés (eles flutuam 4 cm). A foto do rosto segue a cabeça depois dos modificadores.
- **O corpo longe economiza:** o IK liga a até ~12 m da câmera e desliga além disso, com folga para não piscar. O protótipo e a medida acertam o número.
- **A janela fica na face de fora da parede.** O vidro, as gotas e o caixilho da `Home` vão de z ≈ −3,49 para a face de fora (−3,80), e o peitoril cobre o vão. A sala é da casa, e o prédio continua sendo da cidade: a torre e a cabana ficam só com a face de fora (o vidro que acende à noite e o caixilho), que não aparece de dentro. A torre passa a fazer como a cabana já faz.
  Descartado: só esconder o caixilho de fora. As gotas continuariam desenhadas sobre o tijolo do vão.
- **O que a máquina sem janela não vê ganha uma prova com janela.** O `tools/provar_troca_de_casa.gd` repete o caminho do crash e falha com qualquer aviso "did not unpair" ou queda. Ele roda no desktop, pela fila, antes de cada merge que mexe em luz, em corpo ou em camadas. O FLUXO e o `tests/README.md` dizem isso.
- **Pronto para VR:** os alvos dos pés, da mão e da cabeça são nós que a VR pode trocar; nenhum gesto, giro ou porta mexe na câmera; a direção do olhar e a do corpo são separadas.

## Subetapas
**O portão é a 24.4:** depois dela o dono diz "segue" (ou pede ajuste), e o resto anda com o lote aprovado. A coordenadora dispara cada subetapa quando a anterior passa nos testes, nomeia a aba (`<trilha> · 24.N <assunto> (<modelo>)`) e manda os vídeos a cada entrega. No máximo dois workers grandes ao mesmo tempo, cada um no seu worktree. As trilhas se juntam na `fase-24`, com a bateria completa a cada junção.

- **Trilha A (o corpo e o jogador):** 24.1 → 24.3 → 24.4 → 24.5 → 24.6 → 24.7 → 24.9 → 24.11 → 24.12 → 24.14.
- **Trilha B (peças separadas):** 24.2 → 24.8 → 24.10 → 24.13.
- **As esperas:** a 24.3 espera a 24.1 e a 24.2; a 24.8 espera a 24.6; a 24.9 e a 24.10 esperam a 24.7 e a 24.8; a 24.13 espera a 24.11.

**Os consertos**
- [x] **24.1 O hub não fecha mais ao trocar a casa** — `83c1244`, 2026-12-22 (tamanho: pequena, a correção já está provada · quem: Sonnet, worker · esforço: medium · trilha A)
  - Faz:
    - **A troca de camada segura:** uma função só no `AvatarBody` (o `_swap` do diagnóstico), usada no `set_render_layers` e no `set_shadow_twin_layers`. O comentário diz o defeito da Godot e por que a malha se esconde antes.
    - **A prova com janela:** `tools/provar_troca_de_casa.gd`, a partir de `provas\crash5.gd`: abre em casa, sai andando, vai à praça e troca o tema 4 vezes. Sai com erro se o log tiver "did not unpair", ou se cair.
    - **O FLUXO e o `tests/README.md`** dizem quando rodar a prova.
  - Arquivos: `components/avatar/avatar_body.gd`, `tools/provar_troca_de_casa.gd` (novo), `tests/check_avatar.gd`, `docs/FLUXO.md`, `tests/README.md`, `docs/MAPA.md`.
  - Teste:
    - a prova com janela, antes (vermelha: cai) e depois (verde: 0 avisos);
    - `check_avatar`: a troca muda a camada das malhas e das cópias, deixa a malha visível se estava visível e escondida se estava escondida; e nenhum outro ponto de `components/avatar/`, `player/` e `components/remote_avatar/` escreve `layers` direto;
    - `check_player_avatar`, `check_remote_avatar`, `check_mirror` e `check_endereco_casa`.
  - Manual: com o loft, saia até a praça, abra Esc › Casa e troque para a cabana. O hub continua aberto. Volte ao loft e repita.
  - Commit: `Fase 24.1: o hub não fecha mais ao trocar a casa`
  - **Resultado (2026-12-22):** juntada na `fase-24` (`31c6986`), com a bateria completa TUDO OK (121 testes).
    - **A prova com janela:** antes, 6 avisos e a queda na 1ª troca; depois, 4 trocas, 0 avisos, saída 0 (`game-hub-referencias/fase-24/24.1/`).
    - **Para as próximas:** `bash tools/provar_troca_de_casa.sh` roda antes de cada merge que mexe em corpo, luz ou camada. O `check_avatar` só aceita a escrita de `layers` dentro do `AvatarBody._swap`.
- [x] **24.2 Uma janela só** — `4cf2c8a`, 2026-12-22 (tamanho: grande, geometria e shader · quem: Opus, worker · esforço: high · trilha B, worktree `janela-unica`)
  - Faz:
    - **O vidro, o quadro do espelho e o caixilho da casa** vão para a face de fora da parede; o peitoril cobre o vão.
    - **O vão** (os lados, o alto e o peitoril) é da sala: seco, com o material da parede e a luz de dentro.
    - **A torre** perde o caixilho em caixa e ganha o de face única, como a cabana. O vidro que acende à noite fica.
    - **Quem depende do lugar do vidro vai junto:** o ponto de vista do retrato, o quadro do espelho, o alvo do sol falso, a sonda da sala (hoje ela acaba em −3,70 e o vão vai até −3,80), a tampa de oclusão e o telhado da chuva. A distância do vidro sai de uma constante só.
    - Vale para os dois temas nos dois endereços: a cabana sem montanha mora na torre.
  - Arquivos: `worlds/home/home.gd`, `worlds/city/home_tower.gd`, `worlds/city/home_cabin.gd` (se preciso), `worlds/home/home_window.gdshader` (se preciso), `tests/check_janela_de_verdade.gd`, `tests/check_torre_casa.gd`, `tests/check_cabana_trilha.gd`.
  - Teste:
    - `check_janela_de_verdade`: o vidro e o caixilho estão na face de fora; nenhum caixilho da cidade tem face virada para dentro, nos dois temas e nos dois endereços; o retrato sai do meio do vidro; o quadro do espelho fica logo atrás dele;
    - `check_torre_casa`, `check_cabana_trilha`, `check_home`, `check_home_view`, `check_mirror`, `check_window_view` e a `--matriz` do `check_janela_de_verdade`.
  - Captura: folha "antes | depois", pelo ambiente da bateria: de frente, de lado e de perto; seco e com chuva forte; loft e cabana; 13h e 22h; Alta e Leve; a janela vista da praça; o espelho.
  - Manual: ponha chuva forte, fique de lado para a janela e olhe o vão. O tijolo está seco, e há um caixilho só.
  - Commit: `Fase 24.2: uma janela só`
  - **Resultado (2026-12-22):** juntada na `fase-24` (`a59f1bb`), com um conserto (`68987a7`, junção `8ae59b0`) e a bateria completa TUDO OK (121 testes).
    - O vidro, o caixilho, o peitoril e o quadro do espelho leem a mesma constante (`Home.WINDOW_Z`), e o caixilho visto da rua sai de `Home.outer_window_frame`, só com a face de fora.
    - A luz da sala variou no máximo 1,4%. As folhas estão em `game-hub-referencias/fase-24/24.2/`.
    - **O conserto:** a prova com janela, rodada às 17h35, deu 10 avisos. Não vinham da janela: já existiam na 24.1, e só apareciam com as luzes da praça acesas. O `HomeModels` liberava um modelo com `free()` no meio da montagem da sala, e as peças novas viravam par das luzes da torre do relógio antes de irem para a camada da casa. Virou `queue_free()`.
    - **Para as próximas:** nada da casa usa `free()` na hora (o `check_home_models` confere), e a prova com janela roda sempre às 22h do hub e falha se não houver luz acesa na praça.
- [x] **24.3 A versão 0.23.1** — `a006245`, 2026-12-22 (tamanho: pequena · quem: a coordenadora · esforço: medium · trilha A, depois da 24.1 e da 24.2 juntadas)
  - Faz: a versão no `project.godot`, o LEIA-ME do pacote, o README e a ROADMAP; a bateria completa e a `--matriz`; o PR da `fase-24` para a `main` só com os dois consertos e estes docs; o pacote (`tools/empacotar_windows.sh`) e o Release 0.23.1. O dono autorizou em 2026-12-22 (rodada 2). A folha da janela vai para ele antes do merge.
  - Antes: o `project.godot` do checkout principal precisa estar limpo (veja [Riscos](#riscos)).
  - Teste: o caminho do crash **no executável** do pacote, num `user://` de teste; `check_package` e `check_export_presets`.
  - Manual: baixe o 0.23.1, abra e troque a casa estando na praça.
  - Commit: `Versão 0.23.1: os consertos da troca de casa e da janela`
  - **Resultado (2026-12-22):** publicada no [Release 0.23.1](https://github.com/guitavaress/game-hub/releases/tag/v0.23.1), a partir da branch `release-0.23.1`.
    - A bateria completa (121 testes), a `--matriz` da janela e do endereço nas 8 combinações, a prova com janela e os testes do pacote: TUDO OK.
    - **O caminho do crash no executável:** o `GameHub.exe` da 0.23.0 cai na 1ª troca (saída 139). O da 0.23.1 faz as 4 trocas, com saída 0 e nenhum aviso.
    - O executável de Release não aceita `--script`. A prova entra por um `override.cfg` ao lado de uma cópia do exe, com um autoload de fora e uma pasta de dados de teste (`game-hub-referencias/fase-24/24.3/prova/`).

**O portão**
- [x] **24.4 O protótipo do corpo com peso** — `5c9e6c0`, 2026-12-22 (tamanho: grande, mas descartável · quem: Opus, worker novo · esforço: high · worktree `prototipo-24`, branch local `prototipo/fase-24`, que nunca entra na `main`)
  - Faz: uma pista para jogar, sem testes e sem polimento (skill `prototype`): calçada com guia, rampa, três degraus, uma porta de correr com puxador, uma curva fechada e uma reta. Abre com um comando.
    - O corpo de hoje, com os clipes novos, o IK dos pés, a cabeça, a câmera e a mão na porta.
    - **Três pesos na tecla 1, 2 e 3.** Partida: o tempo até a velocidade cheia (0,15 / 0,30 / 0,45 s), a freada (0,12 / 0,25 / 0,40 s) e a inclinação (2 / 5 / 8°). A tela mostra o peso, a velocidade, o escorregão e o quanto o pé afunda.
  - Responde, com números e vídeos:
    1. **Qual peso.** O dono joga e escolhe, ou pede um meio-termo.
    2. **Qual receita de passo** a 1,8, 3,5 e 6,5 m/s: a mistura dos clipes da Quaternius (0,97 / 5,36 / 8,25) ou os clipes do modelo de hoje (1,59 / 3,78) no meio. Vídeo lado a lado.
    3. **As velocidades:** se as de partida ficam, e quanto tempo leva da praça ao portal mais longe hoje e com elas (200 jogos).
    4. **Como passar as animações para o corpo:** a importação da Godot com o `BoneMap`, ou a conversão no Blender. Escolhe a que deixa os braços e os ombros sem torcer.
    5. **O pé:** o escorregão e o afundamento medidos em cada situação, com e sem a trava.
    6. **A câmera pela cabeça:** quantos centímetros, e se enjoa.
    7. **As danças:** um vídeo das cinco do Mesh2Motion (e a da Quaternius, de reserva), para o dono escolher duas.
    8. **O custo:** o tempo de um corpo com tudo ligado, de quatro e de dez, na Alta.
  - Arquivos: livres, só no worktree. Nada vai para a `fase-24`.
  - Entrega: o comando que abre a pista, os vídeos em `game-hub-referencias/fase-24/24.4/`, o veredito por pergunta e os números que fixam decisão. A coordenadora os registra aqui.
  - **Marco do dono:** joga os três pesos, escolhe o peso e as duas danças, e diz "segue".
  - **A escolha do dono (2026-12-22), com o "segue":** o peso **médio**; as danças **2 (Body Roll)** e **4 (Reach Hip)**; a **barra comprida** na porta da casa, com a pega a 1,25 m; a câmera pela cabeça fica.
  - **Resultado (2026-12-22):** o protótipo está pronto na branch local `prototipo/fase-24` (`5c9e6c0`). O relatório inteiro, os vídeos e o atalho estão em `game-hub-referencias/fase-24/24.4/`.
    1. **O peso:** os três valores de partida ficaram. A recomendação é o médio (0,30 s para arrancar, 0,25 s para frear, 5° de inclinação).
    2. **A receita de passo:** o andar e o correr do modelo de hoje, com a corrida da Quaternius só acima de 5,4 m/s. Só com a Quaternius, 3,5 e 6,5 m/s parecem câmera lenta.
    3. **As velocidades ficam.** Com 200 jogos, o portal mais longe fica a 291 m: 58 s hoje andando, 83 s a 3,5 m/s e 45 s correndo a 6,5. O do meio leva 47 s andando e 25 s correndo.
    4. **As animações:** a importação da Godot com o `BoneMap`, depois de regravar o modelo de hoje com o descanso em T. Assim o pior osso erra 1,8°; sem a troca, a canela torce 67°. Falta conferir os clipes do Mesh2Motion por esse caminho (24.5).
    5. **O pé:** a 60 quadros por segundo, 2,3 cm de escorregão e 0,9 cm de afundamento no pior caso, nos três pesos (sem a trava, 24 a 66 cm; o andar de hoje, 44 a 87 cm). **A 144, ainda falha em 7 de 27 situações** (degraus, guia e de lado, até 6,4 cm): o pé trava no quadro em que o chão dele cai da quina. A correção é da 24.8.
    6. **A câmera pela cabeça:** teto de 1,8 cm para o lado, 2,8 na altura e 1,5 para a frente.
    7. **As danças:** seis vídeos, sem braço torcido. As que mais se leem de longe são a 2 (Body Roll) e a 4 (Reach Hip).
    8. **O custo:** cerca de 0,3 ms de processador por corpo completo na Alta. Um corpo não aparece no quadro; dez somam 2,6 a 2,9 ms.
    - **Correções no plano:** a corrida de hoje anda sem escorregar a ~5,4 m/s, e não a 3,78 (a medida antiga olhava o tornozelo), e o corpo tem 1,80 m, e não 1,70.
    - **Para as próximas:** o `check_passo` mede a 30, 60 e 144 quadros; de lado, o quadril gira 55% (os clipes de lado são lentos demais); os giros são passinhos calculados (os clipes levam 2 a 3 s); a física anda a 60 por segundo sem suavizar a posição, e a 24.7 conserta isso.
    - **O puxador:** a 1 m do chão, ele some da tela na 1ª pessoa antes de a mão chegar. Com a barra comprida, a mão aparece inteira.

**Depois do "segue"**
- [x] **24.5 O esqueleto e as animações** — `2d4e2b0`, 2026-12-22 (tamanho: grande, asset e importação · quem: Opus, worker novo · esforço: high · trilha A)
  - Faz:
    - `tools/blender/juntar_animacoes.py` gera `assets/models/avatar/movimentos.glb` com os clipes escolhidos, com a licença de cada fonte ao lado.
    - O modelo de hoje passa a ter os nomes humanoides na importação.
    - Quem usa nome de osso muda: `avatar_body.gd`, `avatar_rest.gd` (a cama, com os ângulos recalibrados para a pose de descanso nova), `friend_npc.gd`, `check_avatar.gd` e `check_holograms.gd`.
    - A tabela dos clipes: nome, velocidade natural e onde cada pé toca o chão, medidos por ferramenta.
    - Nada muda na tela ainda, além da pose parada.
  - Arquivos: `tools/blender/juntar_animacoes.py` (novo), `assets/models/avatar/` (novo), `assets/quaternius/animated_human.glb.import`, `components/avatar/avatar_clips.gd` (novo), `components/avatar/avatar_body.gd`, `components/avatar/avatar_rest.gd`, `components/friend_npc/friend_npc.gd`, `tests/check_animacoes.gd` (novo), os dois testes acima, `README.md` (os créditos).
  - Teste:
    - `check_animacoes`: todo clipe da tabela existe e mexe os ossos humanoides; os que repetem começam e acabam na mesma pose; a velocidade natural da tabela bate com a medida no pé (até 5%); os pontos de contato batem com o pé no chão;
    - `check_avatar`, `check_cama`, `check_holograms`, `check_mirror`, `check_player_avatar`, `check_remote_avatar` e a bateria completa.
  - Captura: a folha do corpo em cada clipe, de frente e de lado; a cama antes e depois.
  - Commit: `Fase 24.5: o esqueleto e as animações`
  - **Resultado (2026-12-22):** o corpo tem os ossos com nome humanoide, o descanso em T e 18 movimentos em `assets/models/avatar/movimentos.glb`. A tabela deles é o `AvatarClips`.
    - **Na tela:** a pose parada é em pé e relaxada, e não mais a de luta. O corpo aponta para onde anda; antes ficava uns 18° de lado. O tamanho e as cores são os mesmos.
    - **Os passos medidos na sola** (velocidade; duração da volta): andar 1,67 m/s e 1,033 s; correr 5,33 e 0,633; corrida rápida 8,19 e 0,667; ré 1,12 e 1,0. São estes que valem, e não os do protótipo.
    - **O modelo mora no mesmo arquivo** (`assets/quaternius/animated_human.glb`), regravado. A altura padrão passou de 1,7 para 1,797 m, a que ele já tinha na tela.
    - **O `BoneMap` errado não avisa:** a Godot importa sem converter nada. Quem acusa é o `check_animacoes`.
    - **Fica para a 24.6:** o clipe `Jump` inteiro, `WALK_STRIDE` e `RUN_STRIDE` só existem por causa do `animate()` e saem com ele.
    - **Para a 24.6 e a 24.9 olharem:** como o corpo agora aponta para a frente, na 1ª pessoa, olhando para baixo ao correr, o braço chega perto do centro da tela.
- [x] **24.6 O corpo anda com peso** — `5420091`, 2026-12-22 (tamanho: grande, a base da fase · quem: Opus, worker novo · esforço: high · trilha A · revisão de risco: segundo Opus, só leitura)
  - Faz: o `move()` no lugar do `animate()`, com a mistura sincronizada, a cadência pela velocidade real, a inclinação, a freada, o andar de lado e de ré, o giro parado, o pulo em três partes e o pouso que afunda. O `take_step()` passa para o corpo. Os três que usam o corpo (o jogador, a visita e a cama) mudam juntos.
  - Arquivos: `components/avatar/avatar_motion.gd` (novo), `components/avatar/avatar_body.gd`, `player/player_avatar.gd`, `player/player.gd` (só o giro do corpo e a chamada), `components/remote_avatar/remote_avatar.gd`, `tests/check_passo.gd` (novo), `tests/check_avatar.gd`, `tests/check_player_avatar.gd`, `tests/check_remote_avatar.gd`, `tests/check_third_person.gd`.
  - Teste:
    - **`check_passo`** (a costura do spec): o corpo recebe um movimento escrito no teste e a pose é lida depois dos modificadores. No plano: o escorregão por contato; sair, andar, correr, frear, curva, ré, lado e giro parado; os dois pés nunca saem do chão andando;
    - sabotar uma cópia (a cadência travada em 1) e ver o teste ficar vermelho;
    - `check_cama`, `check_mirror`, `check_home_visit`, `check_footsteps` e a bateria completa.
  - Vídeo: andar, parar, virar parado, curva, ré e lado, na 3ª pessoa e no espelho.
  - Commit: `Fase 24.6: o corpo anda com peso`
  - **Resultado (2026-12-22):** o corpo do jogador e o da visita andam pelo `AvatarBody.move(velocidade, no chão)`. Os consertos da revisão estão em `30e5b72`.
    - **Na tela:** o corpo se inclina 5° ao arrancar e ao frear, afunda 6 cm ao pousar, anda de lado com o rosto para a frente, e parado gira primeiro a cabeça e depois os pés, em passinhos.
    - **As peças:** `avatar_motion.gd` faz as contas, `avatar_legs.gd` põe nos ossos, e a ordem dos modificadores mora no `AvatarBody.MODIFIER_ORDER`, com o lugar dos pés (24.8), da cabeça (24.9) e da mão (24.10).
    - **O escorregão, ainda sem a trava:** 2 a 5 cm em passo firme (8 na curva), 17 a 31 no arranque e na freada, 40 de lado. De ré o pé patina mesmo (41 cm pela régua). A 24.8 baixa tudo isso para 3.
    - **A revisão achou dois defeitos, consertados:** um giro de 180° em 0,25 s punha o próprio corpo na frente da câmera na 1ª pessoa, e o `check_passo` lia a conta em vez do osso (o peso podia sumir da tela com o teste verde).
    - **Para a 24.7:** a física a 60 Hz sozinha faz o pé escorregar 8,2 cm por contato a 144 quadros, contra 2,6 a 60.
    - **Para a 24.9:** olhando para baixo ao correr ou de lado, a mão chega perto do meio da tela.
    - **O custo:** 0,11 ms por corpo à vista e 0,46 ms por quatro, numa cena vazia com janela.
- [x] **24.7 O jogador com peso** — `f79390c`, 2026-12-23 (tamanho: grande, a sensação do controle · quem: Opus, o mesmo worker da 24.6 · esforço: high · trilha A)
  - Faz: as velocidades de casa e da rua, a aceleração e a freada escolhidas no portão, o analógico proporcional e o som do passo sempre pelo contato do pé (nas duas visões; saem o `WALK_STRIDE`, o `SPRINT_STRIDE` e a conta por distância). A passagem de casa para a rua muda a velocidade aos poucos.
  - Arquivos: `player/player_motion.gd` (novo, a função pura), `player/player.gd`, `tests/check_jogador_peso.gd` (novo), `tests/check_footsteps.gd`, e os testes que andam por tempo ou esperam 5 e 9 m/s.
  - Teste:
    - **`check_jogador_peso`:** a velocidade cheia em casa e na rua, com e sem Shift; meio analógico dá um passo mais lento, e o quase nada não anda; o jogador se move no 1º quadro de física; o tempo até a velocidade cheia e até parar, com 30 e com 144 quadros por segundo, é o mesmo; o som sai no contato;
    - os testes que andam pela cidade (`check_torre_casa`, `check_mountain_trail`, `check_cabana_trilha`, `check_endereco_casa`, `check_phase6_audio`) esperam o lugar, e não um tempo fixo;
    - a bateria completa e a `--matriz`.
  - Vídeo: correr e frear, sair de casa para a rua.
  - Manual: com o controle, incline pouco o analógico: o passo é lento. Ande, corra com Shift e solte: o corpo freia em um ou dois passos.
  - Commit: `Fase 24.7: o jogador com peso`
  - **Resultado (2026-12-22):** o jogador anda a 3,5 m/s na rua (6,5 com Shift) e a 1,8 em casa (3,5 com Shift); de ré, 60%. Leva 0,30 s para arrancar e 0,25 s para parar, e já se move no primeiro passo da física.
    - **O analógico** vale o quanto foi inclinado. **Na porta de casa,** a velocidade muda em 0,8 s, sem tranco.
    - **O tranco acima de 60 quadros por segundo acabou:** a câmera fugia até 8,7 cm por quadro a 144, correndo, e agora foge 0. Só o jogador é suavizado (`_smooth_motion`); a interpolação do projeto ficou desligada, porque mexeria no metrô, no elevador e nas portas.
    - **O som do passo** sai quando o pé toca o chão, nas duas visões.
    - **As contas** moram em `player/player_motion.gd`, sem nó e sem estado, e dão o mesmo resultado a 30, 60 e 144.
    - **Sobra conhecida:** quem anda dentro da cabine no instante em que o elevador troca de andar pode ver a câmera pular uns 5 cm, num quadro.
    - **De ré com Shift** (3,9 m/s) as passadas ainda são largas.
- [x] **24.8 Os pés no chão** — `20c65b0`, 2026-12-23 (tamanho: grande, IK e colisão · quem: Opus, worker novo · esforço: high · trilha B, worktree `pes`, depois da 24.6 · revisão de risco: segundo Opus, só leitura)
  - Faz: o raio de cada pé, a trava no contato, o pé que acompanha a inclinação do chão, o quadril que desce, a superfície dos pés na escada da cabana e o nível de detalhe por distância. O IK desliga no ar, na cama, no gesto de sentar e no holograma.
  - Arquivos: `components/avatar/avatar_feet.gd` (novo), `components/avatar/avatar_body.gd` (a ligação), `worlds/city/home_cabin.gd` (a superfície dos degraus), `tests/check_passo.gd` (rampa e degraus), `tests/check_cabana_trilha.gd`.
  - Teste:
    - **`check_passo`:** subir e descer uma guia, a rampa e a escada da cabana: escorregão até 3 cm, afundamento até 2 cm, joelho sempre para a frente; a uma distância maior que a do detalhe, o IK está desligado e nada pisca na fronteira;
    - a superfície dos pés não segura o jogador, nem o raio do olhar, nem o braço da câmera;
    - sabotar uma cópia (sem a trava) e ver o teste ficar vermelho; a prova com janela da 24.1.
  - Vídeo: a escada da cabana, a guia da calçada e a trilha da montanha, de lado.
  - Commit: `Fase 24.8: os pés no chão`
  - **Resultado (2026-12-23):** o pé fica onde pisou e usa o degrau, a guia e a placa da calçada. O pior escorregão é 1,7 cm e o afundamento é 0,0, em 16 situações a 30, 60 e 144 quadros. Os consertos da revisão estão em `6404dd6`.
    - **A peça:** `avatar_feet.gd` (a trava, o passo, os raios e o detalhe por distância). Ela roda dentro do "Legs", porque o quadril só sabe quanto descer depois dos pés.
    - **A camada 5, `so_pes`:** os degraus da cabana e as placas da calçada e da praça. Só os pés a enxergam, e o `check_cabana_trilha` confere. Vale o chão mais alto entre ela e o mundo (o plano dizia que ela vencia sempre).
    - **O defeito da quina do protótipo** acabou: o pouso é decidido antes do fim do passo, e o último trecho é só para baixo.
    - **A revisão achou um tranco do quadril** que o teste não via, porque só media em velocidade constante: até 25,9 cm num quadro ao arrancar na 1ª pessoa. Agora são 6,2, e o `check_passo` mede todos os quadros, com arranque, freada, meia-volta e curva.
    - **O custo:** 0,16 a 0,23 ms por corpo, em até 4 corpos e a até 15 m. Os dois corpos do jogador contam como um. Medido antes dos consertos.
    - **Para o dono julgar:** descendo a escada da cabana, o corpo agacha até 37 cm. Com um teto menor, o pé pousa no ar, acima do degrau.
- [x] **24.9 A cabeça e a câmera** — `49ef73f`, 2026-12-23 (tamanho: grande, a sensação da 1ª pessoa · quem: Opus, worker novo · esforço: high · trilha A · revisão de risco: segundo Opus, só leitura)
  - Faz: a cabeça e o tronco do corpo seguem o olhar (na 3ª pessoa, no espelho e na sombra), com limite de ângulo e de velocidade; a câmera da 1ª pessoa segue a cabeça no lugar da onda; a opção "Balanço da câmera" zera tudo.
  - Arquivos: `components/avatar/avatar_body.gd` (o olhar), `player/camera_feel.gd`, `player/player.gd`, `player/player_avatar.gd`, `tests/check_cabeca.gd` (novo), `tests/check_camera_feel.gd`, `tests/check_third_person.gd`, `tests/run_tests.sh` (`GRUPO_MATRIZ`).
  - Teste:
    - **`check_cabeca`:** a cabeça aponta para o olhar dentro do limite e não passa dele; andando, a câmera acompanha a cabeça e o ponto olhado a 5 m não anda mais que um valor pequeno na tela; com a opção desligada, o deslocamento é zero; no foco, na viagem, na cama, na luneta e na 3ª pessoa, nada disso mexe na câmera;
    - olhando para baixo, a câmera não entra no corpo (`check_player_avatar`); a bateria completa e a `--matriz`.
  - Vídeo: andar e correr na 1ª pessoa, olhar em volta na 3ª e diante do espelho.
  - Manual: ande olhando para um letreiro: ele fica firme. Em Esc › Controles, desligue o "Balanço da câmera": a câmera não balança.
  - Commit: `Fase 24.9: a cabeça e a câmera`
  - **Resultado (2026-12-23):** a câmera da 1ª pessoa balança com a cabeça do corpo (1,3 cm na rua, 4,4 correndo), sem tranco ao arrancar, frear, descer escada nem viajar. O corpo olha para onde você olha: a cabeça vai primeiro, o peito acompanha em parte. Os consertos da revisão estão em `ebd3db6`.
    - **A peça:** `avatar_look.gd` ("Look"), com `look_at_point()` e `look_ahead()`, que servem também ao holograma (24.13). O corpo que não anda para de fazer a conta quando a cabeça volta à frente.
    - **A cabeça da câmera é lida da animação do passo, antes de as pernas mexerem no quadril.** Lida depois, a descida do quadril virava tranco.
    - **O ponto firme fica a 12 m,** e não a 5 como no protótipo: os letreiros, de 10 a 40 m, andam no máximo 2 pixels correndo.
    - **O braço da 1ª pessoa balança 45%:** olhando para baixo, ele não chega mais ao meio da tela.
    - **O `check_cabeca` roda em tempo acelerado** (`--fixed-fps`, pelo `run_tests.sh`): de 148 para 9 s.
    - **Para o dono julgar:** numa meia-volta brusca olhando para baixo, o ombro aparece num canto por cerca de 0,25 s. Em casa, a câmera balança 4,2 cm ao andar, mais do que na rua. Parada, ela acompanha a respiração do corpo (até 6 mm).
- [x] **24.10 A mão na porta e no elevador** — `9dcbc48`, 2026-12-23 (tamanho: grande, contrato entre o jogador, a casa e o elevador · quem: Opus, worker novo · esforço: high · trilha B, worktree `maos`)
  - Faz: o puxador da porta da casa vira uma barra comprida, com a pega a 1,25 m, nos dois temas (a escolha do dono na 24.4); o `reach()` do corpo (o braço por `TwoBoneIK3D`, o cotovelo para baixo e para fora, a palma no puxador), o `Player.reach_for()`, a porta da casa que corre com a mão dos dois lados, e o botão do elevador apertado ao entrar na cabine. Escolhe a mão mais perto.
  - Arquivos: `components/avatar/avatar_hand.gd` (novo), `components/avatar/avatar_body.gd` (a ligação), `player/player.gd` (`reach_for`), `player/player_avatar.gd`, `worlds/home/home.gd` (a porta), `components/elevator/elevator.gd`, `components/elevator/elevator_cab.gd`, `tests/check_maos.gd` (novo), `tests/check_elevador.gd`, `tests/check_torre_casa.gd`.
  - Teste:
    - **`check_maos`:** a palma chega a até 3 cm do puxador e do botão; a folha corre com a mão e acaba aberta; correndo, de costas, longe ou com gesto, a porta abre como hoje, no mesmo tempo; trancada, a mão não vai; a saída de casa não fica mais lenta que hoje por mais que o prazo da mão; o braço solta se a casa muda de lugar no meio (`move_to`);
    - `check_elevador`, `check_torre_casa`, `check_cabana_trilha`, `check_home_visit` e a prova com janela da 24.1.
  - Vídeo: abrir a porta por dentro e por fora, e o elevador, na 1ª e na 3ª pessoa.
  - Commit: `Fase 24.10: a mão na porta e no elevador`
  - **Resultado (2026-12-23):** andando até a porta de casa, a mão mais perto pega a barra comprida, e a folha corre com ela; no elevador, o dedo aperta o botão, que afunda e acende. Atravessar leva o mesmo tempo que com a porta já aberta. O segundo commit é o `0a145ee`.
    - **A peça:** `avatar_hand.gd` ("Hand"), com o mesmo IK de dois ossos das pernas, e não o `TwoBoneIK3D` do plano. O `Player._is_hand_free()` é o único lugar que diz se a mão pode ir.
    - **A folha nunca segura ninguém:** ela sai no toque, no prazo de 0,35 s ou quando faltam 0,37 s para o jogador chegar, e corre mais se for preciso. Quem passa a atravessa quando ela já vai estar fora da frente dos olhos, e a câmera de trás também.
    - **O que mudou:** parado de frente para a porta, entre 1,25 e 2,5 m, ela espera fechada. Antes, abria a 2,5 m.
    - **A visita não abre a porta** e não estende a mão: nada novo na rede.
    - **Para o dono julgar:** no patamar curto da torre, a mão para a uns 5 cm da barra; na cabana, à noite e por fora, o puxador de ferro quase some na sombra; na 1ª pessoa, a barra passa perto dos olhos por um instante.
- [x] **24.11 Os gestos** — `a0d754d`, 2026-12-23 (tamanho: grande, tela nova e entrada · quem: Opus, worker novo · esforço: high · trilha A)
  - Faz: a tabela dos seis, o tocar e o cancelar no corpo, o apontar por código, a roda, a ação `gesture` (G e ↓), a linha na lista de teclas e no "COMO JOGAR", e o dançar junto entre dois corpos no mesmo hub.
  - Arquivos: `components/avatar/avatar_gestures.gd` (novo), `components/avatar/avatar_body.gd`, `ui/gesture_wheel.gd` (novo), `player/player.gd`, `project.godot` (só a ação), a lista de teclas do menu, `tests/check_gestos.gd` (novo), `tests/check_theme.gd`, `tests/check_gamepad.gd`, `tests/check_input_device.gd`.
  - Teste:
    - **`check_gestos`:** cada gesto toca e volta ao parado; os que repetem seguem até cancelar; andar, pular, foco, viagem, cama e hub dormindo cancelam (um caso por porta de entrada); a roda não abre com painel, HUD escondido, viagem, abertura, foco nem cama; soltar no meio não faz nada; com a roda aberta a câmera não vira; a visão não muda; dois corpos na mesma dança têm a mesma fase; os números da tabela são os do contrato;
    - `check_theme`, `check_gamepad`, `check_menu_keyboard`, `check_first_time`, `check_cama` e a bateria completa.
  - Captura: a roda de dia e à noite, em 1280×720 e em 2560×1440. Vídeo: os seis gestos.
  - Commit: `Fase 24.11: os gestos`
  - **Resultado (2026-12-23):** segurar G (↓ no controle) abre a roda com os seis gestos; o mouse ou o analógico direito escolhe, e soltar faz. Apontar segue a mira por 3 s, e dois corpos a até 4 m, na mesma dança, entram no mesmo compasso.
    - **As peças:** `avatar_gestures.gd` (a tabela dos números, que não mudam nunca, e o gesto de um corpo) e `gesture_wheel.gd` (a roda, dentro do HUD). O apontar usa o braço da 24.10.
    - **Quem cancela:** o corpo pergunta se está andando, no ar ou na cama; o jogador pergunta num lugar só (`_can_gesture`) pelo foco, pela viagem, pelos painéis e pelo hub dormindo.
    - **A câmera da 1ª pessoa não se mexe nas danças** (0,00 cm). Sentado, o corpo recua 36 cm, para não se ver o pescoço aberto ao olhar para baixo.
    - **O que o dono pode estranhar:** na 1ª pessoa, olhando para a frente, só o apontar aparece; os outros se veem na sombra, no espelho ou com V, e a roda lembra disso. Nenhum gesto vale sentado ou deitado na cama.
    - **Falta testar com um controle de verdade** (só houve eventos falsos).
- [x] **24.12 O gesto no encontro** — `2f35cf1`, 2026-12-23 (tamanho: grande, contrato de rede · quem: Opus, worker novo · esforço: high · trilha A · revisão de risco: segundo Opus, só leitura)
  - Faz: o campo `g` na pose, a `VERSION` 3, o `MAX_FIELDS` 7, a conferência, o corpo da visita que faz o gesto, anda de lado e de ré e entra na dança.
  - Arquivos: `autoload/meeting/meeting_protocol.gd`, `autoload/meeting/meeting_session.gd` (se preciso), `worlds/home/home_visit.gd`, `components/remote_avatar/remote_avatar.gd`, `tests/check_meeting.gd`, `tests/check_remote_avatar.gd`, `tests/check_home_visit.gd`.
  - Teste:
    - `check_meeting`: a pose com `g` vai e volta; negativo, acima de 15, texto, decimal, lista, campo a mais e campo a menos são recusados; a versão 2 é recusada com o aviso de hoje; uma casa mal-intencionada não faz nada passar;
    - `check_remote_avatar`: o gesto toca, um número desconhecido vale 0, perder pacotes não prende o gesto, e quem some por falta de pose para de dançar;
    - `medir_encontro_casa` com quatro dançando; a bateria completa.
  - Manual: com duas janelas (`bash tools/abrir_segunda_janela.sh`), dance numa e veja na outra; escolha a mesma dança ao lado: as duas entram no compasso.
  - Commit: `Fase 24.12: o gesto no encontro`
  - **Resultado (2026-12-23):** num encontro, cada um vê os gestos do outro, e a mesma dança fica no mesmo compasso nas duas telas. Quem chega no meio já vê a dança. Os consertos da revisão estão em `4be3b9c`.
    - **A rede:** a pose ganhou só o número do gesto (`g`, de 0 a 15). `VERSION` 3 e `MAX_FIELDS` 7. A versão antiga é recusada nos dois sentidos, com o aviso de sempre, e isso foi provado com o código antigo de verdade.
    - **O gesto é um estado:** a dança segue o número; o que acaba sozinho toca uma vez por mudança dele, mesmo perdendo metade dos pacotes.
    - **A revisão achou um defeito que os testes não viam:** na 1ª pessoa, quem sentava no chão de costas para a parede sumia da tela do amigo. A pose agora leva os pés do jogador, e não o corpo recuado para trás da câmera.
    - **Anotado, sem conserto:** acenar, abrir o menu por mais de 3 s e voltar faz o aceno recomeçar na tela do amigo.
    - **Falta testar entre dois computadores.** As duas pessoas precisam da versão nova.
- [x] **24.13 Os amigos da praça com vida** — `11296e6`, 2026-12-23 (tamanho: pequena · quem: Sonnet, worker · esforço: medium · trilha B, worktree `hologramas`)
  - Faz: a pose parada varia por amigo, a cabeça olha para você a até ~4 m e volta devagar, o aceno sai uma vez por aproximação (só repete depois de você se afastar), e a foto do rosto acompanha a cabeça.
  - Arquivos: `components/friend_npc/friend_npc.gd`, `tests/check_holograms.gd`.
  - Teste: `check_holograms`: dois amigos têm poses diferentes e a mesma a cada abertura; de perto a cabeça olha, de longe não; um aceno por aproximação; a foto fica a até 2 cm da cabeça; os pés não usam IK. E o `check_friends_wall`.
  - Vídeo: chegar à roda de amigos da praça e dar a volta, com os amigos falsos da bateria.
  - Commit: `Fase 24.13: os amigos da praça com vida`
  - **Resultado (2026-12-23):** cada amigo tem a sua pose parada, sempre a mesma. Quem chega a até 4 m vê o amigo se virar, olhar e acenar uma vez; ao se afastar, ele volta devagar. O segundo commit é o `6e8326a`.
    - **Ele se vira, o que o plano não previa:** na praça os amigos ficam virados para o chafariz, e quem chega por fora via as costas deles, sem olhar nem aceno. Só a figura gira; a base e o nome ficam.
    - **Ele olha para o jogador, e não para a câmera:** vale na 3ª pessoa.
    - **O custo:** com 30 amigos longe, igual ao de antes; com 8 perto, cerca de 0,1 a 0,25 ms a mais.
    - **O sinal da pose final** é o `skeleton_updated` do esqueleto: o `modification_processed` que o plano citava é de cada modificador, e um modificador desligado não o emite.

**O fechamento**
- [x] **24.14 A rodada final** — `0692d68`, 2026-12-23 (tamanho: grande, a conferência da fase · quem: a coordenadora, com um worker Sonnet para os vídeos · esforço: medium · trilha A)
  - Faz: `tools/filmar_corpo.gd` grava os vídeos (Movie Maker, com janela, no ambiente da bateria); a medida em rodadas alternadas, `main` e fase; o ajuste fino; a bateria completa, a `--matriz` e a prova com janela; o README, a ROADMAP e o Início.
  - **Marco do dono:** os vídeos de cada situação, ao lado da abertura do trailer.
  - Commit: `Fase 24.14: o corpo com peso, pronto`
  - **Resultado (2026-12-23):** o corpo com peso está pronto na branch `fase-24`. O dono disse sim aos vídeos no mesmo dia; o merge na `main` e o Release 0.24.0 esperam ele pedir.
    - **Os vídeos:** `ABRA_PRIMEIRO.mp4` junta as cenas principais com legenda. Os 76 separados estão em `videos\`, com o `VIDEOS.md` ao lado; os `COMPARA_*` mostram a 0.23.1 à esquerda e a fase à direita. Tudo em `C:\Projetos\game-hub-referencias\fase-24\24.14\`, gravado por `tools/filmar_corpo.gd` com amigos falsos.
    - **A medida** (desktop, Alta, 200 jogos, 1600 × 900, sem vsync, três rodadas alternadas; mediana do FPS médio):

      | trecho | 13h antes → depois | 22h antes → depois |
      |---|---|---|
      | rua | 287 → 261 | 280 → 246 |
      | casa | 336 → 287 | 313 → 267 |
      | espelho | 354 → 304 | 330 → 294 |
      | montanha | 333 → 330 | 306 → 302 |

      São 0,3 a 0,6 ms a mais por quadro na rua e em casa: o preço de um corpo, que o protótipo já previa. O pior quadro quase não mudou. Num encontro com 3 visitas, o quadro vai de 3,1 para 4,1 ms (cerca de 240 FPS). A tela da Fase 23 tinha outro tamanho, por isso os números dela não se comparam com estes.
    - **Os testes:** a bateria completa e a prova da troca de casa (4 trocas, 0 avisos) deram TUDO OK. A `--matriz` achou uma falha só, na 3ª pessoa, e era do teste: o `check_cabana_trilha` dava meia-volta num quadro antes de descer a escada, e a trava do pé soltava ali, ainda na varanda. Ele agora começa virado para a escada e passa nas 8 combinações.
    - **Ninguém testou ainda:** o controle de verdade, o encontro entre dois computadores e o Linux.

**Os consertos antes do Release** (achados da revisão geral do hub de 2026-12-23; o relatório e as provas estão em `C:\Projetos\game-hub-referencias\fase-24\revisao-geral\`)
- [x] **24.15 Três defeitos da luz** — `8911f6d`, 2026-12-23 (tamanho: grande, mexe em shader · quem: Opus, worker novo · esforço: high · worktree `tres-defeitos`)
  - Faz:
    - **a vitrine com chuvisco:** à noite, parte das lojas acesas parece TV sem sinal. O sorteio da luz usa a direção da parede sem arredondar, e ela varia de pixel para pixel. Arredondar a direção resolve;
    - **o meio-dia que vira noite:** de frente para o sol, a cena escurece. O disco do sol na foto do céu vale 72.559, contra 0,34 do céu comum, e o olho automático da câmera fecha por causa dele. O céu que se vê ganha um teto de 16; a luz ambiente e os reflexos continuam vindo da foto inteira;
    - **a névoa dentro da cabana:** a névoa de altura da montanha não depende da distância e cobre a sala com um véu cinza. Dentro de casa ela vai a zero aos poucos, e a névoa de distância continua na vista da janela.
  - Arquivos: `worlds/city/building_facade.gdshader`, `worlds/city/sky_blend.gdshader`, `worlds/city/biome/biome_atmosphere.gd`, `tests/check_biome_atmosphere.gd`.
  - Teste: `check_biome_atmosphere`: dentro de casa a névoa de altura chega a zero sem degrau, e na rua volta ao valor do bioma. Os dois shaders se provam por captura, porque a bateria roda sem janela.
  - Capturas, antes e depois: vitrines às 22h; a praça de frente para o sol às 13h e às 17h30; a saída da porta de casa às 13h (a adaptação do olho foi escolha da Fase 23); a cabana e o loft às 13h e às 22h, na Alta e na Leve, com a vista da janela.
  - Commit: `Fase 24.15: a vitrine sem chuvisco, o meio-dia claro e a cabana sem névoa`
  - **Resultado (2026-12-23):** os três defeitos saíram, com fotos antes e depois em `C:\Projetos\game-hub-referencias\fase-24\24.15\`. A bateria completa deu TUDO OK.
    - **As vitrines:** nas 196 lojas da frente, vistas de lado, eram 3 com chuvisco e agora nenhuma. Algumas trocaram de acesa para apagada; o total aceso continua em 60%.
    - **O sol:** de frente para ele, o brilho médio foi de 43 para 81 às 13h e de 53 para 94 às 17h30. As vistas sem o sol não mudaram, e a saída da porta às 13h também não. O céu "sky3d" não tinha o defeito.
    - **A cabana às 13h:** a cor (saturação) foi de 42% para 74%, e a sala ficou um pouco mais escura e mais quente. O loft não mudou. Ao sair, a névoa leva 1 s para voltar.
    - **O caminho mudou:** em vez de marcar os materiais da casa, a névoa de altura vai a zero com o jogador dentro. Marcar só os móveis deixaria o véu no corpo e nas telas. Na abertura e nas viagens de tela preta, vale na hora.
    - **Não medido:** quem está na varanda da cabana e é levado para dentro pela troca de tema vê o véu sumir em 1 s. Na Leve, a janela é um retrato e pode guardar a névoa de quando foi tirado.
- [x] **24.16 O fim de tarde com cor** — `660e567`, 2026-12-23 (tamanho: grande, muda a hora em que as luzes da cidade acendem, um número que umas 25 peças leem · quem: Opus, o mesmo worker da 24.15 · esforço: high · worktree `tres-defeitos`, depois da 24.15)
  - Faz: às 17h30, as ruas longe do sol deixam de ficar cinza-amarronzadas. O momento "por-do-sol" ganha mais cor, um sol mais laranja, menos luz ambiente e menos névoa, e as luzes da cidade começam a acender às 16h45. O céu do lado oposto ao sol continua cinza-lilás: isso é no shader do céu e fica para outra fase.
  - Arquivos: `tools/gerar_ciclo_do_dia.gd`, `profiles/day_cycle.tres`, `worlds/city/day_night.gd`, `tests/check_day_cycle.gd`, `tests/check_daynight.gd`.
  - Teste: `check_day_cycle`, `check_daynight`, `check_variants`, `check_sky3d`, `check_weather_director`.
  - **Marco do dono:** as folhas das ruas às 16h15, 16h45, 17h30, 18h e 18h30, antes e depois.
  - Commit: `Fase 24.16: o fim de tarde com cor`
  - **Resultado (2026-12-23):** o dono disse sim às fotos no mesmo dia. Elas estão em `C:\Projetos\game-hub-referencias\fase-24\24.16\`; a `folha_sky3d.jpg` é o céu que ele usa.
    - **A cor às 17h30:** nas ruas longe do sol, de 17 a 19% para 22 a 25%; contra o sol, de 24 a 28% para 33 a 40%. Às 16h15 e às 18h30, igual a antes.
    - **As janelas têm uma curva só delas** (`DayNight.windows_amount`), das 16h45 às 18h30. Adiantar o `night_amount` levaria junto o sol do céu de fotos, os postes e a luz da casa; por isso ele não mudou, e a manhã e a noite das janelas também não.
    - **O preço:** no Sky3D, às 18h, o quase preto vai de 5% para 10% na praça. No céu de fotos, o reflexo do sol no asfalto fica mais forte.
    - **O céu do lado oposto ao sol** continua cinza-lilás no céu de fotos: fica para outra fase.
- [x] **24.17 O dia que passa** — `17a957b`, 2026-12-23 (tamanho: grande, dado salvo e o relógio da cidade · quem: Opus, o mesmo worker da 24.16 · esforço: high · worktree `tres-defeitos`, depois da 24.16)
  - O porquê: o dono sentiu falta da tarde e de uma passagem fluida para a noite. Com a "Hora" em "Dia", a cidade fica parada às 14h; com o "Relógio", o fim de tarde passa uma vez por dia, em uma hora.
  - Faz:
    - **Hora: Ciclo**, uma opção nova: o dia inteiro passa em 1 hora, a partir da hora que está na tela. O sol e as sombras andam sem tranco;
    - **Hora: Tarde**, parada às 17h30;
    - **trocar a Hora no menu** passa o tempo para a frente, em poucos segundos, em vez de cortar;
    - **um anoitecer mais longo:** o céu e a luz ambiente vão até a noite fechada às 19h45, com uma hora azul no meio, e os postes já acesos. O `night_amount` não muda;
    - **no céu de fotos,** o sol apaga no poente e a lua acende no lugar dela, sem a sombra girar pela rua.
  - O padrão continua "Relógio".
  - Arquivos: `worlds/city/day_night.gd`, `autoload/app_config.gd`, `ui/settings_view.gd`, `tools/gerar_ciclo_do_dia.gd`, `profiles/day_cycle.tres`, e os testes `check_daynight`, `check_day_cycle`, `check_sky3d`, `check_pause_menu`.
  - Teste: os cinco modos; o Ciclo dá 24 h da cidade em 60 min e continua certo depois de o hub dormir; a troca de modo passa por horas no meio e nunca anda para trás; valor desconhecido no `config.cfg` vira "Relógio".
  - **Medida:** o Ciclo não pode custar mais de 0,3 ms por quadro que a hora parada (Alta, rua, 13h e 18h, nos dois céus).
  - **Marco do dono:** um vídeo curto da passagem da tarde à noite na praça e numa rua, no Sky3D.
  - Commit: `Fase 24.17: o dia que passa`
  - **Resultado (2026-12-23):** a "Hora" tem cinco opções (Relógio, Ciclo, Dia, Tarde e Noite), e a passagem da tarde à noite ficou contínua. O vídeo é o `ABRA_PRIMEIRO.mp4`, em `C:\Projetos\game-hub-referencias\fase-24\24.17\`. A bateria completa, a `--matriz` e a prova da troca de casa deram TUDO OK.
    - **No Sky3D, o céu passa do laranja ao rosa, ao azul e à noite.** Antes, as nuvens ficavam laranja até as 20h, com a noite já fechada. A noite fechada chega às 19h45, com a hora azul às 19h; o `night_amount` não mudou.
    - **O custo do Ciclo:** até 0,12 ms por quadro. O aviso da noite chegava a uns 570 nós no mesmo quadro, uma vez por segundo, e atrasava esse quadro em cerca de 4 ms; no Ciclo, a cidade agora entrega o aviso a 24 nós por quadro.
    - **O relógio anda com o menu aberto,** para a luz mudar atrás dele. O F8 continua só com o menu fechado, e com o hub dormindo nada anda.
    - **No céu de fotos,** o sol apaga no poente e a lua acende no lugar dela, sem a sombra girar; o reflexo do sol baixo no asfalto é menor.
    - **Fica anotado:** em junho, no Sky3D, o sol se põe às 17h15, e às 17h30 (a hora do botão "Tarde") a praça fica escura. Em dezembro, o chão da praça às 18h continua como na 24.16.

## Riscos
- **O editor da Godot regrava o `project.godot`** (a ordem das seções e o formato), e o merge da 24.3 e da 24.11 para com ele sujo. Em 2026-12-22 o dono deixou desfazer, com o editor fechado. Se acontecer de novo: leia o diff, confira que só o formato mudou e use `git restore project.godot`.
- **Peso virar atraso.** É o erro clássico desta mudança. O portão é jogável, a câmera nunca espera, e o teste cobra o movimento no 1º quadro.
- **A cidade parecer grande demais a 3,5 m/s** (hoje são 5). O protótipo mede o caminho até o portal mais longe. A saída é subir a corrida, e não encolher a cidade.
- **Os braços torcidos na passagem das animações.** O modelo de hoje fica em pé meio de lado (as torções de 28° a 50° do `AvatarRest`). O protótipo escolhe o caminho antes, e a cama é conferida por captura.
- **Enjoo com a câmera pela cabeça.** Só a posição se move, com teto de centímetros, e a opção desliga. Na VR é sempre zero.
- **O joelho ou o cotovelo virar para trás.** O `TwoBoneIK3D` resolve no espaço do esqueleto. O alvo do cotovelo fica preso ao tronco, e os testes conferem o lado.
- **O defeito da luz voltar por outro caminho.** Qualquer malha que troque de camada perto de uma luz restrita cai nele. A prova com janela roda antes de cada merge que mexe em corpo, luz ou camada.
- **Testes que andam por tempo** quebram com a velocidade nova. A 24.7 os faz esperar o lugar.
- **O custo do IK** com 4 visitas e a praça cheia. O protótipo mede com dez corpos; a saída é o nível de detalhe.
- **Vídeo com amigo de verdade.** Todo vídeo e toda captura saem pelo `tools/godot_da_bateria.sh` (a lição de 2026-12-20).

## Fora do escopo
- **O corpo semi-realista e o editor de avatar:** é o [item 12](../ROADMAP.md#12-avatares-sem-limite). O corpo de hoje fica; o dono quer melhorar os modelos em massa numa fase própria.
- **O jeito de andar por avatar** (relaxado, formal, feliz): fica para o item 12. Os clipes já estão baixados.
- **Amigos andando pela cidade:** é o [item 6](../ROADMAP.md#6-amigos-andando-pela-cidade), que usa este corpo.
- **A altura do olhar pela rede:** o amigo não vê você olhar para cima. Pediria mais um campo na pose, e o combinado foi só o número do gesto.
- **Mais mãos** (sentar no sofá, pegar objetos, cumprimentar) e abrir a porta dos jogos.
- **Expressão no rosto e boca com a voz:** o modelo de hoje não tem.
- **Subir degrau sem rampa:** o jogador continua andando em rampas invisíveis; só os pés veem o degrau.
- **Relatar o defeito à Godot:** publicar num serviço de fora pede o ok do dono. O projeto mínimo está pronto em `diagnostico\provas\mini\`.

## Decisões tomadas durante a fase
- 2026-12-22: **o grilling, em duas rodadas.** O dono disse "sim" a todas as recomendações:
  - **Rodada 1:**
    - as animações grátis e CC0, sem comprar;
    - as velocidades de casa e da rua, e o analógico proporcional;
    - o protótipo jogável em três pesos como portão;
    - a câmera pela cabeça, com a opção que já existe;
    - as mãos só na maçaneta da casa e no botão do elevador, sem tecla nova;
    - os seis gestos na roda, na tecla G e no ↓;
    - os hologramas com vida nesta fase;
    - o custo "sem limite, fique à vontade", com o número mostrado;
    - o corpo de hoje fica, com os nomes de osso do padrão VRM.
  - **Rodada 2:**
    - os dois consertos primeiro, com a versão 0.23.1 publicada antes do resto;
    - uma janela só, na face de fora da parede;
    - mais 39 arquivos do Mesh2Motion (CC0, 6,5 MB), já baixados;
    - a lista final dos gestos, com o apontar por código e as duas danças escolhidas por vídeo;
    - a visão não muda ao fazer um gesto;
    - dançar junto no mesmo compasso;
    - só o número do gesto pela rede, com a versão do protocolo nova;
    - os critérios: 3 cm de escorregão, 2 cm de afundamento, vídeos e FPS antes e depois.
- 2026-12-22: **dois consertos entram na fase (pedido do dono):** o crash ao trocar de casa estando na praça (24.1) e a janela dupla (24.2).

- 2026-12-22: **o dono pediu a Fase 24 inteira,** com os workers no Orca e os modelos e esforços deste plano (o Opus no 5.6, o Sonnet no 5.5). Vale como o "pode disparar" do lote.
- 2026-12-22: **o protótipo (24.4) começa junto com os consertos,** porque não depende deles. A versão 0.23.1 continua saindo antes do resto.
- 2026-12-22: **o `project.godot` do editor foi comparado:** as mesmas 65 chaves com os mesmos valores; só o formato mudou.
- 2026-12-23: **o dono disse sim aos vídeos da 24.14.**
- 2026-12-23: **a 24.15 e a 24.16 entram antes do Release 0.24.0** (ok do dono). Vieram da revisão geral do hub. O resto do relatório (a rua dos jogos, a praça, os monitores, os amigos de dia, o som) fica para outra fase.
- 2026-12-23: **o dono disse sim às fotos da 24.16 e à 24.17, O dia que passa,** antes do Release. Ele perguntou por um céu mais dinâmico: o Sky3D já é isso e já está ligado no PC dele; o que faltava era o tempo andar, porque a "Hora" estava fixa em "Dia". O Ciclo fica em 1 hora por dia.
- 2026-12-23: **o dono pediu o merge na `main` e o Release 0.24.0** ("pode juntar e publicar"), depois do vídeo da 24.17.

## Checklist de teste manual (fim da fase)
1. Abra o hub com o loft, saia até a praça e troque a casa para a cabana e de volta. O hub continua aberto.
2. Em casa, com chuva forte, olhe a janela de lado: um caixilho só, e o vão seco.
3. Ande pela sala e vá até a porta: a mão alcança o puxador, e a porta corre com ela. No elevador, a mão aperta o botão.
4. Na rua, na 3ª pessoa (V), ande, pare, corra com Shift e freie. Vire a câmera parado: os pés dão o passo do giro.
5. Com o controle, incline pouco o analógico: o passo é lento.
6. Suba e desça a escada da cabana, olhando os pés: cada pé pisa no degrau.
7. Na 1ª pessoa, ande olhando para um letreiro: ele fica firme. Desligue o "Balanço da câmera": a câmera não balança.
8. Segure G, escolha um gesto e solte. Faça os seis na 3ª pessoa. Ande no meio de uma dança: ela para.
9. Chegue perto dos amigos na praça: eles olham e acenam uma vez.
10. Abra uma visita com duas janelas: dance numa, veja na outra e escolha a mesma dança ao lado.
11. Na cabana, de dia: a sala não tem véu cinza, e a montanha na janela continua com névoa.
12. Às 22h, passe pelas lojas: a vitrine acesa mostra prateleiras, sem chuvisco. Às 13h, na praça, olhe para o sol: a cena continua clara.
13. Às 17h30, ande por uma rua longe do sol: ela tem cor, e as primeiras janelas estão acesas.
14. No menu, ponha a Hora em Tarde: o tempo passa até lá, sem corte. Ponha em Ciclo e ande pela rua uns 10 minutos: o sol desce, as janelas acendem e a noite chega aos poucos.
15. Deite na cama: o corpo senta e deita como antes, e o hub fecha.
