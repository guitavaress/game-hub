extends SceneTree
## Teste dos perfis de bairro (Fase 7.1).
##
## Compara os perfis (profiles/) e o GameCategories com o "retrato" do
## comportamento de antes da Fase 7 (tests/fixtures/profiles_atuais.json,
## gravado por tools/retrato_perfis.gd). Tudo tem de continuar igual: mesma
## ordem dos bairros, mesmos nomes, cores, néons e tags.

const PORTRAIT: String = "res://tests/fixtures/profiles_atuais.json"
const DISTRICTS_FOLDER: String = "res://profiles/districts"

var failures := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var portrait: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PORTRAIT))
	var old_categories: Array = portrait["categorias"]
	var old_ids: Array[String] = []
	for category: Dictionary in old_categories:
		old_ids.append(category["id"])
	var profiles: GDScript = load("res://profiles/profiles.gd")
	var categories := root.get_node("GameCategories")

	print("== o mundo e os perfis ==")
	var world = profiles.world()
	_check("o mundo carrega, com 10 bairros", world != null and world.districts.size() == 10)
	_check("nenhum item vazio na lista do mundo", not world.districts.has(null))
	_check("mesma ordem de antes %s" % str(profiles.district_ids()), profiles.district_ids() == old_ids)
	var on_disk := Array(DirAccess.get_files_at(DISTRICTS_FOLDER)).filter(func(f: String) -> bool: return f.ends_with(".tres"))
	_check("todo .tres de profiles/districts está na lista do mundo (%d arquivos)" % on_disk.size(),
			on_disk.size() == world.districts.size())

	print("== cada bairro igual ao retrato ==")
	for old: Dictionary in old_categories:
		var id: String = old["id"]
		var profile = profiles.district(id)
		if profile == null:
			_check("perfil \"%s\" existe" % id, false)
			continue
		var same: bool = profile.display_name == old["nome"] \
				and profile.color.to_html(true) == old["cor"]["html"] \
				and profile.neon_color().to_html(true) == old["neon"]["html"] \
				and Array(profile.tags) == _ints(old["tags"])
		_check("%-14s nome, cor, néon e tags iguais" % id, same)
		_check("%-14s um nome para cada tag" % id,
				profile.tag_names.size() == profile.tags.size() and not profile.tag_names.has("?"))
		_check("%-14s id válido e campos reservados no padrão" % id,
				id == id.to_lower() and not id.contains(" ") and profile.shell == "building"
				and profile.density == 4)
		_check_landmark(profile)

	print("== GameCategories (a API de sempre) ==")
	_check("get_category_ids na ordem de antes", categories.get_category_ids() == old_ids)
	var api_ok := true
	for old: Dictionary in old_categories:
		var id: String = old["id"]
		if not (categories.has_category(id)
				and categories.get_category_name(id) == old["nome"]
				and categories.get_category_color(id).to_html(true) == old["cor"]["html"]
				and categories.get_neon_color(id).to_html(true) == old["neon"]["html"]):
			api_ok = false
			print("   diferente: ", id)
	_check("has_category, nome, cor e néon iguais para os 10", api_ok)
	_check("bairro que não existe: nome = o próprio id, cor cinza",
			not categories.has_category("nao_existe")
			and categories.get_category_name("nao_existe") == "nao_existe"
			and categories.get_category_color("nao_existe") == Color.GRAY)
	_check("OTHER_ID continua \"outros\"", categories.OTHER_ID == "outros" and categories.has_category("outros"))

	var tags_ok := true
	var tag_count := 0
	for old: Dictionary in old_categories:
		for tag in old["tags"]:
			tag_count += 1
			if categories._category_by_tag.get(int(tag), "") != old["id"]:
				tags_ok = false
				print("   tag %d não leva a %s" % [tag, old["id"]])
	_check("cada uma das %d tags leva ao mesmo bairro de antes" % tag_count, tags_ok)

	print("== som ambiente: cada bairro igual ao retrato ==")
	var ambience: GDScript = load("res://components/ambient_emitter/category_ambience.gd")
	for old: Dictionary in old_categories:
		if old["id"] == "outros":
			continue  # ganhou som na Fase 11.9 (conferido abaixo)
		var emitters: Array = ambience.create(old["id"])
		var expected: Array = old["som"]
		var sounds_ok := emitters.size() == expected.size()
		for i in mini(emitters.size(), expected.size()):
			sounds_ok = sounds_ok and _same_sound(emitters[i], expected[i])
		_check("%-14s %d som(ns), na mesma ordem e com os mesmos números" % [old["id"], expected.size()], sounds_ok)
		for emitter in emitters:
			emitter.free()
	_check("bairro que não existe: sem som", ambience.create("nao_existe").is_empty())

	print("== Fase 11.9: fundo do mundo e som de Outros ==")
	var bed = profiles.world().ambience_bed
	_check("o mundo tem ambience_bed (loop, city_bed.wav, ~-22 dB)", bed != null and bed.kind == "loop"
		and bed.files.size() == 1 and bed.files[0].ends_with("city_bed.wav") and absf(bed.volume_db + 22.0) < 0.5)
	var other_sounds: Array = ambience.create("outros")
	_check("\"outros\" tem um emissor de loop", other_sounds.size() == 1 and other_sounds[0].loop_stream != null)
	for emitter in other_sounds:
		emitter.free()

	print("== enfeite: cada bairro igual ao retrato ==")
	var props_class: GDScript = load("res://worlds/city/district_props/district_props.gd")
	var city_building: GDScript = load("res://worlds/city/city_building.gd")
	for old: Dictionary in old_categories:
		var parent := Node3D.new()
		var none := Array([], TYPE_OBJECT, &"Node3D", city_building)
		props_class.decorate(parent, old["id"], Vector2i(3, 4), none)
		var expected: Dictionary = old["enfeite"]
		var made: Node = parent.get_child(0) if parent.get_child_count() > 0 else null
		var props_ok: bool = made != null and made.get_script().resource_path == expected["script"] \
				and String(made.name) == expected["nome_do_no"] and ("cell" in made) == expected["tem_cell"] \
				and ("category_id" not in made or made.category_id == old["id"])
		if Profiles.district(old["id"]).place != null:
			# 26.5: o RPG saiu da grade; os estandartes dele foram para o portão da vila e
			# para o castelo, e nenhum quarteirão os pede mais.
			_check("%-14s sem enfeite de quarteirão" % old["id"], made == null)
			parent.free()
			continue
		_check("%-14s enfeite %s" % [old["id"], str(expected["script"]).get_file()], props_ok)
		parent.free()
	var nobody := Node3D.new()
	props_class.decorate(nobody, "nao_existe", Vector2i.ZERO, Array([], TYPE_OBJECT, &"Node3D", city_building))
	_check("bairro que não existe: sem enfeite", nobody.get_child_count() == 0)
	nobody.free()

	print("== arquitetura: padrão igual ao retrato (517 prédios) ==")
	var variant_class: GDScript = load("res://worlds/city/building_variant.gd")
	var default_ok := true
	var heavy_floors := 0
	var heavy_walls := 0
	var old_buildings: Array = portrait["arquitetura"]["predios"]
	for old: Dictionary in old_buildings:
		var app_id := int(old["app_id"])
		var rng := RandomNumberGenerator.new()
		rng.seed = app_id
		var wall: int = city_building.wall_index(rng, PackedFloat32Array())
		if variant_class.from_app_id(app_id, PackedFloat32Array()).floors != int(old["andares"]) or wall != int(old["parede"]):
			default_ok = false
		# Um perfil só com andares altos e só com a última parede muda o sorteio.
		if variant_class.from_app_id(app_id, PackedFloat32Array([0, 0, 0, 0, 1])).floors == 7:
			heavy_floors += 1
		rng.seed = app_id
		if city_building.wall_index(rng, PackedFloat32Array([0, 0, 1])) == 2:
			heavy_walls += 1
	_check("sem pesos: andares e parede iguais ao retrato (%d prédios)" % old_buildings.size(), default_ok)
	_check("pesos de andares do perfil mudam o resultado (todos com 7)", heavy_floors == old_buildings.size())
	_check("pesos de parede do perfil mudam o resultado (todos com a 3ª)", heavy_walls == old_buildings.size())
	_check("pesos com tamanho errado são ignorados",
			variant_class.from_app_id(2379780, PackedFloat32Array([1])).floors == int(old_buildings[0]["andares"]))
	# Fase 10.5: cada bairro (menos "outros") tem a sua arquitetura nos pesos.
	var bad_weights: Array[String] = []
	for old: Dictionary in old_categories:
		var profile = profiles.district(old["id"])
		if old["id"] == "outros":
			continue
		var floors_ok: bool = profile.floor_weights.size() == 5 and _sum(profile.floor_weights) > 0.0
		var walls_ok: bool = profile.wall_weights.size() == 3 and _sum(profile.wall_weights) > 0.0
		if not floors_ok or not walls_ok:
			bad_weights.append(old["id"])
	_check("9 bairros com pesos de andares (5) e de paredes (3), soma > 0 (errados: %s)" % str(bad_weights),
			bad_weights.is_empty())
	var others = profiles.district("outros")
	_check("\"outros\" continua no padrão (pesos vazios)",
			others.floor_weights.is_empty() and others.wall_weights.is_empty())

	print("== nenhum id de bairro fora dos perfis ==")
	var offenders: Array[String] = []
	for folder in ["res://autoload", "res://components", "res://worlds", "res://ui", "res://player"]:
		_scan_ids(folder, old_ids, offenders)
	for line in offenders:
		print("   ", line)
	_check("nenhum arquivo cita o id de um bairro entre aspas (fora de comentários)", offenders.is_empty())

	print("== config.cfg ==")
	var config_text: String = root.get_node("AppConfig").DEFAULT_CONFIG_TEXT
	var missing := old_ids.filter(func(id: String) -> bool: return id != "outros" and not config_text.contains(id))
	_check("o texto do config.cfg lista todos os bairros (faltando: %s)" % str(missing),
			missing.is_empty() and config_text.contains("outros"))

	_check_biomes()
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


