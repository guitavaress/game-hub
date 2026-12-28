extends SceneTree
## Teste do rastro (Fase 27.6): os retratos de quem jogou há pouco, ao lado da porta.
##   conta     o arranjo, o nome comprido, a inicial;
##   porta     0, 1, 3 e 8 amigos, acesa e apagada; a foto que chega; esconder; uma porta por quadro;
##   casas     nas 24 casas da vila, o retrato não encosta em nada, e dá para vê-lo e mirar nele;
##   predios   o mesmo em 40 prédios de todos os jeitos, no arco e com os enfeites dos bairros;
##   estante   a frase no cartão do jogo, e a linha no HUD.
##
## Os amigos e os jogos são inventados. Uma parte só: -- casas

const PLACE_ID := "rpg"
const GAME := 9100000
const EYE := 1.6
## Um amigo parado na porta: um cilindro deste raio (m).
const BODY := 0.3

var failures := 0
var service: Node
var recents: Node
var fake: GDScript
var trace_script: GDScript
var portal_scene: PackedScene


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	load("res://tests/quiet_friends.gd").install(root)
	service = root.get_node("FriendsService")
	recents = root.get_node("FriendRecents")
	fake = load("res://tests/fake_library.gd")
	fake.install(root, 0, false, true)
	trace_script = load("res://components/friend_trace/friend_trace.gd")
	portal_scene = load("res://components/game_portal/game_portal.tscn")
	var files := _user_files("user://")
	var only := OS.get_cmdline_user_args()
	for part: Array in [["conta", _check_math], ["porta", _check_portal], ["casas", _check_houses],
			["predios", _check_buildings], ["estante", _check_shelf]]:
		if only.is_empty() or part[0] in only:
			print("== %s ==" % part[0])
			await (part[1] as Callable).call()
	_check("nenhum arquivo novo em user://", _user_files("user://") == files)
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


# --- As contas -------------------------------------------------------------------

func _check_math() -> void:
	for space: AABB in [AABB(Vector3(-1.3, 0.9, 0.2), Vector3(0.44, 1.45, 0.05)), AABB(Vector3(0.8, 0.9, 0.0), Vector3(0.95, 1.45, 0.05))]:
		for count: int in [1, 2, 3]:
			var cards := _cards(space, count, true)
			var ok := cards.size() == count + 1
			for i in cards.size():
				ok = ok and space.grow(0.001).encloses(AABB(cards[i].position * Vector3(1, 1, 0) + Vector3(0, 0, space.position.z), cards[i].size * Vector3(1, 1, 0)))
				for j in i:
					ok = ok and not cards[i].intersects(cards[j])
			_check("%d retrato(s) e o \"+N\" num espaço de %.2f m: dentro dele e sem se encostar" % [count, space.size.x], ok)
	var wide: Array = trace_script.arrange(3, AABB(Vector3.ZERO, Vector3(0.95, 1.45, 0.05)))
	var thin: Array = trace_script.arrange(3, AABB(Vector3.ZERO, Vector3(0.44, 1.45, 0.05)))
	_check("no largo, um triângulo; no estreito, uma coluna", wide[1].origin.y == wide[2].origin.y and wide[0].origin.y > wide[1].origin.y
			and thin[0].origin.x == thin[1].origin.x and thin[1].origin.x == thin[2].origin.x)

	var limit: float = trace_script.PHOTO
	var family := "👨‍👩‍👧"
	for text: String in ["Ana", "Um Nome de Amigo Comprido Demais Para Um Quadrinho", "ＷＷＷＷＷＷＷＷＷＷＷＷＷＷＷＷ", family.repeat(12),
			"プレイヤーの長い名前プレイヤーの長い名前", "صديق قديم من مدينة بعيدة جدا جدا", "a\nb"]:
		var fitted: String = trace_script.fit_name(text)
		_check("o nome cabe: %s" % fitted, trace_script._name_width(fitted) <= limit and not fitted.contains("\n") and not fitted.is_empty())
	_check("o curto fica inteiro, e o comprido ganha reticências", trace_script.fit_name("Ana") == "Ana"
			and trace_script.fit_name("Um Nome de Amigo Comprido Demais").ends_with("…"))
	_check("o emoji não é cortado no meio", trace_script.fit_name(family.repeat(12)).trim_suffix("…").replace(family, "").is_empty())
	_check("a inicial", trace_script.initial(" ana") == "A" and trace_script.initial(family + "Bia") == family
			and trace_script.initial("élio") == "É" and trace_script.initial("") == "?")


