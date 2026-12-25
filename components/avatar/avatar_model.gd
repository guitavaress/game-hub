class_name AvatarModel
extends RefCounted
## QUAL CORPO MOSTRAR (Fase 25.1): escolhe o modelo de uma receita e o carrega. Só o
## AvatarBody conhece esta peça, e ele não sabe de onde o modelo veio.
##
## Cada receita tem uma CHAVE (key_of): duas receitas com a mesma chave usam o mesmo modelo, e
## só as cores mudam. O at_hand() devolve o modelo se ele já está na memória; se não, o ask()
## o carrega em segundo plano e avisa. Todos os que esperam a mesma chave são avisados no
## mesmo quadro: é o que faz os dois corpos do jogador trocarem juntos.
##
## O avatar que a pessoa trouxe (Fase 25.17) não está na galeria: a chave dele é "trazido_..."
## (25.18), o VrmReader entrega a cena, e o from_scene() a deixa no mesmo formato. O arquivo
## é achado pelo Avatars, pela chave, e nunca por um caminho.
##
## O avatar MONTADO (Fase 25.14): a chave dele é "montado_<corpo>_<peças>", e quem entrega a cena
## é o AvatarBuilder. É uma montagem por vez, e só das que alguém ainda espera: quem troca de
## peça dez vezes seguidas larga as do meio (drop), e a fila não cresce.
##
## O que não tem corpo (um arquivo que não abriu) mostra o Clássico.

const CLASSIC_SCENE: PackedScene = preload("res://assets/quaternius/animated_human.glb")
## O nó do .glb com a malha sem a cabeça (tools/blender/avatar_vrm.py).
const HEADLESS_NODE: String = "SemCabeca"
## A chave de um avatar trazido: o prefixo e 16 algarismos hexadecimais.
const IMPORT_PREFIX: String = "trazido_"
const IMPORT_DIGITS: int = 16
## A chave de um avatar montado.
const BUILT_PREFIX: String = "montado_"
## A ficha (AvatarCharacter) que a cena (o PackedScene) de um trazido ou de um montado leva.
const CARD: StringName = &"character"
## E a altura do colo de um montado (lap).
const LAP: StringName = &"lap"
## Os clipes foram feitos para os personagens da galeria, de tronco largo. No montado, que tem o
## tronco de gente, os pés do parado pareciam abertos demais: ficam nesta parte da distância.
const BUILT_STANCE: float = 0.78
## E quanto o peito se inclina a mais para a mão que não chega: o braço de gente é mais curto.
const BUILT_LEAN: float = deg_to_rad(14.0)
## Parado em pé, o corpo dobra um pouco os joelhos: os olhos descem para esta parte da altura que
## têm na pose em T (medido em 12 personagens: de 0,92 a 0,97).
const STANDING: float = 0.95

## A chave pedida.
var key: String
## O modelo, novo e fora da árvore: é de quem pediu.
var root: Node3D
## Da sola ao topo da cabeça (m).
var height: float
## A altura dos olhos (m), em pé e parado.
var eyes: float
## O modelo é pintado pelas cores da receita (o Clássico), e não pelos materiais dele?
var uses_palette: bool
## A malha inteira de um personagem e a sem cabeça (Fase 25.3), que não fica na árvore. null no
## Clássico, que só encolhe o osso, e no montado, que tem várias.
var whole: Mesh
var headless: Mesh
## O que cada malha do modelo mostra, na ordem delas na árvore: [a malha inteira, a pele do
## esqueleto, a malha sem a cabeça, a pele dela]. O AvatarBody troca uma pela outra.
## Vazio no Clássico.
var cuts: Array[Array] = []
## A ficha (altura, rosto) do avatar trazido ou montado; null nos da galeria.
var character: AvatarCharacter
## Parado, a distância entre os pés, em relação à do clipe; e quanto (m) o colo é mais alto que o de
## um corpo médio, para a mão de quem senta ficar em cima dele. E o AvatarHand.more_lean. Só o
## montado muda os três.
var stance: float = 1.0
var lap: float = 0.0
var lean: float = 0.0
## O material da frente de quem está transparente (avatar_front); null fora do montado.
var front: Material
## As cores de um montado são deste corpo: o material da malha → a cópia pintada (paint). Vazio
## nos outros.
var painted: Dictionary[Material, ShaderMaterial] = {}

