class_name AvatarTabImport
extends VBoxContainer
## A ABA TRAZER do Provador (Fase 25.18): usar um avatar VRM do seu computador.
##
## "Escolher arquivo" abre a janela de arquivos. O hub confere o arquivo (VrmReader.inspect, em
## outra thread), mostra o nome, o autor e a licença que estão nele e pede "Usar este avatar".
## Só então ele é copiado para user://avatars/ (Avatars.import_file), vestido e guardado num
## lugar da fila Meus avatares; com a fila cheia, a pessoa escolhe qual trocar.
##
## O caminho do arquivo escolhido só existe nesta aba, até usar ou desistir: não é guardado
## nem escrito em log. O que chega depois de o provador fechar é descartado.
##
## Quem a mostra é o AvatarPanel, que diz no topo dele o que uma página precisa ter.

## As peças que aceitam o foco mudaram.
signal changed

const INTRO: String = "Use o seu próprio avatar: um arquivo .vrm, como os que o VRoid Studio exporta."
const NOTICE: String = "Seus amigos veem o seu último avatar do hub."
const WEARING: String = "Você está usando um avatar trazido."
const CHECKING: String = "Conferindo o arquivo…"
const COPYING: String = "Copiando o avatar…"
const OPENING: String = "Abrindo o avatar…"
const FULL: String = "Os seis lugares de Meus avatares estão cheios. Escolha abaixo qual trocar pelo novo."
const FAILED: String = "Não consegui copiar o arquivo. Confira o espaço no disco e escolha de novo."
const FILTER: String = "*.vrm ; Avatar VRM"

## A fila, para pedir um lugar quando está cheia. O painel a entrega antes de tudo.
var closet: AvatarCloset

var _choose: Button
var _status: Label
var _card: VBoxContainer
var _name: Label
var _author: Label
var _license: Label
var _use: Button
var _cancel: Button
var _dialog: FileDialog
## O arquivo conferido, à espera do "Usar" ("" = nenhum).
var _source: String = ""
## Conferindo ou copiando.
var _busy: bool = false
var _loading: bool = false
## Muda quando o provador fecha: o que estava a caminho não vale mais.
var _round: int = 0
## O que dizer quando não há nada em andamento ("" = o normal) e se é uma recusa.
var _message: String = ""
var _refused: bool = false


func _init() -> void:
	add_theme_constant_override("separation", 10)
	_build()


## Esta é a aba do avatar vestido?
func shows(spec: AvatarSpec) -> bool:
	return AvatarModel.is_imported(spec.body)


func refresh() -> void:
	_card.visible = not _source.is_empty()
	var text := _message
	if text.is_empty() and _loading:
		text = OPENING
	elif text.is_empty() and AvatarModel.is_imported(Avatars.get_mine().body):
		text = WEARING
	_status.text = text
	_status.visible = not text.is_empty()
	_status.theme_type_variation = &"HubAlert" if _refused else &"HubBodyLight"


func focus_rows() -> Array[Array]:
	var rows: Array[Array] = [[_choose]]
	if _card.visible:
		rows.append([_use, _cancel])
	return rows


func first_focus() -> Control:
	return _use if _card.visible else _choose


## O modelo do avatar vestido está carregando?
func set_loading(on: bool) -> void:
	if on != _loading:
		_loading = on
		refresh()


## O provador fechou: esquece o arquivo e fecha a janela.
func close() -> void:
	_round += 1
	_busy = false
	_forget("")
	_drop_dialog()


func get_choose_button() -> Button:
	return _choose


func get_use_button() -> Button:
	return _use


func get_cancel_button() -> Button:
	return _cancel


func get_status_text() -> String:
	return _status.text if _status.visible else ""


## O nome, o autor e a licença na tela.
func get_card_texts() -> PackedStringArray:
	return PackedStringArray([_name.text, _author.text, _license.text]) if _card.visible else PackedStringArray()


func get_dialog() -> FileDialog:
	return _dialog


## A janela do sistema serve? Ela não se controla pelo controle: com ele, fica a da Godot.
static func wants_native(gamepad: bool) -> bool:
	return not gamepad and DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE)


