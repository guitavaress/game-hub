class_name Home
extends Node3D
## A CASA (Fase 9): o loft onde o jogador mora. É uma cena própria e não
## conhece nenhum mundo: quem a usa (hoje a cidade) põe a casa no endereço
## (move_to), monta o prédio por fora em volta dela, diz o que a porta da rua
## mostra (get_front_door) e põe o jogador no ponto de nascer (get_spawn_transform).
##
## A PORTA DA RUA (Fase 23.4) é uma passagem de verdade: um vão na parede sul
## com uma folha de correr que abre sozinha quando o jogador chega perto (e não
## abre trancada). Do outro lado fica o que o mundo pôs lá (o patamar do
## elevador, na torre). Não há mais viagem pela porta.
##
## O ENDEREÇO (Fase 23.2): o tema diz o tipo (HomeProfile.address) e o mundo
## diz onde fica. move_to é o único jeito de a casa mudar de lugar: ele leva
## junto quem está dentro (e quem está a caminho dela), com a mesma pose em
## relação à sala, e avisa (moved).
##
## A casa monta tudo por código, em duas partes (Fase 13):
##   - a CASCA: chão, paredes, teto, janela, néon, a aparência da porta, a luz
##     e o enfeite do tema. Tudo vem do perfil do tema (HomeProfile, em
##     profiles/homes/), e a casca pode ser refeita ao trocar de tema;
##   - os MÓVEIS (estante, mural, computador), que entram em _build_furniture,
##     um por linha, e não são refeitos.
##
## "Em casa": uma área cobre o interior. Quando o jogador entra nela, a casa
## chama player.set_indoors(true, outside_hidden_layers); ao sair,
## set_indoors(false). Fase 23.5 (UM AMBIENTE SÓ): a câmera continua com o
## ambiente, a exposição automática e o alcance do mundo, dentro e fora; o
## "dentro" só liga o HUD, o som, o eco, o braço, a oclusão e as camadas que o
## mundo esconde de quem está em casa (as placas da cidade).
##
## A LUZ DE DENTRO (Fase 23.5): tudo o que a casa desenha fica na camada de
## render INTERIOR_LAYER. O mundo tira essa camada do sol dele
## (light_cull_mask), para o sol não atravessar o telhado. Quem ilumina a sala:
##   - as luminárias (de noite, mais fracas que de dia: LAMP_NIGHT_SCALE); à
##     noite, o que brilha (as lâmpadas, as cúpulas, o néon) e o fogo também
##     baixam (23.5.1), porque o olho abre na sala escura e o glow vira halo;
##   - uma sonda de interior (ReflectionProbe) do tamanho da sala, que dá a
##     luz ambiente do tema (as cores de dia e de noite do perfil) no lugar da
##     luz do céu, e o reflexo da sala no chão;
##   - o SOL FALSO: uma luz de cone com sombra, do lado de fora, que entra pela
##     janela na direção do sol de verdade (o mundo avisa: set_sun_direction) e
##     só acende quando o sol está do lado da janela e acima do horizonte.
## O corpo do jogador em casa fica nas camadas AvatarBody.indoor_layers(), que
## o mundo também tira do sol; as luzes da casa acendem as duas (light_layers).
##
## O VIDRO (Fase 23.5): na Alta e na Média, a janela é transparente (vê-se o
## mundo de verdade, com as gotas de chuva e o reflexo da sala por cima). Na
## Leve, ela mostra o RETRATO: um WindowView (components/window_view/) tira uma
## foto do mundo de um ponto no próprio vidro, virado para fora. Enquanto o
## mundo monta, o vidro mostra a vista de reserva do shader; o mundo avisa
## quando está pronto (show_outside), e a vista entra em ~1,5 s. O espelho vê
## o retrato no lugar do vidro (um quadro atrás do vidro, na camada que só o
## espelho vê). A casa não sabe que mundo é esse.
##
## UMA JANELA SÓ (Fase 24.2): o vidro, as gotas e o caixilho ficam na face de
## FORA da parede (WINDOW_Z). O vão (os lados, o alto e o peitoril) é da sala:
## seco, com o material da parede e a luz de dentro. Quem monta o prédio por fora
## só põe o que se vê da rua: o vidro que acende e o caixilho de uma face só
## (outer_window_frame), que não aparecem de dentro.
##
## As TAMPAS de oclusão (Fase 23.5): cada parede, o chão e o teto têm uma caixa
## de oclusão (OccluderInstance3D). Com o jogador em casa, o viewport usa a
## oclusão, e o que fica atrás das paredes não é desenhado. O vão da janela
## fica aberto na Alta e na Média (o vidro mostra o mundo) e fechado na Leve.
##
## A visita (Fase 21.5): um HomeVisit (home_visit.gd) liga a casa ao encontro
## (o Meeting): desenha quem está de visita e, em quem visita, veste a sala de
## quem convidou com set_choices (sem gravar no config.cfg).
##
## Convenção: a origem fica no chão, no meio da sala. O norte (-Z) é a parede
## da janela; a porta da rua fica na parede sul (+Z).

## As escolhas (tema, disposição, cores) foram aplicadas de novo.
signal choices_changed
## A casa mudou de lugar (move_to): quem guarda um lugar dela (a porta da praça,
## o marco do mapa) lê de novo.
signal moved

## Camada de render do interior (de 1 a 20) e a máscara dela (bit).
const INTERIOR_LAYER: int = 20
const INTERIOR_LAYER_MASK: int = 1 << (INTERIOR_LAYER - 1)
## A camada (15) que as luzes da sala levam a mais. Uma câmera só enxerga as luzes das camadas do
## cull_mask dela, e a do espelho não vê a 1, que é também a da cidade: por esta, ela as vê.
const MIRROR_LIGHT_MASK: int = 1 << 14
## Tamanho por dentro (largura x, altura, profundidade z), em metros (Fase
## 17.4b: 9 x 7 m com teto de 3 m, o tamanho de uma sala aconchegante; antes,
## 12 x 9 m com 3,4 m). TUDO o que encosta numa parede sai daqui: os lugares
## prontos, a janela, a porta, o néon, as vigas e o ponto de nascer. Trocar o
## tamanho não pede mexer em mais nenhum número.
const ROOM_SIZE: Vector3 = Vector3(9.0, 3.0, 7.0)
const WALL_THICKNESS: float = 0.3
## Folga entre um móvel e a parede do lado (ou o móvel vizinho).
const WALL_GAP: float = 0.03
## O móvel mais largo que vai na parede sul: a estante e o quadro de
## estatísticas têm 4,54 m. Os dois lugares da parede sul cabem um destes e o
## espelho, em qualquer ordem.
const WIDE_PIECE: float = 4.6

## A porta da rua, na parede sul, perto do canto sudeste (centrada, ela
## deixaria só 3,85 m de cada lado, e a estante não caberia): a largura por fora
## do batente e a folga até a parede leste.
const DOOR_WIDTH: float = 1.3
const DOOR_CORNER_GAP: float = 0.15
const DOOR_X: float = ROOM_SIZE.x / 2.0 - DOOR_CORNER_GAP - DOOR_WIDTH / 2.0
## O vão da porta (Fase 23.4: a porta é uma passagem de verdade): a largura
## livre entre os batentes e a altura até a verga. Medida de gente real.
const DOOR_JAMB: float = 0.1
const DOOR_CLEAR_WIDTH: float = DOOR_WIDTH - DOOR_JAMB * 2.0
const DOOR_CLEAR_HEIGHT: float = 2.25
## A folha de correr: entra na parede para o oeste (como numa porta de embutir)
## em DOOR_SLIDE_SECONDS, quando o jogador chega a menos de DOOR_NEAR (m, de
## lado e de frente) do meio do vão, dos dois lados. Trancada, não abre. A
## folga é a de quem chega andando (5 m/s): a folha já sumiu quando ele passa.
const DOOR_LEAF_SIZE: Vector3 = Vector3(DOOR_CLEAR_WIDTH + 0.04, DOOR_CLEAR_HEIGHT - 0.01, 0.06)
const DOOR_SLIDE: float = DOOR_CLEAR_WIDTH + 0.06
const DOOR_SLIDE_SECONDS: float = 0.45
const DOOR_NEAR: Vector2 = Vector2(1.4, 2.5)
## O PUXADOR (Fase 24.10): uma barra comprida em pé, dos dois lados, com a pega a 1,25 m do
## chão: na primeira pessoa, a mão aparece nela. O comprimento, a grossura, o quanto a barra
## fica longe da folha e da borda que abre (a placa da porta passa ao lado dela).
const HANDLE_HEIGHT: float = 1.25
const HANDLE_LENGTH: float = 1.0
const HANDLE_THICKNESS: float = 0.03
const HANDLE_GAP: float = 0.05
const HANDLE_FROM_EDGE: float = 0.07
const HANDLE_GROUP: StringName = &"door_handle"
## A MÃO NA PORTA (24.10): se o jogador pode levar a mão (Player.could_reach_for), a porta
## espera ele chegar a DOOR_HAND_NEAR (m) da folha, ou a DOOR_HAND_AHEAD segundos dela para
## quem vem mais rápido, e pede a mão. A folha começa quando a mão toca, em
## DOOR_HAND_SECONDS, ou quando faltam DOOR_LEAD segundos para o jogador chegar nela (quem
## arranca de perto), e corre em DOOR_HAND_SLIDE_SECONDS; a mão solta nesta parte do caminho.
## Sem a mão (correndo, de costas, parado), ela abre como sempre abriu.
const DOOR_HAND_NEAR: float = 1.25
const DOOR_HAND_AHEAD: float = 0.7
const DOOR_HAND_SECONDS: float = 0.35
const DOOR_LEAD: float = 0.37
const DOOR_HAND_SLIDE_SECONDS: float = 0.55
const DOOR_HAND_RELEASE: float = 0.36
## A PASSAGEM NUNCA ESPERA: abrindo, a folha deixa o jogador passar se já vai estar a esta
## distância (m) dos olhos dele quando ele chegar nela. Sem isto, o ombro bateria nela.
const DOOR_PASS_GAP: float = 0.1
## E, se ele vai chegar antes disso (quem arranca de perto, no patamar), ela corre mais: já
## fez esta parte do caminho quando ele chega, mas nunca o caminho todo em menos de (s).
const DOOR_CLEAR: float = 0.62
const DOOR_RUSH_SECONDS: float = 0.3
## O som é o de uma porta de madeira (23.10.2): o trinco quando ela começa a
## abrir, e a batida quando ela acaba de fechar. A batida vem DOOR_SLAM_LEAD
## segundos depois do começo do arquivo, então ele começa esse tanto antes do fim.
const DOOR_OPEN_SOUND: AudioStream = preload("res://assets/kenney/rpg-audio/doorOpen_1.ogg")
const DOOR_CLOSE_SOUND: AudioStream = preload("res://assets/kenney/rpg-audio/doorClose_4.ogg")
const DOOR_SLAM_LEAD: float = 0.12
## A placa da porta (set_door_status): na altura dos olhos, quase da largura
## da folha, em letras que se leem do meio da sala.
const DOOR_STATUS_HEIGHT: float = 1.55
const DOOR_STATUS_WIDTH: float = 0.95
const DOOR_STATUS_FONT_SIZE: int = 36
const DOOR_STATUS_PIXEL_SIZE: float = 0.0025
const DOOR_STATUS_COLOR: Color = Color(1.0, 0.93, 0.8)

## A parede norte, de oeste para leste: o CANTO DE ESTAR do tema (no loft, o
## sofá; na cabana, a lareira), a janela e o computador. A mesa fica a
## DESK_WALL_GAP da parede leste e um tiquinho afastada da parede norte.
const LIVING_CORNER_WIDTH: float = 3.0
const DESK_WALL_GAP: float = 0.1
const DESK_BACK_GAP: float = 0.05
const COMPUTER_SPOT: Vector2 = Vector2(ROOM_SIZE.x / 2.0 - DESK_WALL_GAP - ComputerDesk.DESK_SIZE.x / 2.0,
		-ROOM_SIZE.z / 2.0 + DESK_BACK_GAP + ComputerDesk.DESK_SIZE.z / 2.0)

