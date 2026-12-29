extends SceneTree
## Teste da TORRE DA CASA (Fase 23.4): "onde a casa está e o que o jogador
## recebe", andando. Com a biblioteca de teste (com montanha):
##   - a torre: o núcleo de 6 x 6 m no canto do endereço "torre", dentro da
##     praça, nos trechos reservados da roda de amigos (até 40 amigos, nenhum
##     no núcleo), sem a floreira daquele canto, sem nada da rua (postes,
##     floreiras, árvores, placas) dentro do núcleo, da sala ou do patamar;
##   - o néon "CASA" no alto, de frente para a praça, mais forte à noite; o
##     vidro de fora da janela e a luz do saguão acendem à noite; o marco "Casa"
##     do mapa fica na entrada do saguão;
##   - o painel do elevador fica à altura da mão nas duas cabines, a de baixo no
##     saguão e a de cima no patamar; a porta da casa e a da cabine têm medida de
##     gente;
##   - o CAMINHO, com o jogador andando por código: praça → saguão → cabine de
##     baixo → (o elevador sozinho) → cabine de cima → patamar → a porta da casa
##     (abre sozinha) → sala ("em casa"); e a volta, até a praça. Sem tela preta,
##     sem viagem e sem queda;
##   - TRANCADO: com a cidade montando, o painel diz "Montando a cidade… N%" e o
##     elevador não viaja; destrancado, viaja. Antes de a casa chegar ao
##     endereço, a porta da casa fica fechada e segura quem tenta passar;
##   - o TEMA: com a cabana (que tem montanha), a torre some, a floreira volta e
##     a roda de amigos fica livre; com o loft, a torre volta. A troca com o
##     jogador no patamar o leva para dentro da casa, no escuro;
##   - o canto da estação Central nunca é o da torre (City.tower_corner).
## Sem nenhum jogo de RPG (sem montanha): a torre no canto sudeste, e a cabana
## também mora nela.
## Guarda o config.cfg no começo e devolve no fim.

const CONFIG := "user://config.cfg"
const PLAZA_HALF := 14.0

var failures := 0
## O que o caminho viu: a tela mais escura, se viajou e o ponto mais baixo.
var _darkest := 0.0
var _traveled := false
var _lowest := INF
## A mão do jogador encostou num ponto (24.10), desde a última vez que se zerou.
var _touched := false


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var had_config := FileAccess.file_exists(CONFIG)
	var backup := FileAccess.get_file_as_bytes(CONFIG) if had_config else PackedByteArray()
	var app := root.get_node("AppConfig")
	var original_view: String = app.get_view()
	for setter in ["set_home_theme", "set_home_layout", "set_home_wall_color", "set_home_neon_color"]:
		app.call(setter, "")
	app.set_view("first")
	load("res://tests/quiet_friends.gd").install(root)

	print("== o canto da torre ==")
	_check_corner_rule()

	var city: Node = await _build_city()
	await _check_with_mountain(city, app)
	city.queue_free()
	await process_frame
	await process_frame
	app.set_home_theme("")

	# Sem jogo de RPG não há montanha. (Até a 26.5 eram 1000 jogos falsos; agora a
	# montanha recua com a cidade e cabe em qualquer uma.)
	for game: SteamGame in load("res://tests/fake_library.gd").install(root, 60, false, true):
		if root.get_node("GameCategories").get_category_id(game.app_id) == "rpg":
			root.get_node("StoreInfo")._cache[str(game.app_id)]["tags"] = [Profiles.district("acao").tags[0]]
	# Nem na conta: com RPGs nela, haveria a vila e a montanha (26.8.1).
	load("res://tests/fake_library.gd").set_account(root, [] as Array[SteamGame])
	city = await _build_city()
	_check_without_mountain(city, app)
	city.queue_free()
	await process_frame
	app.set_home_theme("")

	app.set_view(original_view)
	if had_config:
		var restore := FileAccess.open(CONFIG, FileAccess.WRITE)
		restore.store_buffer(backup)
		restore.close()
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(0 if failures == 0 else 1)


