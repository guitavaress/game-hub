extends SceneTree
## Teste do ENDEREÇO DA CASA (Fase 23.2): "onde a casa está e o que o jogador
## recebe". O tema diz o tipo (HomeProfile.address) e a cidade diz onde fica.
## Com a biblioteca de teste (com montanha):
##   - o loft fica na torre: num canto da praça, no lado oposto à montanha, com
##     o chão a 30 m e a janela olhando a montanha;
##   - a cabana fica no pé da trilha: fora da mureta, fora da trilha, perto do
##     vão, no chão plano da zona da montanha, com a janela virada para a praça
##     e o chão da sala 0,51 m acima da neve (23.8: a cabana assentada);
##     trocar o tema fora de casa só muda a casa de lugar (sem escurecer);
##   - Home.move_to leva o jogador que está dentro com a mesma pose em relação à
##     sala (e o olhar, e a câmera, na 1ª e na 3ª pessoa), e ele continua
##     "dentro" em todos os quadros;
##   - a troca de tema dentro de casa escurece a tela e leva o jogador junto;
##   - a visita (o HomeVisit, com um encontro de mentira) veste a sala com o
##     tema de quem convidou, a casa muda de endereço com quem está dentro, e a
##     visita não acaba por isso; os avatares da visita vão junto;
##   - quem está a caminho da casa (a viagem de "entrar numa visita") chega no
##     endereço novo, mesmo que ele mude no meio da viagem;
##   - a troca de qualidade refaz a montanha, e a cabana continua no pé da
##     trilha (com o jogador dentro);
##   - o marco "Casa" do mapa fica na entrada do saguão da torre (23.4) ou,
##     fora da torre, na porta da rua da casa, em todos os endereços; a torre
##     existe só com a casa nela, e a cabana por fora (23.8) só com a casa no
##     pé da trilha (o resto da cabana: check_cabana_trilha).
## Sem nenhum jogo de RPG (sem montanha; até a 26.5 eram 1000 jogos falsos, mas agora
## a montanha recua e cabe em qualquer cidade): o loft na torre do canto sudeste,
## virado para o norte, e a cabana também na torre.
## Guarda o config.cfg no começo e devolve no fim.

const CONFIG := "user://config.cfg"
const VISITING := 3  # MeetingSession.State.VISITING
const OFF := 0
const AVATAR := {"version": 1, "body": "human", "colors": {"skin": "#c68e64", "eyes": "#2b1d14",
		"hair": "#3b2a20", "shirt": "#aa0000", "pants": "#2f3b52"}}
const VISITOR_POSE := {"p": Vector3(-2.0, 0.0, 1.0), "y": -1.0, "v": 0.0, "f": true, "g": 0}
## Um lugar qualquer, girado, para o move_to direto.
const SOMEWHERE := Vector3(40.0, 30.0, -25.0)
const SOMEWHERE_YAW := 1.1
## 23.8: o chão da sala fica isto acima da neve da clareira (a cabana).
const HOME_CABIN_LIFT := 0.51

var failures := 0


