extends SceneTree
## Teste do salão do castelo e da estante dele (Fase 26.10), com RPGs inventados.
##
## Cobre:
##   - a estante tem os RPGs da conta que não têm casa, e só eles, prontos ou para instalar;
##     nenhum jogo tem porta no castelo;
##   - ela se refaz quando um morador muda, quando um download termina e quando a lista da
##     conta chega; com o mundo em pausa, espera;
##   - vazia, diz que todos têm casa; com centenas, só monta as caixas da página;
##   - "onde fica este jogo" (Village.find_game) responde para quem tem casa, para quem está
##     na estante e para quem não está em lugar nenhum, sem mexer em nada;
##   - o salão: teto na passagem inteira, chão de pedra, nada no caminho, e sem neve dentro;
##   - a capa pronta tem brilho próprio e a apagada não, e nenhum nome é partido no meio (26.14);
##   - o amigo que joga um jogo de lá fica ao lado da estante, sem tampar caixa nem caminho;
##   - na cidade: a volta do jogo cai na frente da estante, na página dele; o mural da casa
##     leva até lá; o metrô conta só os prontos; a estante da casa continua igual.
##
## Um caso só: ... -s res://tests/check_castle.gd -- salao

const PLACE_ID: String = "rpg"
const HALF: float = 62.0
const FIRST_ID: int = 9600000
const NOWHERE_ID: int = 999999001
const EMPTY_TEXT: String = "Por enquanto, todos os seus RPGs têm casa na vila"

const At := preload("res://tests/friends_at.gd")

var failures: int = 0
var fake: GDScript
var watch: Node
var owned: Node
## A metade livre do caminho dentro do castelo (o VillageRoute usa autoloads: só com load).
var free_half: float


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	load("res://tests/quiet_friends.gd").install(root)
	fake = load("res://tests/fake_library.gd")
	watch = root.get_node("InstallWatch")
	owned = root.get_node("OwnedGames")
	free_half = load("res://worlds/city/village/village_route.gd").FREE_HALF
	var only := OS.get_cmdline_user_args()
	for part: Array in [["estante", _check_shelf], ["mudancas", _check_changes], ["conta", _check_account],
			["vazia", _check_empty], ["centenas", _check_hundreds], ["onde", _check_where], ["salao", _check_hall],
			["amigos", _check_friends], ["cidade", _check_city]]:
		if only.is_empty() or part[0] in only:
			await (part[1] as Callable).call()
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(0 if failures == 0 else 1)


# --- A montagem --------------------------------------------------------------

## "count" RPGs na conta, os "on_disk" primeiros no disco; as horas descem com o número.
func _games(count: int, on_disk: int) -> Array[SteamGame]:
	var games: Array[SteamGame] = []
	var minutes := {}
	var store := root.get_node("StoreInfo")
	for i: int in count:
		var game := SteamGame.new()
		game.app_id = FIRST_ID + i
		game.name = "Jogo Inventado %03d" % (i + 1)
		games.append(game)
		minutes[game.app_id] = 10 * (count - i)
		store._cache[str(game.app_id)] = {"fetched": int(Time.get_unix_time_from_system()), "hero": "", "header": "",
				"tags": [Profiles.district(PLACE_ID).tags[0]], "capsule": "", "capsule_2x": ""}
	var library := root.get_node("SteamLibrary")
	library._games = games.slice(0, on_disk)
	library._games_by_id.clear()
	for game: SteamGame in library._games:
		library._games_by_id[game.app_id] = game
	library._games_loaded = true
	root.get_node("GameArt").allow_downloads = false
	fake.set_account(root, games)
	fake.set_on_disk(root, range(FIRST_ID, FIRST_ID + on_disk))
	fake.set_playtimes(root, minutes)
	fake.forget_residents()
	return games


