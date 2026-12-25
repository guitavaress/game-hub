class_name AvatarCloset
extends VBoxContainer
## A FILA "MEUS AVATARES" (Fase 25.16): a linha do Provador, comum a todas as abas, com os
## lugares de Avatars.SLOTS. A receita inteira fica guardada (corpo, cores, acabamento e jeito
## de andar).
##   - lugar vazio: escolher GUARDA o avatar em uso;
##   - lugar cheio: mostra o retrato; escolher VESTE aquele avatar;
##   - pick_slot(): a fila está cheia e há um avatar novo; o lugar escolhido é confirmado e
##     devolvido pelo sinal placed (25.18);
##   - "Trocar" e "Apagar" mudam o que escolher um lugar faz: o lugar escolhido pede
##     confirmação antes de receber o avatar em uso ou de se esvaziar.
## Tudo funciona com o mouse, o teclado e o controle; Esc (ou B) desiste da pergunta antes de
## sair do Provador.
##
## O retrato é tirado na hora (AvatarStudio) e fica ao lado da fila, em user://avatars/. Um
## retrato que sumiu ou estragou é tirado de novo.

## As peças que aceitam o foco mudaram: o painel refaz a ordem delas.
signal changed
## Um avatar guardado foi vestido: o painel abre a aba dele.
signal worn
## O lugar escolhido no pick_slot() (-1 = desistiu). Quem pediu é que grava.
signal placed(slot: int)

## O que escolher um lugar cheio faz agora.
enum Mode { WEAR, REPLACE, ERASE, PLACE }

const SLOT_HEIGHT: float = 54.0
## A folga (px) entre o retrato e a borda do lugar.
const PORTRAIT_MARGIN: float = 2.0
## A altura do recorte do retrato, em relação à largura dele: cabeça e ombros.
const CROP_RATIO: float = 0.8
const HEADINGS: Array[String] = ["MEUS AVATARES", "ESCOLHA O LUGAR PARA TROCAR", "ESCOLHA QUAL APAGAR",
		"ESCOLHA O LUGAR DO NOVO"]
const QUESTIONS: Dictionary[int, String] = {
	Mode.REPLACE: "Trocar este pelo avatar em uso?",
	Mode.ERASE: "Apagar este avatar?",
	Mode.PLACE: "Trocar este pelo novo?",
}
const MAX_PORTRAIT_BYTES: int = 2 * 1024 * 1024

var _mode: Mode = Mode.WEAR
## O lugar à espera do "sim" (-1 = nenhum).
var _asking: int = -1
var _open: bool = false
var _shooting: bool = false
## Caminho do retrato → a imagem já aberta.
var _portraits: Dictionary[String, Texture2D] = {}
var _header: HBoxContainer
var _heading: Label
var _replace: Button
var _erase: Button
var _row: HBoxContainer
var _slots: Array[Button] = []
## A imagem de cada lugar: ela ocupa o botão inteiro (o ícone dele sairia pequeno demais).
var _pictures: Array[TextureRect] = []
var _confirm: HBoxContainer
var _asked: TextureRect
var _question: Label
var _yes: Button
var _no: Button


func _init() -> void:
	add_theme_constant_override("separation", 2)
	_build_header()
	_build_slots()
	_build_confirm()


func _ready() -> void:
	Avatars.saved_changed.connect(_refresh)
	Avatars.mine_changed.connect(_refresh)
	_refresh()


## O provador abriu ou fechou. Os retratos que faltam só são tirados com ele aberto.
func set_open(on: bool) -> void:
	_open = on
	var placing := _mode == Mode.PLACE
	_mode = Mode.WEAR
	_asking = -1
	_refresh()
	if placing:
		placed.emit(-1)


## Pede um lugar para um avatar novo (a resposta vem no sinal placed).
func pick_slot() -> void:
	_mode = Mode.PLACE
	_asking = -1
	_refresh()
	_slots[0].grab_focus()


func focus_rows() -> Array[Array]:
	if _asking >= 0:
		return [[_no, _yes]]
	var rows: Array[Array] = []
	var actions := [_replace, _erase].filter(func(button: Button) -> bool: return not button.disabled)
	if not actions.is_empty():
		rows.append(actions)
	rows.append(_slots)
	return rows


func get_slot_buttons() -> Array[Button]:
	return _slots


## O retrato mostrado num lugar (null = nenhum).
func get_portrait(slot: int) -> Texture2D:
	return _pictures[slot].texture


