class_name WorldMap
extends CanvasLayer
## MAPA GRANDE (tecla M, Fase 8.5): a planta inteira do mundo, com os nomes
## dos bairros, você, o destino da busca e as estações. Pausa o jogo como a
## busca (Tab). M ou Esc fecham.

signal opened
signal closed

const MARGIN: float = 48.0
## O que a legenda só explica quando há um bairro fora da grade no mapa (26.9).
const PLACE_KINDS: Array[String] = ["castelo", "casa_acesa", "casa_apagada"]

var _view: MapView
var _hint: Label
var _legend_icons: Dictionary[String, Control] = {}


func _ready() -> void:
	layer = 38
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var panel := PanelContainer.new()
	panel.theme = HubTheme.get_theme()
	panel.theme_type_variation = &"HubPanelStrong"
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = MARGIN
	panel.offset_right = -MARGIN
	panel.offset_top = MARGIN
	panel.offset_bottom = -MARGIN
	add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)

	_view = MapView.new()
	_view.follow_player = false
	_view.show_labels = true
	_view.custom_minimum_size = Vector2(480.0, 320.0)
	_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(_view)
	column.add_child(_build_legend())
	_view.refreshed.connect(_update_legend)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	row.add_child(KeyHint.create("map"))
	_hint = HubTheme.label("fechar o mapa", &"HubCaption")
	row.add_child(_hint)
	column.add_child(row)


## A legenda pertence ao painel grande, sem ocupar espaço no minimapa.
func _build_legend() -> HBoxContainer:
	var legend := HBoxContainer.new()
	legend.name = "MapLegend"
	legend.alignment = BoxContainer.ALIGNMENT_CENTER
	legend.add_theme_constant_override("separation", 16)
	var entries: Dictionary[String, String] = {
		"player": "você", "home": "casa", "metro": "metrô", "marco": "torre", "trilha": "trilha",
		"castelo": "castelo", "casa_acesa": "jogo pronto", "casa_apagada": "para instalar"
	}
	for kind: String in entries:
		var item := HBoxContainer.new()
		item.add_theme_constant_override("separation", 4)
		var icon := Control.new()
		icon.custom_minimum_size = Vector2(20, 24)
		icon.draw.connect(MapView.draw_symbol.bind(icon, kind, Vector2(10, 12), MapView.PLAYER_COLOR))
		_legend_icons[kind] = icon
		item.add_child(icon)
		item.add_child(HubTheme.label(entries[kind], &"HubCaption"))
		legend.add_child(item)
	return legend


## A cor acompanha os dados da planta, inclusive quando chegam após abrir o mapa.
func _update_legend() -> void:
	for kind: String in _legend_icons:
		var icon: Control = _legend_icons[kind]
		if kind in PLACE_KINDS:
			var color := _view.get_place_color()
			(icon.get_parent() as Control).visible = color.a > 0.0
			icon.self_modulate = color
			icon.queue_redraw()
			continue
		# O metrô usa branco: cada estação tem a cor do próprio bairro.
		icon.self_modulate = MapView.PLAYER_COLOR if kind in ["player", "metro"] else _view.get_landmark_color(kind)
		icon.queue_redraw()


func _input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("release_mouse") or event.is_action_pressed("ui_cancel") \
			or event.is_action_pressed("open_map")):
		close()
		get_viewport().set_input_as_handled()
	elif not visible and event.is_action_pressed("open_map") and can_open():
		open()
		get_viewport().set_input_as_handled()


## Dá para abrir agora? Mesmas regras da busca.
func can_open() -> bool:
	var player := get_parent() as Player
	return not GameLauncher.is_busy() and not HubWindow.is_sleeping \
			and not ScreenFade.door_charge.visible and ScreenFade.get_amount() < 0.5 \
			and not (player != null and (player.in_intro or player.world_loading or player.is_traveling() or player.is_overlay_open()))


func open() -> void:
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# O controle só tem tamanho depois de aparecer: desenha no quadro seguinte.
	_view.refresh.call_deferred()
	opened.emit()


func close() -> void:
	if not visible:
		return
	visible = false
	if not HubWindow.is_sleeping:
		get_tree().paused = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()


func is_open() -> bool:
	return visible


func get_view() -> MapView:
	return _view
