extends Node
## AppConfig: lê as preferências do usuário em user://config.cfg (autoload).
##
## Onde fica o arquivo: %APPDATA%\Godot\app_userdata\Game Hub\config.cfg
## (no Linux: ~/.local/share/godot/app_userdata/Game Hub/config.cfg;
## no editor: menu Projeto > Abrir Pasta de Dados do Usuário).
##
## Na primeira vez, o arquivo é criado com comentários explicando cada opção.
## Depois disso o hub mexe no arquivo só de dois jeitos, sem nunca apagar o que
## você escreveu:
##   - seções novas (de fases novas do projeto) são ACRESCENTADAS no fim;
##   - o menu de pausa troca SÓ a linha da opção mudada (os comentários ficam).
##
## Quando uma opção muda pelo menu, o sinal settings_changed avisa quem liga
## para ela (a cidade troca a qualidade, o relógio troca a hora...).

## Uma opção mudou (seção e nome, como no arquivo).
signal settings_changed(section: String, key: String)

const CONFIG_PATH: String = "user://config.cfg"
## Segunda janela de teste (Fase 21.6): com este argumento de usuário (depois do
## "--" na linha da Godot), o hub lê ESTE arquivo no lugar do config.cfg e NUNCA
## grava nele nem no config.cfg: as mudanças ficam só na memória. Serve para
## abrir um segundo hub na mesma máquina sem tocar no seu (tools/abrir_segunda_janela.sh).
const READ_ONLY_ARG: String = "--config-so-leitura="

## Seção dos amigos (fase 5). Fica separada para poder ser acrescentada em
## arquivos criados antes dela existir.
const STEAM_SECTION_TEXT: String = """
[steam]

; Chave da Steam Web API, para ver seus amigos na cidade.
; Pegue em https://steamcommunity.com/dev/apikey (em "domínio", escreva localhost)
; e cole entre as aspas. Ex.: web_api_key="0123ABCD..."
; SEGREDO: não mostre para ninguém. Se vazar, apague a chave na mesma página.
web_api_key=""

; Seu SteamID64 (17 dígitos). Vazio = descobrir sozinho pela Steam.
steam_id=""

; false = não mostrar amigos (e não avisar sobre a chave).
friends_enabled=true

; Foto e nome acima da cabeça dos amigos: true ou false. Desligado, ainda dá
; para ver quem é olhando para o amigo.
friend_plates=true

; Amigos que o hub não mostra (SteamIDs separados por vírgula). O hub escreve
; aqui; para desfazer, use Configurações > Amigos.
hidden_friends=""
"""

## Seção de áudio (fase 6), acrescentada do mesmo jeito.
const AUDIO_SECTION_TEXT: String = """
[audio]

; Volumes de 0.0 (mudo) a 1.0 (máximo).
master_volume=0.8
; Passos, portal, avisos.
effects_volume=1.0
; Sons dos bairros (motor, cartas, vento...).
ambience_volume=0.8
; Jingles (a faixa "cidade pronta" e as próximas).
music_volume=0.7
; As vozes dos amigos no encontro (Esc › Configurações › Som e vídeo).
voice_volume=1.0
"""

## Seção de vídeo (P2: menu de pausa), acrescentada do mesmo jeito.
const VIDEO_SECTION_TEXT: String = """
[video]

; Qualidade do 3D: "alta" (tudo ligado), "media" (sem reflexos na tela) ou
; "leve" (sem reflexos nem sombreamento extra e 3D em 50%: para PCs fracos).
quality="alta"
; Hora da cidade: "relogio" (segue o relógio do PC), "ciclo" (o dia inteiro
; passa em 1 hora) ou parada em "dia", "tarde" ou "noite".
time_of_day="relogio"
; Céu da cidade: "fotos" (fotos HDRI) ou "sky3d" (sol, lua e nuvens calculados).
sky="fotos"
; Tempo da cidade: "dinamico" (abre, fecha e chove sozinho) ou um tempo fixo:
; "limpo" (sempre limpo), "nublado", "chuva_fraca" ou "chuva_forte".
weather="dinamico"
; Bússola e minimapa na tela: true ou false.
show_map=true
; Efeito de câmera (só na Média e na Alta): vinheta, grão e franja de cor
; leves, como numa câmera de cinema. true ou false.
camera_effect=true
"""

