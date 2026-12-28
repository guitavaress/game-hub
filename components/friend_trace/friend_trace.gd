class_name FriendTrace
extends Node3D
## O RASTRO (Fase 27.6): ao lado da porta de um jogo, os retratos de quem jogou aquilo há pouco.
## Até 3 quadrinhos de madeira, com a foto e o nome, e uma plaquinha "+N" se houver mais. Vale
## também para o amigo offline. Ninguém jogou = nada na parede.
##
## Ele não sabe o que é casa nem prédio: recebe o pedaço de parede livre e se arruma nele. No
## largo, os três formam um triângulo; no estreito, uma coluna.
##   var trace := FriendTrace.new()
##   trace.app_id = 489830
##   trace.room = AABB(Vector3(-1.3, 0.9, 0.0), Vector3(0.5, 1.45, 0.1))  # veja PortalShell.portal_trace
##   porta.add_child(trace)
## A frase ("Ana e mais 2 jogaram aqui há pouco") é do cartão do HUD (GameInfo.look_info).
##
## CUSTO: uma mudança mexe em muitas portas de uma vez. Elas se refazem uma por quadro, e só no
## que mudou. De longe, a Godot não desenha nada disto.
##
## PRIVACIDADE: nada daqui vai para log, e nenhum nó leva o nome ou o SteamID de alguém.

## Quantos retratos cabem na parede. O resto vira o "+N".
const MAX_PORTRAITS: int = 3
## Um quadrinho (largura, altura, espessura) e a madeira em volta da foto (m, na escala 1).
const CARD: Vector3 = Vector3(0.32, 0.385, 0.035)
const RIM: float = 0.03
const PHOTO: float = CARD.x - RIM * 2.0
## Quanto a borda sai para a frente da foto: é o que dá a sombra da moldura.
const RIM_DEPTH: float = 0.012
const TAG: Vector3 = Vector3(0.17, 0.085, 0.022)
## O vão entre dois quadros, e a folga até a beira do espaço (m).
const GAP: float = 0.045
const MARGIN: float = 0.03
## Num lugar folgado, eles crescem até isto: 38 cm de largura.
const MAX_SCALE: float = 1.18
## Cada um pende um pouco para um lado, como quadro de verdade (rad).
const TILT: Array[float] = [0.02, -0.025, 0.03]

## A foto devolve um pouco da própria cor, para se ler no escuro sem parecer uma tela.
const PHOTO_GLOW: float = 0.25
const WOOD_COLOR: Color = Color(0.34, 0.23, 0.15)
## A letra não depende da luz do lugar, para se ler à noite: por isso é um creme apagado.
const TEXT_COLOR: Color = Color(0.62, 0.53, 0.4)
const FONT_SIZE: int = 64
const NAME_PIXEL: float = 0.00076
const TAG_PIXEL: float = 0.0009
const INITIAL_PIXEL: float = 0.0024
## Daqui em diante, um quadro é um pontinho, e o nome não se lê (m).
const SEEN_FROM: float = 40.0
const READ_FROM: float = 16.0

const WOOD_ALBEDO: Texture2D = preload("res://assets/ambientcg/Wood049/Wood049_1K-JPG_Color.jpg")
const WOOD_NORMAL: Texture2D = preload("res://assets/ambientcg/Wood049/Wood049_1K-JPG_NormalGL.jpg")

## O jogo da porta e a parede livre (no espaço do pai: z = a face da parede, +Z para fora).
## Escolha antes de pôr na árvore.
var app_id: int = 0
var room: AABB = AABB()

## O quadro em que a última porta se refez: uma por vez, entre todas.
static var _turn: int = -1
static var _frame_mesh: Mesh
static var _tag_mesh: Mesh

var _portraits: Array[Portrait] = []
var _tag: Node3D
var _tag_label: Label3D


func _ready() -> void:
	FriendRecents.changed.connect(set_process.bind(true))
	# Também traz o nome novo, e tenta de novo a foto que não veio.
	FriendsService.friends_changed.connect(set_process.bind(true))
	FriendsService.avatar_ready.connect(_on_avatar_ready)


## Só anda enquanto há algo para conferir. A porta sem ninguém não gasta a vez das outras.
func _process(_delta: float) -> void:
	if _turn == Engine.get_process_frames():
		return
	var friends := FriendRecents.friends_who_played(app_id)
	if not (friends.is_empty() and _portraits.is_empty()):
		_turn = Engine.get_process_frames()
		_show(friends)
	set_process(false)


