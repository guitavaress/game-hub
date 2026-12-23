extends SceneTree
## Teste dos hologramas com forma humana (P2.19).

const SUMMARIES_JSON := """{"response":{"players":[
 {"steamid":"76561190000000001","personaname":"Ana","personastate":1,"gameid":"2379780","avatarmedium":"https://avatars.steamstatic.com/fef49e7fa7e1997310d705b2a6158ff8dc1cdfeb_medium.jpg"},
 {"steamid":"76561190000000009","personaname":"Caio","personastate":1,"avatarmedium":"https://avatars.steamstatic.com/0123456789abcdef0123456789abcdef01234567_medium.jpg"}
]}}"""

var failures := 0
## O script do FriendNpc, carregado só depois dos autoloads (citar a classe aqui pararia a compilação).
var _npc_script: GDScript
## O que o esqueleto do amigo mostrou no último quadro, lido DEPOIS dos modificadores (só ali o osso é o final).
var _seen_aim: float = 0.0
var _max_jump: float = 0.0
var _last_yaw: float = INF
var _seen_gap: float = 0.0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	_npc_script = load("res://components/friend_npc/friend_npc.gd")
	load("res://tests/quiet_friends.gd").install(root)  # sem os amigos de verdade
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	var fs = root.get_node("FriendsService")
	var typed: Array[SteamFriend] = []
	typed.assign(fs.parse_players(JSON.parse_string(SUMMARIES_JSON)))
	fs._set_friends(typed)
	for i in 10:
		await process_frame

	var npcs := root.find_children("*", "FriendNpc", true, false)
	print("   hologramas: ", npcs.size())
	_check("dois hologramas (porta do Balatro e praça)", npcs.size() == 2)
	for npc in npcs:
		var skeleton: Skeleton3D = npc._skeleton
		var top: Vector3 = (skeleton.global_transform * skeleton.get_bone_global_rest(skeleton.find_bone(AvatarClips.HEAD_TOP))).origin
		var height: float = top.y - npc._figure.global_position.y
		var player: AnimationPlayer = npc.find_children("*", "AnimationPlayer", true, false)[0]
		print("   %s: altura %.2f m | animação '%s' | avatar visível %s" % [npc.friend.name, height,
			player.current_animation, npc._avatar.visible])
		_check("%s com ~1,8 m" % npc.friend.name, absf(height - AvatarBody.DEFAULT_HEIGHT) < 0.01)
		_check("%s respirando (a pose parada dele, em loop)" % npc.friend.name, player.is_playing()
			and player.current_animation == _npc_script.idle_for(npc.friend.steam_id)
			and player.get_animation(player.current_animation).loop_mode == Animation.LOOP_LINEAR)
		# Olhando para +Z do nó: o braço esquerdo fica à esquerda de quem olha de frente.
		var left: Vector3 = (skeleton.global_transform * skeleton.get_bone_global_rest(skeleton.find_bone(AvatarClips.LEFT_UPPER_ARM))).origin
		var right: Vector3 = (skeleton.global_transform * skeleton.get_bone_global_rest(skeleton.find_bone(AvatarClips.RIGHT_UPPER_ARM))).origin
		var forward: Vector3 = (left - right).cross(Vector3.UP).normalized()
		_check("%s de frente para o +Z do projetor" % npc.friend.name, forward.dot(npc.global_basis.z.normalized()) > 0.95)
		var plate = npc._plate  # sem tipo: a classe usa autoloads
		var labels: Array[Node] = npc.find_children("*", "Label3D", true, false)
		_check("%s: uma plaquinha só, com o nome e o estado" % npc.friend.name, plate != null and labels.size() == 2
			and labels.all(func(l: Label3D) -> bool: return l.get_parent() == plate and l.outline_size == 0))
		_check("%s: a placa e os textos esmaecem perto dos 5 m" % npc.friend.name,
			plate.get_children().all(_has_label_fade))
		_check("%s: a plaquinha fica acima da cabeça" % npc.friend.name,
			plate.position.y > _npc_script.TOTAL_HEIGHT)
		_check("%s: a mira continua mostrando nome e estado" % npc.friend.name,
			npc.get_look_label() == "%s — %s" % [npc.friend.name, npc.friend.status_text()])
	var ana = npcs.filter(func(n) -> bool: return n.friend.name == "Ana")[0]
	_check("avatar padrão ('?') não aparece", not ana._avatar.visible and not ana.friend.has_custom_avatar())
	var caio = npcs.filter(func(n) -> bool: return n.friend.name == "Caio")[0]
	_check("avatar próprio é reconhecido", caio.friend.has_custom_avatar())

	await _check_life(ana, caio)

	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