func _build(level: String = "alta") -> Node3D:
	var village: Node3D = load("res://worlds/city/village/village.gd").new()
	root.add_child(village)
	village.setup(Profiles.district(PLACE_ID).place, HALF, PLACE_ID, Profiles.district(PLACE_ID).biome, level)
	while village.build_next():
		pass
	return village


func _hall(village: Node3D) -> Node3D:
	return village.get_castle().get_hall()


func _set_state(app_id: int, state: String) -> void:
	fake.set_state(root, app_id, watch.State[state])


## Os jogos que a estante mostra, passando por todas as páginas. Volta à página de antes.
func _on_shelf(village: Node3D) -> Array[int]:
	var shelf: Node3D = _hall(village).get_shelf()
	var ids: Array[int] = []
	for page: int in shelf.get_page_count():
		ids.append_array(shelf.get_visible_app_ids())
		shelf.next_page()
	ids.sort()
	return ids


## Os jogos da conta sem porta nenhuma, contados pelas portas que existem.
func _without_door() -> Array[int]:
	var doors: Array = get_nodes_in_group("game_portal").map(func(p: Node) -> int: return p.app_id)
	var ids: Array[int] = []
	for game: SteamGame in owned.get_games():
		if not game.app_id in doors:
			ids.append(game.app_id)
	ids.sort()
	return ids


# --- A estante ---------------------------------------------------------------

func _check_shelf() -> void:
	print("\n== 40 RPGs na conta, 30 no disco ==")
	_games(40, 30)
	var village := _build()
	var shelf: Node3D = _hall(village).get_shelf()
	_check("24 têm casa, e nenhuma porta fica no castelo", get_nodes_in_group("game_portal").size() == 24
			and village.get_castle().find_children("*", "GamePortal", true, false).is_empty())
	_check("a estante tem quem não tem casa, e só eles (%d)" % shelf.get_total(),
			_on_shelf(village) == _without_door() and shelf.get_total() == 16)
	var ready := _on_shelf(village).filter(func(id: int) -> bool: return shelf.is_game_ready(id))
	_check("os do disco estão prontos (%d); os outros, para instalar" % ready.size(), shelf.installable
			and ready == Array(range(FIRST_ID + 24, FIRST_ID + 30)))
	_check("sem o filtro de bairro: aqui só há um", not shelf.has_filter and shelf._filter_label.text == shelf.title)
	village.free()
	await process_frame


func _check_changes() -> void:
	print("\n== a estante acompanha os moradores ==")
	_games(40, 5)
	var village := _build()
	var hall := _hall(village)
	var shelf: Node3D = hall.get_shelf()
	var newcomer: int = _on_shelf(village)[3]
	var before := _on_shelf(village)
	_set_state(newcomer, "DOWNLOADING")
	_check("começou a baixar: ele sai da estante, e entra quem perdeu a casa", not hall.has_game(newcomer)
			and _on_shelf(village) == _without_door() and shelf.get_total() == 16 and _on_shelf(village) != before)
	_set_state(newcomer, "NONE")
	_check("cancelou: volta tudo", _on_shelf(village) == before and _on_shelf(village) == _without_door())

	paused = true
	_set_state(newcomer, "DOWNLOADING")
	await process_frame
	_check("com o mundo em pausa, nada muda", _on_shelf(village) == before)
	paused = false
	await process_frame
	await process_frame
	_check("e muda quando a pausa acaba", _on_shelf(village) == _without_door() and not hall.has_game(newcomer))
	village.free()
	await process_frame

	# Casas todas acesas: quem se instala fica na estante, do pedido ao pronto.
	_games(40, 24)
	village = _build()
	shelf = _hall(village).get_shelf()
	var guest: int = shelf.get_visible_app_ids()[0]
	var box: Node = shelf.get_box(guest)
	_set_state(guest, "DOWNLOADING")
	_check("sem casa vaga, o que baixa continua na estante", _hall(village).has_game(guest) and not shelf.is_game_ready(guest))
	_set_state(guest, "READY")
	_check("terminou de baixar: ele abre dali, na mesma caixa", shelf.is_game_ready(guest) and shelf.get_box(guest) == box
			and box.get_look_info().get("action", "") == "Segure {interact} para jogar")
	village.free()
	await process_frame