func get_replace_button() -> Button:
	return _replace


func get_erase_button() -> Button:
	return _erase


func get_yes_button() -> Button:
	return _yes


func get_no_button() -> Button:
	return _no


func is_asking() -> bool:
	return _asking >= 0


## Desiste do pick_slot() (o botão "Cancelar" da aba Trazer).
func cancel_pick() -> void:
	if _mode == Mode.PLACE:
		_cancel()


## Esc ou B com a pergunta (ou a escolha do lugar) aberta desiste dela, e não do provador.
func _input(event: InputEvent) -> void:
	if not _open or (_mode == Mode.WEAR and _asking < 0):
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("release_mouse"):
		get_viewport().set_input_as_handled()
		_cancel()


func _refresh() -> void:
	var full := 0
	for i in _slots.size():
		var button := _slots[i]
		var path := Avatars.portrait_path(i)
		var empty := path.is_empty()
		full += 0 if empty else 1
		_pictures[i].texture = null if empty else _portrait(path)
		button.text = "+" if empty else ("" if _pictures[i].texture != null else ("?" if _is_lost(i) else "…"))
		button.tooltip_text = "Guardar o avatar em uso" if empty else "Avatar %d" % (i + 1)
		# Vazio só serve para guardar.
		button.disabled = empty and _mode != Mode.WEAR
		button.set_pressed_no_signal(not empty and Avatars.is_mine(i))
	if full == 0:
		_mode = Mode.WEAR
	_replace.disabled = full == 0 or _mode == Mode.PLACE
	_erase.disabled = full == 0 or _mode == Mode.PLACE
	_replace.set_pressed_no_signal(_mode == Mode.REPLACE)
	_erase.set_pressed_no_signal(_mode == Mode.ERASE)
	_heading.text = HEADINGS[_mode]
	_header.visible = _asking < 0
	_row.visible = _asking < 0
	_confirm.visible = _asking >= 0
	changed.emit()
	if _open:
		_shoot_missing()


func _choose_slot(slot: int) -> void:
	var saved := Avatars.get_saved(slot)
	if _mode != Mode.WEAR:
		if saved != null:
			_ask(slot)
		return
	if saved == null:
		Avatars.save_to(slot, Avatars.get_mine())
	else:
		Avatars.set_mine(saved)
		worn.emit()
	_refresh()  # o botão volta a dizer a verdade, mesmo sem nada ter mudado


func _ask(slot: int) -> void:
	_asking = slot
	_question.text = QUESTIONS[_mode]
	_asked.texture = _pictures[slot].texture  # qual é: a fila some enquanto se pergunta
	_refresh()
	_no.grab_focus()  # o "não" primeiro: apertar duas vezes sem ler não apaga nada


func _set_mode(mode: Mode) -> void:
	_mode = Mode.WEAR if _mode == mode else mode
	_refresh()


func _answer_yes() -> void:
	var slot := _asking
	var mode := _mode
	_asking = -1
	_mode = Mode.WEAR
	if mode == Mode.REPLACE:
		Avatars.save_to(slot, Avatars.get_mine())
	elif mode == Mode.ERASE:
		Avatars.erase_saved(slot)
	_refresh()
	_slots[slot].grab_focus()
	if mode == Mode.PLACE:
		placed.emit(slot)


func _cancel() -> void:
	var slot := _asking
	var placing := _mode == Mode.PLACE
	_asking = -1
	_mode = Mode.WEAR
	_refresh()
	if slot >= 0:
		_slots[slot].grab_focus()
	elif not _has_focus():
		_slots[0].grab_focus()
	if placing:
		placed.emit(-1)


func _has_focus() -> bool:
	var focused := get_viewport().gui_get_focus_owner()
	return focused != null and is_ancestor_of(focused)


## O lugar tem um avatar trazido que já não abre?
func _is_lost(slot: int) -> bool:
	var body := Avatars.get_saved(slot).body
	return AvatarModel.is_imported(body) and not Avatars.has_import(body)


## A imagem do retrato, ou null se o arquivo não existe (ou não abre).
func _portrait(path: String) -> Texture2D:
	if _portraits.has(path) and FileAccess.file_exists(path):
		return _portraits[path]
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_PORTRAIT_BYTES:
		return null
	var image := Image.new()
	if image.load_webp_from_buffer(file.get_buffer(file.get_length())) != OK:
		return null
	_portraits[path] = _close_up(image)
	return _portraits[path]