## Seção da janela (Fase Linux), acrescentada do mesmo jeito.
const WINDOW_SECTION_TEXT: String = """
[window]

; Só no Linux com Hyprland: em qual monitor os jogos abrem (num workspace
; novo). Use o nome que aparece em "hyprctl monitors", ex.: game_monitor="HDMI-A-1".
; Vazio (ou um monitor desligado) = o monitor que estiver em foco.
game_monitor=""
; Só no Linux com Hyprland: true = o hub força o jogo para a tela cheia.
; CUIDADO: jogos antigos que não mudam de tamanho (ex.: Undertale) ficam
; desenhados num canto. false (padrão) = o próprio jogo decide; use a opção
; de tela cheia dele (no Undertale, F4).
game_fullscreen=false
"""

## Seção dos controles (Fase 11), acrescentada do mesmo jeito.
const CONTROLS_SECTION_TEXT: String = """
[controls]

; true = a câmera balança ao andar, afunda ao pousar e abre o campo de visão
; correndo. Desligue se isso der enjoo.
camera_motion=true
; Visão do jogador: "first" (primeira pessoa) ou "third" (terceira pessoa).
; A tecla V (ou clicar o analógico direito) alterna.
view="first"
; Sensibilidade do mouse: multiplicador de 0.5 (lento) a 2.0 (rápido).
mouse_sensitivity=1.0
; Campo de visão em graus, de 60 a 100.
fov=75
; Sensibilidade do analógico direito do controle: de 0.5 (lento) a 2.0 (rápido).
stick_sensitivity=1.0
"""

## Seção da casa (Fase 13.3), acrescentada do mesmo jeito.
const HOME_SECTION_TEXT: String = """
[home]

; Tema da casa: o id de um tema (vazio = o padrão). Os temas ficam em
; profiles/homes/ e na lista de profiles/home_catalog.tres.
theme=""
; Posição dos móveis: vazio = a padrão (as disposições vêm na Fase 13.4).
layout=""
; Cor das paredes e do néon, como "#rrggbb". Vazio = a cor do tema.
wall_color=""
neon_color=""
"""

## Seção do avatar (Fase 13.6), acrescentada do mesmo jeito.
const AVATAR_SECTION_TEXT: String = """
[avatar]

; O seu avatar: o corpo e a cor de cada parte, como "#rrggbb".
; O corpo: "human" (o Clássico) ou um personagem, como "astronauta".
; Vazio = a cor padrão. As partes: pele (skin: rosto, braços, mãos e pés),
; olhos e sobrancelhas (eyes), cabelo (hair), camiseta (shirt) e calça (pants).
body="human"
skin=""
eyes=""
hair=""
shirt=""
pants=""
"""
## Num config.cfg novo, o avatar é o astronauta (Fase 25.1). O arquivo de antes que não tem a
## seção é de quem já usava o hub: ganha a de cima, com o Clássico.
const FIRST_AVATAR_LINE: String = "body=\"astronauta\""

## As linhas da seção [avatar] que não são cores.
const AVATAR_KEYS: Array[String] = ["body", "finish", "walk", "parts"]

## Seção dos apps (Fase 14.2), acrescentada do mesmo jeito.
const APPS_SECTION_TEXT: String = """
[apps]

; Só no Linux: programas que NÃO aparecem na estante de apps da casa.
; Os ids são os nomes dos arquivos de atalho do sistema (sem a extensão), separados por
; vírgula. Ex.: ocultos="avahi-discover,bvnc"
ocultos=""
; Os últimos apps abertos pelo hub (o hub escreve aqui; os mais recentes vêm
; primeiro na estante).
ultimos=""
"""

## Seção do encontro (Fase 21.3), acrescentada do mesmo jeito.
const MEETING_SECTION_TEXT: String = """
[meeting]

; Visitar amigos: a porta da rede onde a sua casa recebe visita (de 1024 a
; 65535). Quem visita usa o endereço e a porta que aparecem em Esc › Encontro.
; Troque só se outro programa já usar esta porta.
port=47630
"""