## Um encontro de mentira, com os sinais e as perguntas do Meeting (o HomeVisit
## aceita qualquer objeto assim): o teste diz o estado e a sala.
class FakeMeeting:
	extends RefCounted
	signal state_changed
	signal peer_joined(id: int)
	signal peer_left(id: int)
	signal peer_pose(id: int, pose: Dictionary)
	signal peer_friend_changed(id: int)
	signal peer_avatar_changed(id: int)
	signal room_changed
	var state: int = 0
	var room: Dictionary = {}
	var peers: Array[int] = []
	var left: int = 0

	func get_state() -> int:
		return state

	func get_peers() -> Array[int]:
		return peers

	func get_peer_avatar(_id: int) -> Dictionary:
		return AVATAR

	func get_peer_friend(_id: int) -> String:
		return ""

	func get_room() -> Dictionary:
		return room

	func set_room(new_room: Dictionary) -> void:
		if state != VISITING:
			room = new_room

	func send_pose(_pose: Dictionary) -> void:
		pass

	func leave() -> void:
		left += 1
		state = OFF
		state_changed.emit()


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var had_config := FileAccess.file_exists(CONFIG)
	var backup := FileAccess.get_file_as_bytes(CONFIG) if had_config else PackedByteArray()
	var app := root.get_node("AppConfig")
	var original_quality: String = app.get_quality()
	var original_view: String = app.get_view()
	for setter in ["set_home_theme", "set_home_layout", "set_home_wall_color", "set_home_neon_color"]:
		app.call(setter, "")
	load("res://tests/quiet_friends.gd").install(root)

	var city: Node = await _build_city()
	await _check_with_mountain(city, app, original_quality)
	city.queue_free()
	await process_frame
	await process_frame
	app.set_home_theme("")
	app.set_view(original_view)

	for game: SteamGame in load("res://tests/fake_library.gd").install(root, 60, false, true):
		if root.get_node("GameCategories").get_category_id(game.app_id) == "rpg":
			root.get_node("StoreInfo")._cache[str(game.app_id)]["tags"] = [Profiles.district("acao").tags[0]]
	# Nem na conta: com RPGs nela, haveria a vila e a montanha (26.8.1).
	load("res://tests/fake_library.gd").set_account(root, [] as Array[SteamGame])
	city = await _build_city()
	await _check_without_mountain(city, app)
	city.queue_free()
	await process_frame

	app.set_quality(original_quality)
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


# --- Com montanha ------------------------------------------------------------

func _check_with_mountain(city: Node, app: Node, original_quality: String) -> void:
	var home: Node3D = city.get_home()
	var player: Node3D = city.get_node("Player")
	var terrain: Node3D = city._backdrop_terrain()
	print("== com montanha (a biblioteca de teste) ==")
	_check("a cidade de teste tem montanha", terrain != null)
	if terrain == null:
		return

	print("== o loft na torre ==")
	_check_tower(city, home, terrain)
	_check_door_and_landmark(city, home, "loft")

	print("== a cabana no pé da trilha (jogador fora de casa) ==")
	_check("o jogador começa na praça, fora de casa", not player.is_indoors())
	app.set_home_theme("cabana")
	_check("fora de casa, a casa muda na hora, sem escurecer",
			_at(home, _trailhead(city)) and root.get_node("ScreenFade").get_amount() < 0.01)
	_check_trailhead(city, home, terrain)
	_check_door_and_landmark(city, home, "cabana")
	app.set_home_theme("")
	_check("de volta ao loft, a casa volta para a torre", _at(home, city.home_address("torre")))

	print("== move_to leva o jogador (1ª pessoa) ==")
	var started_third: bool = player.is_third_person()
	await _go_inside(player, home)
	await _set_view(player, false)
	await _check_move_carries(city, home, player, "1ª pessoa")
	print("== move_to leva o jogador (3ª pessoa) ==")
	await _set_view(player, true)
	await _check_move_carries(city, home, player, "3ª pessoa")
	await _set_view(player, started_third)

	print("== o provador (o corpo em pose) vai junto no move_to ==")
	await _set_view(player, false)
	await _check_fitting_room(city, home, player)

	print("== a troca de tema dentro de casa ==")
	await _check_theme_inside(city, app, home, player)

	print("== a visita ==")
	await _check_visit(city, home, player)

	print("== a viagem para dentro da casa, com o endereço mudando no meio ==")
	await _check_travel_retarget(city, home, player)

	print("== a troca de qualidade refaz a montanha ==")
	await _check_quality(city, app, home, player, original_quality)

	print("== acordar o hub e voltar de um jogo mantêm o estado da casa ==")
	var window: Node = root.get_node("HubWindow")
	for theme: String in ["", "cabana"]:
		app.set_home_theme(theme)
		await create_timer(0.9).timeout
		var before_in_tower: bool = city.is_home_in_tower()
		var before_pos: Vector3 = home.global_position
		window.is_sleeping = true
		window.is_sleeping = false
		window.woke_up.emit()
		await _physics(3)
		_check("acordar (%s): endereço e torre continuam no mesmo estado" % ("loft" if theme.is_empty() else theme),
				city.is_home_in_tower() == before_in_tower and home.global_position.is_equal_approx(before_pos)
				and city.get_home_tower().is_home_here() == before_in_tower)
	app.set_home_theme("")
	await create_timer(0.9).timeout