## A lista da conta chega depois da vila pronta (a leitura é em segundo plano).
func _check_account() -> void:
	print("\n== a conta chega depois ==")
	var games := _games(40, 2)
	fake.set_account(root, [] as Array[SteamGame])
	var village := _build()
	var shelf: Node3D = _hall(village).get_shelf()
	_check("sem a conta, a estante está vazia", shelf.get_total() == 0)
	fake.set_account(root, games)
	owned.loaded.emit()
	_check("a conta chegou: a estante se enche (%d)" % shelf.get_total(), shelf.get_total() == 16
			and _on_shelf(village) == _without_door())
	village.free()
	await process_frame

	# Outro dia: a lista de moradores já existe, e a conta ainda não foi lida.
	fake.set_account(root, [] as Array[SteamGame])
	village = _build()
	shelf = _hall(village).get_shelf()
	var unnamed := shelf.find_children("*", "Label3D", true, false).filter(func(l: Label3D) -> bool: return l.text.contains(str(FIRST_ID).left(4)))
	_check("sem a conta, nenhuma caixa mostra só o número do jogo", unnamed.is_empty())
	fake.set_account(root, games)
	owned.loaded.emit()
	_check("e com ela, estão todos lá (%d)" % shelf.get_total(), shelf.get_total() == 16)
	village.free()
	await process_frame


func _check_empty() -> void:
	print("\n== todos têm casa ==")
	_games(10, 3)
	var village := _build()
	var shelf: Node3D = _hall(village).get_shelf()
	_check("a estante vazia diz por quê", shelf.get_total() == 0 and shelf._empty_label != null
			and shelf._empty_label.visible and shelf._empty_label.text == EMPTY_TEXT)
	village.free()
	_games(30, 3)
	village = _build()
	shelf = _hall(village).get_shelf()
	_check("com jogos, o texto não aparece", shelf.get_total() == 6
			and (shelf._empty_label == null or not shelf._empty_label.is_visible_in_tree()))
	village.free()
	await process_frame


## Com centenas de jogos, a estante só monta a página que se vê, e não pede capa das outras.
func _check_hundreds() -> void:
	print("\n== 600 RPGs na conta ==")
	_games(600, 60)
	var village := _build()
	var hall := _hall(village)
	var shelf: Node3D = hall.get_shelf()
	_check("576 na estante, em %d páginas" % shelf.get_page_count(), shelf.get_total() == 576 and _on_shelf(village) == _without_door())
	_check("com as caixas de uma só (%d)" % shelf.get_node("Slots").get_child_count(),
			shelf.get_visible_app_ids().size() <= shelf.PER_PAGE)
	_check("a cidade não espera as capas dela", village.get_game_ids().size() == 24)
	var boxes: Array = shelf.get_visible_app_ids().map(func(id: int) -> Node: return shelf.get_box(id))
	var start := Time.get_ticks_usec()
	owned.loaded.emit()
	print("   a lista inteira de novo: %.1f ms" % ((Time.get_ticks_usec() - start) / 1000.0))
	_check("reler a conta sem novidade não refaz caixa nenhuma",
			shelf.get_visible_app_ids().map(func(id: int) -> Node: return shelf.get_box(id)) == boxes)
	village.free()
	await process_frame


# --- Onde fica um jogo -------------------------------------------------------