## Os amigos com vida (24.13): pose parada, olhar, aceno e o rosto na cabeça.
func _check_life(ana: Node3D, caio: Node3D) -> void:
	# A pose parada: varia por amigo e é a mesma a cada abertura (só depende do id).
	var ana_idle: StringName = ana._body.get_animation_player().current_animation
	var caio_idle: StringName = caio._body.get_animation_player().current_animation
	_check("dois amigos com poses paradas diferentes (%s, %s)" % [ana_idle, caio_idle], ana_idle != caio_idle)
	_check("a pose é a mesma a cada abertura", _npc_script.idle_for(ana.friend.steam_id) == ana_idle
			and _npc_script.idle_for(ana.friend.steam_id) == _npc_script.idle_for(ana.friend.steam_id))
	var seen := {}
	for i in 40:
		seen[_npc_script.idle_for("7656119000000%04d" % i)] = true
	_check("o sorteio usa as quatro poses", seen.size() == _npc_script.IDLES.size())

	# O jogador de verdade (o grupo "player"); a câmera é só uma distração: o amigo olha para ELE.
	var player: Node3D = root.get_tree().get_first_node_in_group("player")
	ana._show_avatar(ImageTexture.create_from_image(Image.create(8, 8, false, Image.FORMAT_RGBA8)))  # uma foto de mentira
	ana._skeleton.skeleton_updated.connect(_record.bind(ana))
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.current = true
	_put(camera, ana, Vector3(0.0, 1.6, 2.0))  # a câmera colada nele...
	_put(player, ana, Vector3(0.0, 0.0, 30.0))  # ...e o jogador longe
	await _wait(0.5)
	_check("câmera perto e jogador longe: não olha para a câmera",
			not ana._gazing and ana._body.get_gesture() == AvatarGestures.NONE and ana._turn == 0.0)

	# Chega por TRÁS (o jeito da praça: o amigo olha para o chafariz): vira, olha e acena uma vez.
	_put(camera, ana, Vector3(0.0, 1.6, 30.0))  # a câmera longe, como na 3ª pessoa
	_put(player, ana, Vector3(0.0, 0.0, -2.5))
	var waves := 0
	var was: int = AvatarGestures.NONE
	var wave_turn := 0.0
	for i in 150:
		await _wait(0.03)
		var now: int = ana._body.get_gesture()
		if now == AvatarGestures.WAVE and was != AvatarGestures.WAVE:
			waves += 1
			wave_turn = ana._turn
		was = now
	for i in 200:
		if ana._body.get_gestures().shown == AvatarGestures.NONE:
			break
		await _wait(0.03)
	await _wait(1.0)
	print("   de costas: giro %.0f° | acenos %d | olhar a %.0f° do jogador | foto a %.1f cm do ponto" % [
			rad_to_deg(ana._turn), waves, rad_to_deg(_seen_aim), _seen_gap * 100.0])
	_check("quem chega por trás: o amigo se vira para ele (%.0f°)" % rad_to_deg(ana._turn), absf(absf(ana._turn) - PI) < deg_to_rad(15.0))
	_check("e acena uma vez, já de frente (%.0f° do alvo)" % rad_to_deg(PI - absf(wave_turn)),
			waves == 1 and PI - absf(wave_turn) < _npc_script.WAVE_ANGLE + deg_to_rad(5.0))
	_check("a cabeça olha para o jogador, e não para a câmera", ana._gazing and _seen_aim < deg_to_rad(25.0))
	_check("a foto fica a até 2 cm da cabeça, virando com ela", ana._avatar.visible and _seen_gap < 0.02)
	_check("só a figura gira: o nó, a base e o rótulo ficam", ana.rotation == Vector3.ZERO
			and is_equal_approx(ana._figure.rotation.y, ana._turn))
	# Sem IK dos pés: nenhum modificador de pernas no corpo do holograma.
	_check("os pés não usam IK", not ana._skeleton.get_children().any(func(n: Node) -> bool:
			return n.name == &"Legs"))

	# Parado na frente, conversando (mexendo menos de 50°): ele não gira a cada passo.
	var held: float = ana._turn
	for deg in [-20.0, 20.0, -30.0, 30.0]:
		_put(player, ana, Basis(Vector3.UP, ana._turn + deg_to_rad(deg)) * Vector3.BACK * 2.0)
		await _wait(0.4)
	_check("quem conversa na frente não o faz girar", is_equal_approx(ana._turn, held))

	# A volta inteira em torno dele: a cabeça nunca salta, o corpo acompanha, nenhum aceno novo.
	_max_jump = 0.0
	for k in 73:
		_put(player, ana, Basis(Vector3.UP, deg_to_rad(5.0 * k)) * Vector3.BACK * 2.5)
		await _wait(0.06)
	await _wait(0.8)
	print("   volta inteira: maior salto da cabeça %.1f° por quadro | olhar a %.0f° | acenos %d" % [
			rad_to_deg(_max_jump), rad_to_deg(_seen_aim), waves])
	_check("a cabeça nunca salta (até 25° por quadro)", _max_jump < deg_to_rad(25.0))
	_check("de volta ao começo, a cabeça ainda olha para ele", _seen_aim < deg_to_rad(25.0))
	_check("sem novo aceno durante a volta", ana._body.get_gesture() != AvatarGestures.WAVE)

	# Afastou-se: ele volta devagar à frente de origem, e o olhar desliga de verdade.
	_put(player, ana, Vector3(0.0, 0.0, 30.0))
	await _wait(0.5)
	_check("afastando-se, ele ainda está voltando (devagar)", ana._turn != 0.0 or not ana._gazing)
	await _wait(3.0)
	_check("de volta à frente de origem, olhar desligado", ana._turn == 0.0 and not ana._gazing
			and ana._figure.rotation.y == 0.0)
	# E ao chegar de novo, acena de novo.
	_put(player, ana, Vector3(0.0, 0.0, 2.5))
	await _wait(1.5)
	_check("depois de se afastar, acena de novo", ana._body.get_gesture() == AvatarGestures.WAVE)
	_put(player, ana, Vector3(0.0, 0.0, 30.0))
	camera.queue_free()


