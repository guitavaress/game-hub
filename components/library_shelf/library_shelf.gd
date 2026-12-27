class_name LibraryShelf
extends Node3D
## A ESTANTE (Fase 9.4; fora da casa desde a 26.10): uma lista de jogos vira caixas
## numa parede. Olhar uma caixa mostra o mesmo cartão do prédio (GameInfo); segurar E
## abre o jogo. Duas placas passam as páginas e uma troca o filtro (Todos → bairros).
##
## QUEM MONTA DIZ QUAIS JOGOS, antes de pôr na árvore, e a estante não sabe de onde
## eles vêm:
##   var shelf := LibraryShelf.new()
##   shelf.game_source = func() -> Array[SteamGame]: return ...
##   add_child(shelf)
##   shelf.refresh()   # a lista mudou: ela pergunta de novo ao game_source
##
## Com "installable" ligado, a lista pode ter jogos que não estão no disco: a capa fica
## apagada, e segurar E pede a instalação, com a mesma regra da porta (InstallHold).
## Desligado (o padrão), toda capa está pronta.
##
## As caixas NÃO são GamePortal: senão a busca, o mapa e o metrô contariam os
## jogos em dobro.
##
## Convenção: a origem fica no chão, no meio da estante, e a FRENTE (+Z) aponta
## para dentro da sala (de onde o jogador olha).

## Caixas por página: COLUMNS x ROWS.
const COLUMNS: int = 8
const ROWS: int = 3
const PER_PAGE: int = COLUMNS * ROWS
## Tamanho da caixa (largura, altura, espessura) e espaço entre os centros.
const BOX_SIZE: Vector3 = Vector3(0.4, 0.6, 0.06)
const BOX_STEP: Vector2 = Vector2(0.52, 0.72)
## Ordem em que as fileiras se enchem (0 = a de baixo): primeiro a da altura
## dos olhos, depois a de cima e por último a de baixo. Assim, com poucos
## jogos, os mais recentes ficam bem na frente de quem olha.
const ROW_ORDER: Array[int] = [1, 2, 0]
## Altura do centro da fileira de baixo; as outras sobem de BOX_STEP.y.
const FIRST_ROW_Y: float = 0.8
## Segundos segurando E até o jogo abrir.
const HOLD_SECONDS: float = 1.2
## Segundos para a tela clarear quando o jogador volta do jogo.
const RETURN_FADE_TIME: float = 0.8
## Onde o jogador reaparece (na frente da estante, olhando para ela).
const RETURN_SPOT: Vector3 = Vector3(0.0, 0.1, 2.5)
const PANEL_COLOR: Color = Color(0.16, 0.11, 0.08)
const FRAME_WOOD: Color = Color(0.3, 0.19, 0.11)
## A luz de vitrine (Fase 17.2): uma fita de LED quente embaixo do tampo e duas
## luzes fracas na frente das capas, sem sombra. A estante é o que mais se olha
## na casa, e a sala ficou com poças de luz e cantos escuros.
const SHOWCASE_COLOR: Color = Color(1.0, 0.78, 0.55)
const SHOWCASE_ENERGY: float = 0.9
const FILTER_ALL: String = ""
## Quanto tempo de um quadro as capas podem gastar (µs). Cada capa nova vem do disco na
## hora: a página inteira de uma vez travaria a tela. As que já estão na memória entram
## todas no mesmo quadro.
const ART_BUDGET_USEC: int = 4000
const COVER_FROST: Shader = preload("res://components/library_shelf/frosted_cover.gdshader")
## A caixa e o nome de um jogo apagado.
const DARK_BOX_COLOR: Color = Color(0.1, 0.12, 0.15)
const DARK_TITLE_COLOR: Color = Color(0.62, 0.68, 0.74)
## O nome na caixa sem capa: a letra maior, o tamanho de um pixel dela (m) e o que ele pode
## ocupar da caixa.
const TITLE_FONT_SIZE: int = 96
const TITLE_PIXEL: float = 0.0014
const TITLE_SPACE: Vector2 = Vector2(0.35, 0.52)
## A placa da estante vazia. Cabe no vão entre duas prateleiras (0,69 m).
const EMPTY_PLATE_SIZE: Vector3 = Vector3(2.4, 0.5, 0.05)