func _check_where() -> void:
	print("\n== onde fica este jogo ==")
	_games(60, 30)
	var village := _build()
	var shelf: Node3D = _hall(village).get_shelf()
	var house: Node3D = village._houses[5]
	var spot: Dictionary = village.find_game(house.game.app_id)
	_check("quem tem casa: a porta dela", spot["shelf"] == null and spot["door"] == house.portal.global_transform
			and spot["arrival"] == house.portal.get_arrival_transform())
	var last: int = 0
	for page: int in shelf.get_page_count():
		last = shelf.get_visible_app_ids()[-1]
		if page < shelf.get_page_count() - 1:
			shelf.next_page()
	shelf.next_page()
	_check("(o jogo procurado está noutra página)", shelf.get_page() == 0 and shelf.get_box(last) == null)
	spot = village.find_game(last)
	_check("quem não tem: a frente da estante", spot["shelf"] == shelf and spot["door"] == shelf.global_transform
			and spot["arrival"] == shelf.get_return_transform())
	_check("e perguntar não muda a página", shelf.get_page() == 0)
	_check("quem não está na vila: nada", village.find_game(NOWHERE_ID).is_empty() and village.find_game(0).is_empty())
	var wrong := 0
	for game: SteamGame in owned.get_games():
		var where: Dictionary = village.find_game(game.app_id)
		if where.is_empty() or (where["shelf"] != null) != _hall(village).has_game(game.app_id):
			wrong += 1
	_check("todo jogo da conta tem um lugar (erros: %d)" % wrong, wrong == 0)
	_check("quem chega olha para a estante", (-spot["arrival"].basis.z).dot(-spot["door"].basis.z) > 0.99)
	village.free()
	await process_frame


# --- O salão -----------------------------------------------------------------