# --- Uma porta -------------------------------------------------------------------

func _check_portal() -> void:
	var portal := _new_portal(GAME)
	portal.installable = true
	root.add_child(portal)
	var trace: Node3D = portal.get_node("FriendTrace")
	var watch := root.get_node("InstallWatch")
	var states: Dictionary = {"acesa": watch.State.READY, "apagada": watch.State.NONE, "baixando": watch.State.DOWNLOADING}
	for state: String in states:
		fake.set_state(root, GAME, states[state])
		for count: int in [0, 1, 3, 8]:
			_set_players(count)
			await _frames(3)
			var more := "" if count <= 3 else "+%d" % (count - 3)
			_check("%s, %d amigo(s): %d retrato(s) e \"%s\"" % [state, count, mini(count, 3), more],
					_names(trace) == range(mini(count, 3)).map(func(i: int) -> String: return "Amigo %d" % (i + 1)) and _more(trace) == more)
			_check("    e o cartão: \"%s\"" % recents.phrase(GAME), portal.get_look_info()["trace"] == recents.phrase(GAME)
					and recents.phrase(GAME).is_empty() == (count == 0))

	# Quem não mudou é o mesmo nó; todos estão offline.
	_set_players(3)
	await _frames(3)
	var before: Array = trace._portraits.duplicate()
	_check("offline também aparece", service.get_online_friends().is_empty() and before.size() == 3)
	recents.changed.emit()
	service.friends_changed.emit()
	await _frames(3)
	_check("um aviso sem mudança não refaz nada", trace._portraits == before)
	recents._recent[_id(3)][0].minutes = 5000  # ele passou na frente
	recents.changed.emit()
	await _frames(3)
	_check("a ordem mudou: são os mesmos quadros, noutro lugar", _names(trace) == ["Amigo 3", "Amigo 1", "Amigo 2"]
			and trace._portraits == [before[2], before[0], before[1]] and before[2].position.is_equal_approx(trace_script.arrange(3, trace.room)[0].origin))
	service.get_friend(_id(1)).name = "Outro Nome"
	service.friends_changed.emit()
	await _frames(3)
	_check("o amigo trocou de nome", _names(trace) == ["Amigo 3", "Outro Nome", "Amigo 2"])

	# A foto.
	var photo := ImageTexture.create_from_image(Image.create(64, 64, false, Image.FORMAT_RGB8))
	var portrait: Node3D = trace._portraits[0]
	_check("sem foto, a inicial", portrait._initial.visible and portrait._initial.text == "A" and portrait._material.albedo_texture == null)
	service.avatar_ready.emit(_id(3), photo)
	_check("a foto chega depois: ela entra só no quadro dele", portrait._material.albedo_texture == photo and not portrait._initial.visible
			and trace._portraits[1]._initial.visible)
	service._avatars[_id(2)] = photo
	service.get_friend(_id(2)).avatar_url = "http://127.0.0.1:9/foto.jpg"
	service.friends_changed.emit()
	await _frames(3)
	_check("a que já estava no hub também", trace._portraits[2]._material.albedo_texture == photo)
	service.get_friend(_id(1)).avatar_url = "http://127.0.0.1:9/%s.jpg" % SteamFriend.DEFAULT_AVATAR_HASH
	service._avatars[_id(1)] = photo
	service.friends_changed.emit()
	await _frames(3)
	_check("o \"?\" da Steam não conta como foto", trace._portraits[1]._initial.visible)
	service._avatars.clear()

	# Esconder: sai na origem.
	var app := root.get_node("AppConfig")
	var config := FileAccess.get_file_as_string("user://config.cfg")
	app.hide_friend(_id(3))
	await _frames(3)
	_check("o escondido some, e os outros continuam", _names(trace) == ["Outro Nome", "Amigo 2"] and not portal.get_look_info()["trace"].contains("Amigo 3"))
	app.show_friend(_id(3))
	await _frames(3)
	_check("e volta", _names(trace).size() == 3)
	FileAccess.open("user://config.cfg", FileAccess.WRITE).store_string(config)
	var loose: Array = trace.find_children("*", "", true, false).filter(func(n: Node) -> bool:
		return String(n.name).contains("Amigo") or String(n.name).contains("7656"))
	_check("nenhum nó leva nome nem SteamID", loose.is_empty())

	# Uma porta por quadro.
	var many: Array[Node3D] = []
	for i in 12:
		many.append(_new_portal(GAME if i % 2 == 0 else GAME + 1))
		root.add_child(many[-1])
	await _frames(20)
	_set_players(0)
	await _frames(20)
	_set_players(3)
	var steps: Array[int] = []
	for i in 8:
		await process_frame
		steps.append(many.filter(func(p: Node3D) -> bool: return not p.get_node("FriendTrace")._portraits.is_empty()).size())
	var jumps: Array = range(1, steps.size()).map(func(i: int) -> int: return steps[i] - steps[i - 1])
	_check("uma porta por quadro, e a vazia não gasta a vez (%s)" % [steps], jumps.max() == 1 and steps[-1] == 6)
	for node: Node in many + [portal]:
		node.free()
	var bare: Node3D = portal_scene.instantiate()
	bare.app_id = GAME
	root.add_child(bare)
	_check("a porta que não diz onde cabe fica sem rastro", bare.get_node_or_null("FriendTrace") == null)
	bare.free()


