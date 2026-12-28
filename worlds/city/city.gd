extends Node3D
## Mundo 1: a cidade, gerada a partir da biblioteca Steam.
##
## Cada jogo instalado vira um prédio (CityBuilding, com um GamePortal na
## porta). Os jogos são agrupados em BAIRROS pela categoria (GameCategories):
## cada bairro ocupa quarteirões inteiros, com o chão na cor dele e uma placa
## flutuante com o nome. A grade de ruas está em CityLayout.
##
## Regra da arquitetura: o mundo só monta cenário e posiciona portais.
## Quem sabe quais jogos existem e de que categoria são são os sistemas
## (SteamLibrary, StoreInfo, GameCategories); aqui só perguntamos a eles.
##
## ABERTURA (Fase 9): o jogador nasce DENTRO DE CASA (a Home), com a tela
## "GAME HUB" por um instante, e já pode andar pela casa enquanto a cidade é
## montada lá fora, aos poucos (um pedaço por quadro, sem travar a casa).
## A saída fica trancada, mostrando "Montando a cidade… N%", até a cidade
## ficar pronta (23.4: na torre, o elevador; a porta da casa abre assim que a
## casa chega ao endereço). Sem janela (testes), play_intro = false: a tela fica
## preta, a cidade monta de uma vez e o jogador nasce na praça.

## A cidade terminou de montar (e a abertura acabou).
signal city_ready

const PLAYER_SCENE: PackedScene = preload("res://player/player.tscn")

## Borda da cidade: mureta de concreto, grade por cima e, invisível, uma
## barreira mais alta (o pulo chega a ~1,2 m; a grade é só enfeite).
const BORDER_WALL_HEIGHT: float = 1.0
const BORDER_RAILING_HEIGHT: float = 1.1
const BORDER_RAILING_SPACING: float = 0.25
const BORDER_BARRIER_HEIGHT: float = 3.0
## Onde o jogador nasce sem a abertura (testes): na praça, virado para o norte (-Z).
## Com a abertura, ele nasce dentro de casa.
const PLAYER_SPAWN: Vector3 = Vector3(0.0, 0.1, 8.0)
## Abertura: a tela "GAME HUB" fica INTRO_SPLASH_SECONDS por cima da casa e
## some em INTRO_FADE_SECONDS.
const INTRO_SPLASH_SECONDS: float = 0.8
const INTRO_FADE_SECONDS: float = 0.4
## Montagem em segundo plano: quanto da montagem cabe num quadro (ms). Passou
## disso, o resto fica para o próximo quadro (a casa continua lisinha).
const BUILD_BUDGET_MS: float = 6.0
## Quanto tempo esperamos a loja responder na primeira vez (segundos).
const STORE_WAIT_SECONDS: float = 8.0
## Com a cidade pronta, de quanto em quanto tempo (s) a porta da rua conta as
## capas que ainda estão chegando (Fase 18.3).
const DOOR_DOWNLOADS_INTERVAL: float = 0.25
## O que o cartão da porta da rua diz quando ela está aberta.
const FRONT_DOOR_DETAIL: String = "Sair para a praça"
## Base dos prédios (a altura vem do número de andares: BuildingVariant).
const BUILDING_FOOTPRINT: float = 10.0
## Letreiro do bairro: um por bairro, em cima do meio do primeiro quarteirão,
## acima de todos os telhados (o prédio mais alto possível, BuildingVariant,
## mais esta folga até o meio da placa). Na altura do olhar ficam os pórticos.
const DISTRICT_SIGN_CLEARANCE: float = 5.0
const DISTRICT_SIGN_TEXT_HEIGHT: float = 4.0
## Distância (m) da quina do quarteirão até o pórtico, andando pela rua do
## próprio quarteirão (fica antes do cruzamento, longe do pórtico vizinho).
const GATE_SETBACK: float = 3.5
## Estação da praça: a noroeste do chafariz, de frente para o sul (a escada
## desce para o norte). Fica fora do eixo de quem nasce e anda reto para o
## norte: ninguém cai no painel do metrô sem querer.
const METRO_CENTRAL_SPOT: Vector3 = Vector3(-6.0, 0.0, -6.0)
## Nenhuma porta fica a mais disto (m, pelas ruas) da estação do seu bairro:
## 20 s correndo (9 m/s).
const METRO_MAX_WALK: float = 180.0
const METRO_MAX_PER_DISTRICT: int = 4
## A estação do bairro que mora fora da grade (26.5) fica no largo do portão, a
## este tanto do meio dele: o caminho passa livre.
const METRO_YARD_SIDE: float = 9.0
## O ENDEREÇO DA CASA (Fase 23.2; os números do protótipo, a 23.1). O tema
## diz o tipo (HomeProfile.address) e a cidade diz onde fica (_home_addresses).
## A TORRE: o núcleo fica num canto da praça, HOME_TOWER_CORNER m do centro em
## x e em z, no canto oposto à montanha (sem montanha, o sudoeste), e o chão da
## sala fica a HOME_TOWER_FLOOR m, com a janela olhando a montanha (sem ela, o
## norte). Tipo desconhecido, ou sem lugar nesta cidade, vai para a torre. O
## prédio por fora (o núcleo, o saguão, o elevador e o patamar) é a HomeTower
## (23.4). O canto da estação Central (METRO_CENTRAL_SPOT) nunca é o da torre:
## lá, a torre vai para o canto vizinho mais longe da montanha.
const HOME_TOWER_CORNER: float = 9.0
const HOME_TOWER_FLOOR: float = 30.0
const DEFAULT_HOME_ADDRESS: String = "torre"
## A troca de tema com o jogador em casa: a tela escurece este tanto (s), a casa
## muda de endereço e a tela clareia no mesmo tanto (~0,5 s ao todo).
const HOME_MOVE_FADE: float = 0.25
## A chuva da cidade (19.6): o nó que mostra o tempo fora dos bairros com
## clima próprio. E o nome de cada tempo no aviso do tempo acelerado.
const CITY_WEATHER_NAME: String = "DistrictWeather_cidade"
const WEATHER_NAMES: Dictionary = {"limpo": "limpo", "nublado": "nublado",
		"chuva_fraca": "chuva fraca", "chuva_forte": "chuva forte"}
## A porta da rua dá para a praça (a viagem rápida "Praça" do mural de amigos):
## quanto à frente da entrada do saguão da torre se chega (m).
const TOWER_ARRIVAL_AHEAD: float = 2.0
## Amigos na praça: em círculos em volta do chafariz.
const PLAZA_FRIEND_RADIUS: float = 4.5
const PLAZA_FRIEND_RING_STEP: float = 2.0
const PLAZA_FRIENDS_PER_RING: int = 10
## Distância mínima entre o meio de um amigo da praça e um trecho reservado
## (a calçada da estação Central, onde quem sai de casa aparece).
const PLAZA_FRIEND_CLEARANCE: float = 2.0

## Céus HDRI (Poly Haven, CC0) misturados pelo relógio (sky_blend.gdshader).
const SKY_SHADER: Shader = preload("res://worlds/city/sky_blend.gdshader")
const SKY_DAY: Texture2D = preload("res://assets/polyhaven/hdri/kloofendal_48d_partly_cloudy_puresky_2k.hdr")
const SKY_SUNSET: Texture2D = preload("res://assets/polyhaven/hdri/qwantani_dusk_2_puresky_2k.hdr")
const SKY_NIGHT: Texture2D = preload("res://assets/polyhaven/hdri/rogland_clear_night_2k.hdr")
## Calibragem da foto do pôr do sol: ela vem ~3,5x mais clara que a do dia
## (ganho), e o brilho do sol fica em u = 0,607 da foto panorâmica.
const SKY_SUNSET_GAIN: float = 0.27
const SKY_SUNSET_GLOW_U: float = 0.607
## Som do aviso "A cidade está pronta" (Kenney Music Jingles, CC0).
const CITY_READY_SOUND: AudioStream = preload("res://assets/kenney/music-jingles/jingles_PIZZI00.ogg")
## Quantos nós recebem a noite por quadro no Ciclo (veja _spread_lights): os
## quase 600 terminam em meio segundo a 60 quadros por segundo, antes do aviso
## seguinte. E o "número" do chão da cidade na fila, que não é um nó.
const LIGHTS_PER_FRAME: int = 24
const GROUND_LIGHT_ID: int = 0

## As cascas que a cidade sabe montar, pelo nome que vai no perfil ("shell").
## (Variável, e não constante: a Godot não aceita classes num dicionário constante.)
var _shells: Dictionary[String, GDScript] = {
	"building": CityBuilding,
	"arch": ArchShell,
}
## Os endereços que a cidade sabe dar à casa (Fase 23.2), no mesmo padrão: o
## tipo que vem no perfil do tema (HomeProfile.address) → o método que diz onde
## fica (um Transform3D, ou null se não há lugar nesta cidade). Endereço novo =
## uma linha aqui e um método; nenhum tema tem nome no código.
var _home_addresses: Dictionary[String, StringName] = {
	"torre": &"_tower_home_address",
	"trilha": &"_trail_home_address",
}
## A casa está no meio de um escurecer de troca de endereço (_place_home).
var _home_fading: bool = false
var _ambience_bed: AudioStreamPlayer
## Bonequinhos dos amigos que estão na praça.
var _plaza_friends: Array[FriendNpc] = []
## Por onde os amigos passeiam (27.4): a praça e os lugares próprios dos bairros.
var _friend_places: Array[FriendPlace] = [PlazaStops.publish()]
## Trechos da praça onde nenhum amigo pode ficar, cada um [de, até]: a calçada
## da estação Central (da boca até a saída) e, com a torre da casa, as faces e
## o meio do núcleo dela (23.4; o 3º anel da roda encosta no núcleo).
var _plaza_reserved: Array[Array] = []
## Relógio de dia e noite (sol, céu, luzes).
var _day_night: DayNight
## O tempo da cidade (Fase 19.6: limpo, nublado, chuva), um só para o mundo.
var _weather_director: WeatherDirector
## Ambiente da cidade (céu, neblina, efeitos), para trocar a qualidade.
var _environment: Environment
## O céu de fotos: o WorldEnvironment, o sol (que de noite vira a "lua") e o
## céu de fotos, guardado para voltar a ele se a opção Céu mudar.
var _world_env: WorldEnvironment
var _sun: DirectionalLight3D
var _photo_sky: Sky
## O céu do addon Sky3D (opção Céu = "sky3d"): ele é o WorldEnvironment e tem
## sol e lua próprios.
var _sky3d: Sky3D
## O luar que acompanha o Sky3D (veja DayNight.MOONLIGHT_ENERGY).
var _moonlight: DirectionalLight3D
## A casa do jogador e o prédio dela por fora: a torre, com o endereço "torre"
## (23.4), ou a cabana, com o endereço "trilha" (23.8).
var _home: Home
var _home_tower: HomeTower
var _home_cabin: HomeCabin
## Os trechos da torre em _plaza_reserved (para tirar quando ela sai).
var _tower_reserved: Array[Array] = []
## A floreira do canto da torre (fica fora da cena enquanto a torre está lá).
var _tower_planter: Node3D
## O que a saída diz enquanto a cidade monta ("" = pronta), e se a casa já
## chegou ao endereço desta cidade (antes, ela está no provisório).
var _loading_text: String = ""
var _home_settled: bool = false
## Abrir dentro de casa, com a cidade montando lá fora? (Nos testes sem
## janela, não: tela preta, cidade de uma vez e jogador na praça.)
var play_intro: bool = DisplayServer.get_name() != "headless"
## Quando o quadro atual começou a montar (para o orçamento BUILD_BUDGET_MS).
var _frame_started_us: int = 0
var _is_ready: bool = false
## Lugares (x, z) que já têm pórtico.
var _gate_spots: Dictionary[Vector2, bool] = {}
## Asfalto: fica "molhado" (reflete mais) à noite.
var _asphalt: StandardMaterial3D
## A planta da cidade (quem ocupa cada quarteirão), para os mapas.
var _map: CityMap
## Quarteirões de cada bairro, na ordem em que foram montados.
var _district_cells: Dictionary[String, Array] = {}
## O setor (fatia) de cada bairro, do SectorLayout.
var _sectors: Dictionary[String, DistrictSector] = {}
## O nível de horas de cada bairro (19.9, de 0 a 3; LibraryStats.district_levels),
## lido uma vez ao montar a cidade. Dá o território a mais na planta.
var _district_levels: Dictionary[String, int] = {}
## A montanha (15.14): o bairro dela e como foi montada, para refazer na troca
## da qualidade.
var _backdrop_district: String = ""
var _backdrop_half: float = 0.0
var _backdrop_cell: float = 0.0
var _backdrop_rebuilding: bool = false
## Os jogos do bairro da montanha (os SteamGame de district["games"]): viram
## os estandartes da trilha (17.7), na montagem e quando a montanha é refeita.
var _backdrop_games: Array = []

