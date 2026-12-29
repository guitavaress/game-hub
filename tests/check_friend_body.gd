extends SceneTree
## Teste do corpo dos amigos (Fase 27.1; o personagem sorteado e o modelo que chega depois, 25.8):
##   - corpo sólido, com os pés no chão, sem nada por cima, e com a plaquinha a 8 m;
##   - sombra na Alta e na Média, e não na Leve, também ao trocar no menu e no meio do esmaecer;
##   - aparece e some aos poucos: no meio um do outro, e com o personagem ainda carregando;
##   - a lista que chega igual não recria ninguém, e a ficha nova muda a plaquinha na hora;
##   - dois amigos não usam o mesmo personagem;
##   - de perto, ele se vira, olha e acena; mais longe, ou fora da tela, a pose muda menos vezes.
## Guarda o config.cfg antes e o devolve no fim (troca a qualidade).
## Roda com --fixed-fps 60 (o run_tests.sh já passa): o peso do PC não muda o que se vê.

const CONFIG := "user://config.cfg"
const STEP := 0.05

const SUMMARIES_JSON := """{"response":{"players":[
 {"steamid":"76561190000000001","personaname":"Ana","personastate":1,"gameid":"2379780","avatarmedium":"https://avatars.steamstatic.com/fef49e7fa7e1997310d705b2a6158ff8dc1cdfeb_medium.jpg"},
 {"steamid":"76561190000000009","personaname":"Caio","personastate":1,"avatarmedium":"https://avatars.steamstatic.com/0123456789abcdef0123456789abcdef01234567_medium.jpg"}
]}}"""

