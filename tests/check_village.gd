extends SceneTree
## Teste da vila entre a cidade e a montanha (Fase 26.5), com as casas acesas e apagadas
## (Fase 26.8).
##
## Cobre:
##   - 1, 8, 24, 25 e 200 jogos no bairro: todo jogo tem UM lugar, os 24 mais jogados
##     moram nas casas da beira do caminho (o primeiro, a mais perto do portão), o
##     resto fica na estante do castelo (26.10), e dá para chegar a pé em todas as portas
##     e na frente da estante;
##   - os jogos da conta moram nas casas: aceso é o que está no disco, e o estado do
##     portal muda a casa na hora, nos dois sentidos, sem criar nem deixar nó;
##   - trocar o morador troca só a casa dele, e nenhum jogo fica com duas portas;
##   - a luz acende em sequência com o jogador por perto, e direto quando não há quem veja;
##   - o amigo aparece uma vez só, na porta (acesa ou apagada) ou ao lado da estante;
##   - a mata não entra em casa nenhuma nem no caminho, e a Leve tem menos árvores e
##     menos luzes; nenhuma luz da vila faz sombra;
##   - o acabamento (26.14), nas três qualidades: o chão é plano até a mureta de pedra e a
##     encosta sobe dos dois lados com a mata em cima; a neve do chão clareia as fachadas de
##     dia; o farol acende à noite; os sinos, a lareira e o vento tocam no canal que o menu
##     controla;
##   - a equipe da luz (26.12) chega às 24 portas e ao castelo por um caminho livre, da menor à
##     maior cidade, e na cidade de verdade trocar a qualidade não refaz as casas;
##   - a montanha atrás da vila existe da menor à maior cidade, com trilha;
##   - na cidade de verdade: o jogador anda da praça ao mirante sem parar em nada, em 1ª e
##     em 3ª pessoa, e no salão do castelo a câmera de trás nunca encolhe; a volta do jogo
##     cai na mesma porta, e trocar a qualidade refaz a montanha no
##     mesmo lugar;
##   - sem nenhum jogo do bairro, não há vila nem montanha, e a mureta fica inteira.
##
## Um caso só (ou alguns): ... -s res://tests/check_village.gd -- caminhos cidade

const PLACE_ID: String = "rpg"
## A meia-borda da cidade com 1 a 5 anéis de quarteirões (CityLayout.half_extent).
const HALVES: Array[float] = [62.0, 100.0, 138.0, 176.0, 214.0]
## A malha da busca de passagem (m) e o corpo que anda nela (o do jogador).
const GRID: float = 0.5
const BODY_RADIUS: float = 0.4
## O tempo da caminhada corre mais depressa, com o mesmo passo de física.
const WALK_SPEEDUP: int = 6
const FIRST_ID: int = 9500000
## Um jogo que não está em nenhuma biblioteca de teste.
const NOWHERE_ID: int = 999999001
const RESIDENTS_FILE: String = "user://village_falsa.json"

const At := preload("res://tests/friends_at.gd")

var failures: int = 0
var fake: GDScript


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	load("res://tests/quiet_friends.gd").install(root)
	fake = load("res://tests/fake_library.gd")
	var place := Profiles.district(PLACE_ID).place
	_check("o bairro mora num lugar próprio (o dado, no perfil)", place != null)
	if place != null:
		var only := OS.get_cmdline_user_args()
		for part: Array in [
				["jogos", _check_counts.bind(place)],
				["luzes", _check_lit_and_dark.bind(place)],
				["trocas", _check_moves.bind(place)],
				["sequencia", _check_light_sequence.bind(place)],
				["horas", _check_hours.bind(place)],
				["mata", _check_levels.bind(place)],
				["acabamento", _check_finish.bind(place)],
				["caminhos", _check_crew_ways.bind(place)],
				["montanha", _check_mountain.bind(place)],
				["cidade", _check_city],
				["vazia", _check_empty],
		]:
			if only.is_empty() or part[0] in only:
				await (part[1] as Callable).call()
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(0 if failures == 0 else 1)


# --- Só a vila ---------------------------------------------------------------

## "count" RPGs de mentira na conta, os "on_disk" primeiros no disco (-1 = todos). As horas são
## 100 x a ordem, embaralhadas, e os dois últimos ficam com zero.
func _games(count: int, on_disk: int = -1) -> Array[SteamGame]:
	var games: Array[SteamGame] = []
	var minutes := {}
	var store := root.get_node("StoreInfo")
	for i: int in count:
		var game := SteamGame.new()
		game.app_id = FIRST_ID + i
		game.name = "Jogo Falso %03d" % (i + 1)
		games.append(game)
		store._cache[str(game.app_id)] = {"fetched": int(Time.get_unix_time_from_system()), "hero": "", "header": "",
				"tags": [Profiles.district(PLACE_ID).tags[0]], "capsule": "", "capsule_2x": ""}
		if i < count - 2:
			minutes[game.app_id] = 100 * ((i * 7) % count + 1)
		else:
			minutes[game.app_id] = 0
	var disk: Array[SteamGame] = games.slice(0, count if on_disk < 0 else on_disk)
	var library := root.get_node("SteamLibrary")
	library._games = disk
	library._games_by_id.clear()
	for game: SteamGame in disk:
		library._games_by_id[game.app_id] = game
	library._games_loaded = true
	root.get_node("GameArt").allow_downloads = false
	fake.set_account(root, games)
	fake.set_on_disk(root, disk.map(func(game: SteamGame) -> int: return game.app_id))
	fake.set_playtimes(root, minutes)
	fake.forget_residents()
	return games


func _build(place: PlaceSpec, half: float, level: String) -> Node3D:
	var village: Node3D = load("res://worlds/city/village/village.gd").new()
	root.add_child(village)
	village.setup(place, half, PLACE_ID, Profiles.district(PLACE_ID).biome, level)
	while village.build_next():
		pass
	return village


func _check_counts(place: PlaceSpec) -> void:
	for count: int in [1, 8, 24, 25, 200]:
		await _check_count(place, count)


