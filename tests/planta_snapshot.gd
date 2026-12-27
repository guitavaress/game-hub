extends RefCounted
## Captura só dados estáveis; nenhuma capa ou informação da biblioteca real.

static func capture(city: Node) -> Dictionary:
	var map: Node = city.get_node("CityMap")
	var data: Dictionary = map.get_map_data()
	var districts: Dictionary = {}
	var index: int = 0
	for area: Dictionary in data["areas"]:
		var id: String = area["id"]
		var cells: Array = []
		# 26.5: o bairro que mora fora da grade não tem quarteirão, pórtico nem letreiro.
		for cell: Vector2i in city._district_cells.get(id, []):
			cells.append([cell.x, cell.y])
		var stations: Array = []
		for stop: Node in city.get_tree().get_nodes_in_group("transit_stop"):
			if city.is_ancestor_of(stop) and stop.order >= (index + 1) * 10 and stop.order < (index + 2) * 10:
				stations.append({"name": stop.stop_name, "transform": pose(stop)})
		districts[id] = {"blocks": cells, "games": area["games"],
			"gate": _pose_of(city, "DistrictGate_" + id),
			"sign": _pose_of(city, "DistrictSign_" + id), "stations": stations}
		index += 1
	var games: Dictionary = {}
	# 26.8: a porta apagada (jogo da conta para instalar) não é um jogo da biblioteca: conta à parte.
	var to_install: Array[int] = []
	for portal: Node in city.get_tree().get_nodes_in_group("game_portal"):
		var child := portal.get_parent()
		if not city.is_ancestor_of(child) or not String(child.name).begins_with("Building_"):
			continue
		if portal.get_state() != portal.State.READY:
			to_install.append(portal.app_id)
			continue
		# Andares e parede só existem no prédio (o arco do bioma não tem).
		var floors: Variant = null
		var wall_path: String = ""
		if child.has_method("get_poster_rect"):
			var wall: Texture2D = child._walls_material.get_shader_parameter("wall_albedo")
			floors = child.variant.floors
			wall_path = wall.resource_path
		games[str(child.game.app_id)] = {"district": child.category_id,
			"shell": child.get_script().resource_path, "floors": floors,
			"wall": wall_path, "transform": pose(child)}
	return {"half": (data["bounds"] as Rect2).size.x / 2.0, "districts": districts, "games": games, "to_install": to_install}


static func _pose_of(city: Node, path: String) -> Array:
	return pose(city.get_node(path)) if city.has_node(path) else []


static func pose(node: Node3D) -> Array:
	var result: Array = []
	for value: Vector3 in [node.global_position, node.global_basis.x, node.global_basis.y, node.global_basis.z]:
		for number: float in [value.x, value.y, value.z]:
			result.append(snappedf(number, 0.0001))
	return result