const At := preload("res://tests/friends_at.gd")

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
	var backup := FileAccess.get_file_as_string(CONFIG)
	await process_frame
	_npc_script = load("res://components/friend_npc/friend_npc.gd")
	root.get_node("AppConfig").set_quality("alta")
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
	At.stand(self, typed[1].steam_id)  # o passeio é do check_friend_walk
	for i in 10:
		await process_frame

	var npcs := root.find_children("*", "FriendNpc", true, false)
	_check("dois amigos (porta do Balatro e praça)", npcs.size() == 2)
	for i in 3:
		await physics_frame
	for npc in npcs:
		await _arrive(npc)
		_check("%s: pisa no piso, e não dentro dele (%.3f m)" % [npc.friend.name, _above_floor(npc)], absf(_above_floor(npc)) < 0.005)
		var avatars := root.get_node("Avatars")
		_check("%s: o personagem sorteado dele" % npc.friend.name,
			npc._body._shown.key == avatars.recipe_for_friend(npc.friend.steam_id).body and npc._body._shown.key != AvatarSpec.CLASSIC)
		var skeleton: Skeleton3D = npc._body.get_skeleton()
		var height: float = _bone(skeleton, AvatarClips.HEAD_TOP).y - npc._figure.global_position.y
		var player: AnimationPlayer = npc._body.get_animation_player()
		print("   %s: %s | altura %.2f m | animação '%s'" % [npc.friend.name, npc._body._shown.key, height, player.current_animation])
		_check("%s na altura do personagem" % npc.friend.name, absf(height - npc._body.height) < 0.01)
		# (Quem passeia tem pernas de andar, e parado fica na pose do jeito de andar dele.)
		var strolls: bool = npc.is_strolling()
		_check("%s respirando (a pose parada dele, em loop)" % npc.friend.name, strolls == (npc.friend.name == "Caio") and (strolls or player.is_playing()
			and player.current_animation == _npc_script.idle_for(npc.friend.steam_id)
			and player.get_animation(player.current_animation).loop_mode == Animation.LOOP_LINEAR))
		_check("%s: corpo sólido, com sombra e nada por cima" % npc.friend.name, npc._body.is_visible_in_tree() and _is_solid(npc))
		_check("%s: só o corpo e a plaquinha, sem disco, anel nem zumbido" % npc.friend.name, _only_body_and_plate(npc))
		var foot: float = _bone(skeleton, AvatarClips.LEFT_TOE_TIP).y - npc.global_position.y
		_check("%s: os pés no chão (%.3f m)" % [npc.friend.name, foot], absf(foot) < 0.04 and npc._figure.position == Vector3.ZERO)
		# Olhando para +Z do nó: o braço esquerdo fica à esquerda de quem olha de frente.
		var forward: Vector3 = (_bone(skeleton, AvatarClips.LEFT_UPPER_ARM)
				- _bone(skeleton, AvatarClips.RIGHT_UPPER_ARM)).cross(Vector3.UP).normalized()
		_check("%s de frente para o +Z do nó" % npc.friend.name, forward.dot(npc.global_basis.z.normalized()) > 0.95)
		var plate = npc._plate  # sem tipo: a classe usa autoloads
		var labels: Array[Node] = npc.find_children("*", "Label3D", true, false)
		_check("%s: uma plaquinha só, com o nome e o estado" % npc.friend.name, plate != null and labels.size() == 2
			and labels.all(func(l: Label3D) -> bool: return l.get_parent() == plate and l.outline_size == 0))
		_check("%s: a placa e os textos esmaecem perto dos 8 m" % npc.friend.name,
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

	await _check_same_list(typed)
	await _check_life(ana)
	await _check_strolling()
	await _check_cold_model()
	await _check_far()
	await _check_shadow()
	await _check_fade()
	await _check_fade_loading()
	await _check_fade_built()
	_check_cast()
	await _check_cast_in_the_world(fs)
	_forget_friends()

	var file := FileAccess.open(CONFIG, FileAccess.WRITE)
	file.store_string(backup)
	file.close()

	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


## Os amigos com vida (24.13): pose parada, olhar e aceno.
func _check_life(ana: Node3D) -> void:
	# A pose parada: varia por amigo e é a mesma a cada abertura (só depende do id).
	var ana_idle: StringName = ana._body.get_animation_player().current_animation
	_check("a pose é a mesma a cada abertura", _npc_script.idle_for(ana.friend.steam_id) == ana_idle
			and _npc_script.idle_for(ana.friend.steam_id) == _npc_script.idle_for(ana.friend.steam_id))
	var seen := {}
	for i in 40:
		seen[_npc_script.idle_for("7656119000000%04d" % i)] = true
	_check("o sorteio usa as quatro poses", seen.size() == _npc_script.IDLES.size())

	var stands: Basis = ana.global_basis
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
	_check("só a figura gira: o nó, a base e o rótulo ficam", ana.global_basis.is_equal_approx(stands)
			and is_equal_approx(ana._figure.rotation.y, ana._turn))
	# Sem IK dos pés: nenhum modificador de pernas no corpo de quem está parado.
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

	# Do lado dele, e depois longe: ele volta devagar à frente de origem, e o olhar desliga de verdade.
	_put(player, ana, Vector3(2.5, 0.0, 0.0))
	await _wait(1.0)
	_put(player, ana, Vector3(0.0, 0.0, 30.0))
	await _wait(0.1)
	_check("afastando-se, ele ainda está voltando (devagar)", absf(ana._turn) > deg_to_rad(30.0) and ana._gazing)
	await _wait(3.0)
	_check("de volta à frente de origem, olhar desligado", ana._turn == 0.0 and not ana._gazing
			and ana._figure.rotation.y == 0.0)
	# E ao chegar de novo, acena de novo.
	_put(player, ana, Vector3(0.0, 0.0, 2.5))
	await _wait(1.5)
	_check("depois de se afastar, acena de novo", ana._body.get_gesture() == AvatarGestures.WAVE)
	_put(player, ana, Vector3(0.0, 0.0, 30.0))
	camera.queue_free()


## ANDANDO E SENTADO (27.5): os pés não patinam, ele acena uma vez sem parar nem se virar, e senta.
func _check_strolling() -> void:
	print("== andando e sentado ==")
	var player: Node3D = root.get_tree().get_first_node_in_group("player")
	var npc := _new_friend("76561190000000031", "human")
	await _arrive(npc)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.current = true
	player.set_physics_process(false)
	const PACE := 1.25
	var skeleton: Skeleton3D = npc._body.get_skeleton()
	# Reto por 8 s; você aparece ao lado dele no meio do caminho.
	var at := npc.global_position
	var feet: Array[StringName] = [AvatarClips.LEFT_TOES, AvatarClips.RIGHT_TOES, AvatarClips.RIGHT_HAND, AvatarClips.HIPS]
	# O osso final só existe dentro do aviso do esqueleto.
	var spots: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	var note := func() -> void:
		for bone: int in feet.size():
			spots[bone] = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(feet[bone])).origin
	skeleton.skeleton_updated.connect(note)
	var last: Array[Vector3] = spots.duplicate()
	var slides: Array[float] = []
	var waves := 0
	var was: int = AvatarGestures.NONE
	var turned := 0.0
	var hand := 0.0
	var felt := 0.0
	player.global_position = at + Vector3(0.0, 0.0, 60.0)
	var time := 0.0
	while time < 8.0:
		await process_frame
		var delta: float = npc.get_process_delta_time()
		time += delta
		var down := 0 if spots[0].y < spots[1].y else 1
		if time > 1.0 and time < 4.0 and delta > 0.0 and spots[down].y - at.y < 0.02:
			slides.append(Vector2(spots[down].x - last[down].x, spots[down].z - last[down].z).length() / delta)
		last = spots.duplicate()
		var now: int = npc._body.get_gesture()
		waves += 1 if now == AvatarGestures.WAVE and was != AvatarGestures.WAVE else 0
		was = now
		turned = maxf(turned, absf(npc._turn))
		at.z += PACE * delta
		npc.pose(Transform3D(Basis.IDENTITY, at), Vector3(0.0, 0.0, PACE), 0.0, 0.0, true)
		camera.global_position = at + Vector3(2.5, 1.5, 2.0)
		if time < 4.0:
			felt = npc._body._motion.travel().length()
		if time >= 4.0:
			player.global_position = at + Vector3(1.6, 0.0, 2.2)
			hand = maxf(hand, spots[2].y - at.y)
	slides.sort()
	var slide: float = slides[slides.size() / 2] if not slides.is_empty() else INF
	_check("o pé de apoio fica no chão (%.2f m/s, para %.2f de passo, em %d quadros)" % [slide, PACE, slides.size()], slide < PACE * 0.25)
	_check("e as pernas andam no passo do corpo (%.2f m/s)" % felt, absf(felt - PACE) < 0.1)
	_check("acena uma vez, com a mão no alto (%d, %.2f m), sem parar nem se virar" % [waves, hand], waves == 1 and hand > 1.2
			and turned == 0.0)
	_check("e olha para você", npc._gazing)

	# A pose no ritmo da distância (Fase 27.12): só a dos mais longe, ou fora da tela, e só com quadros de sobra.
	# Um corpo que só conta as poses que lhe pedem, e com quanto tempo; quem decide é o do amigo.
	var counting := GDScript.new()
	counting.source_code = "extends \"res://components/avatar/avatar_body.gd\"\nvar poses: int = 0\nvar passed: float = 0.0\nfunc advance(delta: float) -> void:\n\tposes += 1\n\tpassed += delta\n"
	counting.reload()
	var counter: Node3D = counting.new()
	npc.get_parent().add_child(counter)
	counter.set_process(false)
	# [a quantos metros, virada para onde (graus, 0 = para ele), o tempo de um quadro, quantas poses em 40 quadros]
	for case: Array in [[5.0, 0.0, 1.0 / 144.0, 40], [20.0, 0.0, 1.0 / 144.0, 13], [34.0, 0.0, 1.0 / 144.0, 8],
			[20.0, 0.0, 1.0 / 60.0, 40], [20.0, 0.0, 0.25, 40], [5.0, 180.0, 1.0 / 144.0, 8], [2.0, 180.0, 1.0 / 144.0, 40]]:
		player.global_position = at + Vector3(0.0, 0.0, 20.0)
		camera.global_position = at + Vector3(0.0, 1.5, case[0])
		camera.global_rotation = Vector3(0.0, deg_to_rad(case[1]), 0.0)
		await _wait(1.0)  # o aceno e o olhar de antes acabam
		counter.pose_every = npc._body.pose_every
		counter._owed = 0.0
		counter.poses = 0
		counter.passed = 0.0
		for i in 40:
			counter._process(case[2])
		_check("a %.0f m, a %.0f graus, a %.0f FPS: %d poses em 40 quadros, e nenhum tempo perdido (%.3f s)" % [case[0], case[1], 1.0 / case[2], counter.poses, counter.passed],
				counter.poses == case[3] and absf(counter.passed + counter._owed - 40.0 * case[2]) < 0.0001)
	# As pernas na beira da tela contam como na tela: a 4 m, olhando o chão.
	camera.global_position = at + Vector3(0.0, 1.6, 4.0)
	camera.global_rotation = Vector3(deg_to_rad(-50.0), 0.0, 0.0)
	await _wait(0.2)
	_check("só as pernas na tela: a pose é a de todo quadro", npc._body.pose_every == 0.0)
	camera.global_rotation = Vector3.ZERO
	counter.queue_free()

	# Longe: ele continua andando, e só a pose descansa.
	camera.global_position = at + Vector3(0.0, 1.5, 80.0)
	player.global_position = at + Vector3(0.0, 0.0, 80.0)
	var limit := Time.get_ticks_msec() + 10000  # ele acaba o aceno e o olhar antes
	while npc._body.is_processing() and Time.get_ticks_msec() < limit:
		await process_frame
		at.z += PACE * npc.get_process_delta_time()
		camera.global_position = at + Vector3(0.0, 1.5, 80.0)
		npc.pose(Transform3D(Basis.IDENTITY, at), Vector3(0.0, 0.0, PACE), 0.0, 0.0, true)
	_check("longe da câmera, a pose descansa e ele segue", not npc._body.is_processing() and npc.global_position.is_equal_approx(at))

	# Sentado: a plaquinha desce com ele, e ele acena dali.
	camera.global_position = at + Vector3(0.5, 1.5, 3.0)
	await _wait(0.1)
	_check("e volta de perto", npc._body.is_processing())
	var stood: float = npc._plate.position.y
	npc.pose(Transform3D(Basis.IDENTITY, at), Vector3.ZERO, 1.0, 0.45)
	await _wait(0.8)
	var hips: float = spots[3].y - at.y
	_check("sentado: o quadril no assento (%.2f m) e a plaquinha mais baixa (%.2f)" % [hips, stood - npc._plate.position.y],
			hips < 0.75 and stood - npc._plate.position.y > 0.2)
	player.global_position = at + Vector3(0.6, 0.0, 2.2)
	waves = 0
	hand = 0.0
	was = AvatarGestures.NONE
	for i in 90:
		await _wait(0.03)
		var now: int = npc._body.get_gesture()
		waves += 1 if now == AvatarGestures.WAVE and was != AvatarGestures.WAVE else 0
		was = now
		hand = maxf(hand, spots[2].y - at.y)
	_check("sentado, acena uma vez com a mão no alto (%d, %.2f m) e continua sentado" % [waves, hand],
			waves == 1 and hand > 0.95 and npc._turn == 0.0 and spots[3].y - at.y < 0.75)
	player.set_physics_process(true)
	camera.queue_free()
	npc.free()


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
	_check("enquanto carrega, nada aparece: nem a figura, nem a plaquinha, nem a colisão", not npc._figure.visible
			and npc._collision.disabled and not npc._plate.shown and npc._plate._alpha == 0.0)
	var borrowed: Skeleton3D = npc._body.get_skeleton()
	# Sai da árvore bem na espera da vez (a praça escondida) e volta: o corpo ainda chega.
	root.remove_child(npc)
	for i in 8:
		await process_frame
	root.add_child(npc)
	await _arrive(npc)
	var skeleton: Skeleton3D = npc._body.get_skeleton()
	var player: AnimationPlayer = npc._body.get_animation_player()
	_check("chegou: o corpo é outro, visível e sólido", skeleton != borrowed and npc._figure.visible and _is_solid(npc))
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
	_check("friend_changed troca o corpo", npc._body._shown.key == "cutesaurus" and _is_solid(npc))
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
	_check("um corpo novo dele já nasce nela", newborn._body.get_animation_player().current_animation == AvatarClips.IDLE_HAPPY)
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
	await _arrive(npc)
	await _wait(0.2)
	var player: AnimationPlayer = npc._body.get_animation_player()
	_check("o modelo que chega longe fica na pose, e não em T", not player.active and _hand_down(npc._body.get_skeleton()))
	camera.global_position = Vector3(0.0, 51.6, 3.0)
	await _wait(0.2)
	_check("de perto, respira de novo", player.active and player.is_playing())
	npc.queue_free()
	camera.queue_free()


