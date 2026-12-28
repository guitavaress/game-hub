extends SceneTree
## Teste do minimapa e do mapa grande (Fase 8.5), com a biblioteca de verdade
## e com 200 jogos falsos:
##   - o minimapa segue o jogador, mostra o bairro onde ele está e o destino;
##   - M abre o mapa grande e pausa; M ou Esc fecham;
##   - o mapa não abre com a busca aberta, e a busca não abre com o mapa aberto;
##   - tudo da planta cabe no mapa grande;
##   - a opção "Bússola e mapa" esconde o minimapa.

const BALATRO := 2379780

const Pins := preload("res://tests/friend_pins.gd")

var failures := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	load("res://tests/quiet_friends.gd").install(root)
	var config := root.get_node("AppConfig")
	var original_show: bool = config.get_show_map()
	config.set_show_map(true)

	print("== biblioteca de verdade ==")
	var city: Node = await _new_city()
	await _check_minimap(city)
	await _check_world_map(city)
	city.queue_free()
	await process_frame

	print("== 200 jogos falsos ==")
	var library_script: GDScript = load("res://tests/fake_library.gd")
	library_script.install(root, 200)
	city = await _new_city()
	await _check_world_map(city)
	await _check_fits(city)
	await _check_friends(city)

	config.set_show_map(original_show)
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


func _check_minimap(city: Node) -> void:
	var player = city.get_node("Player")
	var hud = player.get_hud()
	var mini = hud.get_minimap()
	var guide = city.get_node("RouteGuide")
	var map = get_first_node_in_group("world_map")
	_check("o minimapa existe e aparece", mini != null and mini.visible)
	_check("minimapa continua sem nomes sobre a planta nem legenda",
		mini.follow_player and not mini.show_labels and mini.find_child("MapLegend", true, false) == null)
	mini.refresh()
	_check("a seta fica no meio (segue o jogador)", mini.get_player_pixel().distance_to(mini.size / 2.0) < 1.0)
	_check("na praça: nome embaixo = \"Praça\"", mini.get_area_name() == "Praça")

	var portal = city.get_node("Building_%d/GamePortal" % BALATRO)
	player.teleport_to(Transform3D(Basis.IDENTITY, portal.get_return_transform().origin))
	mini.refresh()
	var expected: String = map.area_name_at(player.global_position)
	_check("no bairro do Balatro: nome = \"%s\"" % expected, mini.get_area_name() == expected and expected != "Praça" and not expected.is_empty())
	var before: Vector2 = mini.to_pixel(Vector2(player.global_position.x, player.global_position.z))
	_check("escala do minimapa: 1 m = %.1f px" % mini.get_scale_pixels(), is_equal_approx(mini.get_scale_pixels(), 1.4))
	_check("o ponto do jogador não se mexe na tela (o mapa é que anda)", before.distance_to(mini.size / 2.0) < 1.0)

	_check("sem faixa: sem destino no minimapa", not mini.get_target_info()["visible"])
	guide.show_route(player, portal)
	mini.refresh()
	var target: Dictionary = mini.get_target_info()
	_check("com faixa: destino = a porta", target["visible"] and target["pos"].distance_to(Vector2(portal.global_position.x, portal.global_position.z)) < 0.1)
	guide.clear_route()
	mini.refresh()
	_check("faixa apagada: destino some", not mini.get_target_info()["visible"])

	var config := root.get_node("AppConfig")
	config.set_show_map(false)
	_check("opção desligada: minimapa escondido", not mini.visible)
	config.set_show_map(true)
	_check("ligada: volta", mini.visible)
	player.teleport_to(Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 8)))


func _check_world_map(city: Node) -> void:
	var player = city.get_node("Player")
	var world_map = player.get_world_map()
	var search = player.get_game_search()
	var menu = player.get_pause_menu()
	_check("mapa grande fechado no começo", not world_map.is_open())
	await _press("open_map")
	_check("M abriu o mapa e pausou", world_map.is_open() and paused)
	var legend: Node = world_map.find_child("MapLegend", true, false)
	_check("mapa grande tem legenda visível", legend != null and legend.is_visible_in_tree())
	if legend != null:
		var labels: Array[String] = []
		var kinds: Array[String] = []
		var tower_icon: Control
		var icons: int = 0
		for item: Node in legend.get_children():
			for child: Node in item.get_children():
				if child is Label:
					labels.append(child.text)
				elif child is Control and child.draw.get_connections().size() == 1:
					icons += 1
					var callback: Callable = child.draw.get_connections()[0]["callable"]
					if callback.get_method() == &"draw_symbol":
						kinds.append(callback.get_bound_arguments()[1])
						if callback.get_bound_arguments()[1] == "marco":
							tower_icon = child
		_check("legenda explica os oito símbolos", labels == ["você", "casa", "metrô", "torre", "trilha",
				"castelo", "jogo pronto", "para instalar"] and icons == 8)
		_check("legenda usa o desenho de símbolos da planta",
			kinds == ["player", "home", "metro", "marco", "trilha", "castelo", "casa_acesa", "casa_apagada"])
		var view: Control = world_map.get_view()
		var landmarks: Array = get_first_node_in_group("world_map").get_map_data()["landmarks"]
		var towers: Array = landmarks.filter(func(mark: Dictionary) -> bool: return mark["kind"] == "marco")
		_check("torre na legenda tem a cor do marco da planta", tower_icon != null
			and not towers.is_empty() and tower_icon.self_modulate.is_equal_approx(towers[0]["color"]))
		# Dados que chegam depois também precisam atualizar os ícones.
		if tower_icon != null and not towers.is_empty():
			tower_icon.self_modulate = Color.TRANSPARENT
			view.refresh()
			_check("atualizar os dados restaura a cor da torre na legenda",
				tower_icon.self_modulate.is_equal_approx(towers[0]["color"]))
		_check_legend_of_place(legend, view)
		_check("legenda cabe no painel e fica fora da planta",
			legend.size.x >= legend.get_combined_minimum_size().x
			and legend.get_global_rect().position.y >= view.get_global_rect().end.y)
	_check("com o mapa aberto, a busca não abre", not search.can_open())
	_check("com o mapa aberto, o menu não abre", not menu.can_open())
	await _press("open_map")
	_check("M fechou e despausou", not world_map.is_open() and not paused)
	await _press("open_map")
	await _press("release_mouse")
	_check("Esc fechou o mapa sem abrir o menu", not world_map.is_open() and not menu.is_open() and not paused)
	search.open()
	_check("com a busca aberta, o mapa não abre", not world_map.can_open())
	search.close()
	await process_frame