## O retrato guardado é de meio corpo; no lugar da fila, que é pequeno, vale o recorte da
## cabeça e dos ombros: do alto do avatar para baixo, na largura dele.
static func _close_up(photo: Image) -> Texture2D:
	var used := photo.get_used_rect()
	if not used.has_area():
		return ImageTexture.create_from_image(photo)
	var height := mini(roundi(used.size.x * CROP_RATIO), photo.get_height() - used.position.y)
	return ImageTexture.create_from_image(photo.get_region(Rect2i(used.position, Vector2i(used.size.x, height))))


## Um retrato por vez, até não faltar nenhum. Um que não saiu não é tentado de novo nesta
## abertura. O estúdio só existe enquanto há foto a tirar: ele tem luzes e uma tela grande.
func _shoot_missing() -> void:
	if _shooting:
		return
	_shooting = true
	var studio: AvatarStudio = null
	var failed: Array[String] = []
	while _open and is_inside_tree():
		var slot := -1
		for i in _slots.size():
			var path := Avatars.portrait_path(i)
			if not path.is_empty() and _portrait(path) == null and not path in failed:
				slot = i
				break
		if slot < 0:
			break
		var path := Avatars.portrait_path(slot)
		if studio == null:
			studio = AvatarStudio.new()
			add_child(studio)
		await get_tree().process_frame
		var photo: Image = await studio.photograph(Avatars.get_saved(slot))
		if not is_inside_tree():
			break
		if Avatars.portrait_path(slot) != path:
			continue  # o lugar mudou enquanto a foto saía
		if photo == null:
			failed.append(path)
			continue
		_portraits[path] = _close_up(photo)
		# A segunda janela de teste não grava: a pasta é a mesma da primeira.
		if not AppConfig.is_read_only():
			DirAccess.make_dir_recursive_absolute(path.get_base_dir())
			photo.save_webp(path, true, 0.9)
		if not FileAccess.file_exists(path):
			failed.append(path)
		_pictures[slot].texture = _portraits[path]
		_slots[slot].text = ""
	if studio != null:
		studio.queue_free()
	_shooting = false


# --- Montagem -------------------------------------------------------------------

func _build_header() -> void:
	_header = HBoxContainer.new()
	_header.add_theme_constant_override("separation", 4)
	_heading = HubTheme.label(HEADINGS[Mode.WEAR], &"HubSection")
	_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_heading.clip_text = true
	_header.add_child(_heading)
	_replace = _make_button("Trocar", _set_mode.bind(Mode.REPLACE))
	_replace.toggle_mode = true
	_erase = _make_button("Apagar", _set_mode.bind(Mode.ERASE))
	_erase.toggle_mode = true
	_header.add_child(_replace)
	_header.add_child(_erase)
	add_child(_header)


func _build_slots() -> void:
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 6)
	for i in Avatars.SLOTS:
		var button := _make_button("+", _choose_slot.bind(i))
		button.toggle_mode = true
		button.theme_type_variation = &"HubPortrait"
		button.custom_minimum_size.y = SLOT_HEIGHT
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var picture := TextureRect.new()
		picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, int(PORTRAIT_MARGIN))
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(picture)
		_row.add_child(button)
		_slots.append(button)
		_pictures.append(picture)
	add_child(_row)


func _build_confirm() -> void:
	_confirm = HBoxContainer.new()
	_confirm.add_theme_constant_override("separation", 8)
	# A pergunta toma o lugar das duas linhas, com a mesma altura: o painel não pula.
	_confirm.custom_minimum_size.y = SLOT_HEIGHT + 30.0
	_asked = TextureRect.new()
	_asked.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_asked.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_asked.custom_minimum_size = Vector2(SLOT_HEIGHT / CROP_RATIO, SLOT_HEIGHT)
	_asked.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_confirm.add_child(_asked)
	_question = HubTheme.label("", &"HubBody")
	_question.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm.add_child(_question)
	_no = _make_button("Não", _cancel)
	_yes = _make_button("Sim", _answer_yes)
	for button: Button in [_no, _yes]:
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.custom_minimum_size.x = 80.0
		_confirm.add_child(button)
	_confirm.visible = false
	add_child(_confirm)


func _make_button(text: String, pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.theme_type_variation = &"HubSegment"
	button.pressed.connect(pressed)
	return button