## A CONSULTA DE 60 EM 60 S: quem continua não pisca, e a ficha nova vale na hora.
func _check_same_list(friends: Array[SteamFriend]) -> void:
	print("== a lista que chega de novo ==")
	var fs := root.get_node("FriendsService")
	var before := [_npc_of("Ana"), _npc_of("Caio")]
	_check("a Ana na porta e o Caio na praça", At.nowhere(self) == [before[1]])
	# A Steam manda fichas novas (outros objetos) das mesmas pessoas.
	var again: Array[SteamFriend] = []
	again.assign(fs.parse_players(JSON.parse_string(SUMMARIES_JSON)))
	fs._set_friends(again)
	_check("lista igual: os mesmos corpos, inteiros, com a ficha nova", [_npc_of("Ana"), _npc_of("Caio")] == before
			and before.all(func(npc: Node) -> bool: return npc.get_alpha() == 1.0 and npc.friend in again and not npc.friend in friends))
	await process_frame
	_check("  e nenhum a mais no mundo", root.find_children("*", "FriendNpc", true, false).size() == 2)
	var caio: Node3D = before[1]
	var skeleton: Skeleton3D = caio._body.get_skeleton()
	again[1].status = SteamFriend.Status.AWAY
	fs._set_friends(again)
	_check("ficou ausente: a plaquinha muda na hora, no mesmo corpo", caio._plate._state_label.text == "Ausente"
			and caio._plate._state_label.modulate.is_equal_approx(_npc_script.STATUS_COLOR_AWAY)
			and caio.get_look_label() == "Caio — Ausente" and _npc_of("Caio") == caio and caio._body.get_skeleton() == skeleton)
	# O Caio sai: some aos poucos e só então deixa a árvore.
	fs._set_friends(again.filter(func(f: SteamFriend) -> bool: return f.name != "Caio"))
	_check("saiu: já não é da praça, mas ainda se vê", At.nowhere(self).is_empty() and is_instance_valid(caio) and caio.get_alpha() == 1.0)
	var lowest := 1.0
	var limit := Time.get_ticks_msec() + 5000
	while is_instance_valid(caio) and Time.get_ticks_msec() < limit:
		lowest = minf(lowest, caio.get_alpha())
		await process_frame
	_check("sumiu aos poucos e saiu do mundo", lowest < 0.3 and not is_instance_valid(caio))
	_check("a Ana nem percebeu", _npc_of("Ana") == before[0] and before[0].get_alpha() == 1.0)
	again[1].status = SteamFriend.Status.ONLINE
	fs._set_friends(again)
	await _arrive(_npc_of("Caio"))