## Acerta a parede com a lista. Quem continua é o mesmo nó: só muda de lugar, se preciso.
func _show(friends: Array[SteamFriend]) -> void:
	var before: Dictionary[String, Portrait] = {}
	for portrait in _portraits:
		before[portrait.steam_id] = portrait
	_portraits.clear()
	var places := arrange(mini(friends.size(), MAX_PORTRAITS), room)
	for i in places.size():
		var portrait: Portrait = before.get(friends[i].steam_id)
		if portrait == null:
			portrait = Portrait.new()
			add_child(portrait)
		before.erase(friends[i].steam_id)
		portrait.transform = places[i]
		portrait.dress(friends[i])
		_portraits.append(portrait)
	for portrait: Portrait in before.values():
		portrait.queue_free()
	_show_more(friends.size() - places.size())


## A plaquinha "+N", pendurada embaixo dos quadros.
func _show_more(count: int) -> void:
	if _tag == null and count > 0:
		_tag = _piece(self, _tag_wood(), null)
		_tag.transform = tag_place(room)
		_tag_label = _text(_tag, TAG_PIXEL, Vector3(0.0, 0.0, TAG.z + 0.002))
	if _tag != null:
		_tag.visible = count > 0
		_tag_label.text = "+%d" % count


func _on_avatar_ready(steam_id: String, texture: Texture2D) -> void:
	for portrait in _portraits:
		if portrait.steam_id == steam_id:
			portrait.set_photo(texture)


# --- O arranjo (contas puras) -----------------------------------------------------

## Os três cabem em triângulo? Senão, vão em coluna.
static func _is_wide(space: AABB) -> bool:
	return space.size.x >= CARD.x * 2.0 + GAP + MARGIN * 2.0


## A escala que faz caber a parede cheia (três e o "+N"). É a mesma com um retrato só: quem já
## está na parede não muda de tamanho quando chega outro.
static func _scale(space: AABB) -> float:
	var columns := 2 if _is_wide(space) else 1
	var rows := 2 if _is_wide(space) else MAX_PORTRAITS
	var full := Vector2(columns, rows) * Vector2(CARD.x + GAP, CARD.y + GAP) - Vector2(GAP, -TAG.y)
	var free := Vector2(space.size.x, space.size.y) - Vector2.ONE * MARGIN * 2.0
	return minf(MAX_SCALE, minf(free.x / full.x, free.y / full.y))


## O lugar de cada quadro: a origem é o meio das costas dele, encostado na parede.
static func arrange(count: int, space: AABB) -> Array[Transform3D]:
	var spots: Array[Vector2] = []
	var step := Vector2(CARD.x + GAP, CARD.y + GAP)
	if _is_wide(space) and count == 2:
		spots = [Vector2(-0.5, 0.0) * step, Vector2(0.5, 0.0) * step]
	elif _is_wide(space) and count == 3:
		spots = [Vector2(0.0, 0.5) * step, Vector2(-0.5, -0.5) * step, Vector2(0.5, -0.5) * step]
	else:
		for i in count:
			spots.append(Vector2(0.0, (count - 1) / 2.0 - i) * step)
	var places: Array[Transform3D] = []
	for i in count:
		places.append(_on_wall(spots[i], TILT[i], space))
	return places


static func tag_place(space: AABB) -> Transform3D:
	var rows := 2 if _is_wide(space) else MAX_PORTRAITS
	return _on_wall(Vector2(0.0, -(CARD.y + GAP) * rows / 2.0 - TAG.y / 2.0), 0.0, space)


## "spot" é a partir do meio dos quadros, que fica acima do meio do espaço: embaixo vai o "+N".
static func _on_wall(spot: Vector2, tilt: float, space: AABB) -> Transform3D:
	var size := _scale(space)
	var middle := space.get_center() + Vector3(spot.x, spot.y + (TAG.y + GAP) / 2.0, 0.0) * size
	return Transform3D(Basis(Vector3.BACK, tilt).scaled(Vector3.ONE * size), Vector3(middle.x, middle.y, space.position.z))


## O nome cortado com "…" para caber no quadro. Corta entre letras inteiras: um emoji ou uma
## letra com acento à parte pode ter vários códigos.
static func fit_name(friend_name: String) -> String:
	var text := friend_name.strip_escapes().strip_edges()
	if _name_width(text) <= PHOTO:
		return text
	var ends := TextServerManager.get_primary_interface().string_get_character_breaks(text)
	for i in range(ends.size() - 1, -1, -1):
		var cut := text.left(ends[i]).strip_edges(false, true) + "…"
		if _name_width(cut) <= PHOTO:
			return cut
	return "…"


static func _name_width(text: String) -> float:
	return HubFonts.TEXT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x * NAME_PIXEL


static func initial(friend_name: String) -> String:
	var text := friend_name.strip_escapes().strip_edges()
	if text.is_empty():
		return "?"
	return text.left(TextServerManager.get_primary_interface().string_get_character_breaks(text)[0]).to_upper()


# --- As peças ---------------------------------------------------------------------