## Placas dos bairros: o néon fica mais forte à noite.
var _district_signs: Array[DistrictSign] = []
## Quem ainda vai receber a noite e as janelas de agora (Fase 24.17; veja
## _spread_lights): os números dos nós (get_instance_id), na ordem da entrega.
var _lights_queue: Array[int] = []


func _ready() -> void:
	_build_environment()
	_build_home()
	_home.set_night(_day_night.get_night())  # a janela da casa já nasce na hora certa
	# O jogador nasce antes da cidade: dentro de casa (na abertura).
	var player := _spawn_player()
	_frame_started_us = Time.get_ticks_usec()
	if play_intro:
		_open_at_home(player)  # sem await: a casa abre enquanto a cidade monta
	else:
		ScreenFade.set_amount(1.0)  # tela preta enquanto a cidade é montada

	_report_progress("Lendo a biblioteca…", 0.05)
	var games := SteamLibrary.get_installed_games()
	# A conta diz o bairro de quem a loja não conhece: sem esperar por ela, o prédio
	# ficaria num bairro e a busca diria outro. O loaded sai mesmo sem Steam ou se a
	# leitura falhar. A casa nasceu antes dele: a estante e o quadro se refazem.
	if not OwnedGames.is_loaded():
		await OwnedGames.loaded
		get_tree().call_group(&"library_shelf", &"refresh")
		get_tree().call_group(&"stats_wall", &"refresh")
	ScreenFade.splash.complete_stage("biblioteca")
	_report_progress("Buscando capas e categorias…", 0.12)
	await _update_store_info(games)
	ScreenFade.splash.complete_stage("capas")

	var districts := _group_into_districts(games)
	var cells := await _build_districts(districts, games.size())
	var half := CityLayout.half_extent(cells)
	_map.set_bounds(half)
	var village := await _build_village(districts, half)
	await _build_metro(districts, village)
	# A porta da casa vira um marco nos mapas (depois das estações: fica por
	# cima). Ele anda com a casa (_publish_home_place).
	_publish_home_place()
	await _keep_frame_light()
	# A montanha vem antes da mureta: a trilha abre um vão nela.
	var openings := await _build_backdrop(districts, half)
	if village != null:
		openings = village.get_openings()  # a trilha sai de trás da vila, e não da mureta
	# Agora a cidade tem forma (os bairros e a montanha): a casa sai do endereço
	# provisório e vai ao do tema. O jogador em casa vai junto, sem perceber. Só
	# agora a porta da casa abre (na torre): antes, o patamar ainda mudaria de
	# lugar com quem estivesse nele.
	_place_home()
	_home_settled = true
	_refresh_home_locks()
	await _keep_frame_light()
	# Os marcos sem telhado (a torre do RPG) vêm depois da montanha (eles ficam
	# no mirante) e antes dos pinheiros (que não nascem na base deles).
	_build_anchored_landmarks(districts)
	await _keep_frame_light()
	_build_ground_and_walls(half, openings)
	await _keep_frame_light()
	# O clima vem com todos os bairros e a montanha prontos: ele cobre as zonas
	# do bairro (quarteirões, vagas e a montanha).
	await _build_weather(districts)
	await _keep_frame_light()
	# O chão dos biomas cobre as ruas dos bairros deles: faixas e poças pulam essas zonas.
	var covered := await _build_biome_covers(districts, half, player)
	await _keep_frame_light()
	CityDecor.add_street_markings(self, cells, half, covered)
	CityDecor.add_puddles(self, half, covered)
	await _keep_frame_light()
	_tower_planter = CityDecor.add_plaza(self, _tower_corner())
	_sync_plaza_planter()
	_build_clock_tower()
	_build_ambience_bed()
	# Faixa de luz até a porta de um jogo (busca com Tab).
	var route_guide := CityRouteGuide.new()
	route_guide.name = "RouteGuide"
	if village != null:
		route_guide.village = VillageRoute.new(village.get_plan())
		route_guide.ways = _ways_behind_village
	add_child(route_guide)
	ScreenFade.splash.complete_stage("bairros")
	_watch_friends_stage()

	# Amigos jogando algo da cidade aparecem nos portais (o GamePortal cuida
	# disso); os outros amigos online ficam aqui na praça.
	FriendsService.friends_changed.connect(_update_plaza_friends)
	_update_plaza_friends()

	# Os postes e o néon (grupo "city_night") e as janelas dos prédios (grupo
	# "city_windows") acendem conforme a hora, cada um com a sua curva.
	_day_night.night_changed.connect(_on_night_changed)
	_on_night_changed(_day_night.get_night())
	_day_night.windows_changed.connect(_on_windows_changed)
	_on_windows_changed(_day_night.get_windows())
	_day_night.hour_applied.connect(_finish_lights)
	# A janela da casa refaz o retrato a cada momento novo do dia (revisão da
	# 19.4: sem isso, ela ficava com o retrato da manhã até o pôr do sol).
	_day_night.moment_changed.connect(func(_id: String) -> void:
		get_tree().call_group_flags(SceneTree.GROUP_CALL_DEFERRED, WindowView.GROUP, &"on_world_changed"))
	# E a cada tempo novo, quando a passagem termina (19.6: a janela mostra o
	# tempo fechado). Com o tempo acelerado (teste), um aviso diz qual é.
	_weather_director.weather_changed.connect(func(state: String) -> void:
		get_tree().call_group_flags(SceneTree.GROUP_CALL_DEFERRED, WindowView.GROUP, &"on_world_changed")
		if _weather_director.time_scale > 1.0:
			player.get_hud().show_message("Tempo: %s" % WEATHER_NAMES.get(state, state),
					"--clima-rapido (teste) acelera o tempo.", Toast.Kind.INFO, 3.0))

	if play_intro:
		# A cidade lá fora está pronta: a porta da rua destranca.
		_report_progress("Pronto!", 1.0)
		player.world_loading = false
		_set_door_progress("")
		_show_city_state_at_door()
		player.get_hud().show_message("A cidade está pronta", "A porta da rua já abre.",
				Toast.Kind.INFO, -1.0, "", CITY_READY_SOUND, &"Música")
	else:
		ScreenFade.set_message("")
		ScreenFade.fade_in(0.8)
	# A abertura (Fase 22.2): a cidade aparece agora (a cortina sobe, ou a
	# porta da casa destranca). O olho se acerta depressa, sem piscar.
	_day_night.settle_exposure()

	# Os avisos só agora, com a cidade pronta (e o HUD já de volta).
	_show_startup_messages(player, games)
	# PC fraco: os primeiros 20 s na cidade dizem se vale sugerir a Leve.
	if play_intro:
		player.get_hud().start_quality_check()
	_day_night.clock_advanced.connect(func(hour: float) -> void:
		player.get_hud().show_message("Relógio da cidade: %02d:%02d" \
				% [floori(hour), floori(fmod(hour, 1.0) * 60.0)], "F8 adianta 3 horas.", Toast.Kind.INFO, 4.0))
	# A cidade está pronta para ser vista: o vidro da casa mostra a cidade (e,
	# na Leve, tira o retrato do próprio vidro).
	_home.show_outside()
	_is_ready = true
	city_ready.emit()
	# Uma troca de qualidade feita durante a montagem foi ignorada: confere agora.
	_rebuild_backdrop()


func is_city_ready() -> bool:
	return _is_ready


## O nível de horas do bairro (19.9, de 0 a 3) com que a planta foi montada.
## Bairro sem jogos ou desconhecido = 0.
func district_level(category_id: String) -> int:
	return _district_levels.get(category_id, 0)


# --- Abertura ----------------------------------------------------------------

## ABERTURA EM CASA: o jogador aparece no ponto de nascer da casa, com a tela
## "GAME HUB" por um instante (sem andar e sem HUD). Depois a tela some e ele
## anda pela casa. Enquanto a cidade monta, a porta da rua fica trancada e a
## busca e o mapa não abrem (player.world_loading).
func _open_at_home(player: Player) -> void:
	player.teleport_to(_home.get_spawn_transform())
	player.set_indoors(true, _home.outside_hidden_layers)  # já no primeiro quadro
	player.world_loading = true
	player.start_intro()
	_set_door_progress("Montando a cidade…")
	ScreenFade.show_splash(_clock_text())
	await get_tree().create_timer(INTRO_SPLASH_SECONDS).timeout
	ScreenFade.hide_splash(INTRO_FADE_SECONDS)
	player.finish_intro()


## Progresso da montagem: na tela "GAME HUB" (enquanto ela aparece) e na
## saída ("Montando a cidade… 40%").
func _report_progress(text: String, progress: float) -> void:
	if not play_intro:
		return
	ScreenFade.splash.set_status(text)
	ScreenFade.splash.set_progress(progress)
	if _is_ready:
		return
	_set_door_progress("Montando a cidade… %d%%" % roundi(progress * 100.0))


## A saída trancada enquanto a cidade monta, com o motivo ("" = destranca). A
## placa da porta da casa mostra o texto sempre.
func _set_door_progress(text: String) -> void:
	_loading_text = text
	_home.set_door_status(text)
	_refresh_home_locks()


## Quem segura a saída (23.4): na torre, o elevador ("Montando a cidade… N%" no
## painel), e a porta da casa só até a casa chegar ao endereço; fora da torre
## (a cabana na trilha), a porta da casa.
func _refresh_home_locks() -> void:
	if _home_tower != null:
		_home_tower.get_elevator().locked_reason = _loading_text
	var door_free := _home_tower != null and _home_settled
	_home.get_front_door().locked_reason = "" if door_free else _loading_text


## Montagem em segundo plano: espera (quadro a quadro) a arte do prédio ficar
## pronta nas threads do GameArt. Sem a abertura, não espera: o get_hero
## termina o carregamento na hora.
func _wait_for_art(app_id: int) -> void:
	if not play_intro:
		return
	while not GameArt.is_world_art_ready(app_id):
		await get_tree().process_frame
		_frame_started_us = Time.get_ticks_usec()


## Montagem em segundo plano: se este quadro já gastou BUILD_BUDGET_MS
## montando, espera o próximo quadro (a casa continua andando lisinha).
func _keep_frame_light() -> void:
	if not play_intro:
		return
	if Time.get_ticks_usec() - _frame_started_us >= int(BUILD_BUDGET_MS * 1000.0):
		await get_tree().process_frame
		_frame_started_us = Time.get_ticks_usec()


## A etapa "AMIGOS" fica pronta quando a lista de amigos chega (ou na hora,
## se os amigos estiverem desligados). A abertura não espera por ela.
func _watch_friends_stage() -> void:
	if not FriendsService.is_enabled() or not FriendsService.get_online_friends().is_empty():
		ScreenFade.splash.complete_stage("amigos")
		return
	FriendsService.friends_changed.connect(func() -> void:
		ScreenFade.splash.complete_stage("amigos"), CONNECT_ONE_SHOT)


## "22:14 · noite" (a hora da cidade, para o canto da abertura).
func _clock_text() -> String:
	var hour := _day_night.current_hour()
	var night := DayNight.night_amount(hour)
	var period := "dia"
	if night > 0.9:
		period = "noite"
	elif night > 0.1:
		period = "pôr do sol" if hour >= 12.0 else "amanhecer"
	return "%02d:%02d · %s" % [floori(hour), floori(fmod(hour, 1.0) * 60.0), period]


## Uma opção mudou no menu de pausa: a qualidade do 3D é da cidade.
func _on_settings_changed(section: String, key: String) -> void:
	if section == "video" and key == "quality" and _environment != null:
		GraphicsQuality.apply_to_environment(_environment, AppConfig.get_quality())
		_apply_color_lut()
		for light in _sky_lights():
			GraphicsQuality.apply_to_sun(light, AppConfig.get_quality())
		_rebuild_backdrop()
	elif section == "video" and key == "sky" and _environment != null:
		_apply_sky(AppConfig.get_sky())