func _check_hall() -> void:
	print("\n== o salão ==")
	_games(30, 5)
	var village := _build()
	var castle: Transform3D = village.get_plan().castle.place
	var hall := _hall(village)
	await physics_frame
	await physics_frame
	var space := root.world_3d.direct_space_state
	var uncovered := 0
	var low := INF
	var bad_floor := 0
	var walled := 0
	for i: int in 23:
		var z := lerpf(-6.0, 5.2, i / 22.0)
		for x: float in [-2.9, 0.0, 2.9]:
			var from := castle * Vector3(x, 1.0, z)
			var up := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * 60.0, 1))
			if up.is_empty():
				uncovered += 1
			else:
				low = minf(low, up["position"].y)
			var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 3.0, 1))
			if down.is_empty() or down["collider"].has_meta("footstep") or absf(down["position"].y - hall.FLOOR_TOP) > 0.03:
				bad_floor += 1
		var middle := castle * Vector3(0.0, 1.5, z)
		for side: float in [-1.0, 1.0]:
			var out: Vector3 = castle.basis.x * side * 8.0
			if not space.intersect_ray(PhysicsRayQueryParameters3D.create(middle, middle + out, 1)).is_empty():
				walled += 1
	_check("a passagem inteira tem teto (sem: %d), a mais de 4,5 m (%.1f)" % [uncovered, low], uncovered == 0 and low > 4.5)
	_check("pisa-se em pedra, sem degrau (erros: %d)" % bad_floor, bad_floor == 0)
	_check("e as paredes fecham os dois lados (%d de 46)" % walled, walled == 46)
	var body := BoxShape3D.new()
	body.size = Vector3(2.0 * free_half, 3.0, 16.0)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.transform = castle * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.7, -0.4))
	_check("nada no caminho que atravessa o castelo", space.intersect_shape(query, 1).is_empty())

	# A neve: as peças de dentro têm o tom sem ela, e a que cai morre no telhado.
	# (Sem janela, a Godot não devolve os dados das cópias: vale o lote, antes de virar nós.)
	var kit: Array = VillageKit.piece_names().map(func(piece: StringName) -> Mesh: return VillageKit.mesh(piece))
	var bare: Node3D = load("res://worlds/city/village/village_hall.gd").new()
	bare.setup(village, castle, "alta")
	for step: Callable in [bare._build_gate_walls, bare._build_side_walls, bare._build_roof]:
		step.call()
	var snowy := 0
	var pieces := 0
	for mesh: Mesh in bare._batch._copies:
		if mesh in kit:
			for copy: Array in bare._batch._copies[mesh]:
				pieces += 1
				if (copy[1] as Color).a > 0.0:
					snowy += 1
	bare.free()
	_check("nenhuma peça de dentro tem neve (%d de %d)" % [snowy, pieces], snowy == 0 and pieces > 20)
	var roof: GPUParticlesCollisionBox3D = hall.get_node("SnowRoof")
	var covered := AABB(roof.position - roof.size / 2.0, roof.size)
	_check("a neve que cai não entra", covered.encloses(AABB(Vector3(-4.5, 0.1, -6.3), Vector3(9.0, 9.5, 11.8))))
	_check("a luz lá dentro não é a do céu", hall.get_node("HallProbe").interior)

	# 26.14: no meio do fogo, a capa pronta mostra a cor dela; a apagada, não.
	var shelf: Node3D = hall.get_shelf()
	var art := ImageTexture.create_from_image(Image.create(4, 6, false, Image.FORMAT_RGB8))
	var glows := {true: 0, false: 0}
	for app_id: int in shelf.get_visible_app_ids():
		var box: Node = shelf.get_box(app_id)
		for ready_to_play: bool in [true, false]:
			box._art = art
			box._shown[2] = ready_to_play
			box._draw()
			var cover := box._cover.material_override as StandardMaterial3D
			if cover != null and cover.emission_enabled and cover.emission_texture == art:
				glows[ready_to_play] += 1
	_check("só a capa pronta brilha (%s)" % glows, glows[true] > 0 and glows[true] == shelf.get_visible_app_ids().size() and glows[false] == 0)
	var broken: Array[String] = []
	for title: String in ["Crônica Inventada", "Extraordinariamente", "O Nome Comprido de um Jogo com Muitas Palavras: Edição Definitiva"]:
		var pixel: float = shelf.ShelfBox.title_pixel(title)
		for word: String in title.split(" "):
			if HubFonts.SIGN.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, shelf.TITLE_FONT_SIZE).x * pixel > shelf.BOX_SIZE.x:
				broken.append(word)
	_check("nenhuma palavra passa da caixa (%s)" % [broken], broken.is_empty())

	# As luzes do fogo não esperam a noite, e a Leve tem menos.
	call_group("city_night", "set_night", 0.0)
	var lights: Array = hall._fires
	_check("ao meio-dia, o fogo está aceso (%d luzes)" % lights.size(), lights.size() == 5
			and lights.all(func(l: Light3D) -> bool: return l.is_visible_in_tree() and l.light_energy > 1.0))
	village.free()
	await process_frame
	village = _build("leve")
	_check("na Leve, menos luzes (%d)" % _hall(village)._fires.size(), _hall(village)._fires.size() == 3)
	village.free()
	await process_frame


# --- Os amigos ---------------------------------------------------------------

func _friend(index: int, app_id: int) -> SteamFriend:
	var friend := SteamFriend.new()
	friend.steam_id = "amigo-%d" % index
	friend.name = "Amigo Inventado %d" % index
	friend.status = SteamFriend.Status.ONLINE
	friend.game_id = app_id
	return friend