func _check_count(place: PlaceSpec, count: int) -> void:
	print("\n== %d jogo(s) ==" % count)
	_games(count)
	var library := root.get_node("SteamLibrary")
	var village := _build(place, HALVES[0], "alta")
	var plan: VillagePlan = village.get_plan()

	var by_house: Array[Node] = []
	var ids := {}
	for portal: Node in get_nodes_in_group("game_portal"):
		ids[portal.get("app_id")] = true
		by_house.append(portal.get_parent())
	var shelf: Node3D = village.get_castle().get_hall().get_shelf()
	for page: int in shelf.get_page_count():
		for app_id: int in shelf.get_visible_app_ids():
			ids[app_id] = true
		shelf.next_page()
	_check("cada jogo tem o seu lugar, e só um", ids.size() == count and by_house.size() + shelf.get_total() == count)
	_check("%d nas casas e %d na estante do castelo" % [by_house.size(), shelf.get_total()],
			by_house.size() == mini(count, plan.houses.size())
			and by_house.all(func(house: Node) -> bool: return house.get_parent() == village))
	var scenery := village.get_children().filter(func(n: Node) -> bool: return String(n.name).begins_with("SceneryHouse_"))
	_check("as casas que sobram são de cenário",
			scenery.size() == plan.houses.size() - by_house.size() + plan.back_houses.size())

	# As casas na ordem do caminho: as horas só descem, e a primeira tem o maior número.
	var in_order := true
	for i: int in by_house.size():
		var app_id: int = by_house[i].game.app_id
		in_order = in_order and (by_house[i] as Node3D).position.is_equal_approx(plan.houses[i].place.origin)
		if i > 0:
			in_order = in_order and maxi(library.get_playtime_minutes(app_id), 0) \
					<= maxi(library.get_playtime_minutes(by_house[i - 1].game.app_id), 0)
	_check("a casa mais perto do portão é a do jogo com mais horas", in_order)

	await physics_frame
	await physics_frame
	var reached := _walkable(plan)
	var closed: Array[String] = []
	for portal: Node in get_nodes_in_group("game_portal"):
		var spot: Vector3 = portal.get_return_transform().origin
		if not reached.has(_cell(Vector2(spot.x, spot.z))):
			closed.append(portal.get_parent().name)
	_check("dá para chegar a pé em toda porta %s" % [closed], closed.is_empty())
	var front: Vector3 = shelf.get_return_transform().origin
	_check("e na frente da estante", reached.has(_cell(Vector2(front.x, front.z))))
	_check("e atravessar o castelo até o pé da trilha", reached.has(_cell(Vector2(0.0, plan.trail_start.z + 1.5))))
	_check("ninguém sai da vila para o vazio", not reached.keys().any(func(cell: Vector2i) -> bool:
			return absf(cell.x * GRID) > village.LIMIT_X))
	village.free()
	await process_frame


# --- Acesa e apagada (26.8) --------------------------------------------------

func _set_state(app_id: int, state: String) -> void:
	fake.set_state(root, app_id, root.get_node("InstallWatch").State[state])


## A casa (ou null) onde o jogo aparece, pelo portal.
func _home_of(app_id: int) -> Node3D:
	var doors := get_nodes_in_group("game_portal").filter(func(p: Node) -> bool: return p.app_id == app_id)
	return doors[0].get_parent() if doors.size() == 1 else null


## O que se vê de fora: [janela forte, fumaça, lampiões com luz, geada, neve na porta], à noite.
func _look(house: Node3D) -> Array:
	return [house._glass_material.get_shader_parameter("glow") > 1.0, house._smoke.visible and house._smoke.emitting,
			house._lights.filter(func(l: Light3D) -> bool: return l.visible and l.light_energy > 1.0).size(),
			house._cover_material.get_shader_parameter("frost"),
			house._door_snow.any(func(snow: Node3D) -> bool: return snow.visible)]

const LIT: Array = [true, true, 2, 0.0, false]
const DARK: Array = [false, false, 0, 1.0, true]


## As casas em que o portal e o que se vê não combinam.
func _wrong_looks(village: Node) -> Array[String]:
	var wrong: Array[String] = []
	for house: Node3D in village._houses:
		if house.game == null:
			continue
		var is_ready: bool = root.get_node("InstallWatch").state_of(house.game.app_id) == root.get_node("InstallWatch").State.READY
		if house.portal.app_id != house.game.app_id or _look(house) != (LIT if is_ready else DARK):
			wrong.append("%s %s" % [house.name, _look(house)])
	return wrong


func _count_nodes(node: Node) -> int:
	return node.find_children("*", "", true, false).size()


func _check_lit_and_dark(place: PlaceSpec) -> void:
	print("\n== 30 RPGs na conta, 5 no disco ==")
	_games(30, 5)
	var village := _build(place, HALVES[0], "alta")
	village.set_night(1.0)
	call_group("city_night", "set_night", 1.0)
	call_group("city_windows", "set_windows", 1.0)
	var lit: Array = village._houses.filter(func(h: Node3D) -> bool: return h.is_lit())
	_check("24 casas com morador, 5 delas acesas", village._houses.all(func(h: Node3D) -> bool: return h.game != null) and lit.size() == 5)
	_check("as acesas são as dos jogos do disco, as mais perto do portão", lit == village._houses.slice(0, 5)
			and lit.all(func(h: Node3D) -> bool: return h.game.app_id < FIRST_ID + 5))
	_check("cada casa se vê como o jogo está %s" % [_wrong_looks(village)], _wrong_looks(village).is_empty())
	_check("quem sobrou na conta não tem porta: está na estante do castelo", get_nodes_in_group("game_portal").size() == 24
			and village.get_castle().get_hall().get_games().size() == 6)
	var bad_hands: Array[String] = []
	for house: Node3D in village._houses:
		var hand: Vector3 = house.portal.position + house.portal.hand_point.position
		var wall: float = house.walls.y / 2.0
		if absf(hand.x - house._door_x) > 0.4 or hand.y < 0.9 or hand.y > 1.15 or hand.z < wall or hand.z > wall + 0.2:
			bad_hands.append(house.name)
	_check("a mão alcança a argola de cada porta %s" % [bad_hands], bad_hands.is_empty())
	var bad_sides: Array[String] = []
	for house: Node3D in village._houses:
		var lamp: Vector3 = house.lamp_spot()
		if signf(lamp.x) == house.free_side() or absf(house.free_side()) != 1.0 or lamp.y < 1.95 or lamp.y > 2.2 \
				or lamp.z < house.wall_z() or not is_equal_approx(house.wall_z() + house.portal.position.z, house.walls.y / 2.0 + house.WALL_FACE):
			bad_sides.append(house.name)
	_check("a equipe acha o lampião, a parede e o lado livre %s" % [bad_sides], bad_sides.is_empty())

	# Os estados pelos quais uma porta passa, em ordem, e o que a casa mostra em cada um.
	var house: Node3D = village._houses[10]
	var app_id: int = house.game.app_id
	var portal: Node = house.portal
	var lights := [0]
	house.light_came_on.connect(func() -> void: lights[0] += 1)
	var before := _count_nodes(root)
	var wrong: Array[String] = []
	for step: Array in [["REQUESTED", DARK], ["QUEUED", DARK], ["DOWNLOADING", DARK], ["PAUSED", DARK], ["READY", LIT], ["NONE", DARK]]:
		_set_state(app_id, step[0])
		if _look(house) != step[1]:
			wrong.append("%s: %s" % [step[0], _look(house)])
	_check("só o jogo pronto acende, e desinstalar apaga, na hora %s" % [wrong], wrong.is_empty())
	_check("acender avisa uma vez", lights[0] == 1)
	for i: int in 10:
		_set_state(app_id, "READY" if i % 2 == 0 else "NONE")
		if house.is_lit() != (i % 2 == 0):
			wrong.append("troca %d" % i)
	await process_frame
	_check("dez trocas: a casa acompanha todas, com o mesmo portal", wrong.is_empty() and house.portal == portal and lights[0] == 6)
	_check("e nada sobra na cena (%d nós antes, %d depois)" % [before, _count_nodes(root)], _count_nodes(root) == before)
	_check("as outras casas não mudaram %s" % [_wrong_looks(village)], _wrong_looks(village).is_empty())
	village.free()
	await process_frame


