class_name MapView
extends Control
## Desenha a PLANTA do mundo vista de cima (Fase 8.5), a partir do que o mundo
## publica no grupo "world_map" (get_map_data). Serve ao minimapa (segue o
## jogador, perto) e ao mapa grande (mostra tudo). Norte para cima.
##
## Só usa _draw (nenhum nó por prédio): custo quase zero. Redesenha poucas
## vezes por segundo (REFRESH_SECONDS), e não a cada quadro.

signal refreshed

const REFRESH_SECONDS: float = 0.2
const BACKGROUND: Color = Color(0.05, 0.055, 0.07, 0.86)
## A praça: cor de pedra clara, diferente de qualquer bairro (o cinza é do
## bairro "Outros"), com o chafariz no meio.
const PLAZA_COLOR: Color = Color(0.86, 0.80, 0.68, 0.9)
const FOUNTAIN_COLOR: Color = Color(0.35, 0.62, 0.85)
## A estrela (28.4): o campo até a borda, a mata depois dela e as ruas.
const FIELD_COLOR: Color = Color(0.20, 0.30, 0.19, 0.92)
const EDGE_COLOR: Color = Color(0.09, 0.15, 0.10, 1.0)
const EDGE_PIXELS: float = 3.0
const STREET_COLOR: Color = Color(0.47, 0.48, 0.51)
const STREET_MIN_PIXELS: float = 2.0
## O nome de uma ponta: em maiúsculas e mais apagado que o de um bairro.
const TIP_COLOR: Color = Color(0.93, 0.88, 0.74)
const TIP_SIZE: int = 12
const LABEL_COLOR: Color = Color("F2F4F7")
const LABEL_OUTLINE: Color = Color(0, 0, 0, 0.9)
const BORDER_COLOR: Color = Color(1, 1, 1, 0.18)
const PLAYER_COLOR: Color = Color("FFFFFF")
const AREA_ALPHA: float = 0.85
## O chão do bairro que mora fora da grade: a mesma cor, bem mais fraca.
const PLACE_ALPHA: float = 0.34
## O bairro fora da grade (26.9): o caminho (a largura em metros, e o mínimo em
## pixels) e o ponto de cada casa (px, do meio à beirada). Ele é quadrado: o redondo é
## a estação do metrô, que tem a mesma cor.
const PATH_COLOR: Color = Color(0.93, 0.89, 0.80, 0.95)
const PATH_METERS: float = 5.0
const PATH_MIN_PIXELS: float = 2.5
const HOUSE_HALF: float = 3.5
const HOUSE_RING: float = 1.8
const HOUSE_DARK: Color = Color(0.06, 0.07, 0.10)
## Um nome que cairia em cima de outro desce esta altura (px).
const LABEL_STEP: float = 16.0
const LABEL_SIZE: int = 14
## A foto de um amigo (px de diâmetro): no mapa grande e no minimapa. Quem cairia em cima de
## outro entra no mesmo grupo: até tantos rostos lado a lado, e "+N" para o resto.
const FACE: float = 26.0
const FACE_SMALL: float = 14.0
const FACES: int = 3
const FACE_OVERLAP: float = 0.7
const FACE_SIDES: int = 24
const INITIAL_COLOR: Color = Color("F2F4F7")

## true = o centro acompanha o jogador, com "pixels_per_meter"; false = o mapa
## inteiro cabe no controle.
var follow_player: bool = true
var pixels_per_meter: float = 1.4
## Escreve o nome dos bairros em cima deles.
var show_labels: bool = false
## Escreve embaixo o nome do bairro onde o jogador está.
var show_area_name: bool = false

var _center: Vector2 = Vector2.ZERO
var _scale: float = 1.0
var _elapsed: float = 0.0
var _data: Dictionary = {}
var _area_name: String = ""
var _heading: float = 0.0
var _player_xz: Vector2 = Vector2.ZERO
## O jogador está em casa: a casa fica longe da planta, então no lugar da seta
## o mapa escreve "Você está em casa".
var _indoors: bool = false
var _target: Dictionary = {"visible": false}
## Os grupos de amigos a desenhar: {"at": Vector2 (px), "friends": Array[Dictionary]}.
var _pins: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	process_mode = Node.PROCESS_MODE_ALWAYS  # o mapa grande desenha com o jogo pausado
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS  # a foto pequena não serrilha


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= REFRESH_SECONDS and is_visible_in_tree():
		_elapsed = 0.0
		refresh()


