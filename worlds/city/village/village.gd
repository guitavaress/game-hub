class_name Village
extends Node3D
## A VILA (Fase 26.5): o lugar próprio de um bairro que mora fora da grade, entre a
## mureta e a montanha. Um portão, um caminho em curva com lampiões, as casas dos
## jogos, as de cenário, a mata e o castelo (VillageCastle).
##
## Onde cada coisa fica é conta do VillagePlan; aqui se constrói. A cidade cria a
## vila, chama setup() e depois build_next() até acabar, um pedaço por vez, como na
## montanha. A vila fica na origem do mundo: as posições da planta valem direto.
##
## Quem mora em cada casa é conta do VillageResidents (26.8): os RPGs da conta, com a porta
## acesa se o jogo está no disco e apagada se é para instalar. Sobrou casa, ela é de
## cenário. Quem ficou sem casa está na estante do salão do castelo (VillageHall, 26.10). A
## vila entrega aos moradores as listas e o estado de cada download, e troca só o que mudou.
##
## ONDE FICA UM JOGO, quem responde é find_game(): a porta da casa ou a frente da estante. É
## o contrato do grupo "game_place", para quem procura um jogo sem conhecer a vila.
##
## A equipe da luz (LightCrew, 26.12) é uma só: a vila diz a ela onde fica cada porta, por
## onde se chega e quando a luz acendeu. O jogo que baixa sem ter casa é atendido na torre
## do castelo, ao lado da passagem.
##
## POR ONDE OS AMIGOS PASSEIAM (27.4) é um FriendPlace, de get_friend_place(): as paradas são
## conta do VillageStops, e os bancos delas se constroem aqui. Ele nasce com a vila e é sempre o
## mesmo: moradores, luzes e estante mudam sem mexer em casa, rua ou banco.
##
## Uso:
##   var village := Village.new()
##   add_child(village)
##   village.setup(profile.place, half, "rpg", biome, "alta")
##   (o primeiro build_next() decide os moradores: só depois dele get_game_ids() responde)
##   while village.build_next():
##       await get_tree().process_frame

## Alguém ganhou, perdeu ou trocou de casa: as portas de jogo do mundo mudaram.
signal homes_changed

## Quem procura a vila (a medida de desempenho, os testes) acha por aqui.
const GROUP: StringName = &"village"
## Os lugares que respondem find_game(): têm jogos que não são só portas (GamePortal).
const PLACE_GROUP: StringName = &"game_place"

## O topo do chão da vila: o mesmo das ruas cobertas de neve (BiomeBuilder.COVER_TOP).
const GROUND_TOP: float = 0.02
## O caminho fica 1 cm acima dele: o bastante para um não brigar com o outro.
const PATH_TOP: float = 0.03
## O caminho, com as beiradas que somem na neve; no fim, ele afina até a trilha (m).
const PATH_DRAWN: float = 7.8
const PATH_END: float = 3.6
const PATH_TAPER: float = 9.0
## A neve do chão escurece até a cor do chão de fora nesta faixa, e a borda entra e sai até
## este tanto (m). A malha do chão tem quadrados deste lado.
const SNOW_FADE: float = 30.0
const SNOW_WOBBLE: float = 34.0
const GROUND_CELL: float = 8.0
## A cor média da textura da neve (Snow010A, linear).
const SNOW_TEXTURE_LIGHT: Color = Color(0.735, 0.86, 0.973)
## A encosta dos lados: onde ela começa, a que distância dali fica o alto, e a altura (m).
const SLOPE_FROM: float = 64.0
const SLOPE_CREST: float = 42.0
const SLOPE_HEIGHT: float = 13.0
## A neve do largo sobre o asfalto: quanto a faixa entra na neve e na rua, e a altura (m).
const YARD_EDGE_IN: float = 2.4
const YARD_EDGE: float = 3.4
const YARD_EDGE_TOP: float = 0.045
## O vão da mureta, entre as duas torres do portão (m).
const GATE_OPENING: float = 8.4
const GATE_TOWER_X: float = 6.4
const GATE_BEAM_Y: float = 5.2

## A mureta de pedra em volta da vila: o meio dela, de cada lado, e o tamanho (m).
const LIMIT_X: float = 62.0
const LIMIT_WALL: Vector2 = Vector2(0.7, 1.1)
## A parede invisível em cima dela, alta demais para pular.
const LIMIT_BARRIER: float = 4.0

## Os lampiões da rua: um a cada tanto, alternando os lados (m).
const LAMP_SPACING: float = 9.5
const LAMP_FROM_PATH: float = 3.4
## No largo eles ficam mais longe: da praça se vê o portão e o castelo entre eles.
const LAMP_FROM_PATH_YARD: float = 7.5
const LAMP_HEIGHT: float = 3.0
## Do poste até o lampião pendurado, para o lado da rua, e a altura do meio do vidro (m).
const LAMP_REACH: float = 0.55
const LAMP_GLASS: float = 2.4
## Nenhum poste na frente de uma porta de jogo, nem onde se reaparece (m).
const LAMP_DOOR_GAP: float = 2.2
const LAMP_FRIEND_GAP: float = 0.6
const LAMP_ENERGY: float = 3.4
const LAMP_RANGE: float = 11.0
const WOOD_TINT: Color = Color(0.55, 0.38, 0.26)

## A mata: uma árvore por quadrado deste lado (m), sorteada dentro dele.
const FOREST_STEP: float = 5.0
## Até onde ela vai, para fora da mureta de pedra, subindo a encosta (m do meio), e quanto dela
## sobra lá no alto.
const FOREST_REACH: float = 112.0
const FOREST_FAR: float = 0.55
## Quantos metros da mata entram por chamada: uma fileira de células do TreeModel.
const FOREST_ROW: float = 32.0
const TREE_PATH_GAP: float = 7.5
## Os pinheiros do largo: poucos, no começo e nas beiradas, para não tampar o castelo
## de quem olha da praça (m).
const YARD_TREE_X: float = 12.8
const YARD_TREE_STEP: float = 11.0
const YARD_TREE_ROWS: int = 2
const YARD_CLEAR: float = 22.0
## Miudezas na beira do caminho: quantas vezes se tenta um caixote na Alta (uns 16 acham lugar), e
## as carroças.
const CRATES: int = 46
const WAGONS: int = 2
## Nenhum caixote perto de quem está numa parada, nem no caminho da equipe da luz (m).
const CRATE_STOP_GAP: float = 1.1
const CRATE_CREW_GAP: float = 1.25
## A madeira dos bancos, e a neve que ficou no alto do encosto (metades, m).
const BENCH_WOOD: Color = Color(0.34, 0.24, 0.17)
const BENCH_CAP: Vector3 = Vector3(0.93, 0.045, 0.028)
const LAYOUT_SEED: int = 2026
## A equipe da luz brota na neve da beira do caminho, a esta distância do meio dele, e vem
## pela rua por esta linha (m).
const CREW_EDGE: float = 4.4
const CREW_LANE: float = 2.3
## A quantos metros da porta, pela rua: a menor e a maior distância tentadas.
const CREW_FROM: Vector2 = Vector2(8.5, 15.0)
## A folga do meio do caminho dela até qualquer coisa sólida, e do lugar em que ela brota até
## a frente das portas (m).
const CREW_GAP: float = 0.6
const CREW_DOOR_GAP: float = 2.5
## Onde ela para na frente da porta: para o lado de onde vem, sem tapar o meio (m).
const CREW_STOP: Vector2 = Vector2(0.8, 2.0)
## A distância do meio da porta até a caixa de ferramentas (m).
const CREW_BOX: float = 1.4
## No castelo, o lugar dela na frente da torre do leste (x, z), fora da passagem, e o gancho
## do lampião em que trabalha, a partir dali.
const CREW_CASTLE: Vector2 = Vector2(8.2, 8.24)
const CREW_CASTLE_HOOK: Vector3 = Vector3(1.0, 2.62, -0.2)
## Uma coisa sólida só atrapalha quem anda se passa da altura de um degrau e começa abaixo da
## cabeça (m).
const STEP_OVER: float = 0.2
const HEAD_ROOM: float = 2.2
## A pedra das caixas (ameias, mureta), perto do bege das paredes do kit.
const STONE_TINT: Color = Color(0.80, 0.72, 0.60)

