class_name VdfBinary
extends RefCounted
## Leitor dos arquivos BINÁRIOS da Steam (o "KeyValues" da Valve, sem texto).
## O irmão dele para os arquivos de texto é o Vdf.
##
## NÃO é um autoload: só funções estáticas, que podem rodar numa thread.
##   appcache/packageinfo.vdf          os pacotes (licenças) da conta;
##   appcache/appinfo.vdf              tipo, nome e tags de cada app (um arquivo);
##   appcache/appinfo/appinfo_XX.vdf   o mesmo, em pedaços (desde dezembro de 2026).
##
## Estes formatos são internos da Steam e podem mudar sem aviso. Por isso todo
## número do arquivo é conferido antes de ser usado, e qualquer coisa estranha
## (arquivo cortado, tamanho impossível, versão desconhecida) faz a função
## devolver false: "não deu". Aí o que já foi posto em "out" não vale. Nenhum
## erro é impresso, e nenhum laço passa do fim do arquivo.

const PACKAGEINFO_MAGIC: int = 0x06565528
const APPINFO_FILE_MAGIC: int = 0x07564429
const APPINFO_CHUNK_MAGIC: int = 0x0756442a

# Os tipos de valor. Cada item é: tipo (1 byte), nome e valor.
const TYPE_BLOCK: int = 0
const TYPE_TEXT: int = 1
const TYPE_INT32: int = 2
const TYPE_FLOAT: int = 3
const TYPE_POINTER: int = 4
const TYPE_COLOR: int = 6
const TYPE_UINT64: int = 7
const TYPE_END: int = 8
const TYPE_INT64: int = 10
const TYPE_END_ALT: int = 11

## Blocos dentro de blocos: os arquivos de verdade chegam a 7.
const MAX_DEPTH: int = 32
const MAX_NAME_LENGTH: int = 200
const MAX_TAGS: int = 64

const PACKAGES_END: int = 0xFFFFFFFF
## Antes dos dados de cada pacote: hash (20), número da mudança (4), token (8).
const PACKAGE_HEADER_SIZE: int = 32
## Antes dos dados de cada app no arquivo único: estado, data, token, 2 hashes...
const FILE_APP_HEADER_SIZE: int = 60
const CHUNK_HEADER_SIZE: int = 44
## A parte fixa de cada linha do índice de um pedaço.
const CHUNK_ENTRY_SIZE: int = 16
## Antes dos dados de cada app num pedaço: o hash deles.
const CHUNK_APP_HEADER_SIZE: int = 20

## O que não é UTF-8 de verdade vira este sinal.
const BAD_CHAR: String = "?"

# O cursor: onde a leitura está, e até onde ela pode ir.
var _bytes: PackedByteArray
var _pos: int = 0
var _end: int = 0
## Tabela de textos: os nomes viram números dela. Sem tabela (packageinfo), o
## nome vem escrito em cada item.
var _keys: PackedStringArray
var _has_table: bool = false
## Algo não bateu. Depois disto, nada do que foi lido vale.
var _bad: bool = false


## Põe em "out" (app_id -> true) os apps de todos os pacotes da conta.
static func read_package_app_ids(bytes: PackedByteArray, out: Dictionary[int, bool]) -> bool:
	if bytes.size() < 12 or bytes.decode_u32(0) != PACKAGEINFO_MAGIC:
		return false
	var pos := 8
	while pos + 4 <= bytes.size():
		if bytes.decode_u32(pos) == PACKAGES_END:
			return true
		var cursor := _cursor(bytes, pos + 4 + PACKAGE_HEADER_SIZE, bytes.size())
		var package := cursor._read_block(1)
		if cursor._bad:
			return false
		for content: Variant in package.values():
			var app_ids: Variant = content.get("appids") if content is Dictionary else null
			if not app_ids is Dictionary:
				continue
			for app_id: Variant in app_ids.values():
				if app_id is int and app_id > 0:
					out[app_id] = true
		pos = cursor._pos
	return false  # acabou sem a marca do fim: arquivo cortado