## O loft na torre: ao sul da praça (CenterPlan.tower), a 30 m, olhando o norte (a vila e a montanha).
func _check_tower(_city: Node, home: Node3D, terrain: Node3D) -> void:
	var tower: Vector3 = terrain.tower_spot()
	var origin := home.global_position
	_check("o loft fica ao sul da praça, no lugar do CenterPlan (%.1f, %.1f)" % [origin.x, origin.z],
			Vector2(origin.x, origin.z).is_equal_approx(Vector2(0.0, CenterPlan.TOWER_RADIUS)))
	_check("o chão da sala fica a %.0f m (%.2f)" % [CenterPlan.TOWER_ROOM, origin.y],
			is_equal_approx(origin.y, CenterPlan.TOWER_ROOM))
	var to_mountain := (Vector2(tower.x, tower.z) - Vector2(origin.x, origin.z)).normalized()
	var off := rad_to_deg(absf(_window(home).angle_to(to_mountain)))
	_check("a janela olha o norte e a montanha (%.1f° de desvio)" % off,
			_window(home).dot(Vector2(0.0, -1.0)) > 0.9999 and off < 25.0)
	_check("a casa fica em pé (só o giro em Y)", home.global_basis.y.is_equal_approx(Vector3.UP))


## A cabana no pé da trilha: fora da mureta e da trilha, perto do vão, no chão
## plano da zona da montanha, virada para a praça.
func _check_trailhead(city: Node, home: Node3D, terrain: Node3D) -> void:
	var half: float = terrain.field.half  # a mureta do fundo da vila, onde a montanha começa
	var origin := home.global_position
	var center := Vector2(origin.x, origin.z)
	var footprint: Vector2 = home.outer_footprint()
	var points: PackedVector2Array = terrain.footprint_points(center, home.global_basis, footprint)
	var nearest_wall := INF
	var lowest := INF
	var highest := -INF
	var trail_gap := INF
	var trail_points: PackedVector3Array = terrain.trail_world_points()
	for p in points:
		nearest_wall = minf(nearest_wall, maxf(absf(p.x), absf(p.y)) - half)
		var ground: float = terrain.height_at(p)
		lowest = minf(lowest, ground)
		highest = maxf(highest, ground)
		for t in trail_points:
			trail_gap = minf(trail_gap, p.distance_to(Vector2(t.x, t.z)))
	var trail = terrain.trail
	_check("fora da mureta (%.2f m da linha da borda)" % nearest_wall, nearest_wall > 0.3)
	_check("perto do vão da trilha (%.1f m)" % center.distance_to(trail.start), center.distance_to(trail.start) < 20.0)
	var free: float = terrain.field.trail_width / 2.0 + 2.0
	_check("fora da trilha e do acostamento (%.1f m dela)" % trail_gap, trail_gap > free)
	_check("num chão plano (de %.2f a %.2f m)" % [lowest, highest], highest - lowest < 0.02)
	# 23.8: a cabana assenta na neve, três degraus abaixo do chão da sala.
	_check("o chão da sala fica %.2f m acima da neve (%.3f m)" % [HOME_CABIN_LIFT, origin.y - highest],
			absf(origin.y - highest - HOME_CABIN_LIFT) < 0.02 and absf(origin.y - lowest - HOME_CABIN_LIFT) < 0.02)
	var to_plaza := -center.normalized()
	_check("a janela olha a praça", _window(home).dot(to_plaza) > 0.999)
	_check("na zona da montanha (a neve do bairro)", city._map.zone_id_at(origin) == city._backdrop_district)
	_check("a casa fica em pé (só o giro em Y)", home.global_basis.y.is_equal_approx(Vector3.UP))