const SNOW_EDGE_SHADER: Shader = preload("res://worlds/city/village/village_snow_edge.gdshader")
const PATH_SHADER: Shader = preload("res://worlds/city/village/village_path.gdshader")

## O arquivo dos moradores. Só os testes e as fotos com jogos falsos trocam, para não escrever
## no arquivo do dono.
static var residents_path: String = VillageResidents.PATH

## O que prefetch() pediu à outra thread. A vila recebe no primeiro passo e segura até o fim,
## para cada peça achar tudo pronto (26.15).
static var _asked: Array[String] = []
var _held: Array[Resource] = []

var category_id: String = ""

var _spec: PlaceSpec
var _plan: VillagePlan
var _half: float = 0.0
var _biome: BiomeSpec
var _level: String = "alta"
var _amount: float = 1.0
var _residents: VillageResidents
## As casas da beira do caminho já construídas, na ordem da planta.
var _houses: Array[VillageHouse] = []

## O que falta construir, na ordem. Um passo que devolve true roda de novo.
var _steps: Array[Callable] = []
var _batch: VillageKit.Batch = VillageKit.Batch.new()
## Os vidros das janelas das torres e os dos lampiões, que acendem com a hora.
var _window_batch: VillageKit.Batch = VillageKit.Batch.new()
var _lamp_batch: VillageKit.Batch = VillageKit.Batch.new()
var _window_glass: ShaderMaterial
var _lamp_glass: StandardMaterial3D
var _stone: Material
var _trees: TreeModel
var _body: StaticBody3D
var _castle: VillageCastle
## Quem ocupa o chão: [o inverso do lugar, metade do tamanho]. A mata não entra.
var _taken: Array[Array] = []
## O que ninguém atravessa, do mesmo jeito: as paredes das casas e tudo o que é add_solid.
var _blocks: Array[Array] = []
var _lamp_spots: Array[Vector3] = []
var _props: Array[Vector3] = []
## As portas das casas e onde o jogador reaparece em cada uma.
var _doors: Array[Vector3] = []
var _lights: Array[OmniLight3D] = []
## A energia de cada luz à noite, na ordem de _lights.
var _energies: PackedFloat32Array = PackedFloat32Array()
var _night: float = 0.0
var _windows: float = 0.0
var _crew: LightCrew
## Por onde a equipe chega a cada casa e, no fim, ao castelo; e o lugar dela em cada casa que tem
## morador.
var _crew_paths: Array[PackedVector3Array] = []
var _crew_sites: Dictionary[int, LightCrew.Site] = {}
var _castle_site: LightCrew.Site
var _stops: VillageStops
var _caretakers: Caretakers


## Pede à outra thread o que a vila lê do disco, para nenhum quadro parar esperando por ele.
## A cidade chama cedo, antes dos prédios. Quem não chama só lê na hora. Sem janela não vale:
## veja TrailModels.prefetch().
static func prefetch(biome: BiomeSpec) -> void:
	if DisplayServer.get_name() == "headless":
		return
	TrailModels.prefetch([Campfire.MODEL, "lookout/lantern"])
	var paths: Array[String] = [VillageKit.FOLDER + "pieces.glb"]
	var folders: Array[String] = [biome.ground_folder, biome.path_folder, VillageKit.SNOW_FOLDER, "Wood049", "Rock058"]
	for spec: Dictionary in VillageKit.MATERIALS.values():
		if spec.has("hub"):
			folders.append(spec["hub"])
		if spec.has("own"):
			for map: String in ["_color.jpg", "_normal.jpg", "_shade.jpg"]:
				paths.append(VillageKit.FOLDER + spec["own"] + map)
	for folder: String in folders:
		for map: String in ["Color", "NormalGL", "Roughness"]:
			paths.append("%s%s/%s_1K-JPG_%s.jpg" % [CityDecor.AMBIENTCG, folder, folder, map])
	for spec: ScatterSpec in biome.scatter:
		if spec.kind == "tree":
			paths.append_array([spec.source, TreeModel.impostor_path(spec.source)])
	for path: String in paths:
		if not path in _asked and ResourceLoader.exists(path) and not ResourceLoader.has_cached(path):
			if ResourceLoader.load_threaded_request(path) == OK:
				_asked.append(path)


## Recebe um dos arquivos que prefetch() pediu. Verdadeiro = ainda há outros.
func _receive() -> bool:
	if not _asked.is_empty():
		_held.append(ResourceLoader.load_threaded_get(_asked.pop_front()))
	return not _asked.is_empty()


## Faz as contas e prepara a construção. "half" é a borda da cidade (m).
func setup(place: PlaceSpec, half: float, id: String, biome: BiomeSpec, level: String) -> void:
	category_id = id
	name = "Village_%s" % id
	add_to_group(GROUP)
	add_to_group(PLACE_GROUP)
	add_to_group("city_night")
	add_to_group("city_windows")
	add_to_group(DistrictLandmark.KEEP_OUT_GROUP)
	_spec = place
	_half = half
	_biome = biome
	_level = level
	_amount = GraphicsQuality.scatter_amount(level)
	_plan = VillagePlan.create(place, half)
	set_process(false)  # já aqui: entre este quadro e o primeiro passo ainda não há moradores

	_stone = BiomeBuilder.snow_cover_material(biome, biome.path_folder, STONE_TINT, BiomeBuilder.ARCH_METERS)
	_window_glass = VillageHouse.window_glass()
	_lamp_glass = _glass_material(VillageHouse.LAMP_COLOR.darkened(0.6), VillageHouse.LAMP_COLOR)
	_castle = VillageCastle.new()
	add_child(_castle)
	_castle.setup(self, _plan, level)

	for lot: VillagePlan.Lot in _plan.houses + _plan.back_houses + ([_plan.gate, _plan.tower] as Array[VillagePlan.Lot]):
		reserve(lot.place, lot.size)
	reserve(_crew_castle_place(), Vector2(8.0, 10.0))

	_steps = [_move_in, _receive, _build_ground, _build_yard_edge, _build_path, _build_gate, _build_limits]
	for i: int in _plan.houses.size():
		_steps.append(_build_house.bind(i))
	for i: int in _plan.back_houses.size():
		_steps.append(_build_back_house.bind(i))
	_steps.append(_build_curve_tower)
	_steps.append_array(_castle.steps())
	# A ordem importa: a equipe da luz desvia do que é sólido, as paradas desviam dela, e os
	# caixotes, que mudam com a qualidade, desviam de todos.
	_steps.append_array([_build_lamps, _build_wagons] as Array[Callable])
	for i: int in _plan.houses.size():
		_steps.append(_find_crew_path.bind(i))
	_steps.append_array([_choose_stops, _put_stops, _build_benches, _build_crates, _build_crew, _build_batches] as Array[Callable])
	var row := -_half + YARD_CLEAR
	while row > _plan.trail_start.z:
		_steps.append(_build_forest.bind(row))
		row -= FOREST_ROW


## Constrói o próximo pedaço. Falso quando acabou.
func build_next() -> bool:
	if _steps.is_empty():
		return false
	if not _steps[0].call():
		_steps.pop_front()
	if _steps.is_empty():
		_held.clear()
		_apply_night()
	return not _steps.is_empty()