## Refaz a montanha com a grade e a sombra da qualidade nova (15.14). A nova é
## montada à parte, escondida, enquanto a velha continua no lugar (e segurando
## quem está na trilha); só no fim a velha sai e a nova aparece, no mesmo
## quadro. A torre, o vão da mureta, as zonas e o marco do mapa não dependem
## da grade e não são refeitos.
func _rebuild_backdrop() -> void:
	if _backdrop_district.is_empty() or _backdrop_rebuilding or not _is_ready:
		return
	_backdrop_rebuilding = true
	while true:
		var level := AppConfig.get_quality()
		var old := get_node_or_null("BackdropTerrain_%s" % _backdrop_district) as BackdropTerrain
		var biome := BiomeBuilder.biome_of(_backdrop_district)
		if old == null or biome == null:
			break
		if is_equal_approx(GraphicsQuality.terrain_cell_meters(level), _backdrop_cell) \
				and old.casts_shadow == GraphicsQuality.terrain_casts_shadow(level):
			break
		var fresh := BiomeBuilder.add_backdrop(self, _backdrop_district, biome,
				_sectors[_backdrop_district], _backdrop_half, level, _place_of(_backdrop_district))
		if fresh == null:
			break
		fresh.visible = false
		# Vários pedaços por quadro, até o orçamento: um só por quadro levaria muitos segundos.
		var started := Time.get_ticks_usec()
		var reserved := false
		while true:
			if reserved:
				if not fresh.build_next():
					break
			elif not fresh.find_stops():
				fresh.reserve_trailhead(HomeCabin.yard())
				reserved = true
			if Time.get_ticks_usec() - started >= int(BUILD_BUDGET_MS * 1000.0):
				await get_tree().process_frame
				started = Time.get_ticks_usec()
		# Os estandartes entram ainda escondidos, para a troca ser num quadro só.
		fresh.get_dressing().set_games(_backdrop_games)
		# A montagem é a mesma de antes, então o nome e o lugar não mudam.
		remove_child(old)
		old.queue_free()
		fresh.name = "BackdropTerrain_%s" % _backdrop_district
		fresh.visible = true
		fresh.get_dressing().set_night(_day_night.get_night())
		_backdrop_cell = fresh.cell_meters
		# O pé da trilha é lido da montanha nova (23.2): a casa vai para lá. A
		# cabana é refeita em cima da clareira nova (23.8), mesmo que o lugar
		# não mude (o portão da trilha e o chão são da montanha nova).
		_place_home()
		_sync_home_cabin()
	_backdrop_rebuilding = false


func _on_night_changed(night: float) -> void:
	if _spread_lights():
		return
	get_tree().call_group("city_night", "set_night", night)
	# Asfalto molhado à noite: menos rugoso = reflete os postes e o néon (o
	# CityDecor junta a noite com a chuva, 19.5).
	if _asphalt != null:
		CityDecor.set_ground_night(night)
	for district_sign in _district_signs:
		district_sign.set_night(night)


func _on_windows_changed(amount: float) -> void:
	if _spread_lights():
		return
	get_tree().call_group("city_windows", "set_windows", amount)


## No Ciclo o aviso sai uma vez por segundo durante todo o anoitecer, e avisar
## os quase 600 nós no mesmo quadro o atrasava uns 4 ms (24.17). Ali cada um
## entra numa fila, e o _process entrega a LIGHTS_PER_FRAME por quadro. Quem já
## está nela fica no lugar (e recebe o valor mais novo); os outros vão para o
## fim. false = não é a vez da fila: avise todos agora.
func _spread_lights() -> bool:
	if not _can_spread_lights():
		return false
	var waiting: Dictionary[int, bool] = {}
	for id: int in _lights_queue:
		waiting[id] = true
	var listeners: Array[Node] = get_tree().get_nodes_in_group(&"city_night")
	listeners.append_array(_district_signs)
	var ids: Array[int] = [GROUND_LIGHT_ID]
	for node: Node in listeners:
		ids.append(node.get_instance_id())
	for id: int in ids:
		if not waiting.has(id):
			_lights_queue.append(id)
	set_process(true)
	return true


## Só num passo normal do Ciclo, e com a cidade andando (o _process dela para
## com o menu aberto).
func _can_spread_lights() -> bool:
	return _day_night.is_cycle_step() and not get_tree().paused


func _process(_delta: float) -> void:
	for id: int in _lights_queue.slice(0, LIGHTS_PER_FRAME):
		_tell_lights(id)
	_lights_queue = _lights_queue.slice(LIGHTS_PER_FRAME)
	if _lights_queue.is_empty():
		set_process(false)


## A hora mudou de uma vez com gente ainda na fila: todos recebem já.
func _finish_lights() -> void:
	if _lights_queue.is_empty() or _can_spread_lights():
		return
	for id: int in _lights_queue:
		_tell_lights(id)
	_lights_queue.clear()
	set_process(false)


func _tell_lights(id: int) -> void:
	if id == GROUND_LIGHT_ID:
		if _asphalt != null:
			CityDecor.set_ground_night(_day_night.get_night())
		return
	var node := instance_from_id(id) as Node  # null se ele saiu da cidade
	if node == null or node.is_queued_for_deletion():
		return
	node.call(&"set_night", _day_night.get_night())
	if node.is_in_group(&"city_windows"):
		node.call(&"set_windows", _day_night.get_windows())


# --- Dados -------------------------------------------------------------------

## Pede à loja as tags que faltam. Na primeira vez pode demorar um pouco;
## depois, tudo vem do cache e isto termina na hora.
func _update_store_info(games: Array[SteamGame]) -> void:
	var app_ids: Array[int] = []
	for game in games:
		app_ids.append(game.app_id)
	StoreInfo.fetch(app_ids)
	if not StoreInfo.is_fetching():
		return

	if not play_intro:
		ScreenFade.set_message("Organizando a cidade...")
	var waited := 0.0
	while StoreInfo.is_fetching() and waited < STORE_WAIT_SECONDS:
		if play_intro:
			var progress := StoreInfo.get_progress()
			_set_door_progress("Buscando capas e categorias… %d de %d" % [progress.x, progress.y])
		await get_tree().process_frame
		waited += get_process_delta_time()


## Agrupa os jogos por categoria, na ordem da tabela de categorias.
## Devolve uma lista de {"id": "rpg", "games": [SteamGame, ...]} (só bairros com jogos).
## O bairro com lugar próprio existe também só com jogos da conta, com "games" vazio
## (26.8.1): as portas dele instalam, e quem não tem nada no disco é quem mais precisa delas.
func _group_into_districts(games: Array[SteamGame]) -> Array[Dictionary]:
	var games_by_category: Dictionary[String, Array] = {}
	for game in games:
		var category_id := GameCategories.get_category_id(game.app_id)
		if not games_by_category.has(category_id):
			games_by_category[category_id] = []
		games_by_category[category_id].append(game)

	var districts: Array[Dictionary] = []
	for category_id in GameCategories.get_category_ids():
		if games_by_category.has(category_id):
			districts.append({"id": category_id, "games": games_by_category[category_id]})
		elif _place_of(category_id) != null and OwnedGames.get_games().any(func(game: SteamGame) -> bool:
				return GameCategories.get_category_id(game.app_id) == category_id):
			districts.append({"id": category_id, "games": []})
	return districts


# --- Bairros e prédios -------------------------------------------------------

## Monta todos os bairros. Cada um ganha uma fatia da cidade, da praça até a
## borda (SectorLayout): os quarteirões com prédios e, perto da borda, as vagas.
## Devolve as células de todos os territórios (para medir o mapa).
## Na abertura, monta um quarteirão por quadro, para a barra de progresso andar.
func _build_districts(districts: Array[Dictionary], total_games: int) -> Array[Vector2i]:
	var counts: Array[int] = []
	var ids: Array[String] = []
	# O nível de horas de cada bairro (19.9): mais horas, mais território.
	_district_levels = LibraryStats.district_levels(LibraryStats.compute()["districts"])
	var levels: Array[int] = []
	var outside := -1  # o bairro com lugar próprio mora fora da grade (26.5)
	for district in districts:
		if outside < 0 and _place_of(district["id"]) != null:
			outside = ids.size()
			Village.prefetch(BiomeBuilder.biome_of(district["id"]))
		counts.append(ceili(district["games"].size() / float(CityLayout.LOTS_PER_BLOCK)))
		ids.append(district["id"])
		levels.append(_district_levels.get(district["id"], 0))
	# O bairro com terreno de fundo (a montanha) fica com a fatia no norte.
	var sectors: Array[DistrictSector] = SectorLayout.plan(counts, BiomeBuilder.focus_index(ids), levels, outside)
	var cells: Array[Vector2i] = []
	# Hero e logo de todos os jogos, em threads, na ordem em que os prédios
	# vão ser montados: quando chegar a vez de cada prédio, a arte já está pronta.
	var app_ids: Array[int] = []
	for district in districts:
		for game: SteamGame in district["games"]:
			app_ids.append(game.app_id)
	GameArt.preload_world_art(app_ids)

	_map = CityMap.new()
	_map.name = "CityMap"
	add_child(_map)

	var built := 0
	for district_index in districts.size():
		var district: Dictionary = districts[district_index]
		var sector: DistrictSector = sectors[district_index]
		_sectors[district["id"]] = sector
		cells.append_array(sector.territory)
		# O território todo (quarteirões e vagas) vira zona do bairro no mapa.
		for cell in sector.territory:
			_map.add_zone(district["id"], cell)
		if district_index == outside:
			# O largo do portão é só neve: as portas ficam na vila (_build_village).
			# No mapa ele é o quarteirão do bairro, e a vila entra depois (CityMap.set_place).
			_map.add_block(district["id"], sector.territory[0], (district["games"] as Array).size())
			continue
		var district_games: Array = district["games"]
		var block_index: int = 0
		# Cada quarteirão recebe até 4 jogos do bairro.
		for first in range(0, district_games.size(), CityLayout.LOTS_PER_BLOCK):
			var cell: Vector2i = sector.blocks[block_index]
			var block_games := district_games.slice(first, first + CityLayout.LOTS_PER_BLOCK)
			await _build_block(cell, district["id"], block_games)
			_map.add_block(district["id"], cell, block_games.size())
			if not _district_cells.has(district["id"]):
				_district_cells[district["id"]] = [] as Array[Vector2i]
			_district_cells[district["id"]].append(cell)
			if first == 0:
				# O pórtico fica no primeiro quarteirão do bairro (o mais perto da praça).
				_build_gate(cell, district["id"])
			block_index += 1
			built += block_games.size()
			_report_progress("Construindo bairros… %d de %d jogos" % [built, total_games],
					lerpf(0.2, 0.9, float(built) / maxf(total_games, 1.0)))
		# As vagas (o resto da fatia, perto da borda) ganham só o chão.
		for cell in sector.territory:
			if not sector.blocks.has(cell):
				_build_vacant(cell, district["id"])
		await _keep_frame_light()
		# O letreiro vem com o bairro inteiro pronto: ele fica acima dos enfeites
		# altos de todos os quarteirões (a grua de um vizinho alcança a ponta dele).
		_build_district_sign(sector.blocks, district["id"])
	return cells


## O lugar próprio de um bairro (null = ele mora na grade de ruas).
static func _place_of(category_id: String) -> PlaceSpec:
	var profile := Profiles.district(category_id)
	return profile.place if profile != null else null


## A vila do bairro que mora fora da grade (26.5), atrás da mureta, um pedaço por
## vez (null se nenhum bairro desta biblioteca mora fora).
func _build_village(districts: Array[Dictionary], half: float) -> Village:
	for district in districts:
		var place := _place_of(district["id"])
		if place == null:
			continue
		await _keep_frame_light()
		var village := Village.new()
		add_child(village)
		village.setup(place, half, district["id"], BiomeBuilder.biome_of(district["id"]), AppConfig.get_quality())
		village.homes_changed.connect(_update_plaza_friends)
		await _keep_frame_light()
		village.build_next()  # os moradores: a arte deles é pedida antes de as casas subirem
		await _keep_frame_light()
		# As casas têm também jogos da conta, fora do disco: a arte deles ainda não foi pedida.
		GameArt.preload_world_art(village.get_game_ids())
		for app_id: int in village.get_game_ids():
			await _wait_for_art(app_id)
		_report_progress("Construindo a vila…", 0.9)
		while village.build_next():
			await _keep_frame_light()
		_map.set_place(district["id"], village.get_plan())
		_friend_places.append(village.get_friend_place())
		return village
	return null