## A janela da parede norte: do fim do canto de estar até perto da mesa, do
## peitoril (WINDOW_SILL_Y) até WINDOW_HEAD_GAP abaixo do teto.
const WINDOW_DESK_GAP: float = 0.15
const WINDOW_SILL_Y: float = 0.8
const WINDOW_HEAD_GAP: float = 0.3
const WINDOW_LEFT: float = -ROOM_SIZE.x / 2.0 + LIVING_CORNER_WIDTH
const WINDOW_RIGHT: float = COMPUTER_SPOT.x - ComputerDesk.DESK_SIZE.x / 2.0 - WINDOW_DESK_GAP
## O janelão (largura, altura), o meio dele em x e a altura do meio.
const WINDOW_SIZE: Vector2 = Vector2(WINDOW_RIGHT - WINDOW_LEFT, ROOM_SIZE.y - WINDOW_HEAD_GAP - WINDOW_SILL_Y)
const WINDOW_CENTER_X: float = (WINDOW_LEFT + WINDOW_RIGHT) / 2.0
const WINDOW_CENTER_Y: float = WINDOW_SILL_Y + WINDOW_SIZE.y / 2.0
## A PROFUNDIDADE DO VIDRO (Fase 24.2): a face de fora da parede. Quem depende
## do lugar do vidro lê daqui: o caixilho, o peitoril, o quadro do espelho, o
## ponto do retrato, o alvo do sol falso, a sonda, a tampa de oclusão e o vidro
## de fora do prédio (a torre e a cabana).
const WINDOW_Z: float = -(ROOM_SIZE.z / 2.0 + WALL_THICKNESS)
## O caixilho (largura e fundura de cada barra) e o peitoril: a espessura da
## beirada, a da parte que forra o vão e quanto ele avança para dentro da sala.
const WINDOW_BAR: float = 0.06
const SILL_THICKNESS: float = 0.06
const SILL_REVEAL_THICKNESS: float = 0.03
const SILL_OVERHANG: float = 0.22
## Quantas lâmpadas da sala aparecem refletidas no vidro (o shader aceita 4).
const WINDOW_REFLECTED_LAMPS: int = 4
## Largura, mais ou menos, de cada quadro do vidro, e a travessa de cima (do topo).
const WINDOW_PANE: float = 0.75
const WINDOW_TRANSOM: float = 0.6

## O SOL de dia (Fase 17.9.1). A casa não sabe onde fica o sol do mundo: ele
## entra sempre do mesmo jeito, alto (SUN_ELEVATION_DEGREES acima do horizonte)
## e de lado (SUN_SIDE_DEGREES do norte para o oeste), e cai para dentro da
## sala, puxando para o leste: a mancha clara da janela fica no chão de
## madeira, entre o aparador e quem nasce, fora do tapete do canto de estar (o
## pelo do tapete, no sol, vira chuvisco). A luz fica a SUN_DISTANCE m da
## janela, do lado de fora, para os raios saírem quase paralelos (como os do
## sol), e mira só a janela: a parede faz o resto.
const SUN_ELEVATION_DEGREES: float = 40.0
const SUN_SIDE_DEGREES: float = 14.0
const SUN_DISTANCE: float = 14.0
## A cor do sol no fim da tarde (o pôr do sol puxa para ela).
const SUN_DUSK_COLOR: Color = Color(1.0, 0.62, 0.36)
## Fase 23.5: o sol falso entra pela direção do sol de verdade. Ele vai
## acendendo aos poucos conforme o sol passa para o lado da janela e sobe do
## horizonte (de 0 a SUN_FACING_FADE no seno do ângulo), sem acender de estalo.
const SUN_FACING_FADE: float = 0.12
## A luz rebatida: do chão claro para cima, aberta (graus) e curta (m).
const SUN_BOUNCE_ANGLE: float = 80.0
const SUN_BOUNCE_RANGE: float = 6.0
## De dia (noite abaixo disto) o sol falso acende; acima, some de vez.
const DAY_LIGHTS_UNTIL: float = 0.98
## As luminárias à noite (Fase 23.5): com o ambiente da cidade (a exposição
## automática abre o "olho" na sala escura, e o glow da noite é largo), a força
## de antes estourava. De dia fica a de antes (HomeProfile.lamp_day_scale).
## Fase 23.5.1: a noite continua em 0,5, e o dia subiu (lamp_day_scale 0,9):
## o dia e a noite voltam a ser diferentes, com a noite abaixo do dia.
const LAMP_NIGHT_SCALE: float = 0.5
## Fase 23.5.1: à noite, tudo o que brilha na casa (as lâmpadas, as cúpulas, o
## lampião, as velas, o néon) fica nesta parte do brilho do desenho; de dia, no
## inteiro (veja _collect_glows). É esse brilho que o glow espalha num halo.
const GLOW_NIGHT_SCALE: float = 0.35
## As cúpulas sem sombra (o abajur e a luminária de chão do loft) baixam menos:
## com 0,35 elas pareciam apagadas, e a 0,6 ainda parecem acesas, sem o halo.
const SHADE_NIGHT_SCALE: float = 0.6
## Fase 23.5.1: o fogo da lareira à noite (de dia, a força inteira; ele
## continua tremulando sozinho, em volta da força nova).
const FIRE_NIGHT_SCALE: float = 0.5
## A sonda de interior cobre a sala com esta folga (m) em cada eixo.
const PROBE_MARGIN: float = 0.4
## Fase 24.2: do lado da janela ela vai um pouco mais longe, até 1 cm depois do
## vidro: o vão também é da sala.
const PROBE_WINDOW_REACH: float = -ROOM_SIZE.z / 2.0 - PROBE_MARGIN / 2.0 - WINDOW_Z + 0.01
## A vista entra no vidro em tantos segundos quando o mundo fica pronto
## (show_outside), da vista de reserva para o mundo de verdade.
const GLASS_FADE_SECONDS: float = 1.5
## O quadro do retrato que só o espelho vê fica tantos metros para fora do
## vidro (atrás dele, para quem olha de dentro).
const MIRROR_VIEW_GAP: float = 0.02

## As vigas do teto (se o tema tiver): de leste a oeste, em três linhas, com
## esta largura e altura. Os móveis altos das paredes ficam abaixo delas.
const BEAM_Z: Array[float] = [-ROOM_SIZE.z / 3.0, 0.0, ROOM_SIZE.z / 3.0]
const BEAM_SIZE: Vector2 = Vector2(0.14, 0.16)
## O néon corre nas paredes oeste e leste, entre as vigas, acima dos móveis.
const NEON_Y: float = ROOM_SIZE.y - BEAM_SIZE.y / 2.0
const NEON_END_GAP: float = 0.5

## Os lugares das paredes oeste e leste ficam um pouco ao sul do meio: o canto
## de estar e a mesa respiram.
const SIDE_ANCHOR_Z: float = 0.3

## Onde o jogador nasce: um pouco ao sul e a leste do meio da sala, olhando
## para o canto noroeste (a estante à esquerda, o canto de estar à frente e a
## janela à direita, como na referência): SPAWN_TURN_DEGREES girado do norte
## para o oeste. Cada disposição pode ter o seu giro.
const SPAWN_SPOT: Vector3 = Vector3(ROOM_SIZE.x / 10.0, 0.1, ROOM_SIZE.z / 7.0)
const SPAWN_TURN_DEGREES: float = 35.0

## A PORTA DA RUA (Fase 23.4): uma passagem de verdade, e não mais uma viagem.
## Ela guarda o que a porta mostra no cartão do olhar (o nome, o detalhe e o
## motivo de estar trancada, como a TravelDoor) e o "destination", que agora é
## só o lugar da praça para onde a porta dá (a viagem rápida do mural de
## amigos usa). O E não faz nada: a folha abre sozinha quando o jogador chega
## perto (veja _update_front_door).
class FrontDoor extends TravelDoor:
	func get_look_info() -> Dictionary:
		if not locked_reason.is_empty():
			return {"title": door_name, "detail": locked_reason}
		return {"title": door_name, "detail": detail}

	func interact(_player: Node) -> void:
		pass


## O tema da casa (cores, materiais, luz, enfeite).
var _profile: HomeProfile
## A disposição dos móveis (lugares prontos).
var _layout: HomeLayout
## As peças da casca (filhos diretos da casa), para refazer ao trocar de tema.
var _shell_nodes: Array[Node] = []
## Cores escolhidas pelo usuário (transparente = a do tema).
var _wall_override: Color = Color(0, 0, 0, 0)
var _neon_override: Color = Color(0, 0, 0, 0)
## As camadas de render que o MUNDO não quer que se veja de dentro de casa
## (máscara de bits; na cidade, as placas dos bairros, que ficariam no meio da
## vista da janela). Valem para a câmera de quem está em casa e para o retrato.
## Quem põe é o mundo, antes de o jogador entrar.
var outside_hidden_layers: int = 0:
	set(value):
		outside_hidden_layers = value
		if _view_point != null:
			_view_point.hidden_layers = value
		for body in _players_inside():
			body.call("set_indoors", true, value)
var _front_door: FrontDoor
## A folha de correr da porta da rua (fica de tema em tema: só a aparência é
## da casca), o quanto ela está aberta (0 a 1) e o som dela.
var _door_leaf: AnimatableBody3D
var _door_open: float = 0.0
var _door_target: float = 0.0
var _door_player: AudioStreamPlayer3D
## Quanto (s) a folha leva desta vez, há quanto tempo (s) a porta espera a mão (-1 = não
## espera), quem a deu, e quem a folha está deixando passar.
var _door_seconds: float = DOOR_SLIDE_SECONDS
var _hand_wait: float = -1.0
var _hand_player: Node3D
var _passing: Node3D
## A placa da porta da rua (Fase 18.3): o que está acontecendo lá fora. Ela
## junta duas linhas: a da visita (set_visit_status, em cima) e a do mundo
## (set_door_status); uma não apaga a outra.
var _door_status: Label3D
var _world_door_text: String = ""
var _visit_door_text: String = ""
## As escolhas que valem no lugar das do config.cfg ({} = as do config.cfg):
## a sala de quem convidou, enquanto se está de visita (set_choices).
var _choices_override: Dictionary = {}
var _visit: HomeVisit
## Os dois materiais do mesmo shader da janela (Fase 23.5): o do RETRATO (o
## WindowView escreve nele; na Leve fica no vidro, e na Alta e na Média no
## quadro que só o espelho vê) e o do VIDRO de verdade (transparente, na Alta
## e na Média).
var _window_material: ShaderMaterial
var _glass_material: ShaderMaterial
var _window_glass: MeshInstance3D
## O retrato atrás do vidro, que só o espelho vê (Alta e Média).
var _mirror_view: MeshInstance3D
## O retrato do mundo para a janela (Fase 17.3).
var _window_view: WindowView
## O ponto de onde o retrato é tirado (no vidro, virado para fora); só existe
## depois que o mundo avisa que está pronto (show_outside).
var _view_point: WindowViewPoint
## O mundo já está pronto para ser visto (show_outside)?
var _outside_shown: bool = false
var _glass_tween: Tween
## A sonda de interior (a luz ambiente do tema e o reflexo da sala).
var _probe: ReflectionProbe
## A tampa de oclusão do vão da janela (fechada só na Leve).
var _window_occluder: OccluderInstance3D
## O sol falso (com sombra, pela janela) e a luz que o chão ensolarado rebate
## para cima. Para onde os raios do sol de verdade andam, no mundo (o mundo
## avisa; Vector3.ZERO = ainda não avisou, e vale o sol de sempre, sun_direction).
var _sunlight: SpotLight3D
var _sun_bounce: SpotLight3D
var _sun_travel: Vector3 = Vector3.ZERO
## As luminárias da sala (tudo o que acende, menos as luzes do dia e o fogo):
## de dia ficam mais fracas (HomeProfile.lamp_day_scale). A força de noite fica
## guardada em cada uma (meta NIGHT_ENERGY_META).
var _lamps: Array[Light3D] = []
const NIGHT_ENERGY_META: StringName = &"night_energy"
## As luzes de fogo (as que tremulam sozinhas, com "base_energy"): a força do
## desenho fica guardada em cada uma (meta FIRE_ENERGY_META). Fase 23.5.1.
var _fires: Array[Light3D] = []
const FIRE_ENERGY_META: StringName = &"fire_energy"
## Os materiais que brilham na sala (Fase 23.5.1): os de emissão (o brilho do
## desenho fica em GLOW_ENERGY_META) e as cúpulas sem sombra com cor acima de 1
## (a cor do desenho fica em GLOW_COLOR_META). set_night baixa os dois à noite.
var _glows: Array[BaseMaterial3D] = []
const GLOW_ENERGY_META: StringName = &"glow_energy"
const GLOW_COLOR_META: StringName = &"glow_color"
## 0 = dia, 1 = noite (a cidade avisa pelo grupo city_night).
var _night: float = 1.0
## Quanto o céu lá fora está fechado (0 a 1; o mundo avisa pelo grupo
## WEATHER_COVER_GROUP). Com o céu fechado, o sol que entra pela janela quase
## some (revisão da 19.6).
const WEATHER_COVER_GROUP: StringName = &"weather_cover"
const COVERED_SUN: float = 0.1
var _weather_cover: float = 0.0
## Quanto chove lá fora (0 = nada, 0,5 = chuva fraca, 1 = forte; o mundo avisa
## pelo mesmo grupo, set_weather_rain): o vidro da janela mostra a chuva caindo
## e as gotas escorrendo (Fase 19.6.1). A casa não sabe o que é o clima.
var _weather_rain: float = 0.0
## O que cai lá fora, no endereço da casa ("garoa", "neve"...; a cidade avisa
## pelo set_weather_kind). Neve põe flocos no vidro no lugar das gotas (23.9).
var _weather_kind: String = "garoa"
## A caixa que para a chuva no telhado e o volume que tira a névoa da sala (23.6).
var _rain_roof: GPUParticlesCollisionBox3D
var _room_fog: FogVolume
## Quanto o volume tira de névoa (densidade negativa; mais que a da cidade).
const ROOM_FOG_CUT: float = 8.0
## Quanto a caixa do telhado sobe acima do teto (m): 3 m já deixou a sala limpa.
const RAIN_ROOF_RISE: float = 3.0