func get_plan() -> VillagePlan:
	return _plan


## Onde a mureta da cidade se abre: um retângulo no chão, no meio do portão.
func get_openings() -> Array[Rect2]:
	return [Rect2(-GATE_OPENING / 2.0, -_half - 1.0, GATE_OPENING, 2.0)]


## O meio do largo fica livre das árvores que a cidade espalha (o grupo
## scatter_keep_out): por ali passa o caminho e, da praça, se vê o castelo.
func footprint() -> Rect2:
	return Rect2(-YARD_TREE_X, -_half, YARD_TREE_X * 2.0, _half + VillagePlan.PATH_START_Z)


## Os pés dos lampiões da rua.
func get_lamp_spots() -> Array[Vector3]:
	return _lamp_spots


func get_trees() -> TreeModel:
	return _trees


func get_castle() -> VillageCastle:
	return _castle


## Por onde os amigos passeiam aqui, com a vila já construída.
func get_friend_place() -> FriendPlace:
	return _stops.published


## 0 = dia, 1 = noite.
func set_night(night: float) -> void:
	_night = clampf(night, 0.0, 1.0)
	_apply_night()


## Quanto das janelas da cidade está aceso: começa antes da noite.
func set_windows(amount: float) -> void:
	_windows = clampf(amount, 0.0, 1.0)
	_apply_night()


func _apply_night() -> void:
	var evening := maxf(_night, _windows * 0.8)
	VillageKit.set_day(1.0 - evening)
	_castle.set_evening(evening)
	_window_glass.set_shader_parameter("glow", lerpf(VillageHouse.WINDOW_DAY, VillageHouse.WINDOW_LIT, evening))
	_lamp_glass.emission_energy_multiplier = lerpf(VillageHouse.LAMP_GLOW_DAY, VillageHouse.LAMP_GLOW_NIGHT, evening)
	for i: int in _lights.size():
		_lights[i].light_energy = _energies[i] * evening
		_lights[i].visible = evening > 0.01


# --- Os moradores -------------------------------------------------------------

## Os jogos com casa na vila agora, para a cidade esperar as capas deles. Os da estante não
## entram: podem ser centenas, e ela carrega as capas da página aos poucos.
func get_game_ids() -> Array[int]:
	var ids: Array[int] = []
	for house: int in _residents.house_count():
		if _residents.resident_of(house) > 0:
			ids.append(_residents.resident_of(house))
	return ids


## ONDE FICA ESTE JOGO, agora. {} = não está na vila. Senão:
##   door     Transform3D, a origem no chão e o +Z para fora (CityRouteGuide.show_route_to);
##   arrival  Transform3D, onde o jogador chega, já olhando para o jogo (Player.travel_to);
##   shelf    a estante onde ele está (null = ele tem porta). Antes de levar alguém até lá,
##            chame shelf.show_game(app_id): ela abre na página dele.
## Só responde: perguntar não muda nada.
func find_game(app_id: int) -> Dictionary:
	if app_id <= 0:
		return {}
	for house: VillageHouse in _houses:
		if house.game != null and house.game.app_id == app_id:
			return {"door": house.portal.global_transform, "arrival": house.portal.get_arrival_transform(), "shelf": null}
	var hall := _castle.get_hall()
	if hall.get_shelf() == null or not hall.has_game(app_id):
		return {}
	return {"door": hall.get_shelf().global_transform, "arrival": hall.get_shelf().get_return_transform(),
			"shelf": hall.get_shelf()}


## Quantos jogos da vila abrem agora: os das casas acesas e os prontos da estante.
func ready_count() -> int:
	var count := 0
	for house: VillageHouse in _houses:
		if house.game != null and house.portal.get_state() == GamePortal.State.READY:
			count += 1
	for game: SteamGame in _castle.get_hall().get_games():
		if GamePortal.state_of(game.app_id) == GamePortal.State.READY:
			count += 1
	return count


## O primeiro passo: quem mora em cada casa, e quem fica na estante.
func _move_in() -> void:
	_start_residents()
	_stock_castle()


## A ordem importa (veja o VillageResidents): as horas, a lista, os downloads em andamento
## e, só então, os avisos.
func _start_residents() -> void:
	# A primeira lista vale para sempre. Sem hora nenhuma lida, ela sairia fora de ordem: a
	# vila é montada assim mesmo, mas nada vai para o arquivo nesta sessão.
	var hours_known: bool = SteamLibrary.get_playtime_minutes(0) >= 0
	_residents = VillageResidents.new(_plan.houses.size(), AppConfig.is_read_only() or not hours_known, residents_path)
	_update_residents()
	_residents.changed.connect(_on_residents_changed)
	InstallWatch.state_changed.connect(_on_install_changed)
	OwnedGames.loaded.connect(_on_account_loaded)


## A conta chegou, ou foi relida (o hub acordou). Mesmo sem ninguém trocar de casa, a estante
## se refaz: sem a conta, ela só sabia o número de alguns jogos.
func _on_account_loaded() -> void:
	_update_residents()
	_on_residents_changed()


## Entrega as listas de agora: na montagem e a cada releitura da conta.
func _update_residents() -> void:
	var disk: Array[int] = []
	var account: Array[int] = []
	var minutes: Dictionary[int, int] = {}
	for game: SteamGame in OwnedGames.get_games():
		if GameCategories.get_category_id(game.app_id) != category_id:
			continue
		account.append(game.app_id)
		minutes[game.app_id] = SteamLibrary.get_playtime_minutes(game.app_id)
		# O disco é o de agora: a lista do SteamLibrary é a de quando o hub abriu.
		if InstallWatch.state_of(game.app_id) == InstallWatch.State.READY:
			disk.append(game.app_id)
	_residents.update(disk, account, OwnedGames.has_account(), minutes)
	for app_id: int in account:
		var state := InstallWatch.state_of(app_id)
		if state != InstallWatch.State.READY:
			_mark(app_id, state)
	_pick_castle_game()


func _on_install_changed(app_id: int, state: InstallWatch.State) -> void:
	_mark(app_id, state)
	_pick_castle_game()


func _mark(app_id: int, state: InstallWatch.State) -> void:
	match state:
		InstallWatch.State.READY:
			_residents.mark_ready(app_id)
		InstallWatch.State.NONE, InstallWatch.State.REQUESTED:
			_residents.mark_absent(app_id)
		_:
			_residents.mark_installing(app_id)


## Com o mundo em pausa, a troca espera: a busca aberta tem os portais na mão, e o que saísse
## agora viraria uma linha morta na lista dela. E espera a logo de quem chega: ler uma do
## disco leva de 10 a 160 ms, então ela vem de outra thread, em alguns quadros (26.15).
func _on_residents_changed() -> void:
	GameArt.preload_world_art(_newcomers())
	if get_tree().paused or not _is_art_ready():
		set_process(true)
	else:
		_settle_homes()


## Só roda enquanto uma troca espera.
func _process(_delta: float) -> void:
	if _is_art_ready():
		set_process(false)
		_settle_homes()


## Os jogos que já têm casa, mas ainda não a porta.
func _newcomers() -> Array[int]:
	var ids: Array[int] = []
	for i: int in _houses.size():
		var app_id := _residents.resident_of(i)
		if app_id > 0 and (_houses[i].game == null or _houses[i].game.app_id != app_id):
			ids.append(app_id)
	return ids


func _is_art_ready() -> bool:
	return _newcomers().all(func(app_id: int) -> bool: return GameArt.is_world_art_ready(app_id))


