class_name AvatarPanel
extends CanvasLayer
## O PROVADOR NA TELA (Fase 13.11; em abas desde a 25.4): a moldura que aparece à direita
## quando o jogador foca no espelho. Ela tem o título, as abas, a página da aba de agora e a
## linha das teclas. O que se escolhe mora em cada aba, num arquivo próprio:
##   - Personagens (AvatarTabCharacters): a galeria, com o Clássico e as cores dele;
##   - Montar (AvatarTabBuild, 25.15): uma pessoa feita por você, em cinco páginas;
##   - Trazer (AvatarTabImport, 25.18): um VRM do seu computador.
## Uma aba só aparece quando existe, e com uma só a fileira de abas nem se mostra.
##
## A página de uma aba é um Control com estas funções:
##   refresh()       marca o que está valendo (chamada a cada troca do seu avatar);
##   focus_rows()    as linhas de peças que aceitam o foco, de cima para baixo;
##   first_focus()   a peça que recebe o foco quando a aba abre;
##   set_loading(on) o modelo do avatar escolhido ainda está carregando?
##   shows(spec)     esta é a aba deste tipo de avatar? O provador abre na aba do vestido.
## Se tiver close(), ela é chamada quando o provador fecha.
##
## Embaixo da página fica o que é comum a todas as abas, porque vale para qualquer avatar, e
## trocar de avatar não o tira: o ACABAMENTO (25.10), o JEITO DE ANDAR (25.20) e a fila MEUS
## AVATARES (25.16, AvatarCloset).
##
## À esquerda fica o PALCO: a parte livre da tela, onde o avatar aparece. Arrastar o mouse
## nele gira o avatar. Aqui só se mede o arrasto (take_drag); quem gira é o espelho.
##
## Tudo se faz sem mouse: ↑/↓ mudam de linha, ←/→ andam nela, Enter (ou A) escolhe, LB e RB
## trocam de aba, e o analógico direito gira. Esc (ou B) volta: quem trata é o espelho.

## Um jeito de andar foi escolhido (de novo o mesmo, também): o espelho faz o avatar mostrá-lo.
signal walk_chosen

## O bastante para o nome "ACABAMENTO" e as cinco escolhas dele na mesma linha.
const PANEL_WIDTH: float = 470.0
## A folga (px) entre o painel e o lado da tela, e em cima e embaixo dele.
const PANEL_MARGIN: float = 24.0
const PANEL_MARGIN_TALL: float = 14.0
## A largura (px) do nome das linhas do acabamento e do andar.
const ROW_NAME_WIDTH: float = 84.0

var _panel: PanelContainer
var _stage: Control
var _tabs_row: HBoxContainer
var _pages_holder: VBoxContainer
var _tab_buttons: Array[Button] = []
var _pages: Array[Control] = []
var _current: int = 0
var _tab_group: ButtonGroup = ButtonGroup.new()
## Um botão por acabamento, na ordem dos números (AvatarFinish).
var _finish_buttons: Array[Button] = []
## Um botão por jeito de andar, na ordem dos números (AvatarClips.WALKS).
var _walk_buttons: Array[Button] = []
var _closet: AvatarCloset
## O arrasto começou no palco, e quantos pixels andou desde a última pergunta.
var _drag_started: bool = false
var _drag_pixels: float = 0.0


func _ready() -> void:
	layer = 20
	visible = false
	_build()
	Avatars.mine_changed.connect(_refresh)


## Um avatar trazido que se perdeu é avisado uma vez, quando já há um jogador com HUD.
func _process(_delta: float) -> void:
	if not Avatars.lost_pending:
		return
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("get_hud") and player.get_hud() != null:
		Avatars.lost_pending = false
		player.get_hud().show_message("O seu avatar trazido não abriu",
				"Voltou o último avatar do hub.", Toast.Kind.ERROR, 8.0)


## Mostra ou esconde o painel (o espelho chama ao focar e ao sair).
func show_panel(on: bool) -> void:
	visible = on
	_drag_started = false
	_drag_pixels = 0.0
	_closet.set_open(on)
	if on:
		_show_page(_page_of(Avatars.get_mine()))
	else:
		for page in _pages:
			if page.has_method("close"):
				page.call(&"close")
		var focused := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
		if focused != null and _panel.is_ancestor_of(focused):
			focused.release_focus()


