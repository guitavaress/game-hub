class_name FriendSheet3D
extends Screen3D
## A FICHA DO AMIGO NO MUNDO (Fase 27.8): o painel (FriendSheet) que aparece ao lado dele quando
## você olha e aperta o botão de usar. Ele para e olha para você, e você fica parado. A câmera
## não se mexe: o painel é que procura um lugar bom (_place).
##
##   FriendSheet3D.open(jogador, corpo do amigo)     abre, se der
##   close()                                         fecha, e solta os dois
##
## É uma Screen3D: o mouse, o teclado e o controle chegam ao painel por ela.
##
## O QUE PODE ACONTECER COM ELA ABERTA não é uma lista de avisos: a cada quadro ela PERGUNTA se
## o amigo ainda está ali e se você ainda está aqui (_may_stay), e fecha se não. O que muda nele
## sem o tirar do lugar só troca o texto. O amigo é segurado aos poucos (HOLD): mesmo que ela
## suma sem avisar, ninguém fica preso.

## O espaço do painel, em pixels do HUD. O painel tem a altura do que mostra, no meio dele.
const PIXELS: Vector2i = Vector2i(400, 520)
## A que distância da câmera (m) ele pode ficar, da preferida para a última. O texto aparece
## sempre do tamanho do HUD: mais perto, o painel é menor.
const DISTANCES: Array[float] = [1.1, 0.8, 0.55, 0.4]
## O vão até o amigo e até a borda da janela (pixels do HUD), e meia largura do amigo (m).
const GAP: float = 20.0
const MARGIN: float = 40.0
const FRIEND_HALF: float = 0.32
## A folga em volta do painel (fração da distância) para ele "caber".
const ROOM: float = 0.03
## Quem saiu do lugar mais que isto (m) já não está conversando.
const STRAYED: float = 1.0
## Segura o amigo por este tempo (s), renovado a cada RENEW.
const HOLD: float = 3.0
const RENEW: float = 1.0
const APPEAR_SECONDS: float = 0.15
## Desenha mais fino que a janela: o painel é visto um pouco de lado.
const SHARPNESS: float = 1.5

const CHAT_REFUSED: String = "Não consegui abrir a conversa. A Steam está aberta?"

var _friend: FriendNpc
var _friend_id: String
var _talker: Player
var _crowd: FriendCrowd
var _sheet: FriendSheet
var _friend_spot: Vector3
var _friend_home: Vector3
var _talker_spot: Vector3
var _renew_in: float = 0.0
var _released: bool = false


static func open(player: Player, npc: FriendNpc) -> void:
	var crowd := npc.get_tree().get_first_node_in_group(&"friend_crowd") as FriendCrowd
	if crowd == null or crowd.body_of(npc.friend.steam_id) != npc:
		return
	var sheet := FriendSheet3D.new()
	if not player.start_sheet(sheet):
		sheet.free()
		return
	sheet._friend = npc
	sheet._friend_id = npc.friend.steam_id
	sheet._talker = player
	sheet._crowd = crowd
	player.get_parent().add_child(sheet)


func _ready() -> void:
	_friend_spot = _crowd.where_is(_friend_id)
	_friend_home = _crowd.home_of(_friend_id)
	_talker_spot = _talker.global_position
	resolution = PIXELS
	_place()
	_sheet = FriendSheet.new()
	set_content(_sheet)
	super()
	get_node("LookArea").queue_free()  # aberta, ninguém mira nela
	_viewport.transparent_bg = true
	# Os pixels do painel são os do HUD; a imagem tem os que o 3D desenha de verdade: muitos numa
	# janela grande, poucos na Leve (com mais que isso, o texto serrilha).
	var drawn := get_viewport().get_final_transform().get_scale().y * get_viewport().scaling_3d_scale
	_viewport.size = Vector2i(Vector2(PIXELS) * clampf(drawn * SHARPNESS, 0.5, 4.0))
	_viewport.size_2d_override = PIXELS
	_viewport.size_2d_override_stretch = true
	var material := _quad.material_override as StandardMaterial3D
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.disable_fog = true
	material.albedo_color.a = 0.0
	# Por cima de tudo: o _place já o pôs onde não há nada na frente, menos o que não tem corpo
	# (a placa pendurada de uma casa, um galho), que taparia uma ponta.
	material.no_depth_test = true
	material.render_priority = Material.RENDER_PRIORITY_MAX
	_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_sheet.chat_pressed.connect(_chat)
	_sheet.door_pressed.connect(_go_to_door)
	_sheet.hide_confirmed.connect(_hide_friend)
	FriendsService.friends_changed.connect(_refresh)
	FriendsService.avatar_ready.connect(func(_id: String, _texture: Texture2D) -> void: _refresh())
	FriendRecents.changed.connect(_refresh)
	_friend.hide_plate(true)
	set_focused(true, self)  # o Esc e o B da Screen3D chamam o leave_focus daqui
	_refresh()