func _ready() -> void:
	add_to_group("home")
	# O mundo avisa a hora pelo grupo city_night (set_night): a janela e a luz
	# do dia acompanham.
	add_to_group("city_night")
	add_to_group(WEATHER_COVER_GROUP)
	_read_choices()
	_build_window_view()
	_build_front_door()
	_build_bed()
	_build_shell()
	_build_furniture()
	_build_indoor_area()
	_build_rain_roof()
	_build_visit()
	_put_on_interior_layer(self)
	_reflect_lamps_in_window()
	_collect_lamps()
	_collect_glows()
	_apply_quality()
	AppConfig.settings_changed.connect(_on_settings_changed)
	set_night(_night)


## Onde (e para onde virado) o jogador aparece ao entrar em casa.
func get_spawn_transform() -> Transform3D:
	# Girar +Y leva a frente (-Z, o norte) para o oeste (-X).
	var degrees := _layout.spawn_turn_degrees if _layout != null else SPAWN_TURN_DEGREES
	var turn := Basis(Vector3.UP, deg_to_rad(degrees))
	return Transform3D(global_basis * turn, to_global(SPAWN_SPOT))


## A porta da rua (quem coloca a casa diz para onde ela leva).
func get_front_door() -> TravelDoor:
	return _front_door


## A CASA MUDA DE ENDEREÇO (Fase 23.2): o único jeito de ela mudar de lugar.
## "address" é onde fica a origem (o chão, no meio da sala) e para onde ela
## olha (o -Z é a parede da janela). No mesmo quadro de física, sem esperar
## nada:
##   - o jogador que está dentro da sala vai junto, com a mesma pose em relação
##     a ela (Player.shift_by: a vista não muda, a câmera não dá tranco);
##   - quem está viajando para dentro da sala (a tela escura de travel_to) chega
##     no lugar novo (Player.retarget_travel);
##   - a visita (os avatares, filhos da casa) vai junto sozinha;
##   - e avisa quem guarda um lugar da casa (moved).
## No mesmo lugar, não faz nada. Pronto para VR: nada aqui gira nem leva a
## câmera; quem quiser esconder a troca de vista (o tema novo) escurece a tela.
func move_to(address: Transform3D) -> void:
	var target := Transform3D(address.basis.orthonormalized(), address.origin)
	if global_transform.is_equal_approx(target):
		return
	# Quem vai junto é medido ANTES de mexer (com a casa ainda no lugar velho).
	var riders: Array[Node3D] = []
	var arriving: Array[Node3D] = []
	for node: Node in get_tree().get_nodes_in_group("player"):
		var body := node as Node3D
		if body == null or not body.has_method("shift_by"):
			continue
		var heading: Transform3D = body.call("get_travel_target")
		if holds(body.global_position):
			riders.append(body)
		elif bool(body.call("is_traveling")) and holds(heading.origin):
			arriving.append(body)
	var motion := target * global_transform.affine_inverse()
	global_transform = target
	for body in riders:
		body.call("shift_by", motion)
	for body in arriving:
		var heading: Transform3D = body.call("get_travel_target")
		body.call("retarget_travel", motion * heading)
	# A janela olha outra coisa: o sol entra de outro lado, e o retrato é refeito.
	set_night(_night)
	if _view_point != null:
		_window_view.on_world_changed()
	moved.emit()


## O ponto (no mundo) está dentro da sala? A caixa é a do interior
## (ROOM_SIZE, a mesma da área "em casa"), com meio metro abaixo do chão.
func holds(point: Vector3) -> bool:
	var spot := to_local(point)
	return absf(spot.x) <= ROOM_SIZE.x / 2.0 and absf(spot.z) <= ROOM_SIZE.z / 2.0 \
			and spot.y >= -0.5 and spot.y <= ROOM_SIZE.y


## O meio do vidro da janela (no espaço da casa).
static func window_center() -> Vector3:
	return Vector3(WINDOW_CENTER_X, WINDOW_CENTER_Y, WINDOW_Z)


## As barras do caixilho, no plano do vidro (x e y da casa): as deitadas (o pé, a
## travessa e o alto) e as em pé, com "bar" m de largura. É uma divisão só para
## quem olha de dentro e para quem olha da rua.
static func window_bars(bar: float) -> Array[Rect2]:
	var bars: Array[Rect2] = []
	var head := WINDOW_SILL_Y + WINDOW_SIZE.y
	for y: float in [WINDOW_SILL_Y, head - WINDOW_TRANSOM, head]:
		bars.append(Rect2(WINDOW_LEFT - bar / 2.0, y - bar / 2.0, WINDOW_SIZE.x + bar, bar))
	var panes := maxi(roundi(WINDOW_SIZE.x / WINDOW_PANE), 1)
	for i in panes + 1:
		var x := WINDOW_LEFT + i * WINDOW_SIZE.x / panes
		bars.append(Rect2(x - bar / 2.0, WINDOW_SILL_Y, bar, WINDOW_SIZE.y))
	return bars


## O CAIXILHO VISTO DA RUA (Fase 24.2), para quem monta o prédio por fora: as
## mesmas barras, a "z" (no espaço da casa), só com a face de fora, numa malha
## só. De dentro ele não aparece, e não faz sombra (a sombra na sala é a do
## caixilho da casa).
static func outer_window_frame(bar: float, z: float, material: Material) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	for rect in window_bars(bar):
		var quad := QuadMesh.new()
		quad.size = rect.size
		var center := rect.get_center()
		tool.append_from(quad, 0, Transform3D(Basis(Vector3.UP, PI), Vector3(center.x, center.y, z)))
	var frame := MeshInstance3D.new()
	frame.name = "WindowBars"
	frame.mesh = tool.commit()
	frame.material_override = material
	frame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return frame


## O tamanho da casa por fora, no chão (x = largura, y = fundo, em metros):
## a sala e as paredes. Quem procura lugar para ela (o mundo) usa isto.
static func outer_footprint() -> Vector2:
	return Vector2(ROOM_SIZE.x + WALL_THICKNESS * 2.0, ROOM_SIZE.z + WALL_THICKNESS * 2.0)


## Escreve na porta da rua o que está acontecendo lá fora ("Montando a
## cidade… 40%", "Não encontrei a Steam…"), para quem está em casa entender
## sem precisar olhar o aviso do topo. Texto vazio = a placa some. Quem decide o texto é o mundo.
func set_door_status(text: String) -> void:
	_world_door_text = text
	_show_door_status()


## A linha da visita na placa ("Casa aberta · 1 visita"; "" = nada). Quem
## escreve é o HomeVisit; o texto do mundo continua embaixo.
func set_visit_status(text: String) -> void:
	_visit_door_text = text
	_show_door_status()


func _show_door_status() -> void:
	var lines := PackedStringArray()
	for line in [_visit_door_text, _world_door_text]:
		if not line.is_empty():
			lines.append(line)
	_door_status.text = "\n".join(lines)
	_door_status.visible = not lines.is_empty()


## O que a placa da porta diz agora ("" = nada).
func get_door_status() -> String:
	return _door_status.text if _door_status.visible else ""


## A hora lá fora (0 = dia, 1 = noite): o horizonte da janela, o sol que
## entra por ela, as luminárias e a luz ambiente da sonda mudam juntos.
func set_night(night: float) -> void:
	_night = clampf(night, 0.0, 1.0)
	for material in [_window_material, _glass_material]:
		if material != null:
			(material as ShaderMaterial).set_shader_parameter("night", _night)
	if _window_view != null:
		_window_view.set_night(_night)  # na troca de fase do dia, o retrato é refeito
	_update_sun()
	# As luminárias: de dia, só o apoio quente; à noite, LAMP_NIGHT_SCALE.
	var lamp_scale := lerpf(_profile.lamp_day_scale, LAMP_NIGHT_SCALE, _night)
	for lamp in _lamps:
		if is_instance_valid(lamp):
			lamp.light_energy = _night_energy(lamp) * lamp_scale
	# O brilho e o fogo (23.5.1): inteiros de dia, mais baixos à noite.
	# Só muda números (a força e a cor), nunca liga nem desliga a emissão: nenhuma
	# variante de shader troca (o tranco da Fase 22).
	var glow_scale := lerpf(1.0, GLOW_NIGHT_SCALE, _night)
	var shade_scale := lerpf(1.0, SHADE_NIGHT_SCALE, _night)
	for material in _glows:
		if material.has_meta(GLOW_ENERGY_META):
			material.emission_energy_multiplier = float(material.get_meta(GLOW_ENERGY_META)) * glow_scale
		else:
			var color: Color = material.get_meta(GLOW_COLOR_META)
			material.albedo_color = Color(color.r * shade_scale, color.g * shade_scale, color.b * shade_scale, color.a)
	var fire_scale := lerpf(1.0, FIRE_NIGHT_SCALE, _night)
	for fire in _fires:
		if is_instance_valid(fire):
			fire.set("base_energy", float(fire.get_meta(FIRE_ENERGY_META)) * fire_scale)
	if _probe != null:
		_probe.ambient_color = room_ambient_color()
		_probe.ambient_color_energy = room_ambient_energy()


## A luz ambiente da sala agora (a cor e a força do tema, entre a do dia e a da
## noite): é a que a sonda dá. O espelho usa a mesma.
func room_ambient_color() -> Color:
	return _profile.ambient_night_color.lerp(_profile.ambient_day_color, 1.0 - _night)


func room_ambient_energy() -> float:
	return lerpf(_profile.ambient_day_energy, _profile.ambient_night_energy, _night)


