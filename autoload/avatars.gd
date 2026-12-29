extends Node
## Avatars: QUEM USA QUAL AVATAR (Fase 25.1, autoload). O jogador, o Provador, o encontro e
## os amigos perguntam aqui; ninguém mais lê a receita de outro lugar.
##   - o seu: get_mine(), set_mine() e o sinal mine_changed. Mora no config.cfg, e só o
##     AppConfig toca nele;
##   - a última pessoa MONTADA que você vestiu: last_built() (25.15). Vestir outro avatar não a
##     apaga: a aba Montar volta a ela;
##   - o que o amigo recebe num encontro: network_recipe();
##   - o dos amigos: recipe_for_friend(), remember_friend() e o sinal friend_changed. Sem
##     encontro, o amigo é um personagem da galeria, sorteado pelo steam_id (25.8). Com vários
##     ao mesmo tempo, o cast_friends() dá um a cada um, sem repetir (27.1);
##   - a fila "Meus avatares", com SLOTS lugares: get_saved(), save_to(), erase_saved(),
##     is_mine() e o sinal saved_changed. O retrato de cada um mora em portrait_path().
##   - o avatar TRAZIDO (Fase 25.18): import_file() copia o VRM para a pasta, com um nome
##     gerado, e devolve a chave "trazido_..."; usá-lo é um set_mine() com ela no "body".
##
## O AVATAR TRAZIDO NUNCA VAI PARA A REDE. O config.cfg guarda sempre o último avatar DO HUB (é
## ele que o network_recipe() manda), e qual arquivo está em uso fica à parte, no trazido.json.
## Uma chave de trazido que chegue de fora (rede, config.cfg editado) não passa no
## AvatarSpec.from_dict: ela só vale vinda daqui. O caminho do arquivo do usuário não é
## guardado nem escrito em log.
##
## Toda receita sai daqui como uma cópia: mexer nela não muda nada até o set ou o save.
##
## A fila e os amigos moram em user://avatars/, em JSON. O arquivo é dado de fora: só se lê até
## MAX_FILE_BYTES, e cada receita passa pelo AvatarSpec.from_dict. Para uma queda no meio não
## perder nada, grava-se num arquivo ao lado, que depois toma o lugar do antigo.
## O SteamID de um amigo é a chave dele no arquivo e nunca vai para o log.

signal mine_changed
signal friend_changed(steam_id: String)
signal saved_changed
## O avatar trazido em uso (ou o escolhido) sumiu ou estragou: voltou o último do hub.
signal import_lost

const SAVED_FILE: String = "meus.json"
const FRIENDS_FILE: String = "amigos.json"
const BUILT_FILE: String = "montada.json"
const FILE_VERSION: int = 1
const MAX_FILE_BYTES: int = 256 * 1024
## Os lugares da fila "Meus avatares".
const SLOTS: int = 6
## Quantos amigos se lembra; além disso, sai o que mudou há mais tempo.
const MAX_FRIENDS: int = 300
const PORTRAIT_PREFIX: String = "retrato_"
const IMPORT_FILE: String = "trazido.json"
const COPY_CHUNK: int = 64 * 1024

## Onde os arquivos moram. Só o teste a troca, antes do add_child.
var folder: String = "user://avatars"
## O maior arquivo que se copia. Só o teste o baixa, para a cópia falhar no meio.
var max_copy_bytes: int = VrmReader.MAX_BYTES
## Há um aviso de avatar perdido que a tela ainda não mostrou.
var lost_pending: bool = false
## A chave do avatar trazido em uso ("" = nenhum: vale o do config.cfg).
var _in_use: String = ""
## As receitas como vão para o arquivo (_to_row). Um lugar vazio da fila é {}.
var _saved: Array[Dictionary] = []
var _friends: Dictionary[String, Dictionary] = {}
## A receita da última pessoa montada ({} = nenhuma).
var _built: Dictionary = {}


func _ready() -> void:
	AppConfig.settings_changed.connect(func(section: String, _key: String) -> void:
		if section == "avatar":
			mine_changed.emit())
	_read_saved()
	_read_friends()
	_read_built()
	_read_in_use()
	_drop_partial_copies()


# --- O seu ---------------------------------------------------------------------------------

func get_mine() -> AvatarSpec:
	var spec := _hub_spec()
	if not _in_use.is_empty():
		spec.body = _in_use
	return spec


## Troca o seu avatar, grava e avisa (mine_changed). Com um avatar trazido, o config.cfg fica
## com o do hub: dele só mudam o acabamento e o jeito de andar.
func set_mine(spec: AvatarSpec) -> void:
	if not AvatarModel.is_imported(spec.body):
		_use("")
		_remember_built(spec)
		AppConfig.set_avatar(spec.to_dict())
		return
	if not has_import(spec.body):
		_report_lost()
		return
	var hub := _hub_spec()
	hub.finish = spec.finish
	hub.walk = spec.walk
	_use(spec.body)
	AppConfig.set_avatar(hub.to_dict())