## Confere o arquivo escolhido e mostra o que há nele, ou o motivo da recusa.
func inspect_file(path: String) -> void:
	_drop_dialog()
	if _busy:
		return
	var turn := _round
	_busy = true
	_forget(CHECKING)
	var report: Array[Dictionary] = [{}]
	var task := WorkerThreadPool.add_task(func() -> void: report[0] = VrmReader.inspect(path))
	while not WorkerThreadPool.is_task_completed(task):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	if turn != _round:
		return
	_busy = false
	if not report[0]["ok"]:
		_message = report[0]["reason"]
		_refused = true
		_update()
		_choose.grab_focus()
		return
	_source = path
	_message = ""
	_name.text = report[0]["name"] if report[0]["name"] != "" else "Sem nome"
	_author.text = "Autor: " + (report[0]["author"] if report[0]["author"] != "" else "o arquivo não diz")
	_license.text = "Licença: " + (report[0]["license"] if report[0]["license"] != "" else "o arquivo não diz")
	_update()
	_use.grab_focus()


func _open_dialog() -> void:
	if _busy or _dialog != null:
		return
	_dialog = FileDialog.new()
	_dialog.title = "Escolher o avatar"
	_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_dialog.filters = PackedStringArray([FILTER])
	_dialog.use_native_dialog = wants_native(InputDevice.is_gamepad())
	_dialog.theme = HubTheme.get_theme()
	_dialog.file_selected.connect(inspect_file)
	_dialog.canceled.connect(func() -> void:
		_drop_dialog()
		_choose.grab_focus())
	add_child(_dialog)
	_dialog.popup_centered_ratio(0.7)


func _drop_dialog() -> void:
	if _dialog != null:
		_dialog.hide()
		_dialog.queue_free()
		_dialog = null


## "Usar este avatar": acha um lugar, copia, veste e guarda.
func _use_file() -> void:
	if _busy or _source.is_empty():
		return
	var turn := _round
	var path := _source
	var slot := _empty_slot()
	_busy = true
	if slot < 0:
		_message = FULL
		_update()
		closet.pick_slot()
		slot = await closet.placed
		if turn != _round:
			return
		if slot < 0:  # desistiu: o arquivo continua à espera
			_busy = false
			_message = ""
			_update()
			return
	_message = COPYING
	_update()
	var id := await Avatars.import_file(path)
	if turn != _round:
		Avatars.discard_import(id)
		return
	_busy = false
	if id.is_empty():
		_forget(FAILED)
		_refused = true
		_update()
		return
	var spec := Avatars.get_mine()
	spec.body = id
	_forget("")
	Avatars.save_to(slot, spec)
	Avatars.set_mine(spec)
	_choose.grab_focus()


func _empty_slot() -> int:
	for slot in Avatars.SLOTS:
		if Avatars.get_saved(slot) == null:
			return slot
	return -1


## Esquece o arquivo escolhido e passa a dizer "message".
func _forget(message: String) -> void:
	_source = ""
	_message = message
	_refused = false
	_update()


func _update() -> void:
	refresh()
	changed.emit()


func _give_up() -> void:
	if _busy:
		closet.cancel_pick()  # escolhendo o lugar: desiste dele (copiando, não faz nada)
		if not _busy:
			_cancel.grab_focus()
	else:
		_forget("")
		_choose.grab_focus()


func _build() -> void:
	add_child(_text(INTRO, &"HubBody"))
	_choose = _button("Escolher arquivo", _open_dialog)
	add_child(_choose)
	_status = _text("", &"HubBodyLight")
	add_child(_status)
	_card = VBoxContainer.new()
	_card.add_theme_constant_override("separation", 4)
	_name = _text("", &"HubLead")
	_author = _text("", &"HubBody")
	_license = _text("", &"HubBody")
	for label: Label in [_name, _author, _license]:
		# Um texto do arquivo nunca alarga nem estica o painel.
		label.max_lines_visible = 2
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_card.add_child(label)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_use = _button("Usar este avatar", _use_file)
	_cancel = _button("Cancelar", _give_up)
	row.add_child(_use)
	row.add_child(_cancel)
	_card.add_child(row)
	_card.visible = false
	add_child(_card)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(spacer)
	add_child(_text(NOTICE, &"HubBodyLight"))


func _text(text: String, variation: StringName) -> Label:
	var label := HubTheme.label(text, variation)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _button(text: String, pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.theme_type_variation = &"HubSegment"
	button.pressed.connect(pressed)
	return button