func _process(delta: float) -> void:
	if not _may_stay():
		close()
		return
	_renew_in -= delta
	if _renew_in <= 0.0:
		_renew_in = RENEW
		_crowd.hold(_friend_id, HOLD)
	var material := _quad.material_override as StandardMaterial3D
	material.albedo_color.a = move_toward(material.albedo_color.a, 1.0, delta / APPEAR_SECONDS)


## Fecha. Pode ser chamado mais de uma vez.
func close() -> void:
	set_focused(false)
	_release()
	queue_free()


## O controle chega mesmo com o hub atrás de outro programa: lá, ele é do outro.
func _input(event: InputEvent) -> void:
	if (event is InputEventJoypadButton or event is InputEventJoypadMotion) and not _talker.focus_checker.call():
		return
	super(event)


## O Esc e o B: com a pergunta aberta, voltam às ações; senão, fecham.
func leave_focus() -> void:
	if _sheet.is_asking():
		_sheet.ask_to_hide(false)
	else:
		close()


## Por onde quer que ela saia (até a cidade indo embora), os dois ficam livres.
func _exit_tree() -> void:
	_release()


func _release() -> void:
	if _released:
		return
	_released = true
	if is_instance_valid(_crowd):
		_crowd.hold(_friend_id, 0.0)
	if is_instance_valid(_friend):
		_friend.hide_plate(false)
	if is_instance_valid(_talker):
		_talker.end_sheet(self)


func _may_stay() -> bool:
	return is_instance_valid(_crowd) and is_instance_valid(_friend) and is_instance_valid(_talker) \
			and _crowd.body_of(_friend_id) == _friend and _friend.is_shown() \
			and _crowd.where_is(_friend_id).distance_to(_friend_spot) < STRAYED \
			and not _crowd.wants_to_leave(_friend_id, _friend_home) \
			and _talker.global_position.distance_to(_talker_spot) < STRAYED


# --- O que ela mostra e faz ------------------------------------------------------------

func _refresh() -> void:
	if _released or not is_instance_valid(_friend):
		return
	var friend := _friend.friend
	_sheet.show_friend(friend, _friend.get_status_color(), FriendRecents.get_recent(_friend_id),
			not _find_door(friend.game_id).is_empty())
	_sheet.set_photo(FriendsService.get_avatar(friend) if friend.has_custom_avatar() else null)


## A janela da Steam abre por cima, e a ficha continua aqui.
func _chat() -> void:
	_sheet.show_problem("" if SteamClient.open_chat(_friend_id) else CHAT_REFUSED)


## A faixa de luz de sempre, como na busca.
func _go_to_door() -> void:
	var app_id := _friend.friend.game_id
	var spot := _find_door(app_id)
	if spot.is_empty():
		_refresh()
		return
	close()
	if spot["shelf"] != null:
		(spot["shelf"] as LibraryShelf).show_game(app_id)
	get_tree().call_group("route_guide", "show_route_to", _talker, spot["door"],
			GameCategories.get_neon_color(GameCategories.get_category_id(app_id)))


## Ele some aos poucos: quem faz isso é o dono dos corpos, ao ver a lista sem ele.
func _hide_friend() -> void:
	AppConfig.hide_friend(_friend_id)
	close()