## O marco fica na entrada do saguão (com a casa na torre) ou na porta da casa (fora
## dela). Desde a 28.6 a torre existe com qualquer tema, e is_home_here() acompanha o endereço.
func _check_door_and_landmark(city: Node, home: Node3D, label: String) -> void:
	var tower: Node3D = city.get_home_tower()
	var in_tower: bool = home.global_transform.is_equal_approx(city.home_address("torre"))
	_check("%s: a torre existe sempre, e responde ao estado da casa (%s)" % [label, "na torre" if in_tower else "fora"],
			tower != null and tower.is_home_here() == in_tower
			and tower.home_place.is_equal_approx(city.home_address("torre")))
	# 23.8: a cabana por fora existe só com a casa no pé da trilha.
	var trail: Variant = city.home_address("trilha") if city._backdrop_terrain() != null else null
	var at_trail: bool = trail != null and home.global_transform.is_equal_approx(trail)
	var cabin: Node3D = city.get_home_cabin()
	_check("%s: a cabana existe só com a casa no pé da trilha (%s)" % [label, "lá" if at_trail else "fora"],
			(cabin != null) == at_trail and (cabin == null or cabin.home_place.is_equal_approx(home.global_transform)))
	var marks: Array = city._map.get_map_data()["landmarks"].filter(
			func(l: Dictionary) -> bool: return l["kind"] == "home")
	var door: Vector3 = home.get_front_door().global_position
	if in_tower and tower != null:
		door = tower.get_entrance().origin
	_check("%s: um marco Casa só, %s" % [label, "na entrada do saguão" if in_tower else "na porta da casa"], marks.size() == 1
			and (marks[0]["pos"] as Vector2).distance_to(Vector2(door.x, door.z)) < 0.01 and marks[0]["name"] == "Casa")
	# Viagem rápida do mural (destino da porta da rua) leva sempre à praça, fora de paredes.
	var dest: Transform3D = home.get_front_door().destination
	_check("%s: destino da viagem rápida do mural fica livre na praça" % label,
			not tower.core_rect().has_point(Vector2(dest.origin.x, dest.origin.z))
			and Vector2(dest.origin.x, dest.origin.z).length() < CenterPlan.PLAZA_RADIUS + 2.0)


## Home.move_to direto, com o jogador dentro: a pose em relação à sala, o olhar
## e a câmera ficam iguais, e ele continua "dentro" em todos os quadros.
func _check_move_carries(city: Node, home: Node3D, player: Node3D, label: String) -> void:
	var head: Node3D = player.get_node("Head")
	var camera: Camera3D = player.get_node("Head/Camera3D")
	player.rotation.y += 0.3
	head.rotation.x = -0.2
	await _physics(5)
	var pose := _relative(home, player)
	var view := _relative(home, camera)
	var arm: float = player.get_arm_length()
	home.move_to(Transform3D(Basis(Vector3.UP, SOMEWHERE_YAW), SOMEWHERE))
	_check("%s: a casa foi para o lugar pedido" % label, home.global_position.is_equal_approx(SOMEWHERE))
	_check("%s: no mesmo quadro, o jogador está no mesmo lugar da sala" % label, _same(pose, _relative(home, player), 0.001))
	_check("%s: e a câmera também (sem tranco)" % label, _same(view, _relative(home, camera), 0.001))
	var inside := await _inside_every_frame(player, 20)
	_check("%s: continua dentro em todos os quadros" % label, inside)
	_check("%s: depois, o mesmo lugar e o mesmo giro na sala" % label, _same(pose, _relative(home, player), 0.02))
	_check("%s: o mesmo olhar para cima e para baixo" % label, is_equal_approx(head.rotation.x, -0.2))
	_check("%s: a câmera no mesmo lugar da sala (%.3f m)" % [label, view.origin.distance_to(_relative(home, camera).origin)],
			_same(view, _relative(home, camera), 0.03))
	_check("%s: o braço da câmera com o mesmo comprimento (%.2f → %.2f)" % [label, arm, player.get_arm_length()],
			absf(arm - player.get_arm_length()) < 0.03)
	# Volta ao endereço (a casa leva o jogador de novo).
	city._place_home()
	_check("%s: de volta ao endereço, ainda dentro" % label, _at(home, city.home_address("torre")) and home.holds(player.global_position))
	await _physics(3)


