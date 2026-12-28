extends SceneTree
## Teste da receita do avatar e da porta única (Fase 25.1):
##   - AvatarSpec: a receita 1 vira o Clássico com as mesmas cores; cada campo estranho,
##     sozinho, vira o padrão; a maior receita cabe na rede e chega inteira;
##   - config.cfg: ida e volta; o arquivo novo começa com o astronauta, e o antigo, não;
##   - e trocar o avatar inteiro grava o arquivo uma vez só, igual a gravar linha por linha;
##   - Avatars: a fila e os amigos num arquivo à parte, com JSON estragado, grande demais ou
##     cortado no meio da troca; só guarda quem é amigo;
##   - AvatarBody: trocar de modelo não perde nada (modificadores, cabeça, sombra, camadas,
##     transparência, cama, gesto, fase do passo), não deixa nó sobrando e só vale o último pedido;
##   - PlayerAvatar: os dois corpos trocam no mesmo quadro.
## Guarda o config.cfg e devolve no fim. Os arquivos do Avatars ficam numa pasta só do teste.

const CONFIG := "user://config.cfg"
const FOLDER := "user://teste_avatars"
const ASTRONAUT := "astronauta"
## Um corpo que nunca pode aparecer: é uma poltrona, sem esqueleto.
const MIDDLE := "teste_do_meio"
const MISSING := "teste_sem_arquivo"
## O astronauta de novo, com outro nome: um segundo personagem que abre.
const OTHER := "teste_outro"
## O "arquivo da pessoa" do teste: o nome dele não pode aparecer em nada que o hub grava.
const SOURCE := "user://arquivo_de_fulano.vrm"
const FRIEND := "76561190000000001"
const STRANGER := "76561190000000009"
const Protocol := preload("res://autoload/meeting/meeting_protocol.gd")

var failures := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	load("res://tests/quiet_friends.gd").install(root)
	_check_recipe()
	_check_network()
	_check_config()
	_check_files()
	_check_queue()
	_check_last_built()
	_check_one_write()
	_check_lottery()
	_check_gallery()
	await _check_first_model()
	await _check_swap_walking()
	await _check_swap_resting()
	await _check_pieces()
	await _check_swap_still()
	await _check_ten_swaps()
	await _check_last_wins()
	await _check_ask_inside()
	await _check_player()
	await _check_import()

	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(1 if failures > 0 else 0)


# --- A receita -----------------------------------------------------------------------------

func _full_recipe(body: String = "woman") -> Dictionary:
	# As peças no fim de cada faixa (25.14): as duas últimas sobram, e são sempre zero.
	var parts := PackedByteArray([4, 41, 12, 21, 1, 21, 1, 21, 1, 8, 9, 7, 6, 4, 0, 0])
	if body == "man":
		parts = PackedByteArray([4, 41, 6, 21, 1, 21, 1, 21, 1, 8, 5, 5, 4, 4, 0, 0])
	return {"version": 2, "body": body, "finish": 4, "walk": 3, "parts": parts, "colors": {"skin": "#8d5524",
			"eyes": "#1a3c6e", "hair": "#d4a017", "shirt": "#c0392b", "pants": "#27ae60", "outfit": "#112233",
			"shoes": "#445566", "hat": "#778899"}}


func _check_recipe() -> void:
	print("== a receita ==")
	var old := {"version": 1, "body": "human", "colors": {"skin": "#8d5524", "eyes": "#1a3c6e", "hair": "#d4a017",
			"shirt": "#c0392b", "pants": "#27ae60"}}
	var spec := AvatarSpec.from_dict(old)
	var same := true
	for zone: String in old["colors"]:
		same = same and spec.to_dict()["colors"][zone] == old["colors"][zone]
	_check("a receita 1 vira o Clássico com as mesmas 5 cores", spec.body == "human" and same and AvatarSpec.ZONES.size() == 5)
	old["body"] = ASTRONAUT
	old["finish"] = 3
	spec = AvatarSpec.from_dict(old)
	_check("a receita 1 é sempre o Clássico, sem acabamento", spec.body == "human" and spec.finish == 0)

	var full := _full_recipe()
	_check("a receita 2 inteira vai e volta igual", AvatarSpec.from_dict(full).to_dict() == full)
	_check("um personagem não tem peças", AvatarSpec.from_dict(_full_recipe(ASTRONAUT)).parts.is_empty()
			and AvatarSpec.from_dict(_full_recipe(ASTRONAUT)).body == ASTRONAUT)

	# Um campo estranho por vez: só ele vira o padrão.
	var standard := AvatarSpec.new().to_dict()
	var too_many := PackedByteArray()
	too_many.resize(17)
	var strange: Array[Array] = [["body", "dragao"], ["body", 7], ["body", null], ["finish", 5], ["finish", -1],
			["finish", 1.5], ["finish", NAN], ["finish", INF], ["finish", "2"], ["finish", true], ["walk", 4],
			["walk", [1]], ["parts", too_many], ["parts", [1, 2]], ["parts", "0g"], ["parts", "abc"], ["parts", "-f+f"],
			["parts", "00".repeat(17)], ["parts", 3], ["colors", "azul"], ["colors", null]]
	var wrong: Array[String] = []
	for case in strange:
		var data := _full_recipe()
		data[case[0]] = case[1]
		var expected := _full_recipe()
		expected[case[0]] = standard[case[0]]
		if case[0] == "body":
			expected["parts"] = PackedByteArray()  # o Clássico não tem peças
		elif case[0] == "parts":
			expected["parts"] = AvatarSpec.clean_parts("woman", PackedByteArray())
		if AvatarSpec.from_dict(data).to_dict() != expected:
			wrong.append(str(case))
	_check("cada campo estranho, sozinho, vira o padrão (%d casos) %s" % [strange.size(), " ".join(wrong)], wrong.is_empty())
	var one_color := _full_recipe()
	one_color["colors"]["hat"] = "chapeu"
	_check("uma cor inválida só muda ela", AvatarSpec.from_dict(one_color).hat_color == AvatarSpec.DEFAULT_COLORS["hat"]
			and AvatarSpec.from_dict(one_color).shoes_color == Color("445566"))


func _check_network() -> void:
	print("== a receita na rede ==")
	var full := _full_recipe()
	var bytes := var_to_bytes(full).size()
	_check("a maior receita cabe (%d de %d bytes)" % [bytes, Protocol.MAX_AVATAR_BYTES], bytes <= Protocol.MAX_AVATAR_BYTES)
	var arrived := Protocol.parse(Protocol.hello("1234", full))
	_check("ela chega inteira do outro lado", AvatarSpec.from_dict(arrived.get("avatar", {})).to_dict() == full)
	var stamp := Protocol.stamp("1234", FRIEND)
	var bytes_of_three := Protocol.welcome(4, {}, [[1, full, stamp], [2, full, stamp], [3, full, stamp]])
	var welcome := Protocol.parse(bytes_of_three)
	_check("e também no pacote de boas-vindas, com três pessoas (%d bytes)" % bytes_of_three.size(), stamp.size() == Protocol.STAMP_BYTES
			and [1, 2, 3].all(func(id: int) -> bool: return welcome.get("peers", {}).get(id, {}) == full))
	var old := {"version": 1, "body": "human", "colors": {"skin": "#8d5524"}}
	_check("a receita 1 passa como veio", Protocol.clean_avatar(old) == old)
	var too_many := PackedByteArray()
	too_many.resize(17)
	for case: Array in [["finish", 5], ["finish", -1], ["finish", 2.0], ["finish", "2"], ["walk", 4], ["walk", true],
			["parts", too_many], ["parts", [1]], ["parts", "0a"], ["finish", null]]:
		var data := _full_recipe()
		data[case[0]] = case[1]
		_check("%s = %s é recusado" % [case[0], str(case[1]).left(20)], Protocol.clean_avatar(data).is_empty())