## Acrescenta uma aba no fim. "page" é a página dela (veja o que ela precisa ter no topo).
func add_tab(tab_name: String, page: Control) -> void:
	var button := Button.new()
	button.text = tab_name
	button.toggle_mode = true
	button.button_group = _tab_group
	button.theme_type_variation = &"HubTab"
	button.pressed.connect(_show_page.bind(_pages.size()))
	_tabs_row.add_child(button)
	_tab_buttons.append(button)
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.visible = false
	_pages_holder.add_child(page)
	_pages.append(page)
	_tabs_row.visible = _pages.size() > 1


## A aba do avatar "spec"; a de agora, se ela também serve ou se nenhuma serve.
func _page_of(spec: AvatarSpec) -> int:
	if _pages[_current].call(&"shows", spec):
		return _current
	for i in _pages.size():
		if _pages[i].call(&"shows", spec):
			return i
	return _current


## A página da aba de agora.
func get_page() -> Control:
	return _pages[_current]


func get_tabs_row() -> Control:
	return _tabs_row


func get_finish_buttons() -> Array[Button]:
	return _finish_buttons


func get_walk_buttons() -> Array[Button]:
	return _walk_buttons


func get_build_tab() -> AvatarTabBuild:
	for page in _pages:
		if page is AvatarTabBuild:
			return page
	return null


func get_import_tab() -> AvatarTabImport:
	for page in _pages:
		if page is AvatarTabImport:
			return page
	return null


func get_closet() -> AvatarCloset:
	return _closet


func get_stage() -> Control:
	return _stage


## O modelo do avatar escolhido ainda está carregando? (O espelho diz, a cada quadro.)
func set_loading(on: bool) -> void:
	get_page().call(&"set_loading", on)


## Que parte da largura da tela (0 a 1), a partir da esquerda, fica livre para o avatar.
func free_share() -> float:
	var width := get_viewport().get_visible_rect().size.x
	return 1.0 - (PANEL_WIDTH + PANEL_MARGIN) / maxf(width, 1.0)


## O mouse está arrastando o avatar? Pergunta ao próprio botão: soltá-lo com o hub atrás de
## outra janela não avisa ninguém.
func is_dragging() -> bool:
	_drag_started = _drag_started and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	return _drag_started


## Quantos pixels o mouse arrastou para a direita desde a última pergunta.
func take_drag() -> float:
	var pixels := _drag_pixels
	_drag_pixels = 0.0
	return pixels


## LB e RB trocam de aba, de qualquer lugar (as mesmas ações das Configurações).
func _input(event: InputEvent) -> void:
	if not visible or _pages.size() < 2:
		return
	if event.is_action_pressed("tab_next"):
		_show_page(mini(_current + 1, _pages.size() - 1))
	elif event.is_action_pressed("tab_prev"):
		_show_page(maxi(_current - 1, 0))
	else:
		return
	get_viewport().set_input_as_handled()


func _on_stage_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_drag_started = true
	elif event is InputEventMouseMotion and _drag_started:
		_drag_pixels += (event as InputEventMouseMotion).relative.x


func _show_page(index: int) -> void:
	_current = index
	for i in _pages.size():
		_pages[i].visible = i == index
		_tab_buttons[i].set_pressed_no_signal(i == index)
	_refresh()
	if visible:
		(get_page().call(&"first_focus") as Control).grab_focus()


## O avatar mudou (ou a aba abriu): a página marca o que vale, e as linhas do foco são
## refeitas, porque peças podem ter aparecido ou sumido.
func _refresh() -> void:
	get_page().call(&"refresh")
	var spec := Avatars.get_mine()
	for i in _finish_buttons.size():
		_finish_buttons[i].set_pressed_no_signal(i == spec.finish)
	for i in _walk_buttons.size():
		_walk_buttons[i].set_pressed_no_signal(i == spec.walk)
	_link_focus()


## A ordem do foco, montada à mão: ↑/↓ andam de linha em linha, na mesma coluna, e dão a volta
## nas pontas; ←/→ andam dentro da linha e param nas pontas.
func _link_focus() -> void:
	if not is_inside_tree() or _pages.is_empty():
		return
	var rows: Array[Array] = []
	if _tabs_row.visible:
		rows.append(_tab_buttons)
	rows.append_array(get_page().call(&"focus_rows"))
	rows.append(_finish_buttons)
	rows.append(_walk_buttons)
	rows.append_array(_closet.focus_rows())
	for i in rows.size():
		var above: Array = rows[i - 1]  # antes da primeira vem a última
		var below: Array = rows[(i + 1) % rows.size()]
		var line: Array = rows[i]
		for j in line.size():
			var control: Control = line[j]
			control.focus_neighbor_top = control.get_path_to(above[mini(j, above.size() - 1)])
			control.focus_neighbor_bottom = control.get_path_to(below[mini(j, below.size() - 1)])
			control.focus_neighbor_left = control.get_path_to(line[maxi(j - 1, 0)])
			control.focus_neighbor_right = control.get_path_to(line[mini(j + 1, line.size() - 1)])