## PARA ONDE OS RAIOS DO SOL ANDAM, no mundo (Fase 23.5; quem avisa é o mundo,
## a cada passo do relógio). O sol falso entra por esta direção quando ela vem
## do lado da janela e de cima; de outro lado, ele apaga.
func set_sun_direction(travel: Vector3) -> void:
	if travel.length_squared() < 0.0001:
		return
	travel = travel.normalized()
	if travel.is_equal_approx(_sun_travel):
		return
	_sun_travel = travel
	_update_sun()


## Para onde os raios do sol andam, já dentro da sala (em coordenadas da casa).
func sun_travel_local() -> Vector3:
	if _sun_travel == Vector3.ZERO:
		return sun_direction()
	return (global_basis.orthonormalized().inverse() * _sun_travel).normalized()


## O quanto o sol está do lado da janela e acima do horizonte (0 = nada, 1 =
## de vez): os raios andam para dentro da sala (+Z) e para baixo.
func sun_facing() -> float:
	var travel := sun_travel_local()
	return smoothstep(0.0, SUN_FACING_FADE, travel.z) * smoothstep(0.0, SUN_FACING_FADE, -travel.y)


func get_night() -> float:
	return _night


## Quanto o céu lá fora está fechado (0 = limpo, 1 = todo fechado): o sol que
## entra pela janela acompanha. A casa não sabe o que é o clima.
func set_weather_cover(cover: float) -> void:
	_weather_cover = clampf(cover, 0.0, 1.0)
	set_night(_night)


## Quanto chove lá fora (0 a 1; veja _weather_rain): vale na hora, sem
## refazer o retrato (a chuva é desenhada no próprio vidro).
func set_weather_rain(strength: float) -> void:
	_weather_rain = clampf(strength, 0.0, 1.0)
	_apply_rain()


func get_weather_rain() -> float:
	return _weather_rain


## O que cai lá fora no endereço da casa (o tipo do DistrictWeather que cobre
## o lugar; a cidade diz, a casa não conhece o bioma). Só "neve" muda o vidro.
func set_weather_kind(kind: String) -> void:
	_weather_kind = kind
	_apply_rain()


func get_weather_kind() -> String:
	return _weather_kind


## O vidro mostra flocos em vez de gotas?
func is_snowing_on_glass() -> bool:
	return _weather_kind == "neve"


## O sol que entra pela janela de dia (Fase 17.9.1; os testes conferem).
func get_sunlight() -> SpotLight3D:
	return _sunlight


## As luminárias que enfraquecem de dia.
func get_lamps() -> Array[Light3D]:
	return _lamps


## As luzes de fogo da sala (a lareira da cabana; 23.5.1).
func get_fires() -> Array[Light3D]:
	return _fires


## O retrato do mundo que a janela mostra (Fase 17.3).
func get_window_view() -> WindowView:
	return _window_view


## O material que está no vidro agora: o do vidro de verdade (Alta e Média) ou
## o do retrato (Leve).
func get_glass_material() -> ShaderMaterial:
	return _window_glass.material_override as ShaderMaterial if _window_glass != null else null


## O quadro do retrato que só o espelho vê (atrás do vidro; Alta e Média).
func get_mirror_view() -> MeshInstance3D:
	return _mirror_view


## O ponto de onde o retrato é tirado (null até o mundo ficar pronto).
func get_view_point() -> WindowViewPoint:
	return _view_point


## A sonda de interior da sala.
func get_probe() -> ReflectionProbe:
	return _probe


## A tampa de oclusão do vão da janela (fechada, visible, só na Leve).
func get_window_occluder() -> OccluderInstance3D:
	return _window_occluder


## O MUNDO ESTÁ PRONTO PARA SER VISTO (quem avisa é o mundo, uma vez, quando
## ele termina de montar). Até aqui o vidro mostra a vista de reserva do
## shader; agora o ponto do retrato entra no vidro (o WindowView tira a foto)
## e o vidro de verdade abre em GLASS_FADE_SECONDS.
func show_outside() -> void:
	if _outside_shown:
		return
	_outside_shown = true
	_view_point = WindowViewPoint.new()
	_view_point.name = "WindowViewPoint"
	_view_point.hidden_layers = outside_hidden_layers
	# No meio do vidro, virado para fora (o -Z da casa).
	_view_point.position = window_center()
	add_child(_view_point)
	if _glass_tween != null:
		_glass_tween.kill()
	_glass_tween = create_tween()
	_glass_tween.tween_method(_set_glass_mix, 0.0, 1.0, GLASS_FADE_SECONDS) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func is_outside_shown() -> bool:
	return _outside_shown


## Quanto o vidro de verdade já abriu (0 = a vista de reserva, 1 = o mundo).
func get_glass_mix() -> float:
	return float(_glass_material.get_shader_parameter("view_mix")) if _glass_material != null else 0.0


func _set_glass_mix(value: float) -> void:
	if _glass_material != null:
		_glass_material.set_shader_parameter("view_mix", value)


## O tema de agora.
func get_profile() -> HomeProfile:
	return _profile


# --- Montagem -------------------------------------------------------------------

## Lê do config.cfg o tema e as cores escolhidas (ou, com set_choices, do
## dicionário). Tema desconhecido cai no padrão.
func _read_choices() -> void:
	var choices := _choices_override
	_profile = Profiles.home(str(choices.get("theme", AppConfig.get_home_theme())))
	_layout = Profiles.home_layout(str(choices.get("layout", AppConfig.get_home_layout())))
	_wall_override = _parse_color(str(choices.get("wall", AppConfig.get_home_wall_color())))
	_neon_override = _parse_color(str(choices.get("neon", AppConfig.get_home_neon_color())))


## Veste a casa com estas escolhas, sem gravar nada: {"theme", "layout",
## "wall", "neon"} (textos; o que faltar vem do config.cfg). {} = volta às do
## config.cfg. Quem visita usa (o HomeVisit já confere os nomes no catálogo).
func set_choices(choices: Dictionary) -> void:
	_choices_override = choices.duplicate()
	if is_node_ready():
		_apply_choices()


## As escolhas que valem agora (os ids do tema e da disposição carregados, e as
## cores escolhidas como "#rrggbb", ou "" = a do tema).
func get_choices() -> Dictionary:
	return {
		"theme": _profile.id if _profile != null else "",
		"layout": _layout.id if _layout != null else "",
		"wall": "#" + _wall_override.to_html(false) if _wall_override.a > 0.0 else "",
		"neon": "#" + _neon_override.to_html(false) if _neon_override.a > 0.0 else "",
	}


## A visita (Fase 21.5).
func get_visit() -> HomeVisit:
	return _visit


## "#rrggbb" vira cor; vazio ou inválido vira transparente (= a do tema).
func _parse_color(html: String) -> Color:
	if html.is_empty() or not html.is_valid_html_color():
		return Color(0, 0, 0, 0)
	return Color.html(html)


## Algo do config.cfg mudou ([home]): refaz só a casca, na hora. Os móveis, a
## porta que funciona e a área "em casa" ficam onde estão (quem está olhando
## o computador continua olhando).
func _apply_choices() -> void:
	_read_choices()
	for node in _shell_nodes:
		if is_instance_valid(node):
			remove_child(node)  # sai já, para os nomes novos não ganharem "@"
			node.queue_free()
	_shell_nodes.clear()
	_window_material = null
	_glass_material = null
	_window_glass = null
	_mirror_view = null
	_probe = null
	_window_occluder = null
	_sunlight = null
	_sun_bounce = null
	_build_shell()
	for node in _shell_nodes:
		_put_on_interior_layer(node)
	_put_on_interior_layer(_bed)
	_place_furniture()
	_reflect_lamps_in_window()
	_collect_lamps()
	_collect_glows()
	_apply_quality()
	if _system_panel != null:
		_system_panel.set_accent(_neon_color())
	set_night(_night)
	choices_changed.emit()


## A superfície vira material; a cor de parede escolhida pinta as "paintable".
func _material_of(surface: HomeSurface) -> Material:
	return HomeMaterials.from_surface(surface, _wall_override if surface.paintable else Color(0, 0, 0, 0))


func _neon_color() -> Color:
	return _neon_override if _neon_override.a > 0.0 else _profile.neon_color


func _on_settings_changed(section: String, key: String) -> void:
	if section == "video" and key == "quality":
		_apply_quality()
	elif section == "home":
		_apply_choices()


## A qualidade gráfica (Fase 23.5): o ambiente é o do mundo (a casa não tem
## mais o dela). Aqui só o vidro (transparente na Alta e na Média, o retrato na
## Leve) e a tampa do vão da janela (fechada só na Leve, onde o vidro é foto).
func _apply_quality() -> void:
	if _window_occluder != null:
		_window_occluder.visible = not live_glass(AppConfig.get_quality())
	_apply_glass_mode()
	_apply_room_fog()


## O TELHADO DA CASA (Fase 23.6): a chuva, a neve, as folhas e a poeira caem lá
## fora mesmo com o jogador em casa, e esta caixa de colisão das partículas
## (a casa por fora, do pé das paredes ao teto) faz cada gota morrer ao tocar
## nela: nada entra na sala. É filha da casa, então anda com ela no move_to.
## O tempo não sabe o que é a casa: as partículas só se escondem ao tocar numa
## colisão qualquer.
func _build_rain_roof() -> void:
	var outer := outer_footprint()
	var top := ROOM_SIZE.y + WALL_THICKNESS
	_rain_roof = GPUParticlesCollisionBox3D.new()
	_rain_roof.name = "RainRoof"
	# A caixa sobe bem acima do teto (RAIN_ROOF_RISE): a gota tem um risco de ~1 m
	# e anda inclinada pelo vento; com pouca folga (testado em captura com 0,7 m),
	# algumas gotas passavam entre um quadro de física e o outro e apareciam
	# sob o teto.
	_rain_roof.size = Vector3(outer.x, top + WALL_THICKNESS + RAIN_ROOF_RISE, outer.y)
	_rain_roof.position = Vector3(0.0, (top - WALL_THICKNESS + RAIN_ROOF_RISE) / 2.0, 0.0)
	add_child(_rain_roof)


func get_rain_roof() -> GPUParticlesCollisionBox3D:
	return _rain_roof


## Até onde a caixa do telhado sobe (m acima do chão da sala; negativo = o
## padrão, RAIN_ROOF_RISE acima do teto). Quem monta o prédio por fora diz: a
## cabana (23.8) tem telhado de duas águas com as caixas dela, e a caixa da
## sala não pode aparecer por cima do telhado (a neve sumiria no ar).
func set_rain_roof_top(top: float) -> void:
	var bottom := -WALL_THICKNESS
	var high := top if top >= 0.0 else ROOM_SIZE.y + WALL_THICKNESS + RAIN_ROOF_RISE
	_rain_roof.size.y = high - bottom
	_rain_roof.position.y = (high + bottom) / 2.0


## A NÉVOA FICA FORA (Fase 23.6): com a névoa volumétrica ligada (Média e
## Alta), a cidade enche o ar de névoa, que atravessaria a janela. Um volume de
## densidade negativa do tamanho da sala tira a névoa de dentro. Na Leve não há
## névoa volumétrica, e o volume nem existe.
func _apply_room_fog() -> void:
	var wanted := AppConfig.get_quality() != "leve"
	if wanted and _room_fog == null:
		_room_fog = FogVolume.new()
		_room_fog.name = "RoomFogCut"
		_room_fog.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
		_room_fog.size = ROOM_SIZE
		_room_fog.position = Vector3(0.0, ROOM_SIZE.y / 2.0, 0.0)
		var material := FogMaterial.new()
		material.density = -ROOM_FOG_CUT
		_room_fog.material = material
		add_child(_room_fog)
	elif not wanted and _room_fog != null:
		_room_fog.queue_free()
		remove_child(_room_fog)
		_room_fog = null


func get_room_fog() -> FogVolume:
	return _room_fog


## O vidro é de verdade (transparente) nesta qualidade? Na Alta e na Média.
static func live_glass(level: String) -> bool:
	return GraphicsQuality.cinema_light(level)


