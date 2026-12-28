extends RefCounted
## AMIGOS INVENTADOS no mapa e na busca (Fase 27.10), para os três testes deles montarem igual.
## A cidade já de pé; chame quiet_friends.gd antes. O relógio dos corpos passa a ser do teste.
##
##   const Pins := preload("res://tests/friend_pins.gd")
##   await Pins.set_friends(self, [Pins.friend(1), Pins.friend(2, porta.app_id)], [2])  # o 2 jogou RPG

static func id(number: int) -> String:
	return "765611900000%05d" % (200 + number)


static func friend(number: int, game_id: int = 0, friend_name: String = "") -> SteamFriend:
	var made := SteamFriend.new()
	made.steam_id = id(number)
	made.name = friend_name if not friend_name.is_empty() else "Inventado %02d" % number
	made.status = SteamFriend.Status.ONLINE
	made.game_id = game_id
	made.game_name = "Jogo Inventado" if game_id > 0 else ""
	return made


## Entrega a lista e anda o relógio até cada um estar no lugar dele. "rpg" = quem jogou RPG há
## pouco (passeia na vila).
static func set_friends(tree: SceneTree, friends: Array, rpg: Array = []) -> void:
	var recents := tree.root.get_node("FriendRecents")
	recents._recent.clear()
	var district: RefCounted = tree.get_first_node_in_group("friend_crowd")._berths.filter(
			func(berth: RefCounted) -> bool: return not berth.place.categories.is_empty()).map(
			func(berth: RefCounted) -> RefCounted: return berth.place).pop_front()
	for number: int in rpg:
		var game := RecentGame.new()
		game.app_id = 9999000 + number
		game.minutes = 60
		tree.root.get_node("StoreInfo")._cache[str(game.app_id)] = {"fetched": int(Time.get_unix_time_from_system()),
				"hero": "", "header": "", "tags": [Profiles.district(district.categories[0]).tags[0]], "capsule": "", "capsule_2x": ""}
		recents._recent[id(number)] = [game] as Array[RecentGame]
	var list: Array[SteamFriend] = []
	list.assign(friends)
	tree.root.get_node("FriendsService")._set_friends(list)
	await pass_time(tree, 4.0)


static func pass_time(tree: SceneTree, seconds: float, step: float = 0.1) -> void:
	var crowd := tree.get_first_node_in_group("friend_crowd")
	crowd.set_process(false)
	for i: int in ceili(seconds / step):
		crowd.advance(step)
		for npc: Node in tree.get_nodes_in_group("friend_npc"):
			npc._advance_fade(step)
	await tree.physics_frame


## Anda o relógio até este amigo sair de onde está (true) ou "seconds" passarem.
static func until_he_moves(tree: SceneTree, steam_id: String, seconds: float = 90.0) -> bool:
	var crowd := tree.get_first_node_in_group("friend_crowd")
	var from: Vector3 = crowd.where_is(steam_id)
	for i: int in ceili(seconds):
		await pass_time(tree, 1.0)
		if from.distance_to(crowd.where_is(steam_id)) > 1.0:
			return true
	return false