# --- Montagem -------------------------------------------------------------------

func _build() -> void:
	_stage = Control.new()
	_stage.name = "Stage"
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.offset_right = -PANEL_WIDTH - PANEL_MARGIN
	_stage.mouse_default_cursor_shape = Control.CURSOR_DRAG
	_stage.gui_input.connect(_on_stage_input)
	add_child(_stage)

	_panel = PanelContainer.new()
	_panel.theme = HubTheme.get_theme()
	_panel.theme_type_variation = &"HubPanelStrong"
	_panel.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	_panel.offset_left = -PANEL_WIDTH - PANEL_MARGIN
	_panel.offset_right = -PANEL_MARGIN
	_panel.offset_top = PANEL_MARGIN_TALL
	_panel.offset_bottom = -PANEL_MARGIN_TALL
	add_child(_panel)

	# De cima para baixo: o título, as abas, a página e as teclas. Entre a página e as teclas
	# entra o que é comum às abas: as linhas do acabamento e do andar e a fila Meus avatares.
	# As peças delas vão também no fim das linhas do _link_focus. O que uma linha destas
	# ocupa sai da altura da grade.
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_panel.add_child(box)
	# As abas dividem a linha com o título: uma linha a mais espremeria a grade.
	var head := HBoxContainer.new()
	var title := HubTheme.label("PROVADOR", &"HubTitle")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_tabs_row = HBoxContainer.new()
	_tabs_row.add_theme_constant_override("separation", 14)
	head.add_child(_tabs_row)
	box.add_child(head)
	_pages_holder = VBoxContainer.new()
	_pages_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_pages_holder)
	box.add_child(_build_finishes())
	box.add_child(_build_walks())
	_closet = AvatarCloset.new()
	_closet.changed.connect(_link_focus)
	_closet.worn.connect(func() -> void: _show_page(_page_of(Avatars.get_mine())))
	box.add_child(_closet)
	add_tab("Personagens", AvatarTabCharacters.new())
	var build := AvatarTabBuild.new()
	build.changed.connect(_link_focus)
	add_tab("Montar", build)
	var import := AvatarTabImport.new()
	import.closet = _closet
	import.changed.connect(_link_focus)
	add_tab("Trazer", import)
	box.add_child(_build_hints())


func _build_finishes() -> Control:
	var row := _build_row("ACABAMENTO")
	var group := ButtonGroup.new()
	for finish in AvatarFinish.NAMES.size():
		_finish_buttons.append(_add_choice(row, group, AvatarFinish.NAMES[finish], _choose_finish.bind(finish)))
	return row


func _build_walks() -> Control:
	var row := _build_row("ANDAR")
	var group := ButtonGroup.new()
	for walk in AvatarClips.WALKS.size():
		_walk_buttons.append(_add_choice(row, group, AvatarClips.WALKS[walk]["name"], _choose_walk.bind(walk)))
	return row


## Uma linha com o nome à esquerda: as duas ficam alinhadas.
func _build_row(title: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var row_name := HubTheme.label(title, &"HubSection")
	row_name.custom_minimum_size.x = ROW_NAME_WIDTH
	row.add_child(row_name)
	return row


## Um botão de uma linha em que só um fica marcado.
func _add_choice(row: Control, group: ButtonGroup, text: String, choose: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.toggle_mode = true
	button.button_group = group
	button.theme_type_variation = &"HubSegment"
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(choose)
	row.add_child(button)
	return button


func _choose_walk(walk: int) -> void:
	var spec := Avatars.get_mine()
	if spec.walk != walk:
		spec.walk = walk
		Avatars.set_mine(spec)
	walk_chosen.emit()


func _choose_finish(finish: int) -> void:
	var spec := Avatars.get_mine()
	spec.finish = finish
	Avatars.set_mine(spec)


func _build_hints() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	for hint: Array in [["look", "girar"], ["back", "voltar para a sala"]]:
		row.add_child(KeyHint.create(hint[0]))
		row.add_child(HubTheme.label(hint[1], &"HubBodyLight"))
	return row