## Lê o estado (jogador, destino, planta) e redesenha.
func refresh() -> void:
	var map := get_tree().get_first_node_in_group("world_map")
	_data = map.get_map_data() if map != null else {}
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null:
		_player_xz = Vector2(player.global_position.x, player.global_position.z)
		_heading = deg_to_rad(Compass.bearing_of(-player.global_basis.z))
		_area_name = map.area_name_at(player.global_position) if map != null else ""
		_indoors = player.has_method("is_indoors") and player.is_indoors()
	_target = _read_target()
	_layout()
	_group_friends()
	queue_redraw()
	refreshed.emit()


## Cor do primeiro marco deste tipo; branco enquanto os dados não chegaram.
func get_landmark_color(kind: String) -> Color:
	for landmark: Dictionary in _data.get("landmarks", []):
		if landmark["kind"] == kind:
			return landmark["color"]
	return PLAYER_COLOR


## A cor do bairro que mora fora da grade; transparente se não houver nenhum.
func get_place_color() -> Color:
	for area: Dictionary in _data.get("areas", []):
		if not (area["place"] as Dictionary).is_empty():
			return area["neon"]
	return Color.TRANSPARENT


func is_indoors() -> bool:
	return _indoors


func get_area_name() -> String:
	return _area_name


## Onde o jogador aparece, em pixels dentro do controle.
func get_player_pixel() -> Vector2:
	return to_pixel(_player_xz)


## O destino da busca: {"visible": bool, "pos": Vector2, "color": Color}.
func get_target_info() -> Dictionary:
	return _target


## Os grupos de amigos como são desenhados (veja _pins).
func get_friend_pins() -> Array[Dictionary]:
	return _pins


func get_face_size() -> float:
	return FACE_SMALL if follow_player else FACE


## Quantos rostos um grupo mostra: no minimapa, um só.
func get_faces_shown() -> int:
	return 1 if follow_player else FACES


## Junta quem ficaria um em cima do outro. O grupo fica onde está o primeiro dele, e quem está
## fora da vista (o minimapa) não aparece.
func _group_friends() -> void:
	_pins = []
	var face := get_face_size()
	for friend: Dictionary in _data.get("friends", []):
		var at := to_pixel(friend["pos"])
		if not Rect2(Vector2.ZERO, size).has_point(at):
			continue
		var near: Array = _pins.filter(func(pin: Dictionary) -> bool:
				return at.distance_to(pin["at"]) < face * (1.0 + 0.5 * (mini(pin["friends"].size(), get_faces_shown()) - 1)))
		if near.is_empty():
			_pins.append({"at": at, "friends": [friend]})
		else:
			near[0]["friends"].append(friend)


## O retângulo que os rostos de um grupo ocupam.
func _pin_rect(pin: Dictionary) -> Rect2:
	var face := get_face_size()
	var count := mini(pin["friends"].size(), get_faces_shown())
	var width := face * (1.0 + FACE_OVERLAP * (count - 1))
	return Rect2(pin["at"] - Vector2(width, face) / 2.0, Vector2(width, face))


## Uma foto redonda, com o contorno da cor do status. Sem foto, a cor e a inicial da pessoa
## (as mesmas do rastro na porta).
static func draw_face(canvas: CanvasItem, center: Vector2, radius: float, friend: Dictionary) -> void:
	canvas.draw_circle(center, radius + 1.0, Color.BLACK, true, -1.0, true)
	var photo: Texture2D = friend["photo"]
	if photo != null:
		var points := PackedVector2Array()
		var uvs := PackedVector2Array()
		for i: int in FACE_SIDES:
			var spoke := Vector2.from_angle(TAU * i / FACE_SIDES)
			points.append(center + spoke * radius)
			uvs.append(Vector2(0.5, 0.5) + spoke * 0.5)
		canvas.draw_colored_polygon(points, Color.WHITE, uvs, photo)
	else:
		canvas.draw_circle(center, radius, FriendTrace.plain_color(friend["id"]), true, -1.0, true)
		var font := HubFonts.TEXT
		var letter := FriendTrace.initial(friend["name"])
		var letter_size := maxi(roundi(radius * 1.25), 9)
		var width := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, letter_size).x
		canvas.draw_string(font, center + Vector2(-width / 2.0, letter_size * 0.36), letter,
				HORIZONTAL_ALIGNMENT_LEFT, -1, letter_size, INITIAL_COLOR)
	canvas.draw_arc(center, radius, 0.0, TAU, FACE_SIDES + 1, friend["color"], 1.5, true)