# --- O que fica gravado ----------------------------------------------------------------------

func _check_config() -> void:
	print("== o config.cfg ==")
	var app := root.get_node("AppConfig")
	var avatars := root.get_node("Avatars")
	var backup := FileAccess.get_file_as_string(CONFIG)
	var original: Dictionary = app.get_avatar()
	var heard: Array[int] = [0]
	var count := func() -> void: heard[0] += 1
	avatars.mine_changed.connect(count)
	avatars.set_mine(AvatarSpec.from_dict(_full_recipe()))
	avatars.mine_changed.disconnect(count)
	_check("trocar o avatar avisa uma vez", heard[0] == 1)
	_check("e o get_mine o devolve", avatars.get_mine().to_dict() == _full_recipe())
	_check("é o que vai para o amigo", avatars.network_recipe() == _full_recipe())
	avatars.get_mine().set_color("skin", Color.RED)
	_check("mexer na cópia não muda o avatar", avatars.get_mine().to_dict() == _full_recipe())
	_check("ler do arquivo devolve o mesmo", _read_config().to_dict() == _full_recipe())
	avatars.set_mine(AvatarSpec.new())
	_check("voltar ao padrão não deixa nada para trás", _read_config().to_dict() == AvatarSpec.new().to_dict())

	DirAccess.remove_absolute(CONFIG)
	var first := _read_config()
	_check("um config.cfg novo começa com o astronauta", first.body == ASTRONAUT)
	_check("e continua com ele quando o hub reabre", _read_config().body == ASTRONAUT)
	_store(CONFIG, "[video]\nquality=\"alta\"\n")
	_check("um arquivo antigo sem a seção fica no Clássico", _read_config().body == "human" and _read_config().body == "human")
	_store(CONFIG, "[avatar]\nbody=\"human\"\nskin=\"#8d5524\"\nshirt=\"\"\n")
	_check("um arquivo da versão de antes fica com o corpo e as cores", _read_config().body == "human"
			and _read_config().skin_color == Color("8d5524") and _read_config().shirt_color == AvatarSpec.DEFAULT_COLORS["shirt"])
	_store(CONFIG, "[avatar]\nbody=\"dragao\"\nskin=\"#8d5524\"\nfinish=\"x\"\nparts=[1]\n")
	_check("um arquivo estragado à mão vira o padrão, campo a campo", _read_config().body == "human"
			and _read_config().finish == 0 and _read_config().skin_color == Color("8d5524"))

	var fresh: Node = load("res://autoload/app_config.gd").new()
	root.add_child(fresh)
	fresh.set_avatar(_full_recipe())
	fresh.free()
	_check("e gravar por cima dele conserta", _read_config().to_dict() == _full_recipe())

	app.set_avatar(original)
	_store(CONFIG, backup)
	_check("o config.cfg voltou", FileAccess.get_file_as_string(CONFIG) == backup and app.get_avatar() == original)


## O avatar trazido (25.18), no Avatars de verdade, com a pasta do teste.
func _check_import() -> void:
	print("== o avatar trazido ==")
	_clean_folder()
	var app := root.get_node("AppConfig")
	var avatars := root.get_node("Avatars")
	var backup := FileAccess.get_file_as_string(CONFIG)
	var original: Dictionary = app.get_avatar()
	avatars.folder = FOLDER
	avatars._saved.fill({})
	DirAccess.make_dir_recursive_absolute(FOLDER)
	_make_vrm(SOURCE)
	var hub := AvatarSpec.new()
	hub.body = ASTRONAUT
	avatars.set_mine(hub)

	var id: String = await avatars.import_file(SOURCE)
	_check("a cópia tem nome gerado e mora na pasta", AvatarModel.is_imported(id) and FileAccess.file_exists(FOLDER.path_join(id + ".vrm")))
	_check("e é igual ao arquivo", FileAccess.get_file_as_bytes(FOLDER.path_join(id + ".vrm")) == FileAccess.get_file_as_bytes(SOURCE))
	var worn: AvatarSpec = avatars.get_mine()
	worn.body = id
	worn.walk = 2
	var heard: Array[int] = [0]
	var count := func() -> void: heard[0] += 1
	avatars.mine_changed.connect(count)
	avatars.save_to(0, worn)
	avatars.set_mine(worn)
	avatars.mine_changed.disconnect(count)
	_check("usar o trazido avisa uma vez", heard[0] == 1 and avatars.get_mine().body == id and avatars.get_mine().walk == 2)
	_check("e ele é o do lugar da fila", avatars.get_saved(0).body == id and avatars.is_mine(0))

	# A REDE: com o trazido em uso, o amigo recebe o último avatar do hub.
	var sent: Dictionary = avatars.network_recipe()
	_check("a receita da rede é a do último avatar do hub (com o jeito de andar)", sent["body"] == ASTRONAUT and sent["walk"] == 2)
	_check("e não cita o arquivo", not AvatarModel.IMPORT_PREFIX in str(sent) and not "fulano" in str(sent))
	var raw := var_to_bytes(sent)
	_check("nem nos bytes", not AvatarModel.IMPORT_PREFIX.to_utf8_buffer().hex_encode() in raw.hex_encode())
	_check("o config.cfg guarda o do hub", _read_config().body == ASTRONAUT and not AvatarModel.IMPORT_PREFIX in FileAccess.get_file_as_string(CONFIG))
	var written := ""
	for file_name in DirAccess.get_files_at(FOLDER):
		if file_name.get_extension() == "json":
			written += FileAccess.get_file_as_string(FOLDER.path_join(file_name))
	_check("o nome e o caminho do arquivo não são gravados", written != "" and not "fulano" in written + FileAccess.get_file_as_string(CONFIG))
	_check("uma chave de trazido vinda de fora não vale", AvatarSpec.from_dict({"version": 2, "body": id}).body == "human")
	for bad: String in ["trazido_", "trazido_../../../../xx", "trazido_0123456789abcdeF", id + "0"]:
		_check("  nem \"%s\" vira caminho" % bad, not AvatarModel.is_imported(bad) and avatars.imported_path(bad) == "")

	var body := await _new_body(avatars.get_mine())
	_check("o corpo veste o arquivo (%.2f m), com o piscar" % body.height, absf(body.height - 1.75) < 0.01
			and body.get_face() != null and body._shown.character != null and body._shown.character.face_shapes.has("blink"))
	body.free()

	var reopened := _open_avatars()
	_check("reaberto, continua o trazido, e a rede continua a do hub", reopened.get_mine().body == id
			and reopened.network_recipe()["body"] == ASTRONAUT and reopened.get_saved(0).body == id)
	reopened.free()

	# Apagar o que está em uso.
	heard[0] = 0
	avatars.mine_changed.connect(count)
	avatars.erase_saved(0)
	avatars.mine_changed.disconnect(count)
	_check("apagar da fila apaga a cópia", not FileAccess.file_exists(FOLDER.path_join(id + ".vrm")))
	_check("e, em uso, volta o último avatar do hub", heard[0] == 1 and avatars.get_mine().body == ASTRONAUT)

	# A cópia que falha no meio.
	avatars.max_copy_bytes = 100
	var failed: String = await avatars.import_file(SOURCE)
	avatars.max_copy_bytes = VrmReader.MAX_BYTES
	_check("uma cópia que falha no meio não deixa nada", failed == "" and _copies().is_empty())
	_store(SOURCE, "isto nao e um avatar")
	_check("nem a de um arquivo que estragou depois de visto", await avatars.import_file(SOURCE) == "" and _copies().is_empty())
	_make_vrm(SOURCE)
	_store(FOLDER.path_join("trazido_0000000000000000.vrm.novo"), "resto")
	_open_avatars().free()
	_check("o que sobrou de uma cópia interrompida some na abertura", _copies().is_empty())

	# Sumiu ou estragou entre uma abertura e outra.
	var lost: Array[int] = [0]
	var on_lost := func() -> void: lost[0] += 1
	avatars.import_lost.connect(on_lost)
	for damage: String in ["sumiu", "estragou"]:
		lost[0] = 0
		var copy: String = await avatars.import_file(SOURCE)
		var spec: AvatarSpec = avatars.get_mine()
		spec.body = copy
		avatars.save_to(0, spec)
		avatars.set_mine(spec)
		if damage == "sumiu":
			DirAccess.remove_absolute(FOLDER.path_join(copy + ".vrm"))
		else:
			_store(FOLDER.path_join(copy + ".vrm"), "glTF estragado")
		body = await _new_body(avatars.get_mine())
		_check("o arquivo %s: volta o do hub" % damage, avatars.get_mine().body == ASTRONAUT and lost[0] == 1 and avatars.lost_pending)
		body.free()
		avatars.set_mine(avatars.get_saved(0))
		_check("  e vestir o da fila de novo só avisa, sem trocar", avatars.get_mine().body == ASTRONAUT and lost[0] == 2)
		avatars.lost_pending = false
		avatars.erase_saved(0)
	avatars.import_lost.disconnect(on_lost)

	avatars._saved.fill({})
	avatars.folder = "user://avatars"
	app.set_avatar(original)
	_store(CONFIG, backup)
	DirAccess.remove_absolute(SOURCE)
	_clean_folder()