## Os símbolos da vila (26.9) só aparecem na legenda quando há um bairro fora da grade.
func _check_legend_of_place(legend: Node, view: Control) -> void:
	var shown := func() -> int:
		return legend.get_children().filter(func(item: Control) -> bool: return item.visible).size()
	_check("com a vila, os oito aparecem", shown.call() == 8)
	var areas: Array = get_first_node_in_group("world_map").get_map_data()["areas"]
	var places: Array = areas.map(func(area: Dictionary) -> Dictionary: return area["place"])
	for area: Dictionary in areas:
		area["place"] = {}
	view._data["areas"] = areas
	view.refreshed.emit()
	_check("sem a vila, só os cinco de sempre", shown.call() == 5)
	for i: int in areas.size():
		areas[i]["place"] = places[i]
	view.refreshed.emit()


## Com o mapa grande aberto, todos os quarteirões cabem na área do controle.
func _check_fits(city: Node) -> void:
	var player = city.get_node("Player")
	var world_map = player.get_world_map()
	world_map.open()
	await process_frame
	await process_frame
	var view = world_map.get_view()
	var data: Dictionary = get_first_node_in_group("world_map").get_map_data()
	var outside := 0
	var blocks := 0
	for area: Dictionary in data["areas"]:
		for rect: Rect2 in area["rects"]:
			blocks += 1
			var corner_a: Vector2 = view.to_pixel(rect.position)
			var corner_b: Vector2 = view.to_pixel(rect.end)
			if corner_a.x < 0.0 or corner_a.y < 0.0 or corner_b.x > view.size.x or corner_b.y > view.size.y:
				outside += 1
	print("   mapa grande de %d x %d px, %d quarteirões, escala %.2f px/m" % [view.size.x, view.size.y, blocks, view.get_scale_pixels()])
	_check("todos os quarteirões cabem no mapa grande (fora: %d)" % outside, outside == 0 and view.size.x > 100.0)
	_check("o jogador aparece dentro do mapa grande", Rect2(Vector2.ZERO, view.size).has_point(view.get_player_pixel()))
	world_map.close()
	await process_frame


## Os amigos nos dois mapas (27.10): a foto no lugar, que anda junto; muitos juntos viram um
## grupo com "+N"; sem foto, a inicial.
func _check_friends(city: Node) -> void:
	print("\n== os amigos nos mapas ==")
	var player = city.get_node("Player")
	var mini = player.get_hud().get_minimap()
	var world_map = player.get_world_map()
	player.teleport_to(Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 8)))
	mini.refresh()
	_check("sem amigos, nenhum rosto", mini.get_friend_pins().is_empty())

	await Pins.set_friends(self, [Pins.friend(1)])
	mini.refresh()
	var pins: Array = mini.get_friend_pins()
	var spot: Vector3 = get_first_node_in_group("friend_crowd").where_is(Pins.id(1))
	_check("um amigo, um rosto onde ele está", pins.size() == 1
			and pins[0]["at"].distance_to(mini.to_pixel(Vector2(spot.x, spot.z))) < 0.5)
	_check("sem foto própria: vai a inicial", pins.size() == 1 and pins[0]["friends"][0]["photo"] == null)
	var from: Vector2 = pins[0]["at"]
	await Pins.until_he_moves(self, Pins.id(1))
	await create_timer(0.5).timeout  # o mapa se refaz sozinho
	_check("o rosto segue quem anda", mini.get_friend_pins()[0]["at"].distance_to(from) > 1.0)

	var gang: Array = []
	for i: int in 17:
		gang.append(Pins.friend(i))
	await Pins.set_friends(self, gang)
	mini.refresh()
	world_map.open()
	await process_frame
	await process_frame
	var view = world_map.get_view()
	view.refresh()
	_check("o rosto do minimapa é menor (%d e %d px)" % [mini.get_face_size(), view.get_face_size()],
			mini.get_face_size() < view.get_face_size())
	for map_view: Control in [view, mini]:
		var total := 0
		var apart := true
		var list: Array = map_view.get_friend_pins()
		for i: int in list.size():
			total += list[i]["friends"].size()
			for j: int in i:
				apart = apart and list[i]["at"].distance_to(list[j]["at"]) >= map_view.get_face_size()
		var seen: int = get_nodes_in_group("world_map")[0].get_map_friends().filter(func(entry: Dictionary) -> bool:
				return Rect2(Vector2.ZERO, map_view.size).has_point(map_view.to_pixel(entry["pos"]))).size()
		_check("17 juntos: %d grupos, %d de %d contados, nenhum rosto de um grupo em cima de outro" % [list.size(), total, seen],
				total == seen and total >= 6 and list.size() < total and apart)
	world_map.close()
	await process_frame
	await Pins.set_friends(self, [])


func _press(action: String) -> void:
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
		await process_frame


func _new_city() -> Node:
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = false
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	await create_timer(1.0).timeout
	return city


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
