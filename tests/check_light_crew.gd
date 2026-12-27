extends SceneTree
## A equipe da luz (Fase 26.12): cada estado do download dá a cena certa.
##
## A Steam é uma pasta inventada: o teste escreve o manifesto que ela escreveria, e o
## InstallWatch de verdade lê. O relógio é do teste: a equipe só anda com advance(). As
## portas são GamePortal soltos no vazio, sem casa: a equipe não pode depender de uma.
##
## A cena é lida pelo que o jogador vê (quem está à vista, onde pisa, a escada, a
## caixa, a barriga), e não pelo que a equipe diz que está fazendo.
##
## Um caso só: ... -s res://tests/check_light_crew.gd -- pares

const CONFIG := "user://config.cfg"
const GAME := 990010          # ids e nomes inventados
const OTHER := 990020
const START := 1790000000.0
const TOTAL := 1000000000
const QUEUED_FLAGS := 2
const STARTED_FLAGS := 1026
const READY_FLAGS := 4
const STEP := 1.0 / 30.0
## Tempo de sobra para qualquer cena acabar (s): vir, guardar, ir e voltar.
const LONG := 75.0
const DOOR_A := Vector3(0.0, 0.0, 0.0)
const DOOR_B := Vector3(14.0, 0.0, -1.0)
const STATES: Array[String] = ["nada", "fila", "baixando", "pausado", "pronto"]
const SCENE_OF := {"nada": "vazia", "fila": "fila", "baixando": "trabalho", "pausado": "cochilo", "pronto": "vazia"}
## O robô inteiro tem uns 50 cm de largura: o meio dele não chega mais perto que isto da parede.
const WALL_ROOM := 0.29

var failures := 0
var folder: String
var now := START
var backend: SteamClientTestLibrary
var watch: Node
var hub: Node
var app: Node
var crew_script: GDScript
var crew: Node3D
var player: Node3D
var portal_a: Node3D
var portal_b: Node3D
var site_a: RefCounted
var site_b: RefCounted
var parties := 0               # quantas festas começaram
var pops := 0                  # quantas vezes alguém apareceu ou sumiu na frente do jogador
var tightest := INF            # o mais perto que dois ficaram, os três andando no caminho
var strays: Array[String] = [] # quem saiu do caminho ou entrou na parede
var _was_party := false
var _was_seen := [false, false, false]
var _mtimes: Dictionary[String, int] = {}


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var backup := FileAccess.get_file_as_string(CONFIG)
	load("res://tests/quiet_friends.gd").install(root)
	watch = root.get_node("InstallWatch")
	hub = root.get_node("HubWindow")
	app = root.get_node("AppConfig")
	crew_script = load("res://components/light_crew/light_crew.gd")
	_fake_steam()
	player = Node3D.new()
	player.add_to_group("player")
	root.add_child(player)

	var only := OS.get_cmdline_user_args()
	for part: Array in [
			["historia", _test_story],
			["chegou_no_meio", _test_already_there],
			["pares", _test_pairs],
			["bagunca", _test_shuffle],
			["festa", _test_party],
			["barriga", _test_belly],
			["dois", _test_two_downloads],
			["dormindo", _test_sleep],
			["longe", _test_far],
			["qualidade", _test_quality],
			["jogador", _test_player_in_the_way],
			["porta_some", _test_door_goes_away],
			["sobras", _test_leftovers],
			["preso", _test_stuck],
			["perto_da_porta", _test_player_by_the_door],
			["detalhes", _test_details],
	]:
		if only.is_empty() or part[0] in only:
			await (part[1] as Callable).call()
	if crew != null:
		crew.free()
		await create_timer(0.2).timeout  # o som que tocava solta o arquivo

	var file := FileAccess.open(CONFIG, FileAccess.WRITE)
	file.store_string(backup)
	file.close()
	_remove_folder(folder)
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(0 if failures == 0 else 1)


# --- Os casos ----------------------------------------------------------------