## Enquanto um corpo a segura, o próximo igual não espera.
var _scene: PackedScene

## As cenas que algum corpo ainda usa.
static var _scenes: Dictionary[String, WeakRef] = {}
## Quem espera cada chave que está carregando.
static var _waiting: Dictionary[String, Array] = {}
## As que não abriram: não se tenta de novo.
static var _broken: Dictionary[String, bool] = {}
## Há uma pessoa sendo montada?
static var _building: bool = false


## Esta é a chave de um avatar trazido?
static func is_imported(id: String) -> bool:
	if not id.begins_with(IMPORT_PREFIX) or id.length() != IMPORT_PREFIX.length() + IMPORT_DIGITS:
		return false
	for digit in id.substr(IMPORT_PREFIX.length()):
		if not digit in "0123456789abcdef":
			return false
	return true


static func is_built(id: String) -> bool:
	return id.begins_with(BUILT_PREFIX)


## O modelo desta chave já falhou nesta execução?
static func is_broken(id: String) -> bool:
	return _broken.has(id)


static func key_of(spec: AvatarSpec) -> String:
	if spec != null and is_imported(spec.body):
		return spec.body  # só o Avatars escreve uma chave destas numa receita
	if spec != null and spec.body in AvatarSpec.BUILT_BODIES:
		return BUILT_PREFIX + spec.body + "_" + AvatarSpec.clean_parts(spec.body, spec.parts).hex_encode()
	if spec == null or AvatarGallery.shared().find(spec.body) == null:
		return AvatarSpec.CLASSIC
	return spec.body


## O modelo desta chave, montado agora, ou null se ele ainda não está na memória.
static func at_hand(wanted: String) -> AvatarModel:
	if wanted == AvatarSpec.CLASSIC or _broken.has(wanted):
		return _build(wanted, CLASSIC_SCENE, true, AvatarBody.DEFAULT_HEIGHT)
	if _waiting.has(wanted) or not _scenes.has(wanted):
		return null
	var scene := _scenes[wanted].get_ref() as PackedScene
	if scene == null:
		return null
	if is_imported(wanted) or is_built(wanted):
		return from_scene(wanted, scene, 0.0)
	return from_scene(wanted, scene, AvatarGallery.shared().find(wanted).height)


## Um modelo novo a partir de uma cena no formato dos personagens, com os materiais dela. Se ela
## tem uma ficha (CARD), a altura é a da ficha.
static func from_scene(its_key: String, scene: PackedScene, its_height: float) -> AvatarModel:
	var model := _build(its_key, scene, false, its_height)
	var card := AvatarGallery.shared().find(its_key)
	if scene.has_meta(CARD):
		model.character = scene.get_meta(CARD)
		model.height = model.character.height
		card = model.character
	model.lap = scene.get_meta(LAP, 0.0)
	if is_built(its_key):
		model.stance = BUILT_STANCE
		model.lean = BUILT_LEAN
		model.front = scene.get_meta(AvatarBuilder.FRONT)
		model.painted = AvatarBuilder.own_paints(model.root)
	var natural := model.height
	model.height = clampf(natural, AvatarGallery.MIN_HEIGHT, AvatarGallery.MAX_HEIGHT)
	var share := card.eyes / natural if card != null and card.eyes > 0.0 else AvatarBody.DEFAULT_EYES / AvatarBody.DEFAULT_HEIGHT
	model.eyes = model.height * share
	return model


## Pinta com as cores da receita (só o montado: o Clássico tem a paleta, e os outros, a pintura).
func paint(spec: AvatarSpec) -> void:
	if not painted.is_empty():
		AvatarBuilder.paint(painted, spec)