func _check_friends() -> void:
	print("\n== os amigos ==")
	_games(40, 30)
	var village := _build()
	var hall := _hall(village)
	var shelf: Node3D = hall.get_shelf()
	var service := root.get_node("FriendsService")
	var friends: Array[SteamFriend] = [_friend(0, village._houses[0].game.app_id), _friend(1, NOWHERE_ID), _friend(2, 0)]
	for i: int in 6:
		friends.append(_friend(10 + i, hall.get_games()[i % 3].app_id))
	service._set_friends(friends)
	var crowd := At.lone_crowd(root)
	var bodies := At.door(self, hall)
	var places: Array = bodies.map(func(npc: Node3D) -> Vector3: return hall.to_local(crowd.where_is(npc.friend.steam_id)))
	_check("quem joga um jogo da estante está no salão, uma vez só (%d)" % bodies.size(),
			bodies.map(func(n: Node) -> String: return n.friend.steam_id)
			== ["amigo-10", "amigo-11", "amigo-12", "amigo-13", "amigo-14", "amigo-15"])
	var on_boxes := 0
	var outside := 0
	var crowded := 0
	for i: int in places.size():
		var spot: Vector3 = places[i]
		var at: Vector3 = shelf.to_local(hall.to_global(spot))
		if absf(at.x) < shelf.COLUMNS * shelf.BOX_STEP.x / 2.0 + 0.4:
			on_boxes += 1
		if absf(spot.z - hall.MIDDLE_Z) > hall.LENGTH / 2.0 - 0.4 or absf(spot.x) > hall.WALL_X - 0.4:
			outside += 1
		for k: int in places.size():
			if k != i and spot.distance_to(places[k]) < 0.9:
				crowded += 1
	_check("ao lado dela: nem na frente das caixas (%d), nem fora do salão (%d), nem uns nos outros (%d)"
			% [on_boxes, outside, crowded], on_boxes == 0 and outside == 0 and crowded == 0)
	var in_way: Array = places.slice(0, hall.FRIENDS_PER_ROW).filter(
			func(spot: Vector3) -> bool: return absf(spot.x) < free_half + 0.35)
	_check("e a primeira fileira não tampa o caminho", in_way.is_empty())
	# Outro jogo da mesma estante: ele já está no lugar certo.
	for i: int in 300:
		if bodies.all(func(npc: Node3D) -> bool: return not crowd._people[npc.friend.steam_id].is_moving):
			break
		await process_frame
	friends[3].game_id = hall.get_games()[2].app_id
	service._set_friends(friends)
	_check("trocou de jogo na mesma estante: ninguém muda de lugar", At.door(self, hall) == bodies
			and bodies.all(func(npc: Node3D) -> bool: return not crowd._people[npc.friend.steam_id].is_moving))
	service._set_friends([] as Array[SteamFriend])
	_check("pararam de jogar: saem", At.door(self, hall).is_empty())
	crowd.free()
	village.free()
	await process_frame


# --- Na cidade ---------------------------------------------------------------

func _check_city() -> void:
	print("\n== na cidade ==")
	fake.install(root, 100, true, true)
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = false
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	var village: Node3D = get_first_node_in_group(&"village")
	var hall := _hall(village)
	var shelf: Node3D = hall.get_shelf()
	_check("há jogos na estante, em mais de uma página (%d)" % shelf.get_total(), shelf.get_page_count() > 1)
	await _check_return(city, hall, shelf)
	await _check_wall(city, village, shelf)
	_check_metro(city, village, hall)

	var at_home: Array = city.get_home().find_children("*", "LibraryShelf", true, false)
	_check("a estante da casa continua igual: a biblioteca inteira, com o filtro, sem instalar", at_home.size() == 1
			and at_home[0].get_total() == 100 and at_home[0].has_filter and not at_home[0].installable
			and at_home[0].title == "TODOS OS JOGOS")
	city.queue_free()
	await process_frame