## Uma vaga: um quarteirão do bairro sem jogo, perto da borda. Fica só o chão
## (calçada e miolo na cor do bairro, ou o do bioma), sem postes nem enfeites.
## O nó se chama Vacant_<bairro>_<x>_<z>.
func _build_vacant(cell: Vector2i, category_id: String) -> void:
	var vacant := Node3D.new()
	vacant.name = "Vacant_%s_%d_%d" % [category_id, cell.x, cell.y]
	add_child(vacant)
	_add_block_ground(vacant, cell, category_id)


## O chão de um quarteirão: o do bioma do bairro, se houver; senão, o da cidade.
func _add_block_ground(parent: Node3D, cell: Vector2i, category_id: String) -> void:
	var biome := BiomeBuilder.biome_of(category_id)
	if biome != null:
		BiomeBuilder.add_block_ground(parent, CityLayout.block_center(cell), biome)
	else:
		CityDecor.add_block_ground(parent, CityLayout.block_center(cell), GameCategories.get_category_color(category_id))


## O setor coberto de cada bairro com bioma (o chão do bioma nas ruas, com
## colisão e passos), os enfeites, e a névoa e o som de fundo de cada um
## (19.1: uma atmosfera por bioma; só a de maior peso fala com o céu).
## Roda depois do metrô e dos prédios: as estações, as portas e os prédios
## ficam livres dos enfeites. Devolve as áreas cobertas de todos.
func _build_biome_covers(districts: Array[Dictionary], half: float, player: Player) -> Array[Rect2]:
	var covered: Array[Rect2] = []
	var inside := Rect2(-half, -half, half * 2.0, half * 2.0)
	for district in districts:
		var biome := BiomeBuilder.biome_of(district["id"])
		if biome == null:
			continue
		# O chão e os enfeites só dentro da mureta; a montanha tem os dela.
		var town: Array[Rect2] = []
		var mountain: Array[Rect2] = []
		for zone in _map.zone_rects(district["id"]):
			(town if inside.encloses(zone) else mountain).append(zone)
		var rects := BiomeBuilder.covered_rects(town, half, biome.cover_streets)
		BiomeBuilder.add_cover(self, district["id"], biome, rects)
		await _keep_frame_light()
		# Os enfeites só mudam ao abrir a cidade (não se refazem na troca da qualidade).
		BiomeBuilder.add_scatter(self, district["id"], biome, town,
				GraphicsQuality.scatter_amount(AppConfig.get_quality()))
		await _keep_frame_light()
		# A névoa e o som de fundo valem também na trilha e no mirante.
		BiomeBuilder.add_atmosphere(self, district["id"], biome, rects + mountain, player, _day_night)
		if biome.cover_streets:
			covered.append_array(rects)
	return covered


## A montanha atrás do primeiro bairro com terreno de fundo (o da fatia no
## norte), um pedaço da malha por vez. A montanha vira zona do bairro (o
## clima, a névoa e o vento valem nela) e a entrada da trilha, um marco no
## mapa. Devolve os vãos que a trilha abre na mureta (nenhum se não houver
## montanha ou ela não couber).
func _build_backdrop(districts: Array[Dictionary], half: float) -> Array[Rect2]:
	for district in districts:
		var biome := BiomeBuilder.biome_of(district["id"])
		if biome == null or biome.backdrop == null:
			continue
		var terrain := BiomeBuilder.add_backdrop(self, district["id"], biome, _sectors[district["id"]], half,
				AppConfig.get_quality(), _place_of(district["id"]))
		if terrain == null:
			return []
		await _keep_frame_light()
		while terrain.find_stops():
			await _keep_frame_light()
		# A clareira do pé da trilha (23.8): o lugar da cabana, reservado antes
		# da montagem (o chão plano, a colisão e a folga dos pinheiros).
		terrain.reserve_trailhead(HomeCabin.yard())
		_backdrop_district = district["id"]
		_backdrop_half = half
		_backdrop_cell = terrain.cell_meters
		await _keep_frame_light()
		while terrain.build_next():
			await _keep_frame_light()
		# O tema pode ter virado cabana com a montanha subindo: ela pediu o portão antes de ele existir.
		terrain.set_trailhead_gate_open(_home_cabin != null)
		await _keep_frame_light()
		# A trilha só existe depois da montagem: aí entram os seus jogos.
		_backdrop_games = district["games"]
		terrain.get_dressing().set_games(_backdrop_games)
		await _keep_frame_light()
		for zone in terrain.get_zone_rects():
			_map.add_zone_rect(district["id"], zone)
		_map.add_landmark("trilha", TrailDressing.SIGN_TEXT, terrain.trail.start,
				GameCategories.get_neon_color(district["id"]))
		return terrain.get_openings()
	return []


## O clima (19.6): o WeatherDirector decide o tempo da cidade toda; aqui
## ficam os que MOSTRAM o tempo. Um por bairro com clima no perfil (a neve da
## montanha), nas zonas dele (quarteirões e vagas, cada uma com meia rua em
## volta, e a montanha); e a chuva da cidade, em todo o resto (as outras ruas,
## a praça e a casa, que ouve a chuva pela janela).
func _build_weather(districts: Array[Dictionary]) -> void:
	var own: Array[Rect2] = []
	for district in districts:
		var profile := Profiles.district(district["id"])
		var zones := _map.zone_rects(district["id"])
		if profile == null or profile.effective_weather() == null or zones.is_empty():
			continue
		_add_weather("DistrictWeather_%s" % district["id"], profile.effective_weather(), zones.duplicate(), [])
		own.append_array(zones)
		await _keep_frame_light()
	_add_weather(CITY_WEATHER_NAME, WeatherSpec.new(), [], own)
	# Os que acabaram de nascer recebem o tempo de agora.
	_weather_director.publish(true)
	_tell_home_weather_kind()


func _add_weather(node_name: String, spec: WeatherSpec, areas: Array[Rect2], exclude: Array[Rect2]) -> void:
	var weather := DistrictWeather.new()
	weather.name = node_name
	weather.spec = spec
	weather.areas = areas
	weather.exclude = exclude
	add_child(weather)


# --- Metrô ----------------------------------------------------------------------

## Estações de metrô: a "Central" na praça e uma por bairro, no quarteirão
## do pórtico (o primeiro do bairro, o mais perto da praça).
## Se alguma porta do bairro ficar a mais de METRO_MAX_WALK metros (pelas
## ruas) da estação mais perto, o bairro ganha outra estação, no quarteirão
## dessa porta, até todas ficarem perto.
func _build_metro(districts: Array[Dictionary], village: Village) -> void:
	var central := _add_metro_stop("Central", Color("F2F4F7"), 0, "Praça", METRO_CENTRAL_SPOT, Vector3(0.0, 0.0, 1.0))
	# Quem chega pelo metrô sai da boca e aparece na saída: nenhum amigo da
	# praça fica nesse caminho.
	_plaza_reserved.append([central.global_position, central.get_exit_transform().origin])
	var portals_by_district: Dictionary[String, Array] = {}
	for node in get_tree().get_nodes_in_group("game_portal"):
		var portal := node as GamePortal
		if portal != null and portal.app_id > 0 and is_ancestor_of(portal):
			var id := GameCategories.get_category_id(portal.app_id)
			if not portals_by_district.has(id):
				portals_by_district[id] = []
			portals_by_district[id].append(portal)

	for i in districts.size():
		var id: String = districts[i]["id"]
		var cells: Array = _district_cells.get(id, [])
		var in_yard := _place_of(id) != null
		if in_yard:
			# O quarteirão do largo junto ao portão. O anel da mureta é o da última célula do
			# território, também quando o bairro está sozinho e fica com o chão todo.
			cells = [Vector2i(0, -CityLayout.ring_of(_sectors[id].territory[-1]))]
		if cells.is_empty():
			continue
		var stop_name := GameCategories.get_category_name(id)
		var neon := GameCategories.get_neon_color(id)
		var stops: Array[TransitStop] = []
		var first: Array = _block_station_spot(cells[0])
		if in_yard:
			first[0].x += METRO_YARD_SIDE
		stops.append(_add_metro_stop(stop_name, neon, (i + 1) * 10, "", first[0], first[1]))
		var portals: Array = portals_by_district.get(id, [])
		while stops.size() < METRO_MAX_PER_DISTRICT and not in_yard:
			var farthest: GamePortal = null
			var farthest_length := METRO_MAX_WALK
			for portal: GamePortal in portals:
				var length := _nearest_stop_walk(stops, portal)
				if length > farthest_length:
					farthest_length = length
					farthest = portal
			if farthest == null:
				break
			var spot: Array = _block_station_spot(_cell_of(farthest.global_position))
			stops.append(_add_metro_stop(stop_name, neon,
					(i + 1) * 10 + stops.size(), "", spot[0], spot[1]))
		_sort_metro_stops(stops, (i + 1) * 10)
		if in_yard and village != null:
			# As casas acendem e apagam com a cidade aberta: a conta desta se refaz.
			_describe_yard_stop(stops[0], village)
			village.homes_changed.connect(_describe_yard_stop.bind(stops[0], village))
			InstallWatch.state_changed.connect(
					func(_app_id: int, _state: InstallWatch.State) -> void: _describe_yard_stop(stops[0], village))
		else:
			_describe_metro_stops(stops, portals)
		await _keep_frame_light()  # com 200 jogos, as contas do metrô pesam: um bairro por vez


## Põe as estações do bairro em ordem de distância da praça (a mais perto
## primeiro): o "order" (que o painel e os atalhos 1-9 seguem) e o nome do nó
## passam a seguir essa ordem. Os nomes são trocados em duas voltas para dois
## irmãos nunca terem o mesmo nome no meio da troca.
func _sort_metro_stops(stops: Array[TransitStop], first_order: int) -> void:
	stops.sort_custom(func(a: TransitStop, b: TransitStop) -> bool:
		return _metro_plaza_distance(a) < _metro_plaza_distance(b))
	for k in stops.size():
		stops[k].name = "MetroSorting_%d" % k
	for k in stops.size():
		stops[k].order = first_order + k
		stops[k].name = "Metro_%d" % stops[k].order


## Distância em linha reta (plano XZ) da estação até a Central.
static func _metro_plaza_distance(stop: TransitStop) -> float:
	return Vector2(stop.position.x - METRO_CENTRAL_SPOT.x, stop.position.z - METRO_CENTRAL_SPOT.z).length()


## A estação do largo da vila: os jogos prontos, nas casas e na estante do castelo. A porta
## apagada não conta: "perto" é o que dá para jogar. O título do bairro diz o mesmo número.
func _describe_yard_stop(stop: TransitStop, village: Village) -> void:
	var count := village.ready_count()
	_map.set_games(village.category_id, count)
	stop.detail = "perto da praça · " + (_games_near(count) if count > 0 else "jogos para instalar")


static func _games_near(count: int) -> String:
	return "%d %s perto" % [count, "jogo" if count == 1 else "jogos"]


## Escreve o "detail" de cada estação do bairro: onde ela fica e quantas portas prontas
## ela atende (as que têm esta estação como a mais perto, andando pelas ruas).
## Cada porta é medida uma vez só, depois que todas as estações existem.
## Como o nome é o mesmo em todas, é o detail que diferencia uma da outra.
## As estações já vêm em ordem de distância: a primeira é a "perto da praça".
## A distância da praça é em linha reta (plano XZ) até a Central, de 10 em 10 m.
func _describe_metro_stops(stops: Array[TransitStop], portals: Array) -> void:
	var served: Array[int] = []
	served.resize(stops.size())
	served.fill(0)
	for portal: GamePortal in portals:
		if portal.get_state() != GamePortal.State.READY:
			continue
		var best := INF
		var best_index := 0
		for k in stops.size():
			var length := _nearest_stop_walk([stops[k]] as Array[TransitStop], portal)
			if length < best:
				best = length
				best_index = k
		served[best_index] += 1
	for k in stops.size():
		var near := _games_near(served[k])
		if k == 0:
			stops[k].detail = "perto da praça · " + near
		else:
			var from_plaza := _metro_plaza_distance(stops[k])
			stops[k].detail = "a ~%d m da praça · %s" % [roundi(from_plaza / 10.0) * 10, near]


## Quanto se anda pelas ruas da estação mais perto (das dadas) até a porta.
static func _nearest_stop_walk(stops: Array[TransitStop], portal: GamePortal) -> float:
	var best := INF
	for stop in stops:
		var points := CityRouteGuide.street_points(stop.get_exit_transform().origin, portal.global_transform)
		var length := 0.0
		for k in points.size() - 1:
			length += points[k].distance_to(points[k + 1])
		best = minf(best, length)
	return best