func _test_story() -> void:
	print("== do pedido ao fim, com alguém olhando ==")
	await _new_street()
	_advance(1.0)
	_check("sem download, nada na porta", _scene(site_a) == "vazia")
	_set_state(GAME, "baixando", 0.1)
	_advance(1.6)
	_check("começou: eles vêm pelo caminho, longe ainda da porta", _seen_count() >= 1 and _on_path_count() == 3
			and crew._robots[0].global_position.distance_to(DOOR_A) > 8.0)
	_check("trazendo a escada e a caixa", site_a.kit != null and site_a.kit.ladder_held and site_a.kit.box_held
			and site_a.kit.ladder.global_position.distance_to(crew._robots[0].global_position) < 1.5)
	_advance(28.0)
	_check("na porta: um na escada, um com a lâmpada, um na caixa (veio \"%s\")" % _scene(site_a), _scene(site_a) == "trabalho")
	_check("o da escada não bate a cabeça no lampião", _head_top(crew._robots[0]) < site_a.lamp.y
			and _head_top(crew._robots[0]) > site_a.lamp.y - 0.35)
	_check("a escada encosta na parede e pisa no chão", absf(site_a.kit.ladder.global_position.y) < 0.01
			and absf((site_a.kit.ladder.global_transform * Vector3(0.0, 2.1, 0.0)).z - site_a.wall_z) < 0.08)
	_set_state(GAME, "pausado", 0.5)
	_advance(8.0)
	_check("pausou: sentam e cochilam (veio \"%s\")" % _scene(site_a), _scene(site_a) == "cochilo")
	_check("com o z subindo", crew._snores.all(func(label: Label3D) -> bool: return label.visible))
	_set_state(GAME, "baixando", 0.6)
	_advance(8.0)
	_check("voltou: ao trabalho", _scene(site_a) == "trabalho" and not crew._snores[0].visible)
	_set_state(GAME, "pronto")
	_advance(3.0)
	_check("pronto: há festa", parties == 1 and _seen_count() == 3)
	_advance(4.5)
	_check("depois eles guardam tudo", site_a.kit == null or site_a.kit.ladder_held or site_a.kit.box_held or _climbing_count() == 0)
	_advance(LONG)
	_check("e não sobra ninguém nem nada", _scene(site_a) == "vazia" and parties == 1)
	_check("ninguém apareceu nem sumiu do nada", pops == 0)
	_check("na ida e na volta, em fila, sem um pisar no outro (%.2f m)" % tightest, tightest > 0.6 and tightest < 5.0)
	_check_strays()

	_set_state(GAME, "baixando", 0.2)
	_advance(30.0)
	_set_state(GAME, "nada")
	_advance(1.0)
	_check("cancelou: eles continuam ali, guardando", _seen_count() == 3)
	_advance(LONG)
	_check("e saem, sem festa", _scene(site_a) == "vazia" and parties == 1 and pops == 0)

	_set_state(GAME, "fila")
	_advance(LONG)
	_check("na fila: deixam a escada e a caixa e saem (veio \"%s\")" % _scene(site_a), _scene(site_a) == "fila" and pops == 0)
	_set_state(GAME, "baixando", 0.0)
	_advance(1.0)
	_check("chegou a vez: eles vêm de mãos vazias", not site_a.kit.ladder_held and not site_a.kit.box_held)
	_advance(30.0)
	_check("e trabalham com a escada que já estava lá", _scene(site_a) == "trabalho")


## O download já andava quando o hub abriu, ou a vila acabou de aparecer.
func _test_already_there() -> void:
	print("== o hub abriu com tudo em andamento ==")
	for state: String in STATES:
		await _new_street(state)
		_advance(STEP)
		_check("%s: a cena certa já no primeiro instante (veio \"%s\")" % [state, _scene(site_a)], _scene(site_a) == SCENE_OF[state])
		_advance(20.0)
		_check("%s: e ela fica" % state, _scene(site_a) == SCENE_OF[state] and parties == 0)
	await _new_street()
	_advance(1.0)
	_set_state(GAME, "pedido")
	_advance(10.0)
	_check("o pedido que a pessoa não confirmou não chama ninguém", _scene(site_a) == "vazia" and _seen_count() == 0)


## De qualquer estado para qualquer outro, também os pulos que não deviam existir, com a
## cena de antes completa e com ela pela metade.
func _test_pairs() -> void:
	print("== de um estado a qualquer outro ==")
	for hurry: bool in [false, true]:
		var wrong: Array[String] = []
		var poofs: Array[String] = []
		for from: String in STATES:
			for to: String in STATES:
				if from == to:
					continue
				await _new_street()
				_advance(1.0)
				_set_state(GAME, from, 0.3)
				_advance(6.0 if hurry else 40.0)
				_set_state(GAME, to, 0.6)
				_advance(LONG)
				if _scene(site_a) != SCENE_OF[to]:
					wrong.append("%s -> %s deu %s" % [from, to, _scene(site_a)])
				if pops > 0:
					poofs.append("%s -> %s" % [from, to])
		_check("os 20 pares%s acabam na cena certa %s" % [", no meio da vinda," if hurry else "", wrong if wrong else ""], wrong.is_empty())
		_check("sem ninguém brotar nem sumir na porta %s" % [poofs if poofs else ""], poofs.is_empty())
	_check_strays()


## Uma sequência sorteada nas duas portas, sem esperar nada acabar.
func _test_shuffle() -> void:
	print("== tudo fora de ordem ==")
	var rng := RandomNumberGenerator.new()
	var wrong: Array[String] = []
	for round_seed: int in 8:
		rng.seed = 100 + round_seed
		await _new_street()
		_advance(1.0)
		var last := {GAME: "nada", OTHER: "nada"}
		for i: int in 25:
			var game: int = GAME if rng.randf() < 0.6 else OTHER
			last[game] = STATES[rng.randi_range(0, STATES.size() - 1)]
			_set_state(game, last[game], rng.randf())
			_advance(rng.randf_range(0.1, 9.0))
		_advance(LONG * 1.5)
		var expected := _expected_pair(last[GAME], last[OTHER])
		var got := [_scene(site_a), _scene(site_b)]
		if not got in expected:
			wrong.append("semente %d: %s deu %s" % [round_seed, last.values(), got])
	_check("oito sequências de 25 mudanças acabam na cena certa %s" % [wrong if wrong else ""], wrong.is_empty())
	_check_strays()