## Lê o appinfo.vdf de um arquivo só. "wanted" são os apps que interessam (os
## outros são pulados). Cada um vira, em "out":
##   app_id -> {"type": "game", "name": "Balatro", "tags": Array[int]}
## As tags vêm da mais votada para a menos votada, como na loja.
static func read_appinfo_file(bytes: PackedByteArray, wanted: Dictionary[int, bool], out: Dictionary[int, Dictionary]) -> bool:
	if bytes.size() < 20 or bytes.decode_u32(0) != APPINFO_FILE_MAGIC:
		return false
	# A tabela de textos fica no fim, depois dos apps.
	var table := bytes.decode_s64(8)
	if table < 16 or table > bytes.size() - 4:
		return false
	var keys := PackedStringArray()
	if not _read_table(bytes, table + 4, bytes.size(), bytes.decode_u32(table), keys):
		return false

	var pos := 16
	while pos + 4 <= table:
		var app_id := bytes.decode_u32(pos)
		if app_id == 0:
			return true
		if pos + 8 > table:
			return false
		var size := bytes.decode_u32(pos + 4)
		pos += 8
		if size < FILE_APP_HEADER_SIZE or pos + size > table:
			return false
		if wanted.has(app_id) and not _read_app(bytes, pos + FILE_APP_HEADER_SIZE, pos + size, keys, app_id, out):
			return false
		pos += size
	return false


## Lê um pedaço (o "index" de "count") do appinfo. Um pedaço sem app nenhum é
## normal. O resto é igual ao read_appinfo_file.
##
## O pedaço é: cabeçalho, índice, tabela de textos e dados dos apps. O índice
## diz o app, onde os dados começam, o tamanho deles e o tamanho do resto da
## própria linha (que não usamos).
static func read_appinfo_chunk(bytes: PackedByteArray, index: int, count: int,
		wanted: Dictionary[int, bool], out: Dictionary[int, Dictionary]) -> bool:
	if bytes.size() < CHUNK_HEADER_SIZE or bytes.decode_u32(0) != APPINFO_CHUNK_MAGIC:
		return false
	if bytes.decode_u32(8) != index or bytes.decode_u32(12) != count:
		return false  # falta um pedaço, ou ele está fora do lugar
	var apps := bytes.decode_u32(16)
	var table := CHUNK_HEADER_SIZE + bytes.decode_u32(20)
	var data := table + bytes.decode_u32(28)
	if data + bytes.decode_u32(32) != bytes.size():
		return false
	var keys := PackedStringArray()
	if not _read_table(bytes, table, data, bytes.decode_u32(24), keys):
		return false

	var pos := CHUNK_HEADER_SIZE
	var app_start := data  # os apps vêm em ordem: nenhum volta para trás
	for i in apps:
		if pos + CHUNK_ENTRY_SIZE > table:
			return false
		var app_id := bytes.decode_u32(pos)
		var start := data + bytes.decode_u32(pos + 4)
		var end := start + bytes.decode_u32(pos + 8)
		pos += CHUNK_ENTRY_SIZE + bytes.decode_u32(pos + 12)
		if start < app_start or start + CHUNK_APP_HEADER_SIZE > end or end > bytes.size():
			return false
		app_start = end
		if wanted.has(app_id) and not _read_app(bytes, start + CHUNK_APP_HEADER_SIZE, end, keys, app_id, out):
			return false
	return pos == table


## Lê os dados de um app: "appinfo" { "appid" N  "common" { ... } ... }.
static func _read_app(bytes: PackedByteArray, from: int, to: int, keys: PackedStringArray,
		app_id: int, out: Dictionary[int, Dictionary]) -> bool:
	var cursor := _cursor(bytes, from, to)
	cursor._keys = keys
	cursor._has_table = true
	if cursor._read_type() != TYPE_BLOCK or cursor._read_key() != "appinfo":
		return false
	# Só o "common" interessa, e ele vem no começo: o resto nem é lido.
	var info := cursor._read_block(1, "common")
	var found_id: Variant = info.get("appid")
	if cursor._bad or not found_id is int or found_id != app_id:
		return false

	var common: Variant = info.get("common")
	if not common is Dictionary:
		common = {}  # app de que a Steam só sabe o número
	var tags: Array[int] = []
	var store_tags: Variant = common.get("store_tags")
	if store_tags is Dictionary:
		for i in mini(store_tags.size(), MAX_TAGS):
			var tag: Variant = store_tags.get(str(i))  # "0" é a mais votada
			if tag is int and tag > 0:
				tags.append(tag)
	out[app_id] = {
		"type": cursor._text_of(common.get("type")).to_lower(),
		"name": cursor._text_of(common.get("name")).strip_edges().left(MAX_NAME_LENGTH),
		"tags": tags,
	}
	return true