## Seções novas e o texto de cada uma: se o arquivo não tiver alguma, ela é
## acrescentada no fim.
const ADDED_SECTIONS: Dictionary[String, String] = {
	"steam": STEAM_SECTION_TEXT,
	"audio": AUDIO_SECTION_TEXT,
	"video": VIDEO_SECTION_TEXT,
	"window": WINDOW_SECTION_TEXT,
	"controls": CONTROLS_SECTION_TEXT,
	"home": HOME_SECTION_TEXT,
	"avatar": AVATAR_SECTION_TEXT,
	"apps": APPS_SECTION_TEXT,
	"meeting": MEETING_SECTION_TEXT,
}

## Valores aceitos para as opções de vídeo.
const QUALITY_LEVELS: Array[String] = ["leve", "media", "alta"]
const TIME_OF_DAY_MODES: Array[String] = ["relogio", "ciclo", "dia", "tarde", "noite"]
## Céu da cidade: "fotos" (três fotos HDRI misturadas) ou "sky3d" (o addon
## Sky3D: sol, lua, estrelas e nuvens calculados). Spike de 2026-10.
const SKY_MODES: Array[String] = ["fotos", "sky3d"]
## Os modos do tempo (Fase 19.6; o primeiro é o padrão). Os tempos são os do
## WeatherDirector da cidade (o check_weather_director confere que batem).
const WEATHER_MODES: Array[String] = ["dinamico", "limpo", "nublado", "chuva_fraca", "chuva_forte"]

## Canais de áudio (default_bus_layout.tres) e a opção de volume de cada um.
## O "Voz" (Fase 21.8) não está no .tres: o autoload Voice o cria em código.
const VOLUME_KEYS: Dictionary[String, String] = {
	"Master": "master_volume",
	"Efeitos": "effects_volume",
	"Ambiente": "ambience_volume",
	"Música": "music_volume",
	"Voz": "voice_volume",
}

## Volume de quem não tem a linha no arquivo (padrão 1.0). Vale também para
## quem já tinha um config.cfg de antes do canal existir.
const DEFAULT_VOLUMES: Dictionary[String, float] = {"Música": 0.7}

## Conteúdo inicial do arquivo (linhas com ";" são comentários).
const DEFAULT_CONFIG_TEXT: String = """; Configuração do Game Hub.
; Edite com o Bloco de Notas, salve e abra o hub de novo.
; Linhas que começam com ";" são comentários.

[library]

; Apps que NÃO devem virar prédio (App IDs separados por vírgula).
; 431960 = Wallpaper Engine, 993090 = Lossless Scaling
excluded_app_ids=[431960, 993090]

[categories]

; Forçar o bairro de um jogo:  App ID: "bairro"
; Bairros: esportes, rpg, sobrevivencia, simulacao, estrategia,
;          acao, cartas, aventura, casual, outros
; Exemplo (Stardew Valley no bairro de RPG):  overrides={ 413150: "rpg" }
overrides={}
""" + STEAM_SECTION_TEXT + AUDIO_SECTION_TEXT + VIDEO_SECTION_TEXT + WINDOW_SECTION_TEXT + CONTROLS_SECTION_TEXT

## Problema ao ler o arquivo, para o HUD avisar ("" = tudo certo).
var load_problem: String = ""

var _config := ConfigFile.new()
## De onde o config é lido (o config.cfg, ou o arquivo de teste da segunda janela).
var _path: String = CONFIG_PATH
## true na segunda janela: nada é gravado em disco.
var _read_only: bool = false


func _ready() -> void:
	_read_only_path_from_args(OS.get_cmdline_user_args())
	if not _read_only:
		if not FileAccess.file_exists(CONFIG_PATH):
			_write_default_file()
		else:
			var current_text := FileAccess.get_file_as_string(CONFIG_PATH)
			for section in ADDED_SECTIONS:
				if not current_text.contains("[%s]" % section):
					_append_to_file(ADDED_SECTIONS[section])

	var error := _config.load(_path)
	if error != OK:
		push_warning("Não consegui ler %s (erro %d). Usando valores padrão." % [_path, error])
		# Primeira linha = título do aviso; o resto = o que fazer.
		load_problem = "O config.cfg tem um erro de digitação\n" \
				+ "Confira aspas e colchetes. Por enquanto, uso as opções padrão."
		_config.parse(DEFAULT_CONFIG_TEXT)
	_apply_volumes()
	GraphicsQuality.apply_to_viewport(get_tree().root, get_quality())