func _test_party() -> void:
	print("== a festa ==")
	for leads: bool in [false, true]:
		await _new_street("baixando")
		site_a.house_leads = leads
		_advance(1.0)
		_set_state(GAME, "pronto")
		_advance(1.5)
		if leads:
			_check("com a casa mandando: prendem a respiração, sem festa ainda", parties == 0 and _seen_count() == 3 and _hopping_count() == 0)
			crew.celebrate(portal_a)
			_advance(1.2)
			_check("a luz acendeu: a festa começa na hora", parties == 1 and _hopping_count() >= 1)
		else:
			_check("sem ninguém mandar: a festa começa sozinha", parties == 1)
		_advance(LONG)
		_check("e acaba", _scene(site_a) == "vazia" and parties == 1)

	await _new_street("baixando")
	site_a.house_leads = true
	_advance(1.0)
	_set_state(GAME, "pronto")
	crew.celebrate(portal_a)
	_advance(1.0)
	_check("a casa avisou antes de a equipe olhar: vale do mesmo jeito", parties == 1)

	await _new_street("baixando")
	site_a.house_leads = true
	_advance(1.0)
	_set_state(GAME, "pronto")
	_advance(12.0)
	_check("a casa nunca avisou: eles não esperam para sempre", parties == 1)

	await _new_street("baixando")
	site_a.house_leads = true
	_advance(1.0)
	crew.celebrate(portal_a)
	_advance(2.0)
	_check("um aviso no meio do download não faz festa", parties == 0 and _scene(site_a) == "trabalho")
	_set_state(GAME, "pronto")
	_advance(1.5)
	_check("nem adianta a do fim", parties == 0)

	await _new_street()
	_advance(1.0)
	_set_state(GAME, "pronto")
	crew.celebrate(portal_a)
	_advance(10.0)
	_check("ficou pronto sem ninguém ter visto baixar: ninguém aparece", parties == 0 and _seen_count() == 0)

	await _new_street()
	_advance(1.0)
	_set_state(GAME, "fila")
	_advance(LONG)
	_set_state(GAME, "pronto")
	_advance(LONG)
	_check("saiu da fila já pronto: eles só buscam a escada, sem festa", parties == 0 and _scene(site_a) == "vazia")

	await _new_street()
	_advance(1.0)
	_set_state(GAME, "baixando", 0.9)
	_advance(7.0)
	_set_state(GAME, "pronto")
	_advance(3.0)
	_check("ficou pronto no meio da vinda: a festa é no caminho", parties == 1 and _on_path_count() == 3)
	_advance(LONG)
	_check("e eles voltam", _scene(site_a) == "vazia")


func _test_belly() -> void:
	print("== a barriga ==")
	await _new_street("baixando", 0.4)
	_advance(1.0)
	_check("os três mostram a porcentagem", crew._robots.all(func(robot: Node3D) -> bool: return absf(_belly(robot) - 0.4) < 0.01))
	var last := 0.4
	var fell := false
	for i: int in 20:
		_set_state(GAME, "baixando", 0.4 + 0.02 * i)
		_advance(0.5)
		fell = fell or _belly(crew._robots[1]) < last - 0.0001
		last = _belly(crew._robots[1])
	_advance(4.0)
	_check("ela sobe com o download e não desce (%.2f)" % _belly(crew._robots[1]), not fell and absf(_belly(crew._robots[1]) - 0.78) < 0.01)
	_set_state(GAME, "pausado", 0.78)
	_advance(6.0)
	_check("na pausa ela fica onde estava", absf(_belly(crew._robots[1]) - 0.78) < 0.01)
	_set_state(GAME, "pronto")
	_advance(5.0)
	_check("no fim ela enche", _belly(crew._robots[1]) > 0.99)
	await _new_street("baixando", -1.0)
	_advance(3.0)
	_check("sem saber quanto falta: só uma luzinha", _belly(crew._robots[1]) > 0.02 and _belly(crew._robots[1]) < 0.15)


func _test_two_downloads() -> void:
	print("== dois downloads ==")
	await _new_street("baixando")
	_set_state(OTHER, "fila")
	_advance(LONG)
	_check("um baixa e o outro espera: o trio num, a escada e a caixa no outro",
			_scene(site_a) == "trabalho" and _scene(site_b) == "fila")
	_set_state(GAME, "fila")
	_set_state(OTHER, "baixando", 0.1)
	_advance(2.0)
	_check("a caixa fecha assim que eles saem dela", _seen_count() == 3 and not site_a.kit.lid_open)
	_advance(LONG)
	_check("a Steam trocou a vez: o trio troca de porta, e a escada fica na primeira",
			_scene(site_a) == "fila" and _scene(site_b) == "trabalho")
	_set_state(OTHER, "pronto")
	_set_state(GAME, "baixando", 0.5)
	_advance(4.0)
	_check("o segundo ficou pronto: a festa é nele", parties == 1 and crew.get_portal() == portal_b)
	_advance(LONG)
	_check("e depois eles vão ao que baixa", _scene(site_a) == "trabalho" and _scene(site_b) == "vazia")
	_set_state(OTHER, "pausado")
	_advance(LONG)
	_check("um pausado não tira o trio de quem está baixando", _scene(site_a) == "trabalho" and _scene(site_b) == "fila")
	_set_state(GAME, "pausado")
	_advance(LONG)
	_set_state(OTHER, "baixando")
	_advance(LONG)
	_check("o que eles velavam segue pausado e o outro volta a baixar: vão ao que baixa",
			_scene(site_a) == "fila" and _scene(site_b) == "trabalho")
	_check("há um trio só", crew._robots.size() == 3 and crew.find_children("*", "", true, false).filter(
			func(node: Node) -> bool: return node.get_script() == load("res://components/light_crew/crew_robot.gd")).size() <= 3)