## Lugar da estação num quarteirão: no vão de 4 m entre os dois prédios da
## rua das portas (a do lado da praça), com a frente na linha das fachadas,
## virada para a rua. A escada desce para dentro do vão: não ocupa a calçada
## e fica longe das portas, dos postes e do pórtico. Devolve [posição, frente].
func _block_station_spot(cell: Vector2i) -> Array:
	var center := CityLayout.block_center(cell)
	var street_z := _door_street_z(cell)
	var side := signf(center.z - street_z)
	var facade := CityLayout.STREET_WIDTH / 2.0 + (CityLayout.LOT_SIZE - BUILDING_FOOTPRINT) / 2.0
	return [Vector3(center.x, 0.0, street_z + side * facade), Vector3(0.0, 0.0, -side)]


## Quarteirão onde fica um ponto do mundo.
static func _cell_of(position: Vector3) -> Vector2i:
	return Vector2i(roundi(position.x / CityLayout.BLOCK_PITCH), roundi(position.z / CityLayout.BLOCK_PITCH))


func _add_metro_stop(stop_name: String, color: Color, order: int, detail: String,
		position: Vector3, front: Vector3) -> TransitStop:
	var stop := MetroEntrance.new()
	stop.name = "Metro_%d" % order
	stop.stop_name = stop_name
	stop.color = color
	stop.order = order
	stop.detail = detail
	stop.position = position
	stop.basis = Basis.looking_at(-front)  # a frente (+Z) da estação aponta para "front"
	add_child(stop)
	_map.add_landmark("metro", stop_name, Vector2(position.x, position.z), color)
	return stop


## Pórtico do bairro: por cima da rua das portas do quarteirão (a do lado da
## praça), na ponta mais perto do centro. Quem vem da praça passa por baixo.
func _build_gate(cell: Vector2i, category_id: String) -> void:
	var sx := _toward_center(cell.x)
	var center_x := CityLayout.block_center(cell).x
	# Um pouco antes da quina, sobre a rua do quarteirão: os pilares não
	# batem no poste da esquina e cada bairro tem o seu trecho de rua.
	var reach := CityLayout.BLOCK_SIZE / 2.0 - GATE_SETBACK
	# Lugares possíveis, do melhor para o pior: rua das portas do lado da praça
	# (ponta perto do centro, depois a outra ponta) e a rua das portas do
	# outro lado. Quarteirões vizinhos podem disputar a mesma esquina.
	var candidates: Array[Vector2] = [
		Vector2(center_x + sx * reach, _door_street_z(cell)),
		Vector2(center_x - sx * reach, _door_street_z(cell)),
		Vector2(center_x + sx * reach, _door_street_z(cell, true)),
	]
	var spot := Vector2.INF
	for candidate in candidates:
		if not _gate_spots.has(candidate):
			spot = candidate
			break
	if spot == Vector2.INF:
		push_warning("O pórtico do bairro %s não coube em nenhuma esquina." % category_id)
		return
	_gate_spots[spot] = true
	_map.set_gate(category_id, spot)
	var gate := DistrictGate.new()
	gate.name = "DistrictGate_%s" % category_id
	gate.setup(GameCategories.get_category_name(category_id).to_upper(),
			GameCategories.get_neon_color(category_id), CityLayout.STREET_WIDTH / 2.0 + 0.3)
	gate.position = Vector3(spot.x, 0.0, spot.y)
	gate.rotation.y = PI / 2.0  # a rua corre de leste a oeste: passa-se por baixo no eixo X
	add_child(gate)


## Letreiro do bairro (néon sobre placa escura, sempre virado para quem olha),
## um só por bairro, em cima do meio do primeiro quarteirão: acima do prédio
## mais alto possível, e também dos enfeites que sobem acima dos telhados nos
## quarteirões do bairro (a grua da Simulação diz até onde vai pelo
## get_top_y). Assim ele aparece de longe, por cima da cidade.
func _build_district_sign(district_cells: Array, category_id: String) -> void:
	if district_cells.is_empty():
		return
	var cell: Vector2i = district_cells[0]
	var district_sign := DistrictSign.new()
	district_sign.name = "DistrictSign_%s" % category_id
	district_sign.setup(GameCategories.get_category_name(category_id).to_upper(),
			GameCategories.get_neon_color(category_id), DISTRICT_SIGN_TEXT_HEIGHT)
	district_sign.position = CityLayout.block_center(cell) + Vector3(0.0, _district_sign_height(district_cells, category_id), 0.0)
	add_child(district_sign)
	_district_signs.append(district_sign)


## A altura do letreiro do bairro: acima do prédio mais alto possível, dos
## enfeites altos dos quarteirões e do marco, se ele ficar nos quarteirões (a
## torre no mirante da montanha fica longe do letreiro e não conta).
func _district_sign_height(district_cells: Array, category_id: String) -> float:
	var top := BuildingVariant.max_total_height()
	for cell: Vector2i in district_cells:
		var props := get_node_or_null("DistrictProps_%s_%d_%d" % [category_id, cell.x, cell.y])
		if props != null and props.has_method("get_top_y"):
			top = maxf(top, props.get_top_y())
	var landmark := get_node_or_null("DistrictLandmark_%s" % category_id) as DistrictLandmark
	if landmark != null:
		var spot := Vector2(landmark.global_position.x, landmark.global_position.z)
		var half_block := CityLayout.BLOCK_SIZE / 2.0
		for cell: Vector2i in district_cells:
			var center := CityLayout.block_center(cell)
			if absf(spot.x - center.x) <= half_block and absf(spot.y - center.z) <= half_block:
				top = maxf(top, landmark.get_top_y())
				break
	return top + DISTRICT_SIGN_CLEARANCE


## O marco alto do bairro (torre, roda-gigante...), se o perfil tiver um
## "landmark_script": em cima do prédio mais alto do quarteirão do pórtico.
## Com "anchor" (15.10), no chão, nesse ponto. Sem âncora, o bairro sem prédio
## (arcos) ou com montanha fica para _build_anchored_landmarks. null = sem marco.
func _build_landmark(category_id: String, buildings: Array[CityBuilding],
		anchor: Vector3 = Vector3.INF) -> DistrictLandmark:
	var profile := Profiles.district(category_id)
	if profile == null or profile.landmark_script.is_empty():
		return null
	if not anchor.is_finite() and (buildings.is_empty() or _has_backdrop(category_id)):
		return null
	var script := load(profile.landmark_script) as GDScript
	var landmark := script.new() as DistrictLandmark if script != null else null
	if landmark == null:
		push_warning("O marco %s do bairro %s não carregou." % [profile.landmark_script, category_id])
		return null
	landmark.name = "DistrictLandmark_%s" % category_id
	landmark.category_id = category_id
	landmark.buildings = buildings
	landmark.anchor = anchor
	landmark.level = district_level(category_id)  # 19.10: o marco cresce com as horas
	add_child(landmark)
	return landmark


## O bairro tem montanha de fundo no bioma (a torre dele vai para o mirante)?
static func _has_backdrop(category_id: String) -> bool:
	var biome := BiomeBuilder.biome_of(category_id)
	return biome != null and biome.backdrop != null


## Os marcos que não ficam num telhado (15.10): no mirante da montanha do
## bairro (BackdropTerrain.tower_spot) ou, sem montanha (ela não coube),
## no meio do primeiro quarteirão, o do pórtico. Quando o marco fica nos
## quarteirões, o letreiro do bairro sobe para ficar acima dele.
func _build_anchored_landmarks(districts: Array[Dictionary]) -> void:
	for district in districts:
		var id: String = district["id"]
		var terrain := get_node_or_null("BackdropTerrain_%s" % id) as BackdropTerrain
		if (terrain == null and not _district_cells.has(id)) or get_node_or_null("DistrictLandmark_%s" % id) != null:
			continue
		var anchor := terrain.tower_spot() if terrain != null else CityLayout.block_center(_district_cells[id][0])
		if _build_landmark(id, [] as Array[CityBuilding], anchor) == null:
			continue
		var district_sign := get_node_or_null("DistrictSign_%s" % id) as Node3D
		if district_sign != null:
			district_sign.position.y = _district_sign_height(_sectors[id].blocks, id)


## Placa de rua no poste da esquina do quarteirão mais perto da praça,
## virada para a rua das portas, com a seta apontando para o quarteirão.
func _build_street_sign(cell: Vector2i, category_id: String) -> void:
	var sx := _toward_center(cell.x)
	var street_z := _door_street_z(cell)
	var center := CityLayout.block_center(cell)
	var sz := signf(street_z - center.z)  # de que lado do quarteirão fica essa rua
	var corner := CityLayout.BLOCK_SIZE / 2.0 - 0.7  # onde ficam os postes
	var street_sign := StreetSign.new()
	# Quem lê está na rua (lado sz) olhando para o poste: a direita dele é sz*X.
	# O quarteirão fica para o lado -sx a partir do poste.
	street_sign.setup(GameCategories.get_category_name(category_id).split(" e ")[0].to_upper(),
			GameCategories.get_neon_color(category_id), -sx * sz > 0.0)
	street_sign.position = center + Vector3(sx * corner, 0.0, sz * (corner + 0.12))
	street_sign.rotation.y = 0.0 if sz > 0.0 else PI
	add_child(street_sign)


## A rua das portas de um quarteirão mais perto do centro (as portas olham
## para norte e para sul; empate: a do norte). far = true: a outra.
func _door_street_z(cell: Vector2i, far: bool = false) -> float:
	var north := (cell.y - 0.5) * CityLayout.BLOCK_PITCH
	var south := (cell.y + 0.5) * CityLayout.BLOCK_PITCH
	var near_north := absf(north) <= absf(south)
	return north if near_north != far else south


## Para que lado (-1 ou +1) fica o centro da cidade nesse eixo (0 = oeste).
static func _toward_center(value: int) -> float:
	if value > 0:
		return -1.0
	return 1.0 if value < 0 else -1.0


func _build_block(cell: Vector2i, category_id: String, block_games: Array) -> void:
	var center := CityLayout.block_center(cell)
	var biome := BiomeBuilder.biome_of(category_id)

	# Calçada em volta e o miolo do quarteirão (na cor do bairro, ou o chão do
	# bioma); postes nos cantos.
	_add_block_ground(self, cell, category_id)
	CityDecor.add_block_lights(self, center, biome.street_light_scale if biome != null else 1.0)
	await _keep_frame_light()

	_build_street_sign(cell, category_id)

	# Prédios nos terrenos; o que sobrar vira pracinha (no bioma, fica o chão dele).
	var lots := CityLayout.lots_facing_center_first(cell)
	# Os enfeites só recebem as cascas que são prédios (eles usam a fachada,
	# o cartaz e o néon do prédio).
	var buildings: Array[CityBuilding] = []
	for i in lots.size():
		var lot := CityLayout.lot_transform(cell, lots[i])
		if i < block_games.size():
			await _wait_for_art(block_games[i].app_id)
			var shell := _build_game_building(lot, block_games[i], category_id)
			if shell is CityBuilding:
				buildings.append(shell)
			await _keep_frame_light()  # um prédio (com as capas) pesa: divide os quadros
		elif biome == null:
			CityDecor.add_park(self, lot)
	# O elemento que dá cara ao bairro (telões, letreiros...), se houver.
	DistrictProps.decorate(self, category_id, cell, buildings)
	# O marco do bairro fica no primeiro quarteirão (o do pórtico).
	if not _district_cells.has(category_id):
		_build_landmark(category_id, buildings)
	await _keep_frame_light()


## A porta de um jogo num terreno: a casca que o perfil do bairro pede
## ("building" = prédio, o padrão; "arch" = arco). O nó se chama sempre
## Building_<app_id>, qualquer que seja a casca.
func _build_game_building(lot: Transform3D, game: SteamGame, category_id: String) -> PortalShell:
	# Sorteio com "semente" = app_id: o mesmo jogo tem sempre o mesmo prédio
	# (andares, recuo, janelas etc.: veja BuildingVariant).
	var profile := Profiles.district(category_id)
	var variant := BuildingVariant.from_app_id(game.app_id, profile.floor_weights if profile != null else PackedFloat32Array())
	var kind := profile.effective_shell() if profile != null else "building"
	var shell_script: GDScript = _shells.get(kind, CityBuilding)

	var shell := shell_script.new() as PortalShell
	shell.name = "Building_%d" % game.app_id
	shell.game = game
	shell.category_id = category_id
	shell.size = Vector3(BUILDING_FOOTPRINT, variant.body_height(), BUILDING_FOOTPRINT)
	shell.accent_color = GameCategories.get_category_color(category_id)
	if shell is CityBuilding:
		shell.variant = variant
	var biome := BiomeBuilder.biome_of(category_id)
	if biome != null:
		BiomeBuilder.dress_shell(shell, biome)  # a pedra do bioma (arcos com neve por cima)
	shell.transform = lot
	add_child(shell)
	return shell