## O jogo do castelo que se instala: ganha a casa do apagado menos jogado, e devolve se a pessoa
## cancelar.
func _check_moves(place: PlaceSpec) -> void:
	print("\n== a troca de morador ==")
	_games(30, 5)
	var village := _build(place, HALVES[0], "alta")
	call_group("city_night", "set_night", 1.0)
	call_group("city_windows", "set_windows", 1.0)
	var changes := [0]
	village.homes_changed.connect(func() -> void: changes[0] += 1)
	var before: Array = village._houses.map(func(h: Node3D) -> int: return h.game.app_id)
	var portals: Array = village._houses.map(func(h: Node3D) -> Node: return h.portal)
	var newcomer: int = range(FIRST_ID, FIRST_ID + 30).filter(func(id: int) -> bool: return not id in before)[0]
	var nodes := _count_nodes(root)
	_check("o do castelo não tem porta", _home_of(newcomer) == null)
	_set_state(newcomer, "DOWNLOADING")
	var house := _home_of(newcomer)
	_check("começou a baixar: ganha uma casa, apagada", house != null and _look(house) == DARK and changes[0] == 1)
	if house == null:
		village.free()
		return
	var index: int = village._houses.find(house)
	var owner_id: int = before[index]
	_check("a tabuleta, a placa e o nome são dele", house.name == "Building_%d" % newcomer
			and house.find_children("*", "Label3D", true, false).all(func(l: Label3D) -> bool: return l.text == house.game.name)
			and house.portal.get_game_name() == house.game.name)
	_check("só essa casa mudou", range(24).all(func(i: int) -> bool: return i == index or village._houses[i].portal == portals[i]))
	_check("quem saiu não tem mais porta, e nenhum jogo tem duas", _home_of(owner_id) == null
			and get_nodes_in_group("game_portal").size() == 24)
	# O dono instala o jogo dele no meio do download do outro: a casa é do dono.
	_set_state(owner_id, "READY")
	_check("o dono ficou pronto: a casa volta para ele, acesa, e o outro vai para uma apagada", _home_of(owner_id) == house
			and _look(house) == LIT and _home_of(newcomer) != null and _look(_home_of(newcomer)) == DARK
			and get_nodes_in_group("game_portal").size() == 24)
	_set_state(owner_id, "NONE")
	_set_state(newcomer, "NONE")
	_check("cancelou: o dono volta", _home_of(newcomer) == null and village._houses[index].game.app_id == owner_id)
	for i: int in 10:
		_set_state(newcomer, "DOWNLOADING" if i % 2 == 0 else "NONE")
	await process_frame
	_check("dez trocas e nada sobra na cena (%d nós antes, %d depois)" % [nodes, _count_nodes(root)], _count_nodes(root) == nodes)
	paused = true
	_set_state(newcomer, "DOWNLOADING")
	await process_frame
	_check("com o mundo em pausa (a busca aberta), nenhum portal some", _home_of(newcomer) == null and _home_of(owner_id) != null)
	paused = false
	await process_frame
	await process_frame
	_check("e a troca acontece quando a pausa acaba", _home_of(newcomer) != null)
	_set_state(newcomer, "READY")
	house = _home_of(newcomer)
	_check("ficou pronto: a casa é dele, acesa", house != null and _look(house) == LIT)
	# 26.15: a logo de quem chega ainda está sendo lida em outra thread. O quadro não espera por ela.
	var late: int = range(FIRST_ID, FIRST_ID + 30).filter(func(id: int) -> bool: return _home_of(id) == null)[0]
	var art := root.get_node("GameArt")
	var reading := Semaphore.new()
	art._pending["logo:%d" % late] = WorkerThreadPool.add_task(func() -> void:
		for i: int in 200:  # no máximo 2 s: quem esperar por ela na hora falha, e não trava o teste
			if reading.try_wait():
				return
			OS.delay_msec(10))
	_set_state(late, "DOWNLOADING")
	await process_frame
	await process_frame
	_check("com a logo ainda a caminho, a casa fica com o morador de antes, e nenhuma se esvazia",
			_home_of(late) == null and get_nodes_in_group("game_portal").size() == 24)
	reading.post()
	for i: int in 30:
		await process_frame
	_check("a logo chegou: a troca acontece sozinha", _home_of(late) != null
			and get_nodes_in_group("game_portal").size() == 24 and not village.is_processing())
	village.free()
	await process_frame

	# Uma casa de cenário que ganha morador, e volta a ser de cenário.
	_games(3, 1)
	village = _build(place, HALVES[0], "alta")
	nodes = _count_nodes(root)
	var guest := _new_account_game()
	_check("três moradores e 21 casas de cenário", village._houses.filter(func(h: Node3D) -> bool: return h.game == null).size() == 21)
	root.get_node("OwnedGames").loaded.emit()
	house = _home_of(guest)
	_check("um RPG novo na conta ocupa uma casa de cenário, apagada, com tabuleta e lampiões", house != null
			and not house.is_lit() and house._cover != null and house._lights.size() == 2)
	fake.set_account(root, root.get_node("OwnedGames")._account.filter(func(g: SteamGame) -> bool: return g.app_id != guest) as Array[SteamGame])
	root.get_node("OwnedGames").loaded.emit()
	await process_frame
	_check("saiu da conta: a casa volta a ser de cenário, acesa e sem porta", _home_of(guest) == null
			and village._houses[3].game == null and village._houses[3].is_lit() and village._houses[3].name == "SceneryHouse_3")
	_check("sem sobrar nada (%d nós antes, %d depois)" % [nodes, _count_nodes(root)], _count_nodes(root) == nodes)
	village.free()
	await process_frame

	# 25 no disco: um está na estante do castelo. Se ele ganha casa, sai de lá.
	_games(25)
	village = _build(place, HALVES[0], "alta")
	var hall: Node = village.get_castle().get_hall()
	_check("com 25 no disco, um fica na estante, sem porta", hall.get_games().size() == 1
			and get_nodes_in_group("game_portal").size() == 24)
	var last: int = hall.get_games()[0].app_id
	_check("pronto para abrir de lá", hall.get_shelf().is_game_ready(last))
	_set_state(last, "NONE")
	_check("desinstalado, continua na estante, apagado", hall.has_game(last) and not hall.get_shelf().is_game_ready(last))
	_set_state(village._houses[4].game.app_id, "NONE")
	_set_state(last, "DOWNLOADING")
	_check("ganhou a casa que se apagou, e tem uma porta só", _home_of(last) == village._houses[4]
			and get_nodes_in_group("game_portal").size() == 24 and not hall.has_game(last))
	village.free()
	await process_frame


## Põe mais um RPG na conta, fora do disco.
func _new_account_game() -> int:
	var game := SteamGame.new()
	game.app_id = FIRST_ID + 900
	game.name = "Jogo Que Chegou"
	var store := root.get_node("StoreInfo")
	store._cache[str(game.app_id)] = store._cache[str(FIRST_ID)].duplicate()
	var account: Array[SteamGame] = root.get_node("OwnedGames")._account.duplicate()
	account.append(game)
	fake.set_account(root, account)
	return game.app_id