## Carrega em segundo plano e chama "who" com a chave; nessa hora o at_hand() a tem.
static func ask(wanted: String, who: Callable) -> void:
	if _waiting.has(wanted):
		if not who in _waiting[wanted]:
			_waiting[wanted].append(who)
		return
	_waiting[wanted] = [who]
	if is_imported(wanted):
		_load_imported(wanted)
		return
	if is_built(wanted):
		if not _building:
			_build_waiting()
		return
	ResourceLoader.load_threaded_request(_path(wanted), "PackedScene")
	var tree := Engine.get_main_loop() as SceneTree
	await tree.process_frame
	while ResourceLoader.load_threaded_get_status(_path(wanted)) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await tree.process_frame
	# Também na falha: é o que faz a Godot soltar o pedido.
	var scene := ResourceLoader.load_threaded_get(_path(wanted)) as PackedScene
	if scene != null:
		_scenes[wanted] = weakref(scene)
	else:
		_broken[wanted] = true
		push_warning("O personagem \"%s\" não abriu; fica o Clássico." % wanted)
	_tell(wanted)


## Quem pediu um montado não o espera mais (escolheu outro). Ninguém mais o espera: ele para.
static func drop(who: Callable) -> void:
	for key: String in _waiting.keys():
		if is_built(key):
			_waiting[key].erase(who)
			if _waiting[key].is_empty():
				_waiting.erase(key)


static func _is_awaited(wanted: String) -> bool:
	return _waiting.has(wanted) and _waiting[wanted].any(func(who: Callable) -> bool: return who.is_valid())


## Monta, um por vez, os que alguém espera.
static func _build_waiting() -> void:
	_building = true
	while true:
		var next := ""
		for key: String in _waiting.keys():
			if is_built(key) and not _is_awaited(key):
				_waiting.erase(key)
			elif is_built(key) and next.is_empty():
				next = key
		if next.is_empty():
			break
		var recipe := next.trim_prefix(BUILT_PREFIX).split("_")
		# Esta variável segura a cena até todos os que esperam a vestirem.
		var job := await AvatarBuilder.build(next, recipe[0], recipe[1].hex_decode(), _is_awaited.bind(next))
		if job.scene == null and not job.failed:
			continue  # largada no meio: se alguém voltou a querê-la, começa de novo
		if job.scene != null:
			_scenes[next] = weakref(job.scene)
		else:
			_broken[next] = true
		if _waiting.has(next):
			_tell(next)
	_building = false


## Monta o avatar trazido a partir da cópia do hub. Se não der, o Avatars volta ao último do
## hub antes de os corpos serem avisados.
static func _load_imported(wanted: String) -> void:
	var avatars := (Engine.get_main_loop() as SceneTree).root.get_node(^"Avatars")
	var loaded := await VrmReader.load_model(avatars.call(&"imported_path", wanted))
	# Esta variável segura a cena até todos os que esperam a vestirem.
	var scene := loaded.get("scene") as PackedScene
	if scene != null:
		scene.set_meta(CARD, loaded["character"])
		_scenes[wanted] = weakref(scene)
	else:
		_broken[wanted] = true
		push_warning("O avatar trazido não abriu.")
		avatars.call(&"imported_failed", wanted)
	_tell(wanted)


## Avisa todos os que esperavam esta chave.
static func _tell(wanted: String) -> void:
	var waiting := _waiting[wanted]
	_waiting.erase(wanted)
	for each: Callable in waiting:
		if each.is_valid():
			each.call(wanted)


static func _path(wanted: String) -> String:
	return AvatarGallery.shared().find(wanted).model


static func _build(wanted: String, scene: PackedScene, palette: bool, its_height: float) -> AvatarModel:
	var model := AvatarModel.new()
	model.key = wanted
	model.root = scene.instantiate() as Node3D
	model.uses_palette = palette
	model.height = its_height
	model.eyes = AvatarBody.DEFAULT_EYES
	model._scene = scene
	var cut := model.root.find_child(HEADLESS_NODE) as MeshInstance3D
	if cut != null:
		model.headless = cut.mesh
		cut.get_parent().remove_child(cut)
		cut.free()
	for mesh: MeshInstance3D in model.root.find_children("*", "MeshInstance3D", true, false):
		if mesh.has_meta(AvatarBuilder.NO_HEAD):
			model.cuts.append([mesh.mesh, mesh.skin] + (mesh.get_meta(AvatarBuilder.NO_HEAD) as Array))
		elif model.headless != null:
			model.whole = mesh.mesh
			model.cuts.append([mesh.mesh, mesh.skin, model.headless, mesh.skin])
	return model