# --- Quem monta escolhe, antes de pôr na árvore ---

## Devolve os jogos da estante (Array[SteamGame]), em qualquer ordem.
var game_source: Callable
## A lista pode ter jogos fora do disco?
var installable: bool = false
## A placa que troca o bairro. Sem ela, a estante mostra sempre a lista inteira.
var has_filter: bool = true
## O nome no alto da estante, quando não há bairro escolhido.
var title: String = "TODOS OS JOGOS"
## O que a placa diz quando não há nenhum jogo ("" = sem placa).
var empty_text: String = ""
## A madeira do móvel e a do fundo (null = uma cor lisa).
var frame_material: Material = null
var panel_material: Material = null
## A luz da vitrine, e o brilho próprio das capas prontas (0 = só a luz do lugar). Num lugar
## de luz muito colorida, é o que deixa a capa pronta com a cor dela.
var showcase_color: Color = SHOWCASE_COLOR
var showcase_energy: float = SHOWCASE_ENERGY
var cover_glow: float = 0.0
## As camadas de render das peças (quais luzes e câmeras as veem).
var render_layers: int = 1

## A regra de segurar E numa capa apagada.
var install_hold := InstallHold.new()

var _page: int = 0
var _filter: String = FILTER_ALL
## App IDs do filtro atual, em ordem de "jogado por último".
var _app_ids: Array[int] = []
var _slots: Node3D
var _page_label: Label3D
var _filter_label: Label3D
var _empty_label: Label3D
var _empty_plate: MeshInstance3D
## Caixa de cada jogo da página atual (para a capa entrar quando chegar).
var _boxes_by_app: Dictionary[int, ShelfBox] = {}
## Caixas da página que ainda esperam a capa.
var _art_queue: Array[ShelfBox] = []
## true entre chamar GameLauncher.launch() e receber session_ended.
var _waiting_for_game: bool = false
## O jogo que trouxe a estante a esta página (a volta dele ou show_game). Enquanto a
## pessoa não mexe nas placas, a página é a dele, mesmo se a lista mudar. 0 = nenhum.
var _anchor: int = 0

## A SEGURADA do E: a caixa (até o botão soltar, mesmo depois de encher), se ela já
## encheu, e se ela começou numa capa apagada. Uma segurada não muda de assunto: a que
## começou pedindo a instalação não abre o jogo que ficou pronto no meio.
var _held_box: ShelfBox = null
var _held_full: bool = false
var _held_install: bool = false
## A lista mudou no meio de uma segurada: refaz quando ela acabar.
var _refresh_pending: bool = false


func _ready() -> void:
	add_to_group("library_shelf")
	_build_frame()
	_slots = Node3D.new()
	_slots.name = "Slots"
	add_child(_slots)
	_build_buttons()
	GameLauncher.session_ended.connect(_on_session_ended)
	GameArt.art_ready.connect(_on_art_ready)
	if installable:
		InstallWatch.state_changed.connect(_on_install_state_changed)
	refresh()


func _exit_tree() -> void:
	_drop_hold()


func _process(_delta: float) -> void:
	_load_art()


# --- Para quem monta ------------------------------------------------------------

## A lista mudou: pergunta os jogos de novo e refaz a página, sem sair dela. As caixas
## que continuam são as mesmas. No meio de uma segurada, espera: a caixa debaixo da mira
## não pode virar outro jogo com o botão apertado.
func refresh() -> void:
	if is_instance_valid(_held_box):
		_refresh_pending = true
		return
	_refresh_pending = false
	_app_ids = _sorted_app_ids(_filter)
	if _app_ids.is_empty() and not _filter.is_empty():
		_filter = FILTER_ALL  # o bairro escolhido ficou sem jogos
		_app_ids = _sorted_app_ids(_filter)
	var anchor_index := _app_ids.find(_anchor)
	if anchor_index >= 0:
		_page = floori(anchor_index / float(PER_PAGE))
	_page = clampi(_page, 0, get_page_count() - 1)
	_build_page()


