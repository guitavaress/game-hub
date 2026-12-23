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
var _seen_turn: float = 0.0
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
		var labels := npc.find_children("*", "Label3D", true, false)
		_check("%s: nome e status sem contorno, com fade perto dos 5 m" % npc.friend.name,
			labels.size() == 2 and labels.all(func(l: Label3D) -> bool:
				return l.outline_size == 0 and _has_label_fade(l)))
		var plates: Array[Node] = npc.get_children().filter(func(n: Node) -> bool:
			return n is MeshInstance3D and n.mesh is QuadMesh)
		_check("%s: placa acompanha o fade dos textos" % npc.friend.name,
			plates.size() == 1 and _has_label_fade(plates[0]))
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

	# Sem ninguém por perto: o corpo não olha nem acena.
	ana._show_avatar(ImageTexture.create_from_image(Image.create(8, 8, false, Image.FORMAT_RGBA8)))  # uma foto de mentira
	ana._skeleton.skeleton_updated.connect(_record.bind(ana))
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.current = true
	camera.global_position = ana.global_position + ana.global_basis.z * 30.0 + Vector3.UP * 1.6
	await _wait(0.3)
	_check("de longe a cabeça não olha", not ana._gazing and ana._body.get_gesture() == AvatarGestures.NONE)

	# De perto, ao lado (1,5 m): a cabeça vira, e acena uma vez.
	var side := ana.global_basis.x * 1.5 + ana.global_basis.z * 1.0
	camera.global_position = ana.global_position + side + Vector3.UP * 1.6
	var waves := 0
	var was: int = AvatarGestures.NONE
	for i in 60:
		await _wait(0.03)
		var now: int = ana._body.get_gesture()
		if now == AvatarGestures.WAVE and was != AvatarGestures.WAVE:
			waves += 1
		was = now
	# Acenando, o braço e a cabeça são do gesto; a cabeça olha depois que ele acaba.
	for i in 200:
		if ana._body.get_gestures().shown == AvatarGestures.NONE:
			break
		await _wait(0.03)
	await _wait(1.0)
	var turn := _seen_turn
	print("   cabeça virada %.0f° | acenos %d | foto a %.1f cm do ponto" % [rad_to_deg(turn), waves, _seen_gap * 100.0])
	_check("de perto a cabeça olha para o jogador", ana._gazing and turn > deg_to_rad(20.0))
	_check("acena uma vez por aproximação", waves == 1)
	_check("a foto fica a até 2 cm da cabeça, virando com ela", ana._avatar.visible and _seen_gap < 0.02)
	# Sem IK dos pés: nenhum modificador de pernas no corpo do holograma.
	_check("os pés não usam IK", not ana._skeleton.get_children().any(func(n: Node) -> bool:
			return n.name == &"Legs"))

	# Aproximar de novo sem ter saído de perto não acena outra vez.
	camera.global_position = ana.global_position + ana.global_basis.x * 2.5 + ana.global_basis.z * 1.0 + Vector3.UP * 1.6
	await _wait(0.3)
	_check("ainda perto: sem novo aceno", ana._body.get_gesture() != AvatarGestures.WAVE)

	# Atrás do amigo (fora do cone): ele olha para a frente em vez de perseguir.
	camera.global_position = ana.global_position - ana.global_basis.z * 2.0 + Vector3.UP * 1.6
	await _wait(1.5)
	_check("quem passa por trás não é perseguido (olhar desligado)", not ana._gazing)

	# Longe e de volta: aceno de novo.
	camera.global_position = ana.global_position + ana.global_basis.z * 30.0 + Vector3.UP * 1.6
	await _wait(0.3)
	camera.global_position = ana.global_position + ana.global_basis.z * 2.0 + Vector3.UP * 1.6
	await _wait(0.3)
	_check("depois de se afastar, acena de novo", ana._body.get_gesture() == AvatarGestures.WAVE)
	# E quando vai embora, a cabeça volta devagar e o olhar desliga de verdade.
	camera.global_position = ana.global_position + ana.global_basis.z * 30.0 + Vector3.UP * 1.6
	await _wait(2.0)
	_check("a cabeça volta e o olhar desliga", not ana._gazing)
	camera.queue_free()


## Anota, a cada quadro do esqueleto, quanto (rad) a cabeça está virada em relação à frente do
## amigo, e a distância (m) entre a foto e o ponto à frente da cabeça onde ela devia estar.
func _record(npc: Node3D) -> void:
	var head: Transform3D = npc._skeleton.global_transform * npc._skeleton.get_bone_global_pose(npc._head_bone)
	var front: Vector3 = npc.head_forward()
	_seen_turn = absf(Vector2(npc.global_basis.z.x, npc.global_basis.z.z).normalized().angle_to(Vector2(front.x, front.z).normalized()))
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