# --- Céu, chão e muros -------------------------------------------------------

## Céu, sol e o relógio de dia e noite. O céu é o de fotos (três HDRI
## misturadas) ou o do addon Sky3D, pela opção Céu do menu (veja _apply_sky).
func _build_environment() -> void:
	var sky_material := ShaderMaterial.new()
	sky_material.shader = SKY_SHADER
	sky_material.set_shader_parameter("day_sky", SKY_DAY)
	sky_material.set_shader_parameter("sunset_sky", SKY_SUNSET)
	sky_material.set_shader_parameter("sunset_gain", SKY_SUNSET_GAIN)
	sky_material.set_shader_parameter("night_sky", SKY_NIGHT)
	_photo_sky = Sky.new()
	_photo_sky.sky_material = sky_material

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX  # cores mais "de cinema"
	env.glow_enabled = true      # faz o néon e as luzes brilharem
	env.glow_hdr_threshold = 1.0
	env.ssao_enabled = true      # sombrinhas nos cantos: dá "peso" aos objetos
	env.ssr_enabled = true       # reflexos na tela: vidro e asfalto molhado
	env.fog_enabled = true       # neblina leve (o DayNight ajusta a densidade)
	env.fog_sky_affect = 0.15  # o DayNight sobe à noite (céu azul-noite)
	# Névoa volumétrica: densidade 0 no ar; só aparece dentro de FogVolumes
	# (ex.: névoa baixa do bairro Terror). O céu e as luzes iluminam ela.
	env.volumetric_fog_density = 0.0
	env.volumetric_fog_length = 110.0
	env.volumetric_fog_ambient_inject = 0.8
	# Qualidade escolhida no menu de pausa (Leve/Média/Alta) liga ou desliga
	# os efeitos caros; troca na hora se o menu mudar.
	_environment = env
	GraphicsQuality.apply_to_environment(env, AppConfig.get_quality())
	_apply_color_lut()
	AppConfig.settings_changed.connect(_on_settings_changed)

	_day_night = DayNight.new()
	_day_night.environment = env
	_day_night.camera_attributes = _build_camera_attributes()
	_day_night.sunset_glow_u = SKY_SUNSET_GLOW_U
	_apply_sky(AppConfig.get_sky())
	add_child(_day_night)
	# O tempo vem logo depois do relógio: o céu já abre com ele.
	_weather_director = WeatherDirector.new()
	_weather_director.name = "WeatherDirector"
	_weather_director.day_night = _day_night
	add_child(_weather_director)


## O tom de cor da cidade (Fase 22.3): o LUT do perfil do mundo, só na Alta e
## na Média (GraphicsQuality.cinema_light); na Leve, nenhum, como antes da
## fase. Roda na montagem e na troca de qualidade pelo menu, nunca por hora:
## trocar o LUT troca a variante do shader e daria um tranco. O ajuste de cor
## (adjustment_enabled) já fica sempre ligado pelo DayNight. O Environment é
## o mesmo nos dois céus, então trocar o céu não mexe no LUT. A casa usa o
## mesmo (Fase 23.5: um ambiente só), e o retrato da janela também.
func _apply_color_lut() -> void:
	var on := GraphicsQuality.cinema_light(AppConfig.get_quality())
	_environment.adjustment_color_correction = Profiles.world().color_lut if on else null


## Os atributos de câmera da cidade (Fase 22.2): a exposição automática, o
## "olho" que se acostuma com a claridade. Ligada na Alta e na Média; o
## DayNight a liga e desliga com a qualidade e escreve o brilho de cada hora.
## Os mesmos atributos vão no WorldEnvironment dos dois céus (_apply_sky).
func _build_camera_attributes() -> CameraAttributesPractical:
	var attributes := CameraAttributesPractical.new()
	attributes.auto_exposure_enabled = GraphicsQuality.cinema_light(AppConfig.get_quality())
	attributes.auto_exposure_min_sensitivity = DayNight.AUTO_EXPOSURE_MIN_SENSITIVITY
	attributes.auto_exposure_max_sensitivity = DayNight.AUTO_EXPOSURE_MAX_SENSITIVITY
	attributes.auto_exposure_speed = DayNight.AUTO_EXPOSURE_SPEED
	return attributes


## Monta o céu escolhido (e desmonta o outro, se a opção mudou com o hub aberto).
## O Environment e os atributos de câmera são os mesmos nos dois: neblina,
## efeitos, qualidade e exposição automática não mudam.
func _apply_sky(mode: String) -> void:
	for old: Node in [_world_env, _sun, _sky3d, _moonlight]:
		if old != null:
			remove_child(old)  # sai já, para não haver dois céus num quadro
			old.queue_free()
	_world_env = null
	_sun = null
	_sky3d = null
	_moonlight = null
	_day_night.sky_material = null
	_day_night.sun = null
	_day_night.sky3d = null
	_day_night.moonlight = null

	if mode == "sky3d":
		_environment.sky = null  # vazio: o Sky3D cria o céu dele
		_sky3d = Sky3D.new()
		_sky3d.name = "Sky3D"
		# set_environment, e não "environment =": o Sky3D só aceita a troca
		# de Environment depois de entrar na cena.
		_sky3d.set_environment(_environment)
		# Antes do add_child: ao entrar na cena, o Sky3D cria atributos dele
		# se encontrar o campo vazio.
		_sky3d.camera_attributes = _day_night.camera_attributes
		add_child(_sky3d)
		_sky3d.game_time_enabled = false  # quem anda com a hora é o DayNight
		_sky3d.fog_enabled = false        # a neblina continua a do DayNight
		# À noite, menos luz do céu (quase preto) e mais luz ambiente; lua mais forte.
		_sky3d.night_sky_contribution = 0.4
		_sky3d.moon_energy = 0.45
		_set_sky3d_place(_sky3d.tod)
		for light in _sky_lights():
			_setup_sky_light(light)
		# O luar (Fase 17.5): a lua do Sky3D segue o céu de verdade e muitas
		# noites está abaixo do horizonte; o DayNight regula esta luz para a
		# noite nunca ficar sem lua. Sem sombra: é barata.
		_moonlight = DirectionalLight3D.new()
		_moonlight.name = "Moonlight"
		_moonlight.shadow_enabled = false
		_moonlight.visible = false
		_setup_sky_light(_moonlight)
		add_child(_moonlight)
		_day_night.moonlight = _moonlight
		_day_night.sky3d = _sky3d
	else:
		_environment.sky = _photo_sky
		_environment.ambient_light_sky_contribution = 1.0  # o Sky3D mexe nela
		_world_env = WorldEnvironment.new()
		_world_env.environment = _environment
		_world_env.camera_attributes = _day_night.camera_attributes
		add_child(_world_env)
		_sun = DirectionalLight3D.new()
		_sun.name = "Sun"
		_sun.shadow_enabled = true
		_setup_sky_light(_sun)
		add_child(_sun)
		_day_night.sky_material = _photo_sky.sky_material
		_day_night.sun = _sun
	if _day_night.is_inside_tree():
		_day_night.update_now()


## O sol e a lua do céu atual (no céu de fotos, é uma luz só).
func _sky_lights() -> Array[DirectionalLight3D]:
	if _sky3d != null:
		return [_sky3d.sun, _sky3d.moon]
	if _sun != null:
		return [_sun]
	return []


## Toda luz do céu: sombra conforme a qualidade (mais curta na Leve) e sem
## entrar na casa nem no corpo do jogador em casa (Fase 20.3: o de primeira
## pessoa e o do espelho, que ficam "dentro de casa").
func _setup_sky_light(light: DirectionalLight3D) -> void:
	GraphicsQuality.apply_to_sun(light, AppConfig.get_quality())
	light.light_cull_mask &= ~Home.INTERIOR_LAYER_MASK
	light.light_cull_mask &= ~AvatarBody.indoor_layers()


## Onde e quando fica a cidade, para o Sky3D pôr o sol, a lua (com a fase
## certa) e as estrelas: Brasil (latitude de São Paulo) e a data do PC. A
## longitude acompanha o fuso (-3 h × 15°), e o sol fica no alto ao meio-dia.
func _set_sky3d_place(tod: TimeOfDay) -> void:
	tod.latitude = deg_to_rad(-23.5)
	tod.longitude = deg_to_rad(-45.0)
	tod.utc = -3.0
	var today := Time.get_date_dict_from_system()
	tod.year = today["year"]
	tod.month = today["month"]
	tod.day = today["day"]


## O fundo da cidade (vento e trânsito ao longe): um loop 2D, sem posição, no
## canal "Ambiente", vindo do perfil do mundo. Em casa o canal fica abafado.
func _build_ambience_bed() -> void:
	var spec := Profiles.world().ambience_bed
	if spec == null or spec.files.is_empty():
		return
	var player := AudioStreamPlayer.new()
	player.name = "AmbienceBed"
	player.stream = AmbientEmitter.looping(load(spec.files[0]))
	player.bus = &"Ambiente"
	player.volume_db = spec.volume_db
	# A atmosfera do bioma (BiomeAtmosphere) acha o fundo por este grupo para abaixá-lo.
	player.add_to_group(&"city_ambience_bed")
	add_child(player)
	player.play()
	_ambience_bed = player


func get_ambience_bed() -> AudioStreamPlayer:
	return _ambience_bed


# --- Casa ----------------------------------------------------------------------

## A casa mora no endereço do tema (23.2). Ela monta antes de a biblioteca ser
## lida, então nasce no endereço provisório: a torre virada para o norte (a
## cidade ainda não sabe onde fica a montanha). Quando sabe, _place_home a leva.
## Na torre (23.4), a cidade monta o prédio por fora em volta da sala (a
## HomeTower): quem sai de casa passa pela porta da rua, desce de elevador e
## sai no saguão, sem viagem. O sol da cidade não ilumina dentro.
func _build_home() -> void:
	_home = Home.new()
	_home.name = "Home"
	add_child(_home)
	# As placas dos bairros ficam de 40 a 51 m, no meio da vista da janela (a
	# 30 m): quem está em casa não as vê, nem o retrato (Fase 23.5).
	_home.outside_hidden_layers = DistrictSign.RENDER_LAYER_MASK
	# O sol da cidade não entra em casa (veja _setup_sky_light): o sol falso da
	# casa entra pela janela na direção do de verdade, a cada passo do relógio.
	_day_night.hour_applied.connect(_tell_home_sun)
	_tell_home_sun()
	_home.moved.connect(_on_home_moved)
	# Tema novo (o config.cfg ou a visita): talvez outro endereço.
	_home.choices_changed.connect(_place_home.bind(true))
	var front_door := _home.get_front_door()
	front_door.detail = FRONT_DOOR_DETAIL
	front_door.travel_message = "Praça"
	# O endereço provisório (a casa avisa moved: a torre aparece, e a porta e o
	# marco do mapa leem o lugar).
	_place_home()


func get_home() -> Home:
	return _home


## Diz à casa para onde andam os raios do sol de agora (o do céu escolhido; no
## céu de fotos, à noite, é a "lua", e a casa apaga o sol falso pela hora).
func _tell_home_sun() -> void:
	var lights := _sky_lights()
	if _home == null or lights.is_empty() or lights[0] == null or not lights[0].is_inside_tree():
		return
	_home.set_sun_direction(-lights[0].global_basis.z)


## ONDE A CASA MORA (Fase 23.2): o lugar do endereço "kind" nesta cidade, agora
## (a origem da casa, no chão da sala, e para onde a janela olha, o -Z). Tipo
## desconhecido, vazio, ou sem lugar (a trilha sem montanha) = a torre.
func home_address(kind: String) -> Transform3D:
	var spot: Variant = null
	if _home_addresses.has(kind):
		spot = call(_home_addresses[kind])
	if spot == null:
		spot = call(_home_addresses[DEFAULT_HOME_ADDRESS])
	return spot