## Abre na página deste jogo (tirando o filtro, se ele o esconde). false = o jogo não
## está nesta estante, e nada muda. Para levar alguém até ela: get_return_transform.
func show_game(app_id: int) -> bool:
	if not app_id in _app_ids:
		var all_ids := _sorted_app_ids(FILTER_ALL)
		if not app_id in all_ids:
			return false
		_filter = FILTER_ALL
		_app_ids = all_ids
	_anchor = app_id
	_set_page(floori(_app_ids.find(app_id) / float(PER_PAGE)))
	return true


## Dá para jogar agora? Pergunta sempre: o jogo pode ter ficado pronto, ou saído do
## disco, por qualquer caminho.
func is_game_ready(app_id: int) -> bool:
	return not installable or GamePortal.state_of(app_id) == GamePortal.State.READY


func get_page() -> int:
	return _page


func get_page_count() -> int:
	return maxi(1, ceili(_app_ids.size() / float(PER_PAGE)))


func get_filter() -> String:
	return _filter


func get_total() -> int:
	return _app_ids.size()


## App IDs das caixas que aparecem agora.
func get_visible_app_ids() -> Array[int]:
	return _boxes_by_app.keys()


func get_box(app_id: int) -> ShelfBox:
	return _boxes_by_app.get(app_id)


func next_page() -> void:
	_anchor = 0
	_set_page((_page + 1) % get_page_count())


func previous_page() -> void:
	_anchor = 0
	_set_page((_page - 1 + get_page_count()) % get_page_count())


## Passa para o próximo filtro: Todos → cada bairro que existe → Todos.
func next_filter() -> void:
	var options := get_filter_options()
	var index := options.find(_filter)
	set_filter(options[(index + 1) % options.size()])


func set_filter(category_id: String) -> void:
	_drop_hold()
	_filter = category_id
	_page = 0
	_anchor = 0
	refresh()


## "" (todos) e os bairros que têm pelo menos um jogo da lista.
func get_filter_options() -> Array[String]:
	var options: Array[String] = [FILTER_ALL]
	var present := {}
	for game in _get_games():
		present[GameCategories.get_category_id(game.app_id)] = true
	for id in GameCategories.get_category_ids():
		if present.has(id):
			options.append(id)
	return options


## Onde o jogador fica ao voltar de um jogo aberto daqui.
func get_return_transform() -> Transform3D:
	return Transform3D(global_basis, to_global(RETURN_SPOT))


# --- Caixas ---------------------------------------------------------------------

func _get_games() -> Array[SteamGame]:
	var games: Array[SteamGame] = []
	if game_source.is_valid():
		games.assign(game_source.call())
	return games


## Os jogos do bairro (ou de todos), do jogado mais recente ao mais antigo;
## empate (ou nunca jogado) por nome.
func _sorted_app_ids(category_id: String) -> Array[int]:
	var games: Array[SteamGame] = []
	var played: Dictionary[int, int] = {}
	for game in _get_games():
		if played.has(game.app_id):
			continue  # o mesmo jogo duas vezes na lista
		if category_id.is_empty() or GameCategories.get_category_id(game.app_id) == category_id:
			games.append(game)
			played[game.app_id] = SteamLibrary.get_last_played(game.app_id)
	games.sort_custom(func(a: SteamGame, b: SteamGame) -> bool:
		if played[a.app_id] != played[b.app_id]:
			return played[a.app_id] > played[b.app_id]
		return a.name.naturalnocasecmp_to(b.name) < 0)
	var ids: Array[int] = []
	for game in games:
		ids.append(game.app_id)
	return ids


func _set_page(page: int) -> void:
	_page = page
	_build_page()


## As caixas da página. A de um jogo que já estava nela continua, e só muda de lugar.
func _build_page() -> void:
	_drop_hold()
	var old := _boxes_by_app
	_boxes_by_app = {}
	var first := _page * PER_PAGE
	var width := (COLUMNS - 1) * BOX_STEP.x
	for i in mini(PER_PAGE, _app_ids.size() - first):
		var app_id := _app_ids[first + i]
		var column := i % COLUMNS
		var row := ROW_ORDER[floori(i / float(COLUMNS))]
		var box: ShelfBox = old.get(app_id)
		if box == null:
			box = ShelfBox.new()
			box.shelf = self
			box.app_id = app_id
			_slots.add_child(box)
			_art_queue.append(box)
		else:
			old.erase(app_id)
			box.update()
		box.position = Vector3(-width / 2.0 + column * BOX_STEP.x, FIRST_ROW_Y + row * BOX_STEP.y, BOX_SIZE.z / 2.0 + 0.04)
		_boxes_by_app[app_id] = box
	for box: ShelfBox in old.values():
		_art_queue.erase(box)
		_slots.remove_child(box)
		box.queue_free()
	_page_label.text = "%d / %d" % [_page + 1, get_page_count()]
	_filter_label.text = title if _filter.is_empty() else GameCategories.get_category_name(_filter).to_upper()
	_show_empty(_app_ids.is_empty() and not empty_text.is_empty())
	_load_art()