# --- As 24 casas -----------------------------------------------------------------

func _check_houses() -> void:
	var place: Resource = Profiles.district(PLACE_ID).place
	var games: Array[SteamGame] = []
	for i in 60:
		var game := SteamGame.new()
		game.app_id = GAME + i
		game.name = "Jogo Falso %02d" % i
		games.append(game)
		root.get_node("StoreInfo")._cache[str(game.app_id)] = {"fetched": int(Time.get_unix_time_from_system()), "hero": "", "header": "",
				"tags": [Profiles.district(PLACE_ID).tags[0]], "capsule": "", "capsule_2x": ""}
	fake.set_account(root, games)
	fake.set_on_disk(root, games.slice(0, 12).map(func(game: SteamGame) -> int: return game.app_id))
	fake.forget_residents()
	var village: Node3D = load("res://worlds/city/village/village.gd").new()
	root.add_child(village)
	village.setup(place, 150.0, PLACE_ID, Profiles.district(PLACE_ID).biome, "alta")
	# Até antes de as peças virarem desenho: sem janela, um MultiMesh não devolve os lugares.
	while village._steps[0].get_method() != &"_build_batches":
		village.build_next()
	_set_players(8, games.map(func(game: SteamGame) -> int: return game.app_id))
	await _frames(40)

	var things: Array[Dictionary] = []
	for mesh: Mesh in village._batch._copies:
		for copy: Array in village._batch._copies[mesh]:
			things.append({"mesh": mesh, "place": copy[0]})
	var homes: Array = village._houses.filter(func(h: Node) -> bool: return h.portal != null)
	_check("são 24 casas com jogo, acesas e apagadas", homes.size() == 24 and homes.any(func(h: Node) -> bool: return h.is_lit())
			and homes.any(func(h: Node) -> bool: return not h.is_lit()))
	var arranged := {}
	var narrow := 0
	for i in homes.size():
		var house: Node3D = homes[i]
		# A escada da equipe da luz encosta embaixo do lampião.
		var ladder := AABB(Vector3(house.lamp_spot().x - 0.25, 0.0, house.wall_z()), Vector3(0.5, 2.1, 0.6))
		var problems := await _door_problems(house.portal, things + _own_things(house), [ladder])
		arranged[house.portal.trace_room.size.x > 0.8] = true
		narrow += 1 if house.walls.x < 6.0 else 0
		_check("casa %d (%dx%d) %s" % [i, house.walls.x, house.walls.y, problems], problems.is_empty())
	_check("há casas com e sem janela do lado do rastro, e casas estreitas (%d)" % narrow, arranged.size() == 2 and narrow > 0)

	# A casa troca de morador: o rastro é o do jogo novo.
	var home: Node3D = homes[0]
	var free: SteamGame = SteamGame.new()
	free.app_id = GAME + 999
	free.name = "Jogo sem ninguém"
	home.set_resident(free)
	await _frames(4)
	var emptied: bool = home.portal.get_node("FriendTrace")._portraits.is_empty()
	home.set_resident(games[3])
	await _frames(4)
	_check("a casa troca de morador: o rastro vai junto", emptied and home.portal.get_node("FriendTrace")._portraits.size() == 3)
	home.set_resident(null)
	await _frames(2)
	_check("sem morador, sem rastro", home.find_children("FriendTrace", "", true, false).is_empty())
	village.free()