func _build_city() -> Node:
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = false
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	await create_timer(1.0).timeout  # a tela termina de clarear
	root.get_node("GameLauncher")._poll_timer.paused = true
	return city


## O canto oposto à montanha, menos o da estação Central.
func _check_corner_rule() -> void:
	var city_script: GDScript = load("res://worlds/city/city.gd")
	var metro := Vector3(-6.0, 0.0, -6.0)
	_check("montanha a noroeste: a torre a sudeste", city_script.tower_corner(Vector2(-0.6, -0.8), metro) == Vector2(1, 1))
	_check("sem montanha (o norte): a torre a sudoeste", city_script.tower_corner(Vector2(0.0, -1.0), metro) == Vector2(-1, 1))
	_check("com a estação a sudoeste (28.4): a torre a sudeste",
			city_script.tower_corner(Vector2(0.0, -1.0), CenterPlan.facing(CenterPlan.METRO_HEADING, CenterPlan.METRO_RADIUS).origin) == Vector2(1, 1))
	var se: Vector2 = city_script.tower_corner(Vector2(0.8, 0.6), metro)
	_check("montanha a sudeste: não no canto da estação (%s), no vizinho mais longe dela" % se,
			se == Vector2(-1, 1))
	_check("e do outro lado também", city_script.tower_corner(Vector2(0.6, 0.8), metro) == Vector2(1, -1))


# --- Com montanha ------------------------------------------------------------

func _check_with_mountain(city: Node, app: Node) -> void:
	var home: Node3D = city.get_home()
	var player: CharacterBody3D = city.get_node("Player")
	var tower: Node3D = city.get_home_tower()
	print("== a torre ==")
	_check("o loft mora na torre", tower != null and tower.is_inside_tree())
	if tower == null:
		return
	_check_tower_place(city, home, tower)
	_check_nothing_crosses(city, home, tower, player)
	_check_signs_and_lights(city, home, tower)

	print("== o caminho: praça → saguão → elevador → patamar → sala ==")
	await _check_way_in(city, home, tower, player)
	print("== a volta: sala → patamar → elevador → saguão → praça ==")
	await _check_way_out(city, home, tower, player)

	print("== trancado enquanto a cidade monta ==")
	await _check_locked(city, home, tower, player)

	print("== o tema leva a torre ==")
	await _check_theme(city, app, home, player)