## Acha o argumento da segunda janela e passa a ler só dele (veja READ_ONLY_ARG).
func _read_only_path_from_args(args: PackedStringArray) -> void:
	for arg in args:
		if arg.begins_with(READ_ONLY_ARG) and arg.length() > READ_ONLY_ARG.length():
			_path = arg.substr(READ_ONLY_ARG.length())
			_read_only = true
			return


## true na segunda janela de teste (o config é só de leitura).
func is_read_only() -> bool:
	return _read_only


## Aplica os volumes do config.cfg nos canais de áudio. Quem cria um canal
## depois (o Voice cria o "Voz") chama de novo.
func apply_volumes() -> void:
	_apply_volumes()


func _apply_volumes() -> void:
	for bus_name in VOLUME_KEYS:
		var bus := AudioServer.get_bus_index(bus_name)
		if bus == -1:
			continue
		var volume := get_volume(bus_name)
		AudioServer.set_bus_mute(bus, volume <= 0.0)
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(volume, 0.0001)))


# --- Som e vídeo -------------------------------------------------------------

## Volume de um canal ("Master", "Efeitos", "Ambiente", "Música" ou "Voz"), de 0.0 a 1.0.
## Valor estranho no arquivo (texto, lista, NaN ou fora de 0.0 a 1.0) vira o padrão.
func get_volume(bus_name: String) -> float:
	var fallback: float = DEFAULT_VOLUMES.get(bus_name, 1.0)
	return clean_volume(_config.get_value("audio", VOLUME_KEYS.get(bus_name, ""), fallback), fallback)


## Um volume lido do arquivo: um número de 0.0 a 1.0, ou o padrão.
static func clean_volume(value: Variant, fallback: float) -> float:
	if typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
		return fallback
	var volume := float(value)
	if not is_finite(volume) or volume < 0.0 or volume > 1.0:
		return fallback
	return volume


## Muda o volume na hora. save = false só aplica (enquanto o controle está
## sendo arrastado); save = true também grava no config.cfg.
func set_volume(bus_name: String, volume: float, save: bool = true) -> void:
	if not VOLUME_KEYS.has(bus_name):
		return
	var value := snappedf(clampf(volume, 0.0, 1.0), 0.01)
	if save:
		_set_option("audio", VOLUME_KEYS[bus_name], value)
	else:
		_config.set_value("audio", VOLUME_KEYS[bus_name], value)
	_apply_volumes()


## Qualidade do 3D: "leve", "media" ou "alta".
func get_quality() -> String:
	var level := str(_config.get_value("video", "quality", "alta")).strip_edges().to_lower()
	return level if level in QUALITY_LEVELS else "alta"


func set_quality(level: String) -> void:
	if not level in QUALITY_LEVELS:
		return
	_set_option("video", "quality", level)
	GraphicsQuality.apply_to_viewport(get_tree().root, level)


## Hora da cidade: um dos TIME_OF_DAY_MODES (o que cada um faz está no DayNight).
func get_time_of_day() -> String:
	var mode := str(_config.get_value("video", "time_of_day", "relogio")).strip_edges().to_lower()
	return mode if mode in TIME_OF_DAY_MODES else "relogio"


func set_time_of_day(mode: String) -> void:
	if mode in TIME_OF_DAY_MODES:
		_set_option("video", "time_of_day", mode)


## Céu da cidade: "fotos" (padrão) ou "sky3d".
func get_sky() -> String:
	var mode := str(_config.get_value("video", "sky", "fotos")).strip_edges().to_lower()
	return mode if mode in SKY_MODES else "fotos"


func set_sky(mode: String) -> void:
	if mode in SKY_MODES:
		_set_option("video", "sky", mode)