# --- Os prédios e o arco ---------------------------------------------------------

func _check_buildings() -> void:
	var source: String = (load("res://worlds/city/building_facade.gdshader") as Shader).code
	var cell := _shader_number(source, "SHOP_CELL")
	var glass_start := cell * (1.0 - _shader_number(source, "SHOP_GLASS") / 2.0) - cell * 0.03
	var profiles: Array = Profiles.world().districts
	var seen := {}
	var bad: Array[String] = []
	var parent := Node3D.new()
	root.add_child(parent)
	for i in 40:
		var profile: Resource = profiles[i % profiles.size()]
		var building := _new_shell("res://worlds/city/city_building.gd", GAME + i, profile.id)
		parent.add_child(building)
		_set_players(8, [GAME + i])
		await _frames(3)
		seen["marquise %s" % building.variant.canopy] = true
		seen["andares %d" % building.variant.floors] = true
		# A vitrine é desenhada pelo shader: aqui ela é uma caixa na parede.
		var shop := AABB(Vector3(-building.size.x / 2.0, 0.44, -0.1), Vector3(building.size.x / 2.0 - glass_start, 2.62, 0.4))
		for problem: String in await _door_problems(building.portal, _own_things(building), [shop]):
			bad.append("%d: %s" % [i, problem])
		building.free()
	_check("40 prédios %s" % [bad], bad.is_empty())
	_check("com e sem marquise, de 3 a 7 andares (%s)" % [seen.keys()], seen.size() == 7)

	# Um quarteirão de cada bairro, com os enfeites dele.
	var layout: GDScript = load("res://worlds/city/city_layout.gd")
	bad.clear()
	var decorated := 0
	for profile: Resource in profiles:
		if profile.props_script.is_empty() or profile.place != null:
			continue
		var block := Node3D.new()
		root.add_child(block)
		var maker: Node = load("res://worlds/city/district_props/address_totem.gd").new()
		var typed: Array = maker.buildings  # um Array[CityBuilding] vazio
		maker.free()
		var lots: Array = layout.lots_facing_center_first(Vector2i(1, 1))
		for i in lots.size():
			var building := _new_shell("res://worlds/city/city_building.gd", GAME + i, profile.id)
			building.transform = layout.lot_transform(Vector2i(1, 1), lots[i])
			block.add_child(building)
			typed.append(building)
		load("res://worlds/city/district_props/district_props.gd").decorate(block, profile.id, Vector2i(1, 1), typed)
		_set_players(8, range(GAME, GAME + lots.size()))
		await _frames(12)
		var props: Array[Dictionary] = []
		for child in block.get_children():
			if child.get("portal") == null:
				props.append_array(_own_things(child))
				decorated += 1
		for building: Node3D in typed:
			for problem: String in await _door_problems(building.portal, _own_things(building) + props, []):
				bad.append("%s: %s" % [profile.id, problem])
		block.free()
	_check("os enfeites de %d bairros %s" % [decorated, bad], bad.is_empty() and decorated >= 8)

	var arch := _new_shell("res://components/portal_shell/arch_shell.gd", GAME, "cartas")
	parent.add_child(arch)
	_set_players(8)
	await _frames(3)
	var problems := await _door_problems(arch.portal, _own_things(arch), [])
	_check("o arco %s" % [problems], problems.is_empty())
	parent.free()