func _test_sleep() -> void:
	print("== o hub dormindo no meio ==")
	# Aqui quem adianta a equipe é a Godot, como no jogo: dormindo, ela não pode trabalhar.
	await _new_street("baixando")
	crew.set_process(true)
	await _frames(5)
	var awake: float = crew._clock
	hub.sleep(false)
	await _frames(2)
	var asleep: float = crew._clock
	await _frames(20)
	_check("com o hub dormindo, a equipe não trabalha", awake > 0.0 and crew._clock == asleep)
	hub.wake()
	await _frames(5)
	_check("e volta quando ele acorda", crew._clock > asleep)
	for to: String in STATES:
		await _new_street("baixando")
		_advance(3.0)
		hub.sleep(false)
		_write_state(GAME, to, 0.7)
		await create_timer(0.1).timeout
		hub.wake()
		_advance(STEP)  # a equipe pode olhar antes de o vigia terminar de ler
		await _wait_watch()
		_advance(0.6)
		_check("acordou com \"%s\": a cena certa, sem encenação (veio \"%s\")" % [to, _scene(site_a)],
				_scene(site_a) == SCENE_OF[to] and parties == 0)
		_advance(20.0)
		_check("e ela fica", _scene(site_a) == SCENE_OF[to] and parties == 0)
	_set_state(GAME, "baixando", 0.8)
	_advance(LONG)
	_set_state(GAME, "pronto")
	_advance(4.0)
	_check("depois de acordar, um fim visto tem festa", parties == 1)


func _test_far() -> void:
	print("== longe do jogador ==")
	await _new_street()
	player.position = Vector3(0.0, 0.0, 200.0)
	_advance(1.0)
	_set_state(GAME, "baixando", 0.3)
	_set_state(OTHER, "fila")
	_advance(20.0)
	_check("nada existe: nem robô, nem escada", crew._robots.is_empty() and site_a.kit == null and site_b.kit == null)
	player.position = Vector3(0.0, 0.0, 8.0)
	_advance(0.3)
	_check("chegou perto no meio: já trabalhando, com a barriga certa", _scene(site_a) == "trabalho"
			and _scene(site_b) == "fila" and absf(_belly(crew._robots[1]) - 0.3) < 0.02)
	player.position = Vector3(0.0, 0.0, 200.0)
	_advance(0.6)
	var before: Vector3 = crew._robots[0].global_position
	_set_state(GAME, "pronto")
	_set_state(OTHER, "nada")
	_advance(10.0)
	_check("foi embora: tudo some, e ninguém se mexe", _seen_count() == 0 and site_a.kit == null and site_b.kit == null
			and crew._robots[0].global_position == before)
	player.position = Vector3(0.0, 0.0, 8.0)
	_advance(3.0)
	_check("voltou com tudo pronto: nada na porta, e nenhuma festa atrasada", _scene(site_a) == "vazia"
			and _scene(site_b) == "vazia" and parties == 0)


	# A divisa: quem já está à vista só some um pouco mais longe.
	player.position = Vector3(0.0, 0.0, 200.0)
	_set_state(GAME, "baixando", 0.3)
	_advance(1.0)
	player.position = Vector3(0.0, 0.0, 65.0)
	_advance(1.0)
	_check("a 65 m, na Alta, ainda não há ninguém", _seen_count() == 0 and site_a.kit == null)
	player.position = Vector3(0.0, 0.0, 55.0)
	_advance(1.0)
	_check("a 55 m eles estão lá", _scene(site_a) == "trabalho")
	player.position = Vector3(0.0, 0.0, 65.0)
	_advance(1.0)
	_check("de volta aos 65 m, não piscam", _scene(site_a) == "trabalho")
	player.position = Vector3(0.0, 0.0, 45.0)
	app.set_quality("leve")
	_advance(1.0)
	_check("na Leve, a 45 m não há ninguém", _seen_count() == 0 and site_a.kit == null)
	app.set_quality("alta")


func _test_quality() -> void:
	print("== a qualidade ==")
	await _new_street("baixando")
	_advance(2.0)
	_check("na Alta há sombra", _shadow_count() > 0)
	_check("de dia, nenhum brilho no chão", not crew._glow.visible)
	crew.set_night(1.0)
	_advance(STEP)
	_check("de noite, a barriga clareia a neve", crew._glow.visible and crew._glow.light_energy > 0.3)
	app.set_quality("leve")
	_advance(1.0)
	_check("trocou para a Leve no meio: a mesma cena, sem sombra e sem a luz no chão", _scene(site_a) == "trabalho"
			and _shadow_count() == 0 and not crew._glow.visible)
	_set_state(GAME, "pronto")
	_advance(3.0)
	_check("a mesma festa, sem fagulha nem neve voando", parties == 1 and not crew._sparks.emitting
			and not crew._puffs.any(func(puff: GPUParticles3D) -> bool: return puff.emitting))
	app.set_quality("alta")
	_advance(LONG)
	_check("de volta à Alta no meio da saída: nada sobra", _scene(site_a) == "vazia")
	app.set_quality("leve")
	await _new_street()
	_advance(1.0)
	for state: String in ["fila", "baixando", "pausado", "pronto"]:
		_set_state(GAME, state, 0.5)
		_advance(LONG)
		_check("na Leve, %s: a mesma cena" % state, _scene(site_a) == SCENE_OF[state])
	_check("e a festa", parties == 1)
	app.set_quality("alta")


