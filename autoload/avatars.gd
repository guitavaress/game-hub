extends Node
## Avatars: QUEM USA QUAL AVATAR (Fase 25.1, autoload). O jogador, o Provador, o encontro e
## os hologramas perguntam aqui; ninguém mais lê a receita de outro lugar.
##   - o seu: get_mine(), set_mine() e o sinal mine_changed. Mora no config.cfg, e só o
##     AppConfig toca nele;
##   - o que o amigo recebe num encontro: network_recipe();
##   - o dos amigos: recipe_for_friend(), remember_friend() e o sinal friend_changed. Sem
##     encontro, o amigo é um personagem da galeria, sorteado pelo steam_id (25.8);
##   - a fila "Meus avatares", com SLOTS lugares: get_saved(), save_to(), erase_saved(),
##     is_mine() e o sinal saved_changed. O retrato de cada um mora em portrait_path().
## Toda receita sai daqui como uma cópia: mexer nela não muda nada até o set ou o save.
##
## A fila e os amigos moram em user://avatars/, em JSON. O arquivo é dado de fora: só se lê até
## MAX_FILE_BYTES, e cada receita passa pelo AvatarSpec.from_dict. Para uma queda no meio não
## perder nada, grava-se num arquivo ao lado, que depois toma o lugar do antigo.
## O SteamID de um amigo é a chave dele no arquivo e nunca vai para o log.

signal mine_changed
signal friend_changed(steam_id: String)
signal saved_changed

const SAVED_FILE: String = "meus.json"
const FRIENDS_FILE: String = "amigos.json"
const FILE_VERSION: int = 1
const MAX_FILE_BYTES: int = 256 * 1024
## Os lugares da fila "Meus avatares".
const SLOTS: int = 6
## Quantos amigos se lembra; além disso, sai o que mudou há mais tempo.
const MAX_FRIENDS: int = 300
const PORTRAIT_PREFIX: String = "retrato_"

## Onde os arquivos moram. Só o teste a troca, antes do add_child.
var folder: String = "user://avatars"
## As receitas como vão para o arquivo (_to_row). Um lugar vazio da fila é {}.
var _saved: Array[Dictionary] = []
var _friends: Dictionary[String, Dictionary] = {}


func _ready() -> void:
	AppConfig.settings_changed.connect(func(section: String, _key: String) -> void:
		if section == "avatar":
			mine_changed.emit())
	_read_saved()
	_read_friends()


# --- O seu ---------------------------------------------------------------------------------

func get_mine() -> AvatarSpec:
	return AvatarSpec.from_dict(AppConfig.get_avatar())


## Troca o seu avatar, grava e avisa (mine_changed).
func set_mine(spec: AvatarSpec) -> void:
	AppConfig.set_avatar(spec.to_dict())


## A receita que o amigo recebe num encontro.
func network_recipe() -> Dictionary:
	return get_mine().to_dict()


# --- Os amigos -----------------------------------------------------------------------------

## O avatar deste amigo: o do último encontro ou, sem ele, um personagem sorteado.
func recipe_for_friend(steam_id: String) -> AvatarSpec:
	if _friends.has(steam_id):
		return AvatarSpec.from_dict(_friends[steam_id])
	var spec := AvatarSpec.new()
	spec.body = _drawn_body(steam_id)
	return spec


## O SORTEIO (25.8): cada personagem tira uma nota que só depende do amigo e dele, e a maior
## ganha. Por isso o resultado é o mesmo em toda abertura, e um personagem novo na galeria só
## muda os amigos em que a nota dele é a maior. O Clássico fica de fora.
func _drawn_body(steam_id: String) -> String:
	var drawn := AvatarSpec.CLASSIC
	var best := ""
	for character in AvatarGallery.shared().characters:
		if character.id == AvatarSpec.CLASSIC:
			continue
		var score := (steam_id + "/" + character.id).sha256_text()
		if score > best:
			best = score
			drawn = character.id
	return drawn


## Guarda a receita que veio de um encontro. Quem não está na sua lista de amigos da Steam
## não é guardado.
func remember_friend(steam_id: String, recipe: Dictionary) -> void:
	if recipe.is_empty() or not FriendsService.get_friend_ids().has(steam_id):
		return
	var row := _to_row(AvatarSpec.from_dict(recipe))
	if _friends.get(steam_id) == row:
		return
	_friends.erase(steam_id)
	_friends[steam_id] = row  # no fim da fila: é o mais recente
	while _friends.size() > MAX_FRIENDS:
		_friends.erase(_friends.keys()[0])
	_write(FRIENDS_FILE, {"version": FILE_VERSION, "friends": _friends})
	friend_changed.emit(steam_id)