func _check_light_sequence(place: PlaceSpec) -> void:
	print("\n== a luz que acende ==")
	_games(8, 1)
	var village := _build(place, HALVES[0], "alta")
	call_group("city_night", "set_night", 1.0)
	call_group("city_windows", "set_windows", 1.0)
	var house: Node3D = village._houses[3]
	var app_id: int = house.game.app_id
	house.set_process(false)
	var lights := [0]
	house.light_came_on.connect(func() -> void: lights[0] += 1)
	var nodes := _count_nodes(root)
	var player := Node3D.new()
	player.add_to_group("player")
	root.add_child(player)
	player.global_position = house.global_position + Vector3(0.0, 0.0, 10.0)

	_set_state(app_id, "READY")
	house.set_process(false)
	_check("com o jogador por perto, a luz não acende de uma vez", house.is_lit() and _look(house) != LIT and lights[0] == 0)
	# Em passos curtos: a janela vem antes dos lampiões, e eles antes da tabuleta e da neve.
	var order: Array[String] = []
	var time := 0.0
	while house._stage != null and time < 10.0:
		house._advance_light(0.05)
		time += 0.05
		var now := _look(house)
		for part: Array in [["janela", now[0]], ["lampiões", now[2] == 2], ["tabuleta", now[3] < 0.1], ["sinal", lights[0] == 1], ["neve", not now[4]]]:
			if part[1] and not part[0] in order:
				order.append(part[0])
	_check("a ordem: janela, lampiões, tabuleta, o aviso, a neve (veio %s)" % [order],
			order == (["janela", "lampiões", "tabuleta", "sinal", "neve"] as Array[String]))
	_check("em menos de 4 s (%.1f), com um aviso só" % time, time < 4.0 and lights[0] == 1)
	_check("e termina igual a uma casa acesa", _look(house) == LIT)
	await process_frame
	_check("sem deixar som nem neve na cena", _count_nodes(root) == nodes + 1)

	_set_state(app_id, "NONE")
	_set_state(app_id, "READY")
	house._advance_light(0.8)
	_set_state(app_id, "NONE")
	await process_frame
	_check("apagou no meio: fica apagada, sem nada na cena nem aviso", _look(house) == DARK
			and _count_nodes(root) == nodes + 1 and lights[0] == 1)

	var hub := root.get_node("HubWindow")
	hub.woke_up.emit()
	_set_state(app_id, "READY")
	_check("logo que o hub acorda, a casa só fica acesa", house._stage == null and _look(house) == LIT and lights[0] == 2)
	house._woke_ms = -100000
	_set_state(app_id, "NONE")
	hub.is_sleeping = true
	_set_state(app_id, "READY")
	hub.is_sleeping = false
	_check("com o hub dormindo também", house._stage == null and _look(house) == LIT)
	_set_state(app_id, "NONE")
	player.global_position += Vector3(0.0, 0.0, 200.0)
	_set_state(app_id, "READY")
	_check("e com o jogador longe", house._stage == null and _look(house) == LIT and lights[0] == 4)
	player.free()
	village.free()
	await process_frame


## A primeira lista vale para sempre: sem as horas lidas, ela não pode ir para o arquivo.
func _check_hours(place: PlaceSpec) -> void:
	print("\n== as horas ==")
	_games(8, 1)
	fake.set_playtimes(root, {})
	_build(place, HALVES[0], "leve").free()
	_check("sem as horas, a vila aparece e nada é gravado", not FileAccess.file_exists(RESIDENTS_FILE))
	_games(8, 1)
	_build(place, HALVES[0], "leve").free()
	_check("com elas, a lista vai para o arquivo", FileAccess.file_exists(RESIDENTS_FILE))
	fake.set_playtimes(root, {FIRST_ID + 7: 999999})
	# Como na abertura (26.15): passam quadros entre o preparo e o primeiro passo, e é esse
	# passo que decide os moradores, para a cidade pedir a arte deles antes das casas.
	var village: Node3D = load("res://worlds/city/village/village.gd").new()
	root.add_child(village)
	village.setup(place, HALVES[0], PLACE_ID, Profiles.district(PLACE_ID).biome, "leve")
	await process_frame
	village.build_next()
	_check("o primeiro passo decide os moradores, antes de a primeira casa subir",
			village.get_game_ids().size() == 8 and village._houses.is_empty())
	while village.build_next():
		pass
	_check("e jogar mais não muda ninguém de casa", village._houses[0].game.app_id != FIRST_ID + 7
			and village._houses[0].game.app_id == FIRST_ID)
	village.free()
	await process_frame


## A mata e as luzes, por qualidade gráfica.
func _check_levels(place: PlaceSpec) -> void:
	print("\n== a mata e as luzes ==")
	var trees: Array[int] = []
	var lit: Array[int] = []
	for level: String in ["leve", "media", "alta"]:
		_games(8)
		var village := _build(place, HALVES[0], level)
		var plan: VillagePlan = village.get_plan()
		var forest: Node3D = village.get_trees()
		var spots: Array = forest.get_transforms()
		trees.append(spots.size())
		village.set_night(1.0)
		var lights := village.find_children("*", "OmniLight3D", true, false)
		lit.append(lights.filter(func(l: Light3D) -> bool: return l.is_visible_in_tree() and l.light_energy > 0.0).size())
		if level == "alta":
			var lots: Array[VillagePlan.Lot] = plan.houses + plan.back_houses + ([plan.tower, plan.gate, plan.castle] as Array[VillagePlan.Lot])
			var in_house := 0
			var on_path := 0
			for tree: Transform3D in spots:
				var at := Vector2(tree.origin.x, tree.origin.z)
				var crown: float = tree.basis.x.length() * forest.crown_radius()
				if at.y < plan.gate.place.origin.z and plan.distance_to_path(at) < crown + VillagePlan.PATH_WIDTH / 2.0 - 0.5:
					on_path += 1
				for lot: VillagePlan.Lot in lots:
					var local: Vector3 = lot.place.affine_inverse() * tree.origin
					if absf(local.x) < lot.size.x / 2.0 + crown - 0.01 and absf(local.z) < lot.size.y / 2.0 + crown - 0.01:
						in_house += 1
			_check("nenhuma copa dentro de casa, torre ou castelo (%d de %d)" % [in_house, spots.size()], in_house == 0 and spots.size() > 200)
			_check("nem por cima do caminho (%d)" % on_path, on_path == 0)
			_check("nenhuma luz da vila faz sombra, e todas têm alcance curto", lights.all(func(l: OmniLight3D) -> bool:
					return not l.shadow_enabled and l.omni_range <= 20.0 and l.distance_fade_enabled))
			village.set_night(0.0)
			village.set_windows(0.0)
			_check("de dia, os lampiões da rua ficam apagados", village._lights.all(func(l: Light3D) -> bool: return not l.visible))
		village.free()
		await process_frame
	print("   árvores: %s; luzes acesas à noite: %s" % [trees, lit])
	_check_details(place)
	_check("menos árvores na Leve que na Média, e na Média que na Alta", trees[0] < trees[1] and trees[1] < trees[2])
	_check("menos luzes na Leve", lit[0] < lit[2])


