class_name Center
extends Node3D
## O CENTRO DE PEDRA (Fase 28.5): a praça redonda com a fonte, as onze fachadas, os cinco arcos e
## as ruas curtas até o portão de cada ponta. Onde cada coisa fica é conta do CenterPlan; aqui se
## constrói, aos pedaços, como na vila.
##
## UM ARCO ESTÁ ABERTO quando há jogo pronto em algum bairro da ponta dele (e, na ponta com lugar
## próprio, quando há jogo dela na conta: as portas de lá instalam). Aí a rua curta está de pé.
## Senão o portão de ferro está fechado, com um jardim atrás. A biblioteca muda com o hub aberto:
## o centro ouve, monta a parte nova escondida e troca as duas de uma vez, quando ninguém está
## por perto. Nada mais anda.
##
## A LUZ: de dia, o chão devolve luz quente às fachadas na sombra (CenterKit.set_day). De noite,
## acendem os lampiões, a galeria das arcadas, a fonte e parte das janelas. Na Leve há menos luzes,
## e nenhuma faz sombra; trocar a qualidade no menu vale na hora.
##
## Uso:
##   var center := Center.new()
##   add_child(center)
##   center.setup(plano, "alta")
##   while center.build_next(): await get_tree().process_frame

## Um arco abriu ou fechou, e a rua dele já está (ou não está mais) de pé.
signal exit_changed(tip_id: String, is_open: bool)

const NODE_NAME: String = "Center"
## O brilho das janelas, de dia (x) e de noite (y): as acesas e as escuras.
const LIT: Vector2 = Vector2(0.14, 1.45)
const DIM: Vector2 = Vector2(0.02, 0.10)
## O encosto e o assento do banco, para quem esbarra nele: o meio e o tamanho (m).
const BENCH_SEAT: AABB = AABB(Vector3(-0.88, 0.0, -0.22), Vector3(1.76, 0.45, 0.48))
const BENCH_BACK: AABB = AABB(Vector3(-0.88, 0.0, -0.36), Vector3(1.76, 0.94, 0.16))
## A terra do canteiro, de onde a árvore sai (m).
const PLANTER_SOIL: float = 0.42
## Com o jogador neste pedaço, atrás ou embaixo do arco, a rua espera para mudar (m): para cada
## lado, da praça para fora.
const WAIT_SIDE: float = 14.0
const WAIT_ALONG: Vector2 = Vector2(-3.0, 46.0)


## O que há atrás de um arco agora.
class Gate extends RefCounted:
	var exit: CenterPlan.Exit
	var part: CenterPart
	var is_open: bool = false
	## O que a biblioteca pede agora.
	var wanted: bool = false
	## A parte nova, ainda escondida, e o que falta montar dela.
	var next: CenterPart
	var next_open: bool = false
	var steps: Array[Callable] = []


var _plan: CenterPlan
var _level: String = "alta"
var _plaza: CenterPart
var _fountain: CenterFountain
var _dressing: CenterDressing
var _pigeons: PigeonFlock
var _dog: Dog
var _caretakers: Caretakers
var _life: CenterChores
var _gates: Array[Gate] = []
var _steps: Array[Callable] = []
var _night: float = 0.0
var _windows: float = 0.0


func setup(plan: CenterPlan, level: String) -> void:
	name = NODE_NAME
	add_to_group("city_night")
	add_to_group("city_windows")
	_plan = plan
	_level = level
	_plaza = _new_part("Plaza")
	_fountain = CenterFountain.new()
	add_child(_fountain)
	_dressing = CenterDressing.new()
	add_child(_dressing)
	_steps = [_build_floor]
	for mat_name: String in ["stone", "rock", "brick", "wood", "moss", "bark"]:
		_steps.append(_warm_material.bind(mat_name))
	for piece: StringName in [&"fountain", &"arcade", &"bench", &"lamp_post", &"arch_vila", &"arch_mata", &"arch_galpoes", &"arch_torres", &"arch_sobrados", &"arch_gate", &"awning", &"cafe_table", &"cafe_chair", &"flower_box"]:
		_steps.append(_warm_piece.bind(piece))
	_steps.append(_fountain.setup_structure.bind(_plaza))
	_steps.append(_fountain.setup_effects.bind(_plaza, level))
	var tiles := CenterKit.TILES.keys()
	for i: int in plan.facades.size():
		_steps.append(CenterHouse.build.bind(_plaza, plan.facades[i], tiles[i % tiles.size()]))
	for exit: CenterPlan.Exit in plan.exits:
		_steps.append(CenterArch.build.bind(_plaza, exit))
	_steps.append_array([
		_build_furniture,
		_plaza.build_next,
		_plan_pigeons,
		_plan_corn,
		_plan_leaves,
		_plan_dog,
		_setup_dressing,
		_dressing.build_next,
		_build_pigeons,
		_build_dog,
		_build_caretakers,
	] as Array[Callable])
	for exit: CenterPlan.Exit in plan.exits:
		var gate := Gate.new()
		gate.exit = exit
		_gates.append(gate)
		_steps.append(_advance.bind(gate))
	_look_at_library()
	set_process(false)
	InstallWatch.state_changed.connect(_on_install_changed)
	OwnedGames.loaded.connect(_look_at_library)
	AppConfig.settings_changed.connect(_on_settings_changed)