## Carrega as capas que faltam até gastar o tempo deste quadro (uma, pelo menos). O
## resto fica para os próximos; até lá, a caixa mostra o nome. O limite é só para as que
## vêm do disco.
func _load_art() -> void:
	var started := Time.get_ticks_usec()
	var spent := false
	var later: Array[ShelfBox] = []
	for box in _art_queue:
		if spent and not GameArt.is_art_loaded(box.app_id):
			later.append(box)
			continue
		box.show_art()
		spent = Time.get_ticks_usec() - started > ART_BUDGET_USEC
	_art_queue = later
	set_process(not _art_queue.is_empty())


func _on_art_ready(app_id: int, _texture: Texture2D) -> void:
	var box: ShelfBox = _boxes_by_app.get(app_id)
	if box != null:
		box.show_art()


## Ficou pronto, começou a baixar ou saiu do disco: a capa muda na hora.
func _on_install_state_changed(app_id: int, _state: InstallWatch.State) -> void:
	var box: ShelfBox = _boxes_by_app.get(app_id)
	if box != null:
		box.update()


# --- Segurar E ------------------------------------------------------------------

## A caixa está sendo segurada (0 = encheu, soltou ou desviou o olhar). Quando enche,
## o jogador manda dois zeros: um na hora e outro quando o botão solta. A segurada só
## acaba no segundo.
func _on_box_hold(box: ShelfBox, ratio: float) -> void:
	if ratio > 0.0 and _held_box != box:
		_held_box = box
		_held_install = not is_game_ready(box.app_id)
	if not _waiting_for_game:
		if _held_install:
			install_hold.hold(ratio, box.app_id, GameInfo.game_name(box.app_id))
		else:
			_show_charge(box, ratio if is_game_ready(box.app_id) else 0.0)
	if ratio > 0.0:
		_held_full = ratio >= 1.0
	elif _held_full:
		_held_full = false
	else:
		_held_box = null
		_refresh_if_pending.call_deferred()


func _refresh_if_pending() -> void:
	if _refresh_pending and is_inside_tree():
		refresh()


## A caixa segurada vai sair do lugar, ou a estante sumiu: o círculo não fica na tela.
func _drop_hold() -> void:
	if not is_instance_valid(_held_box):
		return
	_held_box = null
	_held_full = false
	install_hold.cancel()
	if not _waiting_for_game:
		ScreenFade.set_door_charge(0.0)
	_refresh_if_pending.call_deferred()


## A vinheta de abrir o jogo escurece na cor do bairro.
func _show_charge(box: ShelfBox, ratio: float) -> void:
	var neon := GameCategories.get_neon_color(GameCategories.get_category_id(box.app_id))
	ScreenFade.set_door_charge(ratio, GameInfo.game_name(box.app_id), neon,
			InputDevice.fill("solte {interact} para cancelar"))


func _on_box_filled(box: ShelfBox, player: Player) -> void:
	if _waiting_for_game:
		return
	if _held_install:
		install_hold.ask(box.app_id, GameInfo.game_name(box.app_id), player)
		return
	if not is_game_ready(box.app_id):
		return  # saiu do disco no meio da segurada
	_waiting_for_game = true
	ScreenFade.set_door_charge(0.0)  # a vinheta já está toda preta: troca pela cortina
	ScreenFade.set_amount(1.0)
	GameLauncher.launch(box.app_id, self)


