extends SceneTree
## Teste do rosto do avatar (Fase 25.5), sem janela e sem a cidade:
##   - o piscar: fecha de todo e abre de novo, uma ou duas vezes a cada 3 a 6 s, e cada pessoa
##     no seu tempo; entre duas piscadas o rosto não roda código;
##   - sem as formas (o Clássico, a Cabeça de TV), nada pisca e nada dá erro;
##   - trocar de avatar ou esconder a cabeça no meio do piscar não deixa o olho fechado;
##   - a boca: acompanha a voz aos poucos, para no teto e volta a zero;
##   - longe, fora da câmera ou escondido, o rosto para;
##   - o jogador, a visita e o holograma têm rosto;
##   - a voz que é luz (Fase 25.6): acende só quem fala, com uma cópia do material que sai
##     depois; com outro material ou sem cabeça, não acende e não dá erro.

const WITH_FACE := "astronacho"
const OTHER := "meganthefox"
const NO_BLINK := "urbantv"
## O que não tem boca: a voz dele é luz.
const LIT := "astronauta"
## Quantas pessoas se olha, por quanto tempo de jogo (s), e quantas vezes mais rápido ele corre.
const PEOPLE := 6
const WATCH := 22.0
const SPEED := 3.0


## Conta os erros e avisos da Godot.
class Errors:
	extends Logger
	var lines: PackedStringArray = []

	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String,
			_editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		lines.append(code + " " + rationale)


var failures := 0
var errors := Errors.new()


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	OS.add_logger(errors)
	await _check_blinking()
	await _check_without_shapes()
	await _check_swap()
	await _check_mouth()
	await _check_sight()
	await _check_everyone()
	await _check_light()
	OS.remove_logger(errors)
	_check("nenhum erro nem aviso da Godot %s" % str(errors.lines), errors.lines.is_empty())
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(1 if failures > 0 else 0)


func _check_blinking() -> void:
	print("== O piscar ==")
	var bodies: Array[AvatarBody] = []
	## De cada pessoa: [quando começou, quando acabou, o mais fechado] por piscada.
	var blinks: Array[Array] = []
	for i in PEOPLE:
		bodies.append(await _body(WITH_FACE))
		blinks.append([])
	Engine.time_scale = SPEED
	var clock := 0.0
	var idle_code := 0
	while clock < WATCH:
		await process_frame
		clock += root.get_process_delta_time()
		for i in PEOPLE:
			var closed := _shape(bodies[i], "blink")
			var mine: Array = blinks[i]
			var open_now: bool = mine.is_empty() or mine[-1][1] >= 0.0
			if closed > 0.0:
				if open_now:
					mine.append([clock, -1.0, closed])
				mine[-1][2] = maxf(mine[-1][2], closed)
			elif not open_now:
				mine[-1][1] = clock
			elif bodies[i].get_face().is_processing() and not bodies[i].get_face().is_stopped():
				idle_code += 1
	Engine.time_scale = 1.0
	var counts := blinks.map(func(mine: Array) -> int: return mine.size())
	_check("todos piscaram em %d s %s" % [int(WATCH), str(counts)], counts.min() >= 3 and counts.max() <= 16)
	var least := 1.0
	var longest := 0.0
	var odd: Array[float] = []
	for mine: Array in blinks:
		for k in mine.size():
			if mine[k][1] < 0.0:
				continue  # a última ainda corria
			least = minf(least, mine[k][2])
			longest = maxf(longest, mine[k][1] - mine[k][0])
			if k > 0:
				var gap: float = mine[k][0] - mine[k - 1][1]
				if not (gap < 0.3 or (gap > AvatarFace.WAIT.x - 0.1 and gap < AvatarFace.WAIT.y + 0.2)):
					odd.append(gap)
	_check("o olho fecha de todo (%.2f) e abre em até %.2f s" % [least, longest], least > 0.95 and longest > 0.05 and longest < 0.3)
	_check("entre duas piscadas, 3 a 6 s, ou duas seguidas (fora disso: %s)" % str(odd), odd.is_empty())
	var together := 0
	for i in PEOPLE:
		for j in i:
			var same: Array = blinks[i].filter(func(a: Array) -> bool:
				return blinks[j].any(func(b: Array) -> bool: return absf(a[0] - b[0]) < 0.12))
			if same.size() == blinks[i].size():
				together += 1
	_check("nenhum par pisca no mesmo compasso", together == 0)
	_check("entre as piscadas, o rosto não roda código", idle_code == 0)
	for body in bodies:
		body.queue_free()
	await process_frame