## Onde se abre este jogo, com as chaves "door" e "shelf" do Village.find_game. {} = o hub não
## tem lugar para ele. O critério é o da busca: uma porta, ou quem guarda os jogos sem porta.
func _find_door(app_id: int) -> Dictionary:
	if app_id <= 0:
		return {}
	for node: Node in get_tree().get_nodes_in_group(&"game_portal"):
		var portal := node as GamePortal
		if portal != null and portal.app_id == app_id:
			return {"door": portal.global_transform, "shelf": null}
	for place: Node in get_tree().get_nodes_in_group(&"game_place"):
		var spot: Dictionary = place.call("find_game", app_id)
		if not spot.is_empty():
			return spot
	return {}


# --- O lugar ------------------------------------------------------------------------------

## Ao lado do amigo, na altura dos seus olhos, virado para você. Primeiro o lado que tem mais
## espaço na janela (no empate, o direito); se ali bate em algo, o outro; se nenhum dos dois
## serve, os dois mais perto de você.
func _place() -> void:
	var camera := _talker.get_viewport().get_camera_3d()
	var window := camera.get_viewport().get_visible_rect().size
	var pixel := 2.0 * tan(deg_to_rad(_talker.get_rest_fov()) / 2.0) / window.y  # um pixel do HUD, a 1 m
	var friend := camera.global_transform.affine_inverse() * (_friend.global_position + Vector3.UP)
	var depth := maxf(-friend.z, 0.1)
	var aside := FRIEND_HALF / depth / pixel + GAP + PIXELS.x / 2.0
	var most := window / 2.0 - Vector2(PIXELS) / 2.0 - Vector2(MARGIN, MARGIN)
	var spots: Array[Vector2] = []
	for side: float in [1.0, -1.0]:
		var wanted := friend.x / depth / pixel + side * aside
		spots.append(Vector2(clampf(wanted, -most.x, most.x),
				clampf(-tan(camera.global_rotation.x) / pixel, -most.y, most.y)))
	if _covers(spots[0], friend, depth, pixel) > _covers(spots[1], friend, depth, pixel) + 1.0:
		spots.reverse()
	var fallback := Transform3D.IDENTITY
	var fallback_size := Vector2.ZERO
	for distance: float in DISTANCES:
		for spot: Vector2 in spots:
			screen_size = Vector2(PIXELS) * pixel * distance
			global_transform = _facing(camera.global_transform, Vector3(spot.x * pixel, spot.y * pixel, -1.0) * distance)
			if not _is_free(camera.global_position, distance * ROOM):
				continue
			# Olhando muito para baixo (amigo sentado de perto, na 3ª pessoa), aproxima o painel
			# para mantê-lo perto da altura dos olhos sem sair da janela.
			if absf(global_position.y - camera.global_position.y) <= 0.5:
				return
			if fallback_size == Vector2.ZERO:
				fallback = global_transform
				fallback_size = screen_size
	if fallback_size != Vector2.ZERO:
		screen_size = fallback_size
		global_transform = fallback


## Quantos pixels do amigo o painel cobriria neste ponto da janela.
static func _covers(spot: Vector2, friend: Vector3, depth: float, pixel: float) -> float:
	return maxf(FRIEND_HALF / depth / pixel + PIXELS.x / 2.0 - absf(spot.x - friend.x / depth / pixel), 0.0)


## De lado para a tela, um terço do que seria preciso para encarar a câmera: ele parece virado
## para você, e a perspectiva não entorta o texto.
static func _facing(camera: Transform3D, at: Vector3) -> Transform3D:
	var front := (Vector3.BACK * 2.0 - at.normalized()).normalized()
	return camera * Transform3D(Basis.looking_at(-front), at)


## Do olho até as quatro pontas do painel não há nada: nem parede, nem banco, nem gente. Assim
## ele não entra em nada, e nada o tapa.
func _is_free(eye: Vector3, room: float) -> bool:
	var points := PackedVector3Array([Vector3.ZERO])
	for x: float in [-0.5, 0.5]:
		for y: float in [-0.5, 0.5]:
			var corner := Vector3(x * (screen_size.x + room * 2.0), y * (screen_size.y + room * 2.0), 0.0)
			points.append(global_transform * (corner + Vector3(0.0, 0.0, -room)) - eye)
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, eye)
	query.collision_mask = 1 | CameraBlock.mask()
	if _talker.is_third_person():
		query.collision_mask |= _talker.collision_layer  # o seu corpo também está na frente
	return _talker.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()
