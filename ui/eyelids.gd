class_name Eyelids
extends CanvasLayer
## AS PÁLPEBRAS (Fase 23.12): os olhos de quem dorme, por cima da imagem.
## set_closed(0 a 1) é tudo: 0 = abertos (nada é desenhado), 1 = fechados (tela
## preta). Quem conta o tempo é quem usa (a cama); droop() dá o ritmo do sono.
##
## A camada fica por cima do HUD e por BAIXO do aviso do microfone (MicBadge,
## 60): de olhos fechados, o microfone aberto continua avisado.

const LAYER: int = 55
const LIDS_SHADER: Shader = preload("res://ui/eyelids.gdshader")
## O ritmo do sono: [fração do tempo, quanto fechou]. Pesam, fecham quase de vez,
## piscam (reabrem um pouco) e fecham.
const DROOP: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(0.3, 0.45), Vector2(0.44, 0.93),
		Vector2(0.58, 0.42), Vector2(1.0, 1.0)]

var _lids: ColorRect
var _material: ShaderMaterial
var _closed: float = 0.0


func _ready() -> void:
	layer = LAYER
	_material = ShaderMaterial.new()
	_material.shader = LIDS_SHADER
	_lids = ColorRect.new()
	_lids.material = _material
	_lids.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lids.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lids.visible = false
	add_child(_lids)


func set_closed(closed: float) -> void:
	_closed = clampf(closed, 0.0, 1.0)
	_lids.visible = _closed > 0.0
	_material.set_shader_parameter("closed", _closed)


func get_closed() -> float:
	return _closed


## Quanto os olhos fecharam numa fração (0 a 1) do tempo de pegar no sono.
static func droop(fraction: float) -> float:
	for i in range(1, DROOP.size()):
		if fraction < DROOP[i].x:
			var t := (fraction - DROOP[i - 1].x) / (DROOP[i].x - DROOP[i - 1].x)
			return lerpf(DROOP[i - 1].y, DROOP[i].y, smoothstep(0.0, 1.0, t))
	return 1.0