## Troca só as casas que mudaram, e a estante do castelo. Primeiro todas se esvaziam: um jogo
## que muda de casa nunca tem duas portas, nem por um instante.
func _settle_homes() -> void:
	var stale: Array[int] = []
	for i: int in _houses.size():
		var now := _houses[i].game.app_id if _houses[i].game != null else 0
		if now != _residents.resident_of(i):
			stale.append(i)
			_settle(i, null)
	for i: int in stale:
		_settle(i, _game_of(_residents.resident_of(i)))
		_place_crew(i)
	_stock_castle()
	homes_changed.emit()


## Todos os jogos da conta sem casa vão para a estante do castelo, prontos ou não. Sem a
## conta lida, os moradores lembram também de jogos que só têm número: esses esperam por ela.
func _stock_castle() -> void:
	var games: Array[SteamGame] = []
	for app_id: int in _residents.castle_games():
		if OwnedGames.get_game(app_id) != null or not SteamLibrary.get_game_name(app_id).is_empty():
			games.append(_game_of(app_id))
	_castle.get_hall().set_games(games)


func _settle(index: int, game: SteamGame) -> void:
	_houses[index].set_resident(game)
	_houses[index].name = _house_name(index, game)


func _house_name(house_seed: int, game: SteamGame) -> String:
	return "Building_%d" % game.app_id if game != null else "SceneryHouse_%d" % house_seed


## A ficha do jogo (null = casa de cenário). Sem a conta lida, de um morador que não está no
## disco só se sabe o número.
func _game_of(app_id: int) -> SteamGame:
	if app_id <= 0:
		return null
	var game := OwnedGames.get_game(app_id)
	if game == null:
		game = SteamGame.new()
		game.app_id = app_id
		game.name = SteamLibrary.get_game_name(app_id)
		if game.name.is_empty():
			game.name = "Jogo %d" % app_id
	return game


# --- O que o castelo também usa ----------------------------------------------

func batch() -> VillageKit.Batch:
	return _batch


## A pedra com neve por cima, para as caixas (ameias, vigas, a mureta).
func stone() -> Material:
	return _stone


## Uma torre quadrada de dois módulos de lado, com janelas estreitas nos andares
## ímpares e o telhado em ponta. "scale" aumenta a pedra junto; "open_top" levanta o telhado,
## deixando um vão embaixo dele (m).
func add_tower(place: Transform3D, floors: int, tower_scale: float = 1.0, open_top: float = 0.0) -> void:
	var scaled := place * Transform3D(Basis.from_scale(Vector3.ONE * tower_scale), Vector3.ZERO)
	for level: int in floors:
		for side: int in 4:
			var wall := scaled * Transform3D(Basis(Vector3.UP, side * PI / 2.0), Vector3(0.0, level * VillageKit.FLOOR_HEIGHT, 0.0))
			for x: float in [-1.0, 1.0]:
				var module := wall * Transform3D(Basis.IDENTITY, Vector3(x, 0.0, VillageKit.MODULE))
				if level % 2 == 1 and x > 0.0:
					add_window(module)
				else:
					_batch.add(&"Wall_UnevenBrick_Straight", module)
		for corner: int in 4:
			var spot := Vector2(1.0, 1.0).rotated(-corner * PI / 2.0) * VillageKit.MODULE
			_batch.add(&"Corner_ExteriorWide_Brick", scaled * Transform3D(Basis(Vector3.UP, (corner - 1) * PI / 2.0),
					Vector3(spot.x, level * VillageKit.FLOOR_HEIGHT, spot.y)))
	var height := floors * VillageKit.FLOOR_HEIGHT
	_batch.add(&"Roof_Tower_RoundTiles", scaled * Transform3D(Basis.IDENTITY, Vector3(0.0, height + open_top / tower_scale, 0.0)))
	var side_length := (VillageKit.MODULE * 2.0 + 0.3) * tower_scale
	add_solid(place * Transform3D(Basis.IDENTITY, Vector3(0.0, height * tower_scale / 2.0, 0.0)),
			Vector3(side_length, height * tower_scale, side_length))


## Um módulo de parede com a janela estreita, que acende à noite.
func add_window(module: Transform3D) -> void:
	_batch.add(&"Wall_UnevenBrick_Window_Thin_Round", module)
	_batch.add(&"Window_Thin_Round1", module)
	_window_batch.add_mesh(VillageKit.glass(&"Window_Thin_Round1"), module)


## Uma caixa de pedra (ou de outro material), com o meio em "place".
func add_block(place: Transform3D, size: Vector3, material: Material = null) -> void:
	_batch.add_mesh(cube(material if material != null else _stone), place * Transform3D(Basis.from_scale(size), Vector3.ZERO))


## Um corpo que ninguém atravessa, com o meio em "place".
func add_solid(place: Transform3D, size: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.transform = place
	_solids().add_child(shape)
	# O piso do salão e o que fica por cima das cabeças não atrapalham quem anda.
	if place.origin.y + size.y / 2.0 > STEP_OVER and place.origin.y - size.y / 2.0 < HEAD_ROOM:
		_block(place, Vector2(size.x, size.z))


## Um lampião pendurado em "hook", com a luz dele.
func add_lantern(hook: Transform3D, energy: float, reach: float, lantern_scale: float = VillageHouse.LAMP_SCALE) -> void:
	var place := hook * Transform3D(Basis.from_scale(Vector3.ONE * lantern_scale), Vector3.ZERO)
	_batch.add_mesh(VillageKit.lantern(), place)
	_lamp_batch.add_mesh(TrailModels.mesh("lookout/lantern", "glass"), place)
	add_light(hook * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.35 * lantern_scale, 0.05)), energy, reach)


