extends SceneTree
## O PRIMEIRO JOGO de um bairro não move os outros (28.3.1). Monta a cidade de verdade duas
## vezes, sem o bairro e com um jogo dele, e compara ao milímetro tudo o que já estava de pé:
## as portas, os pórticos, as placas, os marcos e as estações dos outros bairros. Ao contrário,
## é o último jogo que se desinstala. Um caso por bairro, e o do lugar próprio também só na
## conta, sem nada no disco.
##
## A torre da casa fica de fora: ela ainda troca de canto quando a vila aparece (28.5).
## Um caso só: ... -s res://tests/check_primeiro_jogo.gd -- esportes   (ou rpg, conta...)

## Jogos por bairro: dois quarteirões ou mais em cada um, e todas as pontas com gente.
const GAMES: Dictionary[String, int] = {"aventura": 13, "casual": 13, "rpg": 3}
const GAMES_ELSEWHERE: int = 5
## O bairro que só existe na conta.
const ACCOUNT_CASE: String = "conta"

var failures: int = 0
var fake: GDScript = load("res://tests/fake_library.gd")


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	load("res://tests/quiet_friends.gd").install(root)
	var cases: Array[String] = []
	cases.assign(Array(OS.get_cmdline_user_args()))
	if cases.is_empty():
		cases = Profiles.district_ids()
		cases.append(ACCOUNT_CASE)
	for case: String in cases:
		await _check_first_game(case)
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(0 if failures == 0 else 1)


func _check_first_game(case: String) -> void:
	var id := _own_place_id() if case == ACCOUNT_CASE else case
	var before := await _standing(id, 0, false)
	var after := await _standing(id, 1, case == ACCOUNT_CASE)
	var moved: Array[String] = []
	var doors := 0
	for what: String in before:
		doors += int(what.begins_with("porta"))
		if after.get(what) != before[what]:
			moved.append("%s: %s -> %s" % [what, before[what].origin, after[what].origin if after.has(what) else "sumiu"])
	var others: int = Profiles.district_ids().size() - 1
	_check("%s: chegou, e só ele (%d peças antes, %d depois)" % [case, before.size(), after.size()],
			not before.has("bairro " + id) and after.has("bairro " + id) and before.size() > others * 5)
	_check("%s: as %d portas dos outros, os pórticos, as placas, os marcos e as estações no mesmo lugar (%d mudaram) %s"
			% [case, doors, moved.size(), moved.slice(0, 3)], moved.is_empty() and doors >= (others - 1) * GAMES_ELSEWHERE)


## Tudo o que está de pé numa cidade nova em que o bairro "id" tem "games" jogos: nome → lugar,
## ao milímetro. As peças do próprio bairro ficam de fora.
func _standing(id: String, games: int, in_account: bool) -> Dictionary[String, Transform3D]:
	_install(id, games, in_account)
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = false
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	var categories := root.get_node("GameCategories")
	var found: Dictionary[String, Transform3D] = {}
	for present: String in city._district_ids:
		found["bairro " + present] = Transform3D.IDENTITY
	for portal: Node3D in get_nodes_in_group("game_portal"):
		if city.is_ancestor_of(portal) and portal.app_id > 0 and categories.get_category_id(portal.app_id) != id:
			found["porta %d" % portal.app_id] = _to_the_millimeter(portal)
	for node: Node in city.get_children():
		for kind: String in ["DistrictGate_", "DistrictLandmark_"]:
			if node.name.begins_with(kind) and node.name != kind + id:
				found[node.name] = _to_the_millimeter(node)
	# As placas e as estações não têm o bairro no nome: a chave é a cor dele e a ordem.
	var own_color: Color = categories.get_neon_color(id)
	var seen: Dictionary[String, int] = {}
	for stop: Node3D in get_nodes_in_group("transit_stop"):
		if city.is_ancestor_of(stop) and stop.color != own_color:
			var key := "estação %s" % stop.stop_name
			seen[key] = seen.get(key, 0) + 1
			found["%s %d" % [key, seen[key]]] = _to_the_millimeter(stop)
	for node: Node in city.find_children("*", "StreetSign", true, false):
		var cell: Vector2i = city._cell_of(node.global_position)
		for owner_id: String in city._district_cells:
			if owner_id != id and cell in city._district_cells[owner_id]:
				found["placa %s %s" % [owner_id, city._district_cells[owner_id].find(cell)]] = _to_the_millimeter(node)
	city.free()
	await process_frame
	return found


static func _to_the_millimeter(node: Node3D) -> Transform3D:
	var place := node.global_transform
	return Transform3D(Basis(place.basis.x.snappedf(0.001), place.basis.y.snappedf(0.001), place.basis.z.snappedf(0.001)),
			place.origin.snappedf(0.001))


## A biblioteca do caso. O número do jogo sai do bairro e da ordem dele: o mesmo jogo tem o
## mesmo número com ou sem os outros.
func _install(id: String, games: int, in_account: bool) -> void:
	var ids: Array[String] = Profiles.district_ids()
	var wanted: Array[Array] = []  # [app_id, bairro]
	for k: int in ids.size():
		var count: int = GAMES.get(ids[k], GAMES_ELSEWHERE)
		if ids[k] == id:
			count = 0 if in_account else games
		for i: int in count:
			wanted.append([9100000 + k * 1000 + i, ids[k]])
	var list: Array[SteamGame] = fake.install(root, wanted.size(), false, true)
	var by_id: Dictionary[int, SteamGame] = {}
	for i: int in wanted.size():
		list[i].app_id = wanted[i][0]
		by_id[list[i].app_id] = list[i]
		_tag(wanted[i][0], wanted[i][1])
	root.get_node("SteamLibrary")._games_by_id = by_id
	fake.set_on_disk(root, by_id.keys())
	var account: Array[SteamGame] = []
	if in_account:
		var game := SteamGame.new()
		game.app_id = 9100000 + ids.find(id) * 1000
		game.name = "Jogo da Conta"
		account.append(game)
		_tag(game.app_id, id)
	fake.set_account(root, account)


func _tag(app_id: int, id: String) -> void:
	var tags: Array = Array(Profiles.district(id).tags).slice(0, 1)
	root.get_node("StoreInfo")._cache[str(app_id)] = {"fetched": int(Time.get_unix_time_from_system()), "tags": tags,
			"capsule": "", "capsule_2x": "", "hero": "", "header": ""}


static func _own_place_id() -> String:
	for profile: DistrictProfile in Profiles.districts():
		if profile.place != null:
			return profile.id
	return ""


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