## Tempo da cidade: "dinamico" (padrão) ou um tempo fixo (WEATHER_MODES).
func get_weather() -> String:
	var mode := str(_config.get_value("video", "weather", "dinamico")).strip_edges().to_lower()
	return mode if mode in WEATHER_MODES else "dinamico"


func set_weather(mode: String) -> void:
	if mode in WEATHER_MODES:
		_set_option("video", "weather", mode)


## Bússola e minimapa ligados? (Padrão: sim.)
func get_show_map() -> bool:
	return bool(_config.get_value("video", "show_map", true))


func set_show_map(on: bool) -> void:
	_set_option("video", "show_map", on)


## Efeito de câmera ligado? (Fase 22.4: a vinheta, o grão e a franja do
## CameraFinish; só valem na Média e na Alta.) Padrão: sim, também para quem
## tem um config.cfg de antes da opção existir (sem a linha).
func get_camera_effect() -> bool:
	return bool(_config.get_value("video", "camera_effect", true))


func set_camera_effect(on: bool) -> void:
	_set_option("video", "camera_effect", on)


## Balanço da câmera ligado? (Padrão: sim.)
func get_camera_motion() -> bool:
	return bool(_config.get_value("controls", "camera_motion", true))


func set_camera_motion(on: bool) -> void:
	_set_option("controls", "camera_motion", on)


## As duas visões do jogador (Fase 20): primeira ou terceira pessoa.
const VIEW_FIRST: String = "first"
const VIEW_THIRD: String = "third"


## A visão escolhida. Padrão (ou valor inválido no arquivo): primeira pessoa.
func get_view() -> String:
	var view := str(_config.get_value("controls", "view", VIEW_FIRST))
	return view if view == VIEW_THIRD else VIEW_FIRST


## Só "first" e "third" valem; qualquer outra coisa é ignorada.
func set_view(view: String) -> void:
	if view == VIEW_FIRST or view == VIEW_THIRD:
		_set_option("controls", "view", view)


## Limites e padrões da sensibilidade do mouse (multiplicador) e do FOV (graus).
const MOUSE_SENSITIVITY_RANGE: Vector2 = Vector2(0.5, 2.0)
const FOV_RANGE: Vector2 = Vector2(60.0, 100.0)
const DEFAULT_FOV: float = 75.0


func get_mouse_sensitivity() -> float:
	return clampf(float(_config.get_value("controls", "mouse_sensitivity", 1.0)),
			MOUSE_SENSITIVITY_RANGE.x, MOUSE_SENSITIVITY_RANGE.y)


## save = false só aplica (enquanto o controle é arrastado); true grava.
func set_mouse_sensitivity(value: float, save: bool = true) -> void:
	_set_controls_value("mouse_sensitivity", snappedf(clampf(value, MOUSE_SENSITIVITY_RANGE.x, MOUSE_SENSITIVITY_RANGE.y), 0.05), save)


func get_stick_sensitivity() -> float:
	return clampf(float(_config.get_value("controls", "stick_sensitivity", 1.0)),
			MOUSE_SENSITIVITY_RANGE.x, MOUSE_SENSITIVITY_RANGE.y)


## Como o mouse: save = false só aplica; true grava.
func set_stick_sensitivity(value: float, save: bool = true) -> void:
	_set_controls_value("stick_sensitivity", snappedf(clampf(value, MOUSE_SENSITIVITY_RANGE.x, MOUSE_SENSITIVITY_RANGE.y), 0.05), save)


func get_fov() -> float:
	return clampf(float(_config.get_value("controls", "fov", DEFAULT_FOV)), FOV_RANGE.x, FOV_RANGE.y)


func set_fov(value: float, save: bool = true) -> void:
	_set_controls_value("fov", roundf(clampf(value, FOV_RANGE.x, FOV_RANGE.y)), save)


func _set_controls_value(key: String, value: Variant, save: bool) -> void:
	if save:
		_set_option("controls", key, value)
	else:
		_config.set_value("controls", key, value)
		settings_changed.emit("controls", key)