## Uma luz que acende à noite. Sem sombra e de alcance curto; longe, ela se apaga.
func add_light(place: Transform3D, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = VillageHouse.LIGHT_COLOR
	light.omni_range = reach
	light.omni_attenuation = 1.3
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = VillageHouse.LIGHT_FADE_BEGIN
	light.distance_fade_length = VillageHouse.LIGHT_FADE_LENGTH
	light.position = place.origin
	add_child(light)
	_lights.append(light)
	_energies.append(energy)


func wood() -> Material:
	return CityDecor.pbr_material("Wood049", 0.9, WOOD_TINT)


## Marca um pedaço de chão como ocupado ("size" = x e z): a mata não entra nele.
func reserve(place: Transform3D, size: Vector2) -> void:
	_taken.append([place.affine_inverse(), size / 2.0])


func _block(place: Transform3D, size: Vector2) -> void:
	_blocks.append([place.affine_inverse(), size / 2.0])


func _solids() -> StaticBody3D:
	if _body == null:
		_body = StaticBody3D.new()
		_body.name = "Solids"
		add_child(_body)
	return _body


## Um cubo de 1 m do material: as caixas são cópias dele, esticadas.
static func cube(material: Material) -> Mesh:
	if not _cubes.has(material):
		_cubes[material] = VillageKit.boxes([[material, [VillageKit.box(Vector3.ZERO, Vector3.ONE)]]])
	return _cubes[material]


static var _cubes: Dictionary[Material, Mesh] = {}


static func _glass_material(albedo: Color, glow: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = albedo
	material.roughness = 0.1
	material.emission_enabled = true
	material.emission = glow
	return material


# --- O chão ------------------------------------------------------------------

## A neve da mureta até a montanha, abrindo para os lados como ela, com colisão e a
## marca dos passos. No meio ela é plana; depois da mureta de pedra sobe a ENCOSTA, coberta
## de pinheiros, que esconde o fim do mundo de quem está na vila (26.14). Nas pontas, a cor
## chega à do chão de fora numa borda torta: sem corte reto.
func _build_ground() -> void:
	var near_z := -_half
	var far_z := _plan.trail_start.z
	var last := ceili((-far_z + SNOW_FADE + SNOW_WOBBLE) / GROUND_CELL)
	var rows := ceili((near_z - far_z) / GROUND_CELL)
	var wobble := FastNoiseLite.new()
	wobble.seed = LAYOUT_SEED
	wobble.frequency = 0.02
	# A cor do vértice é linear e multiplica a da neve: descontada, a borda fica igual ao chão de fora.
	var snow_color := BiomeBuilder.snow_tint(_biome.ground_tint).srgb_to_linear() * SNOW_TEXTURE_LIGHT
	var outside := CitySkyline.OUTSKIRTS_COLOR.srgb_to_linear()
	var dark := Color(outside.r / snow_color.r, outside.g / snow_color.g, outside.b / snow_color.b)
	# Os pontos já sem neve e sem encosta: um quadrado só deles não entra na malha.
	var bare: Array[bool] = []
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row: int in rows + 1:
		var z := lerpf(near_z, far_z, float(row) / rows)
		for column: int in range(-last, last + 1):
			var at := Vector2(column * GROUND_CELL, z)
			var slope := Vector2(slope_height(at + Vector2(1.0, 0.0)) - slope_height(at - Vector2(1.0, 0.0)),
					slope_height(at + Vector2(0.0, 1.0)) - slope_height(at - Vector2(0.0, 1.0))) / 2.0
			tool.set_normal(Vector3(-slope.x, 1.0, -slope.y).normalized())
			var white := _snow_left(at, wobble.get_noise_2dv(at) * SNOW_WOBBLE)
			tool.set_color(dark.lerp(Color.WHITE, white))
			bare.append(white == 0.0 and slope_height(at) == 0.0)
			tool.add_vertex(Vector3(at.x, GROUND_TOP + slope_height(at), at.y))
	var width := last * 2 + 1
	for row: int in rows:
		for column: int in width - 1:
			var corner := row * width + column
			if bare[corner] and bare[corner + 1] and bare[corner + width] and bare[corner + width + 1]:
				continue
			for index: int in [0, width, 1, 1, width, width + 1]:
				tool.add_index(corner + index)
	var snow := BiomeBuilder.ground_material(_biome).duplicate() as StandardMaterial3D
	snow.vertex_color_use_as_albedo = true
	var ground := MeshInstance3D.new()
	ground.name = "Snow"
	ground.mesh = tool.commit()
	ground.material_override = snow
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)

	var body := StaticBody3D.new()
	body.name = "Ground"
	if not _biome.footstep.is_empty():
		body.set_meta("footstep", _biome.footstep)
	var box := BoxShape3D.new()
	box.size = Vector3(_plan.area.size.x, 1.0, _plan.area.size.y)
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.position = Vector3(0.0, GROUND_TOP - 0.5, _plan.area.get_center().y)
	body.add_child(shape)
	add_child(body)


## Quanto de neve há neste ponto: 1 = branco, 0 = a cor do chão de fora. Só a frente da cidade
## é branca na linha da mureta; os lados abrem com a montanha. "push" entorta a borda (m).
func _snow_left(at: Vector2, push: float) -> float:
	var share := inverse_lerp(-_half, _plan.trail_start.z, at.y)
	var side := lerpf(maxf(_half, FOREST_REACH), -_plan.trail_start.z, share)
	var white := 1.0 - smoothstep(0.0, SNOW_FADE, absf(at.x) - side + push)
	if absf(at.x) > _half + 1.0:
		white *= smoothstep(0.0, SNOW_FADE, -_half - at.y + push * 0.5)
	return white


## A altura da encosta dos lados acima do chão da vila (m): 0 na vila, na mureta da cidade e no
## pé da montanha.
func slope_height(at: Vector2) -> float:
	var out := absf(at.x) - SLOPE_FROM
	if out <= 0.0:
		return 0.0
	var rise := smoothstep(0.0, SLOPE_CREST, out) * (1.0 - smoothstep(SLOPE_CREST + 8.0, SLOPE_CREST + 44.0, out))
	var along := smoothstep(4.0, 34.0, -_half - at.y) * smoothstep(6.0, 46.0, at.y - _plan.trail_start.z)
	var waves := 1.0 + 0.22 * sin(at.y * 0.061 + signf(at.x) * 1.9) + 0.12 * sin(at.y * 0.137 + at.x * 0.05)
	return SLOPE_HEIGHT * rise * along * waves


## A neve do largo entrando no asfalto das três ruas em volta: uma faixa por cima do encontro.
func _build_yard_edge() -> void:
	var side := CityLayout.BLOCK_SIZE / 2.0
	var near := VillagePlan.PATH_START_Z
	var yard := Rect2(-side, -_half, side * 2.0, _half + near)
	# As duas ruas dos lados e a da praça, que leva os cantos.
	var strips: Array[Rect2] = [Rect2(-side - YARD_EDGE, -_half, YARD_EDGE + YARD_EDGE_IN, yard.size.y - YARD_EDGE_IN),
			Rect2(side - YARD_EDGE_IN, -_half, YARD_EDGE + YARD_EDGE_IN, yard.size.y - YARD_EDGE_IN),
			Rect2(-side - YARD_EDGE, near - YARD_EDGE_IN, (side + YARD_EDGE) * 2.0, YARD_EDGE + YARD_EDGE_IN)]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	tool.set_tangent(Plane(1.0, 0.0, 0.0, 1.0))
	for strip: Rect2 in strips:
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1)]:
			var spot := strip.position + strip.size * corner
			tool.add_vertex(Vector3(spot.x, YARD_EDGE_TOP, spot.y))
	var textures := CityDecor.pbr_textures(_biome.ground_folder)
	var material := ShaderMaterial.new()
	material.shader = SNOW_EDGE_SHADER
	material.set_shader_parameter("snow_albedo", textures["albedo"])
	material.set_shader_parameter("snow_normal", textures["normal"])
	# O largo é uma "rua coberta" do bioma: a faixa tem o mesmo tom e o mesmo relevo dela.
	material.set_shader_parameter("snow_tint", BiomeBuilder.street_material(_biome).albedo_color)
	material.set_shader_parameter("normal_strength", _biome.ground_normal_strength)
	material.set_shader_parameter("inset", YARD_EDGE_IN - 0.4)
	material.set_shader_parameter("snow_meters", _biome.ground_meters)
	material.set_shader_parameter("yard", Vector4(yard.get_center().x, yard.get_center().y, yard.size.x / 2.0, yard.size.y / 2.0))
	material.set_shader_parameter("reach", YARD_EDGE)
	var edge := MeshInstance3D.new()
	edge.name = "YardEdge"
	edge.mesh = tool.commit()
	edge.material_override = material
	edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(edge)


## Uma fita de pedra que segue a curva, do largo até a trilha.
func _build_path() -> void:
	var length := _plan.path.get_baked_length()
	var rows := ceili(length)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in rows + 1:
		var along := length * i / rows
		var at := _plan.path.sample_baked(along)
		var out := _plan.heading(along).cross(Vector3.UP)
		var width := lerpf(PATH_END, PATH_DRAWN, smoothstep(0.0, PATH_TAPER, length - along))
		for side: int in 2:
			tool.set_normal(Vector3.UP)
			tool.set_tangent(Plane(1.0, 0.0, 0.0, 1.0))
			tool.set_uv(Vector2(side, along))
			tool.add_vertex(at + out * width * (0.5 - side) + Vector3.UP * PATH_TOP)
	for i: int in rows:
		for index: int in [0, 1, 2, 1, 3, 2]:
			tool.add_index(i * 2 + index)
	var stones := CityDecor.pbr_textures(_biome.path_folder)
	var material := ShaderMaterial.new()
	material.shader = PATH_SHADER
	material.set_shader_parameter("stone_albedo", stones["albedo"])
	material.set_shader_parameter("stone_normal", stones["normal"])
	material.set_shader_parameter("stone_tint", _biome.path_tint)
	material.set_shader_parameter("snow_albedo", CityDecor.pbr_textures(_biome.ground_folder)["albedo"])
	material.set_shader_parameter("snow_tint", BiomeBuilder.snow_tint(_biome.ground_tint))
	material.set_shader_parameter("snow_meters", _biome.ground_meters)
	var path := MeshInstance3D.new()
	path.name = "Path"
	path.mesh = tool.commit()
	path.material_override = material
	path.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(path)