## Constrói o próximo pedaço. Falso quando acabou.
func build_next() -> bool:
	if _steps.is_empty():
		return false
	if not _steps[0].call():  # um passo que devolve true roda de novo
		_steps.pop_front()
	if _steps.is_empty():
		_apply_night()
		_look_at_library()  # a biblioteca pode ter mudado durante a montagem
	return not _steps.is_empty()


func get_plan() -> CenterPlan:
	return _plan


func get_fountain() -> CenterFountain:
	return _fountain


func get_dressing() -> CenterDressing:
	return _dressing


func get_pigeons() -> PigeonFlock:
	return _pigeons


func get_dog() -> Dog:
	return _dog


func get_caretakers() -> Caretakers:
	return _caretakers


## O arco desta ponta está aberto, com a rua de pé?
func is_open(tip_id: String) -> bool:
	return _gates.any(func(gate: Gate) -> bool: return gate.exit.tip.id == tip_id and gate.is_open)


## Os ids das pontas que estão com o arco aberto agora.
func open_tips() -> Array[String]:
	var result: Array[String] = []
	for gate: Gate in _gates:
		if gate.is_open:
			result.append(gate.exit.tip.id)
	return result


## Todas as luzes do centro, acesas ou não.
func get_lights() -> Array[OmniLight3D]:
	var lights := _plaza.lights.duplicate()
	if _dressing != null:
		lights.append_array(_dressing.lights)
	for gate: Gate in _gates:
		if gate.part != null:
			lights.append_array(gate.part.lights)
	return lights


# --- A hora e a qualidade ----------------------------------------------------------

## 0 = dia, 1 = noite.
func set_night(night: float) -> void:
	_night = clampf(night, 0.0, 1.0)
	_apply_night()


## Quanto das janelas da cidade está aceso: começa antes da noite.
func set_windows(amount: float) -> void:
	_windows = clampf(amount, 0.0, 1.0)
	_apply_night()


func _apply_night() -> void:
	var evening := _evening()
	CenterKit.set_day(1.0 - evening)
	for i: int in 2:
		var glow := LIT if i == 0 else DIM
		CenterPart.panes()[i].set_shader_parameter("glow", lerpf(glow.x, glow.y, evening))
	_fountain.set_evening(evening)
	if _dressing != null:
		_dressing.set_evening(evening)
	if _pigeons != null:
		_pigeons.set_night(_night)
	for part: CenterPart in _parts():
		part.set_evening(evening)


func _evening() -> float:
	return maxf(_night, _windows * 0.8)


func _on_settings_changed(section: String, key: String) -> void:
	if section != "video" or key != "quality":
		return
	_level = AppConfig.get_quality()
	_fountain.set_level(_level)
	if _dressing != null:
		_dressing.set_level(_level)
	for part: CenterPart in _parts():
		part.set_level(_level)


func _parts() -> Array[CenterPart]:
	var parts: Array[CenterPart] = [_plaza]
	for gate: Gate in _gates:
		for part: CenterPart in [gate.part, gate.next]:
			if part != null:
				parts.append(part)
	return parts


func _new_part(part_name: String) -> CenterPart:
	var part := CenterPart.new()
	part.name = part_name
	add_child(part)
	part.set_level(_level)
	part.set_evening(_evening())
	return part


# --- A praça -----------------------------------------------------------------------

func _build_floor() -> void:
	_plaza.add_child(CenterFloor.plaza())
	var disc := CylinderShape3D.new()
	disc.radius = CenterPlan.FLOOR_RADIUS - CenterFloor.SLOPE
	disc.height = 0.5
	_plaza.add_floor(disc, Transform3D.IDENTITY, disc.height)


## Carrega um material PBR do CenterKit por quadro antes dos .glb, dividindo o custo da abertura.
func _warm_material(mat_name: String) -> void:
	CenterKit.material(mat_name)


## Carrega um .glb do CenterKit por quadro antes da montagem, evitando engasgo > 50 ms na abertura.
func _warm_piece(piece: StringName) -> void:
	CenterKit.mesh(piece)


## Os bancos, os lampiões e as árvores nos canteiros.
func _build_furniture() -> void:
	for bench: CenterPlan.Piece in _plan.benches:
		_plaza.batch.add(&"bench", bench.place)
		for box: AABB in [BENCH_SEAT, BENCH_BACK]:
			_plaza.add_solid(bench.place * Transform3D(Basis.IDENTITY, box.get_center()), box.size)
	for i: int in _plan.lamps.size():
		# Um de cada dois dá luz em toda qualidade; são esses que fazem sombra na Alta.
		_plaza.add_lamp(_plan.lamps[i].place, CenterArch.LAMP_LIGHT, i % 2, i % 2 == 0)
	for tree: CenterPlan.Piece in _plan.trees:
		_plaza.batch.add_mesh(CenterMasonry.planter(), tree.place)
		_plaza.add_round_solid(tree.place.origin, CenterPlan.PLANTER_RADIUS, CenterMasonry.PLANTER_HEIGHT)
	_plaza.add_trees(_plan.trees, PLANTER_SOIL)