## De longe, a vila larga só a peça miúda: parede, canto e telhado se desenham sempre.
func _check_details(place: PlaceSpec) -> void:
	_games(24)
	var village := _build(place, 100.0, "alta")
	var big: Array[Mesh] = []
	for piece: StringName in VillageKit.piece_names():
		if String(piece).begins_with("Wall_") or String(piece).begins_with("Roof_") or String(piece).begins_with("Corner_"):
			big.append(VillageKit.mesh(piece))
	var lost := 0
	var small := 0
	for lot: Node in village.get_children():
		if lot is MultiMeshInstance3D and (lot as MultiMeshInstance3D).visibility_range_end > 0.0:
			small += 1
			if (lot as MultiMeshInstance3D).multimesh.mesh in big:
				lost += 1
	_check("a peça miúda some de longe (%d lotes), a parede e o telhado não (%d)" % [small, lost], small > 50 and lost == 0)
	village.free()


# --- O acabamento (26.14) -----------------------------------------------------

## A mesma vila nas três qualidades: o que muda entre elas é a quantidade de enfeite.
func _check_finish(place: PlaceSpec) -> void:
	print("\n== o acabamento ==")
	# Um shader que não compila deixa a peça branca e lisa, e nada mais reclama: ele fica sem uniforms.
	for file: String in DirAccess.get_files_at("res://worlds/city/village"):
		if file.ends_with(".gdshader"):
			_check("%s compila" % file, not (load("res://worlds/city/village/" + file) as Shader).get_shader_uniform_list().is_empty())
	for level: String in ["leve", "media", "alta"]:
		_games(8, 4)
		var village := _build(place, HALVES[1], level)
		var plan: VillagePlan = village.get_plan()
		var problems := _ground_problems(village, plan)
		for tree: Transform3D in village.get_trees().get_transforms():
			if absf(tree.origin.y - village.slope_height(Vector2(tree.origin.x, tree.origin.z))) > 0.01:
				problems.append("árvore fora do chão em %s" % tree.origin)
				break

		var castle: Node3D = village.get_castle()
		var stone: ShaderMaterial = VillageKit.material("MI_Plaster")
		var seen: Array = []
		for night: float in [0.0, 1.0]:
			village.set_night(night)
			seen.append([stone.get_shader_parameter("bounce"), castle._halo.albedo_color.a, castle._flame.get_shader_parameter("strength")])
		if seen[0][0] <= 0.0 or seen[1][0] != 0.0:
			problems.append("a luz da neve nas fachadas: %s" % [seen])
		if seen[0][1] != 0.0 or seen[1][1] <= 0.5 or seen[0][2] <= 0.0 or seen[1][2] <= seen[0][2]:
			problems.append("o farol: %s" % [seen])
		var bells := castle.find_children("Bell*", "AudioStreamPlayer3D", true, false)
		if bells.size() != 2 or not bells.all(func(bell: AmbientEmitter) -> bool:
				return bell.bus == &"Ambiente" and bell.interval.x >= 30.0 and bell.max_distance > plan.path.get_baked_length()):
			problems.append("os sinos (%d)" % bells.size())
		if village._houses.size() != plan.houses.size() or village.get_node_or_null("YardEdge") == null:
			problems.append("falta casa ou a beirada do largo")
		_check("%s %s" % [level, "" if problems.is_empty() else problems], problems.is_empty())
		village.free()
		await process_frame


## O chão desenhado: plano onde se anda, a encosta dos dois lados, e branco até a montanha.
func _ground_problems(village: Node3D, plan: VillagePlan) -> Array[String]:
	var problems: Array[String] = []
	var ground: MeshInstance3D = village.get_node("Snow")
	var arrays := (ground.mesh as ArrayMesh).surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var highest := {-1.0: 0.0, 1.0: 0.0}
	# A cor do vértice é linear: em sRGB, a borda saía mais clara que o chão de fora, com quina reta.
	var border := 1.0
	for color: Color in colors:
		border = minf(border, color.r)
	if border > 0.04:
		problems.append("a borda da neve é mais clara que o chão de fora (%.3f)" % border)
	for i: int in points.size():
		var at := points[i]
		highest[1.0 if at.x > 0.0 else -1.0] = maxf(highest[1.0 if at.x > 0.0 else -1.0], at.y)
		if absf(at.x) <= plan.area.size.x / 2.0:
			if absf(at.y - village.GROUND_TOP) > 0.001:
				problems.append("o chão da vila sobe em %s" % at)
				break
			if colors[i].r < 0.99:
				problems.append("o chão da vila escurece em %s" % at)
				break
		if (at.z == plan.trail_start.z or at.z == plan.gate.place.origin.z) and absf(at.y - village.GROUND_TOP) > 0.001:
			problems.append("a encosta não acaba na borda, em %s" % at)
			break
	if highest[1.0] < 8.0 or highest[-1.0] < 8.0:
		problems.append("a encosta é baixa: %s" % highest)
	return problems


# --- Por onde a equipe da luz anda (26.12) -----------------------------------

## Conferido contra os corpos do mundo, e não contra a conta que a vila faz.
func _check_crew_ways(place: PlaceSpec) -> void:
	print("\n== o caminho da equipe da luz ==")
	for case: Array in [[HALVES[0], "alta"], [HALVES[1], "alta"], [HALVES[2], "alta"], [HALVES[3], "alta"], [HALVES[4], "alta"],
			[HALVES[1], "leve"], [HALVES[1], "media"]]:
		_games(30, 5)
		var village := _build(place, case[0], case[1])
		await physics_frame
		await physics_frame
		var plan: VillagePlan = village.get_plan()
		var crew: Node3D = village._crew
		var wrong: Array[String] = []
		var lengths: Array[float] = []
		for site: RefCounted in crew._sites:
			var label: String = "castelo" if site.portal is Marker3D else str(site.portal.get_parent().name)
			var points: PackedVector3Array = site.path.get_baked_points()
			var length: float = site.path.get_baked_length()
			lengths.append(length)
			if length < 6.0 or length > 20.0:
				wrong.append("%s: caminho de %.1f m" % [label, length])
			wrong.append_array(_bad_steps(points, label))
			wrong.append_array(_bad_ends(site, plan, label))
			wrong.append_array(_bad_posts(site, label))
			if label == "castelo":
				var stop := points[points.size() - 1]
				_check("nenhuma árvore pode nascer onde ela para no castelo", village._is_taken(Vector2(stop.x, stop.z), 0.0))
		print("   borda a %.0f m, %s: caminhos de %.1f a %.1f m" % [case[0], case[1], lengths.min(), lengths.max()])
		_check("borda a %.0f m, %s: 24 portas e o castelo, tudo livre e plano %s" % [case[0], case[1], wrong.slice(0, 4)],
				wrong.is_empty() and lengths.size() == 25)
		village.free()
		await process_frame