## Põe um nó (o jogador, a câmera) neste ponto do espaço do amigo (que não gira: só a figura gira).
func _put(node: Node3D, npc: Node3D, offset: Vector3) -> void:
	var at: Vector3 = npc.global_position + npc.global_basis * offset
	if node is Camera3D:
		node.global_position = at
	else:
		node.teleport_to(Transform3D(Basis.IDENTITY, at))


## Anota, a cada quadro do esqueleto (lido DEPOIS dos modificadores): o ângulo entre a cabeça e o
## jogador, o maior salto da cabeça de um quadro para o outro, e a distância (m) entre a foto e
## o ponto à frente da cabeça onde ela devia estar.
func _record(npc: Node3D) -> void:
	var head: Transform3D = npc._skeleton.global_transform * npc._skeleton.get_bone_global_pose(npc._head_bone)
	var front: Vector3 = npc.head_forward()
	var yaw := atan2(front.x, front.z)
	if _last_yaw != INF:
		_max_jump = maxf(_max_jump, absf(wrapf(yaw - _last_yaw, -PI, PI)))
	_last_yaw = yaw
	var to_player: Vector3 = npc._player.global_position - npc.global_position if is_instance_valid(npc._player) else front
	_seen_aim = absf(Vector2(front.x, front.z).normalized().angle_to(Vector2(to_player.x, to_player.z).normalized()))
	_seen_gap = npc._avatar.global_position.distance_to(head.origin + front * _npc_script.AVATAR_FORWARD)


## Espera de verdade (o teste não roda com tempo fixo).
func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _has_label_fade(geometry: GeometryInstance3D) -> bool:
	return is_equal_approx(geometry.visibility_range_end, 5.0) \
			and is_equal_approx(geometry.visibility_range_end_margin, 1.0) \
			and geometry.visibility_range_fade_mode == GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