## O quadro de um amigo.
class Portrait extends Node3D:
	var steam_id: String = ""
	var _photo: MeshInstance3D
	var _material: StandardMaterial3D
	var _name: Label3D
	var _initial: Label3D

	func _init() -> void:
		FriendTrace._piece(self, FriendTrace._frame(), null)
		_material = StandardMaterial3D.new()
		_material.roughness = 0.6
		_material.emission_energy_multiplier = PHOTO_GLOW
		_material.emission_enabled = true
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE * PHOTO
		_photo = FriendTrace._piece(self, quad, _material)
		_photo.position = Vector3(0.0, (CARD.y - PHOTO) / 2.0 - RIM, CARD.z - RIM_DEPTH + 0.001)
		_photo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var foot := _photo.position.y - PHOTO / 2.0
		_name = FriendTrace._text(self, NAME_PIXEL, Vector3(0.0, (foot - CARD.y / 2.0) / 2.0, CARD.z + 0.001))
		_initial = FriendTrace._text(self, INITIAL_PIXEL, _photo.position + Vector3(0.0, 0.0, 0.002))

	## Veste o quadro com a ficha de agora. Só mexe no que mudou.
	func dress(friend: SteamFriend) -> void:
		if steam_id != friend.steam_id:
			steam_id = friend.steam_id
			set_photo(null)
		_name.text = FriendTrace.fit_name(friend.name)
		_initial.text = FriendTrace.initial(friend.name)
		if _material.albedo_texture == null and friend.has_custom_avatar():
			set_photo(FriendsService.get_avatar(friend))

	## null = sem foto: um fundo liso, da cor da pessoa, com a inicial.
	func set_photo(texture: Texture2D) -> void:
		var plain := FriendTrace.plain_color(steam_id)
		_material.albedo_texture = texture
		_material.albedo_color = Color.WHITE if texture != null else plain
		_material.emission_texture = texture
		_material.emission = Color.BLACK if texture != null else plain
		_initial.visible = texture == null


## A cor de quem não tem foto (a ficha usa a mesma).
static func plain_color(friend_id: String) -> Color:
	return Color.from_hsv(absi(hash(friend_id)) % 360 / 360.0, 0.45, 0.42)


static func _piece(parent: Node3D, mesh: Mesh, material: Material) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = material
	piece.visibility_range_end = SEEN_FROM
	parent.add_child(piece)
	return piece


static func _text(parent: Node3D, pixel: float, at: Vector3) -> Label3D:
	var label := Label3D.new()
	label.font = HubFonts.TEXT
	label.font_size = FONT_SIZE
	label.pixel_size = pixel
	label.outline_size = 0
	label.modulate = TEXT_COLOR
	label.double_sided = false
	label.position = at
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label.visibility_range_end = READ_FROM
	parent.add_child(label)
	return label


## A moldura: o fundo, e a borda que sai dele em volta da foto e do nome.
static func _frame() -> Mesh:
	if _frame_mesh == null:
		var back := CARD.z - RIM_DEPTH
		var boxes: Array[AABB] = [AABB(Vector3(-CARD.x / 2.0, -CARD.y / 2.0, 0.0), Vector3(CARD.x, CARD.y, back))]
		var foot := CARD.y - RIM * 2.0 - PHOTO  # a madeira do nome, embaixo da foto
		for side: float in [-1.0, 1.0]:
			boxes.append(AABB(Vector3(side * (CARD.x - RIM) / 2.0 - RIM / 2.0, -CARD.y / 2.0, back), Vector3(RIM, CARD.y, RIM_DEPTH)))
		boxes.append(AABB(Vector3(-PHOTO / 2.0, CARD.y / 2.0 - RIM, back), Vector3(PHOTO, RIM, RIM_DEPTH)))
		boxes.append(AABB(Vector3(-PHOTO / 2.0, -CARD.y / 2.0, back), Vector3(PHOTO, foot + RIM, RIM_DEPTH)))
		_frame_mesh = _wood(boxes)
	return _frame_mesh


static func _tag_wood() -> Mesh:
	if _tag_mesh == null:
		_tag_mesh = _wood([AABB(Vector3(-TAG.x / 2.0, -TAG.y / 2.0, 0.0), TAG)])
	return _tag_mesh


## Caixas de madeira numa malha só, uma vez para todas as portas.
static func _wood(boxes: Array[AABB]) -> Mesh:
	var material := StandardMaterial3D.new()
	material.albedo_texture = WOOD_ALBEDO
	material.albedo_color = WOOD_COLOR
	material.normal_enabled = true
	material.normal_texture = WOOD_NORMAL
	material.roughness = 0.75
	material.uv1_triplanar = true  # projetada pela peça: caixa não tem coordenada em metros
	material.uv1_scale = Vector3.ONE * 2.5
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(material)
	for box in boxes:
		var cube := BoxMesh.new()
		cube.size = box.size
		tool.append_from(cube, 0, Transform3D(Basis.IDENTITY, box.get_center()))
	return tool.commit()