## Cada pedaço do caminho: nada sólido onde um robô passa, no chão de verdade e sem subida.
func _bad_steps(points: PackedVector3Array, label: String) -> Array[String]:
	var wrong: Array[String] = []
	var space := root.world_3d.direct_space_state
	for i: int in points.size():
		var hit := _solid_at(points[i], 0.45)
		if not hit.is_empty():
			wrong.append("%s: %s no caminho" % [label, hit])
		var ray := PhysicsRayQueryParameters3D.create(points[i] + Vector3.UP * 2.0, points[i] + Vector3.DOWN * 2.0)
		var ground := space.intersect_ray(ray)
		if ground.is_empty() or absf(ground["position"].y - points[i].y) > 0.05:
			wrong.append("%s: fora do chão" % label)
		if i > 0:
			var step := points[i] - points[i - 1]
			if absf(step.y) > tan(deg_to_rad(40.0)) * Vector2(step.x, step.z).length():
				wrong.append("%s: sobe demais" % label)
	return wrong


## Eles brotam na neve, fora da rua e da frente de toda porta, e param ao lado do meio da porta.
func _bad_ends(site: RefCounted, plan: VillagePlan, label: String) -> Array[String]:
	var wrong: Array[String] = []
	var start: Vector3 = site.path.get_point_position(0)
	if plan.distance_to_path(Vector2(start.x, start.z)) < 3.9:
		wrong.append("%s: brotam na rua" % label)
	for portal: Node3D in get_nodes_in_group("game_portal"):
		var local := portal.global_transform.affine_inverse() * start
		if absf(local.x) < 1.2 and local.z > -1.0 and local.z < 5.0:
			wrong.append("%s: brotam na frente de %s" % [label, portal.get_parent().name])
	var stop: Vector3 = site.frame().affine_inverse() * site.path.get_point_position(site.path.point_count - 1)
	if absf(stop.x) < 0.6 or absf(stop.x) > 1.2 or stop.z < 1.5 or stop.z > 2.5:
		wrong.append("%s: param em %v" % [label, stop])
	return wrong


## Os lugares em que trabalham, cochilam e comemoram.
func _bad_posts(site: RefCounted, label: String) -> Array[String]:
	var wrong: Array[String] = []
	var posts: Array[Vector3] = [site.at(site.lamp.x, site.foot_z() + 0.26), site.at(site.bulb_x(0.6), site.foot_z() + 0.22),
			site.at(site.bulb_x(0.75), 1.1), site.box_post(), site.box_place().origin, site.seat(0), site.seat(1), site.seat(2)]
	for x: float in [-0.85, 0.0, 0.85]:
		posts.append(site.at(x, 1.35))
	for i: int in posts.size():
		var hit := _solid_at(posts[i], 0.25)
		if not hit.is_empty():
			wrong.append("%s: %s no lugar %d" % [label, hit, i])
	return wrong


## O que é sólido em volta deste ponto ("" = nada), da canela ao alto de um robô.
func _solid_at(point: Vector3, radius: float) -> String:
	var body := CylinderShape3D.new()
	body.radius = radius
	body.height = 0.7
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.transform.origin = Vector3(point.x, 0.45, point.z)
	var hits := root.world_3d.direct_space_state.intersect_shape(query, 1)
	return "" if hits.is_empty() else "%s/%s" % [hits[0]["collider"].get_parent().name, hits[0]["collider"].name]


## Com a cidade inteira: a equipe trabalha na porta certa, já na hora certa do dia. Trocar a
## qualidade no meio refaz a montanha, mas não as casas: a porta é a mesma, e ela segue ali.
func _check_crew_in_city(city: Node, village: Node3D) -> void:
	var crew: Node3D = village._crew
	var player = city.get_node("Player")
	var house: Node3D = village._houses.filter(func(h: Node3D) -> bool: return not h.is_lit())[0]
	var app_id: int = house.game.app_id
	var doors: Array = village._houses.map(func(h: Node3D) -> Node: return h.portal)
	_check("a equipe sabe a hora da cidade", is_equal_approx(crew._night, city._day_night.get_night()))
	_set_state(app_id, "DOWNLOADING")
	player.teleport_to(house.portal.get_return_transform())
	await create_timer(0.8).timeout
	var works := func() -> bool: return crew.get_portal() == house.portal and crew._robots.size() == 3 \
			and crew._robots.all(func(r: Node3D) -> bool: return r.is_visible_in_tree() \
					and r.global_position.distance_to(house.portal.global_position) < 3.0)
	_check("chegou perto de uma porta que baixa: os três estão nela", works.call())
	var config := root.get_node("AppConfig")
	var original: String = config.get_quality()
	config.set_quality("leve" if original != "leve" else "alta")
	while city._backdrop_rebuilding:
		await process_frame
	await create_timer(0.6).timeout
	_check("trocar a qualidade não refaz as casas (as portas são as mesmas), e a equipe segue na dela",
			village._houses.map(func(h: Node3D) -> Node: return h.portal) == doors and works.call())
	config.set_quality(original)
	while city._backdrop_rebuilding:
		await process_frame
	_check("nem voltar", works.call())
	_set_state(app_id, "NONE")
	player.teleport_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.2, 0.0)))
	await create_timer(0.8).timeout
	_check("cancelado e com o jogador longe: não sobra ninguém", crew.get_mode() == crew.Mode.AWAY
			and crew._sites.all(func(site: RefCounted) -> bool: return site.kit == null))


func _cell(point: Vector2) -> Vector2i:
	return Vector2i((point / GRID).round())


## Os pontos do chão onde o corpo do jogador cabe e a que se chega do portão.
func _walkable(plan: VillagePlan) -> Dictionary[Vector2i, bool]:
	var body := CylinderShape3D.new()
	body.radius = BODY_RADIUS
	body.height = 1.5
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	var space := root.world_3d.direct_space_state
	# Só os lados: ao sul fica a mureta da cidade e ao norte a trilha, que aqui não existem.
	var area := plan.area.grow_individual(4.0, 0.0, 4.0, 0.0)
	var start := _cell(Vector2(plan.gate.place.origin.x, plan.gate.place.origin.z))
	var reached: Dictionary[Vector2i, bool] = {start: true}
	var open: Array[Vector2i] = [start]
	while not open.is_empty():
		var from: Vector2i = open.pop_back()
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var to := from + step
			if reached.has(to) or not area.has_point(Vector2(to) * GRID):
				continue
			query.transform.origin = Vector3(to.x * GRID, 1.05, to.y * GRID)
			if space.intersect_shape(query, 1).is_empty():
				reached[to] = true
				open.append(to)
	return reached


# --- A montanha atrás dela ---------------------------------------------------

func _check_mountain(place: PlaceSpec) -> void:
	print("\n== a montanha recuada, da menor à maior cidade ==")
	var spec := Profiles.district(PLACE_ID).biome.backdrop
	var counts: Array[int] = [4, 4]
	var sector: DistrictSector = SectorLayout.plan(counts, 0, [], 0)[0]
	var first_chunks := 0
	for half: float in HALVES:
		var terrain: Node3D = load("res://worlds/city/biome/backdrop_terrain.gd").new()
		var ok: bool = terrain.setup(spec, sector, half, place)
		_check("borda a %.0f m: tem montanha e trilha" % half, ok)
		if ok:
			var plan := VillagePlan.create(place, half)
			var points: PackedVector3Array = terrain.trail_world_points()
			var foot := Vector2(points[0].x, points[0].z).distance_to(Vector2(plan.trail_start.x, plan.trail_start.z))
			var chunks: int = terrain._coords.size()
			if first_chunks == 0:
				first_chunks = chunks
			print("   raio %.0f a %.0f m, %d pedaços, a trilha a %.1f m do fim do caminho, mirante a %.0f m de altura"
					% [half + place.depth, terrain.field.outer_radius, chunks, foot, terrain.lookout_world().y])
			_check("a trilha começa onde o caminho da vila acaba", foot < 3.0)
			_check("a montanha não encolhe", terrain.field.outer_radius - half - place.depth >= place.mountain_room - 0.1)
			_check("nem dobra de custo", chunks < first_chunks * 2)
			_check_lookout(terrain)
		terrain.free()