# --- O portão e os limites ---------------------------------------------------

func _build_gate() -> void:
	var gate := _plan.gate.place
	var banners: Array[Transform3D] = []
	for side: float in [-1.0, 1.0]:
		var foot := gate * Transform3D(Basis.IDENTITY, Vector3(side * GATE_TOWER_X, 0.0, 0.0))
		add_tower(foot, 2)
		add_lantern(gate * Transform3D(Basis.IDENTITY, Vector3(side * 3.6, GATE_BEAM_Y - 0.3, 0.0)), LAMP_ENERGY, 12.0)
		# Um estandarte para quem chega e outro para quem sai.
		for front: float in [0.0, PI]:
			banners.append(foot * Transform3D(Basis(Vector3.UP, front), Vector3.ZERO)
					* Transform3D(Basis.IDENTITY, Vector3(0.0, 4.9, VillageKit.MODULE + 0.1)))
	add_block(gate * Transform3D(Basis.IDENTITY, Vector3(0.0, GATE_BEAM_Y, 0.0)), Vector3(9.4, 0.45, 0.5), wood())
	add_block(gate * Transform3D(Basis.IDENTITY, Vector3(0.0, GATE_BEAM_Y + 0.3, 0.0)), Vector3(9.6, 0.16, 0.8), VillageKit.snow_material())
	add_banners(banners, "GateBanners")


func add_banners(spots: Array[Transform3D], node_name: String) -> void:
	var banners := RpgBanners.new()
	banners.name = node_name
	banners.category_id = category_id
	banners.spots = spots
	add_child(banners)


## A mureta de pedra dos dois lados e no fundo, com o vão da trilha: o limite da
## vila se vê. Em cima dela, uma parede invisível, como na mureta da cidade.
func _build_limits() -> void:
	var far_z := _plan.trail_start.z
	var middle := (-_half + far_z) / 2.0
	var length := -_half - far_z
	for side: float in [-1.0, 1.0]:
		_build_limit(Vector3(side * LIMIT_X, 0.0, middle), Vector2(LIMIT_WALL.x, length))
		var from := TrailDressing.WALL_OFFSET
		var width := LIMIT_X + LIMIT_WALL.x / 2.0 - from
		_build_limit(Vector3(side * (from + width / 2.0), 0.0, far_z + LIMIT_WALL.x / 2.0), Vector2(width, LIMIT_WALL.x))


func _build_limit(middle: Vector3, size: Vector2) -> void:
	# Em pedaços: uma caixa só, de 180 m, nunca sairia da tela.
	var along := Vector3(0.0, 0.0, 1.0) if size.y > size.x else Vector3(1.0, 0.0, 0.0)
	var length := maxf(size.x, size.y)
	var pieces := ceili(length / VillageKit.CELL)
	for i: int in pieces:
		var piece := Vector3(size.x, LIMIT_WALL.y, size.y)
		piece[along.max_axis_index()] = length / pieces
		var at := middle + along * ((i + 0.5) / pieces - 0.5) * length
		add_block(Transform3D(Basis.IDENTITY, at + Vector3.UP * LIMIT_WALL.y / 2.0), piece)
	add_solid(Transform3D(Basis.IDENTITY, middle + Vector3.UP * LIMIT_BARRIER / 2.0), Vector3(size.x, LIMIT_BARRIER, size.y))


# --- As casas ----------------------------------------------------------------

func _build_house(index: int) -> void:
	_houses.append(_add_house(_plan.houses[index], index, _game_of(_residents.resident_of(index))))


func _build_back_house(index: int) -> void:
	_add_house(_plan.back_houses[index], 100 + index, null)


## Os andares e o jeito da casa vêm do lugar, e não do jogo.
func _add_house(lot: VillagePlan.Lot, house_seed: int, game: SteamGame) -> VillageHouse:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([LAYOUT_SEED, house_seed])
	var is_narrow: bool = lot.walls().x < 6.0
	var floors := 2 if rng.randf() < 0.65 else (1 if is_narrow else 3)
	var house := VillageHouse.create(lot.walls(), floors, house_seed, game)
	house.name = _house_name(house_seed, game)
	house.category_id = category_id
	house.installable = true
	house.transform = lot.place
	house.batch = _batch
	add_child(house)
	_block(lot.place, lot.walls() + Vector2.ONE * VillageHouse.WALL_FACE * 2.0)
	house.set_night(_night)
	for reach: float in [0.0, 3.0]:
		_doors.append(house.transform * (house.portal_position() + Vector3(0.0, 0.0, reach)))
	return house


func _build_curve_tower() -> void:
	add_tower(_plan.tower.place, 6)


# --- A rua -------------------------------------------------------------------

func _build_lamps() -> void:
	var along := LAMP_SPACING / 2.0
	var side := 1.0
	# Na Leve, metade dos postes dá luz; os outros só brilham.
	var lit_step := 2 if _level == "leve" else 1
	# Nem na porta, nem onde ficam os dois primeiros amigos de quem mora ali, um de cada lado (27.4).
	var friends: Array[Vector3] = []
	for house: VillageHouse in _houses:
		for spot: Vector3 in VillageStops.DOOR_FRIENDS.slice(0, 2):
			friends.append(house.transform * (house.portal_position() + spot))
	var index := 0
	while along < _plan.castle.offset - VillagePlan.CASTLE_SIZE.y / 2.0 - 2.0:
		var foot := _plan.beside(along, side, LAMP_FROM_PATH_YARD if along < _plan.gate.offset - 8.0 else LAMP_FROM_PATH)
		if absf(along - _plan.gate.offset) < VillagePlan.GATE_SIZE.y or _near_any(foot.origin, _doors, LAMP_DOOR_GAP) \
				or _near_any(foot.origin, friends, LAMP_FRIEND_GAP):
			along += 1.0
			continue
		_lamp_spots.append(foot.origin)
		add_block(foot * Transform3D(Basis.IDENTITY, Vector3(0.0, LAMP_HEIGHT / 2.0, 0.0)), Vector3(0.15, LAMP_HEIGHT, 0.15), wood())
		add_block(foot * Transform3D(Basis.IDENTITY, Vector3(0.0, LAMP_HEIGHT - 0.12, 0.3)), Vector3(0.10, 0.10, 0.75), wood())
		add_lantern(foot * Transform3D(Basis.IDENTITY, Vector3(0.0, LAMP_HEIGHT - 0.17, LAMP_REACH)),
				LAMP_ENERGY if index % lit_step == 0 else 0.0, LAMP_RANGE)
		add_solid(foot * Transform3D(Basis.IDENTITY, Vector3(0.0, LAMP_HEIGHT / 2.0, 0.0)), Vector3(0.2, LAMP_HEIGHT, 0.2))
		along += LAMP_SPACING
		side = -side
		index += 1


static func _near_any(point: Vector3, others: Array[Vector3], distance: float) -> bool:
	return others.any(func(other: Vector3) -> bool: return point.distance_to(other) < distance)