## A volta do jogo: na frente da estante, na página dele, tenha ele aberto por ela ou por fora.
func _check_return(city: Node, hall: Node3D, shelf: Node3D) -> void:
	var player = city.get_node("Player")
	var launcher := root.get_node("GameLauncher")
	var first: int = shelf.get_visible_app_ids()[0]
	shelf.previous_page()
	var last: int = shelf.get_visible_app_ids()[-1]
	shelf.next_page()
	var far := Transform3D(Basis.IDENTITY, Vector3(0.0, 0.2, 0.0))
	for source: Node in [null, shelf]:
		var how := "por fora" if source == null else "pela estante"
		for app_id: int in [last, first]:
			player.set_indoors(false)
			player.teleport_to(far)
			launcher.session_ended.emit(app_id, source, true, "")
			await physics_frame
			_check("aberto %s: volta para a frente da estante, na página dele" % how, shelf.get_box(app_id) != null
					and player.global_position.distance_to(shelf.get_return_transform().origin) < 0.5
					and (-player.global_basis.z).dot(-shelf.global_basis.z) > 0.95)
	player.teleport_to(far)
	launcher.session_ended.emit(NOWHERE_ID, null, true, "")
	await physics_frame
	_check("o jogo que não é daqui não puxa ninguém", player.global_position.distance_to(far.origin) < 1.0)
	player.set_indoors(true)
	launcher.session_ended.emit(last, null, true, "")
	await physics_frame
	_check("quem está em casa fica em casa", player.global_position.distance_to(far.origin) < 1.0 and shelf.get_box(last) == null)
	player.set_indoors(false)
	var back := hall.to_local(shelf.get_return_transform().origin)
	_check("o lugar da volta é dentro do salão, no caminho livre", absf(back.x) < free_half and absf(back.z) < 5.0)


## O mural da casa leva até o amigo: à estante, na página do jogo dele.
func _check_wall(city: Node, village: Node3D, shelf: Node3D) -> void:
	var player = city.get_node("Player")
	var wall: Node = city.get_home().get_node("FriendsWall")
	shelf.previous_page()
	var last: int = shelf.get_visible_app_ids()[-1]
	shelf.next_page()
	var friends: Array[SteamFriend] = [_friend(1, last)]
	root.get_node("FriendsService")._set_friends(friends)
	var card: Node = wall.get_card("Amigo Inventado 1")
	_check("o cartão do mural diz que o leva até a estante",
			card.get_look_info().get("action", "") == "{interact} para ir até a estante" and shelf.get_box(last) == null)
	card.interact(player)
	await create_timer(1.5).timeout
	_check("e leva: na frente dela, na página do jogo", shelf.get_box(last) != null
			and player.global_position.distance_to(village.find_game(last)["arrival"].origin) < 0.5)
	_check("o amigo está no salão, e não na praça", At.door(self, _hall(village)).size() == 1
			and At.nowhere(self).is_empty())
	root.get_node("FriendsService")._set_friends([] as Array[SteamFriend])


## "N jogos perto", no metrô: os prontos, nas casas e na estante. Muda com a cidade aberta.
func _check_metro(_city: Node, village: Node3D, hall: Node3D) -> void:
	var neon: Color = root.get_node("GameCategories").get_neon_color(PLACE_ID)
	var stop: Node = get_nodes_in_group("transit_stop").filter(func(s: Node) -> bool: return s.color == neon)[0]
	var near := func() -> int: return RegEx.create_from_string("(\\d+) jogos? perto").search(stop.detail).get_string(1).to_int()
	var ready := func() -> int: return owned.get_games().filter(func(g: SteamGame) -> bool:
			return watch.state_of(g.app_id) == watch.State.READY \
					and root.get_node("GameCategories").get_category_id(g.app_id) == PLACE_ID).size()
	var on_disk: int = ready.call()
	_check("a estação da vila conta os prontos, com os da estante (%d)" % near.call(), near.call() == on_disk and on_disk > 24)
	var guest: int = hall.get_games()[0].app_id
	_set_state(guest, "NONE")
	_check("desinstalou um da estante: um a menos", near.call() == on_disk - 1)
	var house: Node3D = village._houses[0]
	var resident: int = house.game.app_id
	_set_state(resident, "NONE")
	_check("e um de uma casa: outro", near.call() == on_disk - 2 and near.call() == ready.call())
	_set_state(resident, "READY")
	_set_state(guest, "READY")
	_check("voltaram os dois", near.call() == on_disk)


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
