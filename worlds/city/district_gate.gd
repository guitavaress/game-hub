class_name DistrictGate
extends Node3D
## Pórtico de entrada de um bairro: dois pilares de metal nas calçadas e uma
## viga a 6 m de altura por cima da rua, com o nome do bairro (dos dois lados)
## e um filete luminoso embaixo. Fase 28.7: o filete, o letreiro e a luz sob a
## viga passam a ter luz quente (sem sombra, e sem luz extra na qualidade Leve),
## para conversar com o centro visto pelos arcos.
##
## Quem passa por baixo anda no eixo Z local; os pilares ficam em X = ±vão.
## Acende à noite como o resto da cidade (grupo "city_night").

const HEIGHT: float = 6.0
const PILLAR_SIZE: Vector3 = Vector3(0.4, HEIGHT, 0.4)
const BEAM_HEIGHT: float = 1.1
const BEAM_DEPTH: float = 0.4
const TEXT_HEIGHT: float = 0.9
const FONT_SIZE: int = 128
const METAL_COLOR: Color = Color("1A1D22")
const WARM_STRIP_COLOR: Color = Color(1.0, 0.72, 0.38)
const WARM_TEXT_COLOR: Color = Color(1.0, 0.88, 0.68)
const LIGHT_COLOR: Color = Color(1.0, 0.7, 0.38)
const LIGHT_ENERGY: float = 2.6
const LIGHT_RANGE: float = 10.0
const LIGHT_FADE_BEGIN: float = 70.0
const LIGHT_FADE_LENGTH: float = 20.0

var _labels: Array[Label3D] = []
var _strip_material: StandardMaterial3D
var _light: OmniLight3D
var _night: float = 0.0


## "half_span": metade do vão entre os pilares (m), do meio da rua até cada pilar.
func setup(text: String, _neon: Color, half_span: float) -> void:
	add_to_group("city_night")
	var metal := StandardMaterial3D.new()
	metal.albedo_color = METAL_COLOR
	metal.metallic = 0.8
	metal.roughness = 0.35

	for side in [-1.0, 1.0]:
		var pillar := CSGBox3D.new()
		pillar.size = PILLAR_SIZE
		pillar.position = Vector3(side * half_span, HEIGHT / 2.0, 0.0)
		pillar.material = metal
		pillar.use_collision = true
		add_child(pillar)

	var beam_width := half_span * 2.0 + PILLAR_SIZE.x
	var beam := MeshInstance3D.new()
	var beam_mesh := BoxMesh.new()
	beam_mesh.size = Vector3(beam_width, BEAM_HEIGHT, BEAM_DEPTH)
	beam.mesh = beam_mesh
	beam.material_override = metal
	beam.position = Vector3(0.0, HEIGHT - BEAM_HEIGHT / 2.0, 0.0)
	add_child(beam)

	# Filete de luz quente embaixo da viga.
	var strip := MeshInstance3D.new()
	var strip_mesh := BoxMesh.new()
	strip_mesh.size = Vector3(beam_width - 0.2, 0.06, BEAM_DEPTH + 0.04)
	strip.mesh = strip_mesh
	_strip_material = StandardMaterial3D.new()
	_strip_material.albedo_color = WARM_STRIP_COLOR
	_strip_material.emission_enabled = true
	_strip_material.emission = WARM_STRIP_COLOR
	strip.material_override = _strip_material
	strip.position = Vector3(0.0, HEIGHT - BEAM_HEIGHT - 0.03, 0.0)
	add_child(strip)

	# Luz quente sob a viga à noite (Alta e Média; na Leve fica só o brilho do material).
	_light = OmniLight3D.new()
	_light.name = "GateLight"
	_light.light_color = LIGHT_COLOR
	_light.omni_range = LIGHT_RANGE
	_light.omni_attenuation = 1.2
	_light.shadow_enabled = false
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = LIGHT_FADE_BEGIN
	_light.distance_fade_length = LIGHT_FADE_LENGTH
	_light.light_cull_mask &= ~Home.INTERIOR_LAYER_MASK
	_light.position = Vector3(0.0, HEIGHT - BEAM_HEIGHT - 0.25, 0.0)
	add_child(_light)
	AppConfig.settings_changed.connect(_on_settings_changed)

	# O nome, dos dois lados da viga (cabe na viga, diminuindo se precisar).
	var pixel_size := TEXT_HEIGHT / FONT_SIZE
	var text_width := HubFonts.SIGN.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x * pixel_size
	if text_width > beam_width - 1.0:
		pixel_size *= (beam_width - 1.0) / text_width
	for side in [1.0, -1.0]:
		var label := Label3D.new()
		label.text = text
		label.font = HubFonts.SIGN
		label.font_size = FONT_SIZE
		label.pixel_size = pixel_size
		label.outline_size = 0
		label.double_sided = false
		label.position = Vector3(0.0, HEIGHT - BEAM_HEIGHT / 2.0, side * (BEAM_DEPTH / 2.0 + 0.02))
		label.rotation.y = 0.0 if side > 0.0 else PI
		add_child(label)
		_labels.append(label)
	set_night(0.0)


func get_text() -> String:
	return _labels[0].text if not _labels.is_empty() else ""


## 0 = dia, 1 = noite (mesma regra de emissão da cidade).
func set_night(night: float) -> void:
	_night = clampf(night, 0.0, 1.0)
	if _strip_material == null:
		return
	_strip_material.emission_energy_multiplier = CityDecor.neon_energy(_night)
	var glow := lerpf(1.0, 1.6, _night)
	for label in _labels:
		label.modulate = Color(WARM_TEXT_COLOR.r * glow, WARM_TEXT_COLOR.g * glow, WARM_TEXT_COLOR.b * glow)
	_apply_light()


func _on_settings_changed(section: String, key: String) -> void:
	if section == "video" and key == "quality":
		_apply_light()


func _apply_light() -> void:
	if _light == null:
		return
	var on_quality := AppConfig.get_quality() != "leve"
	var energy := LIGHT_ENERGY * smoothstep(0.2, 0.85, _night)
	_light.shadow_enabled = false
	_light.light_energy = energy
	_light.visible = on_quality and energy > 0.01