func _npc_of(who: String) -> Node3D:
	for npc in root.find_children("*", "FriendNpc", true, false):
		if npc.friend.name == who:
			return npc
	return null


## A SOMBRA POR QUALIDADE, com o amigo já no mundo e trocada no menu.
func _check_shadow() -> void:
	print("== a sombra ==")
	var app := root.get_node("AppConfig")
	var npc := _new_friend("76561190000000021")
	await _arrive(npc)
	var seen: Array = []
	for level: String in ["leve", "media", "leve", "alta"]:
		app.set_quality(level)
		seen.append(_casts(npc))
	_check("trocando no menu: Leve sem, Média com, Leve sem, Alta com %s" % [seen], seen == [false, true, false, true] and _is_solid(npc))
	app.set_quality("leve")
	var low := _new_friend("76561190000000022")
	await _arrive(low)
	_check("quem chega na Leve já chega sem sombra, e sólido", _is_solid(low, false))
	# A escolha de avatar no meio: o modelo novo segue a regra.
	root.get_node("Avatars")._friends[low.friend.steam_id] = _recipe("human")
	root.get_node("Avatars").friend_changed.emit(low.friend.steam_id)
	await _arrive(low)
	_check("e o avatar que troca na Leve também", low._body._shown.key == "human" and _is_solid(low, false))
	# No meio do sumir, a Alta não traz de volta a sombra de quem quase não se vê.
	low.set_process(false)
	low.fade_out()
	while low.get_alpha() > 0.3:
		low._process(STEP)
	app.set_quality("alta")
	_check("trocar a qualidade em quem está sumindo: sem sombra abaixo da metade", not _casts(low))
	low.fade_in()
	while low.get_alpha() < 0.6:
		low._process(STEP)
	_check("  e ela volta com ele", _casts(low))
	npc.free()
	low.free()


