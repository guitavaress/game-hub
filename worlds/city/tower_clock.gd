class_name TowerClock
extends Node3D
## O RELÓGIO DA TORRE (Fase 28.6): os quatro mostradores da torre do relógio, um em cada face,
## acompanhando a hora da cidade (DayNight) e acesos à noite. Substitui a antiga coluna da praça.
##
## A hora cheia (sinal hour_struck, pronto para a badalada da 28.12):
##   - dispara UMA vez quando o relógio da cidade cruza uma hora cheia sozinho (no Relógio ou no
##     Ciclo, com o hub acordado e sem menu/mapa pausando a árvore);
##   - abrir a cidade, mudar a hora no menu, apertar F8, acordar o hub, pausar no menu/mapa e
##     chamar set_hour() não disparam nada.
##
## Uso:
##   var clock := TowerClock.new()
##   clock.name = "TowerClock"
##   clock.position = Vector3(0.0, HomeTower.CLOCK_HEIGHT, 0.0)
##   clock.setup(HomeTower.CORE_SIZE / 2.0, day_night, trim_material)
##   add_child(clock)

## Disparado uma vez quando o tempo da cidade passa sozinho por uma hora cheia (0 a 23).
signal hour_struck(hour: int)

## Medidas do mostrador (m).
const DIAL_RADIUS: float = 1.68
const RIM_INNER: float = 1.66
const RIM_OUTER: float = 2.04
const IRON_RIM_INNER: float = 1.58
const CHAPTER_RING_INNER: float = 1.44
const CHAPTER_RING_OUTER: float = 1.475
## Maior salto de hora (em horas da cidade) que ainda conta como passagem natural do tempo.
## Cobre atrasos de quadro no Ciclo e no Relógio, e descarta pulos grandes ou volta no relógio.
const MAX_NATURAL_STEP: float = 0.5
## Cor e brilho do mostrador: creme quente de dia, iluminado por dentro à noite sem estourar os ponteiros.
const DIAL_ALBEDO: Color = Color(0.95, 0.90, 0.78)
const DIAL_EMISSION: Color = Color(0.68, 0.52, 0.28)
const DIAL_DAY_GLOW: float = 0.14
const DIAL_NIGHT_GLOW: float = 1.12
const BELL_SOUND: AudioStream = preload("res://assets/generated/tower_bell.wav")
## Badalada da hora cheia no alto da torre, no canal "Ambiente".
const BELL_VOLUME_DB: float = -10.0
const BELL_UNIT_SIZE: float = 20.0
const BELL_MAX_DISTANCE: float = 90.0

## O relógio da cidade (quem manda na hora). Sem ele, fica na última hora posta por set_hour().
var day_night: DayNight

var _face_offset: float = 3.0
var _trim_material: Material
var _dial_material: StandardMaterial3D
var _hour_pivots: Array[Node3D] = []
var _minute_pivots: Array[Node3D] = []
var _hour: float = 0.0
var _last_hour: float = 0.0
var _last_whole: int = -1
var _has_hour: bool = false
var _night: float = 0.0
var _built: bool = false
var _bell_sound: AudioStreamPlayer3D
var _bell_rings: int = 0


## Prepara o relógio antes (ou depois) de entrar na cena.
func setup(face_offset: float, city_clock: DayNight = null, trim: Material = null) -> void:
	_face_offset = face_offset
	_trim_material = trim
	if city_clock != null:
		bind_day_night(city_clock)


func _ready() -> void:
	set_process(false)
	if not _built:
		_build_dials()
	_build_bell()
	if not hour_struck.is_connected(_on_hour_struck):
		hour_struck.connect(_on_hour_struck)
	if day_night != null:
		bind_day_night(day_night)
	else:
		_apply_hands(_hour)
	set_night(_night)