## Põe cada material no seu lugar, pela qualidade:
##   - Alta e Média: o vidro de verdade na janela, com a chuva e o reflexo das
##     lâmpadas; o retrato no quadro do espelho, sem chuva nem reflexo (o vidro
##     na frente dele já tem);
##   - Leve: o retrato na janela, com a chuva e o reflexo; sem o quadro.
func _apply_glass_mode() -> void:
	if _window_glass == null or _window_material == null or _glass_material == null:
		return
	var live := live_glass(AppConfig.get_quality())
	_window_glass.material_override = _glass_material if live else _window_material
	_mirror_view.visible = live
	_apply_rain()
	_reflect_lamps_in_window()


## A chuva vai para o material que está no vidro (o do quadro do espelho fica
## sem: o vidro na frente dele já tem as gotas).
func _apply_rain() -> void:
	if _window_material == null or _glass_material == null:
		return
	var live := get_glass_material() == _glass_material
	_glass_material.set_shader_parameter("rain", _weather_rain)
	var snow := 1.0 if is_snowing_on_glass() else 0.0
	_glass_material.set_shader_parameter("snow", snow)
	_window_material.set_shader_parameter("snow", snow)
	_window_material.set_shader_parameter("rain", 0.0 if live else _weather_rain)


## A casca do tema: sala, janela, aparência da porta, néon e o enfeite.
## Tudo entra direto na casa; a lista _shell_nodes guarda o que é casca.
func _build_shell() -> void:
	var before := get_children()
	_build_room()
	_build_probe()
	_build_window()
	_build_door_look()
	_add_neon()
	_build_decor()
	for child in get_children():
		if not before.has(child):
			_shell_nodes.append(child)


## Chão, teto e as quatro paredes (com colisão). As paredes ficam do lado de
## fora do volume interno, então ROOM_SIZE é o espaço livre de verdade.
## No loft: piso de tábuas, tijolo aparente na parede da janela, reboco nas
## outras, teto de concreto com vigas de aço.
func _build_room() -> void:
	var w := ROOM_SIZE.x
	var h := ROOM_SIZE.y
	var d := ROOM_SIZE.z
	var t := WALL_THICKNESS
	_add_box("Floor", Vector3(w + t * 2.0, t, d + t * 2.0), Vector3(0.0, -t / 2.0, 0.0), _material_of(_profile.floor))
	_add_box("Ceiling", Vector3(w + t * 2.0, t, d + t * 2.0), Vector3(0.0, h + t / 2.0, 0.0), _material_of(_profile.ceiling))
	_add_occluder("Floor", Vector3(w + t * 2.0, t, d + t * 2.0), Vector3(0.0, -t / 2.0, 0.0))
	_add_occluder("Ceiling", Vector3(w + t * 2.0, t, d + t * 2.0), Vector3(0.0, h + t / 2.0, 0.0))
	var walls := _material_of(_profile.walls)
	_build_north_wall(_material_of(_profile.feature_wall))
	# A parede sul em três pedaços em volta do vão da porta (23.4: a porta é uma
	# passagem): a oeste, a leste e a verga em cima.
	var door_west := DOOR_X - DOOR_CLEAR_WIDTH / 2.0
	var door_east := DOOR_X + DOOR_CLEAR_WIDTH / 2.0
	var south_z := d / 2.0 + t / 2.0
	_add_wall("WallSouth", Vector3(door_west + w / 2.0 + t, h, t), Vector3((door_west - w / 2.0 - t) / 2.0, h / 2.0, south_z), walls)
	_add_wall("WallSouthEast", Vector3(w / 2.0 + t - door_east, h, t), Vector3((door_east + w / 2.0 + t) / 2.0, h / 2.0, south_z), walls)
	_add_wall("WallSouthHead", Vector3(DOOR_CLEAR_WIDTH, h - DOOR_CLEAR_HEIGHT, t),
			Vector3(DOOR_X, (DOOR_CLEAR_HEIGHT + h) / 2.0, south_z), walls)
	_add_wall("WallWest", Vector3(t, h, d), Vector3(-w / 2.0 - t / 2.0, h / 2.0, 0.0), walls)
	_add_wall("WallEast", Vector3(t, h, d), Vector3(w / 2.0 + t / 2.0, h / 2.0, 0.0), walls)

	# Rodapé nas três paredes comuns.
	var skirting := _material_of(_profile.skirting)
	_add_box("SkirtingSouth", Vector3(w, 0.1, 0.02), Vector3(0.0, 0.05, d / 2.0 - 0.01), skirting, false)
	_add_box("SkirtingWest", Vector3(0.02, 0.1, d), Vector3(-w / 2.0 + 0.01, 0.05, 0.0), skirting, false)
	_add_box("SkirtingEast", Vector3(0.02, 0.1, d), Vector3(w / 2.0 - 0.01, 0.05, 0.0), skirting, false)

	# Vigas no teto, de leste a oeste (se o tema tiver).
	if _profile.beams != null:
		var beams := _material_of(_profile.beams)
		for z in BEAM_Z:
			_add_box("Beam", Vector3(w, BEAM_SIZE.y, BEAM_SIZE.x), Vector3(0.0, h - BEAM_SIZE.y / 2.0, z), beams, false)


## A parede da janela (norte) em quatro pedaços em volta do vão (Fase 17.9.1):
## embaixo do peitoril, em cima da janela e dos dois lados. Pelo vão passa o sol
## de dia, e a parede faz a sombra em volta (o desenho da janela no chão). O
## vidro tapa o vão para quem olha de dentro, e uma colisão sem desenho tapa
## para quem anda. As texturas são projetadas pela posição no mundo: os pedaços
## se emendam sem costura. O pedaço de baixo para no pé do peitoril, que entra
## pelo vão até o vidro (Fase 24.2).
func _build_north_wall(material: Material) -> void:
	var w := ROOM_SIZE.x
	var h := ROOM_SIZE.y
	var t := WALL_THICKNESS
	var z := -ROOM_SIZE.z / 2.0 - t / 2.0
	var outer_left := -w / 2.0 - t
	var outer_right := w / 2.0 + t
	var foot := WINDOW_SILL_Y - SILL_REVEAL_THICKNESS
	var head := WINDOW_SILL_Y + WINDOW_SIZE.y
	var hole := Vector3(WINDOW_SIZE.x, head - foot, t)
	var middle_y := (foot + head) / 2.0
	_add_wall("WallNorth", Vector3(w + t * 2.0, foot, t), Vector3(0.0, foot / 2.0, z), material)
	_add_wall("WallNorthTop", Vector3(w + t * 2.0, h - head, t), Vector3(0.0, (head + h) / 2.0, z), material)
	_add_wall("WallNorthWest", Vector3(WINDOW_LEFT - outer_left, hole.y, t),
			Vector3((outer_left + WINDOW_LEFT) / 2.0, middle_y, z), material)
	_add_wall("WallNorthEast", Vector3(outer_right - WINDOW_RIGHT, hole.y, t),
			Vector3((WINDOW_RIGHT + outer_right) / 2.0, middle_y, z), material)
	# A tampa do vão: fechada só na Leve (_apply_quality), onde o vidro é foto.
	# Ela fica logo ATRÁS do vidro (24.2): dentro do vão, ela esconderia o próprio
	# vidro e o caixilho.
	_window_occluder = _add_occluder("Window", hole, Vector3(WINDOW_CENTER_X, middle_y, WINDOW_Z - MIRROR_VIEW_GAP - t / 2.0))
	var block := StaticBody3D.new()
	block.name = "WindowBlock"
	block.set_meta("footstep", _profile.footstep)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = hole
	shape.shape = box
	block.add_child(shape)
	block.position = Vector3(WINDOW_CENTER_X, middle_y, z)
	add_child(block)


## O janelão da parede norte, com o caixilho que o divide em quadros de mais ou
## menos WINDOW_PANE, na face de fora da parede (WINDOW_Z; Fase 24.2). Fase
## 23.5: o vidro tem dois materiais do shader do tema (veja _window_material e
## _glass_material), e atrás dele fica o quadro do retrato que só o espelho vê.
## O sol falso entra por ele.
func _build_window() -> void:
	var shader := load(_profile.window_shader) as Shader
	_window_material = ShaderMaterial.new()
	_window_material.shader = shader
	_glass_material = ShaderMaterial.new()
	_glass_material.shader = shader
	_glass_material.set_shader_parameter("live", true)
	# A casca refeita (um tema novo) já nasce com o mundo à vista, se ele já
	# estiver (a entrada devagar é só a da abertura).
	if _glass_tween != null:
		_glass_tween.kill()
		_glass_tween = null
	_glass_material.set_shader_parameter("view_mix", 1.0 if _outside_shown else 0.0)
	var glass := MeshInstance3D.new()
	glass.name = "WindowView"
	var quad := QuadMesh.new()
	quad.size = WINDOW_SIZE
	glass.mesh = quad
	glass.material_override = _glass_material
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.position = window_center()
	add_child(glass)
	_window_glass = glass
	# O retrato que só o espelho vê, logo atrás do vidro (a camada do reflexo:
	# a câmera do jogador não vê; a do espelho, sim). Ele fica nela de propósito
	# (KEEP_LAYERS_META), fora da camada do interior.
	_mirror_view = MeshInstance3D.new()
	_mirror_view.name = "WindowInMirror"
	_mirror_view.mesh = quad
	_mirror_view.material_override = _window_material
	_mirror_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mirror_view.position = window_center() + Vector3.FORWARD * MIRROR_VIEW_GAP
	_mirror_view.layers = AvatarBody.reflection_layers()
	_mirror_view.set_meta(KEEP_LAYERS_META, true)
	add_child(_mirror_view)
	_window_view.set_material(_window_material)  # o retrato do mundo vai para este

	# O caixilho: encostado no vidro, do lado da sala.
	var steel := _material_of(_profile.window_frame)
	var bars := window_bars(WINDOW_BAR)
	for i in bars.size():
		var bar := bars[i]
		var center := bar.get_center()
		var piece := _add_box("WindowBar%d" % i, Vector3(bar.size.x, bar.size.y, WINDOW_BAR),
				Vector3(center.x, center.y, WINDOW_Z + WINDOW_BAR / 2.0), steel, false)
		# As barras das beiradas ficam metade dentro da parede, que é uma tampa de
		# oclusão: sem isto, a conta (de pouca resolução) poderia apagá-las.
		piece.ignore_occlusion_culling = true
	# O peitoril, em duas peças no mesmo nível: a beirada, que avança para a sala,
	# e a que forra o vão até o vidro, só na largura dele. A textura vem da posição
	# no mundo: as duas se emendam sem costura.
	var sill := _material_of(_profile.window_sill)
	_add_box("WindowSill", Vector3(WINDOW_SIZE.x + 0.3, SILL_THICKNESS, SILL_OVERHANG),
			Vector3(WINDOW_CENTER_X, WINDOW_SILL_Y - SILL_THICKNESS / 2.0, (SILL_OVERHANG - ROOM_SIZE.z) / 2.0), sill)
	_add_box("WindowSillReveal", Vector3(WINDOW_SIZE.x, SILL_REVEAL_THICKNESS, WALL_THICKNESS),
			Vector3(WINDOW_CENTER_X, WINDOW_SILL_Y - SILL_REVEAL_THICKNESS / 2.0, WINDOW_Z + WALL_THICKNESS / 2.0), sill)
	_build_sun()
	_apply_glass_mode()
	set_night(_night)