func _on_session_ended(app_id: int, source: Node, _success: bool, _message: String) -> void:
	if source != self:
		return
	_waiting_for_game = false
	show_game(app_id)  # a lista pode ter mudado enquanto o jogo rodava
	var player := get_tree().get_first_node_in_group("player") as Player
	if player != null:
		player.teleport_to(get_return_transform())
	# Se o hub nem chegou a dormir (ex.: o jogo não está mais instalado),
	# quem escureceu a tela foi a estante, então ela mesma clareia.
	if not HubWindow.is_sleeping:
		ScreenFade.fade_in(RETURN_FADE_TIME)


# --- Montagem -------------------------------------------------------------------

## O móvel: fundo, laterais, tampo, rodapé e uma prateleira embaixo de cada
## fileira de caixas, em madeira. O fundo e as laterais têm colisão (o
## jogador não atravessa a estante); as prateleiras não, para não esconder as
## capas do raio do olhar.
func _build_frame() -> void:
	var width := (COLUMNS - 1) * BOX_STEP.x + 0.8
	var top := FIRST_ROW_Y + (ROWS - 1) * BOX_STEP.y + BOX_SIZE.y / 2.0 + 0.12
	var depth := 0.26
	if frame_material == null:
		frame_material = _plain(FRAME_WOOD)
	if panel_material == null:
		panel_material = _plain(PANEL_COLOR)
	var wood := frame_material
	var back := panel_material
	_add_part("Panel", Vector3(width, top, 0.04), Vector3(0.0, top / 2.0, 0.02), back, true)
	for side in [-1.0, 1.0]:
		_add_part("Side", Vector3(0.05, top, depth), Vector3(side * (width / 2.0 + 0.025), top / 2.0, depth / 2.0), wood, true)
	_add_part("Top", Vector3(width + 0.1, 0.16, depth + 0.02), Vector3(0.0, top + 0.03, depth / 2.0), wood, false)
	_add_part("Plinth", Vector3(width, 0.1, depth - 0.02), Vector3(0.0, 0.05, depth / 2.0), wood, false)
	for row in ROWS:
		var board_y := FIRST_ROW_Y + row * BOX_STEP.y - BOX_SIZE.y / 2.0 - 0.015
		_add_part("Board", Vector3(width, 0.03, depth - 0.02), Vector3(0.0, board_y, depth / 2.0), wood, false)
	_build_showcase_light(width, top, depth)


## A fita acesa embaixo da borda da frente do tampo e as duas luzes que ela
## "faz" (uma em cada metade, para clarear as capas por igual).
func _build_showcase_light(width: float, top: float, depth: float) -> void:
	var strip := _plain(showcase_color)
	strip.emission_enabled = true
	strip.emission = showcase_color
	strip.emission_energy_multiplier = 3.0
	_add_part("ShowcaseStrip", Vector3(width - 0.1, 0.015, 0.02), Vector3(0.0, top - 0.06, depth - 0.02), strip, false)
	for side in [-1.0, 1.0]:
		var light := OmniLight3D.new()
		light.name = "ShowcaseLight"
		light.light_color = showcase_color
		light.light_energy = showcase_energy
		light.omni_range = 2.8
		light.position = Vector3(side * width / 4.0, top - 0.2, depth + 0.5)
		add_child(light)