## O núcleo no canto, dentro da praça, nos trechos reservados, sem a floreira.
func _check_tower_place(city: Node, home: Node3D, tower: Node3D) -> void:
	var core: Rect2 = tower.core_rect()
	var center := core.get_center()
	_check("o meio do núcleo é o meio da sala (%.1f, %.1f)" % [center.x, center.y],
			center.distance_to(Vector2(home.global_position.x, home.global_position.z)) < 0.01)
	_check("o núcleo tem 6 x 6 m", core.size.is_equal_approx(Vector2(6.0, 6.0)))
	var plaza := Rect2(-PLAZA_HALF, -PLAZA_HALF, PLAZA_HALF * 2.0, PLAZA_HALF * 2.0)
	_check("o núcleo fica dentro da praça %s" % core, plaza.encloses(core))
	_check("longe do chafariz (%.1f m da bacia)" % (_rect_distance(core, Vector2.ZERO) - 2.0), _rect_distance(core, Vector2.ZERO) - 2.0 >= 3.0)
	var central: Node3D = city.get_node("Metro_0")
	var metro := _world_rect(central, load("res://worlds/city/metro_entrance.gd").footprint())
	_check("longe da estação Central (%.1f m)" % _rects_distance(core, metro), _rects_distance(core, metro) >= 3.0)
	_check("fora dos eixos que levam às ruas", not core.intersects(Rect2(-2.5, -14.0, 5.0, 28.0))
			and not core.intersects(Rect2(-14.0, -2.5, 28.0, 5.0)))
	var reserved: Array = city._plaza_reserved
	var all_in := true
	for segment: Array in tower.reserved_segments():
		all_in = all_in and reserved.has(segment)
	_check("o núcleo está em _plaza_reserved", all_in and not tower.reserved_segments().is_empty())
	var friend_gap := INF
	var inside := 0
	var spots: Array[Vector3] = []
	for stop: FriendPlace.Stop in city.get_friend_places()[0].stops:
		spots.append(stop.spots[0].origin)
	for i: int in 56:
		spots.append(city._plaza_spare_spot(i).origin)
	for spot: Vector3 in spots:
		friend_gap = minf(friend_gap, _rect_distance(core, Vector2(spot.x, spot.z)))
		if core.has_point(Vector2(spot.x, spot.z)):
			inside += 1
	_check("a roda de amigos (as 8 paradas e os 56 de sobra) passa longe do núcleo (%.1f m) e ninguém fica dentro (%d)" % [friend_gap, inside],
			friend_gap >= 1.0 and inside == 0)
	_check("a floreira do canto da torre saiu da praça", city.get_node_or_null(CityDecor.PLAZA_LOOSE_PLANTER) == null)
	var planters := 0
	for node in city.find_children("*", "CSGBox3D", true, false):
		var box := node as CSGBox3D
		if box.size.is_equal_approx(Vector3(1.8, 0.55, 1.8)) and absf(box.global_position.x) < PLAZA_HALF \
				and absf(box.global_position.z) < PLAZA_HALF:
			planters += 1
			_check("floreira fora do núcleo (%.0f, %.0f)" % [box.global_position.x, box.global_position.z],
					not core.grow(0.9).has_point(Vector2(box.global_position.x, box.global_position.z)))
	_check("as outras três floreiras da praça ficam (%d)" % planters, planters == 3)
	var entrance: Transform3D = tower.get_entrance()
	var out := -entrance.basis.z
	_check("a entrada do saguão olha para o lado do centro da praça", out.dot(-entrance.origin.normalized()) > 0.4)


## Nada da rua dentro do núcleo, da sala ou do patamar (uma caixa de física em
## cada um, contando só o que não é da torre, da casa nem do jogador). Os
## postes ficam a mais de 1 m do núcleo.
func _check_nothing_crosses(city: Node, home: Node3D, tower: Node3D, player: Node3D) -> void:
	var core: Rect2 = tower.core_rect()
	var core_box := Transform3D(Basis.IDENTITY, Vector3(core.get_center().x, 15.0, core.get_center().y))
	var strangers := _strangers(city, Vector3(core.size.x, 29.0, core.size.y), core_box, [tower, home, player])
	_check("nada da rua dentro do núcleo %s" % [strangers], strangers.is_empty())
	# A sala e o patamar, no espaço da casa: x de -4,9 a 4,9; z de -3,9 a 6,3.
	var upper := home.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.7, 1.15))
	strangers = _strangers(city, Vector3(9.9, 4.2, 10.3), upper, [tower, home, player])
	_check("nada da rua dentro da sala nem do patamar %s" % [strangers], strangers.is_empty())
	var light_gap := INF
	for node in city.find_children("*", "Node3D", true, false):
		if node.get_script() != null and node.get_script().get_global_name() == "StreetLight":
			light_gap = minf(light_gap, _rect_distance(core, Vector2(node.global_position.x, node.global_position.z)))
	_check("os postes ficam a mais de 1 m do núcleo (%.1f m)" % light_gap, light_gap >= 1.0)


func _strangers(city: Node, size: Vector3, place: Transform3D, owners: Array) -> Array[String]:
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = size
	query.shape = box
	query.transform = place
	query.collision_mask = 0xFFFFFFFF
	var found: Array[String] = []
	for hit in city.get_world_3d().direct_space_state.intersect_shape(query, 64):
		var node := hit["collider"] as Node
		var ours := false
		for owner: Node in owners:
			ours = ours or owner == node or owner.is_ancestor_of(node)
		if not ours:
			found.append(str(city.get_path_to(node)))
	return found