## Uma carroça ou outra na beira do caminho, em toda qualidade.
func _build_wagons() -> void:
	var along := _plan.gate.offset + 12.0
	while _props.size() < WAGONS and along < _plan.castle.offset - 14.0:
		var foot := _plan.beside(along, 1.0 if _props.size() % 2 == 0 else -1.0, VillagePlan.PATH_WIDTH / 2.0 + 1.3)
		along += 1.5
		if _is_busy(foot * Vector3(1.1, 0.0, 0.0), 3.9) or _is_taken(Vector2(foot.origin.x, foot.origin.z), 1.8):
			continue
		_props.append(foot.origin)
		foot.basis = foot.basis * Basis(Vector3.UP, PI / 2.0)
		_batch.add(&"Prop_Wagon", foot)
		add_solid(foot * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, -1.1)), Vector3(1.9, 1.0, 4.0))
		along += 30.0


## As portas, os postes e a equipe já têm lugar: agora, onde os amigos param. O que vier depois
## (os caixotes) entra na mesma lista do que ninguém atravessa, longe das paradas.
func _choose_stops() -> void:
	_crew_paths.append(_crew_path(_crew_castle_place()))
	var doors: Array[Transform3D] = []
	for house: VillageHouse in _houses:
		doors.append(house.transform * Transform3D(Basis.IDENTITY, house.portal_position()))
	_stops = VillageStops.create(_plan, _spec, category_id, _blocks, doors, _lamp_spots, _crew_paths)


## Uma parte das paradas por vez. true = tem mais.
func _put_stops() -> bool:
	return _stops.put_next()


## Os bancos das paradas: o modelo da trilha, com a neve no encosto. O assento está limpo: alguém
## senta nele. Iguais em toda qualidade.
func _build_benches() -> void:
	var wood_mesh := TrailModels.mesh("benches", VillageStops.BENCH).duplicate() as Mesh
	wood_mesh.surface_set_material(0, TrailModels.wood(BENCH_WOOD))
	var size := VillageStops.BENCH_SIZE
	for stop: FriendPlace.Stop in _stops.published.stops:
		if stop.kind != FriendPlace.Kind.BENCH:
			continue
		_batch.add_mesh(wood_mesh, stop.place)
		_batch.add_mesh(VillageKit.mound(), stop.place * Transform3D(Basis.from_scale(BENCH_CAP), Vector3(0.0, size.y - 0.025, -0.065)))
		add_solid(stop.place * Transform3D(Basis.IDENTITY, Vector3(0.0, stop.seat / 2.0, 0.0)), Vector3(size.x, stop.seat, size.z))
		add_solid(stop.place * Transform3D(Basis.IDENTITY, Vector3(0.0, size.y / 2.0, -0.11)), Vector3(size.x, size.y, 0.12))


## Caixotes encostados na frente das casas, longe da porta e das paradas. Menos na Média e na Leve.
func _build_crates() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = LAYOUT_SEED
	for i: int in roundi(CRATES * _amount):
		var lot := _plan.houses[rng.randi_range(0, _plan.houses.size() - 1)]
		var walls := lot.walls()
		var size := rng.randf_range(0.6, 0.85)
		var foot := lot.place * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.25, 0.25)),
				Vector3((1.0 if i % 2 == 0 else -1.0) * (walls.x / 2.0 - 0.5), 0.0, walls.y / 2.0 + 0.75))
		if _is_busy(foot.origin, 1.6) or _is_in_the_way(foot.origin):
			continue
		_props.append(foot.origin)
		_batch.add(&"Prop_Crate", foot * Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3.ZERO))
		add_solid(foot * Transform3D(Basis.IDENTITY, Vector3(0.0, size * 0.53, 0.0)), Vector3.ONE * size * 1.08)


## Um caixote aqui atrapalharia quem para, ou a equipe da luz?
func _is_in_the_way(point: Vector3) -> bool:
	for stop: FriendPlace.Stop in _stops.published.stops:
		for spot: Transform3D in stop.spots:
			if point.distance_to(spot.origin) < CRATE_STOP_GAP:
				return true
	return _crew_paths.any(func(way: PackedVector3Array) -> bool:
			return Array(way).any(func(step: Vector3) -> bool: return point.distance_to(step) < CRATE_CREW_GAP))


## Tem porta, lampião ou enfeite a menos de "distance" m?
func _is_busy(point: Vector3, distance: float) -> bool:
	return _near_any(point, _doors, distance) or _near_any(point, _lamp_spots, distance) or _near_any(point, _props, distance)


# --- A equipe da luz ---------------------------------------------------------

## Uma equipe só para a vila toda. As casas já existem, e a rua também: dali em diante cada
## morador novo só ganha o lugar dele (_place_crew).
func _build_crew() -> void:
	_crew = LightCrew.new()
	_crew.name = "LightCrew"
	add_child(_crew)
	_crew.set_night(_night)  # o aviso da hora só sai quando ela muda
	_caretakers = Caretakers.new()
	_caretakers.name = "Caretakers"
	_caretakers.setup(_stops.published, _stops.chores, VillageKit.mound())
	add_child(_caretakers)
	for i: int in _houses.size():
		var house := _houses[i]
		house.light_came_on.connect(func() -> void:
				_crew.celebrate(house.portal)
				_caretakers.cheer(house.global_position))
		_place_crew(i)

	var place := _crew_castle_place()
	var spot := Marker3D.new()
	spot.name = "CrewSpot"
	spot.transform = place
	add_child(spot)
	var hook := place * Transform3D(Basis.IDENTITY, CREW_CASTLE_HOOK)
	add_block(hook * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.04, -0.2)), Vector3(0.08, 0.08, 0.5), wood())
	add_lantern(hook, LAMP_ENERGY, LAMP_RANGE)
	_castle_site = _crew.add_site(spot, _crew_paths[-1])
	_castle_site.lamp = CREW_CASTLE_HOOK + Vector3.UP * VillageKit.lantern().get_aabb().position.y * VillageHouse.LAMP_SCALE
	_castle_site.box_x = -CREW_BOX
	_pick_castle_game()


## A porta da casa nasce de novo quando o morador muda, no mesmo lugar: a equipe continua a
## cena na porta nova. A casa sem morador não tem porta, e a equipe a esquece sozinha.
func _place_crew(index: int) -> void:
	if _crew == null:
		return
	var house := _houses[index]
	if house.portal == null:
		_crew_sites.erase(index)
	elif _crew_sites.has(index):
		_crew_sites[index].portal = house.portal
		if house.is_lit():
			_crew.celebrate(house.portal)  # o morador novo já chegou pronto: a luz não avisa
	else:
		var site := _crew.add_site(house.portal, _crew_paths[index])
		site.lamp = house.lamp_spot()
		site.wall_z = house.wall_z()
		site.box_x = house.free_side() * CREW_BOX
		site.house_leads = true
		_crew_sites[index] = site


## O jogo que a equipe atende no castelo: entre os que não têm casa, o que está baixando;
## senão o pausado; senão o da fila. Sem nenhum, fica o último, para a festa ou a saída dele,
## menos se ele ganhou casa e não está pronto: aí a equipe o atende lá.
func _pick_castle_game() -> void:
	if _castle_site == null:
		return
	if _residents.house_of(_castle_site.next_id) >= 0 and InstallWatch.state_of(_castle_site.next_id) != InstallWatch.State.READY:
		_castle_site.next_id = 0
	var games := _residents.castle_games()
	for state: InstallWatch.State in [InstallWatch.State.DOWNLOADING, InstallWatch.State.PAUSED, InstallWatch.State.QUEUED]:
		for app_id: int in games:
			if InstallWatch.state_of(app_id) == state:
				_castle_site.next_id = app_id
				return


func _crew_castle_place() -> Transform3D:
	return _plan.castle.place * Transform3D(Basis.IDENTITY, Vector3(CREW_CASTLE.x, 0.0, CREW_CASTLE.y))