## O cartão de controles da primeira vez já foi visto? (Seção [ui]; ela entra
## no arquivo na primeira gravação.)
func get_seen_controls_hint() -> bool:
	return bool(_config.get_value("ui", "seen_controls_hint", false))


func set_seen_controls_hint(seen: bool) -> void:
	_set_option("ui", "seen_controls_hint", seen)


## O aviso de PC fraco ("experimente a qualidade Leve", Fase 18.3) já apareceu?
## Ele aparece uma vez só, nunca troca a qualidade sozinho.
func get_seen_quality_hint() -> bool:
	return bool(_config.get_value("ui", "seen_quality_hint", false))


func set_seen_quality_hint(seen: bool) -> void:
	_set_option("ui", "seen_quality_hint", seen)


## A casa (seção [home], Fase 13.3). O AppConfig guarda só os textos: quem sabe
## o que é "loft" ou "espelhada" é o Profiles. "" = o padrão do tema.
func get_home_theme() -> String:
	return str(_config.get_value("home", "theme", "")).strip_edges().to_lower()


func set_home_theme(id: String) -> void:
	_set_option("home", "theme", id.strip_edges().to_lower())


func get_home_layout() -> String:
	return str(_config.get_value("home", "layout", "")).strip_edges().to_lower()


func set_home_layout(id: String) -> void:
	_set_option("home", "layout", id.strip_edges().to_lower())


## Cor das paredes escolhida ("#rrggbb"), ou "" = a do tema.
func get_home_wall_color() -> String:
	return str(_config.get_value("home", "wall_color", "")).strip_edges()


func set_home_wall_color(html: String) -> void:
	_set_option("home", "wall_color", html.strip_edges())


## Cor do néon escolhida ("#rrggbb"), ou "" = a do tema.
func get_home_neon_color() -> String:
	return str(_config.get_value("home", "neon_color", "")).strip_edges()


func set_home_neon_color(html: String) -> void:
	_set_option("home", "neon_color", html.strip_edges())


## O avatar (seção [avatar], Fase 13.6), no formato do AvatarSpec.to_dict():
##   {"version": 2, "body": "human", "colors": {"skin": "#c68e64", ...},
##    "finish": 0, "walk": 0, "parts": "0a1b"}
## Só o autoload Avatars usa esta função e a de baixo. O AppConfig não sabe quais são as cores:
## "colors" traz cada linha escrita da seção que não seja uma das outras chaves (vazia = a cor
## padrão, e fica de fora). As peças moram em hexadecimal. Quem confere é o AvatarSpec.from_dict.
func get_avatar() -> Dictionary:
	var colors := {}
	if _config.has_section("avatar"):
		for key in _config.get_section_keys("avatar"):
			var color := str(_config.get_value("avatar", key, "")).strip_edges()
			if not key in AVATAR_KEYS and not color.is_empty():
				colors[key] = color
	var body := str(_config.get_value("avatar", "body", "human")).strip_edges().to_lower()
	return {"version": 2, "body": body, "colors": colors, "finish": _config.get_value("avatar", "finish", 0),
			"walk": _config.get_value("avatar", "walk", 0), "parts": _config.get_value("avatar", "parts", "")}


## Grava o avatar inteiro (o formato do AvatarSpec.to_dict), uma linha por cor, e avisa
## uma vez só: settings_changed("avatar", "colors"). A cor que não veio volta à padrão.
func set_avatar(data: Dictionary) -> void:
	var parts: Variant = data.get("parts", "")
	var rows := {
		"body": str(data.get("body", "human")).strip_edges().to_lower(),
		"finish": int(data.get("finish", 0)),
		"walk": int(data.get("walk", 0)),
		"parts": parts.hex_encode() if parts is PackedByteArray else str(parts),
	}
	if _config.has_section("avatar"):
		for key in _config.get_section_keys("avatar"):
			if not rows.has(key):
				rows[key] = ""
	var colors: Dictionary = data.get("colors", {})
	for key: String in colors:
		rows[key] = str(colors[key]).strip_edges()
	for key: String in rows.keys():
		if var_to_str(_config.get_value("avatar", key, "")) == var_to_str(rows[key]):
			rows.erase(key)  # só as linhas que mudaram
	_set_options("avatar", rows)
	settings_changed.emit("avatar", "colors")