## O néon, o vidro aceso, a luz do saguão, o marco do mapa e as medidas.
func _check_signs_and_lights(city: Node, home: Node3D, tower: Node3D) -> void:
	var neon: Label3D = tower.get_neon()
	_check("o néon diz CASA, no mundo (um Label3D, e não na tela)", neon != null and neon.text == "CASA")
	_check("o néon fica no alto (%.1f m), acima da janela" % neon.global_position.y, neon.global_position.y > home.global_position.y + 3.5)
	var facing: Vector3 = neon.global_basis.z  # o Label3D se lê de quem está no +Z dele
	var to_plaza := -Vector3(neon.global_position.x, 0.0, neon.global_position.z).normalized()
	_check("o néon se lê da praça", Vector3(facing.x, 0.0, facing.z).normalized().dot(to_plaza) > 0.5)
	city._on_night_changed(0.0)
	var day_neon := neon.modulate.get_luminance()
	var day_glow: float = tower.get_window_glow()
	var day_lobby: float = tower.get_lobby_light().light_energy
	city._on_night_changed(1.0)
	_check("à noite o néon CASA brilha mais", neon.modulate.get_luminance() > day_neon * 2.0)
	_check("à noite a janela da casa acende por fora (%.2f → %.2f)" % [day_glow, tower.get_window_glow()],
			day_glow < 0.01 and tower.get_window_glow() > 1.0)
	_check("à noite a luz do saguão fica mais forte", tower.get_lobby_light().light_energy > day_lobby * 2.0)
	city._on_night_changed(city._day_night.get_night())

	var marks: Array = city._map.get_map_data()["landmarks"].filter(
			func(l: Dictionary) -> bool: return l["kind"] == "home")
	var entrance: Vector3 = tower.get_entrance().origin
	_check("um marco Casa só, na entrada do saguão", marks.size() == 1
			and (marks[0]["pos"] as Vector2).distance_to(Vector2(entrance.x, entrance.z)) < 0.01)

	var elevator: Node3D = tower.get_elevator()
	var low: Node3D = elevator.get_cab(0)
	var high: Node3D = elevator.get_cab(1)
	for cab: Node3D in [low, high]:
		var height: float = cab.to_local(cab.get_panel().global_position).y
		_check("o painel da cabine %s fica à altura da mão (%.2f m)" % [cab.name, height], height >= 1.0 and height <= 1.3)
	_check("a cabine de baixo fica no saguão", tower.core_rect().has_point(Vector2(low.global_position.x, low.global_position.z))
			and absf(low.global_position.y) < 0.1)
	_check("a cabine de cima fica no patamar, no nível do chão da sala", tower.holds_upper(high.global_position)
			and is_equal_approx(high.global_position.y, home.global_position.y))
	_check("a porta da casa tem medida de gente (%.2f x %.2f m)" % [home.DOOR_CLEAR_WIDTH, home.DOOR_CLEAR_HEIGHT],
			home.DOOR_CLEAR_WIDTH >= 0.9 and home.DOOR_CLEAR_WIDTH <= 1.2 and home.DOOR_CLEAR_HEIGHT >= 2.0 and home.DOOR_CLEAR_HEIGHT <= 2.3)
	var opening: Vector2 = tower.FRONT_OPENING
	_check("a abertura do saguão passa gente com folga (%.1f m)" % (opening.y - opening.x), opening.y - opening.x >= 2.0)