# --- A estante e o HUD -----------------------------------------------------------

func _check_shelf() -> void:
	var game := SteamGame.new()
	game.app_id = GAME
	game.name = "Jogo Falso"
	var other := SteamGame.new()
	other.app_id = GAME + 1
	other.name = "Outro Jogo"
	var games: Array[SteamGame] = [game, other]
	_set_players(3)
	for on_disk: bool in [true, false]:
		fake.set_on_disk(root, [GAME] if on_disk else [])
		var shelf: Node3D = load("res://components/library_shelf/library_shelf.gd").new()
		shelf.installable = true
		shelf.game_source = func() -> Array[SteamGame]: return games
		root.add_child(shelf)
		await process_frame
		_check("na estante, %s: a frase no cartão do jogo, e nada no do outro" % ("no disco" if on_disk else "fora dele"),
				shelf.get_box(GAME).get_look_info()["trace"] == "Amigo 1 e mais 2 jogaram aqui há pouco"
				and shelf.get_box(GAME + 1).get_look_info()["trace"] == "")
		var hud: CanvasLayer = load("res://ui/hud.gd").new()
		root.add_child(hud)
		hud.set_look_info(shelf.get_box(GAME).get_look_info())
		_check("o HUD mostra a frase", hud.get_look_trace() == "Amigo 1 e mais 2 jogaram aqui há pouco" and hud._look_trace.visible)
		hud.set_look_info(shelf.get_box(GAME + 1).get_look_info())
		_check("e a esconde quando não há", not hud._look_trace.visible)
		hud.free()
		shelf.free()


# --- O que está errado numa porta ---------------------------------------------------