## O ESMAECER, no relógio do teste.
func _check_fade() -> void:
	print("== aparecer e sumir ==")
	var npc := _new_friend("76561190000000023")
	await _loaded(npc)
	npc.set_process(false)
	var told: Array = []
	npc.faded.connect(func(shown: bool) -> void: told.append(shown))
	npc.fade_out()
	_run_fade(npc, 0.9)
	told.clear()
	npc.fade_in()
	var seen: Array = _run_fade(npc, 0.3)
	_check("no meio do caminho, meio visível (%.2f), sem sinal ainda" % npc.get_alpha(), absf(npc.get_alpha() - 0.5) < 0.1
			and told.is_empty() and _see_through(npc) and npc._figure.visible and not npc._collision.disabled)
	npc.fade_out()
	seen.append_array(_run_fade(npc, 0.15))
	_check("sumir no meio do aparecer: volta de onde estava (%.2f)" % npc.get_alpha(), npc.get_alpha() < 0.35 and npc.get_alpha() > 0.1)
	npc.fade_in()
	seen.append_array(_run_fade(npc, 0.9))
	_check("e aparecer no meio do sumir", npc.get_alpha() == 1.0 and _is_solid(npc))
	_check("nunca salta: no máximo um passo por quadro", _biggest_jump(seen) <= STEP / 0.6 + 0.001)
	_check("um sinal só, o do fim: apareceu %s" % [told], told == [true])
	npc.fade_out()
	_run_fade(npc, 0.9)
	_check("sumiu: nada para ver nem para bater, e o sinal %s" % [told], told == [true, false] and npc.get_alpha() == 0.0
			and not npc._figure.visible and npc._collision.disabled and not npc._plate.shown)
	npc.fade_out()
	_run_fade(npc, 0.1)
	_check("pedir de novo o que já é responde de novo", told == [true, false, false])
	npc.free()