## Praça → sala, andando.
func _check_way_in(city: Node, home: Node3D, tower: Node3D, player: CharacterBody3D) -> void:
	var elevator: Node3D = tower.get_elevator()
	var low: Node3D = elevator.get_cab(0)
	var entrance: Transform3D = tower.get_entrance()
	var out := -entrance.basis.z
	player.teleport_to(Transform3D(Basis.looking_at(-out), entrance.origin + out * 4.0 + Vector3.UP * 0.1))
	await _physics(10)
	_reset_trace()
	_check("começa na praça, fora de casa", not player.is_indoors())
	_check("chega no saguão andando", await _walk_to(player, entrance.origin - out * 0.8))
	_check("chega na frente da cabine de baixo", await _walk_to(player, low.global_transform * Vector3(0.0, 0.0, 1.4)))
	_check("entra na cabine", await _walk_to(player, low.global_position, 0.2))
	var ride := await _ride(elevator, player, 1)
	_check("o elevador sobe sozinho até a cabine de cima (%.1f s)" % ride, ride > 0.0 and ride < 12.0)
	_check("e o dedo dele apertou o botão", _touched and not player.is_hand_reaching())
	var high: Node3D = elevator.get_cab(1)
	_check("sai da cabine para o patamar", await _walk_to(player, high.global_transform * Vector3(0.0, 0.0, 1.3)))
	_check("e está no patamar, fora da sala", tower.holds_upper(player.global_position) and not home.holds(player.global_position))
	var door := _home_point(home, home.DOOR_X, 5.0)
	_check("vai até a frente da porta da casa", await _walk_to(player, door))
	var opened := [0.0]
	var reached := [false]
	var watch := func() -> void:
		opened[0] = maxf(opened[0], home.get_door_amount())
		reached[0] = reached[0] or player.is_hand_reaching()
	_check("passa pela porta e entra na sala", await _walk_to(player, _home_point(home, home.DOOR_X, 2.0), 0.25, watch))
	_check("a porta abriu na frente dele (%.2f), com a mão no puxador" % opened[0], opened[0] > 0.95 and reached[0] and not player.is_hand_reaching())
	await _physics(5)
	_check("está em casa (dentro da sala, \"em casa\")", home.holds(player.global_position) and player.is_indoors())
	_check("sem tela preta no caminho (%.3f)" % _darkest, _darkest < 0.01)
	_check("sem viagem (teletransporte) no caminho", not _traveled)
	_check("sem queda (o ponto mais baixo: %.2f m)" % _lowest, _lowest > -0.5)
	await _walk_to(player, home.get_spawn_transform().origin)
	await create_timer(0.6).timeout
	_check("longe dela, a porta fecha de novo (%.2f)" % home.get_door_amount(), home.get_door_amount() < 0.05)


## Sala → praça, andando.
func _check_way_out(city: Node, home: Node3D, tower: Node3D, player: CharacterBody3D) -> void:
	var elevator: Node3D = tower.get_elevator()
	var high: Node3D = elevator.get_cab(1)
	_reset_trace()
	_check("sai pela porta para o patamar", await _walk_to(player, _home_point(home, home.DOOR_X, 2.0))
			and await _walk_to(player, _home_point(home, home.DOOR_X, 5.0)))
	await _physics(3)
	_check("a mão pegou o puxador e soltou", _touched and not player.is_hand_reaching())
	_check("fora da sala, não está mais \"em casa\"", not player.is_indoors())
	_check("entra na cabine de cima", await _walk_to(player, high.global_transform * Vector3(0.0, 0.0, 1.3))
			and await _walk_to(player, high.global_position, 0.2))
	var ride := await _ride(elevator, player, 0)
	_check("o elevador desce sozinho (%.1f s)" % ride, ride > 0.0 and ride < 12.0)
	var low: Node3D = elevator.get_cab(0)
	var entrance: Transform3D = tower.get_entrance()
	var out := -entrance.basis.z
	_check("sai da cabine para o saguão", await _walk_to(player, low.global_transform * Vector3(0.0, 0.0, 1.4)))
	_check("sai do saguão para a praça", await _walk_to(player, entrance.origin + out * 3.0))
	_check("está na praça, no chão, fora do núcleo", absf(player.global_position.y) < 0.3
			and not tower.core_rect().has_point(Vector2(player.global_position.x, player.global_position.z)))
	_check("sem tela preta, sem viagem e sem queda", _darkest < 0.01 and not _traveled and _lowest > -0.5)