## A última pessoa montada que você vestiu, ou null.
func last_built() -> AvatarSpec:
	return null if _built.is_empty() else AvatarSpec.from_dict(_built)


func _remember_built(spec: AvatarSpec) -> void:
	var row := _to_row(spec)
	if not spec.body in AvatarSpec.BUILT_BODIES or row == _built:
		return
	_built = row
	_write(BUILT_FILE, {"version": FILE_VERSION, "person": row})


## A receita que o amigo recebe num encontro.
func network_recipe() -> Dictionary:
	return _hub_spec().to_dict()


## O último avatar do hub: o que está no config.cfg.
func _hub_spec() -> AvatarSpec:
	return AvatarSpec.from_dict(AppConfig.get_avatar())


# --- O trazido -----------------------------------------------------------------------------

## O arquivo da cópia de um avatar trazido, ou "" se a chave não é de um.
func imported_path(id: String) -> String:
	return folder.path_join(id + ".vrm") if AvatarModel.is_imported(id) else ""


## Dá para vestir este avatar trazido?
func has_import(id: String) -> bool:
	var path := imported_path(id)
	return not path.is_empty() and FileAccess.file_exists(path) and not AvatarModel.is_broken(id)


## COPIA um VRM para a pasta, em outra thread, com um nome gerado. Devolve a chave dele, ou ""
## se a cópia não deu certo (e nada fica para trás). Não veste nem guarda: isso é de quem chama.
func import_file(source: String) -> String:
	if AppConfig.is_read_only():
		return ""
	var id := AvatarModel.IMPORT_PREFIX + Crypto.new().generate_random_bytes(8).hex_encode()
	DirAccess.make_dir_recursive_absolute(folder)
	var done: Array[bool] = [false]
	var target := imported_path(id)
	var most := max_copy_bytes
	var task := WorkerThreadPool.add_task(func() -> void: done[0] = _copy(source, target, most))
	while not WorkerThreadPool.is_task_completed(task):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	return id if done[0] else ""


## Joga fora uma cópia que ninguém vai usar (a pessoa desistiu no meio).
func discard_import(id: String) -> void:
	var used := _saved.any(func(row: Dictionary) -> bool: return row.get("body") == id)
	if not used and id != _in_use and not imported_path(id).is_empty() and not AppConfig.is_read_only():
		DirAccess.remove_absolute(imported_path(id))


## O modelo do avatar trazido não abriu (quem avisa é o AvatarModel).
func imported_failed(id: String) -> void:
	if id != _in_use:
		return
	_use("")
	_report_lost()
	mine_changed.emit()


## Copia aos pedaços para um arquivo ao lado, confere a cópia e só então lhe dá o nome.
static func _copy(source: String, target: String, most: int) -> bool:
	var partial := target + ".novo"
	var from := FileAccess.open(source, FileAccess.READ)
	var to := FileAccess.open(partial, FileAccess.WRITE) if from != null else null
	var ok := to != null
	var written := 0
	while ok and from.get_position() < from.get_length():
		var chunk := from.get_buffer(mini(COPY_CHUNK, from.get_length() - from.get_position()))
		written += chunk.size()
		ok = not chunk.is_empty() and written <= most and to.store_buffer(chunk)
	if to != null:
		to.close()
	# O arquivo pode ter mudado desde que a pessoa o viu: vale o que foi copiado.
	ok = ok and bool(VrmReader.inspect(partial)["ok"]) and DirAccess.rename_absolute(partial, target) == OK
	if not ok:
		DirAccess.remove_absolute(partial)
	return ok


func _report_lost() -> void:
	lost_pending = true
	import_lost.emit()


func _use(id: String) -> void:
	if _in_use == id:
		return
	_in_use = id
	_write(IMPORT_FILE, {"version": FILE_VERSION, "in_use": id})


func _read_in_use() -> void:
	var id := str(_read(IMPORT_FILE).get("in_use", ""))
	if AvatarModel.is_imported(id):
		_in_use = id


## As cópias que o hub não terminou (ele fechou no meio).
func _drop_partial_copies() -> void:
	var dir := DirAccess.open(folder)
	if dir == null or AppConfig.is_read_only():
		return
	for file_name in dir.get_files():
		if file_name.begins_with(AvatarModel.IMPORT_PREFIX) and file_name.ends_with(".vrm.novo"):
			dir.remove(file_name)


# --- Os amigos -----------------------------------------------------------------------------