## O provador: o corpo inteiro fica em pose, solto do jogador, e a câmera foca o
## espelho. O move_to com giro leva o corpo junto (Fase 23.2.1).
func _check_fitting_room(city: Node, home: Node3D, player: Node3D) -> void:
	await _go_inside(player, home)
	var mirror: Node3D = home.find_child("HomeMirror", true, false)
	_check("provador: a casa tem o espelho", mirror != null)
	if mirror == null:
		return
	player.focus_on(mirror)
	await create_timer(1.5).timeout  # a câmera desliza até o espelho
	var body: Node3D = player.get_avatar().get_full_body()
	var camera: Camera3D = player.get_node("Head/Camera3D")
	_check("provador: o jogador está focado, com o corpo em pose", player.is_focused() and player.get_avatar().is_posed())
	var visit: Node3D = home.get_visit()
	_check("provador: a visita recebe a pose do jogador antes", not visit._player_pose().is_empty())
	var body_pose := _relative(home, body)
	var view := _relative(home, camera)
	home.move_to(Transform3D(Basis(Vector3.UP, SOMEWHERE_YAW), SOMEWHERE))
	await _physics(3)
	_check("provador: o corpo em pose está no mesmo lugar da sala (%.3f m)" % body_pose.origin.distance_to(_relative(home, body).origin),
			_same(body_pose, _relative(home, body), 0.01))
	_check("provador: a câmera também", _same(view, _relative(home, camera), 0.01))
	_check("provador: a visita ainda recebe a pose do jogador", not visit._player_pose().is_empty())
	player.leave_focus(true)
	await _physics(3)
	_check("provador: sem o foco, o corpo volta a seguir o jogador", not player.get_avatar().is_posed())
	city._place_home()
	await _physics(3)


## A troca de tema com o jogador dentro: escurece, a casa vai junto com ele.
func _check_theme_inside(city: Node, app: Node, home: Node3D, player: Node3D) -> void:
	var fade: Node = root.get_node("ScreenFade")
	await _go_inside(player, home)
	var pose := _relative(home, player)
	# A tela no instante em que a casa muda de lugar (o sinal moved).
	var at_move := {"amount": -1.0}
	home.moved.connect(func() -> void: at_move["amount"] = fade.get_amount(), CONNECT_ONE_SHOT)
	app.set_home_theme("cabana")
	_check("o tema já é a cabana", home.get_profile().id == "cabana")
	_check("a casa ainda não mudou (a tela escurece antes)", not _at(home, _trailhead(city)))
	var inside := true
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < 900:
		await physics_frame
		inside = inside and player.is_indoors()
	_check("a casa mudou com a tela toda preta (%.2f)" % at_move["amount"], at_move["amount"] > 0.99)
	_check("a cabana foi para o pé da trilha", _at(home, _trailhead(city)))
	_check("o jogador foi junto, no mesmo lugar da sala", _same(pose, _relative(home, player), 0.02))
	_check("e continuou dentro o tempo todo", inside)
	_check("a tela clareou de novo (%.2f)" % fade.get_amount(), fade.get_amount() < 0.05)
	_check_door_and_landmark(city, home, "tema trocado dentro")
	app.set_home_theme("")
	await create_timer(0.9).timeout
	_check("de volta ao loft, na torre, com o jogador dentro", _at(home, city.home_address("torre"))
			and home.holds(player.global_position) and player.is_indoors())