## O pedido que chega COM O PERSONAGEM AINDA CARREGANDO.
func _check_fade_loading() -> void:
	print("== esmaecer com o personagem a caminho ==")
	var told: Array = []
	var npc := _new_friend("76561190000000024", "goodknight")
	npc.faded.connect(func(shown: bool) -> void: told.append(shown))
	_check("o personagem está a caminho", npc._dress_at >= 0 or npc._body.is_loading())
	npc.fade_out()
	npc._advance_fade(STEP)
	_check("sumir antes de chegar: acabou na hora, sem aparecer", told == [false] and npc.get_alpha() == 0.0)
	await _loaded(npc)
	await _wait(0.2)
	_check("o personagem chega, e ele continua sem aparecer", npc.get_alpha() == 0.0 and not npc._figure.visible)
	npc.free()

	told.clear()
	npc = _new_friend("76561190000000025", "chillpenguin")
	npc.faded.connect(func(shown: bool) -> void: told.append(shown))
	npc.fade_out()
	npc.fade_in()
	npc._advance_fade(STEP)
	_check("voltar atrás antes de chegar: espera por ele", told.is_empty() and npc.get_alpha() == 0.0)
	await _arrive(npc)
	await process_frame
	_check("e aparece quando chega", told == [true] and npc._body._shown.key == "chillpenguin" and _is_solid(npc))
	# Trocou de avatar enquanto some: o corpo novo entra com a mesma transparência.
	npc.set_process(false)
	npc.fade_out()
	_run_fade(npc, 0.25)
	root.get_node("Avatars")._friends[npc.friend.steam_id] = _recipe("cutesaurus")
	root.get_node("Avatars").friend_changed.emit(npc.friend.steam_id)
	await _loaded(npc)
	_check("trocar de avatar no meio: o corpo novo segue transparente", npc._body._shown.key == "cutesaurus" and _see_through(npc))
	_run_fade(npc, 0.6)
	_check("  e some como o outro", told == [true, false] and not npc._figure.visible)
	npc.free()


## A pessoa MONTADA (25.14) tem cabelo transparente: esmaecendo, ela marca a frente antes.
func _check_fade_built() -> void:
	print("== a pessoa montada ==")
	var avatars := root.get_node("Avatars")
	avatars._friends["76561190000000026"] = _recipe("woman")
	var npc := _new_friend("76561190000000026")
	await _loaded(npc)
	npc.set_process(false)
	npc.fade_in()
	_run_fade(npc, 0.9)
	_check("inteira: nada por cima", AvatarModel.is_built(npc._body._shown.key) and _is_solid(npc))
	npc.fade_out()
	_run_fade(npc, 0.2)
	_check("sumindo: todas as malhas marcam a frente", npc._body._shown.front != null and npc._body.get_meshes().all(
			func(mesh: MeshInstance3D) -> bool: return mesh.material_overlay == npc._body._shown.front))
	npc.free()


## QUEM É QUEM: a conta pura do Avatars, sem ninguém no mundo.
func _check_cast() -> void:
	print("== dois amigos não usam o mesmo personagem ==")
	var avatars := root.get_node("Avatars")
	avatars._friends.clear()
	var gallery: int = AvatarGallery.shared().characters.size() - 1  # sem o Clássico
	var ids := _ids(16)
	var cast: Dictionary[String, String] = avatars.cast_friends(ids)
	_check("16 amigos, 16 personagens (de %d)" % gallery, gallery == 16 and _different(cast) == 16 and not cast.values().has(AvatarSpec.CLASSIC))
	var upside: Array[String] = ids.duplicate()
	upside.reverse()
	_check("a mesma turma, em qualquer ordem, dá o mesmo", avatars.cast_friends(upside) == cast)
	var alone: Array = ids.map(func(id: String) -> String: return avatars.recipe_for_friend(id).body)
	_check("sozinho, cada um é a sua primeira opção", ids.all(func(id: String) -> bool:
			return avatars.cast_friends([id] as Array[String])[id] == avatars.recipe_for_friend(id).body))

	# Dois que tiram o mesmo personagem: o segundo fica com a sua segunda maior nota.
	var pair := _same_first_choice(ids, alone)
	var first: String = avatars.recipe_for_friend(pair[0]).body
	var both: Dictionary[String, String] = avatars.cast_friends(pair)
	_check("dois com a mesma primeira opção: um fica com ela, e o outro, com a segunda dele",
			both[pair[0]] == first and both[pair[1]] == _choices(pair[1])[1] and _choices(pair[1])[0] == first)
	var staying: Array[String] = [pair[1]]
	var left: Dictionary[String, String] = avatars.cast_friends(staying, both)
	_check("o primeiro saiu: o que ficou não troca de corpo na sua frente", left == {pair[1]: both[pair[1]]})
	var nobody: Array[String] = []
	_check("ele sai e volta: a primeira está livre, e é dele", avatars.cast_friends(staying, avatars.cast_friends(nobody, left))[pair[1]] == first)
	var late: Dictionary[String, String] = avatars.cast_friends(pair, left)
	_check("quem chega depois não tira o de quem está", late[pair[1]] == both[pair[1]] and _different(late) == 2)

	# O avatar de um encontro: nunca muda, e quem é sorteado desvia dele, venha antes ou depois na lista.
	var service := root.get_node("FriendsService")
	service._friend_ids = PackedStringArray([ids[15]])
	avatars.remember_friend(ids[15], _recipe(cast[ids[0]]))
	var met: Dictionary[String, String] = avatars.cast_friends(ids)
	_check("o avatar do encontro vale, e os outros desviam dele", met[ids[15]] == cast[ids[0]] and _different(met) == 16)
	var kept: Dictionary[String, String] = avatars.cast_friends(ids, cast)
	_check("chegou no meio: ele é o do encontro, e quem estava fica", kept[ids[15]] == cast[ids[0]] and kept[ids[0]] == cast[ids[0]])
	_check("a receita dele também não obedece ao personagem pedido", avatars.recipe_for_friend(ids[15], "human").body == cast[ids[0]]
			and avatars.recipe_for_friend(ids[1], "human").body == "human")
	service._friend_ids = PackedStringArray()
	avatars._friends.clear()

	# Mais amigos do que personagens: ninguém é usado 2 vezes a mais que outro.
	for count: int in [17, 40, 64]:
		var crowd := _ids(count)
		var many: Dictionary[String, String] = avatars.cast_friends(crowd)
		var uses := {}
		for body: String in many.values():
			uses[body] = uses.get(body, 0) + 1
		_check("%d amigos: de %d a %d por personagem, sempre igual" % [count, uses.values().min(), uses.values().max()], many.size() == count
				and uses.size() == 16 and uses.values().max() == ceili(count / 16.0) and uses.values().min() == floori(count / 16.0)
				and avatars.cast_friends(crowd) == many)