static func _plain(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	return material


func _add_part(part_name: String, part_size: Vector3, center: Vector3, material: Material, solid: bool) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = part_name
	var mesh := BoxMesh.new()
	mesh.size = part_size
	part.mesh = mesh
	part.material_override = material
	part.position = center
	part.layers = render_layers
	if solid:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = part_size
		shape.shape = box_shape
		body.add_child(shape)
		part.add_child(body)
	add_child(part)
	return part


## As placas embaixo das caixas (página anterior, próxima e filtro) e, no
## alto da estante, o nome do filtro de agora ("TODOS OS JOGOS", "CARTAS…").
func _build_buttons() -> void:
	_page_label = _make_label("1 / 1", Vector3(0.0, 0.3, 0.1))
	var top := FIRST_ROW_Y + (ROWS - 1) * BOX_STEP.y + BOX_SIZE.y / 2.0 + 0.12
	_filter_label = _make_label(title, Vector3(0.0, top + 0.03, 0.29))
	_filter_label.font_size = 40
	_add_button("PrevPage", "<", "Página anterior", Vector3(-0.55, 0.3, 0.1), previous_page)
	_add_button("NextPage", ">", "Próxima página", Vector3(0.55, 0.3, 0.1), next_page)
	if has_filter:
		_add_button("Filter", "Bairro", "Trocar o bairro", Vector3(1.55, 0.3, 0.1), next_filter)
	# A placa da estante vazia, na fileira da altura dos olhos.
	var middle := Vector3(0.0, FIRST_ROW_Y + BOX_STEP.y, 0.04 + EMPTY_PLATE_SIZE.z / 2.0)
	_empty_plate = _add_part("EmptyPlate", EMPTY_PLATE_SIZE, middle, frame_material, false)
	_empty_label = _make_label("", middle + Vector3(0.0, 0.0, EMPTY_PLATE_SIZE.z / 2.0 + 0.005))
	_empty_label.width = (EMPTY_PLATE_SIZE.x - 0.3) / _empty_label.pixel_size
	_empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


## Vazia: a placa com o recado, e nada de página nem de filtro para apertar.
func _show_empty(empty: bool) -> void:
	_empty_label.text = empty_text
	_empty_label.visible = empty
	_empty_plate.visible = empty
	_page_label.visible = not empty
	for child in get_children():
		if child is ShelfButton:
			(child as ShelfButton).set_enabled(not empty)


func _make_label(text: String, at: Vector3) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = 48
	label.pixel_size = 0.0035
	label.modulate = Color(1.0, 0.85, 0.65)
	label.outline_size = 8
	label.position = at
	label.layers = render_layers
	add_child(label)
	return label


func _add_button(button_name: String, text: String, hint: String, at: Vector3, action: Callable) -> void:
	var button := ShelfButton.new()
	button.name = button_name
	button.text = text
	button.hint = hint
	button.action = action
	button.shelf = self
	button.position = at
	add_child(button)


# --- Peças ----------------------------------------------------------------------

## Uma caixa de jogo: a capa na frente, o cartão do jogo ao olhar e E segurado
## para abrir. Fica na camada 3 (olhável), como o LookArea do portal.
class ShelfBox extends Area3D:
	var shelf: LibraryShelf
	var app_id: int = 0
	var _front: MeshInstance3D
	var _cover: MeshInstance3D
	var _title: Label3D
	var _art: Texture2D = null
	## O que a caixa mostra: o nome, o bairro e se está pronta (null = nada ainda).
	var _shown: Variant = null

	## Tamanho do quad da capa: a imagem INTEIRA, na proporção dela, cabendo
	## dentro da área útil e centrada. Nunca estica nem corta.
	static func cover_size(area: Vector2, tex_size: Vector2) -> Vector2:
		if tex_size.x <= 0.0 or tex_size.y <= 0.0:
			return area
		var scale_to_fit := minf(area.x / tex_size.x, area.y / tex_size.y)
		return tex_size * scale_to_fit

	## O tamanho da letra do nome (m por pixel): diminui até ele caber sem partir palavra (o
	## mesmo critério da placa da casa da vila).
	static func title_pixel(text: String) -> float:
		var pixel := TITLE_PIXEL
		while pixel > 0.0003:
			var size := HubFonts.SIGN.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER,
					TITLE_SPACE.x / pixel, TITLE_FONT_SIZE) * pixel
			if size.x <= TITLE_SPACE.x and size.y <= TITLE_SPACE.y:
				break
			pixel *= 0.94
		return pixel

	func _ready() -> void:
		collision_layer = 4
		collision_mask = 0
		monitoring = false
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = BOX_SIZE + Vector3(0.0, 0.0, 0.08)
		shape.shape = box
		add_child(shape)
		_front = MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = BOX_SIZE
		_front.mesh = mesh
		add_child(_front)
		# A capa vai num quad próprio na face da frente; a caixa só tem cor escura.
		_cover = MeshInstance3D.new()
		_cover.name = "Cover"
		_cover.mesh = QuadMesh.new()
		_cover.position = Vector3(0.0, 0.0, BOX_SIZE.z / 2.0 + 0.003)
		_cover.visible = false
		_front.add_child(_cover)
		_title = Label3D.new()
		_title.font = HubFonts.SIGN
		_title.font_size = TITLE_FONT_SIZE
		_title.autowrap_mode = TextServer.AUTOWRAP_WORD
		_title.position = Vector3(0.0, 0.0, BOX_SIZE.z / 2.0 + 0.005)
		_front.add_child(_title)
		for node: GeometryInstance3D in [_front, _cover, _title]:
			node.layers = shelf.render_layers
		update()

	## O nome, o bairro ou o estado do jogo podem ter mudado: redesenha só se mudaram.
	func update() -> void:
		var now := [GameInfo.game_name(app_id), GameCategories.get_category_id(app_id), shelf.is_game_ready(app_id)]
		if now != _shown:
			_shown = now
			_draw()

	## Põe a capa (se já tivermos) no quad da frente; sem capa, a caixa mostra
	## o nome em texto. A caixa nunca recebe a textura: só a cor escura.
	func show_art() -> void:
		_art = GameArt.get_art(app_id)
		_draw()

	func _draw() -> void:
		var ready_to_play: bool = _shown[2]
		var box_material := StandardMaterial3D.new()
		box_material.roughness = 0.6
		box_material.albedo_color = GameCategories.get_neon_color(_shown[1]).darkened(0.6) if ready_to_play else DARK_BOX_COLOR
		_front.material_override = box_material
		_title.text = _shown[0]
		_title.pixel_size = title_pixel(_shown[0])
		_title.width = TITLE_SPACE.x / _title.pixel_size
		_title.modulate = Color.WHITE if ready_to_play else DARK_TITLE_COLOR
		_title.visible = _art == null
		# Apagada sem capa, a geada cobre a caixa inteira.
		_cover.visible = _art != null or not ready_to_play
		var area := Vector2(BOX_SIZE.x, BOX_SIZE.y)
		(_cover.mesh as QuadMesh).size = area if _art == null else cover_size(area, _art.get_size())
		if ready_to_play:
			var cover_material := StandardMaterial3D.new()
			cover_material.roughness = 0.6
			cover_material.albedo_texture = _art
			if shelf.cover_glow > 0.0 and _art != null:
				cover_material.emission_enabled = true
				cover_material.emission_texture = _art
				cover_material.emission_energy_multiplier = shelf.cover_glow
			_cover.material_override = cover_material
		else:
			var frost_material := ShaderMaterial.new()
			frost_material.shader = COVER_FROST
			frost_material.set_shader_parameter("has_art", _art != null)
			frost_material.set_shader_parameter("art", _art)
			_cover.material_override = frost_material

	func get_look_info() -> Dictionary:
		var info := GameInfo.look_info(app_id)
		info["action"] = "Segure {interact} para jogar" if shelf.is_game_ready(app_id) \
				else GameInfo.install_text(app_id)
		return info

	func get_hold_seconds() -> float:
		return HOLD_SECONDS

	func set_hold(ratio: float) -> void:
		shelf._on_box_hold(self, ratio)

	func interact(player: Node) -> void:
		shelf._on_box_filled(self, player as Player)


## Uma placa de apertar E (passar página, trocar filtro).
class ShelfButton extends Area3D:
	var shelf: LibraryShelf
	var text: String = ""
	var hint: String = ""
	var action: Callable

	func _ready() -> void:
		collision_layer = 4
		collision_mask = 0
		monitoring = false
		var size := Vector3(0.4, 0.22, 0.05)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size + Vector3(0.0, 0.0, 0.08)
		shape.shape = box
		add_child(shape)
		var plate := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = size
		plate.mesh = mesh
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.25, 0.2, 0.15)
		plate.material_override = material
		plate.layers = shelf.render_layers
		add_child(plate)
		var label := Label3D.new()
		label.text = text
		label.font_size = 48
		label.pixel_size = 0.0035
		label.modulate = Color(1.0, 0.85, 0.65)
		label.position = Vector3(0.0, 0.0, size.z / 2.0 + 0.005)
		label.layers = shelf.render_layers
		add_child(label)

	## Desligada, a placa some e o olhar passa por ela.
	func set_enabled(on: bool) -> void:
		visible = on
		collision_layer = 4 if on else 0

	func get_look_info() -> Dictionary:
		return {"title": hint, "action": "{interact} para usar"}

	func interact(_player: Node) -> void:
		action.call()