## Trancado: o elevador não viaja, e o painel diz por quê. A porta da casa fica
## fechada antes de a casa chegar ao endereço.
func _check_locked(city: Node, home: Node3D, tower: Node3D, player: CharacterBody3D) -> void:
	var elevator: Node3D = tower.get_elevator()
	var low: Node3D = elevator.get_cab(0)
	city._set_door_progress("Montando a cidade… 40%")
	await _physics(2)
	_check("o elevador trancado mostra o motivo no painel (\"%s\")" % low.get_panel_text(),
			elevator.is_locked() and low.get_panel_text().contains("Montando a cidade… 40%"))
	_check("com a casa no endereço, a porta da casa fica livre", home.get_front_door().locked_reason.is_empty())
	player.teleport_to(Transform3D(low.global_basis, low.global_position + Vector3.UP * 0.05))
	await create_timer(3.0).timeout
	_check("trancado, o elevador não viaja (%d)" % elevator.get_player_cab(), elevator.get_player_cab() == 0 and not elevator.is_busy())
	city._set_door_progress("")
	var ride := await _ride(elevator, player, 1)
	_check("destrancado, com o jogador dentro, viaja (%.1f s)" % ride, ride > 0.0)

	# Antes de a casa chegar ao endereço (o provisório da abertura): a porta fica fechada.
	city._home_settled = false
	city._set_door_progress("Montando a cidade… 10%")
	var high: Node3D = elevator.get_cab(1)
	await _walk_to(player, high.global_transform * Vector3(0.0, 0.0, 1.3))
	await _walk_to(player, _home_point(home, home.DOOR_X, 4.9))
	await _walk_to(player, _home_point(home, home.DOOR_X, 2.0), 0.25, Callable(), 4.0)
	_check("a porta fica fechada (%.2f) e segura quem tenta passar" % home.get_door_amount(),
			home.get_door_amount() < 0.01 and not home.holds(player.global_position))
	_check("o cartão da porta mostra o motivo, sem dica de E", home.get_front_door().get_look_info()["detail"].begins_with("Montando")
			and not home.get_front_door().get_look_info().has("action"))
	city._home_settled = true
	city._set_door_progress("")
	_check("destrancada, a porta abre", await _walk_to(player, _home_point(home, home.DOOR_X, 2.0)))


## A cabana (com montanha) vai para a trilha: a torre sai e a floreira volta. O
## loft traz a torre de volta. Trocar o tema no patamar leva para dentro, no escuro.
func _check_theme(city: Node, app: Node, home: Node3D, player: CharacterBody3D) -> void:
	player.teleport_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 6.0)))
	await _physics(5)
	var corner_segments: Array = city.get_home_tower().reserved_segments()
	app.set_home_theme("cabana")
	await _physics(2)
	_check("com a cabana, a torre some", city.get_home_tower() == null and city.get_node_or_null("HomeTower") == null)
	_check("a floreira do canto volta", city.get_node_or_null(CityDecor.PLAZA_LOOSE_PLANTER) != null)
	var still_reserved := false
	for segment in corner_segments:
		still_reserved = still_reserved or city._plaza_reserved.has(segment)
	_check("o canto sai dos trechos reservados", not still_reserved)
	var marks: Array = city._map.get_map_data()["landmarks"].filter(func(l: Dictionary) -> bool: return l["kind"] == "home")
	var door: Vector3 = home.get_front_door().global_position
	_check("o marco Casa vai para a porta da cabana", marks.size() == 1
			and (marks[0]["pos"] as Vector2).distance_to(Vector2(door.x, door.z)) < 0.01)
	app.set_home_theme("")
	await _physics(2)
	var tower: Node3D = city.get_home_tower()
	_check("com o loft, a torre volta", tower != null and city.get_node_or_null(CityDecor.PLAZA_LOOSE_PLANTER) == null)
	if tower == null:
		return
	# No patamar, troca o tema: a casa vai para a trilha e leva o jogador para dentro.
	player.teleport_to(Transform3D(home.global_basis, _home_point(home, home.DOOR_X, 5.2)))
	await _physics(5)
	_check("no patamar", tower.holds_upper(player.global_position))
	app.set_home_theme("cabana")
	await create_timer(0.9).timeout
	_check("trocar o tema no patamar leva para dentro da cabana", home.holds(player.global_position) and player.is_indoors())
	_check("e a tela clareia de novo", root.get_node("ScreenFade").get_amount() < 0.05)
	app.set_home_theme("")
	await create_timer(0.9).timeout


# --- Sem montanha ------------------------------------------------------------