## A visita: quem convidou tem a cabana. O HomeVisit veste a sala, a casa vai
## para a trilha com quem está dentro, e a visita não acaba.
func _check_visit(city: Node, home: Node3D, player: Node3D) -> void:
	var visit: Node3D = home.get_visit()
	var meeting := FakeMeeting.new()
	await _go_inside(player, home)
	visit.use_meeting(meeting)
	meeting.peers = [7]
	meeting.peer_joined.emit(7)
	for i in 6:
		meeting.peer_pose.emit(7, VISITOR_POSE)
		await create_timer(0.06).timeout
	var visitor: Node3D = visit.get_visitor(7)
	_check("o avatar da visita está na sala", visitor != null)
	var guest_pose := _relative(home, visitor) if visitor != null else Transform3D()
	var pose := _relative(home, player)
	meeting.state = VISITING
	meeting.room = {"theme": "cabana", "layout": "", "wall": "", "neon": ""}
	meeting.state_changed.emit()
	meeting.room_changed.emit()
	var inside := true
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < 1000:
		await physics_frame
		inside = inside and player.is_indoors()
	_check("a sala vestiu o tema de quem convidou", home.get_profile().id == "cabana")
	_check("a casa foi para o pé da trilha", _at(home, _trailhead(city)))
	_check("o jogador foi junto, no mesmo lugar da sala", _same(pose, _relative(home, player), 0.02))
	_check("e continuou dentro o tempo todo", inside)
	_check("a visita não acabou por causa da mudança", meeting.left == 0 and meeting.state == VISITING)
	_check("o avatar da visita foi junto", visitor != null and _same(guest_pose, _relative(home, visitor), 0.05))
	_check_door_and_landmark(city, home, "visita")
	# Fim da visita: a sala volta à própria (o loft) e a casa, à torre.
	meeting.state = OFF
	meeting.state_changed.emit()
	await create_timer(1.0).timeout
	_check("fim da visita: o loft de volta na torre, com o jogador dentro", home.get_profile().id == "loft"
			and _at(home, city.home_address("torre")) and home.holds(player.global_position))
	visit.use_meeting(root.get_node("Meeting"))


## "Entrar numa visita" leva o jogador para dentro da casa (travel_to); a sala
## de quem convidou chega no meio da viagem e muda o endereço.
func _check_travel_retarget(city: Node, home: Node3D, player: Node3D) -> void:
	player.teleport_to(Transform3D(Basis.IDENTITY, city.PLAYER_SPAWN))
	await _physics(5)
	_check("o jogador está na praça", not player.is_indoors())
	player.travel_to(home.get_spawn_transform(), "Entrando na casa…")
	await create_timer(0.1).timeout
	home.set_choices({"theme": "cabana"})
	_check("a casa foi para a trilha no meio da viagem", _at(home, _trailhead(city)))
	await create_timer(1.2).timeout
	_check("o jogador chegou dentro da casa, no endereço novo", home.holds(player.global_position)
			and player.global_position.distance_to(home.get_spawn_transform().origin) < 0.3)
	await _physics(3)
	_check("e está em casa", player.is_indoors())
	home.set_choices({})
	await create_timer(0.9).timeout
	_check("a sala volta à própria, na torre", _at(home, city.home_address("torre")) and home.holds(player.global_position))


## A troca de qualidade refaz a montanha: a cabana continua no pé da trilha
## (da montanha nova), com o jogador dentro.
func _check_quality(city: Node, app: Node, home: Node3D, player: Node3D, original_quality: String) -> void:
	app.set_home_theme("cabana")
	await create_timer(0.9).timeout
	_check("a cabana no pé da trilha, com o jogador dentro", _at(home, _trailhead(city)) and home.holds(player.global_position))
	var old_terrain: Node3D = city._backdrop_terrain()
	var quality := GraphicsQualityLevels.other_cell(original_quality)
	app.set_quality(quality)
	var started := Time.get_ticks_msec()
	while (city._backdrop_terrain() == old_terrain or city._backdrop_rebuilding) and Time.get_ticks_msec() - started < 60000:
		await process_frame
	var fresh: Node3D = city._backdrop_terrain()
	_check("a montanha foi refeita (%s → %s)" % [original_quality, quality], fresh != null and fresh != old_terrain)
	_check("a cabana continua no pé da trilha da montanha nova",
			fresh != null and _at(home, _trailhead(city)) and city.get_home_cabin() != null
			and city.get_home_cabin().terrain == fresh)
	await _physics(3)
	_check("e o jogador continua dentro", home.holds(player.global_position) and player.is_indoors())
	_check_door_and_landmark(city, home, "qualidade trocada")
	app.set_quality(original_quality)
	started = Time.get_ticks_msec()
	while (city._backdrop_terrain() == fresh or city._backdrop_rebuilding) and Time.get_ticks_msec() - started < 60000:
		await process_frame
	app.set_home_theme("")
	await create_timer(0.9).timeout