## O grupo: os rostos (o primeiro por cima), o "+N" e, se a faixa vai até um deles, um anel da
## cor dela.
func _draw_pin(pin: Dictionary, font: Font) -> void:
	var box := _pin_rect(pin)
	var radius := get_face_size() / 2.0
	var count := mini(pin["friends"].size(), get_faces_shown())
	if _is_target(pin):
		draw_rect(box.grow(3.0), _target["color"], false, 2.5)
	for i: int in range(count - 1, -1, -1):
		draw_face(self, Vector2(box.position.x + radius + i * get_face_size() * FACE_OVERLAP, pin["at"].y),
				radius, pin["friends"][i])
	var extra: int = pin["friends"].size() - count
	if extra > 0:
		var text := "+%d" % extra
		var text_size := 10 if follow_player else 13
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x
		var tag := Rect2(box.end.x - 3.0, box.end.y - text_size, width + 6.0, text_size + 3.0)
		draw_rect(tag, Color(0, 0, 0, 0.85))
		draw_string(font, tag.position + Vector2(3.0, text_size), text, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, LABEL_COLOR)


## A faixa vai até alguém deste grupo? Aí o losango daria em cima do rosto.
func _is_target(pin: Dictionary) -> bool:
	return _target.get("visible", false) and to_pixel(_target["pos"]).distance_to(pin["at"]) < get_face_size()


func to_pixel(world: Vector2) -> Vector2:
	return size / 2.0 + (world - _center) * _scale


func get_scale_pixels() -> float:
	return _scale


func _layout() -> void:
	if follow_player or _data.is_empty():
		_scale = pixels_per_meter
		_center = _player_xz
	else:
		var extent: Rect2 = _data["extent"]
		_scale = minf(size.x / maxf(extent.size.x, 1.0), size.y / maxf(extent.size.y, 1.0)) * 0.94
		_center = extent.get_center()