func _test_player_in_the_way() -> void:
	print("== o jogador no meio ==")
	await _new_street("baixando")
	_advance(2.0)
	_check("nada da equipe tem colisão: não dá para prender ninguém",
			crew.find_children("*", "CollisionObject3D", true, false).is_empty())
	# Parado bem no lugar de cada um, em cada cena.
	var closest := INF
	for index: int in [1, 2]:
		player.position = crew._robots[index].global_position
		_advance(1.5)
		for i: int in 60:
			_advance(STEP)
			for robot: Node3D in crew._robots:
				if robot.climbed <= 0.0:
					closest = minf(closest, _flat(robot.global_position, player.position))
	_check("quem está no chão abre passagem (%.2f m)" % closest, closest > 0.5)
	_check_strays()
	var wrong: Array[String] = []
	for spot: String in ["escada", "caixa", "caminho", "entrada"]:
		for to: String in ["nada", "pronto", "pausado"]:
			await _new_street()
			_advance(1.0)
			player.position = {"escada": crew_spot("escada"), "caixa": crew_spot("caixa"), "caminho": Vector3(-6.0, 0.0, 6.0),
					"entrada": Vector3(0.0, 0.0, 1.7)}[spot]
			_set_state(GAME, "baixando", 0.2)
			_advance(45.0)
			if site_a.kit == null or not site_a.kit.is_ladder_ready() or not site_a.kit.is_box_ready() or _climbing_count() != 1:
				wrong.append("%s: não trabalham" % spot)
			_set_state(GAME, to)
			_advance(LONG)
			if to != "pausado" and _scene(site_a) != SCENE_OF[to]:
				wrong.append("%s, %s: ficou %s" % [spot, to, _scene(site_a)])
			elif to == "pausado" and crew._robots.any(func(robot: Node3D) -> bool: return not _is_asleep(robot)):
				wrong.append("%s: não cochilam" % spot)
	_check("parado no lugar deles, o trabalho anda e acaba do mesmo jeito %s" % [wrong if wrong else ""], wrong.is_empty())
	player.position = Vector3(0.0, 0.0, 8.0)


func crew_spot(what: String) -> Vector3:
	return crew_script.Site.new().lamp * Vector3(1.0, 0.0, 0.0) + Vector3(0.0, 0.0, 0.2) if what == "escada" else Vector3(-1.0, 0.0, 0.35)


func _test_door_goes_away() -> void:
	print("== a porta some ou muda de jogo ==")
	await _new_street("baixando")
	_set_state(OTHER, "fila")
	_advance(2.0)
	portal_a.free()
	_advance(1.0)
	_check("a porta saiu do mundo: o trio e a escada saem com ela", crew._sites.size() == 1 and not is_instance_valid(portal_a)
			and _scene(site_b) == "fila")
	portal_a = null

	await _new_street("baixando")
	_advance(2.0)
	portal_a.app_id = OTHER
	_advance(LONG)
	_check("a porta trocou de jogo (um que não baixa): eles saem", _scene(site_a) == "vazia" and parties == 0)
	portal_a.app_id = GAME
	_advance(LONG)
	crew.remove_site(portal_a)
	_check("tirada da lista: nada sobra, na hora", _seen_count() == 0 and crew._sites.size() == 1)
	_advance(2.0)
	var points := PackedVector3Array([Vector3(-8, 0, 6), Vector3(0, 0, 1.6)])
	crew.add_site(portal_a, points)
	crew.add_site(portal_a, points)
	_check("pôr a mesma porta duas vezes não a repete", crew._sites.size() == 2)
	portal_b.installable = false
	_set_state(OTHER, "baixando")
	_check("a porta que não instala está sempre pronta: não chama ninguém",
			crew._state_of(crew._sites[0]) == watch.State.READY)


## O trio nunca para no meio do caminho com alguém precisando dele.
func _test_stuck() -> void:
	print("== ninguém trava no caminho ==")
	var wrong: Array[String] = []
	for leaving: float in [12.0, 13.0, 14.0, 15.0]:
		for paused: float in [2.0, 5.0, 8.0]:
			await _new_street("baixando")
			_advance(5.0)
			_set_state(GAME, "nada")
			_advance(leaving)
			_set_state(GAME, "pausado")
			_advance(paused)
			_set_state(OTHER, "baixando")
			_advance(LONG)
			if _scene(site_a) != "fila" or _scene(site_b) != "trabalho":
				wrong.append("%d s e %d s: %s, %s" % [leaving, paused, _scene(site_a), _scene(site_b)])
	_check("indo embora, uma pausa e outro download: eles chegam ao outro %s" % [wrong if wrong else ""], wrong.is_empty())

	var robot: Node3D = crew._robots[0]
	robot.wait_along = INF
	robot.go_home(1.0, robot.Act.STAND)
	_check("a volta nunca herda a espera de outra volta", robot.wait_along == -INF)

	await _new_street()
	_advance(1.0)
	_set_state(GAME, "pausado")
	_advance(5.0)
	_check("a caminho de uma porta já pausada, vêm os três", _seen_count() == 3)
	_advance(LONG)
	_check("e cochilam", _scene(site_a) == "cochilo")

	# Pronto com gente ainda embaixo da neve: ninguém pula lá dentro nem fica pela metade.
	var buried_hops := 0
	var halves := 0
	for wait: float in [0.3, 0.6, 1.0, 1.9, 2.2, 3.2, 3.5]:
		await _new_street()
		_advance(1.0)
		_set_state(GAME, "baixando", 0.9)
		_advance(wait)
		_set_state(GAME, "pronto")
		for i: int in 150:
			_advance(STEP)
			for other: Node3D in crew._robots:
				if other.buried > 0.0 and other.is_playing():
					buried_hops += 1
				if i == 100 and other.buried > 0.0 and other.buried < 1.0:
					halves += 1
		_advance(LONG)
		_check("pronto %.1f s depois de saírem: tudo se acerta" % wait, _scene(site_a) == "vazia" and parties == 1)
	_check("ninguém pula embaixo da neve (%d) nem festeja meio enterrado (%d)" % [buried_hops, halves],
			buried_hops == 0 and halves == 0)


