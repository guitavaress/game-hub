class_name CenterFountain
extends Node3D
## A FONTE da praça (Fase 28.5): a pedra é do CenterKit; aqui ficam a água, a luz e o que é
## sólido. O espelho do tanque se mexe a partir de onde o véu da taça cai, e um jato baixo sobe do
## bico: a água toda fica abaixo dos olhos, e o arco da vila se vê por cima.
##
## A beira é de sentar: quem pula nela fica em pé, e quem cai na água rasa sai com outro pulo.

const WATER_SHADER: Shader = preload("res://worlds/city/center/center_water.gdshader")
const FALL_SHADER: Shader = preload("res://worlds/city/center/center_fall.gdshader")
const WATER_SOUND: AudioStream = preload("res://assets/generated/fountain_loop.wav")
## O som da água na boca da fonte: volume (dB), raio de perto e alcance curto na praça (m).
const WATER_VOLUME_DB: float = -6.0
const WATER_UNIT_SIZE: float = 3.0
const WATER_MAX_DISTANCE: float = 18.0
## A beira: a altura de sentar, a largura e em quantas caixas ela se divide (m).
const RIM_HEIGHT: float = 0.45
const RIM_WIDTH: float = 0.54
const RIM_BOXES: int = 24
## O fundo do tanque, o pé da taça e a taça (o raio e até que altura; m).
const TANK_FLOOR: float = 0.07
const FOOT: Vector2 = Vector2(0.72, 0.42)
const BOWL: Vector2 = Vector2(0.98, 1.06)
## O véu: de onde a água sai da taça e onde ela entra no tanque (o raio e a altura; m).
const FALL_FROM: Vector2 = Vector2(0.985, 1.0)
const FALL_TO: Vector2 = Vector2(1.13, 0.34)
## O bico do jato, e quanto ele sobe (m).
const NOZZLE: float = 1.09
const JET_HEIGHT: float = 0.42
## As gotas do jato e os respingos do tanque, em cada qualidade.
const DROPS: Dictionary[String, Vector2i] = {"leve": Vector2i(50, 0), "media": Vector2i(110, 60), "alta": Vector2i(170, 120)}
## A luz quente do meio da praça: a altura, a força e o alcance.
const LIGHT_HEIGHT: float = 1.75
const LIGHT: Vector2 = Vector2(2.4, 10.0)
const WATER_GLOW: float = 1.0
const DROP_COLOR: Color = Color(0.86, 0.94, 1.0, 0.5)

var _waters: Array[ShaderMaterial] = []
var _jet: GPUParticles3D
var _splash: GPUParticles3D
var _water_sound: AudioStreamPlayer3D
var _player: Node3D
var _sound_rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_sound_rng.randomize()
	if not HubWindow.woke_up.is_connected(_sync_sound):
		HubWindow.woke_up.connect(_sync_sound)
	_sync_sound()


func _exit_tree() -> void:
	if HubWindow.woke_up.is_connected(_sync_sound):
		HubWindow.woke_up.disconnect(_sync_sound)
	if _water_sound != null:
		_water_sound.stop()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and HubWindow.is_sleeping:
		if _water_sound != null and _water_sound.playing:
			_water_sound.stop()
	elif what == NOTIFICATION_UNPAUSED:
		_sync_sound()


func _process(_delta: float) -> void:
	_sync_sound()


func setup(part: CenterPart, level: String) -> void:
	setup_structure(part)
	setup_effects(part, level)


## Pedra, colisão e malhas da água (1º passo da fonte na montagem, Fase 28.14).
func setup_structure(part: CenterPart) -> void:
	name = "Fountain"
	part.add(&"fountain", Transform3D.IDENTITY)
	_build_solids(part)
	_add_mirror(CenterKit.FOUNTAIN_WATER[0], FALL_TO.x, 1.0)
	_add_mirror(CenterKit.FOUNTAIN_WATER[1], 0.06, 0.6)
	_add_fall()


## Gotas, luz e som da fonte (2º passo, evitando juntar shaders e áudio no mesmo quadro).
func setup_effects(part: CenterPart, level: String) -> void:
	_jet = _add_drops("Jet", NOZZLE, sqrt(2.0 * 9.8 * JET_HEIGHT), 7.0, Vector2(0.03, 0.0))
	_splash = _add_drops("Splash", FALL_TO.y, 1.1, 38.0, Vector2(FALL_TO.x + 0.05, FALL_TO.x - 0.08))
	set_level(level)
	part.add_light(Vector3.UP * LIGHT_HEIGHT, LIGHT.x, LIGHT.y)
	_build_sound()


func get_water_sound() -> AudioStreamPlayer3D:
	return _water_sound


func _build_sound() -> void:
	if _water_sound != null:
		return
	_water_sound = AudioStreamPlayer3D.new()
	_water_sound.name = "WaterSound"
	_water_sound.stream = AmbientEmitter.looping(WATER_SOUND)
	_water_sound.bus = &"Ambiente"
	_water_sound.volume_db = WATER_VOLUME_DB
	_water_sound.unit_size = WATER_UNIT_SIZE
	_water_sound.max_distance = WATER_MAX_DISTANCE
	_water_sound.position = Vector3.UP * NOZZLE
	add_child(_water_sound)
	_sync_sound()