## Lê "count" textos, um depois do outro, cada um terminado por um byte zero.
static func _read_table(bytes: PackedByteArray, from: int, to: int, count: int, keys: PackedStringArray) -> bool:
	var pos := from
	for i in count:
		var zero := bytes.find(0, pos) if pos < to else -1
		if zero == -1 or zero >= to:
			return false
		keys.append(_decode(bytes.slice(pos, zero)))
		pos = zero + 1
	return true


static func _cursor(bytes: PackedByteArray, from: int, to: int) -> VdfBinary:
	var cursor := VdfBinary.new()
	cursor._bytes = bytes
	cursor._pos = from
	cursor._end = to
	return cursor


## Lê os itens até o fim do bloco. Com "last_key", para logo depois desse item.
## Os textos ficam como posição no arquivo (veja _text_of), porque quase nenhum
## é usado. Os tipos que não usamos são só pulados.
func _read_block(depth: int, last_key: String = "") -> Dictionary:
	var result := {}
	if depth > MAX_DEPTH:
		_bad = true
	while not _bad:
		var type := _read_type()
		if type == TYPE_END or type == TYPE_END_ALT:
			break
		var key := _read_key()
		match type:
			TYPE_BLOCK:
				result[key] = _read_block(depth + 1)
			TYPE_TEXT:
				result[key] = _read_text_range()
			TYPE_INT32:
				result[key] = _bytes.decode_s32(_take(4))
			TYPE_FLOAT, TYPE_POINTER, TYPE_COLOR:
				_take(4)
			TYPE_UINT64, TYPE_INT64:
				_take(8)
			_:
				_bad = true
		if key == last_key and not last_key.is_empty():
			break
	return result


func _read_type() -> int:
	return _bytes[_take(1)]


func _read_key() -> String:
	if not _has_table:
		return _text_of(_read_text_range())
	var index := _bytes.decode_u32(_take(4))
	if index >= _keys.size():
		_bad = true
		return ""
	return _keys[index]


## Onde está o próximo texto: x = começo, y = fim (o byte zero).
func _read_text_range() -> Vector2i:
	var zero := _bytes.find(0, _pos) if _pos < _end else -1
	if _bad or zero == -1 or zero >= _end:
		_bad = true
		return Vector2i.ZERO
	var text_range := Vector2i(_pos, zero)
	_pos = zero + 1
	return text_range


## O texto de uma posição lida pelo _read_text_range ("" se não for uma).
func _text_of(text_range: Variant) -> String:
	if not text_range is Vector2i:
		return ""
	return _decode(_bytes.slice(text_range.x, text_range.y))


## Anda "size" bytes e devolve de onde eles começam. Se não couber, marca a
## leitura como ruim e devolve 0, que todo arquivo tem (o cabeçalho já foi
## conferido).
func _take(size: int) -> int:
	if _bad or _pos + size > _end:
		_bad = true
		return 0
	_pos += size
	return _pos - size


## Bytes em UTF-8 -> texto. A função da Godot imprime um erro quando o texto
## não é UTF-8 de verdade; aqui, o pedaço ruim só vira "?".
static func _decode(bytes: PackedByteArray) -> String:
	var plain := true
	for byte in bytes:
		if byte >= 0x80:
			plain = false
			break
	if plain:
		return bytes.get_string_from_ascii()

	var text := ""
	var pos := 0
	while pos < bytes.size():
		var first := bytes[pos]
		pos += 1
		if first < 0x80:
			text += String.chr(first)
			continue
		# O primeiro byte diz quantos vêm depois, e o menor código que vale.
		var more := 0
		var code := 0
		var smallest := 0
		if first >= 0xC0 and first < 0xE0:
			more = 1
			code = first & 0x1F
			smallest = 0x80
		elif first >= 0xE0 and first < 0xF0:
			more = 2
			code = first & 0x0F
			smallest = 0x800
		elif first >= 0xF0 and first < 0xF8:
			more = 3
			code = first & 0x07
			smallest = 0x10000
		var taken := 0
		while taken < more and pos < bytes.size() and (bytes[pos] & 0xC0) == 0x80:
			code = (code << 6) | (bytes[pos] & 0x3F)
			pos += 1
			taken += 1
		var valid := more > 0 and taken == more and code >= smallest and code <= 0x10FFFF \
				and not (code >= 0xD800 and code <= 0xDFFF)
		text += String.chr(code) if valid else BAD_CHAR
	return text