## E no mundo de hoje, com a praça e uma porta: 16 amigos, 16 corpos diferentes.
func _check_cast_in_the_world(fs: Node) -> void:
	var friends: Array[SteamFriend] = []
	for id in _ids(16):
		var friend := SteamFriend.new()
		friend.steam_id = id
		friend.name = "Amigo %s" % id.right(2)
		friend.status = SteamFriend.Status.ONLINE
		friend.game_id = 2379780 if friends.size() % 4 == 0 else 0
		friends.append(friend)
	fs._set_friends(friends)
	var npcs: Array = root.find_children("*", "FriendNpc", true, false).filter(func(n: Node) -> bool: return n.friend in friends)
	for npc: Node3D in npcs:
		await _arrive(npc)
	var bodies := {}
	for npc: Node3D in npcs:
		bodies[npc._body._shown.key] = true
	_check("na praça e na porta juntas: 16 amigos, 16 personagens", npcs.size() == 16 and bodies.size() == 16
			and At.nowhere(self).size() == 12)
	# Um deles vai da praça para a porta: é o mesmo personagem.
	var mover: SteamFriend = friends[1] if friends[1].game_id == 0 else friends[2]
	var worn: String = npcs.filter(func(n: Node) -> bool: return n.friend == mover)[0].character
	mover.game_id = 2379780
	fs._set_friends(friends)
	var moved: Array = root.find_children("*", "FriendNpc", true, false).filter(func(n: Node) -> bool:
			return n.friend == mover)
	_check("abriu um jogo: na porta, o mesmo personagem", moved.size() == 1 and moved[0].character == worn
			and not moved[0] in At.nowhere(self))
	fs._set_friends([] as Array[SteamFriend])


func _ids(count: int) -> Array[String]:
	var ids: Array[String] = []
	for i in count:
		ids.append("765611900000%05d" % (100 + i))
	return ids


func _different(cast: Dictionary[String, String]) -> int:
	var seen := {}
	for body: String in cast.values():
		seen[body] = true
	return seen.size()


## As opções de um amigo, da maior nota para a menor (a conta do sorteio, refeita aqui).
func _choices(id: String) -> Array:
	var rows: Array = AvatarGallery.shared().characters.filter(func(c: AvatarCharacter) -> bool: return c.id != AvatarSpec.CLASSIC) \
			.map(func(c: AvatarCharacter) -> Array: return [(id + "/" + c.id).sha256_text(), c.id])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	return rows.map(func(row: Array) -> String: return row[1])


func _same_first_choice(ids: Array[String], bodies: Array) -> Array[String]:
	for i in ids.size():
		var twin := bodies.find(bodies[i], i + 1)
		if twin != -1:
			return [ids[i], ids[twin]] as Array[String]
	return []


func _recipe(body: String) -> Dictionary:
	var spec := AvatarSpec.new()
	spec.body = body
	return spec.to_dict()


