extends RefCounted
## ONDE ESTÃO OS AMIGOS, para os testes (Fase 27.5): os corpos são todos do FriendCrowd, e um
## teste pergunta pelo LUGAR de cada um, e não de quem ele é filho.
##
##   const At := preload("res://tests/friends_at.gd")
##   At.home_of(self, id)       o lugar dele: onde está, ou para onde já vai andando
##   At.door(self, portal)      os FriendNpc que têm lugar nesta porta (ou no castelo), em ordem
##   At.nowhere(self)     os que não estão em porta nenhuma (passeando, ou de sobra)
##   At.crowd(self)             o FriendCrowd
##   At.lone_crowd(root)        um só para uma porta solta, sem cidade
##   At.stand(self, id)         põe quem passeia parado, em pé, e ele fica

static func crowd(tree: SceneTree) -> Node3D:
	return tree.get_first_node_in_group("friend_crowd")


static func home_of(tree: SceneTree, steam_id: String) -> Vector3:
	return crowd(tree)._people[steam_id].home.origin


static func door(tree: SceneTree, place: Node) -> Array:
	var here: Array = []
	for i: int in 16:
		var spot: Vector3 = place.friend_spot_at(i).origin
		here.append_array(_npcs(tree).filter(func(npc: Node) -> bool:
				return home_of(tree, npc.friend.steam_id).distance_to(spot) < 0.1))
	return here


static func nowhere(tree: SceneTree) -> Array:
	var at_doors: Array = []
	for place: Node in tree.get_nodes_in_group("friend_door"):
		at_doors.append_array(door(tree, place))
	return _npcs(tree).filter(func(npc: Node) -> bool: return not npc in at_doors)


static func lone_crowd(root: Node) -> Node3D:
	var lone: Node3D = load("res://components/friend_walk/friend_crowd.gd").new()
	lone.setup([] as Array[FriendPlace], func(i: int) -> Transform3D: return Transform3D(Basis.IDENTITY, Vector3(2.0 * i, 0.0, 300.0)))
	root.add_child(lone)
	return lone


static func stand(tree: SceneTree, steam_id: String) -> void:
	var person: RefCounted = crowd(tree)._people[steam_id]
	var chosen: RefCounted = null
	for berth: RefCounted in crowd(tree)._berths:
		if berth.stop.seat == 0.0 and berth.held_by.is_empty() and berth.place == person.answer.place:
			chosen = berth
			if berth.stop.kind == FriendPlace.Kind.VIEW:
				break
	if chosen != null:
		crowd(tree)._take(person, chosen)
	crowd(tree)._place_now(person)
	crowd(tree).hold(steam_id, 100000.0)


## Quem está no mundo e não está indo embora.
static func _npcs(tree: SceneTree) -> Array:
	return tree.get_nodes_in_group("friend_npc").filter(func(npc: Node) -> bool:
			return crowd(tree).is_ancestor_of(npc) and crowd(tree).body_of(npc.friend.steam_id) == npc)