func _test_player_by_the_door() -> void:
	print("== o jogador parado perto da porta ==")
	# Quem cochilava com alguém em cima vai a pé até a escada, e só então sobe. A segunda
	# porta é estreita: ali o jogador fica no lugar do cochilo e no da escada ao mesmo tempo.
	for narrow: bool in [false, true]:
		await _new_street("pausado")
		if narrow:
			site_a.lamp.x = 0.6
			site_a.box_x = -1.0
		_advance(1.0)
		var foot: Vector3 = site_a.ladder_place().origin
		player.position = (site_a.seat(0) + foot) / 2.0 + Vector3(0.0, 0.0, 0.3) if narrow else site_a.seat(0) + Vector3(0.0, 0.0, 0.5)
		_advance(6.0)
		_set_state(GAME, "baixando", 0.5)
		var from := -1.0
		var fastest := 0.0
		var last: Vector3 = crew._robots[0].global_position
		for i: int in 600:
			_advance(STEP)
			var climber: Node3D = crew._robots[0]
			fastest = maxf(fastest, climber._model.global_position.distance_to(last) / STEP if i > 0 else 0.0)
			last = climber._model.global_position
			if from < 0.0 and climber.climbed > 0.0:
				from = _flat(climber.global_position, foot)
		_check("ele sobe de perto da escada%s (de %.2f m, até %.1f m/s)" % [", na porta estreita" if narrow else "", from, fastest],
				from >= 0.0 and from < 1.0 and fastest < 2.5)
	# E a saída não depende de o jogador sair da frente.
	var wrong: Array[String] = []
	for spot: Vector3 in [Vector3(-0.25, 0.0, 1.05), Vector3(0.13, 0.0, 1.27), Vector3(-0.26, 0.0, 1.49), Vector3(0.0, 0.0, 1.71)]:
		await _new_street("baixando")
		player.position = spot
		_advance(4.0)
		_set_state(GAME, "pausado")
		_advance(12.0)
		_set_state(GAME, "nada")
		_advance(45.0)
		_set_state(OTHER, "baixando")
		_advance(LONG)
		if _scene(site_a) != "vazia" or _scene(site_b) != "trabalho":
			wrong.append("%s: %s, %s" % [spot, _scene(site_a), _scene(site_b)])
	_check("com ele parado ali, eles saem do mesmo jeito %s" % [wrong if wrong else ""], wrong.is_empty())
	player.position = Vector3(0.0, 0.0, 8.0)


func _test_details() -> void:
	print("== os detalhes ==")
	await _new_street("baixando")
	_advance(1.0)
	_check("a tampa da caixa abre de verdade", absf(site_a.kit._lid.rotation.x) > 1.0)
	var wobbled := false
	var slammed := false
	for i: int in 1200:
		_advance(STEP)
		wobbled = wobbled or crew._robots[0]._gesture == crew._robots[0].Gesture.WOBBLE
		slammed = slammed or (crew._mishap == crew_script.Mishap.LID and absf(site_a.kit._lid.rotation.x) < 0.1)
	_check("em 40 s de trabalho há trapalhada: a escada balança e a tampa cai", wobbled and slammed)
	player.position = Vector3(3.0, 0.0, 2.0)
	_advance(1.5)
	var bulb: Node3D = crew._robots[1]
	var way := bulb.global_basis.inverse() * (player.position - bulb.global_position)
	_check("quem chega perto é notado", absf(bulb._parts["head"].rotation.y) > 0.3
			and signf(bulb._parts["head"].rotation.y) == signf(way.x))
	player.position = Vector3(0.0, 0.0, 8.0)
	_set_state(GAME, "pronto")
	_advance(7.0)
	_check("a música da festa toca inteira: nenhum passo toma a voz dela", crew._voices.filter(
			func(voice: AudioStreamPlayer3D) -> bool: return voice.stream == crew_script.PARTY_SOUND).size() == 1)
	_check("e os passos soam", crew._voices.any(
			func(voice: AudioStreamPlayer3D) -> bool: return voice.stream in crew_script.STEP_SOUNDS))
	_set_state(GAME, "baixando", 0.1)
	_advance(30.0)
	_check("o mesmo jogo volta a baixar enquanto guardam: a lâmpada está na mão (veio \"%s\")" % _scene(site_a),
			_scene(site_a) == "trabalho")