## Os quadros e o "+N" contra a geometria, no espaço do portal; e se dá para vê-los e mirar.
func _door_problems(portal: Node3D, things: Array[Dictionary], blocks: Array) -> Array[String]:
	var problems: Array[String] = []
	var trace: Node3D = portal.get_node("FriendTrace")
	if trace._portraits.size() != 3 or _more(trace) != "+5":
		return ["%d retratos, \"%s\"" % [trace._portraits.size(), _more(trace)]]
	var cards := _cards(trace.room, 3, true)
	for i in 3:
		if not trace._portraits[i].position.is_equal_approx(trace_script.arrange(3, trace.room)[i].origin):
			problems.append("um retrato fora do lugar")
	var to_portal := portal.global_transform.affine_inverse()
	var near := AABB(cards[0])
	for card in cards:
		near = near.merge(card)
	if near.position.y < 0.85 or near.end.y > 2.4 or absf(near.get_center().y - EYE) > 0.15:
		problems.append("fora da altura dos olhos: %s" % near)
	for block: AABB in blocks:
		if cards.any(func(card: AABB) -> bool: return card.intersects(block)):
			problems.append("bate na escada ou na vitrine")
	# De onde se olha: na volta do jogo (o ReturnPoint) e a 2 m, de frente para os quadros.
	var eyes: Array[Vector3] = [Vector3(0.0, EYE, (portal.get_node("ReturnPoint") as Node3D).position.z),
			Vector3(near.get_center().x, EYE, near.position.z + 2.0)]
	var sight := near.expand(near.get_center() - Vector3(0.0, 0.0, 0.5))
	for eye in eyes:
		sight = sight.expand(eye)
	var walls: Array[float] = []  # a parede atrás de cada quadro
	walls.resize(cards.size())
	walls.fill(-99.0)
	for thing in things:
		var place: Transform3D = to_portal * (thing["place"] as Transform3D)
		var bounds: AABB = place * (thing["box"] if thing.has("box") else (thing["mesh"] as Mesh).get_aabb())
		if not bounds.intersects(sight):
			continue
		if thing.has("box"):
			if cards.any(func(card: AABB) -> bool: return card.intersects(bounds)):
				problems.append("bate num texto ou imagem")
			continue
		var faces := (thing["mesh"] as Mesh).get_faces()
		var hits := false
		var hides := false
		for f in range(0, faces.size(), 3):
			var a := place * faces[f]
			var b := place * faces[f + 1]
			var c := place * faces[f + 2]
			for k in cards.size():
				hits = hits or _touches(cards[k], a, b, c)
				var front := Vector3(cards[k].get_center().x, cards[k].get_center().y, cards[k].end.z)
				var behind: Variant = Geometry3D.segment_intersects_triangle(front, front - Vector3(0.0, 0.0, 1.0), a, b, c)
				if behind != null:
					walls[k] = maxf(walls[k], behind.z)
			for eye in eyes:
				for card in cards:
					hides = hides or Geometry3D.segment_intersects_triangle(eye, card.get_center() + Vector3(0, 0, 0.03), a, b, c) != null
		if hits:
			problems.append("bate em %s" % bounds)
		if hides:
			problems.append("fica atrás de %s" % bounds)
	if walls.any(func(z: float) -> bool: return absf(z - trace.room.position.z) > 0.01):
		problems.append("não encosta na parede: ela está em %s, e o quadro em %.3f" % [walls, trace.room.position.z])
	# Os amigos que jogam agora, em pé na porta.
	for i in 12:
		var friend: Vector3 = (portal.global_transform.affine_inverse() * portal.friend_spot_at(i)).origin
		for eye in eyes:
			for card in cards:
				var pair := Geometry3D.get_closest_points_between_segments(eye, card.get_center(), friend, friend + Vector3.UP * 1.9)
				if pair[0].distance_to(pair[1]) < BODY:
					problems.append("fica atrás do amigo %d" % i)
	# A mira nos quadros acha a porta.
	await physics_frame
	await physics_frame
	for eye in eyes:
		for card in cards:
			var query := PhysicsRayQueryParameters3D.create(portal.global_transform * eye, portal.global_transform * card.get_center(), 4)
			query.collide_with_areas = true
			var hit := portal.get_world_3d().direct_space_state.intersect_ray(query)
			if hit.is_empty() or (hit["collider"] as Node).get_parent() != portal:
				problems.append("a mira não acha a porta")
	return problems


## As caixas dos quadros, já com a inclinação, e a do "+N" no fim. 1 mm menores: encostar pode.
func _cards(space: AABB, count: int, with_tag: bool) -> Array[AABB]:
	var boxes: Array[AABB] = []
	var card: Vector3 = trace_script.CARD
	for place: Transform3D in trace_script.arrange(count, space):
		boxes.append((place * AABB(Vector3(-card.x / 2.0, -card.y / 2.0, 0.0), card)).grow(-0.001))
	if with_tag:
		var tag: Vector3 = trace_script.TAG
		boxes.append((trace_script.tag_place(space) * AABB(Vector3(-tag.x / 2.0, -tag.y / 2.0, 0.0), tag)).grow(-0.001))
	return boxes