func _exit_tree() -> void:
	_unbind_day_night()
	if _bell_sound != null:
		_bell_sound.stop()
	set_process(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and HubWindow.is_sleeping:
		if _bell_sound != null and _bell_sound.playing:
			_bell_sound.stop()
		set_process(false)


func _process(_delta: float) -> void:
	if _bell_sound == null or not _bell_sound.playing:
		set_process(false)
		return
	if HubWindow.is_sleeping:
		_bell_sound.stop()
		set_process(false)


## Liga o relógio ao DayNight da cidade (sem disparar hora cheia na abertura).
func bind_day_night(city_clock: DayNight) -> void:
	if day_night == city_clock and day_night != null and day_night.hour_applied.is_connected(_on_hour_applied):
		return
	_unbind_day_night()
	day_night = city_clock
	if day_night == null:
		return
	day_night.hour_applied.connect(_on_hour_applied)
	set_hour(day_night.current_hour())


func _unbind_day_night() -> void:
	if day_night != null and is_instance_valid(day_night) and day_night.hour_applied.is_connected(_on_hour_applied):
		day_night.hour_applied.disconnect(_on_hour_applied)


## Põe os ponteiros numa hora (0.0 a 24.0), sem disparar hora cheia (abertura e testes).
func set_hour(hour: float) -> void:
	_hour = fposmod(hour, 24.0)
	_last_hour = _hour
	_last_whole = floori(_hour)
	_has_hour = true
	_apply_hands(_hour)


func get_hour() -> float:
	return _hour


## Ângulo dos ponteiros em graus, de 0 (para cima) a 360, no sentido horário.
func get_hour_angle() -> float:
	return fposmod(_hour, 12.0) / 12.0 * 360.0


func get_minute_angle() -> float:
	return fposmod(_hour, 1.0) * 360.0


func get_dial_count() -> int:
	return _hour_pivots.size()


func get_dial_glow() -> float:
	return _dial_material.emission_energy_multiplier if _dial_material != null else 0.0


func get_bell_sound() -> AudioStreamPlayer3D:
	return _bell_sound


## Quantas badaladas o sino efetivamente tocou desde que o relógio entrou na cena.
func get_bell_ring_count() -> int:
	return _bell_rings


func _build_bell() -> void:
	if _bell_sound != null:
		return
	_bell_sound = AudioStreamPlayer3D.new()
	_bell_sound.name = "BellSound"
	_bell_sound.stream = BELL_SOUND
	_bell_sound.bus = &"Ambiente"
	_bell_sound.volume_db = BELL_VOLUME_DB
	_bell_sound.unit_size = BELL_UNIT_SIZE
	_bell_sound.max_distance = BELL_MAX_DISTANCE
	_bell_sound.pitch_scale = 1.0
	_bell_sound.finished.connect(func() -> void: set_process(false))
	add_child(_bell_sound)


func _on_hour_struck(_struck_hour: int) -> void:
	if _bell_sound == null or HubWindow.is_sleeping or not is_inside_tree() or get_tree().paused:
		return
	_bell_rings += 1
	_bell_sound.pitch_scale = 1.0
	_bell_sound.play()
	set_process(true)


## 0 = dia, 1 = noite: o mostrador acende de dentro para fora ao escurecer.
func set_night(night: float) -> void:
	_night = clampf(night, 0.0, 1.0)
	if _dial_material != null:
		var on := smoothstep(0.2, 0.85, _night)
		_dial_material.emission_energy_multiplier = lerpf(DIAL_DAY_GLOW, DIAL_NIGHT_GLOW, on)


func _on_hour_applied() -> void:
	if day_night == null:
		return
	var now := fposmod(day_night.current_hour(), 24.0)
	var natural := day_night.is_natural_tick() and not HubWindow.is_sleeping \
			and is_inside_tree() and not get_tree().paused
	var struck := -1
	if _has_hour and natural:
		var forward := fposmod(now - _last_hour, 24.0)
		var whole := floori(now)
		if whole != _last_whole and forward > 0.0 and forward <= MAX_NATURAL_STEP:
			struck = whole
	_hour = now
	_last_hour = now
	_last_whole = floori(now)
	_has_hour = true
	_apply_hands(_hour)
	if struck >= 0:
		hour_struck.emit(struck)


func _apply_hands(hour: float) -> void:
	var hour_angle := fposmod(hour, 12.0) / 12.0 * TAU
	var minute_angle := fposmod(hour, 1.0) * TAU
	# Visto de fora (+Z do mostrador), o sentido horário gira em torno de -Z.
	for pivot in _hour_pivots:
		pivot.rotation.z = -hour_angle
	for pivot in _minute_pivots:
		pivot.rotation.z = -minute_angle


# --- Montagem dos 4 mostradores -----------------------------------------------

func _build_dials() -> void:
	_built = true
	_dial_material = StandardMaterial3D.new()
	_dial_material.albedo_color = DIAL_ALBEDO
	_dial_material.roughness = 0.65
	_dial_material.emission_enabled = true
	_dial_material.emission = DIAL_EMISSION
	_dial_material.emission_energy_multiplier = DIAL_DAY_GLOW
	var trim: Material = _trim_material if _trim_material != null else _default_trim()
	var iron := VillageKit.iron_material()

	# Malhas compartilhadas entre os quatro lados: poucos desenhos por quadro.
	var disk_mesh := CylinderMesh.new()
	disk_mesh.top_radius = DIAL_RADIUS
	disk_mesh.bottom_radius = DIAL_RADIUS
	disk_mesh.height = 0.08
	disk_mesh.radial_segments = 32
	disk_mesh.rings = 1

	var rim_mesh := TorusMesh.new()
	rim_mesh.inner_radius = RIM_INNER
	rim_mesh.outer_radius = RIM_OUTER
	rim_mesh.rings = 28
	rim_mesh.ring_segments = 10

	var details_mesh := _build_face_details_mesh()
	var hour_hand_mesh := _build_hand_mesh(0.92, 0.15, 0.24, 0.05)
	var minute_hand_mesh := _build_hand_mesh(1.36, 0.095, 0.28, 0.045)

	# Os quatro fundos, quatro aros e quatro marcações fixas vão em 3 malhas só (Fase 28.14);
	# os pivôs dos ponteiros continuam em Dial0..3/HourHand e MinuteHand.
	var faces_tool := SurfaceTool.new()
	var rims_tool := SurfaceTool.new()
	var marks_tool := SurfaceTool.new()
	var z := _face_offset + 0.06
	for i: int in 4:
		var face := Node3D.new()
		face.name = "Dial%d" % i
		face.rotation.y = i * PI / 2.0
		add_child(face)
		var rot_y := Basis(Vector3.UP, i * PI / 2.0)
		faces_tool.append_from(disk_mesh, 0, Transform3D(rot_y * Basis(Vector3.RIGHT, PI / 2.0), rot_y * Vector3(0.0, 0.0, z)))
		rims_tool.append_from(rim_mesh, 0, Transform3D(rot_y * Basis(Vector3.RIGHT, PI / 2.0), rot_y * Vector3(0.0, 0.0, z + 0.02)))
		marks_tool.append_from(details_mesh, 0, Transform3D(rot_y, rot_y * Vector3(0.0, 0.0, z + 0.05)))
		_hour_pivots.append(_add_hand_pivot(face, "HourHand", hour_hand_mesh, iron, z + 0.09))
		_minute_pivots.append(_add_hand_pivot(face, "MinuteHand", minute_hand_mesh, iron, z + 0.14))

	var all_faces := MeshInstance3D.new()
	all_faces.name = "Faces"
	all_faces.mesh = faces_tool.commit()
	all_faces.material_override = _dial_material
	all_faces.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(all_faces)

	var all_rims := MeshInstance3D.new()
	all_rims.name = "Rims"
	all_rims.mesh = rims_tool.commit()
	all_rims.material_override = trim
	all_rims.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(all_rims)

	var all_marks := MeshInstance3D.new()
	all_marks.name = "Marks"
	all_marks.mesh = marks_tool.commit()
	all_marks.material_override = iron
	all_marks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(all_marks)


func _add_hand_pivot(face: Node3D, hand_name: String, mesh: Mesh, material: Material, z: float) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = hand_name
	pivot.position = Vector3(0.0, 0.0, z)
	face.add_child(pivot)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(instance)
	return pivot


## Aro de ferro, círculo das horas, os 12 traços e o miolo central numa malha só.
func _build_face_details_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	var outer_ring := TorusMesh.new()
	outer_ring.inner_radius = IRON_RIM_INNER
	outer_ring.outer_radius = DIAL_RADIUS
	outer_ring.rings = 28
	outer_ring.ring_segments = 8
	tool.append_from(outer_ring, 0, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3.ZERO))

	var inner_ring := TorusMesh.new()
	inner_ring.inner_radius = CHAPTER_RING_INNER
	inner_ring.outer_radius = CHAPTER_RING_OUTER
	inner_ring.rings = 28
	inner_ring.ring_segments = 6
	tool.append_from(inner_ring, 0, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3.ZERO))

	var cap := CylinderMesh.new()
	cap.top_radius = 0.13
	cap.bottom_radius = 0.16
	cap.height = 0.14
	cap.radial_segments = 16
	cap.rings = 1
	tool.append_from(cap, 0, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0.0, 0.0, 0.07)))

	for mark: int in 12:
		var cardinal := mark % 3 == 0
		var length := 0.44 if mark == 0 else (0.38 if cardinal else 0.25)
		var width := 0.11 if cardinal else 0.07
		var angle := mark * TAU / 12.0
		var box := BoxMesh.new()
		box.size = Vector3(width, length, 0.035)
		var radial := DIAL_RADIUS - 0.15 - length / 2.0
		var place := Transform3D(Basis(Vector3.BACK, -angle), Vector3(sin(angle) * radial, cos(angle) * radial, 0.01))
		tool.append_from(box, 0, place)
	return tool.commit()


## Ponteiro de ferro com ponta afunilada e contrapeso atrás do eixo, apontando para +Y.
func _build_hand_mesh(length: float, width: float, tail: float, depth: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	var shaft_len := length * 0.78
	var tip_len := length - shaft_len
	var shaft := BoxMesh.new()
	shaft.size = Vector3(width, shaft_len + tail, depth)
	tool.append_from(shaft, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, (shaft_len - tail) / 2.0, 0.0)))
	var tip := PrismMesh.new()
	tip.size = Vector3(width * 1.15, tip_len, depth)
	tool.append_from(tip, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, shaft_len + tip_len / 2.0, 0.0)))
	return tool.commit()


static func _default_trim() -> StandardMaterial3D:
	var material := CityDecor.pbr_material("Concrete048", 1.8, Color(0.86, 0.78, 0.66)).duplicate() as StandardMaterial3D
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3.ONE / 1.8
	return material