func _test_leftovers() -> void:
	print("== nada sobra ==")
	await _new_street()
	_advance(1.0)
	_set_state(GAME, "baixando", 0.5)
	_advance(LONG)
	_set_state(GAME, "pronto")
	_advance(LONG)
	await _frames(2)
	var nodes := crew.get_child_count()
	for i: int in 10:
		_set_state(GAME, ["fila", "baixando", "pausado"][i % 3], 0.5)
		_advance(3.0 + 5.0 * (i % 4))
		_set_state(GAME, "nada" if i % 2 == 0 else "pronto")
		_advance(LONG)
	await _frames(2)
	_check("dez downloads depois, os mesmos %d nós (são %d)" % [nodes, crew.get_child_count()], crew.get_child_count() == nodes)
	_check("e a cena vazia", _scene(site_a) == "vazia" and pops == 0)


# --- O que o jogador vê --------------------------------------------------------

## A cena desta porta: vazia, fila, trabalho ou cochilo. Qualquer outra coisa vem escrita.
func _scene(site: RefCounted) -> String:
	var here := []
	for robot: Node3D in crew._robots:
		if _is_seen(robot) and (crew._site == site):
			here.append(robot)
	var has_kit: bool = site.kit != null
	var kit_down: bool = has_kit and site.kit.is_ladder_ready() and site.kit.is_box_ready() \
			and site.kit.ladder.global_position.distance_to(site.ladder_place().origin) < 0.01 \
			and site.kit.box.global_position.distance_to(site.box_place().origin) < 0.01 \
			and site.kit.ladder.visible and site.kit.box.visible
	if has_kit and site.kit.lid_open != (here.size() == 3 and site.state == watch.State.DOWNLOADING) and kit_down \
			and crew._mishap != crew_script.Mishap.LID:
		return "a tampa da caixa ficou %s" % ("aberta" if site.kit.lid_open else "fechada")
	if here.is_empty():
		return "fila" if kit_down else ("vazia" if not has_kit else "sobrou a escada")
	if here.size() == 3 and kit_down:
		if here.all(_is_asleep):
			return "cochilo"
		var climber: Node3D = here[0]
		if climber.climbed > 0.5 and _flat(here[1].global_position, site.ladder_place().origin) < 1.0 \
				and _flat(here[2].global_position, site.box_place().origin) < 0.75 and _climbing_count() == 1:
			return "trabalho" if here[1]._bulb.is_visible_in_tree() else "o da lâmpada está sem ela"
	return "%d robôs, escada no lugar: %s" % [here.size(), kit_down]


func _is_seen(robot: Node3D) -> bool:
	return robot.is_visible_in_tree() and robot.buried < 1.0


## Sentado (o corpo baixo e as pernas para a frente), de olhos fechados, no chão.
func _is_asleep(robot: Node3D) -> bool:
	return _is_seen(robot) and robot.climbed <= 0.0 and robot.body.position.y < 0.08 \
			and robot._parts["leg_left"].rotation.x < -1.2 and robot._parts["eyes"].scale.y < 0.2


func _belly(robot: Node3D) -> float:
	return robot._parts["belly"].get_instance_shader_parameter("fill")


func _head_top(robot: Node3D) -> float:
	return (robot._parts["head"].global_transform * Vector3(0.0, 0.278, 0.0)).y


func _seen_count() -> int:
	return crew._robots.filter(_is_seen).size()


func _on_path_count() -> int:
	return crew._robots.filter(func(robot: Node3D) -> bool: return robot.on_path).size()


func _climbing_count() -> int:
	return crew._robots.filter(func(robot: Node3D) -> bool: return robot.climbed > 0.5).size()


func _hopping_count() -> int:
	return crew._robots.filter(func(robot: Node3D) -> bool: return robot._parts["body"].global_position.y > 0.2 and robot.climbed <= 0.0).size()


func _shadow_count() -> int:
	return crew.find_children("*", "MeshInstance3D", true, false).filter(func(mesh: MeshInstance3D) -> bool:
			return mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF).size()


## As duas portas com estes estados: o trio está na que baixa; senão, na pausada.
func _expected_pair(a: String, b: String) -> Array:
	var pair := [SCENE_OF[a], SCENE_OF[b]]
	if a == b and a in ["baixando", "pausado"]:
		return [[pair[0], "fila"], ["fila", pair[1]]]
	if a == "pausado" and b == "baixando":
		pair[0] = "fila"
	if b == "pausado" and a == "baixando":
		pair[1] = "fila"
	return [pair]


# --- A rua e o relógio ----------------------------------------------------------

## Duas portas, um caminho curvo para cada uma, e o jogador na frente da primeira.
func _new_street(state: String = "nada", progress: float = 0.5) -> void:
	for node: Node in [crew, portal_a, portal_b]:
		if node != null and is_instance_valid(node):
			node.free()
	_set_state(GAME, state, progress)
	_set_state(OTHER, "nada")
	player.position = Vector3(0.0, 0.0, 8.0)
	portal_a = _new_portal(GAME, DOOR_A)
	portal_b = _new_portal(OTHER, DOOR_B)
	crew = crew_script.new()
	root.add_child(crew)
	crew.set_process(false)
	site_a = crew.add_site(portal_a, _curve(DOOR_A))
	site_b = crew.add_site(portal_b, _curve(DOOR_B))
	parties = 0
	pops = 0
	tightest = INF
	_was_party = false
	_was_seen = [false, false, false]
	await process_frame


func _new_portal(app_id: int, at: Vector3) -> Node3D:
	var portal: Node3D = load("res://components/game_portal/game_portal.tscn").instantiate()
	portal.app_id = app_id
	portal.display_name = "Aventura Inventada"
	portal.installable = true
	portal.position = at
	root.add_child(portal)
	return portal