func _check_without_shapes() -> void:
	print("== Sem as formas ==")
	for id: String in [AvatarSpec.CLASSIC, NO_BLINK]:
		var body := await _body(id)
		var face := body.get_face()
		_check("%s: nada marcado e nada correndo" % id, face.is_stopped() and not face.is_processing())
		body.set_voice_level(1.0)
		await _wait(0.2)
		if id == NO_BLINK:
			_check("  mas a boca dele mexe (%.2f)" % _shape(body, "a"), _shape(body, "a") > 0.3)
		else:
			_check("  e a voz também não faz nada", not face.is_processing())
		body.queue_free()
	await process_frame


func _check_swap() -> void:
	print("== Trocar no meio do piscar ==")
	var spare := await _body(OTHER)  # segura o outro modelo: a troca é na hora
	var body := await _body(WITH_FACE)
	body.set_shadow_twin_layers(1)
	await _half_closed(body)
	var was := _shape(body, "blink")
	body.set_voice_level(1.0)
	body.apply_spec(_spec(OTHER))
	_check("o olho estava fechando (%.2f); o avatar novo chega de olho aberto e boca fechada" % was,
			was > 0.2 and body.get_meshes()[0].mesh == spare.get_meshes()[0].mesh and _all_zero(body))
	body.set_voice_level(0.0)
	await _wait(0.3)
	_check("  e continua assim, com a próxima piscada marcada", _all_zero(body) and not body.get_face().is_stopped())
	await _half_closed(body)
	_check("  ele também pisca", _shape(body, "blink") > 0.2)
	body.set_head_hidden(true)
	var face := body.get_face()
	_check("cabeça escondida no meio do piscar: o rosto para", body.get_meshes()[0].get_blend_shape_count() == 0
			and face.is_stopped() and not face.is_processing())
	body.set_voice_level(1.0)
	await _wait(0.1)
	_check("  e a voz não o acorda", not face.is_processing())
	body.set_voice_level(0.0)
	body.set_head_hidden(false)
	_check("  a cabeça volta de olho aberto, e ele torna a piscar", _all_zero(body) and not face.is_stopped())
	body.apply_spec(_spec(AvatarSpec.CLASSIC))
	_check("de volta ao Clássico, o rosto para", face.is_stopped() and not face.is_processing())
	body.apply_spec(_spec(OTHER))
	root.remove_child(body)
	root.add_child(body)
	_check("sair da árvore e voltar não para o piscar", not face.is_stopped())
	body.queue_free()
	spare.queue_free()
	await process_frame


func _check_mouth() -> void:
	print("== A boca ==")
	var body := await _body(WITH_FACE)
	body.get_face().stop()  # só a boca
	var most := 0.0
	var first := -1.0
	var time := 0.0
	while time < 0.6:
		body.set_voice_level(1.0)
		await process_frame
		time += root.get_process_delta_time()
		most = maxf(most, _shape(body, "a"))
		if first < 0.0 and root.get_process_delta_time() < 0.02:
			first = _shape(body, "a")
	_check("grito: abre até o teto (%.2f de %.2f), aos poucos (%.2f no começo)" % [most, AvatarFace.MOUTH_MAX, first],
			most > AvatarFace.MOUTH_MAX * 0.95 and most <= AvatarFace.MOUTH_MAX + 0.001 and first < AvatarFace.MOUTH_MAX * 0.6)
	body.set_voice_level(0.3)
	await _wait(0.6)
	_check("voz baixa: abre menos (%.2f)" % _shape(body, "a"), absf(_shape(body, "a") - 0.3 * AvatarFace.MOUTH_MAX) < 0.02)
	for bad: float in [7.0, INF, NAN, -3.0]:
		body.set_voice_level(bad)
		await _wait(0.1)
		_check("  a força %s não passa do teto" % bad, _shape(body, "a") >= 0.0 and _shape(body, "a") <= AvatarFace.MOUTH_MAX + 0.001)
	body.set_voice_level(1.0)
	await _wait(0.2)
	body.set_voice_level(0.0)
	await _wait(1.0)
	_check("silêncio: a boca volta a zero, e o rosto para", _shape(body, "a") == 0.0 and not body.get_face().is_processing())
	body.queue_free()
	await process_frame