## Os pombos, o cachorro e os dois robozinhos da praça (28.11), um pedaço por quadro.
func _plan_pigeons() -> void:
	_life = CenterChores.begin(_plan)
	_life.plan_pigeons(_plan)


func _plan_corn() -> bool:
	return _life.plan_corn_next(_plan)


func _plan_leaves() -> bool:
	return _life.plan_leaves_next(_plan)


func _plan_dog() -> void:
	_life.plan_dog(_plan)


func _setup_dressing() -> void:
	_dressing.setup(_plan, _life, _level)
	_dressing.set_evening(_evening())


func _build_pigeons() -> void:
	_pigeons = PigeonFlock.new()
	_pigeons.name = "Pigeons"
	_pigeons.setup(_life.pigeon_points, _life.pigeon_ledges, CenterChores.is_floor_free.bind(_plan, CenterChores.PIGEON_ROOM))
	add_child(_pigeons)
	_pigeons.set_night(_night)


func _build_dog() -> void:
	_dog = Dog.new()
	_dog.name = "Dog"
	_dog.setup(_life.place, _life.dog_sniffs, _life.dog_rests, CenterChores.is_floor_free.bind(_plan, CenterChores.DOG_ROOM))
	add_child(_dog)


func _build_caretakers() -> void:
	_caretakers = Caretakers.new()
	_caretakers.name = "Caretakers"
	_caretakers.setup(_life.place, _life.chores, CenterChores.leaf_pile())
	_caretakers.fed.connect(_pigeons.feed_at)
	add_child(_caretakers)
	_life = null


# --- Os arcos que abrem e fecham -----------------------------------------------------

## Há aonde ir por esta saída?
func _has_games(exit: CenterPlan.Exit) -> bool:
	var is_place := Profiles.world().place_of(exit.tip) != null
	return OwnedGames.get_games().any(func(game: SteamGame) -> bool:
		return (is_place or InstallWatch.state_of(game.app_id) == InstallWatch.State.READY) \
				and GameCategories.get_category_id(game.app_id) in exit.tip.categories)


func _on_install_changed(_app_id: int, _state: InstallWatch.State) -> void:
	_look_at_library()


func _look_at_library() -> void:
	for gate: Gate in _gates:
		gate.wanted = _has_games(gate.exit)
	if _steps.is_empty():
		set_process(_gates.any(_is_stale))


func _is_stale(gate: Gate) -> bool:
	return gate.next != null or gate.part == null or gate.is_open != gate.wanted


## Só roda enquanto há arco para mudar, um passo por quadro. Com o mundo em pausa, espera.
func _process(_delta: float) -> void:
	for gate: Gate in _gates:
		if _is_stale(gate):
			_advance(gate)
			return
	set_process(false)


## O próximo passo da troca do que há atrás de um arco. Falso quando ela acabou.
func _advance(gate: Gate) -> bool:
	if gate.next == null:
		gate.next_open = gate.wanted
		gate.next = _new_part("%s_%s" % ["Street" if gate.next_open else "Garden", gate.exit.tip.id])
		# Escondida e sem corpo até ficar pronta.
		gate.next.visible = false
		gate.next.process_mode = Node.PROCESS_MODE_DISABLED
		if not gate.next_open:
			gate.steps = [CenterArch.build_garden.bind(gate.next, gate.exit)]
		elif not gate.exit.houses.is_empty():
			gate.steps = CenterArch.street_steps(gate.next, gate.exit)
		gate.steps.append(gate.next.build_next)
		return true
	if not gate.steps.is_empty():
		if not gate.steps[0].call():
			gate.steps.pop_front()
		return true
	if gate.next_open != gate.wanted:  # a biblioteca mudou de ideia no meio
		gate.next.free()
		gate.next = null
		return false
	if gate.part != null and _is_someone_there(gate.exit):
		return true
	if gate.part != null:
		gate.part.free()
	gate.part = gate.next
	gate.is_open = gate.next_open
	gate.next = null
	gate.part.visible = true
	gate.part.process_mode = Node.PROCESS_MODE_INHERIT
	exit_changed.emit(gate.exit.tip.id, gate.is_open)
	return false


func _is_someone_there(exit: CenterPlan.Exit) -> bool:
	var to_local := exit.arch.place.affine_inverse()
	return get_tree().get_nodes_in_group("player").any(func(player: Node) -> bool:
		var spot := to_local * (player as Node3D).global_position
		return absf(spot.x) < WAIT_SIDE and -spot.z > WAIT_ALONG.x and -spot.z < WAIT_ALONG.y)