func _new_body(spec: AvatarSpec) -> AvatarBody:
	var body := AvatarBody.new()
	body.spec = spec
	root.add_child(body)
	var until := Time.get_ticks_msec() + 10000
	while body.is_loading() and Time.get_ticks_msec() < until:
		await process_frame
	await process_frame
	return body


## O boneco de caixas do check_vrm, gravado em "path".
func _make_vrm(path: String) -> void:
	var maker: Object = load("res://tests/check_vrm.gd").new()
	var bytes: PackedByteArray = maker._doll().glb()
	maker.free()
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()


## As cópias (e restos de cópia) na pasta do teste.
func _copies() -> Array:
	return Array(DirAccess.get_files_at(FOLDER)).filter(func(n: String) -> bool: return ".vrm" in n)


## O avatar que um hub recém-aberto leria do arquivo.
func _read_config() -> AvatarSpec:
	var fresh: Node = load("res://autoload/app_config.gd").new()
	root.add_child(fresh)
	var spec := AvatarSpec.from_dict(fresh.get_avatar())
	fresh.free()
	return spec


func _store(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


## Um Avatars recém-aberto, na pasta do teste.
func _open_avatars() -> Node:
	var avatars: Node = load("res://autoload/avatars.gd").new()
	avatars.folder = FOLDER
	root.add_child(avatars)
	return avatars


## A fila (25.16): um lugar estragado, o retrato de cada receita e o "em uso".
func _check_queue() -> void:
	print("== meus avatares ==")
	_clean_folder()
	var app := root.get_node("AppConfig")
	var backup := FileAccess.get_file_as_string(CONFIG)
	var original: Dictionary = app.get_avatar()
	var good := _full_recipe(ASTRONAUT)
	DirAccess.make_dir_recursive_absolute(FOLDER)
	_store(FOLDER.path_join("meus.json"), JSON.stringify({"version": 1, "slots": [
			{"version": 2, "body": ASTRONAUT}, "estragado", {"version": 2, "body": "skelly", "walk": "x"}]}))
	var avatars := _open_avatars()
	_check("um lugar estragado fica vazio, e os vizinhos continuam", avatars.get_saved(0) != null and avatars.get_saved(0).body == ASTRONAUT
			and avatars.get_saved(1) == null and avatars.get_saved(2) != null and avatars.get_saved(2).body == "skelly"
			and avatars.get_saved(2).walk == 0)
	_check("lugar vazio não tem retrato", avatars.portrait_path(1) == "" and not avatars.is_mine(1))
	var first: String = avatars.portrait_path(0)
	_check("o retrato mora na pasta dos avatares", first.get_base_dir() == FOLDER and first.get_extension() == "webp")
	avatars.save_to(1, avatars.get_saved(0))
	_check("a mesma receita usa o mesmo retrato", avatars.portrait_path(1) == first)
	_store(first, "retrato")
	avatars.save_to(0, AvatarSpec.from_dict(good))
	_check("outra receita pede outro retrato", avatars.portrait_path(0) != first)
	_check("o retrato que outro lugar usa fica", FileAccess.file_exists(first))
	avatars.erase_saved(1)
	_check("sem nenhum lugar, ele é apagado", not FileAccess.file_exists(first))
	app.set_avatar(good)
	_check("o avatar em uso é reconhecido na fila", avatars.is_mine(0) and not avatars.is_mine(2))
	avatars.erase_saved(0)
	_check("apagar o que está em uso não troca o avatar vestido", avatars.get_mine().to_dict() == AvatarSpec.from_dict(good).to_dict())
	avatars.free()
	avatars = _open_avatars()
	_check("reaberto, o apagado continua apagado", avatars.get_saved(0) == null and avatars.get_saved(2) != null)
	avatars.free()
	app.set_avatar(original)
	_store(CONFIG, backup)
	_clean_folder()


## A última pessoa montada (25.15): vestir outro avatar não a apaga, nem fechar o hub.
func _check_last_built() -> void:
	print("== a última pessoa montada ==")
	_clean_folder()
	var app := root.get_node("AppConfig")
	var backup := FileAccess.get_file_as_string(CONFIG)
	var original: Dictionary = app.get_avatar()
	var path := FOLDER.path_join("montada.json")
	var avatars := _open_avatars()
	_check("sem nenhuma, não há última", avatars.last_built() == null)
	avatars.set_mine(AvatarSpec.from_dict(_full_recipe(ASTRONAUT)))
	_check("um personagem da galeria não vira pessoa montada", avatars.last_built() == null and not FileAccess.file_exists(path))
	avatars.set_mine(AvatarSpec.from_dict(_full_recipe("woman")))
	avatars.set_mine(AvatarSpec.from_dict(_full_recipe("man")))
	avatars.set_mine(AvatarSpec.from_dict(_full_recipe(ASTRONAUT)))
	_check("vestido outro avatar, ela continua, com as peças e as cores", avatars.get_mine().body == ASTRONAUT
			and avatars.last_built().to_dict() == _full_recipe("man"))
	avatars.last_built().body = "woman"
	_check("ela sai como uma cópia", avatars.last_built().body == "man")
	avatars.free()
	avatars = _open_avatars()
	_check("e continua com o hub reaberto", avatars.last_built() != null and avatars.last_built().to_dict() == _full_recipe("man"))

	var written := FileAccess.get_file_as_string(path)
	app._read_only = true
	avatars.set_mine(AvatarSpec.from_dict(_full_recipe("woman")))
	app._read_only = false
	_check("a janela só de leitura não grava", FileAccess.get_file_as_string(path) == written)
	avatars.free()

	for text: String in ["", "{", "[]", "{\"person\": 3}", "{\"person\": {}}", "{\"person\": {\"version\": 2, \"body\": \"%s\"}}" % ASTRONAUT,
			"{\"person\": {\"version\": 2, \"body\": \"trazido_0123456789abcdef\"}}", " ".repeat(300 * 1024) + written]:
		_store(path, text)
		avatars = _open_avatars()
		_check("arquivo estranho (%s) quer dizer nenhuma" % text.strip_edges().left(40), avatars.last_built() == null)
		avatars.free()
	_store(path, JSON.stringify({"person": {"version": 2, "body": "man", "parts": "ff".repeat(16), "colors": {"skin": "azul"}}}))
	avatars = _open_avatars()
	_check("peças e cores estranhas viram o padrão", avatars.last_built().parts == AvatarSpec.clean_parts("man", PackedByteArray())
			and avatars.last_built().skin_color == AvatarSpec.DEFAULT_COLORS["skin"])
	avatars.free()
	app.set_avatar(original)
	_store(CONFIG, backup)
	_clean_folder()


## A RÉGUA: como o hub gravava uma linha até a 25.15, lendo e regravando o arquivo inteiro. É uma
## cópia parada de propósito: não a troque por uma chamada ao AppConfig.
func _old_write(section: String, key: String, value: Variant) -> void:
	var line_text := "%s=%s" % [key, var_to_str(value)]
	var lines := FileAccess.get_file_as_string(CONFIG).split("\n")
	var section_line := -1
	var current := ""
	for i in lines.size():
		var line := lines[i].strip_edges()
		if line.begins_with("[") and line.ends_with("]"):
			current = line.substr(1, line.length() - 2)
			if current == section:
				section_line = i
		elif current == section and (line.begins_with(key + "=") or line.begins_with(key + " =")):
			lines[i] = line_text
			_store(CONFIG, "\n".join(lines))
			return
	if section_line == -1:
		lines.append_array(["", "[%s]" % section, "", line_text])
	else:
		lines.insert(section_line + 1, line_text)
	_store(CONFIG, "\n".join(lines))


## O avatar grava o config.cfg uma vez só (25.15.1). Uma falha aqui só diz qual foi o caso: o
## arquivo tem a chave da Steam (a do teste é inventada na hora), e o texto dele nunca é impresso.
func _check_one_write() -> void:
	print("== uma gravação só ==")
	var backup := FileAccess.get_file_as_string(CONFIG)
	var secret := Crypto.new().generate_random_bytes(16).hex_encode()
	var steam := "; um comentário do dono\n[steam]\n\napi_key=\"%s\"\n; outro\n" % secret
	var old := steam + "\n[avatar]\n; as cores\nskin=\"#111111\"\nbody=\"man\"\n\n; no meio\nhair = \"#222222\"\nfinish=0\nwalk=2\nparts=\"0102\"\n\n[audio]\nbody=\"de outra seção\"\n"
	var starts := {"com tudo": old, "sem a seção": steam, "sem fim de linha": old.strip_edges(), "com a seção vazia": steam + "[avatar]",
			"com \\r\\n": old.replace("\n", "\r\n"), "com a seção repetida": old + "[avatar]\n", "vazio": ""}
	var recipe := _full_recipe("woman")
	for case: String in starts:
		_store(CONFIG, starts[case])
		var config := _open_config()
		# As linhas que mudam, na ordem em que o hub as grava.
		var rows := {"body": "woman", "finish": 4, "walk": 3, "parts": (recipe["parts"] as PackedByteArray).hex_encode()}
		rows.merge(recipe["colors"])
		_store(CONFIG, starts[case])
		for key: String in rows:
			_old_write("avatar", key, rows[key])
		var expected := FileAccess.get_file_as_bytes(CONFIG)
		_store(CONFIG, starts[case])
		config.writes = 0
		var heard: Array[String] = []
		config.settings_changed.connect(func(section: String, key: String) -> void: heard.append(section + "/" + key))
		config.set_avatar(recipe)
		_check("%s: byte a byte igual a gravar linha por linha, com uma gravação e um aviso" % case, FileAccess.get_file_as_bytes(CONFIG) == expected
				and config.writes == 1 and heard == ["avatar/colors"])
		_check("  a chave inventada continua lá", case == "vazio" or FileAccess.get_file_as_string(CONFIG).count(secret) == 1)
		config.set_avatar(recipe)
		_check("  o mesmo avatar de novo não grava nada, e avisa como antes", config.writes == 1 and heard.size() == 2)
		config.free()

	# Uma linha só: o mesmo caminho.
	_store(CONFIG, old)
	_old_write("audio", "body", 7)
	var one := FileAccess.get_file_as_bytes(CONFIG)
	var config := _open_config()
	_store(CONFIG, old)  # depois de abrir: ele acrescenta as seções que faltam
	config.writes = 0
	var told: Array[String] = []
	config.settings_changed.connect(func(section: String, key: String) -> void: told.append(section + "/" + key))
	config._set_option("audio", "body", 7)
	_check("uma opção sozinha: igual a antes, com uma gravação e um aviso", FileAccess.get_file_as_bytes(CONFIG) == one and config.writes == 1 and told == ["audio/body"])

	_store(CONFIG, old)
	config._read_only = true
	config.set_avatar(recipe)
	config._read_only = false
	_check("a janela só de leitura não grava", FileAccess.get_file_as_string(CONFIG) == old and config.writes == 1 and config.get_avatar()["body"] == "woman")
	DirAccess.remove_absolute(CONFIG)
	config.set_avatar(_full_recipe("man"))
	_check("sem conseguir ler o arquivo, nada é gravado, e o avatar vale até fechar", not FileAccess.file_exists(CONFIG) and config.writes == 1
			and config.get_avatar()["body"] == "man" and told.back() == "avatar/colors")
	config.free()
	_store(CONFIG, backup)


## Um AppConfig recém-aberto que conta as gravações. É escrito aqui porque um teste não pode
## herdar dele direto: ele usa os autoloads, que ainda não existem quando o teste é lido.
func _open_config() -> Node:
	var script := GDScript.new()
	script.source_code = "extends \"res://autoload/app_config.gd\"\nvar writes: int = 0\nfunc _save_text(text: String) -> void:\n\twrites += 1\n\tsuper(text)\n"
	script.reload()
	var config: Node = script.new()
	root.add_child(config)
	return config


func _check_files() -> void:
	print("== a fila e os amigos ==")
	_clean_folder()
	var service := root.get_node("FriendsService")
	service._friend_ids = PackedStringArray([FRIEND])
	var avatars := _open_avatars()
	var nothing := range(6).all(func(i: int) -> bool: return avatars.get_saved(i) == null)
	_check("a fila nasce com 6 lugares vazios", avatars.SLOTS == 6 and nothing and avatars.get_saved(6) == null and avatars.get_saved(-1) == null)
	var full := AvatarSpec.from_dict(_full_recipe())
	avatars.save_to(5, full)
	avatars.save_to(0, AvatarSpec.new())
	avatars.save_to(6, full)
	var heard: Array[String] = []
	avatars.friend_changed.connect(func(id: String) -> void: heard.append(id))
	avatars.remember_friend(FRIEND, _full_recipe(ASTRONAUT))
	avatars.remember_friend(FRIEND, _full_recipe(ASTRONAUT))
	avatars.remember_friend(STRANGER, _full_recipe())
	avatars.remember_friend("", _full_recipe())
	_check("avisa uma vez, e só do amigo", heard == [FRIEND])
	_check("quem não é amigo não é guardado", not avatars._friends.has(STRANGER))
	avatars.free()

	avatars = _open_avatars()
	_check("reaberto, a fila é a mesma, com as peças", avatars.get_saved(5) != null and avatars.get_saved(5).to_dict() == _full_recipe()
			and avatars.get_saved(0) != null and avatars.get_saved(1) == null)
	var known: AvatarSpec = avatars.recipe_for_friend(FRIEND)
	_check("e o amigo também", known != null and known.body == ASTRONAUT and known.finish == 4)
	avatars.erase_saved(5)
	avatars.free()
	avatars = _open_avatars()
	_check("apagar um lugar vale depois de reabrir", avatars.get_saved(5) == null and avatars.get_saved(0) != null)
	avatars.free()

	# O arquivo de amigos com o nome trocado no meio da gravação.
	var friends_file := FOLDER.path_join("amigos.json")
	var good := FileAccess.get_file_as_string(friends_file)
	DirAccess.rename_absolute(friends_file, friends_file + ".novo")
	avatars = _open_avatars()
	_check("caiu no meio da troca: vale o arquivo novo", avatars._friends.has(FRIEND))
	avatars.free()
	_store(friends_file, good)
	_store(friends_file + ".novo", good.left(40))
	avatars = _open_avatars()
	_check("caiu no meio da gravação: vale o de antes", avatars._friends.has(FRIEND))
	avatars.free()
	DirAccess.remove_absolute(friends_file + ".novo")

	for text: String in ["", "{", "[]", "null", "{\"slots\": 3, \"friends\": [1]}", "{\"slots\": [[], 1, \"a\", null, {}, {}, {}, {}], \"friends\": {\"abc\": {}}}",
			"{\"slots\": [{\"version\": 2, \"body\": [], \"parts\": {}}], \"friends\": {\"%s\": \"x\"}}" % FRIEND, "[".repeat(5000),
			" ".repeat(300 * 1024) + good]:
		_store(friends_file, text)
		_store(FOLDER.path_join("meus.json"), text)
		avatars = _open_avatars()
		_check("arquivo estranho (%s) não derruba nada" % text.strip_edges().left(24), not avatars._friends.has(FRIEND)
				and avatars.get_saved(5) == null and not avatars._friends.has("abc"))
		avatars.save_to(5, full)
		_check("  e ainda dá para guardar", avatars.get_saved(5) != null)
		avatars.free()

	# Amigos demais: sai o que mudou há mais tempo, e o arquivo cabe no teto.
	# Os números descem: a ordem da mudança não pode se confundir com a dos SteamIDs.
	var friends := PackedStringArray()
	for i in 301:
		friends.append(str(76561190000001300 - i))
	service._friend_ids = friends
	_clean_folder()
	avatars = _open_avatars()
	for id in friends:
		avatars.remember_friend(id, _full_recipe())
	avatars.free()
	avatars = _open_avatars()
	_check("guarda os 300 amigos mais recentes", not avatars._friends.has(friends[0])
			and avatars._friends.has(friends[1]) and avatars._friends.has(friends[300]))
	var size := FileAccess.get_file_as_bytes(FOLDER.path_join("amigos.json")).size()
	_check("300 amigos com a maior receita cabem no teto do arquivo (%d KB de %d)" % [size / 1024, avatars.MAX_FILE_BYTES / 1024],
			avatars._friends.size() == 300 and size < avatars.MAX_FILE_BYTES)
	avatars.remember_friend(friends[0], _full_recipe())
	_check("reaberto, ainda sai o que mudou há mais tempo", avatars._friends.has(friends[0]) and not avatars._friends.has(friends[1])
			and avatars._friends.has(friends[2]) and avatars._friends.has(friends[300]))
	service._friend_ids = PackedStringArray()
	avatars.remember_friend(friends[2], _full_recipe("man"))
	_check("sem a lista de amigos, ninguém é guardado", avatars.recipe_for_friend(friends[2]).body == "woman")
	avatars.free()
	_clean_folder()


## O SORTEIO do amigo (25.8): sem encontro, o amigo é um personagem da galeria.
func _check_lottery() -> void:
	print("== o sorteio ==")
	_clean_folder()
	var ids: Array[String] = []
	for i in 30:
		ids.append(str(76561190000002000 + i * 7))
	var avatars := _open_avatars()
	var first := ids.map(func(id: String) -> String: return avatars.recipe_for_friend(id).body)
	avatars.free()
	avatars = _open_avatars()
	var again := ids.map(func(id: String) -> String: return avatars.recipe_for_friend(id).body)
	_check("o mesmo amigo tem o mesmo personagem, também reaberto", first == again)
	_check("e não muda de uma versão do hub para outra", avatars.recipe_for_friend("76561190000000001").body == "meganthefox")
	var used := {}
	for body: String in first:
		used[body] = true
	print("   30 amigos usam %d personagens" % used.size())
	_check("30 amigos usam pelo menos 10 personagens", used.size() >= 10)
	_check("o Clássico não entra no sorteio", not used.has(AvatarSpec.CLASSIC)
			and used.keys().all(func(id: String) -> bool: return AvatarGallery.shared().find(id) != null))

	# Personagem novo na galeria: cada amigo fica como estava ou passa a ser o novo.
	var newcomer := AvatarCharacter.new()
	newcomer.id = "novato"
	AvatarGallery.shared().characters.append(newcomer)
	var moved := 0
	var strayed := 0
	for i in ids.size():
		var now: String = avatars.recipe_for_friend(ids[i]).body
		if now != first[i]:
			moved += 1
			if now != "novato":
				strayed += 1
	AvatarGallery.shared().characters.erase(newcomer)
	print("   com um personagem novo, %d de 30 mudam" % moved)
	_check("personagem novo só muda quem passa a ser ele", strayed == 0 and moved < 8)

	var service := root.get_node("FriendsService")
	service._friend_ids = PackedStringArray([FRIEND])
	avatars.remember_friend(FRIEND, _full_recipe(AvatarSpec.CLASSIC))
	_check("a escolha do amigo vale mais que o sorteio", avatars.recipe_for_friend(FRIEND).body == AvatarSpec.CLASSIC)
	service._friend_ids = PackedStringArray()
	avatars.free()
	_clean_folder()


func _clean_folder() -> void:
	if not DirAccess.dir_exists_absolute(FOLDER):
		return
	for file in DirAccess.get_files_at(FOLDER):
		DirAccess.remove_absolute(FOLDER.path_join(file))
	DirAccess.remove_absolute(FOLDER)


func _check_gallery() -> void:
	print("== a galeria ==")
	var gallery := AvatarGallery.shared()
	var ids := {}
	for character in gallery.characters:
		ids[character.id] = true
		_check("%s: arquivo, altura, nome e licença" % character.id, ResourceLoader.exists(character.model) and not character.display_name.is_empty()
				and character.height >= AvatarGallery.MIN_HEIGHT and character.height <= AvatarGallery.MAX_HEIGHT
				and character.license.contains("CC0") and character.id == character.id.to_lower())
	_check("o Clássico é o primeiro, e nenhum id repete", gallery.characters[0].id == AvatarSpec.CLASSIC and ids.size() == gallery.characters.size())
	_check("a altura do Clássico é a do corpo", is_equal_approx(gallery.characters[0].height, AvatarBody.DEFAULT_HEIGHT))
	# Três personagens só do teste, na memória.
	for row: Array in [[OTHER, "res://assets/models/avatar/personagens/astronauta.glb"], [MIDDLE, "res://assets/models/home/armchair.glb"], [MISSING, "res://assets/nao_existe.glb"]]:
		var character := AvatarCharacter.new()
		character.id = row[0]
		character.model = row[1]
		gallery.characters.append(character)


# --- O corpo ---------------------------------------------------------------------------------

func _spec(body: String) -> AvatarSpec:
	var spec := AvatarSpec.new()
	spec.body = body
	return spec


## Espera o modelo pedido aparecer (até 5 s).
func _arrive(body: AvatarBody) -> void:
	var limit := Time.get_ticks_msec() + 5000
	while body._shown.key != body._wanted and Time.get_ticks_msec() < limit:
		await process_frame


## Espera tudo o que está carregando chegar (até 5 s), e mais uns quadros.
func _all_loaded() -> void:
	var limit := Time.get_ticks_msec() + 5000
	while not AvatarModel._waiting.is_empty() and Time.get_ticks_msec() < limit:
		await process_frame
	for i in 3:
		await process_frame


func _modifiers(body: AvatarBody) -> Array[StringName]:
	var names: Array[StringName] = []
	for child in body.get_skeleton().get_children():
		if child is SkeletonModifier3D:
			names.append(child.name)
	return names


func _bone(body: AvatarBody, bone: StringName) -> Vector3:
	var skeleton := body.get_skeleton()
	return body.to_local(skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin)


func _check_first_model() -> void:
	print("== o primeiro modelo ==")
	var body := AvatarBody.new()
	body.spec = _spec(ASTRONAUT)
	root.add_child(body)
	_check("enquanto carrega, o corpo tem esqueleto e nada aparece", body.get_skeleton() != null
			and not body.get_meshes()[0].is_visible_in_tree())
	await _arrive(body)
	_check("chegou o astronauta, com o material dele", body._shown.key == ASTRONAUT and body.get_meshes()[0].is_visible_in_tree()
			and body.get_meshes()[0].material_override == null)
	var skeleton := body.get_skeleton()
	var top := body.to_local(skeleton.global_transform * skeleton.get_bone_global_rest(skeleton.find_bone(AvatarClips.HEAD_TOP)).origin).y
	_check("com 1,70 m (%.3f)" % top, absf(top - 1.7) < 0.01 and is_equal_approx(body.height, 1.7))
	var arms := skeleton.get_bone_global_rest(skeleton.find_bone(AvatarClips.LEFT_UPPER_ARM)).origin \
			- skeleton.get_bone_global_rest(skeleton.find_bone(AvatarClips.RIGHT_UPPER_ARM)).origin
	_check("olhando para +Z", (body.global_basis.inverse() * skeleton.global_basis * arms).normalized().x > 0.95)
	# Outro corpo igual não espera, e os montados chegam pela mesma porta (check_avatar_builder).
	var second := AvatarBody.new()
	second.spec = _spec(ASTRONAUT)
	root.add_child(second)
	_check("o segundo astronauta já nasce pronto", second._shown.key == ASTRONAUT and second.get_meshes()[0].is_visible_in_tree())
	for id: String in ["man", "woman"]:
		var bare := AvatarSpec.from_dict(_full_recipe(id))
		bare.finish = 0  # o acabamento cobriria as cores (check_avatar_finish)
		second.apply_spec(bare)
		var before := second._shown.key
		await _arrive(second)
		_check("\"%s\" é montado: fica o de antes, e ele chega" % id, not before.contains(id) and second._shown.key == AvatarModel.key_of(bare)
				and second._shown.key.contains(id) and second.get_meshes().size() == 5)
	second.apply_spec(_spec(MISSING))
	await _arrive(second)
	_check("o arquivo que não abre: mostra o Clássico", second._shown.key == MISSING and second.get_meshes()[0].material_override == second.get_palette()
			and second.get_meshes()[0].is_visible_in_tree())
	body.free()
	second.free()


## Andando, olhando, com a mão indo a um ponto, sem cabeça e com a sombra à parte.
func _check_swap_walking() -> void:
	print("== trocar andando ==")
	var body := AvatarBody.new()
	root.add_child(body)
	body.settle()
	body.set_process(false)  # daqui em diante, o tempo do corpo é o do teste
	var target := Node3D.new()
	target.position = Vector3(0.3, 1.1, 0.5)
	root.add_child(target)
	body.set_rest(0.05)
	body.set_head_hidden(true)
	body.set_shadow_mode(AvatarBody.ShadowMode.OFF)
	body.set_render_layers(AvatarBody.reflection_layers())
	body.set_shadow_twin_layers(AvatarBody.view_layers(true))
	body.get_meshes()[0].transparency = 0.4
	body.set_detail(AvatarBody.Detail.FULL)
	body.reach(target)
	body.look_at_point(Vector3(2.0, 1.5, 3.0))
	for i in 40:
		body.move(Vector3(0.0, 0.0, 1.6), true)
		body.advance(1.0 / 60.0)
	for id: String in [ASTRONAUT, "cooltiger", "human"]:  # o Tigre tem o rabo que balança (25.19)
		var phase := body.get_step_phase()
		var head := body._look._head
		var old := body.get_skeleton()
		var arms: Array[float] = []
		var read := func() -> void:
			arms.append(_bone(body, AvatarClips.RIGHT_UPPER_ARM).y - _bone(body, AvatarClips.RIGHT_HAND).y)
		body.model_changed.connect(read)
		body.apply_spec(_spec(id))
		await _arrive(body)
		body.model_changed.disconnect(read)
		_check("%s: outro esqueleto, e o aviso saiu uma vez" % id, body.get_skeleton() != old and arms.size() == 1)
		_check("  já na pose, sem os braços em T (a mão %.2f m abaixo do ombro)" % arms[0], arms[0] > 0.2)
		var order := AvatarBody.MODIFIER_ORDER.filter(func(piece: StringName) -> bool: return piece != &"Sway" or id == "cooltiger")
		_check("  os modificadores na ordem fixa %s" % str(_modifiers(body)), _modifiers(body) == order)
		_check("  a fase do passo e o olhar seguem", phase >= 0.0 and body.get_step_phase() == phase and body._look._head == head
				and body._look.active)
		_check("  a mão segue indo ao ponto", body.is_reaching())
		_check("  sem cabeça e com o detalhe", body.is_head_hidden() and body._head_modifier.active
				and body._head_modifier.bone == body.get_skeleton().find_bone(AvatarClips.NECK) and body.get_detail() == AvatarBody.Detail.FULL)
		_check("  as camadas, a sombra e a transparência", body.get_meshes().all(func(m: MeshInstance3D) -> bool:
				return (m.layers == AvatarBody.reflection_layers() and is_equal_approx(m.transparency, 0.4)
						and m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)))
		_check("  a sombra à parte", body.get_shadow_twin_layers() == AvatarBody.view_layers(true)
				and body.get_shadow_twins().size() == body.get_meshes().size() and body.get_shadow_twins()[0].is_inside_tree()
				and body.get_shadow_twins()[0].cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				and body.get_shadow_twins()[0].material_override == body.get_meshes()[0].material_override)
		var before := body.get_step_phase()
		for i in 30:
			body.move(Vector3(0.0, 0.0, 1.6), true)
			body.advance(1.0 / 60.0)
		_check("  e segue andando, com os pés perto do chão (%.2f m)" % minf(_bone(body, AvatarClips.LEFT_TOES).y, _bone(body, AvatarClips.RIGHT_TOES).y),
				body.get_step_phase() != before and minf(_bone(body, AvatarClips.LEFT_TOES).y, _bone(body, AvatarClips.RIGHT_TOES).y) < 0.12)
	body.free()
	target.free()


## Na cama e, depois, dançando.
func _check_swap_resting() -> void:
	print("== trocar deitado e dançando ==")
	var body := AvatarBody.new()
	root.add_child(body)
	body.settle()
	body.set_process(false)
	body.set_rest(2.0, 0.5)
	for i in 5:
		body.advance(1.0 / 60.0)
	body.apply_spec(_spec(ASTRONAUT))
	await _arrive(body)
	var lying: Array[Vector3] = []
	var read := func() -> void: lying.assign([_bone(body, AvatarClips.HEAD), _bone(body, AvatarClips.LEFT_FOOT)])
	body.get_skeleton().skeleton_updated.connect(read)
	body.advance(1.0 / 60.0)
	await process_frame
	_check("deitado: segue deitado, na altura do colchão (cabeça %.2f, pé %.2f)" % [lying[0].y, lying[1].y], body.get_rest() == 2.0
			and absf(lying[0].y - lying[1].y) < 0.25 and lying[0].y > 0.5 and lying[0].z < -0.2 and lying[1].z > 0.2)
	body.get_skeleton().skeleton_updated.disconnect(read)
	body.set_rest(0.0)
	body.settle()
	body.advance(1.0 / 60.0)
	body.play_gesture(AvatarGestures.DANCE_1)
	for i in 50:
		body.advance(1.0 / 60.0)
	var time := body.get_gestures().time
	body.apply_spec(null)
	_check("dançando: a dança segue de onde estava", body._shown.key == "human" and body.get_gesture() == AvatarGestures.DANCE_1
			and time > 0.5 and body.get_gestures().time == time and body.is_in_group(AvatarGestures.DANCING))
	body.free()


## A cama, o olhar e a mão leem o esqueleto novo: o corpo que trocou de modelo fica na mesma
## pose de um que já nasceu com ele e recebeu os mesmos passos.
func _check_pieces() -> void:
	print("== as peças leem o esqueleto novo ==")
	var keeper := AvatarBody.new()  # segura o astronauta na memória: as trocas são na hora
	keeper.spec = _spec(ASTRONAUT)
	root.add_child(keeper)
	await _arrive(keeper)
	var target := Node3D.new()
	target.position = Vector3(0.25, 1.1, 0.35)
	root.add_child(target)
	var starts: Dictionary[String, Callable] = {
		"a cama, sentando": func(body: AvatarBody) -> void: body.set_rest(0.7, 0.5),
		"o olhar": func(body: AvatarBody) -> void: body.look_at_point(Vector3(0.3, 1.2, 0.5)),
		"a mão": func(body: AvatarBody) -> void: body.reach(target),
	}
	for piece in starts:
		for ids: Array in [["human", ASTRONAUT], [ASTRONAUT, "human"]]:
			var swapped := await _pose_of(ids[0], ids[1], starts[piece])
			var born := await _pose_of(ids[1], ids[1], starts[piece])
			var worst := 0.0
			for i in born.size():
				worst = maxf(worst, swapped[i].distance_to(born[i]))
			_check("%s, de %s para %s: a pose de quem já nasceu assim (%.4f m)" % [piece, ids[0], ids[1], worst],
					born.size() == AvatarClips.BONES.size() + 1 and swapped.size() == born.size() and worst < 0.002)
	keeper.free()
	target.free()


## Onde ficam os ossos (m, no corpo), e por fim a cabeça que a câmera segue, de um corpo que
## nasce "first", começa "start" e no meio do caminho vira "second".
func _pose_of(first: String, second: String, start: Callable) -> Array[Vector3]:
	var body := AvatarBody.new()
	body.spec = _spec(first)
	root.add_child(body)
	body.settle()
	body.set_process(false)
	body.set_detail(AvatarBody.Detail.SIMPLE)
	start.call(body)
	for i in 10:
		body.advance(1.0 / 60.0)
	await process_frame  # a pose sai no fim do quadro: é aí que a cama lê o esqueleto de antes
	body.apply_spec(_spec(second))
	for i in 60:
		body.advance(1.0 / 60.0)
	var pose: Array[Vector3] = []
	body.get_skeleton().skeleton_updated.connect(func() -> void:
		pose.clear()
		for bone in AvatarClips.BONES:
			pose.append(_bone(body, bone)))
	body.advance(1.0 / 60.0)
	await process_frame
	var head := body._look.walk_head
	pose.append(head if head.is_finite() else Vector3.ZERO)
	body.free()
	return pose


## O corpo que nunca anda, sem sombra e meio transparente (o amigo que chega).
func _check_swap_still() -> void:
	print("== trocar o corpo que nunca anda ==")
	var body := AvatarBody.new()
	body.cast_shadows = false
	root.add_child(body)
	body.set_transparency(0.4)
	body.play_idle(0.5)
	var player := body.get_animation_player()
	var at := player.current_animation_position
	body.apply_spec(_spec(ASTRONAUT))
	var seen: Array[float] = []
	body.model_changed.connect(func() -> void: seen.append(player.current_animation_position))
	await _arrive(body)
	await process_frame
	var mesh := body.get_meshes()[0]
	_check("o modelo novo herda a transparência e a sombra", body._shown.key == ASTRONAUT
			and is_equal_approx(mesh.transparency, 0.4) and mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_check("a mesma animação, no mesmo ponto (%.2f -> %.2f), e ela mexe o esqueleto novo" % [at, seen[0]], body.get_animation_player() == player
			and player.current_animation == AvatarBody.IDLE_ANIMATION and seen[0] >= at and seen[0] < at + 1.0
			and _bone(body, AvatarClips.LEFT_HAND).y < _bone(body, AvatarClips.LEFT_UPPER_ARM).y - 0.2)
	body.free()


func _check_ten_swaps() -> void:
	print("== trocar dez vezes ==")
	var body := AvatarBody.new()
	root.add_child(body)
	body.settle()
	body.set_process(false)
	body.set_rest(1.0)
	body.set_shadow_twin_layers(1)
	body.play_gesture(AvatarGestures.WAVE)
	body.advance(0.02)
	await process_frame
	var nodes := body.find_children("*", "", true, false).size()
	var orphans := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var order := _modifiers(body)
	for i in 10:
		body.apply_spec(_spec(ASTRONAUT if i % 2 == 0 else "human"))
		await _arrive(body)
		body.advance(0.02)
	await process_frame
	await process_frame
	_check("nenhum nó sobra no corpo (%d) nem solto" % nodes, body.find_children("*", "", true, false).size() == nodes
			and Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) <= orphans)
	_check("um modelo só, com os modificadores de antes, na ordem", body.get_child_count() == 1 and _modifiers(body) == order and order.size() == 4)
	body.free()


func _check_last_wins() -> void:
	print("== só o último pedido vale ==")
	var body := AvatarBody.new()
	root.add_child(body)
	var shown: Array[String] = []
	body.model_changed.connect(func() -> void: shown.append(body._shown.key))
	var painted := _spec(MIDDLE)
	painted.shirt_color = Color.RED
	body.apply_spec(painted)
	_check("enquanto carrega, o corpo de antes fica como era", body._shown.key == "human" and body.get_meshes()[0].is_visible_in_tree()
			and Color(body.get_palette().get_shader_parameter("shirt_color")).is_equal_approx(AvatarSpec.DEFAULT_COLORS["shirt"]))
	body.apply_spec(_spec("human"))
	body.apply_spec(_spec(ASTRONAUT))
	await _arrive(body)
	await _all_loaded()
	_check("três pedidos seguidos: só o último aparece %s" % str(shown), shown == [ASTRONAUT])
	body.apply_spec(_spec(MIDDLE))
	body.apply_spec(_spec(ASTRONAUT))
	await _all_loaded()
	_check("desistir no meio: fica o que estava %s" % str(shown), shown == [ASTRONAUT])

	# Fora da árvore na hora em que o modelo chega, e apagado antes de ele chegar.
	body.apply_spec(null)
	body.apply_spec(_spec(MIDDLE))
	body.apply_spec(_spec(ASTRONAUT))
	root.remove_child(body)
	await _all_loaded()
	root.add_child(body)
	await process_frame
	await _arrive(body)
	_check("fora da árvore na chegada: troca ao voltar", body._shown.key == ASTRONAUT)
	body.free()
	await process_frame
	var gone := AvatarBody.new()
	gone.spec = _spec(ASTRONAUT)
	root.add_child(gone)
	gone.free()
	await _all_loaded()
	_check("o corpo apagado no meio da carga não atrapalha", AvatarModel._waiting.is_empty())


## Conta os erros que a Godot escreve no log.
class ErrorCounter extends Logger:
	var errors: Array[String] = []

	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != ERROR_TYPE_WARNING:
			errors.append(rationale if not rationale.is_empty() else code)


## Quem ouve o model_changed pede outro personagem, que também precisa carregar.
func _check_ask_inside() -> void:
	print("== pedir outro modelo de dentro do aviso ==")
	var counter := ErrorCounter.new()
	OS.add_logger(counter)
	var body := AvatarBody.new()
	root.add_child(body)
	body.model_changed.connect(func() -> void: body.apply_spec(_spec(OTHER)), CONNECT_ONE_SHOT)
	body.apply_spec(_spec(ASTRONAUT))
	var loading := AvatarModel._waiting.has(ASTRONAUT)
	await _all_loaded()
	await _arrive(body)
	OS.remove_logger(counter)
	_check("o segundo chega, sem erro no log %s" % str(counter.errors), loading and body._shown.key == OTHER and counter.errors.is_empty())
	body.free()


# --- O jogador ---------------------------------------------------------------------------------

func _check_player() -> void:
	print("== os dois corpos do jogador ==")
	var app := root.get_node("AppConfig")
	var avatars := root.get_node("Avatars")
	var backup := FileAccess.get_file_as_string(CONFIG)
	var original: Dictionary = app.get_avatar()
	var rig: Node3D = load("res://player/player_avatar.gd").new()
	root.add_child(rig)
	var first: AvatarBody = rig.get_first_person_body()
	var full: AvatarBody = rig.get_full_body()
	var when: Array[int] = []
	for body: AvatarBody in [first, full]:
		body.model_changed.connect(func() -> void: when.append(Engine.get_process_frames()))
	for id: String in [ASTRONAUT, "human", ASTRONAUT]:
		when.clear()
		avatars.set_mine(_spec(id))
		await _arrive(first)
		await _arrive(full)
		_check("%s: os dois trocam no mesmo quadro" % id, first._shown.key == id and full._shown.key == id
				and when.size() == 2 and when[0] == when[1])
	_check("o de primeira pessoa segue sem cabeça e sem sombra", first.is_head_hidden() and not full.is_head_hidden()
			and first.get_shadow_mode() == AvatarBody.ShadowMode.OFF and full.get_shadow_twin_layers() != 0)
	rig.free()
	app.set_avatar(original)
	_store(CONFIG, backup)


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