func _find_crew_path(index: int) -> void:
	var house := _houses[index]
	_crew_paths.append(_crew_path(house.transform * Transform3D(Basis.IDENTITY, house.portal_position())))


## Por onde a equipe chega a uma porta: brota na neve da beira do caminho, a poucos metros, vem
## pela rua e para na frente dela. Vale o primeiro jeito livre: antes a beira do lado da porta,
## depois a outra, e sempre do mais perto para o mais longe.
func _crew_path(door: Transform3D) -> PackedVector3Array:
	var near := _blocks.filter(func(lot: Array) -> bool: return _is_on(lot, door.origin, CREW_FROM.y + PATH_DRAWN))
	var at := _plan.path.get_closest_offset(door.origin)
	var side := signf((_plan.beside(at, 1.0, 1.0).affine_inverse() * door.origin).z) * -1.0
	for edge: float in [side, -side]:
		var reach := CREW_FROM.x
		while reach <= CREW_FROM.y:
			for way: float in [-1.0, 1.0]:
				var start := _plan.beside(at + reach * way, edge, CREW_EDGE).origin
				if _near_any(start, _doors, CREW_DOOR_GAP):
					continue
				var points := _crew_curve(door, start, at + reach * way * 0.5, side)
				if not _hits_any(points, near):
					return points
			reach += 0.5
	push_warning("Village: a equipe da luz não achou caminho livre até uma porta")
	return PackedVector3Array([_plan.path.sample_baked(at), door * Vector3(0.0, 0.0, CREW_STOP.y)])


## Da neve ("start") para a rua, na altura "along" do caminho, e dali para a frente da porta.
func _crew_curve(door: Transform3D, start: Vector3, along: float, side: float) -> PackedVector3Array:
	var lane := _plan.beside(along, side, CREW_LANE).origin
	var stop := door * Vector3(signf((door.affine_inverse() * start).x) * CREW_STOP.x, 0.0, CREW_STOP.y)
	var onward := _plan.heading(along) * signf(_plan.heading(along).dot(stop - start))
	var pull := lane.distance_to(stop) * 0.4
	var curve := Curve3D.new()
	curve.add_point(start)
	curve.add_point(lane, -onward * pull, onward * pull)
	curve.add_point(stop, door.basis.z * pull)
	var points := curve.get_baked_points()
	for i: int in points.size():
		points[i].y = GROUND_TOP
	return points


static func _hits_any(points: PackedVector3Array, blocks: Array[Array]) -> bool:
	for point: Vector3 in points:
		for block: Array in blocks:
			if _is_on(block, point, CREW_GAP):
				return true
	return false


## Vira nós o que as casas, o castelo e a rua juntaram, uma malha por chamada.
func _build_batches() -> bool:
	if not _batch.build_mesh(self).is_empty():
		return true
	for glass: Array in [[_window_batch, _window_glass], [_lamp_batch, _lamp_glass]]:
		for pane: MultiMeshInstance3D in (glass[0] as VillageKit.Batch).build(self):
			pane.material_override = glass[1]
			pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return false


# --- A mata ------------------------------------------------------------------

## Os pinheiros de uma faixa de FOREST_ROW m, de "from_z" para o norte. São os do
## bioma do bairro, na quantidade da qualidade gráfica.
func _build_forest(from_z: float) -> void:
	var pine := _pine()
	if pine == null:
		return
	if _trees == null:
		_trees = TreeModel.new()
		_trees.name = "Forest"
		_trees.dense = true
		add_child(_trees)
		if not _trees.setup(pine.source, _yard_trees(pine), pine.tint):
			return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([LAYOUT_SEED, roundi(from_z + _half)])
	var trees: Array[Transform3D] = []
	var trunks: Array[Transform3D] = []
	var to_z := maxf(from_z - FOREST_ROW, _plan.trail_start.z)
	var z := from_z
	while z > to_z:
		var x := -FOREST_REACH
		while x < FOREST_REACH:
			var spot := Vector2(x + rng.randf() * FOREST_STEP, z - rng.randf() * FOREST_STEP)
			var tree := _make_tree(rng, spot, pine)
			var keep := rng.randf() < _amount * lerpf(1.0, FOREST_FAR, smoothstep(LIMIT_X, FOREST_REACH, absf(spot.x)))
			x += FOREST_STEP
			if keep and _is_free(spot, to_z, tree.basis.x.length() * _trees.crown_radius()):
				trees.append(tree)
				if absf(spot.x) < LIMIT_X:
					trunks.append(tree)
		z -= FOREST_STEP
	_trees.add(trees)
	_add_trunks(trunks, pine)


func _pine() -> ScatterSpec:
	for spec: ScatterSpec in _biome.scatter:
		if spec.kind == "tree":
			return spec
	return null


func _make_tree(rng: RandomNumberGenerator, spot: Vector2, pine: ScatterSpec) -> Transform3D:
	var height := rng.randf_range(pine.height_range.x, pine.height_range.y)
	var turn := Basis(Vector3.UP, rng.randf() * TAU)
	return Transform3D(turn * Basis.from_scale(Vector3.ONE * height / _trees.model_height()), Vector3(spot.x, slope_height(spot), spot.y))


## As duas fileiras do largo. A estação do metrô fica no começo dele, sem árvore.
func _yard_trees(pine: ScatterSpec) -> Array[Transform3D]:
	var trees: Array[Transform3D] = []
	# A altura do modelo só se sabe depois de lido: esta leitura é a mesma do setup().
	var model_height: float = TreeModel.species(pine.source, pine.tint).get("height", 1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = LAYOUT_SEED
	for i: int in YARD_TREE_ROWS:
		var z := VillagePlan.PATH_START_Z - YARD_CLEAR - i * YARD_TREE_STEP
		for side: float in [-1.0, 1.0]:
			var height := rng.randf_range(pine.height_range.x, lerpf(pine.height_range.x, pine.height_range.y, 0.4))
			trees.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * height / model_height),
					Vector3(side * YARD_TREE_X, 0.0, z)))
	_add_trunks(trees, pine)
	return trees


## Cabe um pinheiro aqui? Fora do caminho e da mureta de pedra, e com a copa fora das
## casas, do castelo e da frente das portas.
func _is_free(spot: Vector2, far_z: float, crown: float) -> bool:
	if spot.y < far_z + 1.0 or spot.y > -_half - 4.0 or absf(absf(spot.x) - LIMIT_X) < 1.5:
		return false
	return not _is_taken(spot, crown) and _plan.distance_to_path(spot) > TREE_PATH_GAP


func _is_taken(spot: Vector2, margin: float) -> bool:
	for lot: Array in _taken:
		if _is_on(lot, Vector3(spot.x, 0.0, spot.y), margin):
			return true
	return false


## O ponto cai neste pedaço de chão, com "margin" metros a mais de cada lado?
static func _is_on(lot: Array, spot: Vector3, margin: float) -> bool:
	var local: Vector3 = lot[0] * spot
	var half_size: Vector2 = lot[1]
	return absf(local.x) < half_size.x + margin and absf(local.z) < half_size.y + margin


## Os troncos seguram quem anda, como no resto do bioma. A copa, não.
func _add_trunks(trees: Array[Transform3D], pine: ScatterSpec) -> void:
	if trees.is_empty() or pine.collision_radius <= 0.0:
		return
	var body := StaticBody3D.new()
	body.name = "Trunks"
	var trunk := CylinderShape3D.new()
	trunk.radius = pine.collision_radius
	trunk.height = BiomeScatter.COLLISION_HEIGHT_MAX
	for tree: Transform3D in trees:
		var shape := CollisionShape3D.new()
		shape.shape = trunk
		shape.position = tree.origin + Vector3.UP * trunk.height / 2.0
		body.add_child(shape)
	add_child(body, true)