## Um amigo inventado, longe da cidade.
func _new_friend(steam_id: String, character: String = "") -> Node3D:
	var friend := SteamFriend.new()
	friend.steam_id = steam_id
	friend.name = "Inventado"
	friend.status = SteamFriend.Status.ONLINE
	var npc: Node3D = _npc_script.new()
	npc.friend = friend
	npc.character = character
	npc.position = Vector3(0.0, 60.0, 0.0)
	root.add_child(npc)
	return npc


## Espera só o personagem chegar (até 10 s).
func _loaded(npc: Node3D) -> void:
	var limit := Time.get_ticks_msec() + 10000
	while (npc._dress_at >= 0 or npc._body.is_loading()) and Time.get_ticks_msec() < limit:
		if npc._dress_at >= 0 and not npc.is_processing():
			npc._process(0.0)
		await process_frame


## Anda o tempo do amigo e devolve a opacidade de cada quadro.
func _run_fade(npc: Node3D, seconds: float) -> Array:
	var seen: Array = [npc.get_alpha()]
	for i in roundi(seconds / STEP):
		npc._process(STEP)
		seen.append(npc.get_alpha())
	return seen


func _biggest_jump(seen: Array) -> float:
	var most := 0.0
	for i in range(1, seen.size()):
		most = maxf(most, absf(seen[i] - seen[i - 1]))
	return most


## Todas as malhas transparentes, na medida da opacidade.
func _see_through(npc: Node3D) -> bool:
	return npc._body.get_meshes().all(func(mesh: MeshInstance3D) -> bool:
		return mesh.transparency > 0.0 and is_equal_approx(mesh.transparency, 1.0 - npc.get_alpha()))


## As escolhas de amigos guardadas no user:// da bateria passam de um teste para outro.
func _forget_friends() -> void:
	var avatars := root.get_node("Avatars")
	avatars._friends.clear()
	DirAccess.remove_absolute(avatars.folder.path_join(avatars.FRIENDS_FILE))


## Espera o personagem pedido chegar e aparecer de vez (até 10 s).
func _arrive(npc: Node3D) -> void:
	var limit := Time.get_ticks_msec() + 10000
	while (npc.get_alpha() < 1.0 or npc._body.is_loading()) and Time.get_ticks_msec() < limit:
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


## O corpo de sempre: opaco, sem nada por cima da pintura, e com sombra (ou não).
func _is_solid(npc: Node3D, shadow: bool = true) -> bool:
	return npc._body.get_meshes().all(func(mesh: MeshInstance3D) -> bool:
		return mesh.material_overlay == null and mesh.transparency == 0.0) and _casts(npc) == shadow


## Todas as malhas do corpo fazem sombra? (Metade sim, metade não, é erro: a conferência falha.)
func _casts(npc: Node3D) -> bool:
	var on: Array = npc._body.get_meshes().filter(func(mesh: MeshInstance3D) -> bool:
		return mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	if not on.is_empty() and on.size() != npc._body.get_meshes().size():
		_check("as malhas do corpo concordam sobre a sombra", false)
	return not on.is_empty()


## Nada no amigo além do corpo, da plaquinha e da colisão: o projetor e o som saíram.
func _only_body_and_plate(npc: Node3D) -> bool:
	return npc.find_children("*", "AudioStreamPlayer3D", true, false).is_empty() \
			and npc.find_children("*", "GeometryInstance3D", true, false).all(func(n: Node) -> bool:
				return npc._body.is_ancestor_of(n) or npc._plate.is_ancestor_of(n))


## A colisão, a plaquinha e os olhos na altura do personagem de agora.
func _fits(npc: Node3D) -> bool:
	var top: float = npc._body.height
	return is_equal_approx(npc._collision.shape.height, top) and is_equal_approx(npc._collision.position.y, top / 2.0) \
			and is_equal_approx(npc._plate.position.y, top + _npc_script.PLATE_GAP) \
			and npc._gaze_height > 1.3 and npc._gaze_height < top


## Espera de verdade (o teste não roda com tempo fixo).
func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _has_label_fade(geometry: GeometryInstance3D) -> bool:
	return is_equal_approx(geometry.visibility_range_end, 8.0) \
			and is_equal_approx(geometry.visibility_range_end_margin, 1.0) \
			and geometry.visibility_range_fade_mode == GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF


## A distância da origem do amigo até o piso de verdade, embaixo dele (m). Negativa = enterrado.
## O raio vê todas as camadas: a placa da calçada só existe para as solas (CityDecor.add_pad).
func _above_floor(npc: Node3D) -> float:
	var from := npc.global_position + Vector3.UP
	var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 3.0)
	for body: CollisionObject3D in npc.find_children("*", "CollisionObject3D", true, false):
		ray.exclude = ray.exclude + [body.get_rid()]
	var hit := npc.get_world_3d().direct_space_state.intersect_ray(ray)
	return npc.global_position.y - hit.position.y if not hit.is_empty() else INF


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
