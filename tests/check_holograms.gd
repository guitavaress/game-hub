extends SceneTree
## Teste dos hologramas dos amigos (P2.19; o personagem sorteado e o modelo que chega depois, 25.8).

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
## A frente do corpo (+Z) vista pelo osso da cabeça no descanso, para saber para onde ela aponta.
var _head_front: Vector3 = Vector3.BACK


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	_npc_script = load("res://components/friend_npc/friend_npc.gd")
	load("res://tests/quiet_friends.gd").install(root)  # sem os amigos de verdade
	_forget_friends()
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
		await _arrive(npc)
		var avatars := root.get_node("Avatars")
		_check("%s: o personagem sorteado dele" % npc.friend.name,
			npc._body._shown.key == avatars.recipe_for_friend(npc.friend.steam_id).body and npc._body._shown.key != AvatarSpec.CLASSIC)
		var skeleton: Skeleton3D = npc._body.get_skeleton()
		var height: float = _bone(skeleton, AvatarClips.HEAD_TOP).y - npc._figure.global_position.y
		var player: AnimationPlayer = npc._body.get_animation_player()
		print("   %s: %s | altura %.2f m | animação '%s'" % [npc.friend.name, npc._body._shown.key, height, player.current_animation])
		_check("%s na altura do personagem" % npc.friend.name, absf(height - npc._body.height) < 0.01)
		_check("%s respirando (a pose parada dele, em loop)" % npc.friend.name, player.is_playing()
			and player.current_animation == _npc_script.idle_for(npc.friend.steam_id)
			and player.get_animation(player.current_animation).loop_mode == Animation.LOOP_LINEAR)
		_check("%s: as cores do personagem, com o holograma por cima e sem sombra" % npc.friend.name,
			npc._body.visible and _is_hologram(npc))
		# Olhando para +Z do nó: o braço esquerdo fica à esquerda de quem olha de frente.
		var forward: Vector3 = (_bone(skeleton, AvatarClips.LEFT_UPPER_ARM)
				- _bone(skeleton, AvatarClips.RIGHT_UPPER_ARM)).cross(Vector3.UP).normalized()
		_check("%s de frente para o +Z do projetor" % npc.friend.name, forward.dot(npc.global_basis.z.normalized()) > 0.95)
		var plate = npc._plate  # sem tipo: a classe usa autoloads
		var labels: Array[Node] = npc.find_children("*", "Label3D", true, false)
		_check("%s: uma plaquinha só, com o nome e o estado" % npc.friend.name, plate != null and labels.size() == 2
			and labels.all(func(l: Label3D) -> bool: return l.get_parent() == plate and l.outline_size == 0))
		_check("%s: a placa e os textos esmaecem perto dos 5 m" % npc.friend.name,
			plate.get_children().all(_has_label_fade))
		_check("%s: a plaquinha, a colisão e o olhar na altura dele" % npc.friend.name, _fits(npc))
		_check("%s: a foto só na plaquinha, nada no rosto" % npc.friend.name,
			npc.find_children("*", "Sprite3D", true, false).all(func(n: Node) -> bool: return n.get_parent() == plate))
		_check("%s: a mira continua mostrando nome e estado" % npc.friend.name,
			npc.get_look_label() == "%s — %s" % [npc.friend.name, npc.friend.status_text()])
	var ana = npcs.filter(func(n) -> bool: return n.friend.name == "Ana")[0]
	_check("avatar padrão ('?') não aparece", not ana._plate._photo.visible and not ana.friend.has_custom_avatar())
	var caio = npcs.filter(func(n) -> bool: return n.friend.name == "Caio")[0]
	_check("avatar próprio é reconhecido", caio.friend.has_custom_avatar())

	await _check_life(ana, caio)
	await _check_cold_model()
	await _check_far()
	_forget_friends()

	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