## A SONDA DE INTERIOR (Fase 23.5): cobre a sala (com PROBE_MARGIN de folga) e
## dá a ela a luz ambiente do tema (set_night acerta a cor e a força), no lugar
## da luz do céu: sem ela, o céu acenderia a sala por igual, como se não
## houvesse teto. Com a projeção na caixa, o reflexo da sala no chão fica no
## lugar. Ela é desenhada uma vez (e de novo quando a casa muda de lugar ou de
## tema: a casca é refeita), só com a camada da casa.
## Fase 23.5.2: SEM MISTURA NA BORDA (blend_distance = 0). A Godot põe 1 m: a
## menos de 1 m da borda da caixa, a sonda some aos poucos e volta a luz do céu.
## As paredes, o chão e o teto ficam todos a 20 cm da borda, então a sonda
## quase não pesava neles, e quem iluminava a sala era o céu da cidade (a
## medida: tools/medir_sonda.gd).
## Fase 24.2: do lado da janela a caixa vai até o vidro (PROBE_WINDOW_REACH), para
## o vão ter a luz da sala. O ponto de onde ela "olha" continua no meio da sala.
func _build_probe() -> void:
	_probe = ReflectionProbe.new()
	_probe.name = "RoomProbe"
	_probe.size = ROOM_SIZE + Vector3.ONE * PROBE_MARGIN + Vector3.BACK * PROBE_WINDOW_REACH
	_probe.position = Vector3(0.0, ROOM_SIZE.y / 2.0, -PROBE_WINDOW_REACH / 2.0)
	_probe.origin_offset = Vector3.BACK * PROBE_WINDOW_REACH / 2.0
	_probe.interior = true
	_probe.box_projection = true
	_probe.blend_distance = 0.0
	_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	_probe.cull_mask = INTERIOR_LAYER_MASK
	add_child(_probe)


## O SOL FALSO (Fase 17.9.1; 23.5): uma luz de cone estreito do lado de fora,
## longe, mirando a janela, com sombra. Sem perder força com a distância (como o
## sol), ela só passa pelo vão: a parede e os quadros da janela desenham a
## sombra, e a mancha clara cai no chão da sala. Ela só acende a camada da casa.
## Uma segunda luz, sem sombra, sobe do meio da mancha: é o chão ensolarado
## devolvendo luz para o teto e para a parede da janela. A direção e a força
## vêm de _update_sun (o sol de verdade).
func _build_sun() -> void:
	_sunlight = SpotLight3D.new()
	_sunlight.name = "Sunlight"
	_sunlight.light_cull_mask = light_layers()
	_sunlight.spot_attenuation = 0.0  # não enfraquece com a distância
	_sunlight.spot_range = SUN_DISTANCE + ROOM_SIZE.z * 2.0
	# Abre o bastante para pegar a janela inteira (a meia diagonal, vista de
	# longe) e uma folga: a borda do cone fica na parede, nunca no vão.
	_sunlight.spot_angle = rad_to_deg(atan(WINDOW_SIZE.length() / 2.0 / SUN_DISTANCE)) + 4.0
	_sunlight.spot_angle_attenuation = 0.2
	_sunlight.shadow_enabled = true
	_sunlight.shadow_blur = 0.6  # a sombra do sol é quase nítida
	add_child(_sunlight)
	_sun_bounce = SpotLight3D.new()
	_sun_bounce.name = "SunBounce"
	_sun_bounce.light_cull_mask = light_layers()
	_sun_bounce.spot_angle = SUN_BOUNCE_ANGLE
	_sun_bounce.spot_range = SUN_BOUNCE_RANGE
	_sun_bounce.spot_angle_attenuation = 0.8
	_sun_bounce.spot_attenuation = 0.5  # cai devagar: chega ao teto
	_sun_bounce.rotation.x = PI / 2.0  # o cone aponta para cima
	add_child(_sun_bounce)
	_update_sun()


## Põe o sol falso na direção do sol de verdade e acerta a força: de dia, do
## lado da janela e acima do horizonte (sun_facing), menos com o céu fechado.
## No pôr do sol ele esquenta. De outro lado, ou à noite, ele apaga.
func _update_sun() -> void:
	if _sunlight == null or _profile == null:
		return
	var travel := sun_travel_local()
	var window := window_center()
	# Com o sol quase a pino, o "para cima" da luz não pode ser o próprio eixo.
	var up := Vector3.UP if absf(travel.y) < 0.99 else Vector3.BACK
	_sunlight.transform = Transform3D(Basis.looking_at(travel, up), window - travel * SUN_DISTANCE)
	# Onde o raio do meio da janela bate no chão: o meio da mancha (dentro da sala).
	var patch := window + travel * (WINDOW_CENTER_Y / maxf(-travel.y, 0.05))
	patch.x = clampf(patch.x, -ROOM_SIZE.x / 2.0 + 0.5, ROOM_SIZE.x / 2.0 - 0.5)
	patch.z = clampf(patch.z, -ROOM_SIZE.z / 2.0 + 0.5, ROOM_SIZE.z / 2.0 - 0.5)
	_sun_bounce.position = Vector3(patch.x, 0.05, patch.z)
	var dusk := 1.0 - absf(_night * 2.0 - 1.0)
	var strength := (1.0 - _night) * lerpf(1.0, COVERED_SUN, _weather_cover) * sun_facing()
	var lit := _night < DAY_LIGHTS_UNTIL and strength > 0.0
	_sunlight.light_color = _profile.sun_color.lerp(SUN_DUSK_COLOR, dusk)
	_sunlight.light_energy = _profile.sun_energy * strength
	_sunlight.visible = lit
	_sun_bounce.light_color = _sunlight.light_color
	_sun_bounce.light_energy = _profile.sun_energy * _profile.sun_bounce * strength
	_sun_bounce.visible = lit


## As camadas que as luzes da casa acendem: o interior e o corpo do jogador
## dentro de casa (Fase 20.3). As luminárias acendem todas as camadas; quem
## precisa de máscara (o sol pela janela e o rebote dele) usa esta.
static func light_layers() -> int:
	return INTERIOR_LAYER_MASK | AvatarBody.indoor_layers()


## O sol de sempre (antes de o mundo avisar onde está o de verdade): os raios
## andam para baixo, para dentro da sala (o sul) e um pouco para o leste.
static func sun_direction() -> Vector3:
	var elevation := deg_to_rad(SUN_ELEVATION_DEGREES)
	var side := deg_to_rad(SUN_SIDE_DEGREES)
	return Vector3(sin(side) * cos(elevation), -sin(elevation), cos(side) * cos(elevation)).normalized()


## As luminárias da sala: todas as luzes, menos as do sol e o fogo (que tremula
## sozinho). Guarda a força de noite de cada uma, uma vez. O fogo vai para
## _fires, com a força do desenho guardada: inteiro de dia, FIRE_NIGHT_SCALE à
## noite (23.5.1).
func _collect_lamps() -> void:
	_lamps.clear()
	_fires.clear()
	for node: Node in find_children("*", "Light3D", true, false):
		var light := node as Light3D
		if light in [_sunlight, _sun_bounce]:
			continue
		if "base_energy" in light:
			if not light.has_meta(FIRE_ENERGY_META):
				light.set_meta(FIRE_ENERGY_META, float(light.get("base_energy")))
			_fires.append(light)
			continue
		if not light.has_meta(NIGHT_ENERGY_META):
			light.set_meta(NIGHT_ENERGY_META, light.light_energy)
		_lamps.append(light)


## O que brilha na sala (Fase 23.5.1): cada material uma vez só, com o brilho
## do desenho guardado nele na primeira vez (o material da HomeMaterials é
## dividido entre as peças e sobrevive à troca de tema: a marca fica). Entram
## os de emissão e os sem sombra com cor acima de 1 (as cúpulas do loft). Só os
## feitos por código: um material de arquivo pode ser usado fora da casa também.
func _collect_glows() -> void:
	_glows.clear()
	for node: Node in find_children("*", "GeometryInstance3D", true, false):
		var material := (node as GeometryInstance3D).material_override as BaseMaterial3D
		if material == null or not material.resource_path.is_empty() or material in _glows:
			continue
		if material.emission_enabled:
			if not material.has_meta(GLOW_ENERGY_META):
				material.set_meta(GLOW_ENERGY_META, material.emission_energy_multiplier)
			_glows.append(material)
		elif material.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
			var color: Color = material.get_meta(GLOW_COLOR_META, material.albedo_color)
			if maxf(color.r, maxf(color.g, color.b)) > 1.0:
				material.set_meta(GLOW_COLOR_META, color)
				_glows.append(material)


func get_glows() -> Array[BaseMaterial3D]:
	return _glows


## A força de uma luminária à noite (a de agora, se ela ainda não foi guardada).
func _night_energy(light: Light3D) -> float:
	return float(light.get_meta(NIGHT_ENERGY_META, light.light_energy))


## O retrato do mundo para a janela: não faz parte da casca (fica entre as
## trocas de tema, e o material novo recebe o retrato de agora). A câmera do
## retrato não vê a camada da casa nem o corpo do jogador (Fase 20.3). Fase
## 23.5: ela fica no próprio vidro, com a lente da janela (sem enquadramento
## do tema): a foto mostra o que o vidro de verdade mostraria.
func _build_window_view() -> void:
	_window_view = WindowView.new()
	_window_view.name = "WindowPortrait"
	_window_view.hidden_layers = INTERIOR_LAYER_MASK | AvatarBody.player_layers()
	add_child(_window_view)


## As lâmpadas da sala refletidas no vidro: as WINDOW_REFLECTED_LAMPS luzes mais
## perto da janela (sem o sol, que entra por ela), no espaço do vidro. Uma
## luminária com duas luzes no mesmo lugar conta uma vez só. Vão no material
## que está no vidro; o do quadro do espelho fica sem (o vidro na frente dele
## já reflete).
func _reflect_lamps_in_window() -> void:
	if _window_material == null or _glass_material == null or _window_glass == null:
		return
	var lamps: Array[Vector3] = []
	for light: Node in find_children("*", "Light3D", true, false):
		var lamp := light as Light3D
		# A força de noite: de dia as luminárias estão mais fracas, e o reflexo
		# não pode mudar com a hora em que o tema foi trocado.
		if lamp in [_sunlight, _sun_bounce] or not lamp.visible or _night_energy(lamp) < 0.5:
			continue
		var spot := _window_glass.to_local(lamp.global_position)
		if spot.z <= 0.2:
			continue  # atrás do vidro (ou encostada nele)
		var repeated := false
		for other in lamps:
			repeated = repeated or other.distance_to(spot) < 0.5
		if not repeated:
			lamps.append(spot)
	lamps.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.length() < b.length())
	var packed := PackedVector4Array()
	var none := PackedVector4Array()
	for i in WINDOW_REFLECTED_LAMPS:
		packed.append(Vector4(lamps[i].x, lamps[i].y, lamps[i].z, 1.0) if i < lamps.size() else Vector4.ZERO)
		none.append(Vector4.ZERO)
	var on_glass := get_glass_material()
	for material: ShaderMaterial in [_window_material, _glass_material]:
		material.set_shader_parameter("reflection_lights", packed if material == on_glass else none)
		material.set_shader_parameter("reflection_light_color", _profile.lamp_color)


## Porta da rua, na parede sul, com a frente para dentro da sala (de onde o
## jogador vem). Para onde ela leva quem decide é o mundo. Esta é a porta que
## funciona (não é refeita ao trocar de tema); a aparência é da casca.
func _build_front_door() -> void:
	_front_door = FrontDoor.new()
	_front_door.name = "FrontDoor"
	_front_door.door_name = "Porta da rua"
	_front_door.action_text = ""  # 23.4: ela abre sozinha (não há E)
	_front_door.position = Vector3(DOOR_X, 0.0, ROOM_SIZE.z / 2.0 - 0.1)
	_front_door.rotation.y = PI  # a frente (+Z) da porta aponta para dentro da sala
	add_child(_front_door)
	_build_door_leaf()
	# A placa fica na folha da porta, na altura dos olhos, virada para a sala:
	# trancada (a folha fechada), ela se lê de dentro; aberta, vai junto com a
	# folha para dentro da parede.
	_door_status = Label3D.new()
	_door_status.name = "DoorStatus"
	_door_status.font_size = DOOR_STATUS_FONT_SIZE
	_door_status.pixel_size = DOOR_STATUS_PIXEL_SIZE
	_door_status.width = DOOR_STATUS_WIDTH / DOOR_STATUS_PIXEL_SIZE
	_door_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_door_status.modulate = DOOR_STATUS_COLOR
	_door_status.outline_size = 8
	_door_status.outline_modulate = Color(0.05, 0.04, 0.05)
	_door_status.position = Vector3(0.0, DOOR_STATUS_HEIGHT - DOOR_LEAF_SIZE.y / 2.0, DOOR_LEAF_SIZE.z / 2.0 + 0.01)
	_door_status.layers = INTERIOR_LAYER_MASK
	_door_status.visible = false
	_door_leaf.add_child(_door_status)