func _check_without_mountain(city: Node, app: Node) -> void:
	print("== sem montanha (nenhum jogo de RPG) ==")
	var tower: Node3D = city.get_home_tower()
	var core: Rect2 = tower.core_rect() if tower != null else Rect2()
	_check("a torre no canto sudeste, longe da estação %s" % core, tower != null and core.get_center().is_equal_approx(Vector2(9.0, 9.0)))
	app.set_home_theme("cabana")
	_check("a cabana também mora na torre", city.get_home_tower() != null)


# --- Andar --------------------------------------------------------------------

func _reset_trace() -> void:
	_touched = false
	_darkest = 0.0
	_traveled = false
	_lowest = INF


func _trace(player: CharacterBody3D) -> void:
	_touched = _touched or player.is_hand_touching()
	_darkest = maxf(_darkest, root.get_node("ScreenFade").get_amount())
	_traveled = _traveled or player.is_traveling()
	_lowest = minf(_lowest, player.global_position.y - _floor_under(player))


## Quanto o jogador está acima (ou abaixo) do chão em que deveria estar: a
## praça (0) ou o chão da sala e do patamar (30 m), o que for mais perto.
func _floor_under(player: CharacterBody3D) -> float:
	var y := player.global_position.y
	return 0.0 if y < 15.0 else 30.0


## Anda (segurando "para a frente" e virando o corpo para o alvo) até chegar a
## menos de "near" m do alvo, no chão. Devolve se chegou no tempo.
func _walk_to(player: CharacterBody3D, target: Vector3, near: float = 0.3, each_frame: Callable = Callable(),
		limit: float = 25.0) -> bool:
	Input.action_press("move_forward")
	var start := Time.get_ticks_msec()
	var arrived := false
	while Time.get_ticks_msec() - start < int(limit * 1000.0):
		var to := target - player.global_position
		to.y = 0.0
		if to.length() < near:
			arrived = true
			break
		player.rotation.y = atan2(-to.x, -to.z)
		await physics_frame
		_trace(player)
		if each_frame.is_valid():
			each_frame.call()
	Input.action_release("move_forward")
	player.velocity = Vector3(0.0, player.velocity.y, 0.0)
	await _physics(2)
	return arrived


## Espera o elevador levar o jogador até a cabine "to" e abrir as portas.
## Devolve quanto tempo levou (s), ou -1 se não chegou.
func _ride(elevator: Node3D, player: CharacterBody3D, to: int) -> float:
	var start := Time.get_ticks_msec()
	var cab: Node3D = elevator.get_cab(to)
	while Time.get_ticks_msec() - start < 14000:
		await physics_frame
		_trace(player)
		if elevator.get_player_cab() == to and not elevator.is_busy() and cab.are_doors_open():
			return (Time.get_ticks_msec() - start) / 1000.0
	return -1.0


## Um ponto do chão da casa (x, z no espaço dela), no mundo.
func _home_point(home: Node3D, x: float, z: float) -> Vector3:
	return home.global_transform * Vector3(x, 0.1, z)


# --- Retângulos -----------------------------------------------------------------

func _world_rect(node: Node3D, local: Rect2) -> Rect2:
	var rect := Rect2()
	for i in 4:
		var corner := Vector3(local.position.x + local.size.x * (i % 2), 0.0, local.position.y + local.size.y * floori(i / 2.0))
		var world := node.global_transform * corner
		if i == 0:
			rect = Rect2(Vector2(world.x, world.z), Vector2.ZERO)
		else:
			rect = rect.expand(Vector2(world.x, world.z))
	return rect


func _rect_distance(rect: Rect2, point: Vector2) -> float:
	var closest := point.clamp(rect.position, rect.end)
	return closest.distance_to(point)


func _rects_distance(a: Rect2, b: Rect2) -> float:
	var dx := maxf(0.0, maxf(a.position.x - b.end.x, b.position.x - a.end.x))
	var dy := maxf(0.0, maxf(a.position.y - b.end.y, b.position.y - a.end.y))
	return Vector2(dx, dy).length()


func _physics(frames: int) -> void:
	for i in frames:
		await physics_frame


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
