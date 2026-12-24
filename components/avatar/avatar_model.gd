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
## O que não tem corpo (o avatar montado, por enquanto, ou um arquivo que não abriu) mostra o
## Clássico.

const CLASSIC_SCENE: PackedScene = preload("res://assets/quaternius/animated_human.glb")
## O nó do .glb com a malha sem a cabeça (tools/blender/avatar_vrm.py).
const HEADLESS_NODE: String = "SemCabeca"
## A chave de um avatar trazido: o prefixo e 16 algarismos hexadecimais.
const IMPORT_PREFIX: String = "trazido_"
const IMPORT_DIGITS: int = 16

## A chave pedida.
var key: String
## O modelo, novo e fora da árvore: é de quem pediu.
var root: Node3D
## Da sola ao topo da cabeça (m).
var height: float
## O modelo é pintado pelas cores da receita (o Clássico), e não pelos materiais dele?
var uses_palette: bool
## A malha inteira e a sem cabeça (Fase 25.3), que não fica na árvore: o AvatarBody troca uma
## pela outra. As duas são null no Clássico, que só encolhe o osso.
var whole: Mesh
var headless: Mesh
## A ficha (altura, rosto) do avatar trazido; null nos da galeria.
var character: AvatarCharacter

## Enquanto um corpo a segura, o próximo igual não espera.
var _scene: PackedScene

## As cenas que algum corpo ainda usa.
static var _scenes: Dictionary[String, WeakRef] = {}
## Quem espera cada chave que está carregando.
static var _waiting: Dictionary[String, Array] = {}
## As que não abriram: não se tenta de novo.
static var _broken: Dictionary[String, bool] = {}
## A ficha de cada avatar trazido já montado.
static var _characters: Dictionary[String, AvatarCharacter] = {}


## Esta é a chave de um avatar trazido?
static func is_imported(id: String) -> bool:
	if not id.begins_with(IMPORT_PREFIX) or id.length() != IMPORT_PREFIX.length() + IMPORT_DIGITS:
		return false
	for digit in id.substr(IMPORT_PREFIX.length()):
		if not digit in "0123456789abcdef":
			return false
	return true


## O modelo desta chave já falhou nesta execução?
static func is_broken(id: String) -> bool:
	return _broken.has(id)


static func key_of(spec: AvatarSpec) -> String:
	if spec != null and is_imported(spec.body):
		return spec.body  # só o Avatars escreve uma chave destas numa receita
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
	var card: AvatarCharacter = _characters.get(wanted)
	var model := from_scene(wanted, scene, card.height if card != null else AvatarGallery.shared().find(wanted).height)
	model.character = card
	return model


## Um modelo novo a partir de uma cena no formato dos personagens, com os materiais dela.
static func from_scene(its_key: String, scene: PackedScene, its_height: float) -> AvatarModel:
	return _build(its_key, scene, false, clampf(its_height, AvatarGallery.MIN_HEIGHT, AvatarGallery.MAX_HEIGHT))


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


## Monta o avatar trazido a partir da cópia do hub. Se não der, o Avatars volta ao último do
## hub antes de os corpos serem avisados.
static func _load_imported(wanted: String) -> void:
	var avatars := (Engine.get_main_loop() as SceneTree).root.get_node(^"Avatars")
	var loaded := await VrmReader.load_model(avatars.call(&"imported_path", wanted))
	# Esta variável segura a cena até todos os que esperam a vestirem.
	var scene := loaded.get("scene") as PackedScene
	if scene != null:
		_scenes[wanted] = weakref(scene)
		_characters[wanted] = loaded["character"]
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
	model._scene = scene
	var cut := model.root.find_child(HEADLESS_NODE) as MeshInstance3D
	if cut != null:
		model.headless = cut.mesh
		cut.get_parent().remove_child(cut)
		cut.free()
		model.whole = (model.root.find_children("*", "MeshInstance3D")[0] as MeshInstance3D).mesh
	return model