## A FOLHA DE CORRER da porta da rua (Fase 23.4): um corpo que se move
## (AnimatableBody3D), no meio da espessura da parede sul. Fechada, ela tapa o
## vão (e segura quem anda); aberta, ela some dentro da parede, para o oeste. Os
## puxadores ficam dos dois lados, e cada um tem o ponto que a mão pega (24.10).
func _build_door_leaf() -> void:
	_door_leaf = AnimatableBody3D.new()
	_door_leaf.name = "DoorLeaf"
	_door_leaf.collision_mask = 0
	# Quem anda com ela é o _physics_process da casa (sem esperar a física).
	_door_leaf.sync_to_physics = false
	_door_leaf.rotation.y = PI  # o +Z da folha olha a sala
	add_child(_door_leaf)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = DOOR_LEAF_SIZE
	shape.shape = box
	_door_leaf.add_child(shape)
	var panel := MeshInstance3D.new()
	panel.name = "DoorPanel"
	var panel_mesh := BoxMesh.new()
	panel_mesh.size = DOOR_LEAF_SIZE
	panel.mesh = panel_mesh
	_door_leaf.add_child(panel)
	# O puxador: a barra em pé perto da borda que abre (a leste), em dois pés.
	var edge := -(DOOR_LEAF_SIZE.x / 2.0 - HANDLE_FROM_EDGE)
	for side: float in [1.0, -1.0]:
		var suffix := "In" if side > 0.0 else "Out"
		var center := Vector3(edge, HANDLE_HEIGHT - DOOR_LEAF_SIZE.y / 2.0, side * (DOOR_LEAF_SIZE.z / 2.0 + HANDLE_GAP))
		var bar := _handle_part("DoorHandle" + suffix, Vector3(HANDLE_THICKNESS, HANDLE_LENGTH, HANDLE_THICKNESS), center)
		for end: float in [1.0, -1.0]:
			_handle_part("DoorHandleFoot%s%s" % [suffix, "Top" if end > 0.0 else "Bottom"], Vector3(HANDLE_THICKNESS * 0.8, HANDLE_THICKNESS * 0.8, HANDLE_GAP),
					center + Vector3(0.0, end * (HANDLE_LENGTH / 2.0 - 0.1), -side * HANDLE_GAP / 2.0))
		var grip := Node3D.new()
		grip.name = "Grip"
		# O -Z do ponto entra na folha (AvatarHand).
		grip.rotation.y = 0.0 if side > 0.0 else PI
		bar.add_child(grip)
	_door_player = AudioStreamPlayer3D.new()
	_door_player.name = "DoorSound"
	_door_player.stream = DOOR_OPEN_SOUND
	_door_player.bus = &"Efeitos"
	_door_player.volume_db = -12.0
	_door_player.unit_size = 3.0
	_door_player.position = Vector3(DOOR_X, 2.0, ROOM_SIZE.z / 2.0)
	add_child(_door_player)
	_apply_door_leaf()


func _handle_part(part_name: String, size: Vector3, center: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = part_name
	var box := BoxMesh.new()
	box.size = size
	part.mesh = box
	part.position = center
	part.add_to_group(HANDLE_GROUP)
	_door_leaf.add_child(part)
	return part


## O ponto do puxador que a mão pega: o de dentro ou o de fora.
func get_handle_grip(inside: bool) -> Node3D:
	return _door_leaf.get_node("DoorHandle%s/Grip" % ("In" if inside else "Out"))


## Põe a folha no lugar (0 = fechada; 1 = dentro da parede), com um andar suave.
func _apply_door_leaf() -> void:
	var eased := smoothstep(0.0, 1.0, _door_open)
	_door_leaf.position = Vector3(DOOR_X - DOOR_SLIDE * eased, DOOR_LEAF_SIZE.y / 2.0,
			ROOM_SIZE.z / 2.0 + WALL_THICKNESS / 2.0)


## A porta abre sozinha: o jogador perto do vão (de dentro ou de fora) e a
## porta destrancada. Longe, ou trancada, ela fecha. De quem vem andando ela pede a
## mão (24.10). Pronto para VR: não há nada a apertar, e nada mexe na câmera.
func _physics_process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var wanted := _player_near_door(player) and _front_door.locked_reason.is_empty()
	if not wanted:
		_let_hand_go()
	var target := 1.0 if wanted and not _waits_for_hand(player, delta) else 0.0
	if target != _door_target:
		_door_target = target
		_door_seconds = DOOR_HAND_SLIDE_SECONDS if target > 0.0 and _hand_player != null else DOOR_SLIDE_SECONDS
		# O trinco só soa com a porta fechada: quem volta no meio do caminho
		# pega a folha ainda solta.
		if target > 0.0 and _door_open == 0.0:
			_play_door(DOOR_OPEN_SOUND)
	if _door_open != _door_target:
		var before := _door_open
		_door_open = move_toward(_door_open, _door_target, delta * _door_speed(_seconds_to_leaf(player) if target > 0.0 else INF))
		_apply_door_leaf()
		var slam_at := DOOR_SLAM_LEAD / DOOR_SLIDE_SECONDS
		if _door_target == 0.0 and before > slam_at and _door_open <= slam_at:
			_play_door(DOOR_CLOSE_SOUND)
	if smoothstep(0.0, 1.0, _door_open) > DOOR_HAND_RELEASE:
		_let_hand_go()
	_update_passage(player)


## A porta fechada espera a mão? De longe, enquanto o jogador vem e pode dá-la; de perto,
## só até a mão tocar, até o prazo, ou até ele desistir (correr, abrir um painel...).
func _waits_for_hand(player: Node3D, delta: float) -> bool:
	if _door_target > 0.0 or _door_open > 0.0 or not player.has_method("reach_for"):
		return false
	if _hand_player != null:
		_hand_wait += delta
		if not player.is_hand_reaching():
			_let_hand_go()
			return false
		return _hand_wait < DOOR_HAND_SECONDS and not player.is_hand_touching() \
				and absf(_from_leaf(player)) > _approach(player) * DOOR_LEAD
	var grip := get_handle_grip(_from_leaf(player) < 0.0)
	if absf(_from_leaf(player)) > maxf(DOOR_HAND_NEAR, _approach(player) * DOOR_HAND_AHEAD):
		return player.could_reach_for(grip)
	if not player.reach_for(grip):
		return false
	_hand_player = player
	_door_seconds = DOOR_HAND_SLIDE_SECONDS
	_hand_wait = 0.0
	return true


func _let_hand_go() -> void:
	if is_instance_valid(_hand_player):
		_hand_player.release_hand()
	_hand_player = null
	_hand_wait = -1.0


## Quanto (m) o jogador está da folha (negativo = na sala).
func _from_leaf(player: Node3D) -> float:
	return to_local(player.global_position).z - ROOM_SIZE.z / 2.0 - WALL_THICKNESS / 2.0


## A que velocidade (m/s) o jogador vem para a folha.
func _approach(player: Node3D) -> float:
	var body := player as CharacterBody3D
	if body == null:
		return 0.0
	return maxf((global_basis.inverse() * body.velocity).z * -signf(_from_leaf(player)), 0.0)


## Em quanto tempo (s) ele chega na folha, neste passo.
func _seconds_to_leaf(player: Node3D) -> float:
	return absf(_from_leaf(player)) / maxf(_approach(player), 1.0)


## A velocidade (caminhos por segundo) da folha, para quem chega nela em "seconds".
func _door_speed(seconds: float) -> float:
	return maxf(1.0 / _door_seconds, minf((DOOR_CLEAR - _door_open) / maxf(seconds, 0.001), 1.0 / DOOR_RUSH_SECONDS))


## Abrindo, a folha deixa passar quem só vai chegar nela depois de ela sair da frente dos
## olhos dele. Quem chega antes disso bate nela, como numa porta de verdade.
func _update_passage(player: Node3D) -> void:
	var opening := _door_target > 0.0 or _hand_player != null
	if _passing != null and (not opening or _passing != player):
		if is_instance_valid(_passing):
			_passing.pass_through(_door_leaf, false)
		_passing = null
	if _passing != null or not opening or not player.has_method("pass_through"):
		return
	var seconds := _seconds_to_leaf(player)
	if _door_target == 0.0:
		# A folha sai no prazo da mão, ou antes, pelo DOOR_LEAD.
		seconds = maxf(seconds - DOOR_HAND_SECONDS + _hand_wait, minf(seconds, DOOR_LEAD))
	var open := smoothstep(0.0, 1.0, _door_open + seconds * _door_speed(seconds))
	if DOOR_X + DOOR_LEAF_SIZE.x / 2.0 - DOOR_SLIDE * open < to_local(player.global_position).x - DOOR_PASS_GAP:
		player.pass_through(_door_leaf, true)
		_passing = player


func _play_door(sound: AudioStream) -> void:
	_door_player.stream = sound
	_door_player.play()


func _player_near_door(player: Node3D) -> bool:
	if player == null:
		return false
	var spot := to_local(player.global_position)
	return absf(spot.x - DOOR_X) < DOOR_NEAR.x and absf(spot.z - ROOM_SIZE.z / 2.0 - WALL_THICKNESS / 2.0) < DOOR_NEAR.y \
			and spot.y > -1.0 and spot.y < ROOM_SIZE.y


## Quanto a folha da porta da rua está aberta (0 = fechada, 1 = dentro da parede).
func get_door_amount() -> float:
	return _door_open


## A aparência da porta da rua: folha, batente, maçaneta e uma arandela
## quente em cima (a saída fica fácil de achar).
func _build_door_look() -> void:
	var z := ROOM_SIZE.z / 2.0
	var x := DOOR_X
	var jamb := DOOR_JAMB
	var frame := _material_of(_profile.door_frame)
	for side in [-1.0, 1.0]:
		_add_box("DoorJamb", Vector3(jamb, 2.3, 0.1), Vector3(x + side * (DOOR_WIDTH - jamb) / 2.0, 1.15, z - 0.05), frame, false)
	_add_box("DoorHead", Vector3(DOOR_WIDTH, 0.1, 0.1), Vector3(x, 2.3, z - 0.05), frame, false)
	# A folha (de correr) fica de tema em tema; aqui ela só troca de roupa.
	(_door_leaf.get_node("DoorPanel") as MeshInstance3D).material_override = _material_of(_profile.door)
	for part in _door_leaf.get_children():
		if part.is_in_group(HANDLE_GROUP):
			(part as MeshInstance3D).material_override = _material_of(_profile.door_handle)
	_add_box("DoorSconce", Vector3(0.36, 0.08, 0.1), Vector3(x, 2.55, z - 0.05), HomeMaterials.glow(_profile.lamp_color, 4.0), false)
	var sconce := OmniLight3D.new()
	sconce.name = "DoorLight"
	sconce.light_color = _profile.lamp_color
	sconce.light_energy = 0.9
	sconce.omni_range = 3.5
	# Só a sala: sem sombra, ela atravessaria a parede e acenderia o forro da
	# varanda da cabana em pleno dia (23.8).
	sconce.light_cull_mask = light_layers()
	sconce.position = Vector3(x, 2.4, z - 0.35)
	add_child(sconce)


## O enfeite do tema (o script do perfil): no loft, os pendentes e o canto
## de estar virado para a janela.
func _build_decor() -> void:
	if _profile.decor_script.is_empty():
		return
	var script := load(_profile.decor_script) as GDScript
	if script == null:
		push_warning("Home: não consegui carregar o enfeite %s." % _profile.decor_script)
		return
	var decor: HomeDecor = script.new()
	decor.target = self
	decor.profile = _profile
	decor.build()


## Faixa de néon junto do teto, nas paredes oeste e leste (por cima da
## estante e do mural), com uma luz fraca da mesma cor. Brilho 0 = sem néon.
## As vigas encostam nessas paredes: a faixa corre entre elas, em pedaços que
## viram uma malha só por parede.
func _add_neon() -> void:
	if _profile.neon_energy <= 0.0:
		return
	var y := NEON_Y
	var half := ROOM_SIZE.z / 2.0 - NEON_END_GAP
	# As pontas de cada pedaço, de sul a norte, pulando as vigas.
	var cuts: Array[float] = [-half]
	if _profile.beams != null:
		for z in BEAM_Z:
			cuts.append_array([z - BEAM_SIZE.x / 2.0, z + BEAM_SIZE.x / 2.0])
	cuts.append(half)
	for side in [-1.0, 1.0]:
		var x: float = side * (ROOM_SIZE.x / 2.0 - 0.04)
		var strip := HomeShapes.Batch.new()
		for i in range(0, cuts.size(), 2):
			strip.add_box(Vector3(0.03, 0.03, cuts[i + 1] - cuts[i]),
					Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, (cuts[i] + cuts[i + 1]) / 2.0)), Color.WHITE)
		var neon := MeshInstance3D.new()
		neon.name = "NeonStrip"
		neon.mesh = strip.commit()
		neon.material_override = HomeMaterials.glow(_neon_color(), _profile.neon_energy)
		neon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		neon.position = Vector3(x, y, 0.0)
		add_child(neon)
		var light := OmniLight3D.new()
		light.name = "NeonLight"
		light.light_color = _neon_color()
		light.light_energy = _profile.neon_light_energy
		light.omni_range = ROOM_SIZE.z / 2.0 + 1.0
		light.position = Vector3(x - side * 0.4, y - 0.3, 0.0)
		add_child(light)