# --- Sem montanha --------------------------------------------------------------

func _check_without_mountain(city: Node, app: Node) -> void:
	var home: Node3D = city.get_home()
	print("== sem montanha (nenhum jogo de RPG) ==")
	_check("a cidade não tem montanha", city._backdrop_terrain() == null)
	var origin := home.global_position
	_check("o loft fica na torre ao sul da praça (%.1f, %.1f, %.1f)" % [origin.x, origin.y, origin.z],
			origin.is_equal_approx(Vector3(0.0, CenterPlan.TOWER_ROOM, CenterPlan.TOWER_RADIUS)))
	_check("a janela olha o norte", _window(home).dot(Vector2(0.0, -1.0)) > 0.9999)
	_check_door_and_landmark(city, home, "loft sem montanha")
	var tower: Transform3D = home.global_transform
	app.set_home_theme("cabana")
	await process_frame
	_check("a cabana sem montanha também fica na torre", home.get_profile().id == "cabana"
			and home.global_transform.is_equal_approx(tower))
	_check("um endereço desconhecido também cai na torre", city.home_address("nao_existe").is_equal_approx(tower))
	_check_door_and_landmark(city, home, "cabana sem montanha")
	app.set_home_theme("")


# --- Utilidades -------------------------------------------------------------------

## As qualidades: uma que refaz a montanha (outro tamanho de grade).
class GraphicsQualityLevels:
	static func other_cell(level: String) -> String:
		var cells := {"leve": 4.0, "media": 3.0, "alta": 2.0}
		for other: String in ["leve", "media", "alta"]:
			if not is_equal_approx(cells[other], cells.get(level, 2.0)):
				return other
		return "leve"


## O pé da trilha de agora, para a casa.
func _trailhead(city: Node) -> Transform3D:
	return city.home_address("trilha")


## A casa está neste endereço?
func _at(home: Node3D, address: Transform3D) -> bool:
	return home.global_transform.is_equal_approx(address)


## Para onde a janela (o -Z da casa) olha, no chão.
func _window(home: Node3D) -> Vector2:
	var forward := -home.global_basis.z
	return Vector2(forward.x, forward.z).normalized()


## A pose de um nó em relação à sala.
func _relative(home: Node3D, node: Node3D) -> Transform3D:
	return home.global_transform.affine_inverse() * node.global_transform


func _same(a: Transform3D, b: Transform3D, meters: float) -> bool:
	return a.origin.distance_to(b.origin) < meters and a.basis.x.distance_to(b.basis.x) < 0.01 \
			and a.basis.z.distance_to(b.basis.z) < 0.01


## Leva o jogador para dentro de casa (o ponto de nascer) e espera a área avisar.
func _go_inside(player: Node3D, home: Node3D) -> void:
	if home.holds(player.global_position) and player.is_indoors():
		return
	player.teleport_to(home.get_spawn_transform())
	var started := Time.get_ticks_msec()
	while not player.is_indoors() and Time.get_ticks_msec() - started < 2000:
		await physics_frame
	await _physics(5)
	_check("o jogador está em casa", player.is_indoors() and home.holds(player.global_position))


## Põe a vista pedida (3ª pessoa ou não) e espera a passagem e o braço assentarem.
func _set_view(player: Node3D, third: bool) -> void:
	if player.is_third_person() != third:
		player.toggle_view()
	var started := Time.get_ticks_msec()
	while not player.is_view_settled() and Time.get_ticks_msec() - started < 2000:
		await process_frame
	await create_timer(1.0).timeout  # o braço chega ao comprimento de dentro


## Espera "count" quadros de física e diz se o jogador ficou "dentro" em todos.
func _inside_every_frame(player: Node3D, count: int) -> bool:
	var inside := true
	for i in count:
		await physics_frame
		inside = inside and player.is_indoors()
	return inside


func _physics(count: int) -> void:
	for i in count:
		await physics_frame


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