## A torre: o canto da praça oposto à montanha, com a janela olhando para ela.
## Sem montanha, o canto sudoeste, olhando o norte.
func _tower_home_address() -> Variant:
	var toward := _toward_mountain()
	var corner := tower_corner(toward)
	var spot := Vector3(corner.x * HOME_TOWER_CORNER, HOME_TOWER_FLOOR, corner.y * HOME_TOWER_CORNER)
	# Girar em Y leva o -Z (a janela) para "toward".
	return Transform3D(Basis(Vector3.UP, atan2(-toward.x, -toward.y)), spot)


## O canto da torre (os sinais de x e z), visto de "toward" (a direção da
## montanha no chão, Vector2(x, z)): o canto oposto a ela. O canto da estação
## Central (o quadrante de METRO_CENTRAL_SPOT) fica para a estação; nesse caso,
## a torre vai para o canto vizinho mais longe da montanha.
static func tower_corner(toward: Vector2) -> Vector2:
	var corner := Vector2(-signf(toward.x) if absf(toward.x) > 0.01 else -1.0,
			-signf(toward.y) if absf(toward.y) > 0.01 else 1.0)
	var metro := Vector2(signf(METRO_CENTRAL_SPOT.x), signf(METRO_CENTRAL_SPOT.z))
	if corner != metro:
		return corner
	var turn_x := Vector2(-corner.x, corner.y)
	var turn_z := Vector2(corner.x, -corner.y)
	return turn_x if turn_x.dot(toward) <= turn_z.dot(toward) else turn_z


## O canto da torre nesta cidade, agora (com ou sem a torre).
func _tower_corner() -> Vector2:
	return tower_corner(_toward_mountain())


## A trilha: o pé da trilha da montanha (a montanha oferece o lugar). Sem
## montanha, null (a casa vai para a torre).
## 23.8: a montanha reserva ali uma clareira para a cabana (HomeCabin.yard),
## e o chão da sala fica HomeCabin.FLOOR_LIFT acima da neve dela.
func _trail_home_address() -> Variant:
	var terrain := _backdrop_terrain()
	if terrain == null or not terrain.has_trailhead():
		return null
	var spot := terrain.trailhead_spot()
	spot.origin.y += HomeCabin.FLOOR_LIFT
	return spot


## A montanha de agora (null sem montanha, ou antes de ela existir).
func _backdrop_terrain() -> BackdropTerrain:
	if _backdrop_district.is_empty():
		return null
	return get_node_or_null("BackdropTerrain_%s" % _backdrop_district) as BackdropTerrain


## Para onde fica a montanha, vista do centro da praça (no chão, Vector2(x, z),
## de tamanho 1): a direção da torre do mirante. Sem montanha (ou com a torre a
## menos de 1 m do centro), o norte.
func _toward_mountain() -> Vector2:
	var terrain := _backdrop_terrain()
	if terrain != null:
		var tower := terrain.tower_spot()
		if Vector2(tower.x, tower.z).length() > 1.0:
			return Vector2(tower.x, tower.z).normalized()
	return Vector2(0.0, -1.0)


## A casa vai ao endereço do tema dela (todas as portas de entrada passam por
## aqui: a abertura, a troca de tema, a visita e a montanha refeita). Quem move
## é a casa (Home.move_to), levando junto quem está dentro; a cidade nunca move
## o jogador por causa da casa. Com "fade_if_inside" (a troca de tema e a
## visita) e o jogador dentro, a tela escurece (HOME_MOVE_FADE), a casa muda de
## lugar e a tela clareia: a vista da janela não pula (Pronto para VR). Uma
## troca no meio do escurecer é lida no fim dele.
func _place_home(fade_if_inside: bool = false) -> void:
	if _home == null or _home_fading:
		return
	var target := home_address(_home.get_profile().address)
	if _home.global_transform.is_equal_approx(target):
		return
	var player := get_tree().get_first_node_in_group("player") as Player
	var inside := player != null and _home.holds(player.global_position)
	if not fade_if_inside or player == null or player.is_traveling() or not (inside or _is_at_doorstep(player)):
		_home.move_to(target)
		return
	_home_fading = true
	ScreenFade.fade_out(HOME_MOVE_FADE)
	await get_tree().create_timer(HOME_MOVE_FADE).timeout
	_home_fading = false
	# A vista da janela pula com a tela toda preta (o fim do escurecer).
	ScreenFade.set_amount(1.0)
	# Quem estava no patamar da torre (ou na cabine de cima) ou no quintal da
	# cabana não está na sala, e o patamar (ou a saída do quintal) vai embora com
	# a casa: ele entra em casa, no escuro (23.4 e 23.8). É o caso de quem sai
	# pela porta da cabana de um amigo e encerra a visita.
	var at_doorstep := _is_at_doorstep(player)
	_home.move_to(home_address(_home.get_profile().address))
	if at_doorstep and not player.is_traveling():
		player.teleport_to(_home.get_spawn_transform())
	# Uma viagem que começou no escuro clareia sozinha, no fim dela.
	if not player.is_traveling():
		ScreenFade.fade_in(HOME_MOVE_FADE)


## O jogador está fora da sala, mas num lugar que só existe com a casa ali: no
## alto da torre (o patamar ou a cabine de cima) ou no quintal da cabana?
func _is_at_doorstep(player: Node3D) -> bool:
	if player == null:
		return false
	return (_home_tower != null and _home_tower.holds_upper(player.global_position)) \
			or (_home_cabin != null and _home_cabin.holds_yard(player.global_position))


## A casa mudou de lugar (Home.moved): a torre vem, vai ou muda de canto junto,
## e quem guarda um lugar da casa lê de novo.
func _on_home_moved() -> void:
	_sync_home_tower()
	_sync_home_cabin()
	_publish_home_place()
	_tell_home_weather_kind()


## Diz à casa o que cai no endereço dela (o tipo do DistrictWeather que cobre o
## lugar: neve na zona do RPG, garoa no resto). Só o tipo viaja; a força segue
## pelo grupo, como sempre, e a casa não conhece o bioma (Fase 23.9).
func _tell_home_weather_kind() -> void:
	if _home == null:
		return
	var here := Vector2(_home.global_position.x, _home.global_position.z)
	var kind := "garoa"
	for child in get_children():
		if child is DistrictWeather and (child as DistrictWeather).covers_point(here):
			kind = (child as DistrictWeather).current_kind()
			break
	_home.set_weather_kind(kind)


## A TORRE DA CASA (23.4) existe só com a casa no endereço "torre", e em volta
## dela. Mudou o lugar, a torre é refeita; saiu da torre, ela sai (e a floreira
## do canto volta).
func _sync_home_tower() -> void:
	var in_tower: bool = _home.global_transform.is_equal_approx(_tower_home_address())
	if _home_tower != null and (not in_tower or not _home_tower.home_place.is_equal_approx(_home.global_transform)):
		remove_child(_home_tower)
		_home_tower.queue_free()
		_home_tower = null
		for segment in _tower_reserved:
			_plaza_reserved.erase(segment)
		_tower_reserved.clear()
	if in_tower and _home_tower == null:
		_home_tower = HomeTower.new()
		_home_tower.name = "HomeTower"
		_home_tower.home_place = _home.global_transform
		add_child(_home_tower)
		_home_tower.set_night(_day_night.get_night())
		_home_tower.set_windows(_day_night.get_windows())
		_tower_reserved = _home_tower.reserved_segments()
		_plaza_reserved.append_array(_tower_reserved)
	_sync_plaza_planter()
	_refresh_home_locks()
	if _is_ready:
		_update_plaza_friends()


## A CABANA POR FORA (23.8) existe só com a casa no endereço "trilha", em volta
## dela e em cima da clareira da montanha de agora. Mudou o lugar, ou a
## montanha foi refeita, a cabana é refeita; saiu da trilha, ela sai (e o
## portão da trilha fecha). Com a cabana, a caixa da chuva da sala desce até
## embaixo do telhado dela.
func _sync_home_cabin() -> void:
	var terrain := _backdrop_terrain()
	var address: Variant = _trail_home_address()
	var here: bool = address != null and _home.global_transform.is_equal_approx(address)
	if _home_cabin != null and (not here or _home_cabin.terrain != terrain
			or not _home_cabin.home_place.is_equal_approx(_home.global_transform)):
		remove_child(_home_cabin)
		_home_cabin.queue_free()
		_home_cabin = null
		if terrain != null:
			terrain.set_trailhead_gate_open(false)
	if here and _home_cabin == null:
		_home_cabin = HomeCabin.new()
		_home_cabin.name = "HomeCabin"
		_home_cabin.home_place = _home.global_transform
		_home_cabin.terrain = terrain
		add_child(_home_cabin)
		terrain.set_trailhead_gate_open(true)
		_home_cabin.set_night(_day_night.get_night())
	_home.set_rain_roof_top(HomeCabin.ROOM_RAIN_TOP if _home_cabin != null else -1.0)


## Os caminhos depois do castelo, para a rota (26.9): [a trilha, do pé para cima; o da
## cabana, da escada até a trilha]. Vazios sem a montanha ou sem a cabana.
func _ways_behind_village() -> Array[PackedVector3Array]:
	var terrain := _backdrop_terrain()
	return [terrain.trail_world_points() if terrain != null else PackedVector3Array(),
			_home_cabin.get_path_points() if _home_cabin != null else PackedVector3Array()]


## A cabana da casa por fora (null fora do endereço "trilha").
func get_home_cabin() -> HomeCabin:
	return _home_cabin


## A floreira do canto da torre: fora da cena com a torre lá, de volta sem ela.
## A floreira solta fica fora da árvore enquanto a torre existe: ninguém a
## libera sozinho, então a cidade a libera quando é apagada.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _tower_planter != null and _tower_planter.get_parent() == null:
		_tower_planter.free()


func _sync_plaza_planter() -> void:
	if _tower_planter == null:
		return
	var want := _home_tower == null
	if want and _tower_planter.get_parent() == null:
		add_child(_tower_planter)
	elif not want and _tower_planter.get_parent() == self:
		remove_child(_tower_planter)


## Quem guarda um lugar da casa lê de novo: o marco "Casa" do mapa fica na
## entrada do saguão da torre (de onde se chega em casa andando) ou, fora da
## torre, na porta da rua da casa; e a porta da rua diz para que lugar da praça
## ela dá (a viagem "Praça" do mural de amigos).
func _publish_home_place() -> void:
	var front_door := _home.get_front_door()
	var mark := front_door.global_position
	if _home_tower != null:
		var entrance := _home_tower.get_entrance()
		mark = entrance.origin
		var ahead := entrance.origin - entrance.basis.z * TOWER_ARRIVAL_AHEAD + Vector3.UP * 0.1
		front_door.set_destination(Transform3D(entrance.basis, ahead))
	else:
		front_door.set_destination(Transform3D(Basis.IDENTITY, PLAYER_SPAWN))
	if _map != null:
		_map.set_landmark("home", "Casa", Vector2(mark.x, mark.z), HomeTower.NEON_COLOR)


## A torre da casa (null fora do endereço "torre").
func get_home_tower() -> HomeTower:
	return _home_tower


func _build_ground_and_walls(half: float, openings: Array[Rect2] = []) -> void:
	# Chão com colisão (cor de asfalto: o que não é quarteirão vira rua).
	var ground := CSGBox3D.new()
	ground.name = "Ground"
	ground.size = Vector3(half * 2.0, 1.0, half * 2.0)
	ground.position = Vector3(0.0, -0.5, 0.0)
	# Asfalto realista (ambientCG, CC0), repetido a cada 6 m.
	_asphalt = CityDecor.asphalt_material()
	ground.material = _asphalt
	ground.use_collision = true
	add_child(ground)

	# Mureta com grade nas bordas (baixa: deixa ver o horizonte) e uma barreira
	# invisível para ninguém pular para fora do mapa. Os vãos (a trilha da
	# montanha) ficam sem mureta, sem barreira e sem grade.
	var y := BORDER_WALL_HEIGHT / 2.0
	for side in _border_sides(half):
		for span in _wall_spans(half, side, openings):
			var center := _border_point(side, (span.x + span.y) / 2.0)
			var length := span.y - span.x
			var along_x := is_zero_approx(side.x)
			var wall_size := Vector3(length if along_x else 0.6, BORDER_WALL_HEIGHT, 0.6 if along_x else length)
			_add_wall(center + Vector3(0.0, y, 0.0), wall_size)
			_add_barrier(center, Vector3(wall_size.x, BORDER_BARRIER_HEIGHT, wall_size.z))
	_add_railing(half, openings)

	# O horizonte: anel de silhuetas a 400 m e o chão escuro até lá.
	var skyline := CitySkyline.new()
	skyline.name = "Skyline"
	skyline.environment = _environment
	add_child(skyline)
	# A montanha atrás da vila passa dos 400 m (26.5): o anel inteiro cresce até
	# ficar atrás dela. Da praça, as silhuetas têm o mesmo tamanho.
	var terrain := _backdrop_terrain()
	if terrain != null:
		skyline.scale = Vector3.ONE * maxf(1.0, terrain.field.outer_radius / CitySkyline.RADIUS)