func _read_target() -> Dictionary:
	for guide in get_tree().get_nodes_in_group("route_guide"):
		if guide.has_method("has_route") and guide.has_route():
			var spot: Vector3 = guide.get_target_position()
			return {"visible": true, "pos": Vector2(spot.x, spot.z), "color": guide.get_target_color()}
	return {"visible": false}


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACKGROUND)
	if _data.is_empty():
		return
	var gap: float = _data.get("gap", 0.0)
	var font := get_theme_default_font()
	var labels: Array[Dictionary] = []

	_draw_ground()
	var plaza_px := _pixel_rect(_data["plaza"])
	draw_circle(plaza_px.get_center(), plaza_px.size.x / 2.0, PLAZA_COLOR, true, -1.0, true)
	draw_circle(plaza_px.get_center(), maxf(plaza_px.size.x * 0.08, 2.0), FOUNTAIN_COLOR, true, -1.0, true)
	if show_labels:
		labels.append({"text": "Praça", "center": plaza_px.get_center() + Vector2(0.0, plaza_px.size.y * 0.3)})
		for tip: Dictionary in _data["tips"]:
			labels.append({"text": String(tip["name"]).to_upper(), "center": to_pixel(tip["gate"]), "is_tip": true})
	for area: Dictionary in _data["areas"]:
		var color: Color = area["color"]
		color.a = AREA_ALPHA
		var mean := Vector2.ZERO
		for rect: Rect2 in area["rects"]:
			draw_rect(_pixel_rect(rect.grow(-gap / 2.0)), color)
			mean += rect.get_center()
		var place: Dictionary = area["place"]
		if not place.is_empty():
			_draw_place(place, area)
			if show_labels:
				# Entre o caminho e a borda do lugar: fora das casas e do castelo.
				var ground: Rect2 = place["area"]
				labels.append({"text": String(area["name"]).split(" e ")[0],
						"center": to_pixel(ground.get_center() - Vector2(ground.size.x * 0.34, 0.0))})
		elif show_labels and not (area["rects"] as Array).is_empty():
			# O nome vai no quarteirão do bairro mais perto do meio dele (assim
			# nunca cai em cima de outro bairro).
			mean /= float((area["rects"] as Array).size())
			var label_rect: Rect2 = area["rects"][0]
			for rect: Rect2 in area["rects"]:
				if rect.get_center().distance_to(mean) < label_rect.get_center().distance_to(mean):
					label_rect = rect
			# Texto claro com contorno escuro: lê bem em cima de qualquer cor de bairro.
			labels.append({"text": String(area["name"]).split(" e ")[0], "center": _pixel_rect(label_rect).get_center()})
	for landmark: Dictionary in _data["landmarks"]:
		var at := to_pixel(landmark["pos"])
		# A casa pode morar fora do mapa (23.2: a cabana no pé da trilha): o
		# marco dela fica na borda do mapa, como o jogador, e não some.
		if landmark["kind"] == "home":
			at = _clamp_to_view(at)
		draw_symbol(self, landmark["kind"], at, landmark["color"])
		if show_labels and not follow_player and landmark["kind"] == "trilha":
			var text: String = landmark["name"]
			var half_width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x / 2.0
			# Do lado, e não embaixo: embaixo está o castelo.
			var center: Vector2 = (at + Vector2(half_width + 14.0, 0.0)).clamp(
				Vector2(half_width + 4.0, 14.0), size - Vector2(half_width + 4.0, 14.0))
			labels.append({"text": text, "center": center})

	if _target.get("visible", false) and not _pins.any(_is_target):
		var at := _clamp_to_view(to_pixel(_target["pos"]))
		var color: Color = _target["color"]
		draw_colored_polygon(PackedVector2Array([at + Vector2(0, -8), at + Vector2(7, 0), at + Vector2(0, 8), at + Vector2(-7, 0)]), color)
		draw_polyline(PackedVector2Array([at + Vector2(0, -8), at + Vector2(7, 0), at + Vector2(0, 8), at + Vector2(-7, 0), at + Vector2(0, -8)]), Color.BLACK, 1.5)

	for pin: Dictionary in _pins:
		_draw_pin(pin, font)

	if _indoors:
		_draw_home_banner(font)
	else:
		# O jogador: uma seta branca virada para onde ele olha.
		var me := _clamp_to_view(to_pixel(_player_xz))
		draw_symbol(self, "player", me, PLAYER_COLOR, _heading)

	draw_rect(Rect2(Vector2.ZERO, size), BORDER_COLOR, false, 1.0)
	if show_area_name and not _area_name.is_empty():
		var width := font.get_string_size(_area_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		draw_rect(Rect2(0.0, size.y - 22.0, size.x, 22.0), Color(0, 0, 0, 0.55))
		draw_string(font, Vector2((size.x - width) / 2.0, size.y - 7.0), _area_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("DDE2EA"))
	# Os nomes ficam por cima de todas as áreas e símbolos da planta.
	var taken: Array[Rect2] = []
	for pin: Dictionary in _pins:
		taken.append(_pin_rect(pin))
	for label: Dictionary in labels:
		var text_size: int = TIP_SIZE if label.has("is_tip") else LABEL_SIZE
		var width := font.get_string_size(label["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x
		var box := Rect2(label["center"] - Vector2(width, LABEL_STEP) / 2.0, Vector2(width, LABEL_STEP - 1.0))
		while taken.any(func(other: Rect2) -> bool: return other.intersects(box)):
			box.position.y += LABEL_STEP
		taken.append(box)
		_draw_label(font, label["text"], box.position + Vector2(width, LABEL_STEP) / 2.0, text_size,
				TIP_COLOR if label.has("is_tip") else LABEL_COLOR)


## O chão da estrela: o campo, a borda dele e as ruas.
func _draw_ground() -> void:
	var edge := PackedVector2Array()
	for point: Vector2 in _data["edge"]:
		edge.append(to_pixel(point))
	if not edge.is_empty():
		draw_colored_polygon(edge, FIELD_COLOR)
		edge.append(edge[0])
		draw_polyline(edge, EDGE_COLOR, EDGE_PIXELS, true)
	for street: Dictionary in _data["streets"]:
		var line := PackedVector2Array()
		for point: Vector2 in street["line"]:
			line.append(to_pixel(point))
		var width := maxf(street["width"] * _scale, STREET_MIN_PIXELS)
		draw_polyline(line, STREET_COLOR, width)
		for end: Vector2 in [line[0], line[-1]]:
			draw_circle(end, width / 2.0, STREET_COLOR)  # sem falha nas esquinas


## O bairro que mora fora da grade: o chão dele, o caminho, o castelo e um ponto por
## casa de jogo, cheio na acesa e vazado na apagada.
func _draw_place(place: Dictionary, area: Dictionary) -> void:
	draw_rect(_pixel_rect(place["area"]), Color(area["color"], PLACE_ALPHA))
	var path := PackedVector2Array()
	for point: Vector2 in place["path"]:
		path.append(to_pixel(point))
	draw_polyline(path, PATH_COLOR, maxf(PATH_METERS * _scale, PATH_MIN_PIXELS), true)
	draw_symbol(self, "castelo", to_pixel(place["castle"]), area["neon"])
	for house: Dictionary in place["houses"]:
		draw_symbol(self, "casa_acesa" if house["lit"] else "casa_apagada", to_pixel(house["pos"]), area["neon"])


## O castelo: um muro com três dentes em cima.
static func _draw_castle(canvas: CanvasItem, at: Vector2, color: Color) -> void:
	var wall := PackedVector2Array([at + Vector2(-8, 7), at + Vector2(-8, -7), at + Vector2(-4, -7), at + Vector2(-4, -3),
			at + Vector2(-2, -3), at + Vector2(-2, -7), at + Vector2(2, -7), at + Vector2(2, -3), at + Vector2(4, -3),
			at + Vector2(4, -7), at + Vector2(8, -7), at + Vector2(8, 7)])
	canvas.draw_colored_polygon(wall, color)
	wall.append(wall[0])
	canvas.draw_polyline(wall, Color.BLACK, 1.5)


## Marco da casa: uma casinha (telhado e paredes) com contorno escuro, maior
## que as bolinhas das estações.
static func _draw_house(canvas: CanvasItem, at: Vector2, color: Color) -> void:
	var house := PackedVector2Array([at + Vector2(0, -8), at + Vector2(7, -1), at + Vector2(5, -1),
			at + Vector2(5, 6), at + Vector2(-5, 6), at + Vector2(-5, -1), at + Vector2(-7, -1)])
	canvas.draw_colored_polygon(house, color)
	house.append(house[0])
	canvas.draw_polyline(house, Color.BLACK, 1.5)


## Mesmos símbolos na planta e na legenda; as coordenadas são locais ao controle.
## Chame apenas durante o desenho do controle recebido.
static func draw_symbol(canvas: CanvasItem, kind: String, at: Vector2, color: Color, heading: float = 0.0) -> void:
	if kind == "home":
		_draw_house(canvas, at, color)
	elif kind == "player":
		var forward := Vector2(sin(heading), -cos(heading))
		var side := Vector2(-forward.y, forward.x)
		var arrow := PackedVector2Array([at + forward * 9.0, at - forward * 6.0 + side * 6.0,
			at - forward * 3.0, at - forward * 6.0 - side * 6.0])
		canvas.draw_colored_polygon(arrow, color)
		arrow.append(arrow[0])
		canvas.draw_polyline(arrow, Color.BLACK, 1.5)
	elif kind == "trilha":
		var peak := PackedVector2Array([at + Vector2(0, -7), at + Vector2(7, 5), at + Vector2(-7, 5)])
		canvas.draw_colored_polygon(peak, color)
		peak.append(peak[0])
		canvas.draw_polyline(peak, Color.BLACK, 1.5)
	elif kind == "castelo":
		_draw_castle(canvas, at, color)
	elif kind in ["casa_acesa", "casa_apagada"]:
		# A diferença é o miolo, e não a cor: lê-se também sem distinguir cores.
		var spot := Rect2(at, Vector2.ZERO)
		canvas.draw_rect(spot.grow(HOUSE_HALF + 1.0), Color.BLACK)
		canvas.draw_rect(spot.grow(HOUSE_HALF), color)
		if kind == "casa_apagada":
			canvas.draw_rect(spot.grow(HOUSE_HALF - HOUSE_RING), HOUSE_DARK)
	else:
		var radius: float = 6.0 if kind == "marco" else 5.0
		canvas.draw_circle(at, radius, Color.BLACK)
		canvas.draw_circle(at, radius - 1.5, color)


## Faixa "Você está em casa" no alto do mapa (no lugar da seta).
func _draw_home_banner(font: Font) -> void:
	var text := "Você está em casa"
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var box := Rect2((size.x - width) / 2.0 - 12.0, 10.0, width + 24.0, 28.0)
	draw_rect(box, Color(0, 0, 0, 0.7))
	draw_rect(box, PLAYER_COLOR, false, 1.0)
	draw_string(font, Vector2(box.position.x + 12.0, box.position.y + 20.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, PLAYER_COLOR)


## Nome centrado no ponto, em texto claro com contorno.
func _draw_label(font: Font, text: String, center: Vector2, text_size: int, color: Color) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x
	var at := center + Vector2(-width / 2.0, 5.0)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, 4, LABEL_OUTLINE)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, color)


func _pixel_rect(world: Rect2) -> Rect2:
	return Rect2(to_pixel(world.position), world.size * _scale)


func _clamp_to_view(point: Vector2) -> Vector2:
	return point.clamp(Vector2(8.0, 8.0), size - Vector2(8.0, 8.0))
