extends SceneTree
## Teste dos pórticos e placas de rua (P2.17).

var failures := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	await process_frame
	var cats = root.get_node("GameCategories")

	var districts := {}
	var blocks := 0
	var gates: Array = []
	var signs: Array = []
	for child in city.get_children():
		# Só os bairros da grade: o RPG mora na vila (26.5) e a entrada dele é o portão.
		if child.name.begins_with("Building_"):
			districts[cats.get_category_id(child.game.app_id)] = true
		elif child.name.begins_with("DistrictGate_"):
			gates.append(child)
		elif child.get_script() != null and child.get_script().get_global_name() == "StreetSign":
			signs.append(child)
	for cells: Array in city._district_cells.values():
		blocks += cells.size()
	print("bairros: %d | quarteirões: %d | pórticos: %d | placas: %d" % [
			districts.size(), blocks, gates.size(), signs.size()])
	_check("um pórtico por bairro", gates.size() == districts.size())
	_check("uma placa de rua por quarteirão", signs.size() == blocks)

	var names_ok := true
	for gate in gates:
		var id: String = gate.name.trim_prefix("DistrictGate_")
		if gate.get_text() != cats.get_category_name(id).to_upper():
			names_ok = false
	_check("nome certo em cada pórtico", names_ok)

	_check_gate_spots(city, gates)

	# Nada fora do mapa.
	var half: float = 0.0
	for child in city.get_children():
		if child.name.begins_with("Building_"):
			half = maxf(half, maxf(absf(child.position.x), absf(child.position.z)))
	var inside := true
	for node in gates + signs:
		if maxf(absf(node.position.x), absf(node.position.z)) > half + 30.0:
			inside = false
	_check("tudo dentro da cidade", inside)

	# Acendem à noite em luz quente (Fase 28.7), sem sombra, e sem luz extra na Leve.
	var app := root.get_node("AppConfig")
	var backup := FileAccess.get_file_as_string("user://config.cfg")
	var old_quality: String = app.get_quality()
	app.set_quality("alta")
	city._on_night_changed(1.0)
	var gate0 = gates[0]
	_check("filete do pórtico forte e quente à noite",
			gate0._strip_material.emission_energy_multiplier > 3.0
			and gate0._strip_material.emission.r > gate0._strip_material.emission.g
			and gate0._strip_material.emission.g > gate0._strip_material.emission.b)
	var gate_lights_ok := true
	for g: Node in gates:
		var l: OmniLight3D = g.get_node_or_null("GateLight")
		gate_lights_ok = gate_lights_ok and l != null and l.visible and l.light_energy > 1.0 and not l.shadow_enabled \
				and l.light_color.r > l.light_color.g and l.light_color.g > l.light_color.b
	_check("luz sob o pórtico quente, acesa à noite na Alta e sem sombra", gate_lights_ok)
	app.set_quality("leve")
	_check("na Leve a luz extra do pórtico apaga na hora",
			gates.all(func(g: Node) -> bool: return not (g.get_node("GateLight") as OmniLight3D).visible))
	app.set_quality("alta")
	_check("voltando à Alta a luz do pórtico reacende na hora",
			gates.all(func(g: Node) -> bool: return (g.get_node("GateLight") as OmniLight3D).visible))
	city._on_night_changed(0.0)
	_check("e de dia o filete quase apaga e a luz desliga",
			gate0._strip_material.emission_energy_multiplier < 0.2
			and gates.all(func(g: Node) -> bool: return not (g.get_node("GateLight") as OmniLight3D).visible))
	app.set_quality(old_quality)
	var restore := FileAccess.open("user://config.cfg", FileAccess.WRITE)
	restore.store_string(backup)
	restore.close()

	# Fase 11.6: com 200 jogos (todos os bairros, muitos quarteirões), ainda há um pórtico por bairro.
	city.queue_free()
	await process_frame
	var library_script: GDScript = load("res://tests/fake_library.gd")
	library_script.install(root, 200)
	city = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = false
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	var big_gates := city.get_children().filter(func(child: Node) -> bool: return child.name.begins_with("DistrictGate_"))
	_check("200 jogos: um pórtico por bairro (%d de %d bairros)" % [big_gates.size(), city._district_cells.size()],
			big_gates.size() == city._district_cells.size())
	_check_gate_spots(city, big_gates)

	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


## 28.3: cada pórtico fica no meio de uma rua do primeiro quarteirão do bairro, atravessado
## nela, e na metade dela que olha para o centro: é por ali que se chega.
func _check_gate_spots(city: Node, gates: Array) -> void:
	var off: Array[String] = []
	var spots: Dictionary[Vector3, bool] = {}
	for gate: Node3D in gates:
		spots[gate.position.round()] = true
		var id: String = String(gate.name).trim_prefix("DistrictGate_")
		var cell: Vector2i = city._district_cells[id][0]
		var local := Vector2(gate.position.x, gate.position.z) - Vector2(cell) * CityLayout.BLOCK_PITCH
		var through := gate.global_basis.z  # passa-se por baixo neste eixo
		var is_aside: bool = absi(cell.x) > absi(cell.y)
		var beside := local.y if is_aside else local.x
		var along := local.x if is_aside else local.y
		var inward := -signf(cell.x) if is_aside else -signf(cell.y)
		var turned := absf(through.x) > 0.99 if is_aside else absf(through.z) > 0.99
		if not turned or absf(absf(beside) - CityLayout.BLOCK_PITCH / 2.0) > 0.01 or along * inward <= 0.0:
			off.append("%s (quarteirão %s, a %s dele)" % [id, cell, local.round()])
	_check("%d pórticos na rua por onde se chega do centro %s" % [gates.size(), off], off.is_empty() and not gates.is_empty())
	_check("nenhum em cima do outro", spots.size() == gates.size())


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