## Ids dos apps que o usuário escondeu da estante de apps (seção [apps]).
func get_hidden_apps() -> Array[String]:
	return _read_id_list("ocultos")


## Ids dos últimos apps abertos pelo hub, o mais recente primeiro.
func get_recent_apps() -> Array[String]:
	return _read_id_list("ultimos")


func set_recent_apps(ids: Array[String]) -> void:
	_set_option("apps", "ultimos", ",".join(ids), false)


func _read_id_list(key: String) -> Array[String]:
	var result: Array[String] = []
	for item in str(_config.get_value("apps", key, "")).split(",", false):
		var clean := item.strip_edges()
		if clean != "" and not clean in result:
			result.append(clean)
	return result


## A porta do encontro (seção [meeting], Fase 21.3). Fora da faixa ou
## inválida: a padrão.
const DEFAULT_MEETING_PORT: int = 47630
const MEETING_PORT_RANGE: Vector2i = Vector2i(1024, 65535)


func get_meeting_port() -> int:
	return clean_meeting_port(_config.get_value("meeting", "port", DEFAULT_MEETING_PORT))


## A porta lida sem confiar no arquivo: só inteiro (ou texto de inteiro) na faixa.
static func clean_meeting_port(value: Variant) -> int:
	var port := -1
	if typeof(value) == TYPE_INT:
		port = value
	elif typeof(value) == TYPE_STRING and (value as String).strip_edges().is_valid_int():
		port = (value as String).strip_edges().to_int()
	if port < MEETING_PORT_RANGE.x or port > MEETING_PORT_RANGE.y:
		return DEFAULT_MEETING_PORT
	return port


## Monitor onde os jogos abrem no Hyprland ("" = o que estiver em foco).
func get_game_monitor() -> String:
	return str(_config.get_value("window", "game_monitor", "")).strip_edges()


## No Hyprland, o hub força o jogo para a tela cheia? (Padrão: não, o jogo decide.)
func get_game_fullscreen() -> bool:
	return bool(_config.get_value("window", "game_fullscreen", false))


## Chave da Steam Web API ("" = não configurada). É SEGREDO: nunca imprima.
func get_web_api_key() -> String:
	return str(_config.get_value("steam", "web_api_key", "")).strip_edges()


## SteamID64 escrito pelo usuário ("" = descobrir sozinho).
func get_steam_id_override() -> String:
	return str(_config.get_value("steam", "steam_id", "")).strip_edges()


func are_friends_enabled() -> bool:
	return bool(_config.get_value("steam", "friends_enabled", true))


## Foto e nome acima dos amigos? (Fase 25.7.) Padrão: sim, também para quem tem
## um config.cfg de antes da opção existir (sem a linha).
func get_friend_plates() -> bool:
	return bool(_config.get_value("steam", "friend_plates", true))


func set_friend_plates(on: bool) -> void:
	_set_option("steam", "friend_plates", on)


## A linha da seção [steam] com os amigos escondidos (Fase 27.3).
const HIDDEN_FRIENDS_KEY: String = "hidden_friends"
const MAX_HIDDEN_FRIENDS: int = 300


## Os SteamIDs de quem o hub não mostra. O que não for um SteamID é ignorado.
func get_hidden_friends() -> PackedStringArray:
	var result := PackedStringArray()
	var value: Variant = _config.get_value("steam", HIDDEN_FRIENDS_KEY, "")
	if not value is String:
		return result
	for item in (value as String).split(",", false):
		var steam_id := item.strip_edges()
		if SteamClient.is_steam_id(steam_id) and not result.has(steam_id):
			result.append(steam_id)
			if result.size() == MAX_HIDDEN_FRIENDS:
				break
	return result


## Esconde um amigo. Com a lista cheia, o escondido há mais tempo volta a aparecer.
func hide_friend(steam_id: String) -> void:
	var ids := get_hidden_friends()
	if not SteamClient.is_steam_id(steam_id) or ids.has(steam_id):
		return
	ids.append(steam_id)
	_set_option("steam", HIDDEN_FRIENDS_KEY, ",".join(ids.slice(maxi(ids.size() - MAX_HIDDEN_FRIENDS, 0))))