func _sync_sound() -> void:
	if _water_sound == null or not is_inside_tree():
		return
	var want := not HubWindow.is_sleeping and not _is_indoors()
	if want:
		if not _water_sound.playing and not get_tree().paused:
			var length := _water_sound.stream.get_length() if _water_sound.stream != null else 0.0
			_water_sound.play(_sound_rng.randf() * length)
	elif _water_sound.playing:
		_water_sound.stop()


func _is_indoors() -> bool:
	if not is_inside_tree():
		return false
	if _player == null or not is_instance_valid(_player) or not _player.is_inside_tree():
		_player = get_tree().get_first_node_in_group(&"player") as Node3D
	return _player != null and _player.has_method("is_indoors") and bool(_player.call("is_indoors"))


func set_evening(evening: float) -> void:
	for water: ShaderMaterial in _waters:
		water.set_shader_parameter("glow", WATER_GLOW * evening)


func set_level(level: String) -> void:
	for pair: Array in [[_jet, DROPS[level].x], [_splash, DROPS[level].y]]:
		var drops: GPUParticles3D = pair[0]
		drops.visible = pair[1] > 0
		drops.emitting = pair[1] > 0
		if pair[1] > 0 and drops.amount != pair[1]:
			drops.amount = pair[1]


func _build_solids(part: CenterPart) -> void:
	var middle := CenterKit.FOUNTAIN_RADIUS - RIM_WIDTH / 2.0
	var length := TAU * CenterKit.FOUNTAIN_RADIUS / RIM_BOXES
	for i: int in RIM_BOXES:
		var place := Transform3D(Basis(Vector3.UP, TAU * i / RIM_BOXES), Vector3.ZERO)
		part.add_solid(place * Transform3D(Basis.IDENTITY, Vector3(0.0, RIM_HEIGHT / 2.0, middle)), Vector3(length, RIM_HEIGHT, RIM_WIDTH))
	part.add_round_solid(Vector3.ZERO, CenterKit.FOUNTAIN_RADIUS - 0.1, TANK_FLOOR)
	part.add_round_solid(Vector3.ZERO, FOOT.x, FOOT.y)
	part.add_round_solid(Vector3.UP * FOOT.y, BOWL.x, BOWL.y - FOOT.y)


## Um espelho d'água ("mirror" = o raio e a altura), com as ondas saindo de "fall" m do meio.
func _add_mirror(mirror: Vector2, fall: float, strength: float) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	const SLICES: int = 48
	for i: int in SLICES:
		for angle: float in [-1.0, float(i), float(i + 1)]:
			var spot := Heightfield.direction_of(TAU * angle / SLICES) * mirror.x if angle >= 0.0 else Vector2.ZERO
			tool.add_vertex(Vector3(spot.x, 0.0, spot.y))
	var water := _material(WATER_SHADER)
	water.set_shader_parameter("fall", fall)
	water.set_shader_parameter("strength", strength)
	_add_mesh(tool.commit(), water).position.y = mirror.y


## O véu que cai da taça: uma volta inteira, com a curva de quem cai.
func _add_fall() -> void:
	const SLICES: int = 40
	const STEPS: int = 5
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for step: int in STEPS + 1:
		var down := float(step) / STEPS
		var radius := lerpf(FALL_FROM.x, FALL_TO.x, sqrt(down))
		for slice: int in SLICES + 1:
			var ahead := Heightfield.direction_of(TAU * slice / SLICES)
			tool.set_normal(Vector3(ahead.x, 0.0, ahead.y))
			tool.set_uv(Vector2(float(slice) / SLICES, down))
			tool.add_vertex(Vector3(ahead.x * radius, lerpf(FALL_FROM.y, FALL_TO.y, down), ahead.y * radius))
	for step: int in STEPS:
		for slice: int in SLICES:
			var a := step * (SLICES + 1) + slice
			for index: int in [a, a + 1, a + SLICES + 1, a + 1, a + SLICES + 2, a + SLICES + 1]:
				tool.add_index(index)
	_add_mesh(tool.commit(), _material(FALL_SHADER)).name = "Fall"


func _material(shader: Shader) -> ShaderMaterial:
	var water := ShaderMaterial.new()
	water.shader = shader
	_waters.append(water)
	return water


func _add_mesh(mesh: Mesh, water: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = water
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


## Gotas que sobem de um anel ("ring" = o raio de fora e o de dentro) e caem de volta.
func _add_drops(node_name: String, height: float, speed: float, spread: float, ring: Vector2) -> GPUParticles3D:
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	motion.emission_ring_axis = Vector3.UP
	motion.emission_ring_height = 0.0
	motion.emission_ring_radius = ring.x
	motion.emission_ring_inner_radius = ring.y
	motion.direction = Vector3.UP
	motion.spread = spread
	motion.initial_velocity_min = speed * 0.82
	motion.initial_velocity_max = speed
	motion.scale_min = 0.6
	motion.scale_max = 1.2
	var look := StandardMaterial3D.new()
	look.albedo_color = DROP_COLOR
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.roughness = 0.1
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.billboard_keep_scale = true
	var drop := QuadMesh.new()
	drop.size = Vector2(0.014, 0.05)
	drop.material = look
	var drops := GPUParticles3D.new()
	drops.name = node_name
	drops.process_material = motion
	drops.draw_pass_1 = drop
	drops.lifetime = 2.0 * speed / 9.8
	drops.position.y = height
	drops.visibility_aabb = AABB(Vector3(-1.6, -1.2, -1.6), Vector3(3.2, 2.4, 3.2))
	drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(drops)
	return drops