## Procura, nos .gd de uma pasta, linhas de código (não comentários) com "<id>"
## entre aspas. O OTHER_ID do GameCategories é a única exceção.
func _scan_ids(folder: String, ids: Array[String], offenders: Array[String]) -> void:
	for file_name in DirAccess.get_files_at(folder):
		if not file_name.ends_with(".gd"):
			continue
		var number := 0
		for line in FileAccess.get_file_as_string(folder.path_join(file_name)).split("\n"):
			number += 1
			var code := line.strip_edges()
			# Comentário do código (#) ou do modelo do config.cfg (;): não é lógica.
			if code.begins_with("#") or code.begins_with(";") or code.contains("OTHER_ID"):
				continue
			for id in ids:
				if code.contains('"%s"' % id):
					offenders.append("%s/%s:%d cita \"%s\"" % [folder, file_name, number, id])
	for sub in DirAccess.get_directories_at(folder):
		_scan_ids(folder.path_join(sub), ids, offenders)


## O emissor tem os mesmos números do retrato? (floats com folga, por causa do JSON)
func _same_sound(emitter: AmbientEmitter, old: Dictionary) -> bool:
	var files: Array = []
	if emitter.loop_stream != null:
		files.append(emitter.loop_stream.resource_path)
	for stream in emitter.one_shots:
		files.append(stream.resource_path)
	var interval: Array = old["intervalo"]
	var pitch: Array = old["tom"]
	return ("loop" if emitter.loop_stream != null else "avulsos") == old["tipo"] \
			and files == old["arquivos"] \
			and is_equal_approx(emitter.volume_db, old["volume_db"]) \
			and is_equal_approx(emitter.max_distance, old["distancia_max"]) \
			and is_equal_approx(emitter.unit_size, old["unit_size"]) \
			and is_equal_approx(emitter.interval.x, interval[0]) and is_equal_approx(emitter.interval.y, interval[1]) \
			and is_equal_approx(emitter.pitch_range.x, pitch[0]) and is_equal_approx(emitter.pitch_range.y, pitch[1])