## Volta a mostrar um amigo escondido.
func show_friend(steam_id: String) -> void:
	var ids := get_hidden_friends()
	var index := ids.find(steam_id)
	if index == -1:
		return
	ids.remove_at(index)
	_set_option("steam", HIDDEN_FRIENDS_KEY, ",".join(ids))


## Grava as opções de amigos (pelo menu de pausa). A chave é SEGREDO: vai só
## para o config.cfg deste PC, nunca para a tela nem para o log.
func set_friends_settings(api_key: String, steam_id: String, enabled: bool) -> void:
	_set_option("steam", "web_api_key", api_key.strip_edges(), false)
	_set_option("steam", "steam_id", steam_id.strip_edges(), false)
	_set_option("steam", "friends_enabled", enabled)


## App IDs que o usuário escondeu da cidade.
func get_excluded_app_ids() -> Array[int]:
	var result: Array[int] = []
	var value: Variant = _config.get_value("library", "excluded_app_ids", [])
	if value is Array:
		for item: Variant in value:
			result.append(int(item))
	return result


## Bairro forçado pelo usuário para esse jogo ("" = nenhum).
func get_category_override(app_id: int) -> String:
	var overrides: Variant = _config.get_value("categories", "overrides", {})
	if not overrides is Dictionary:
		return ""
	# Aceita tanto  413150: "rpg"  quanto  "413150": "rpg".
	for key: Variant in overrides:
		if int(key) == app_id:
			return String(overrides[key]).strip_edges().to_lower()
	return ""


## Muda uma opção: na memória, no arquivo (só a linha dela) e avisa.
func _set_option(section: String, key: String, value: Variant, notify: bool = true) -> void:
	_set_options(section, {key: value})
	if notify:
		settings_changed.emit(section, key)


## Muda várias opções de uma seção (chave → valor), com UMA gravação do arquivo. Quem chama avisa.
func _set_options(section: String, values: Dictionary) -> void:
	for key: String in values:
		_config.set_value(section, key, values[key])
	if _read_only or values.is_empty():
		return
	var text := FileAccess.get_file_as_string(CONFIG_PATH)
	if FileAccess.get_open_error() != OK:
		# Gravar agora apagaria o resto do arquivo.
		push_warning("Não consegui ler %s: a mudança só vale até fechar o hub." % CONFIG_PATH)
		return
	for key: String in values:
		text = "\n".join(_with_option(text.split("\n"), section, key, values[key]))
	_save_text(text)


## Troca SÓ a linha "chave=valor" da opção, dentro da seção certa.
## Se a opção não existir, ela entra logo abaixo do nome da seção; se a seção
## não existir, ela entra no fim. Os comentários ficam como estão.
func _with_option(lines: PackedStringArray, section: String, key: String, value: Variant) -> PackedStringArray:
	var line_text := "%s=%s" % [key, var_to_str(value)]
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
			return lines
	if section_line == -1:
		lines.append_array(["", "[%s]" % section, "", line_text])
	else:
		lines.insert(section_line + 1, line_text)
	return lines


func _save_text(text: String) -> void:
	var file := FileAccess.open(CONFIG_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("Não consegui gravar %s." % CONFIG_PATH)
		return
	file.store_string(text)
	file.close()


func _write_default_file() -> void:
	var file := FileAccess.open(CONFIG_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("Não consegui criar %s." % CONFIG_PATH)
		return
	file.store_string(DEFAULT_CONFIG_TEXT + AVATAR_SECTION_TEXT.replace("body=\"human\"", FIRST_AVATAR_LINE))
	file.close()


## Acrescenta texto no FIM do arquivo, sem mexer no que já está lá.
func _append_to_file(text: String) -> void:
	var file := FileAccess.open(CONFIG_PATH, FileAccess.READ_WRITE)
	if file == null:
		push_warning("Não consegui atualizar %s." % CONFIG_PATH)
		return
	file.seek_end()
	file.store_string(text)
	file.close()