## O triângulo entra na caixa? Corta-o pelos seis lados dela: se sobra algo, entra.
func _touches(box: AABB, a: Vector3, b: Vector3, c: Vector3) -> bool:
	if not AABB(a, Vector3.ZERO).expand(b).expand(c).grow(0.0001).intersects(box):
		return false
	var shape := PackedVector3Array([a, b, c])
	for axis in 3:
		var way := Vector3.ZERO
		way[axis] = 1.0
		for plane: Plane in [Plane(way, box.end[axis]), Plane(-way, -box.position[axis])]:
			shape = Geometry3D.clip_polygon(shape, plane)
			if shape.is_empty():
				return false
	return true


## Tudo o que se vê num nó, menos o rastro: malhas, peças de CSG, textos e imagens.
func _own_things(node: Node) -> Array[Dictionary]:
	var things: Array[Dictionary] = []
	for child: Node in [node] + node.find_children("*", "VisualInstance3D", true, false):
		if child.get_parent() == null or not child is VisualInstance3D or _in_trace(child):
			continue
		var at: Transform3D = (child as Node3D).global_transform
		if child is MeshInstance3D:
			things.append({"mesh": child.mesh, "place": at})
		elif child is CSGShape3D:
			var meshes: Array = child.get_meshes()  # vazio em quem faz parte de outro
			if meshes.size() == 2:
				things.append({"mesh": meshes[1], "place": at * (meshes[0] as Transform3D)})
		elif child is Label3D or child is Sprite3D:
			if child.visible:
				things.append({"box": child.get_aabb(), "place": at})
	return things


func _in_trace(node: Node) -> bool:
	while node != null:
		if node.get_script() == trace_script:
			return true
		node = node.get_parent()
	return false


func _shader_number(source: String, key: String) -> float:
	return source.get_slice("const float %s = " % key, 1).to_float()


# --- Peças do teste -----------------------------------------------------------------

func _id(i: int) -> String:
	return "765611900000%05d" % i


## "count" amigos offline, que jogaram estes jogos: o 1 mais que o 2, e assim por diante.
func _set_players(count: int, app_ids: Array = [GAME]) -> void:
	var friends: Array[SteamFriend] = []
	recents._recent.clear()
	for i in range(1, count + 1):
		var friend := SteamFriend.new()
		friend.steam_id = _id(i)
		friend.name = "Amigo %d" % i
		friends.append(friend)
		var played: Array[RecentGame] = []
		for app_id: int in app_ids:
			var game := RecentGame.new()
			game.app_id = app_id
			game.minutes = 1000 - i
			played.append(game)
		recents._recent[friend.steam_id] = played
	service._set_friends(friends)
	recents.changed.emit()


func _new_portal(app_id: int) -> Node3D:
	var portal: Node3D = portal_scene.instantiate()
	portal.app_id = app_id
	portal.trace_room = AABB(Vector3(-1.75, 0.9, -0.6), Vector3(0.95, 1.45, 0.05))
	return portal


func _new_shell(path: String, app_id: int, category: String) -> Node3D:
	var shell: Node3D = load(path).new()
	var game := SteamGame.new()
	game.app_id = app_id
	game.name = "Jogo Falso %d" % (app_id - GAME)
	shell.game = game
	shell.category_id = category
	shell.size = Vector3(10.0, load("res://worlds/city/building_variant.gd").from_app_id(app_id).body_height(), 10.0)
	return shell


func _names(trace: Node3D) -> Array:
	return trace._portraits.map(func(p: Node3D) -> String: return p._name.text)


func _more(trace: Node3D) -> String:
	return trace._tag_label.text if trace._tag != null and trace._tag.visible else ""


func _user_files(folder: String) -> PackedStringArray:
	var files := PackedStringArray()
	for file in DirAccess.get_files_at(folder):
		if not folder.contains("/logs"):
			files.append(folder.path_join(file))
	for sub in DirAccess.get_directories_at(folder):
		files.append_array(_user_files(folder.path_join(sub)))
	return files


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
