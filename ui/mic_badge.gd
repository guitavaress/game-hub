class_name MicBadge
extends CanvasLayer
## O aviso do microfone aberto (Fase 21.8.1), no canto de baixo à direita (o menu e as telas usam a esquerda): uma
## bolinha, o texto em vermelho e a tecla que fecha (troca com o aparelho).
##
## É uma camada própria, e não parte do HUD: o HUD some no menu, na busca, no
## mapa e em todo foco de tela, e o microfone continua mandando a voz. O aviso
## fica preso só ao Voice.mic_changed. A camada fica acima do menu de pausa (50)
## e abaixo do ScreenFade (100).

const LAYER: int = 60
const MARGIN: float = 16.0

var _plate: PanelContainer


func _ready() -> void:
	layer = LAYER
	# O menu pausa a árvore; o aviso tem que seguir o microfone mesmo assim.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_plate = PanelContainer.new()
	_plate.name = "MicBadge"
	# Um CanvasLayer não herda tema: sem este, a placa e o texto vermelho caem no padrão.
	_plate.theme = HubTheme.get_theme()
	_plate.theme_type_variation = &"HubPlate"
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_plate.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_plate.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_plate.offset_right = -MARGIN
	_plate.offset_bottom = -MARGIN
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(HubTheme.label("●  Microfone aberto", &"HubAlert"))
	row.add_child(KeyHint.create("mic"))
	var close_word := HubTheme.label("fecha", &"HubCaption")
	close_word.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(close_word)
	_plate.add_child(row)
	add_child(_plate)
	Voice.mic_changed.connect(_show)
	_show(Voice.is_mic_open())


## O aviso está na tela? (para o teste)
func is_shown() -> bool:
	return _plate.visible


func _show(open: bool) -> void:
	_plate.visible = open