## O mirante e o pé da trilha servem em toda cidade: a plataforma existe, com a vista
## livre de lanterna, e o quintal da cabana cabe e é plano.
func _check_lookout(terrain: Node3D) -> void:
	var deck_script: GDScript = load("res://worlds/city/biome/lookout_deck.gd")
	var along: Vector2 = deck_script.direction(terrain.field, terrain.trail)
	_check("o mirante tem a plataforma", along != Vector2.ZERO)
	var eye: Vector3 = deck_script.view_spot(terrain.field, terrain.trail, along)
	var closest := INF
	for lantern: Vector3 in deck_script.layout(deck_script.site(terrain.field, terrain.trail))["lanterns"]:
		closest = minf(closest, Vector2(lantern.x - eye.x, lantern.z - eye.z).length())
	_check("nenhuma lanterna na frente da vista (%.1f m)" % closest, closest >= 2.0)
	var yard: Rect2 = load("res://worlds/city/home_cabin.gd").yard()
	var fits: bool = terrain.reserve_trailhead(yard)
	_check("a cabana cabe no pé da trilha", fits)
	if not fits:
		return
	var spot: Transform3D = terrain.trailhead_spot()
	var worst := 0.0
	for i: int in 9:
		for j: int in 9:
			var p := spot * Vector3(yard.position.x + yard.size.x * i / 8.0, 0.0, yard.position.y + yard.size.y * j / 8.0)
			worst = maxf(worst, absf(terrain.field.surface_at(Vector2(p.x, p.z)) - spot.origin.y))
	_check("com o quintal plano (pior: %.2f m)" % worst, worst < 0.25)


# --- Na cidade ---------------------------------------------------------------

func _make_city(count: int, without_place: bool) -> Node:
	var games: Array = load("res://tests/fake_library.gd").install(root, count, true, true)
	if without_place:
		var store := root.get_node("StoreInfo")
		for game: SteamGame in games:
			if root.get_node("GameCategories").get_category_id(game.app_id) == PLACE_ID:
				store._cache[str(game.app_id)]["tags"] = [Profiles.district("acao").tags[0]]
		fake.set_account(root, games)  # nem na conta (26.8.1)
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = false
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	return city


func _barriers(city: Node) -> int:
	return city.get_children().filter(func(n: Node) -> bool: return String(n.name).begins_with("Barrier")).size()


func _check_city() -> void:
	print("\n== na cidade ==")
	var city := await _make_city(27, false)
	var villages := get_nodes_in_group(&"village")
	_check("a cidade tem a vila", villages.size() == 1)
	if villages.is_empty():
		city.free()
		return
	var village: Node3D = villages[0]
	var plan: VillagePlan = village.get_plan()
	var half: float = city._backdrop_half
	_check("a vila começa na mureta da cidade", is_equal_approx(plan.gate.place.origin.z, -half))
	_check("a mureta tem um vão só, o do portão", _barriers(city) == 5)
	_check("o mapa conhece o chão da vila", city._map.zone_rects(PLACE_ID).any(
			func(zone: Rect2) -> bool: return zone.is_equal_approx(plan.area)))
	var air: Node = city.get_node("BiomeAtmosphere_%s" % PLACE_ID)
	_check("o vento da montanha se ouve na vila", plan.houses.all(func(lot: VillagePlan.Lot) -> bool:
			return air.wind_weights(lot.front()).x == 1.0))
	_check("nenhum prédio do bairro na grade", not city._district_cells.has(PLACE_ID)
			and city.get_node_or_null("DistrictGate_%s" % PLACE_ID) == null)

	_check_friends(city, village)
	await _check_return(city, village)
	await _check_quality(city, plan)
	await _check_crew_in_city(city, village)
	for view: String in ["first", "third"]:
		await _check_walk(city, plan, view)
	city.queue_free()
	await process_frame
	await process_frame


## O amigo aparece uma vez só: na porta do jogo, acesa ou apagada, ou ao lado da estante do
## castelo; na praça, só se o jogo não está na cidade.
func _check_friends(city: Node, village: Node3D) -> void:
	var service := root.get_node("FriendsService")
	var dark: Node3D = village._houses.filter(func(h: Node3D) -> bool: return not h.is_lit())[0]
	var known: Array = get_nodes_in_group("game_portal").map(func(p: Node) -> int: return p.app_id)
	var homeless: Array = root.get_node("OwnedGames").get_games().filter(func(g: SteamGame) -> bool:
			return root.get_node("GameCategories").get_category_id(g.app_id) == PLACE_ID and not g.app_id in known)
	_check("há porta apagada e jogo sem porta para o teste", dark != null and not homeless.is_empty())
	if homeless.is_empty():
		return
	var saved: Array[SteamFriend] = service._friends
	var friends: Array[SteamFriend] = []
	for game_id: int in [dark.game.app_id, homeless[0].app_id, NOWHERE_ID]:
		var friend := SteamFriend.new()
		friend.steam_id = "amigo-%d" % game_id
		friend.name = "Amigo Inventado"
		friend.status = SteamFriend.Status.ONLINE
		friend.game_id = game_id
		friends.append(friend)
	service._set_friends(friends)
	var spots := func() -> Array:
		var plaza: Array = At.nowhere(self).map(func(npc: Node) -> int: return npc.friend.game_id)
		var doors: Array = []
		for portal: Node in get_nodes_in_group("game_portal"):
			doors.append_array(At.door(self, portal).map(func(npc: Node) -> int: return npc.friend.game_id))
		var hall: Array = At.door(self, village.get_castle().get_hall()).map(func(npc: Node) -> int: return npc.friend.game_id)
		return [plaza, doors, hall]
	_check("o que joga o da porta apagada está nela; o do castelo, no salão; o outro, na praça (%s)" % [spots.call()],
			spots.call() == [[NOWHERE_ID], [dark.game.app_id], [homeless[0].app_id]])
	# A consulta de 60 em 60 s traz a mesma lista: ninguém pisca (Fase 27.1).
	var here: Array = get_nodes_in_group(&"friend_npc").filter(func(npc: Node) -> bool: return npc.friend in friends)
	service._set_friends(friends)
	_check("a mesma lista de novo: os mesmos três corpos, também no castelo", here.size() == 3
			and get_nodes_in_group(&"friend_npc").filter(func(npc: Node) -> bool: return npc.friend in friends) == here)
	var salon: Node = village.get_castle().get_hall()
	_check("na porta da vila e no castelo, os pés no piso", is_equal_approx(_height_of(At.door(self, salon)[0]), salon.FLOOR_TOP)
			and is_equal_approx(_height_of(At.door(self, dark.portal)[0]), village.GROUND_TOP)
			and is_equal_approx(_height_of(At.nowhere(self)[0]), 0.045))
	_set_state(homeless[0].app_id, "DOWNLOADING")
	_check("o jogo ganhou casa: o amigo sai do salão e vai para a porta (%s)" % [spots.call()],
			spots.call()[0] == [NOWHERE_ID] and spots.call()[1].count(homeless[0].app_id) == 1
			and not spots.call()[2].has(homeless[0].app_id))
	_set_state(homeless[0].app_id, "NONE")
	_check("e volta, se o download for cancelado (%s)" % [spots.call()], spots.call()[2].count(homeless[0].app_id) == 1
			and spots.call()[0] == [NOWHERE_ID] and not spots.call()[1].has(homeless[0].app_id))
	var launcher := root.get_node("GameLauncher")
	_check("um jogo com lugar na cidade, aberto por fora, faz o hub dormir; um que não está nela, não",
			launcher._is_city_game(dark.game.app_id) and launcher._is_city_game(homeless[0].app_id)
			and not launcher._is_city_game(NOWHERE_ID))
	service._set_friends(saved)