# --- Torre do relógio ----------------------------------------------------------

## A torre do meio do chafariz: marca a hora da cidade e vira um ponto nos mapas.
func _build_clock_tower() -> void:
	var tower := PlazaClockTower.new()
	tower.name = "ClockTower"
	tower.day_night = _day_night
	add_child(tower)
	_map.add_landmark("marco", "Torre do relógio", Vector2.ZERO, PlazaClockTower.NEON_COLOR)


# --- Amigos na praça ---------------------------------------------------------

## Amigos online que NÃO têm outro lugar na cidade (sem jogar, ou jogando algo que não está
## aqui) ficam em volta do chafariz. Quem joga aparece na porta do jogo, mesmo apagada, ou ao
## lado da estante do castelo.
func _update_plaza_friends() -> void:
	var here: Array[SteamFriend] = FriendsService.get_online_friends().filter(func(friend: SteamFriend) -> bool:
			return friend.game_id <= 0 or not GameLauncher.has_door(friend.game_id))
	_plaza_friends = FriendNpc.refresh(self, _plaza_friends, here)
	for i in here.size():
		var npc := _plaza_friends[i]
		npc.position = _plaza_friend_position(i, here.size())
		# Virado para o chafariz, como quem conversa em roda (o personagem olha para +Z).
		npc.rotation.y = atan2(-npc.position.x, -npc.position.z)


## Posição do amigo número "index" em volta do chafariz. O primeiro fica ao
## norte (de frente para quem nasce na praça) e os seguintes se alternam para
## os dois lados; o lado sul, perto de onde o jogador nasce, é o último a encher.
## Se não couber, abre um círculo maior.
## Um ponto reservado no caminho (veja _plaza_reserved): o amigo anda um pouco
## pela roda até sair de cima dele.
func _plaza_friend_position(index: int, total: int) -> Vector3:
	var ring := floori(index / float(PLAZA_FRIENDS_PER_RING))
	var in_ring := index % PLAZA_FRIENDS_PER_RING
	var count_in_ring := mini(PLAZA_FRIENDS_PER_RING, total - ring * PLAZA_FRIENDS_PER_RING)
	var step := TAU / float(maxi(count_in_ring, 6))
	# 0, +1, -1, +2, -2... passos a partir do norte.
	var steps_from_north := ceili(in_ring / 2.0) * (1 if in_ring % 2 == 1 else -1)
	var angle := steps_from_north * step
	var radius := PLAZA_FRIEND_RADIUS + ring * PLAZA_FRIEND_RING_STEP
	var spot := Vector3(sin(angle) * radius, CityDecor.PLAZA_TOP, -cos(angle) * radius)
	for attempt in 8:
		if not _is_plaza_reserved(spot):
			break
		angle += PLAZA_FRIEND_CLEARANCE / radius  # ~2 m pela roda
		spot = Vector3(sin(angle) * radius, CityDecor.PLAZA_TOP, -cos(angle) * radius)
	return spot


## Os lugares por onde os amigos passeiam. A praça é sempre o primeiro; a vila só existe com RPGs.
## São os mesmos até a cidade ser montada de novo.
func get_friend_places() -> Array[FriendPlace]:
	return _friend_places


func _is_plaza_reserved(spot: Vector3) -> bool:
	var point := Vector2(spot.x, spot.z)
	for reserved in _plaza_reserved:
		var from := Vector2(reserved[0].x, reserved[0].z)
		var to := Vector2(reserved[1].x, reserved[1].z)
		var closest := Geometry2D.get_closest_point_to_segment(point, from, to)
		if point.distance_to(closest) < PLAZA_FRIEND_CLEARANCE:
			return true
	return false


# --- Jogador e avisos --------------------------------------------------------

func _spawn_player() -> Player:
	var player := PLAYER_SCENE.instantiate() as Player
	player.position = PLAYER_SPAWN
	add_child(player)
	return player


func _show_startup_messages(player: Player, games: Array[SteamGame]) -> void:
	var hud := player.get_hud()
	if not AppConfig.load_problem.is_empty():
		hud.show_report(AppConfig.load_problem, Toast.Kind.ERROR)
	var empty_reason := empty_city_reason(SteamLibrary.get_steam_path(), _sectors.size())
	if not empty_reason.is_empty():
		var no_steam := SteamLibrary.get_steam_path().is_empty()
		hud.show_message(empty_reason[0], empty_reason[1],
				Toast.Kind.ERROR if no_steam else Toast.Kind.INFO, 10.0)
		return
	if games.is_empty():
		hud.show_message("Nenhum jogo instalado na Steam", "O bairro \"%s\" tem jogos da sua conta para instalar." \
				% GameCategories.get_category_name(_sectors.keys()[0]), Toast.Kind.INFO, 10.0)
		return

	# Só os que ficaram mesmo em "Outros": para muitos, a conta já diz o bairro.
	var without_district := 0
	for game in games:
		if not StoreInfo.has_info(game.app_id) \
				and GameCategories.get_category_id(game.app_id) == GameCategories.OTHER_ID:
			without_district += 1
	if without_district > 0:
		hud.show_message("A loja da Steam não respondeu",
				"%d jogo(s) ficaram no bairro \"Outros\". Na próxima vez, tento de novo." % without_district,
				Toast.Kind.INFO, 10.0)


## Por que a cidade ficou vazia: [o que houve, o que fazer], ou [] se ela
## tem algum bairro. Serve ao aviso do topo e à placa da porta da casa.
static func empty_city_reason(steam_path: String, district_count: int) -> PackedStringArray:
	if steam_path.is_empty():
		return ["Não encontrei a Steam neste PC", "Instale a Steam e abra o hub de novo."]
	if district_count == 0:
		return ["Nenhum jogo instalado na Steam", "Instale um jogo pela Steam e abra o hub de novo."]
	return []


## Com a cidade pronta, a placa da porta da rua diz o que ainda importa: por
## que a cidade está vazia (fica lá, para quem não leu o aviso de 10 s) ou
## quantas capas ainda estão chegando (some quando acabam).
func _show_city_state_at_door() -> void:
	var front_door := _home.get_front_door()
	var empty_reason := empty_city_reason(SteamLibrary.get_steam_path(), _sectors.size())
	if not empty_reason.is_empty():
		front_door.detail = "%s (a praça está vazia)" % FRONT_DOOR_DETAIL
		_home.set_door_status("A cidade está vazia.\n%s. %s" % [empty_reason[0], empty_reason[1]])
		return
	front_door.detail = FRONT_DOOR_DETAIL
	if not GameArt.is_downloading():
		return
	var timer := Timer.new()
	timer.name = "DoorDownloads"
	timer.wait_time = DOOR_DOWNLOADS_INTERVAL
	timer.timeout.connect(_show_downloads_at_door.bind(timer))
	add_child(timer)
	timer.start()
	_show_downloads_at_door(timer)


## "Baixando as capas… 12 de 40" na porta, até a leva acabar.
func _show_downloads_at_door(timer: Timer) -> void:
	if not GameArt.is_downloading():
		_home.set_door_status("")
		timer.queue_free()
		return
	var progress := GameArt.get_download_progress()
	_home.set_door_status("A cidade está pronta.\nBaixando as capas… %d de %d" % [progress.x, progress.y])


# --- Utilidades --------------------------------------------------------------

## Mureta de concreto (com colisão).
func _add_wall(center: Vector3, wall_size: Vector3) -> void:
	var wall := CSGBox3D.new()
	wall.name = "Wall"
	wall.size = wall_size
	wall.position = center
	wall.material = CityDecor.pbr_material("Concrete034", 2.0, Color(0.5, 0.51, 0.53))
	wall.use_collision = true
	add_child(wall, true)  # true = a Godot numera nomes repetidos (Wall2, Wall3...)


## Parede invisível (só colisão), de "base" até a altura do tamanho.
func _add_barrier(base: Vector3, barrier_size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = "Barrier"
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = barrier_size
	shape.shape = box
	body.add_child(shape)
	body.position = base + Vector3(0.0, barrier_size.y / 2.0, 0.0)
	add_child(body, true)


## Grade de metal em cima da mureta: barras finas a cada 25 cm e um corrimão.
## Todas as barras são UMA MultiMesh (milhares de cópias, um só desenho).
## Nos vãos não há barra nem corrimão.
func _add_railing(half: float, openings: Array[Rect2] = []) -> void:
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("1A1D22")
	metal.metallic = 0.8
	metal.roughness = 0.35
	var bar := BoxMesh.new()
	bar.size = Vector3(0.04, BORDER_RAILING_HEIGHT, 0.04)
	bar.material = metal

	var per_side := int(half * 2.0 / BORDER_RAILING_SPACING)
	var y := BORDER_WALL_HEIGHT + BORDER_RAILING_HEIGHT / 2.0
	var spots: Array[Vector3] = []
	for side in _border_sides(half):
		var spans := _wall_spans(half, side, openings)
		for i in per_side:
			var t := -half + (i + 0.5) * BORDER_RAILING_SPACING
			for span in spans:
				if t >= span.x and t <= span.y:
					spots.append(_border_point(side, t) + Vector3(0.0, y, 0.0))
					break
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = bar
	multimesh.instance_count = spots.size()
	for index in spots.size():
		multimesh.set_instance_transform(index, Transform3D(Basis.IDENTITY, spots[index]))
	var bars := MultiMeshInstance3D.new()
	bars.name = "Railing"
	bars.multimesh = multimesh
	add_child(bars)

	# Corrimão em cima das barras: um por trecho de mureta.
	var top_y := BORDER_WALL_HEIGHT + BORDER_RAILING_HEIGHT
	for side in _border_sides(half):
		var along_x := is_zero_approx(side.x)
		for span in _wall_spans(half, side, openings):
			var length := span.y - span.x
			var rail := MeshInstance3D.new()
			var rail_mesh := BoxMesh.new()
			rail_mesh.size = Vector3(length, 0.06, 0.08) if along_x else Vector3(0.08, 0.06, length)
			rail.mesh = rail_mesh
			rail.material_override = metal
			rail.position = _border_point(side, (span.x + span.y) / 2.0) + Vector3(0.0, top_y, 0.0)
			add_child(rail)


## O meio de cada lado da borda (norte, sul, oeste, leste), no chão.
static func _border_sides(half: float) -> Array[Vector2]:
	return [Vector2(0.0, -half), Vector2(0.0, half), Vector2(-half, 0.0), Vector2(half, 0.0)]


## Um ponto do lado "side" da borda, "t" metros ao longo dele (de -half a half).
static func _border_point(side: Vector2, t: float) -> Vector3:
	if is_zero_approx(side.x):
		return Vector3(t, 0.0, side.y)
	return Vector3(side.x, 0.0, t)


## Os trechos de mureta de um lado, de -half a half, sem os vãos que o cortam.
## Cada trecho é Vector2(de, até), ao longo do lado.
static func _wall_spans(half: float, side: Vector2, openings: Array[Rect2]) -> Array[Vector2]:
	var along_x := is_zero_approx(side.x)
	var cuts: Array[Vector2] = []
	for rect in openings:
		if along_x and rect.position.y <= side.y and side.y <= rect.end.y:
			cuts.append(Vector2(rect.position.x, rect.end.x))
		elif not along_x and rect.position.x <= side.x and side.x <= rect.end.x:
			cuts.append(Vector2(rect.position.y, rect.end.y))
	cuts.sort()
	var spans: Array[Vector2] = []
	var from := -half
	for cut in cuts:
		if cut.x > from:
			spans.append(Vector2(from, minf(cut.x, half)))
		from = maxf(from, cut.y)
	if from < half:
		spans.append(Vector2(from, half))
	return spans