# --- Meus avatares -------------------------------------------------------------------------

## O avatar guardado neste lugar (0 a SLOTS - 1), ou null se está vazio.
func get_saved(slot: int) -> AvatarSpec:
	if slot < 0 or slot >= SLOTS or _saved[slot].is_empty():
		return null
	return AvatarSpec.from_dict(_saved[slot])


## O avatar deste lugar é o que você está usando?
func is_mine(slot: int) -> bool:
	return get_saved(slot) != null and _to_row(get_mine()) == _saved[slot]


## O arquivo do retrato deste lugar ("" se está vazio). O nome sai da receita: trocar o avatar
## de um lugar pede outro retrato, e a mesma receita usa o mesmo.
func portrait_path(slot: int) -> String:
	if get_saved(slot) == null:
		return ""
	return folder.path_join(_portrait_name(_saved[slot]))


func _portrait_name(row: Dictionary) -> String:
	return PORTRAIT_PREFIX + JSON.stringify(row).sha256_text().left(16) + ".webp"


func save_to(slot: int, spec: AvatarSpec) -> void:
	_set_slot(slot, _to_row(spec))


func erase_saved(slot: int) -> void:
	_set_slot(slot, {})


func _set_slot(slot: int, row: Dictionary) -> void:
	if slot < 0 or slot >= SLOTS or _saved[slot] == row:
		return
	var old := _saved[slot]
	_saved[slot] = row
	_write(SAVED_FILE, {"version": FILE_VERSION, "slots": _saved})
	_drop_portrait(old)
	saved_changed.emit()


## Apaga o retrato de uma receita que saiu da fila, se nenhum outro lugar o usa.
func _drop_portrait(row: Dictionary) -> void:
	if row.is_empty() or AppConfig.is_read_only():
		return
	var file_name := _portrait_name(row)
	for other: Dictionary in _saved:
		if not other.is_empty() and _portrait_name(other) == file_name:
			return
	DirAccess.remove_absolute(folder.path_join(file_name))


# --- Os arquivos ---------------------------------------------------------------------------

func _read_saved() -> void:
	_saved.resize(SLOTS)
	var slots: Variant = _read(SAVED_FILE).get("slots")
	if slots is Array:
		for i in mini(SLOTS, slots.size()):
			if slots[i] is Dictionary and not slots[i].is_empty():
				_saved[i] = _to_row(AvatarSpec.from_dict(slots[i]))


func _read_friends() -> void:
	var friends: Variant = _read(FRIENDS_FILE).get("friends")
	if not friends is Dictionary:
		return
	for steam_id: String in friends:
		if _friends.size() >= MAX_FRIENDS:
			return
		if steam_id.length() == 17 and steam_id.is_valid_int() and friends[steam_id] is Dictionary:
			_friends[steam_id] = _to_row(AvatarSpec.from_dict(friends[steam_id]))


## A receita para o JSON, que não tem bytes: as peças vão em hexadecimal.
func _to_row(spec: AvatarSpec) -> Dictionary:
	var row := spec.to_dict()
	row["parts"] = spec.parts.hex_encode()
	return row


## O arquivo, ou {} se não existe, é grande demais ou não abre. Se só sobrou o que ia tomar o
## lugar dele (a queda foi bem no meio da troca), vale esse.
func _read(file_name: String) -> Dictionary:
	for path: String in [folder.path_join(file_name), _new_path(file_name)]:
		var file := FileAccess.open(path, FileAccess.READ)
		if file == null or file.get_length() > MAX_FILE_BYTES:
			continue
		var json := JSON.new()
		if json.parse(file.get_as_text()) == OK and json.data is Dictionary:
			return json.data
	return {}


## A segunda janela de teste (AppConfig.is_read_only) não grava: a pasta é a mesma da primeira.
func _write(file_name: String, data: Dictionary) -> void:
	if AppConfig.is_read_only():
		return
	DirAccess.make_dir_recursive_absolute(folder)
	var file := FileAccess.open(_new_path(file_name), FileAccess.WRITE)
	# Sem ordenar as chaves (o false): a ordem dos amigos no arquivo é a da mudança, e é por ela
	# que sai o mais antigo.
	var ok := file != null and file.store_string(JSON.stringify(data, "", false))
	if file != null:
		file.close()
	if not ok or DirAccess.rename_absolute(_new_path(file_name), folder.path_join(file_name)) != OK:
		push_warning("Não consegui gravar os avatares (%s)." % file_name)


func _new_path(file_name: String) -> String:
	return folder.path_join(file_name + ".novo")