## Os amigos com vida (24.13): pose parada, olhar e aceno.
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
	var skeleton: Skeleton3D = ana._body.get_skeleton()
	_head_front = (skeleton.global_transform * skeleton.get_bone_global_rest(skeleton.find_bone(AvatarClips.HEAD))).basis \
			.orthonormalized().inverse() * ana._body.global_basis.orthonormalized() * Vector3.BACK
	skeleton.skeleton_updated.connect(_record.bind(ana))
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
	print("   de costas: giro %.0f° | acenos %d | olhar a %.0f° do jogador" % [
			rad_to_deg(ana._turn), waves, rad_to_deg(_seen_aim)])
	_check("quem chega por trás: o amigo se vira para ele (%.0f°)" % rad_to_deg(ana._turn), absf(absf(ana._turn) - PI) < deg_to_rad(15.0))
	_check("e acena uma vez, já de frente (%.0f° do alvo)" % rad_to_deg(PI - absf(wave_turn)),
			waves == 1 and PI - absf(wave_turn) < _npc_script.WAVE_ANGLE + deg_to_rad(5.0))
	_check("a cabeça olha para o jogador, e não para a câmera", ana._gazing and _seen_aim < deg_to_rad(25.0))
	_check("só a figura gira: o nó, a base e o rótulo ficam", ana.rotation == Vector3.ZERO
			and is_equal_approx(ana._figure.rotation.y, ana._turn))
	# Sem IK dos pés: nenhum modificador de pernas no corpo do holograma.
	_check("os pés não usam IK", not ana._body.get_skeleton().get_children().any(func(n: Node) -> bool:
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
## jogador e o maior salto da cabeça de um quadro para o outro.
func _record(npc: Node3D) -> void:
	var front := _head_forward(npc)
	var yaw := atan2(front.x, front.z)
	if _last_yaw != INF:
		_max_jump = maxf(_max_jump, absf(wrapf(yaw - _last_yaw, -PI, PI)))
	_last_yaw = yaw
	var to_player: Vector3 = npc._player.global_position - npc.global_position if is_instance_valid(npc._player) else front
	_seen_aim = absf(Vector2(front.x, front.z).normalized().angle_to(Vector2(to_player.x, to_player.z).normalized()))


## Para onde a cabeça aponta agora, no chão (já com o olhar).
func _head_forward(npc: Node3D) -> Vector3:
	var skeleton: Skeleton3D = npc._body.get_skeleton()
	var pose := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(AvatarClips.HEAD))
	var forward := pose.basis * _head_front
	forward.y = 0.0
	return forward.normalized()


## O MODELO CHEGA DEPOIS (25.1, revisão): a figura nasce com o esqueleto emprestado e troca. E a
## escolha do amigo, que vem de um encontro, troca o corpo com o hub rodando.
func _check_cold_model() -> void:
	print("== o modelo que chega depois ==")
	var friend := SteamFriend.new()
	friend.steam_id = "76561190000000003"
	friend.name = "Bia"
	friend.status = SteamFriend.Status.ONLINE
	var model: GDScript = load("res://components/avatar/avatar_model.gd")
	var wanted: String = root.get_node("Avatars").recipe_for_friend(friend.steam_id).body
	_check("o personagem dela ainda não está na memória (%s)" % wanted, wanted != "cutesaurus" and model.at_hand(wanted) == null)
	var npc = _npc_script.new()
	npc.friend = friend
	npc.position = Vector3(0.0, 50.0, 0.0)
	root.add_child(npc)
	_check("enquanto carrega, a figura não aparece", not npc._figure.visible)
	var borrowed: Skeleton3D = npc._body.get_skeleton()
	# Sai da árvore bem na espera da vez (a praça escondida) e volta: o corpo ainda chega.
	root.remove_child(npc)
	for i in 8:
		await process_frame
	root.add_child(npc)
	await _arrive(npc)
	var skeleton: Skeleton3D = npc._body.get_skeleton()
	var player: AnimationPlayer = npc._body.get_animation_player()
	_check("chegou: o corpo é outro, visível e com o holograma", skeleton != borrowed and npc._figure.visible and _is_hologram(npc))
	_check("respirando na pose dela", player.is_playing() and player.current_animation == _npc_script.idle_for(friend.steam_id))
	_check("sem braços em T (a mão abaixo do ombro)", _hand_down(skeleton))
	_check("a plaquinha, a colisão e o olhar na altura dela", _fits(npc))

	# A escolha do amigo: outro personagem, mais baixo, sem recriar o nó.
	root.get_node("FriendsService")._friend_ids = PackedStringArray([friend.steam_id])
	var chosen := AvatarSpec.new()
	chosen.body = "cutesaurus"
	root.get_node("Avatars").remember_friend(friend.steam_id, chosen.to_dict())
	await _arrive(npc)
	skeleton = npc._body.get_skeleton()
	_check("friend_changed troca o corpo", npc._body._shown.key == "cutesaurus" and _is_hologram(npc))
	_check("e a altura acompanha", npc._body.height < 1.6 and _fits(npc))
	_check("o aceno continua valendo no corpo novo", _waves(npc))

	# O jeito de andar (25.20): a pose parada é a do jeito, no mesmo corpo; com 0, a de sempre.
	chosen.walk = 3
	root.get_node("Avatars").remember_friend(friend.steam_id, chosen.to_dict())
	_check("o jeito feliz muda a pose parada, mesmo no meio do aceno, sem remontar o corpo", npc._body.get_skeleton() == skeleton
			and npc._body._still_clip == AvatarClips.IDLE_HAPPY)
	for i in 240:
		if npc._body.get_animation_player().current_animation == AvatarClips.IDLE_HAPPY:
			break
		await process_frame
	_check("e é ela que toca", npc._body.get_animation_player().current_animation == AvatarClips.IDLE_HAPPY)
	var newborn = _npc_script.new()
	newborn.friend = friend
	newborn.position = Vector3(5.0, 50.0, 0.0)
	root.add_child(newborn)
	_check("um holograma novo dele já nasce nela", newborn._body.get_animation_player().current_animation == AvatarClips.IDLE_HAPPY)
	newborn.queue_free()
	chosen.walk = 0
	root.get_node("Avatars").remember_friend(friend.steam_id, chosen.to_dict())
	_check("de volta ao normal: a pose sorteada pelo id", npc._body.get_animation_player().current_animation == _npc_script.idle_for(friend.steam_id))
	var stands := range(4).map(func(walk: int) -> StringName: return _npc_script.idle_for(friend.steam_id, walk))
	_check("cada jeito com a sua pose %s" % str(stands), stands == [_npc_script.idle_for(friend.steam_id),
			AvatarClips.IDLE_RELAXED, AvatarClips.IDLE_FORMAL, AvatarClips.IDLE_HAPPY])
	npc.queue_free()
	root.get_node("FriendsService")._friend_ids = PackedStringArray()


func _waves(npc: Node3D) -> bool:
	npc._body.play_gesture(AvatarGestures.WAVE)
	var ok: bool = npc._body.get_gesture() == AvatarGestures.WAVE
	npc._body.stop_gesture()
	return ok


## O CORPO LONGE GASTA POUCO: longe da câmera a animação para (já na pose), e volta de perto.
func _check_far() -> void:
	print("== longe da câmera ==")
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.current = true
	camera.global_position = Vector3(0.0, 50.0, 100.0)
	var friend := SteamFriend.new()
	friend.steam_id = "76561190000000004"
	friend.name = "Davi"
	var npc = _npc_script.new()
	npc.friend = friend
	npc.position = Vector3(0.0, 50.0, 0.0)
	root.add_child(npc)
	await process_frame
	var player: AnimationPlayer = npc._body.get_animation_player()
	_check("a 100 m a animação para", not player.active)
	await _arrive(npc)
	await _wait(0.2)
	_check("o modelo que chega longe fica na pose, e não em T", not player.active and _hand_down(npc._body.get_skeleton()))
	camera.global_position = Vector3(0.0, 51.6, 3.0)
	await _wait(0.2)
	_check("de perto, respira de novo", player.active and player.is_playing())
	npc.queue_free()
	camera.queue_free()


## As escolhas de amigos guardadas no user:// da bateria passam de um teste para outro.
func _forget_friends() -> void:
	var avatars := root.get_node("Avatars")
	avatars._friends.clear()
	DirAccess.remove_absolute(avatars.folder.path_join(avatars.FRIENDS_FILE))


## Espera o personagem pedido chegar (até 10 s).
func _arrive(npc: Node3D) -> void:
	var limit := Time.get_ticks_msec() + 10000
	while (not npc._figure.visible or npc._body._shown.key != npc._body._wanted) and Time.get_ticks_msec() < limit:
		await process_frame
	for i in 3:
		await process_frame


func _bone(skeleton: Skeleton3D, bone_name: StringName) -> Vector3:
	return (skeleton.global_transform * skeleton.get_bone_global_rest(skeleton.find_bone(bone_name))).origin


## A mão esquerda saiu do lugar do descanso (em T)? É o que mostra que a pose foi aplicada.
func _hand_down(skeleton: Skeleton3D) -> bool:
	var hand := skeleton.find_bone(AvatarClips.LEFT_HAND)
	var away := skeleton.get_bone_global_pose(hand).origin.distance_to(skeleton.get_bone_global_rest(hand).origin)
	var moved := away * skeleton.global_basis.get_scale().y
	print("   mão a %.2f m do descanso" % moved)
	return moved > 0.15


func _is_hologram(npc: Node3D) -> bool:
	for mesh: MeshInstance3D in npc._body.get_meshes():
		var over := mesh.material_overlay as ShaderMaterial
		if mesh.material_override != null or over == null or over.shader != _npc_script.HOLOGRAM_SHADER \
				or mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			return false
	return true


## A colisão, a plaquinha e os olhos na altura do personagem de agora.
func _fits(npc: Node3D) -> bool:
	var top: float = _npc_script.FIGURE_BASE + npc._body.height
	return is_equal_approx(npc._collision.shape.height, top) and is_equal_approx(npc._collision.position.y, top / 2.0) \
			and is_equal_approx(npc._plate.position.y, top + _npc_script.PLATE_GAP) \
			and npc._gaze_height > _npc_script.FIGURE_BASE + 1.3 and npc._gaze_height < top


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
