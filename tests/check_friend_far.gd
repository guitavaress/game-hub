extends SceneTree
## Teste da CONTA DE QUEM ESTÁ LONGE (Fase 27.12), sem cidade, com amigos inventados:
##   - com todos longe da câmera, a multidão e cada amigo fazem a conta umas 30 vezes por segundo,
##     e nenhum tempo se perde;
##   - alguém chegou perto: a multidão e ele voltam a contar já neste quadro;
##   - o mesmo caminho, de longe e de perto: os dois andam igual, e o de longe com um quarto das contas;
##   - num computador lento, longe ou perto é igual: a conta é em todo quadro.

const FRAMES: int = 144

var failures: int = 0
var camera: Camera3D


func _initialize() -> void:
	_run()


func _check(what: String, passed: bool) -> void:
	print("  [%s] %s" % ["ok" if passed else "FALHOU", what])
	if not passed:
		failures += 1


func _run() -> void:
	await process_frame
	load("res://tests/quiet_friends.gd").install(root)
	camera = Camera3D.new()
	root.add_child(camera)
	camera.current = true
	await _check_crowd()
	await _check_friend()
	_check_steps()
	print("\nRESULTADO: ", "TUDO OK" if failures == 0 else "%d FALHA(S)" % failures)
	quit()


## O mesmo script, que também anota quantas vezes esta função rodou e com quanto tempo. (Montado aqui: ele usa
## autoloads, que ainda não existem quando este arquivo é lido.)
func _counting(path: String, function: String) -> Node3D:
	var script := GDScript.new()
	script.source_code = "extends \"%s\"\nvar runs: int = 0\nvar passed: float = 0.0\nfunc %s(delta: float) -> void:\n\truns += 1\n\tpassed += delta\n\tsuper(delta)\n" % [path, function]
	script.reload()
	return script.new()


func _friend(number: int) -> SteamFriend:
	var friend := SteamFriend.new()
	friend.steam_id = "765611900000%05d" % number
	friend.name = "Inventado %d" % number
	friend.status = SteamFriend.Status.ONLINE
	return friend


## Uma sequência de quadros deste tamanho. Devolve [quantas contas, quanto tempo elas somaram].
func _pass(node: Node3D, frames: int, delta: float) -> Array:
	node.runs = 0
	node.passed = 0.0
	for i in frames:
		node._process(delta)
	return [node.runs, node.passed]


func _check_crowd() -> void:
	print("== a multidão ==")
	var crowd := _counting("res://components/friend_walk/friend_crowd.gd", "advance")
	var none: Array[FriendPlace] = []
	crowd.setup(none, func(number: int) -> Transform3D: return Transform3D(Basis.IDENTITY, Vector3(number * 2.0, 0.0, 0.0)))
	root.add_child(crowd)
	crowd.set_process(false)  # o relógio é do teste
	var friends: Array[SteamFriend] = [_friend(1), _friend(2), _friend(3)]
	root.get_node("FriendsService")._set_friends(friends)
	_check("três amigos, nos pontos de sobra", crowd._people.size() == 3)
	camera.global_position = Vector3(0.0, 1.6, 60.0)
	_pass(crowd, 10, 0.1)
	var far := _pass(crowd, FRAMES, 1.0 / FRAMES)
	_check("todos longe, a %d FPS: %d contas em 1 s, e nenhum tempo perdido (%.3f s)" % [FRAMES, far[0], far[1]],
			far[0] >= 30 and far[0] <= FRAMES / 4 and absf(far[1] + crowd._owed - 1.0) < 0.001)
	crowd._process(1.0 / FRAMES)
	camera.global_position = Vector3(4.0, 1.6, 30.0)
	var near := _pass(crowd, 1, 1.0 / FRAMES)
	_check("um deles ficou perto: conta já neste quadro, com o tempo que faltava", near[0] == 1 and crowd._owed == 0.0)
	near = _pass(crowd, 60, 1.0 / FRAMES)
	_check("e em todos os seguintes (%d em 60)" % near[0], near[0] == 60)
	camera.global_position = Vector3(0.0, 1.6, 60.0)
	var slow := _pass(crowd, 8, 0.25)
	_check("a 4 FPS, longe também é em todo quadro", slow[0] == 8 and absf(slow[1] - 2.0) < 0.001)
	crowd.queue_free()
	await process_frame


func _check_friend() -> void:
	print("== cada amigo ==")
	var npc := _counting("res://components/friend_npc/friend_npc.gd", "_update_attention")
	npc.friend = _friend(9)
	root.add_child(npc)
	camera.global_position = Vector3(0.0, 1.6, 60.0)
	var limit := Time.get_ticks_msec() + 20000
	while not (npc.get_alpha() == 1.0 and npc._told and npc._rests) and Time.get_ticks_msec() < limit:
		await process_frame
	npc.set_process(false)
	_check("longe, ele já chegou e a figura descansa", npc._rests and npc._told)
	var far := _pass(npc, FRAMES, 1.0 / FRAMES)
	_check("longe, a %d FPS: %d contas em 1 s, e nenhum tempo perdido (%.3f s)" % [FRAMES, far[0], far[1]],
			far[0] > 20 and far[0] <= 30 and absf(far[1] + npc._owed - 1.0) < 0.001)
	camera.global_position = Vector3(0.0, 1.6, 5.0)
	npc._process(1.0 / FRAMES)
	_check("de perto, ele acorda já no mesmo quadro", not npc._rests)
	var near := _pass(npc, 60, 1.0 / FRAMES)
	_check("e conta em todo quadro (%d em 60)" % near[0], near[0] == 60)
	camera.global_position = Vector3(0.0, 1.6, 60.0)
	_pass(npc, FRAMES, 1.0 / FRAMES)
	npc.fade_out()
	npc._process(1.0 / FRAMES)
	_check("de longe, sumir começa já no mesmo quadro", npc.get_alpha() < 1.0)
	npc.queue_free()
	await process_frame


## Dois na mesma rua reta, sem se verem: um longe da câmera, o outro perto.
func _check_steps() -> void:
	print("== o passo de quem anda ==")
	var points := PackedVector3Array()
	var rooms := PackedFloat32Array()
	for i in 41:
		points.append(Vector3(0.0, 0.0, float(i)))
		rooms.append(3.0)
	var walked: Array[float] = []
	var moves: Array[int] = []
	for is_far: bool in [false, true]:
		var steps := FriendSteps.new()
		var walker := FriendSteps.Walker.new()
		var goal := Transform3D(Basis.IDENTITY, points[40])
		steps.put(walker, Transform3D(Basis.IDENTITY, points[0]))
		steps.go(walker, FriendPlace.Route.new(points, rooms), goal)
		walker.is_far = is_far
		steps.around = [walker]
		var moved := 0
		for i in FRAMES * 20:
			var before := walker.spot
			steps.advance([walker] as Array[FriendSteps.Walker], 1.0 / FRAMES)
			moved += 1 if walker.spot != before else 0
		walked.append(walker.spot.z)
		moves.append(moved)
	_check("em 20 s, os dois andaram o mesmo (%.2f e %.2f m)" % walked, walked[0] > 20.0 and absf(walked[0] - walked[1]) < 0.15)
	_check("perto, um passo por quadro (%d); longe, um a cada quatro (%d)" % moves, moves[0] > FRAMES * 19 and moves[1] <= FRAMES * 5)