func _curve(door: Vector3) -> PackedVector3Array:
	var curve := Curve3D.new()
	curve.add_point(Vector3(-12.0, 0.0, 9.0), Vector3.ZERO, Vector3(4.0, 0.0, 0.0))
	curve.add_point(door + Vector3(-3.0, 0.0, 4.5), Vector3(-3.0, 0.0, 0.5), Vector3(2.0, 0.0, -0.5))
	curve.add_point(door + Vector3(0.0, 0.0, 1.7), Vector3(-0.3, 0.0, 1.5))
	return curve.get_baked_points()


## Adianta a equipe aos passinhos, e confere em cada um o que nunca pode acontecer.
func _advance(seconds: float) -> void:
	for i: int in maxi(roundi(seconds / STEP), 1):
		crew.advance(STEP)
		var is_party: bool = crew.get_mode() == crew_script.Mode.PARTY
		if is_party and not _was_party:
			parties += 1
		_was_party = is_party
		if _on_path_count() == 3 and _seen_count() == 3:
			for pair: Array in [[0, 1], [0, 2], [1, 2]]:
				tightest = minf(tightest, _flat(crew._robots[pair[0]].global_position, crew._robots[pair[1]].global_position))
		for index: int in crew._robots.size():
			var robot: Node3D = crew._robots[index]
			var seen := _is_seen(robot)
			# Aparecer e sumir, só dentro da neve, no começo do caminho.
			if seen != _was_seen[index] and robot.buried < 0.8:
				pops += 1
			_was_seen[index] = seen
			if seen:
				_check_place(robot)


func _check_place(robot: Node3D) -> void:
	var at := robot.global_position
	if not at.is_finite():
		strays.append("posição inválida")
	elif robot.on_path:
		var away := _flat(at, robot._path.get_closest_point(at))
		if away > 1.3:
			strays.append("%.1f m fora do caminho" % away)
	elif robot.climbed <= 0.0 and crew._site != null:
		var local: Vector3 = crew._site.frame().affine_inverse() * at
		if local.z < crew._site.wall_z + WALL_ROOM or absf(local.x) > 4.0 or local.z > 4.0:
			strays.append("em %s, no espaço da porta" % local)


func _check_strays() -> void:
	_check("ninguém saiu do caminho nem entrou na parede (%d) %s" % [strays.size(), strays[0] if strays else ""], strays.is_empty())
	strays.clear()


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# --- A Steam inventada (como no check_portal_state) ------------------------------

func _fake_steam() -> void:
	folder = OS.get_temp_dir().replace("\\", "/").path_join("game_hub_equipe_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(folder + "/steamapps")
	DirAccess.make_dir_recursive_absolute(folder + "/logs")
	backend = SteamClientTestLibrary.new(folder, "teste")
	load("res://autoload/platform/steam_client.gd")._backend = backend
	root.get_node("SteamLibrary").reload()
	if watch._timer != null:
		watch._timer.stop()
	watch._installs.clear()
	watch.clock = func() -> float: return now
	watch._files = watch.SteamFiles.new(folder, func(path: String) -> int: return _mtimes.get(path, 0))
	if not hub.woke_up.is_connected(watch._check):
		hub.woke_up.connect(watch._check)
	var launcher := root.get_node("GameLauncher")
	launcher._poll_timer.paused = true


## A Steam fica neste estado, e o vigia olha. "progress" = -1: sem porcentagem ainda.
func _set_state(app_id: int, state: String, progress: float = 0.5) -> void:
	watch._installs.erase(app_id)
	_write_state(app_id, state, progress)
	watch._files.read()
	watch._update_installs(true)
	if state == "pedido":
		var install = watch.Install.new()
		install.state = watch.State.REQUESTED
		install.requested_at = now
		watch._installs[app_id] = install
	elif state in ["baixando", "pausado"]:
		# Sem o log da velocidade, o vigia ainda não diria nenhuma porcentagem.
		watch._installs[app_id].progress = progress


func _write_state(app_id: int, state: String, progress: float) -> void:
	var path := "%s/steamapps/appmanifest_%d.acf" % [folder, app_id]
	now += 60.0
	backend.updating[app_id] = state == "baixando"
	if state in ["nada", "pedido"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
		return
	var flags: int = {"fila": QUEUED_FLAGS, "baixando": STARTED_FLAGS, "pausado": STARTED_FLAGS, "pronto": READY_FLAGS}[state]
	var text := "\"AppState\"\n{\n"
	var fields := {"appid": app_id, "name": "Aventura Inventada", "StateFlags": flags, "installdir": "Aventura",
			"BytesToDownload": TOTAL, "BytesDownloaded": int(TOTAL * maxf(progress, 0.0))}
	for key: String in fields:
		text += "\t\"%s\"\t\t\"%s\"\n" % [key, fields[key]]
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text + "}\n")
	file.close()
	# Uma pausa só conta depois de 15 s sem a Steam mexer no arquivo.
	_mtimes[path] = int(now) - (30 if state == "pausado" else 0)


func _wait_watch() -> void:
	var limit := Time.get_ticks_msec() + 10000
	while watch._task != -1 and Time.get_ticks_msec() < limit:
		await process_frame


func _remove_folder(path: String) -> void:
	for sub in DirAccess.get_directories_at(path):
		_remove_folder(path + "/" + sub)
	for file_name in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path + "/" + file_name)
	DirAccess.remove_absolute(path)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