## Os lugares prontos da sala (Fase 13.4): onde o móvel encosta na parede.
## [posição (x, z), giro em Y]. A frente (+Z) do móvel aponta para dentro da
## sala. Os nomes são os de HomeLayout.ANCHORS. Tudo sai do tamanho da sala
## (17.4b): na parede sul, um lugar começa no canto oeste e o outro acaba na
## porta, cada um com espaço para um WIDE_PIECE; "norte_esquerda" é o meio do
## canto de estar, e "norte_direita", a mesa do computador.
const ANCHORS: Dictionary[String, Array] = {
	"oeste": [Vector2(-ROOM_SIZE.x / 2.0, SIDE_ANCHOR_Z), PI / 2.0],
	"leste": [Vector2(ROOM_SIZE.x / 2.0, SIDE_ANCHOR_Z), -PI / 2.0],
	"sul_esquerda": [Vector2(-ROOM_SIZE.x / 2.0 + WALL_GAP + WIDE_PIECE / 2.0, ROOM_SIZE.z / 2.0), PI],
	"sul_direita": [Vector2(DOOR_X - DOOR_WIDTH / 2.0 - WALL_GAP - WIDE_PIECE / 2.0, ROOM_SIZE.z / 2.0), PI],
	"norte_esquerda": [Vector2(-ROOM_SIZE.x / 2.0 + LIVING_CORNER_WIDTH / 2.0, -ROOM_SIZE.z / 2.0), 0.0],
	"norte_direita": [COMPUTER_SPOT, 0.0],
}
## Os móveis que mudam de lugar com a disposição: id (o mesmo de
## HomeLayout.placements) → [script, nome do nó]. Um móvel que a disposição cita
## e que ainda não está aqui é ignorado.
const MOVABLE: Dictionary[String, Array] = {
	"estante": [preload("res://components/library_shelf/library_shelf.gd"), "LibraryShelf"],
	"mural": [preload("res://worlds/home/friends_wall.gd"), "FriendsWall"],
	"estatisticas": [preload("res://worlds/home/stats_wall.gd"), "StatsWall"],
	"espelho": [preload("res://worlds/home/home_mirror.gd"), "HomeMirror"],
}
## O computador não muda de lugar: a troca de tema e de disposição é feita por
## ele, e a mesa não pode sair de baixo da câmera.
const COMPUTER_ANCHOR: String = "norte_direita"

## Os móveis que já existem (id → nó), para a disposição só movê-los.
var _furniture: Dictionary[String, Node3D] = {}
var _system_panel: SystemPanel
## O pé da cama (x, z). As paredes são todas dos móveis: ela fica no meio da
## sala, no vão entre a passagem da janela e a do computador, livre em todas as
## disposições e nos dois temas, com espaço para levantar dos dois lados.
const BED_SPOT: Vector2 = Vector2(ROOM_SIZE.x / 6.0, -1.7)
var _bed: HomeBed


## Os móveis: cada um é um script em worlds/home/. Os que mudam de lugar
## (MOVABLE) são criados uma vez e só se movem quando a disposição muda.
func _build_furniture() -> void:
	for id in MOVABLE:
		var node := (MOVABLE[id][0] as GDScript).new() as Node3D
		node.name = MOVABLE[id][1]
		if "fallback_door" in node:
			node.set("fallback_door", _front_door)  # amigo que não joga nada da biblioteca leva à porta da rua
		if node is LibraryShelf:
			_stock_shelf(node as LibraryShelf)
		add_child(node)
		_furniture[id] = node
	var desk := ComputerDesk.new()
	desk.name = "ComputerDesk"
	add_child(desk)
	_place_on_anchor(desk, COMPUTER_ANCHOR)
	# O painel do sistema (Fase 14.9) é fixo, na parede norte, acima do computador.
	_system_panel = SystemPanel.new()
	_system_panel.name = "SystemPanel"
	# A altura: no meio entre o alto dos monitores e o teto.
	_system_panel.center_y = (ComputerDesk.SCREEN_HEIGHT + ComputerDesk.SCREEN_SIZE.y / 2.0 + ComputerDesk.BEZEL + ROOM_SIZE.y) / 2.0
	_system_panel.position = Vector3(get_anchor_transform(COMPUTER_ANCHOR).origin.x, 0.0, -ROOM_SIZE.z / 2.0)
	add_child(_system_panel)
	_system_panel.set_accent(_neon_color())
	_place_furniture()


## A estante da casa: os jogos do disco, na madeira dos outros móveis.
func _stock_shelf(shelf: LibraryShelf) -> void:
	shelf.game_source = SteamLibrary.get_installed_games
	shelf.frame_material = HomeMaterials.wood(LibraryShelf.FRAME_WOOD, false, 0.45)
	shelf.panel_material = HomeMaterials.wood(LibraryShelf.PANEL_COLOR, false, 0.7)
	shelf.render_layers = INTERIOR_LAYER_MASK


## A cama (Fase 23.12), solta no meio da sala e fixa em todas as disposições. Nasce
## antes do enfeite do tema, que a veste (HomeBed.dress).
func _build_bed() -> void:
	_bed = HomeBed.new()
	_bed.name = "HomeBed"
	_bed.position = Vector3(BED_SPOT.x, 0.0, BED_SPOT.y)
	_bed.rotation.y = PI  # a cabeceira no sul: quem deita olha para a janela
	_bed.gaze = window_center()
	add_child(_bed)


func get_bed() -> HomeBed:
	return _bed


## O painel do sistema (hora, bateria, Wi-Fi, volume), fixo na parede norte.
func get_system_panel() -> SystemPanel:
	return _system_panel


## Põe cada móvel no lugar que a disposição manda.
func _place_furniture() -> void:
	for id in _furniture:
		_place_on_anchor(_furniture[id], _layout.placements.get(id, "oeste") if _layout != null else "oeste")


## A posição e o giro de um lugar pronto, em coordenadas da casa.
func get_anchor_transform(anchor: String) -> Transform3D:
	var info: Array = ANCHORS.get(anchor, ANCHORS["oeste"])
	var spot: Vector2 = info[0]
	return Transform3D(Basis(Vector3.UP, float(info[1])), Vector3(spot.x, 0.0, spot.y))


## O móvel de um id (estante, mural...), ou null.
func get_furniture(id: String) -> Node3D:
	return _furniture.get(id)


func _place_on_anchor(node: Node3D, anchor: String) -> void:
	node.transform = get_anchor_transform(anchor)


## A disposição de agora.
func get_layout() -> HomeLayout:
	return _layout


## Área "em casa": avisa o jogador quando ele entra e quando sai.
func _build_indoor_area() -> void:
	var area := Area3D.new()
	area.name = "IndoorArea"
	area.collision_layer = 0
	area.collision_mask = 2  # o jogador
	area.monitorable = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = ROOM_SIZE
	shape.shape = box
	shape.position = Vector3(0.0, ROOM_SIZE.y / 2.0, 0.0)
	area.add_child(shape)
	add_child(area)
	area.body_entered.connect(func(body: Node3D) -> void:
		if body.has_method("set_indoors"):
			body.set_indoors(true, outside_hidden_layers))
	# A saída pergunta à sala, e não só ao evento (23.2): quando a casa muda de
	# endereço (move_to) com o jogador dentro, a física (Jolt) avisa uma saída e,
	# no quadro seguinte, uma entrada. Quem continua dentro da sala não saiu.
	area.body_exited.connect(func(body: Node3D) -> void:
		if body.has_method("set_indoors") and not holds(body.global_position):
			body.set_indoors(false))


## Os jogadores (grupo "player") que estão dentro da sala agora.
func _players_inside() -> Array[Node3D]:
	var inside: Array[Node3D] = []
	if not is_inside_tree():
		return inside
	for node: Node in get_tree().get_nodes_in_group("player"):
		var body := node as Node3D
		if body != null and body.has_method("set_indoors") and holds(body.global_position):
			inside.append(body)
	return inside


## A visita: fica na origem da casa (as poses são relativas à sala).
func _build_visit() -> void:
	_visit = HomeVisit.new()
	_visit.name = "Visit"
	_visit.home = self
	add_child(_visit)


# --- Peças --------------------------------------------------------------------

## Caixa com material e, se "solid", colisão. O que é sólido na casa leva a
## marca de passos do tema (o jogador lê para escolher o som).
func _add_box(box_name: String, box_size: Vector3, center: Vector3, material: Material, solid: bool = true) -> MeshInstance3D:
	return HomeDecor.make_box(self, box_name, box_size, center, material, solid, _profile.footstep)


## Um pedaço de parede: a caixa sólida e a tampa de oclusão do mesmo tamanho.
func _add_wall(box_name: String, box_size: Vector3, center: Vector3, material: Material) -> void:
	_add_box(box_name, box_size, center, material)
	_add_occluder(box_name, box_size, center)


## Uma TAMPA DE OCLUSÃO (Fase 23.5): com o jogador em casa (o viewport usa a
## oclusão), o que fica inteiro atrás dela não é desenhado. Não aparece nem
## colide.
func _add_occluder(piece: String, box_size: Vector3, center: Vector3) -> OccluderInstance3D:
	var occluder := OccluderInstance3D.new()
	occluder.name = "Occluder" + piece
	var shape := BoxOccluder3D.new()
	shape.size = box_size
	occluder.occluder = shape
	occluder.position = center
	add_child(occluder)
	return occluder


## Tudo o que a casa desenha vai para a camada do interior (o sol do mundo
## não ilumina essa camada), menos o que já escolheu a sua (KEEP_LAYERS_META:
## o retrato que só o espelho vê). E as luzes ganham a camada que o espelho enxerga, menos a que
## já é só dele (a do rosto).
const KEEP_LAYERS_META: StringName = &"keep_layers"


func _put_on_interior_layer(node: Node) -> void:
	if node is GeometryInstance3D and not node.has_meta(KEEP_LAYERS_META):
		(node as GeometryInstance3D).layers = INTERIOR_LAYER_MASK
	elif node is Light3D and (node as Light3D).layers & 1 != 0:
		(node as Light3D).layers |= MIRROR_LIGHT_MASK
	for child in node.get_children():
		_put_on_interior_layer(child)