## A que altura (m) ficam os pés dele.
func _height_of(npc: Node) -> float:
	return At.crowd(self).where_is(npc.friend.steam_id).y


func _check_return(city: Node, village: Node3D) -> void:
	var player = city.get_node("Player")
	var launcher := root.get_node("GameLauncher")
	var wrong: Array[String] = []
	for portal: Node in get_nodes_in_group("game_portal"):
		if not village.is_ancestor_of(portal):
			continue
		player.teleport_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.2, 0.0)))
		launcher.session_ended.emit(portal.get("app_id"), null, true, "")
		await physics_frame
		var door: Vector3 = portal.global_position
		var here: Vector3 = player.global_position
		if Vector2(here.x - door.x, here.z - door.z).length() > 3.5:
			wrong.append(portal.get_parent().name)
	_check("a volta do jogo cai na mesma porta %s" % [wrong], wrong.is_empty())


func _check_quality(city: Node, plan: VillagePlan) -> void:
	var config := root.get_node("AppConfig")
	var original: String = config.get_quality()
	var before: Node3D = city.get_node("BackdropTerrain_%s" % PLACE_ID)
	var foot: Vector3 = before.trail_world_points()[0]
	var trees: Node = city.get_node("Village_%s/Forest" % PLACE_ID)
	var far: float = trees.swap_distance(original, true)
	var other := "leve" if original != "leve" else "alta"
	config.set_quality(other)
	while city._backdrop_rebuilding:
		await process_frame
	var after: Node3D = city.get_node("BackdropTerrain_%s" % PLACE_ID)
	_check("trocar a qualidade refaz a montanha", after != before)
	_check("no mesmo lugar, atrás da vila", after.trail_world_points()[0].distance_to(foot) < 1.0
			and after.field.outer_radius > absf(plan.trail_start.z) + 200.0)
	_check("a mata da vila troca a árvore pela foto mais perto na Leve",
			(trees.swap_distance(other, true) < far) == (other == "leve"))
	config.set_quality(original)
	while city._backdrop_rebuilding:
		await process_frame


## Da praça ao mirante, correndo, com a física e as teclas de verdade. Em 3ª pessoa, a câmera
## vai atrás do corpo: dentro do salão do castelo, nada pode puxá-la para perto.
func _check_walk(city: Node, plan: VillagePlan, view: String) -> void:
	print("  -- %s pessoa --" % ("1ª" if view == "first" else "3ª"))
	var config := root.get_node("AppConfig")
	var original: String = config.get_view()
	config.set_view(view)
	var in_hall := 0
	var shortest := INF
	var terrain: Node3D = city.get_node("BackdropTerrain_%s" % PLACE_ID)
	var route: PackedVector3Array = plan.path.get_baked_points()
	route.append_array(terrain.trail_world_points())
	var player = city.get_node("Player")
	player.set_indoors(false)
	player.teleport_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.2, -15.0)))
	for i: int in 10:
		await physics_frame
	var ticks := Engine.physics_ticks_per_second
	Engine.physics_ticks_per_second = ticks * WALK_SPEEDUP
	Engine.time_scale = WALK_SPEEDUP
	Input.action_press("sprint")
	Input.action_press("move_forward")
	var near := 0
	var slowest := INF  # o menor avanço num segundo de caminhada (m)
	var slow_at := Vector3.ZERO
	var second_ago: Array[Vector3] = []
	var worst_off := 0.0
	var goal: Vector3 = terrain.lookout_world()
	for frame: int in ticks * 240:
		await physics_frame
		var here: Vector3 = player.global_position
		var in_castle: Vector3 = plan.castle.place.affine_inverse() * here
		if view == "third" and absf(in_castle.z) < 10.0:
			in_hall += 1
			shortest = minf(shortest, player.get_arm_length())
		var best := INF
		for i: int in range(near, mini(near + 24, route.size())):
			var distance := Vector2(here.x - route[i].x, here.z - route[i].z).length()
			if distance < best:
				best = distance
				near = i
		if near > 0:
			worst_off = maxf(worst_off, best)
		second_ago.append(here)
		if second_ago.size() > ticks:
			var advance := here.distance_to(second_ago.pop_front())
			if advance < slowest and frame > ticks * 2:
				slowest = advance
				slow_at = here
		if near >= route.size() - 2 or here.distance_to(goal) < 4.0 or slowest < 0.2:
			break
		var ahead := near
		while ahead < route.size() - 1 and Vector2(here.x - route[ahead].x, here.z - route[ahead].z).length() < 1.8:
			ahead += 1
		player.rotation.y = atan2(here.x - route[ahead].x, here.z - route[ahead].z)
	Input.action_release("move_forward")
	Input.action_release("sprint")
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = ticks
	print("   chegou a %.1f m do mirante; o segundo mais lento: %.1f m, em %v; o mais longe do meio: %.2f m"
			% [player.global_position.distance_to(goal), slowest, slow_at, worst_off])
	_check("o jogador anda da praça ao mirante", near >= route.size() - 2 or player.global_position.distance_to(goal) < 4.0)
	_check("sem parar em nada (sempre mais de 2 m por segundo)", slowest > 2.0)
	if view == "third":
		_check("a câmera de trás atravessa o salão inteira (%.2f m, em %d quadros)" % [shortest, in_hall],
				player.is_third_person() and in_hall > 60 and shortest > player.ARM_LENGTH_OUTDOOR - 0.1)
	config.set_view(original)


# --- Sem jogo do bairro ------------------------------------------------------

func _check_empty() -> void:
	print("\n== nenhum jogo do bairro ==")
	var city := await _make_city(12, true)
	_check("sem vila", get_nodes_in_group(&"village").is_empty())
	_check("sem montanha nem trilha", get_nodes_in_group(&"mountain_trail").is_empty())
	_check("a mureta fica inteira", _barriers(city) == 4)
	_check("cada jogo continua com a sua porta", get_nodes_in_group("game_portal").size() == 12)
	city.free()


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