func _check_sight() -> void:
	print("== Quem ninguém vê ==")
	var body := await _body(WITH_FACE)
	var face := body.get_face()
	body.set_detail(AvatarBody.Detail.AUTO)
	_check("sem câmera, não", not face.is_seen())
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	for row: Array in [["a 5 m, na frente", Vector3(0.0, 1.5, 5.0), 0.0, true], ["a 20 m", Vector3(0.0, 1.5, 20.0), 0.0, false],
			["a 5 m, nas costas da câmera", Vector3(0.0, 1.5, 5.0), PI, false],
			["o seu, colado à câmera e fora do quadro (o espelho o vê)", Vector3(0.0, 1.6, 0.3), PI, true]]:
		camera.position = row[1]
		camera.rotation.y = row[2]
		_check("%s: %s" % [row[0], "sim" if row[3] else "não"], face.is_seen() == row[3])
	camera.position = Vector3(0.0, 1.5, 20.0)
	face.timeout.emit()
	_check("longe, na hora de piscar ele só marca a próxima", not face.is_processing() and face.time_left >= AvatarFace.WAIT.x - 0.1)
	body.set_voice_level(1.0)
	_check("  e a voz não o acorda", not face.is_processing())
	camera.position = Vector3(0.0, 1.5, 5.0)
	camera.rotation.y = 0.0
	body.set_voice_level(1.0)
	await _wait(0.3)
	var spoke := _shape(body, "a")
	camera.position = Vector3(0.0, 1.5, 20.0)
	await _wait(1.0)
	_check("falando (%.2f), ele se afasta: a boca fecha e o rosto para" % spoke, spoke > 0.4 and _shape(body, "a") == 0.0 and not face.is_processing())
	camera.position = Vector3(0.0, 1.5, 5.0)
	body.visible = false
	_check("escondido, não", not face.is_seen())
	body.visible = true
	body.set_detail(AvatarBody.Detail.SIMPLE)
	_check("no detalhe simples, não", not face.is_seen())
	camera.queue_free()
	body.queue_free()
	await process_frame


## O rosto nasce com o corpo: quem usa o AvatarBody o tem.
func _check_everyone() -> void:
	print("== O jogador, a visita e o holograma ==")
	var keep := await _body(WITH_FACE)
	var player_avatar: Node3D = load("res://player/player_avatar.gd").new()
	root.add_child(player_avatar)
	var first: AvatarBody = player_avatar.get_first_person_body()
	var full: AvatarBody = player_avatar.get_full_body()
	first.apply_spec(_spec(WITH_FACE))
	full.apply_spec(_spec(WITH_FACE))
	var visit := RemoteAvatar.new()
	visit.setup(_spec(WITH_FACE).to_dict())
	root.add_child(visit)
	var friend: Node3D = load("res://components/friend_npc/friend_npc.gd").new()
	friend.friend = SteamFriend.new()
	friend.friend.steam_id = "76561190000000003"
	friend.friend.name = "Bia"
	root.get_node("Avatars")._friends[friend.friend.steam_id] = _spec(WITH_FACE).to_dict()
	root.add_child(friend)
	await process_frame
	_check("jogador: pisca o corpo inteiro, e não o sem cabeça", not full.get_face().is_stopped() and first.get_face().is_stopped())
	for row: Array in [["visita", visit.find_children("*", "Skeleton3D", true, false)], ["holograma", friend.find_children("*", "Skeleton3D", true, false)]]:
		var node: Node = (row[1] as Array)[0]
		while not node is AvatarBody:
			node = node.get_parent()
		_check("%s: pisca" % row[0], not (node as AvatarBody).get_face().is_stopped())
	for node: Node in [player_avatar, visit, friend, keep]:
		node.queue_free()
	await process_frame