## O avatar deste amigo: o do último encontro ou, sem ele, um personagem da galeria. Qual, é o
## cast_friends() que diz; vazio, é a primeira opção do sorteio dele.
func recipe_for_friend(steam_id: String, character: String = "") -> AvatarSpec:
	if _friends.has(steam_id):
		return AvatarSpec.from_dict(_friends[steam_id])
	var spec := AvatarSpec.new()
	spec.body = character if not character.is_empty() else _drawn_body(steam_id)
	return spec


## QUEM É QUEM: o personagem (o "body" da receita) de cada um destes amigos, sem repetir. "before"
## é a resposta anterior, e quem a guarda é quem chama: a mesma entrada dá sempre a mesma saída.
##   - o avatar de um encontro nunca é trocado, nem que outro já o use;
##   - quem está no "before" fica com o seu até sair da lista;
##   - quem chega ganha a primeira opção do sorteio dele que ninguém usa. Assim, quem ficou com a
##     segunda e saiu volta com a primeira, se ela vagou. Sem nenhuma livre, repete-se a menos usada.
func cast_friends(steam_ids: Array[String], before: Dictionary[String, String] = {}) -> Dictionary[String, String]:
	var cast: Dictionary[String, String] = {}
	var uses: Dictionary[String, int] = {}
	var arriving: Array[String] = []
	for id in steam_ids:
		if _friends.has(id):
			cast[id] = _friends[id]["body"]
		elif before.has(id):
			cast[id] = before[id]
		else:
			arriving.append(id)
			continue
		uses[cast[id]] = uses.get(cast[id], 0) + 1
	arriving.sort()  # a ordem em que a Steam os lista não muda quem é quem
	for id in arriving:
		cast[id] = _drawn_body(id, uses)
		uses[cast[id]] = uses.get(cast[id], 0) + 1
	return cast


## O SORTEIO (25.8): cada personagem tira uma nota que só depende do amigo e dele, e a maior
## ganha. Por isso o resultado é o mesmo em toda abertura, e um personagem novo na galeria só
## muda os amigos em que a nota dele é a maior. O Clássico fica de fora.
## "uses" diz quantos já usam cada personagem: os menos usados passam na frente da nota.
func _drawn_body(steam_id: String, uses: Dictionary[String, int] = {}) -> String:
	var drawn := AvatarSpec.CLASSIC
	var best := ""
	var fewest := 0
	for character in AvatarGallery.shared().characters:
		if character.id == AvatarSpec.CLASSIC:
			continue
		var score := (steam_id + "/" + character.id).sha256_text()
		var used: int = uses.get(character.id, 0)
		if best.is_empty() or used < fewest or (used == fewest and score > best):
			best = score
			fewest = used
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
	return _spec_from(_saved[slot])


## O avatar deste lugar é o que você está usando?
func is_mine(slot: int) -> bool:
	var saved := get_saved(slot)
	if saved == null:
		return false
	var mine := get_mine()
	# No trazido, as cores não são dele: contam o arquivo, o acabamento e o jeito de andar.
	if AvatarModel.is_imported(saved.body):
		return saved.body == mine.body and saved.finish == mine.finish and saved.walk == mine.walk
	return _to_row(mine) == _saved[slot]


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
	_drop_import(old)
	saved_changed.emit()


## O avatar trazido saiu da fila: se nenhum outro lugar o tem, a cópia é apagada, e quem o
## estava usando volta ao último avatar do hub.
func _drop_import(row: Dictionary) -> void:
	var id := str(row.get("body", ""))
	if not AvatarModel.is_imported(id) or _saved.any(func(other: Dictionary) -> bool: return other.get("body") == id):
		return
	var worn := id == _in_use
	if worn:
		_use("")
	discard_import(id)
	if worn:
		mine_changed.emit()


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
				_saved[i] = _to_row(_spec_from(slots[i]))


func _read_built() -> void:
	var person: Variant = _read(BUILT_FILE).get("person")
	if person is Dictionary:
		var spec := AvatarSpec.from_dict(person)
		if spec.body in AvatarSpec.BUILT_BODIES:
			_built = _to_row(spec)


func _read_friends() -> void:
	var friends: Variant = _read(FRIENDS_FILE).get("friends")
	if not friends is Dictionary:
		return
	for steam_id: String in friends:
		if _friends.size() >= MAX_FRIENDS:
			return
		if steam_id.length() == 17 and steam_id.is_valid_int() and friends[steam_id] is Dictionary:
			_friends[steam_id] = _to_row(AvatarSpec.from_dict(friends[steam_id]))


## Uma receita da fila: como a de fora, mas aqui o avatar trazido vale.
func _spec_from(row: Dictionary) -> AvatarSpec:
	var spec := AvatarSpec.from_dict(row)
	var body := str(row.get("body", ""))
	if AvatarModel.is_imported(body):
		spec.body = body
	return spec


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