## O JSON devolve números como decimais (701.0); a comparação é com inteiros.
func _ints(values: Array) -> Array:
	return values.map(func(v) -> int: return int(v))


func _sum(values: PackedFloat32Array) -> float:
	var total := 0.0
	for value in values:
		total += value
	return total


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1


## Fase 11.6: o marco do bairro, se houver, é um script que carrega e é um DistrictLandmark.
func _check_landmark(profile) -> void:
	_check("%-14s marco: só a Simulação não tem" % profile.id,
			profile.landmark_script.is_empty() == (profile.id == "simulacao"))
	if profile.landmark_script.is_empty():
		return
	var script := load(profile.landmark_script) as GDScript
	_check("%-14s o marco carrega e é um DistrictLandmark" % profile.id,
			script != null and script.get_base_script() != null
			and script.get_base_script().get_global_name() == "DistrictLandmark")


func _check_biomes() -> void:
	var ids: Array[String] = []
	for file in DirAccess.get_files_at("res://profiles/biomes"):
		if not file.ends_with(".tres"):
			continue
		var biome := load("res://profiles/biomes/" + file) as BiomeSpec
		_check("bioma carrega: " + file, biome != null)
		if biome == null:
			continue
		var regex := RegEx.create_from_string("^[a-z][a-z0-9_]*$")
		_check("id válido e único: " + biome.id, regex.search(biome.id) != null and not ids.has(biome.id))
		ids.append(biome.id)
		_check("chão válido", biome.ground_meters > 0 and biome.ground_normal_strength >= 0)
		_check("casca válida", biome.shell in ["", "building", "arch"])
		# O terreno de fundo é só da montanha (19.7: a floresta não tem).
		_check("terreno configurado na montanha", biome.id != "montanha" or biome.backdrop != null)
		var folders: Array[String] = [biome.ground_folder, biome.path_folder]
		if biome.backdrop != null:
			folders.append_array([biome.backdrop.snow_folder, biome.backdrop.rock_folder])
		for spec in biome.scatter:
			if spec != null and not spec.material_folder.is_empty():
				folders.append(spec.material_folder)
		for folder in folders:
			for suffix in ["Color", "NormalGL", "Roughness"]:
				_check("textura: %s %s" % [folder, suffix], ResourceLoader.exists("res://assets/ambientcg/%s/%s_1K-JPG_%s.jpg" % [folder, folder, suffix]))
		for scatter in biome.scatter:
			_check("scatter válido", scatter != null)
			if scatter == null:
				continue
			var source := load(scatter.source)
			# 19.3: "tree" é um modelo do Blender, com o atlas de longe ao lado (TreeModel.impostor_path).
			_check("tipo de asset", (scatter.kind == "impostor" and source is Texture2D) or (scatter.kind == "mesh" and source is PackedScene)
					or (scatter.kind == "tree" and source is PackedScene
						and ResourceLoader.exists(TreeModel.impostor_path(scatter.source))))
			_check("intervalos do scatter", scatter.height_range.x > 0 and scatter.height_range.y >= scatter.height_range.x and scatter.density >= 0 and scatter.walkable_clearance >= 0 and scatter.collision_radius >= 0)
		if biome.ambience_bed != null:
			for sound in biome.ambience_bed.files:
				_check("som carrega", load(sound) is AudioStream)
	_check("existe bioma", not ids.is_empty())
	var offenders: Array[String] = []
	_scan_ids("res://worlds", ids, offenders)
	_check("mundos não fixam ids de bioma", offenders.is_empty())
	# Desde a 15.6, o RPG tem bioma (a montanha, com neve e passos na neve); desde a
	# 26.5 ele mora na vila, com casas, e os arcos saíram;
	# desde a 19.7, a Aventura (a floresta, com grama, passos na grama e folhas na chuva);
	# desde a 19.8, a Sobrevivência (o deserto, com areia, passos da neve e poeira).
	for district in Profiles.districts():
		if district.id == "rpg":
			_check("o RPG usa a montanha", district.biome != null and district.biome.id == "montanha"
					and district.place != null and district.effective_shell() != "arch" and district.footstep() == "snow"
					and district.effective_weather() != null and district.effective_weather().kind == "neve")
		elif district.id == "aventura":
			_check("a Aventura usa a floresta", district.biome != null and district.biome.id == "floresta"
					and district.effective_shell() == district.biome.shell and district.footstep() == "grass"
					and district.effective_weather() != null and district.effective_weather().kind == "folhas")
		elif district.id == "sobrevivencia":
			_check("a Sobrevivência usa o deserto", district.biome != null and district.biome.id == "deserto"
					and district.effective_shell() == district.biome.shell and district.footstep() == "snow"
					and district.effective_weather() != null and district.effective_weather().kind == "poeira")
		else:
			_check("bairro sem bioma: " + district.id, district.biome == null and district.effective_shell() == district.shell and district.effective_weather() == district.weather and district.footstep() == "concrete")
	var sample := DistrictProfile.new()
	sample.weather = WeatherSpec.new()
	sample.biome = BiomeSpec.new()
	_check("campos vazios herdam bairro", sample.effective_shell() == sample.shell and sample.effective_weather() == sample.weather and sample.footstep() == "concrete")
	sample.biome.shell = "arch"
	sample.biome.footstep = "snow"
	sample.biome.weather = WeatherSpec.new()
	_check("bioma tem precedência sem modificar bairro", sample.effective_shell() == "arch" and sample.footstep() == "snow" and sample.effective_weather() == sample.biome.weather and sample.shell == "building" and sample.weather != sample.biome.weather)