func _check_light() -> void:
	print("== A voz que é luz ==")
	var lit_ids: Array = AvatarGallery.shared().characters.filter(func(c: AvatarCharacter) -> bool:
		return not c.voice_light.is_empty()).map(func(c: AvatarCharacter) -> String: return c.id)
	_check("o catálogo diz quem tem voz de luz %s, e ele não tem boca" % str(lit_ids),
			lit_ids == [LIT] and not AvatarGallery.shared().find(LIT).face_shapes.has("a"))
	var body := await _body(LIT)
	var quiet := await _body(LIT)
	var mesh := body.get_meshes()[0]
	var shared := mesh.mesh.surface_get_material(0) as BaseMaterial3D
	var was := shared.emission_enabled
	await _wait(0.2)
	_check("em silêncio, apagado: o material é o do modelo", mesh.get_surface_override_material(0) == null)
	body.set_voice_level(1.0)
	await _wait(0.4)
	var glow := mesh.get_surface_override_material(0) as BaseMaterial3D
	var loud := glow.emission_energy_multiplier if glow != null else 0.0
	_check("grito: acende (%.2f), sem passar do teto" % loud, glow != null and glow.emission_enabled
			and loud > AvatarFace.LIGHT_MAX * 0.9 and loud <= AvatarFace.LIGHT_MAX + 0.001)
	_check("  só onde a máscara diz", glow != null and glow.emission_texture != null
			and glow.emission_operator == BaseMaterial3D.EMISSION_OP_MULTIPLY)
	_check("  e só nele: o outro astronauta e o material dividido ficam como estavam",
			quiet.get_meshes()[0].get_surface_override_material(0) == null and shared.emission_enabled == was and glow != shared)
	body.set_voice_level(0.3)
	await _wait(0.6)
	var low := glow.emission_energy_multiplier
	_check("voz baixa: acende menos (%.2f)" % low, absf(low - 0.3 * AvatarFace.LIGHT_MAX) < 0.03)
	body.set_voice_level(0.0)
	await _wait(1.0)
	_check("calou: a cópia sai, e o rosto para", mesh.get_surface_override_material(0) == null and not body.get_face().is_processing())

	body.set_voice_level(1.0)
	await _wait(0.2)
	body.set_head_hidden(true)
	await _wait(0.2)
	_check("sem cabeça não há visor: nada aceso", range(mesh.get_surface_override_material_count()).all(
			func(i: int) -> bool: return mesh.get_surface_override_material(i) == null))
	body.set_head_hidden(false)
	body.set_voice_level(1.0)
	await _wait(0.2)
	body.apply_spec(_spec(AvatarSpec.CLASSIC))
	await _wait(0.2)
	_check("trocar de avatar no meio da fala não dá erro", body.get_face().get_viewport() != null)

	# Outro material na malha (o holograma; um acabamento, mais tarde): não acende.
	var other := StandardMaterial3D.new()
	var dressed := quiet.get_meshes()[0]
	for over: String in ["de superfície", "da malha inteira"]:
		if over == "de superfície":
			dressed.set_surface_override_material(0, other)
		else:
			dressed.material_override = other
		quiet.set_voice_level(1.0)
		await _wait(0.3)
		_check("com outro material %s: fica o dele, sem luz" % over, not other.emission_enabled
				and dressed.get_surface_override_material(0) == (other if over == "de superfície" else null))
		quiet.set_voice_level(0.0)
		await _wait(0.6)
		_check("  e calar não o tira", (dressed.get_surface_override_material(0) == other) if over == "de superfície"
				else dressed.material_override == other)
		dressed.set_surface_override_material(0, null)
		dressed.material_override = null
	body.queue_free()
	quiet.queue_free()
	await process_frame


# --- Ajudantes ----------------------------------------------------------------------------------

func _spec(id: String) -> AvatarSpec:
	var spec := AvatarSpec.new()
	spec.body = id
	return spec


## Um corpo já com o modelo dele, que o rosto trata como visto.
func _body(id: String) -> AvatarBody:
	var body := AvatarBody.new()
	body.spec = _spec(id)
	body.set_detail(AvatarBody.Detail.FULL)
	root.add_child(body)
	while body._shown.key != id:
		await process_frame
	return body


func _shape(body: AvatarBody, shape: String) -> float:
	var mesh := body.get_meshes()[0]
	var index := mesh.find_blend_shape_by_name(shape)
	return mesh.get_blend_shape_value(index) if index >= 0 else 0.0


func _all_zero(body: AvatarBody) -> bool:
	var mesh := body.get_meshes()[0]
	return mesh.get_blend_shape_count() > 0 and range(mesh.get_blend_shape_count()).all(
			func(i: int) -> bool: return mesh.get_blend_shape_value(i) == 0.0)


## Começa uma piscada e para com o olho no meio do caminho.
func _half_closed(body: AvatarBody) -> void:
	body.get_face().timeout.emit()
	for i in 100000:
		await process_frame
		if _shape(body, "blink") > 0.2:
			return


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
