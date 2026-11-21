class_name Hud
extends CanvasLayer
## HUD mínimo e discreto, montado por código:
## - mira no centro da tela: um ponto, que vira um anel de 12 px na cor do
##   bairro quando olhamos para um jogo;
## - CARTÃO na parte de baixo com o que o jogador está olhando: a categoria
##   ("CARTAS E TABULEIRO", na cor néon), o nome em destaque, os detalhes
##   ("23 h jogadas · jogado ontem") e os amigos jogando ("● Ana jogando agora").
##   Um clique suave toca quando o alvo muda;
## - AVISOS no topo (Toast): título + frase de ação, com uma barrinha de cor
##   (amarela = info, vermelha = erro, verde = sessão). Até 3 empilhados; um
##   quarto aviso tira o mais antigo. Somem sozinhos;
## - MICROFONE ABERTO (Fase 21.8): no canto de baixo, à esquerda, enquanto o
##   microfone do encontro está aberto ("●  Microfone aberto  [T] fecha"). Fechado,
##   não aparece nada;
## - TÍTULO DO BAIRRO numa faixa própria, abaixo do espaço de 2 avisos; se a
##   pilha passar disso, o título cede a vez: os dois nunca se cruzam (Fase 16.2).
## Cores, fontes e caixas vêm do tema do hub (HubTheme).
##
## Os sistemas mandam avisos como um texto só; a PRIMEIRA LINHA vira o título
## e o resto vira a frase ("Balatro não abriu\nAbra a Steam e entre de novo.").

const LOOK_CARD_BOTTOM: float = -48.0  # distância do cartão ao pé da tela
const LOOK_CARD_SLIDE: float = 8.0  # quanto ele sobe ao aparecer (px)
const RING_SIZE: float = 12.0
const MAX_TOASTS: int = 3
## O aviso de volta do jogo fica pelo menos isto (s) antes de sumir ao andar.
const SESSION_MIN_SECONDS: float = 1.5
const TOASTS_TOP: float = 12.0
## O aviso do microfone aberto: distância dos cantos de baixo e da esquerda (px).
const MIC_BADGE_MARGIN: float = 16.0
## Minimapa no canto superior direito.
const MINIMAP_SIZE: Vector2 = Vector2(168.0, 168.0)
const TOASTS_GAP: int = 8
## O título do bairro fica abaixo do espaço de tantos avisos. Com 3 (a pilha
## cheia) ele cairia em cima da mira; com 2, um 3º aviso faz o título ceder a vez.
const TITLE_BAND_TOASTS: int = 2
## Espaço entre a pilha de avisos e o título do bairro (px).
const TITLE_GAP: float = 8.0
## PC FRACO (Fase 18.3): depois de tantos segundos andando pela cidade na
## qualidade Alta, se a média ficou abaixo de QUALITY_MIN_FPS, um aviso (uma
## vez só na vida do config.cfg) sugere a Leve. Nada muda sozinho.
const QUALITY_CHECK_SECONDS: float = 20.0
const QUALITY_MIN_FPS: float = 30.0
## Um quadro mais longo que isto (s) é uma pausa (a janela parou, uma viagem
## carregando), não o PC sendo lento: fica de fora da média.
const QUALITY_MAX_FRAME: float = 0.5

## Sons (Kenney, CC0).
const MESSAGE_SOUND: AudioStream = preload("res://assets/kenney/interface-sounds/glass_001.ogg")
const ERROR_SOUND: AudioStream = preload("res://assets/kenney/interface-sounds/error_004.ogg")
const WELCOME_BACK_SOUND: AudioStream = preload("res://assets/kenney/interface-sounds/confirmation_002.ogg")
const LOOK_CLICK_SOUND: AudioStream = preload("res://assets/kenney/interface-sounds/click_002.ogg")

var _crosshair_dot: Control
var _crosshair_ring: Ring
var _look_card: PanelContainer
## O cartão deve estar na tela (a animação de fade pode estar a meio caminho).
var _look_shown: bool = false
var _look_tween: Tween
var _look_label: Label
var _look_title: Label
var _look_detail: Label
var _look_friends: Label
var _look_action: Label
## A dica como veio do alvo, com os marcadores ({interact}), para refazer o
## texto quando o jogador troca de aparelho.
var _look_action_raw: String = ''
## Dentro de casa (o jogador avisa): sem bússola e sem minimapa.
var _indoors: bool = false
var _toasts: VBoxContainer
var _compass: Compass
var _minimap: MapView
## Avisos que chegaram com o HUD escondido (ou com o cartão de controles na
## tela): [título, frase, tipo, segundos, rótulo, som].
var _waiting_messages: Array[Array] = []
## O cartão de controles da primeira vez (null = fechado).
var _controls_hint: ControlsHint
var _district_title: DistrictTitle
## "●  Microfone aberto" (só aparece com o microfone do encontro aberto).
var _mic_badge: PanelContainer
var _sound: AudioStreamPlayer
var _click: AudioStreamPlayer
## A medida do PC fraco (start_quality_check): segundos e quadros contados na
## cidade. Menor que zero = não está medindo.
var _quality_seconds: float = -1.0
var _quality_frames: int = 0

## Avisos que só aparecem uma vez enquanto o hub estiver aberto (ex.: amigos).
## "static": vale para todos os HUDs, mesmo se o mundo for recriado.
static var _shown_once: Dictionary[String, bool] = {}


func _ready() -> void:
	_build_crosshair()
	_build_look_card()
	_build_toasts()
	_build_compass()
	_district_title = DistrictTitle.new()
	_district_title.name = "DistrictTitle"
	add_child(_district_title)
	_apply_map_visibility()  # já com o título: ele ganha a faixa dele
	_build_mic_badge()
	visibility_changed.connect(_show_waiting_messages)
	InputDevice.device_changed.connect(func(_gamepad: bool) -> void:
		_set_line(_look_action, InputDevice.fill(_look_action_raw)))

	_sound = AudioStreamPlayer.new()
	_sound.bus = &"Efeitos"
	_sound.volume_db = -10.0
	add_child(_sound)
	# Player separado: o clique de "olhar" não corta os outros sons.
	_click = AudioStreamPlayer.new()
	_click.stream = LOOK_CLICK_SOUND
	_click.bus = &"Efeitos"
	_click.volume_db = -20.0
	add_child(_click)

	# O HUD escuta os sistemas para avisar quando algo dá errado.
	GameLauncher.session_ended.connect(_on_session_ended)
	AppLauncher.app_session_ended.connect(_on_app_session_ended)
	HubWindow.woke_up.connect(_play_sound.bind(WELCOME_BACK_SOUND))
	# O microfone do encontro (Fase 21.8): o aviso enquanto ele está aberto.
	Voice.mic_changed.connect(_show_mic_badge)
	Voice.problem.connect(show_report.bind(Toast.Kind.ERROR, -1.0))
	_show_mic_badge(Voice.is_mic_open())
	# Avisos de amigos: cada um aparece uma vez só por execução do hub.
	FriendsService.problem.connect(show_report_once)
	if not FriendsService.get_problem().is_empty():
		show_report_once(FriendsService.get_problem())  # aviso de antes do HUD existir

	if Engine.is_embedded_in_editor():
		show_message("O hub está rodando dentro do editor",
				"Ele não vai minimizar. Desative \"Embed Game on Next Play\" na aba Game.",
				Toast.Kind.INFO, 12.0)


## Mostra (ou esconde, com {}) o que o jogador está olhando. Chaves (todas
## opcionais menos "title"): label, label_color, title, detail, friends, accent.
func set_look_info(info: Dictionary) -> void:
	var title: String = info.get("title", "")
	if not title.is_empty() and title != _look_title.text:
		_click.play()  # o alvo mudou
	_look_title.text = title
	_set_line(_look_label, str(info.get("label", "")))
	# A cor do rótulo (o neon do bairro) é dado; sem ela, vale a do tema.
	if info.has("label_color"):
		HubTheme.tint(_look_label, info["label_color"])
	else:
		HubTheme.untint(_look_label)
	_set_line(_look_detail, str(info.get("detail", "")))
	var friends := str(info.get("friends", ""))
	_set_line(_look_friends, "●  " + friends if not friends.is_empty() else "")
	# Dica de interação ("Segure {interact} para jogar"), só nos alvos que
	# respondem ao E. O marcador vira a tecla do aparelho de agora.
	_look_action_raw = str(info.get("action", ""))
	_set_line(_look_action, InputDevice.fill(_look_action_raw))
	_show_look_card(not title.is_empty())

	# Mira: anel na cor do alvo (se ele tiver uma), senão o pontinho.
	var has_accent := info.has("accent") and not title.is_empty()
	_crosshair_ring.visible = has_accent
	_crosshair_dot.visible = not has_accent
	if has_accent:
		_crosshair_ring.color = info["accent"]
		_crosshair_ring.queue_redraw()


## Versão só com texto: "Balatro — 23 h jogadas · jogado ontem" vira título +
## detalhes.
func set_look_text(text: String) -> void:
	var parts := text.split(" — ", true, 1)
	set_look_info({} if text.is_empty() else
			{"title": parts[0], "detail": parts[1] if parts.size() > 1 else ""})


## As linhas extras do cartão (rótulo do bairro e amigos) sobre o que se olha.
func get_look_action() -> String:
	return _look_action.text


func get_look_extras() -> PackedStringArray:
	return PackedStringArray([_look_label.text, _look_friends.text])


func is_crosshair_ring() -> bool:
	return _crosshair_ring.visible


## O cartão do que se olha aparece com fade (0,12 s) subindo 8 px e some com
## fade (0,08 s). Pedir o mesmo estado de novo (trocar de alvo) não repete.
func _show_look_card(on: bool) -> void:
	if on == _look_shown:
		return
	_look_shown = on
	if _look_tween != null and _look_tween.is_valid():
		_look_tween.kill()
	_look_tween = create_tween().set_parallel()
	if on:
		_look_card.visible = true
		_look_card.modulate.a = 0.0
		_look_card.offset_bottom = LOOK_CARD_BOTTOM + LOOK_CARD_SLIDE
		_look_tween.tween_property(_look_card, "modulate:a", 1.0, 0.12) \
				.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_look_tween.tween_property(_look_card, "offset_bottom", LOOK_CARD_BOTTOM, 0.12) \
				.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		_look_tween.tween_property(_look_card, "modulate:a", 0.0, 0.08) \
				.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_look_tween.finished.connect(func() -> void: _look_card.visible = false)


## O cartão está (ou está chegando) na tela.
func is_look_card_shown() -> bool:
	return _look_shown


func _set_line(label: Label, text: String) -> void:
	label.text = text
	label.visible = not text.is_empty()


## O texto completo do que está sendo olhado (o mesmo que set_look_text recebeu).
func get_look_text() -> String:
	if not _look_shown:
		return ""
	return _look_title.text if _look_detail.text.is_empty() else "%s — %s" % [_look_title.text, _look_detail.text]


## Mostra um aviso no topo: "title" (o que houve) e "text" (o que fazer).
## "seconds" < 0 usa o tempo do tipo (info 6 s, erro 10 s, sessão 5 s).
## "overline" é um rótulo pequeno opcional acima do título.
## "sound" troca o som do aviso (null = o do tipo); "sound_bus" é o canal dele
## (&"Música" para um jingle).
## Um aviso igual a outro que já está na tela é ignorado.
func show_message(title: String, text: String = "", kind: Toast.Kind = Toast.Kind.INFO,
		seconds: float = -1.0, overline: String = "", sound: AudioStream = null,
		sound_bus: StringName = &"Efeitos") -> void:
	if title.is_empty():
		return
	# HUD escondido (abertura) ou cartão de controles na tela: o aviso espera,
	# senão o tempo dele passaria sem ninguém ver (ou ele seria a primeira
	# coisa na tela antes de "como jogar").
	if not visible or _controls_hint != null:
		for waiting in _waiting_messages:
			if waiting[0] == title and waiting[1] == text:
				return
		_waiting_messages.append([title, text, kind, seconds, overline, sound, sound_bus])
		return
	var showing := _visible_toasts()
	for toast in showing:
		if toast.title == title and toast.text == text:
			return
	# Cabem 3: o mais antigo sai para dar lugar ao novo.
	for i in showing.size() - MAX_TOASTS + 1:
		showing[i].close()

	_toasts.add_child(Toast.create(title, text, kind, seconds, overline))
	if sound != null:
		_play_sound(sound, sound_bus)
		return
	match kind:
		Toast.Kind.ERROR:
			_play_sound(ERROR_SOUND)
		Toast.Kind.INFO:
			if not _sound.playing:  # não atropela a vinheta nem o som de erro
				_play_sound(MESSAGE_SOUND)


## O HUD apareceu (ou o cartão de controles saiu): mostra os avisos que
## estavam esperando.
func _show_waiting_messages() -> void:
	if not visible or _controls_hint != null:
		return
	var waiting := _waiting_messages.duplicate()
	_waiting_messages.clear()
	for message in waiting:
		show_message(message[0], message[1], message[2], message[3], message[4], message[5], message[6])


## PRIMEIRA VEZ: o cartão "como jogar" no pé da tela (ControlsHint). Enquanto
## ele está aberto, os avisos esperam na fila; quando ele some, eles aparecem.
func show_controls_hint() -> void:
	if _controls_hint != null:
		return
	_controls_hint = ControlsHint.new()
	_controls_hint.name = "ControlsHint"
	_controls_hint.closed.connect(func() -> void:
		_controls_hint = null
		_show_waiting_messages())
	add_child(_controls_hint)


func is_controls_hint_open() -> bool:
	return _controls_hint != null


## O cartão de controles (null = fechado), para os testes.
func get_controls_hint() -> ControlsHint:
	return _controls_hint


## Aviso num texto só: a primeira linha vira o título, o resto vira a frase.
func show_report(message: String, kind: Toast.Kind = Toast.Kind.INFO, seconds: float = -1.0) -> void:
	var parts := message.strip_edges().split("\n", true, 1)
	show_message(parts[0], parts[1] if parts.size() > 1 else "", kind, seconds)


## Como show_report, mas o mesmo aviso só aparece uma vez por execução do hub.
func show_report_once(message: String, kind: Toast.Kind = Toast.Kind.INFO) -> void:
	if message.is_empty() or _shown_once.has(message):
		return
	_shown_once[message] = true
	show_report(message, kind)


## Os avisos na tela, do mais antigo para o mais novo ("título — frase").
func get_messages() -> PackedStringArray:
	var result := PackedStringArray()
	for toast in _visible_toasts():
		result.append(toast.title if toast.text.is_empty() else "%s — %s" % [toast.title, toast.text])
	return result


## O aviso do microfone aberto está na tela?
func is_mic_badge_shown() -> bool:
	return _mic_badge.visible


## Tira todos os avisos da tela na hora (usado nos prints de teste).
func clear_messages() -> void:
	for toast in _toasts.get_children():
		_toasts.remove_child(toast)
		toast.queue_free()


func _visible_toasts() -> Array[Toast]:
	var result: Array[Toast] = []
	for child in _toasts.get_children():
		var toast := child as Toast
		if toast != null and not toast.is_closing():
			result.append(toast)
	return result


func _on_session_ended(app_id: int, _source: Node, success: bool, message: String) -> void:
	if not success and not message.is_empty():
		show_report(message, Toast.Kind.ERROR)
	elif success and not HubWindow.is_sleeping:
		# Voltou de um jogo (na troca direta de jogo o hub continua dormindo).
		_show_session_summary(app_id)


## Um app que não abriu (ou cuja espera foi cancelada) vira aviso; o app que
## fechou normalmente não precisa de aviso.
func _on_app_session_ended(_app_id: String, _source: Node, success: bool, message: String) -> void:
	if not success and not message.is_empty():
		show_report(message, Toast.Kind.ERROR)


## Aviso verde da volta: "BEM-VINDO DE VOLTA · 1 h 12 min de Balatro ·
## 24 h no total · Bruno ainda está jogando".
func _show_session_summary(app_id: int) -> void:
	var session := GameLauncher.get_last_session()
	if int(session.get("app_id", 0)) != app_id or float(session.get("seconds", 0.0)) <= 0.0:
		return
	var minutes := maxi(1, roundi(float(session["seconds"]) / 60.0))
	var title := "%s de %s" % [format_duration(minutes), SteamLibrary.get_game_name(app_id)]
	# A Steam às vezes demora para gravar o total novo: no mínimo, o de antes
	# mais esta sessão.
	var total := maxi(SteamLibrary.get_playtime_minutes(app_id), int(session.get("playtime_before", 0)) + minutes)
	var parts := PackedStringArray(["%s no total" % format_duration(total, true)])
	var friends := FriendsService.get_friends_playing(app_id)
	if not friends.is_empty():
		parts.append(SteamFriend.join_names(friends)
				+ (" ainda estão jogando" if friends.size() > 1 else " ainda está jogando"))
	show_message(title, " · ".join(parts), Toast.Kind.SESSION, -1.0, "BEM-VINDO DE VOLTA")


## "12 min", "1 h 12 min", "2 h" (only_hours: "24 h" a partir de 1 hora).
static func format_duration(minutes: int, only_hours: bool = false) -> String:
	if minutes < 60:
		return "%d min" % minutes
	var hours := floori(minutes / 60.0)
	var rest := minutes - hours * 60
	if only_hours or rest == 0:
		return "%d h" % hours
	return "%d h %d min" % [hours, rest]


## PC FRACO: começa a medir o FPS dos primeiros QUALITY_CHECK_SECONDS na
## cidade (só conta com o HUD na tela, fora de casa, sem jogo abrindo ou
## rodando e com a janela em foco). Não mede se já avisou ou se a qualidade
## não é a Alta (na Média ou na Leve, a pessoa já escolheu).
func start_quality_check() -> void:
	if AppConfig.get_seen_quality_hint() or AppConfig.get_quality() != "alta":
		return
	_quality_seconds = 0.0
	_quality_frames = 0


## Ainda medindo o FPS (para os testes)?
func is_checking_quality() -> bool:
	return _quality_seconds >= 0.0


## Vale sugerir a qualidade Leve? Só na Alta, uma vez, com a média abaixo do mínimo.
static func should_suggest_light(average_fps: float, quality: String, seen: bool) -> bool:
	return not seen and quality == "alta" and average_fps < QUALITY_MIN_FPS


func _process(delta: float) -> void:
	if _quality_seconds < 0.0:
		return
	if not visible or _indoors or delta > QUALITY_MAX_FRAME or GameLauncher.is_busy() \
			or not DisplayServer.window_is_focused():
		return
	_quality_seconds += delta
	_quality_frames += 1
	if _quality_seconds >= QUALITY_CHECK_SECONDS:
		_finish_quality_check(_quality_frames / _quality_seconds)


## Acabou a medida: avisa (e grava que avisou) se o PC ficou abaixo do mínimo.
func _finish_quality_check(average_fps: float) -> void:
	_quality_seconds = -1.0
	if not should_suggest_light(average_fps, AppConfig.get_quality(), AppConfig.get_seen_quality_hint()):
		return
	AppConfig.set_seen_quality_hint(true)
	show_message("O hub está pesado neste PC",
			"Média de %d FPS. Em Esc › Som e vídeo, experimente a Qualidade Leve." % floori(average_fps),
			Toast.Kind.INFO, 12.0)


## O jogador começou a andar: o aviso de volta do jogo já cumpriu o papel e
## sai (se já ficou pelo menos um pouco na tela).
func on_player_moved() -> void:
	for toast in _visible_toasts():
		if toast.kind == Toast.Kind.SESSION and toast.get_age() > SESSION_MIN_SECONDS:
			toast.close()


func _play_sound(stream: AudioStream, bus: StringName = &"Efeitos") -> void:
	_sound.bus = bus
	_sound.stream = stream
	_sound.play()


# --- Montagem ----------------------------------------------------------------

func _build_crosshair() -> void:
	# Um pontinho branco com borda escura, bem no centro.
	var border := ColorRect.new()
	border.color = Color(0.0, 0.0, 0.0, 0.55)
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	border.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	border.offset_left = -2.5
	border.offset_top = -2.5
	border.offset_right = 2.5
	border.offset_bottom = 2.5
	add_child(border)
	_crosshair_dot = border

	var dot := ColorRect.new()
	dot.color = Color(1.0, 1.0, 1.0, 0.9)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.position = Vector2(1.0, 1.0)
	dot.size = Vector2(3.0, 3.0)
	border.add_child(dot)

	# O anel (aparece no lugar do ponto quando olhamos para um jogo).
	_crosshair_ring = Ring.new()
	_crosshair_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair_ring.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_crosshair_ring.offset_left = -RING_SIZE / 2.0
	_crosshair_ring.offset_top = -RING_SIZE / 2.0
	_crosshair_ring.offset_right = RING_SIZE / 2.0
	_crosshair_ring.offset_bottom = RING_SIZE / 2.0
	_crosshair_ring.visible = false
	add_child(_crosshair_ring)


## Cartão de baixo: categoria, nome, detalhes e amigos, num painel escuro.
func _build_look_card() -> void:
	_look_card = PanelContainer.new()
	_look_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_look_card.theme = HubTheme.get_theme()
	_look_card.theme_type_variation = &"HubCard"
	_look_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_look_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_look_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_look_card.offset_bottom = LOOK_CARD_BOTTOM
	_look_card.visible = false
	add_child(_look_card)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_look_card.add_child(column)

	# Rótulo da categoria (letras espaçadas), nome, detalhes, amigos e dica.
	_look_label = _make_label(&"HubSection")
	column.add_child(_look_label)
	_look_title = _make_label(&"HubHeading")
	column.add_child(_look_title)
	_look_detail = _make_label(&"HubBodyLight")
	column.add_child(_look_detail)
	_look_friends = _make_label(&"HubStatusOk")
	column.add_child(_look_friends)
	_look_action = _make_label(&"HubValue")
	column.add_child(_look_action)


## Pilha de avisos no topo, centralizada, 500 px de largura.
func _build_toasts() -> void:
	_toasts = VBoxContainer.new()
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toasts.add_theme_constant_override("separation", TOASTS_GAP)
	_toasts.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toasts.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toasts.offset_left = -Toast.WIDTH / 2.0
	_toasts.offset_right = Toast.WIDTH / 2.0
	_toasts.offset_top = TOASTS_TOP
	add_child(_toasts)


## O aviso do microfone aberto, no canto de baixo à esquerda: uma bolinha e o
## texto em vermelho e a tecla que fecha (troca com o aparelho).
func _build_mic_badge() -> void:
	_mic_badge = PanelContainer.new()
	_mic_badge.name = "MicBadge"
	_mic_badge.theme_type_variation = &"HubPlate"
	_mic_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mic_badge.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_mic_badge.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_mic_badge.offset_left = MIC_BADGE_MARGIN
	_mic_badge.offset_bottom = -MIC_BADGE_MARGIN
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(HubTheme.label("●  Microfone aberto", &"HubAlert"))
	row.add_child(KeyHint.create("mic"))
	var close_word := HubTheme.label("fecha", &"HubCaption")
	close_word.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(close_word)
	_mic_badge.add_child(row)
	_mic_badge.visible = false
	add_child(_mic_badge)


func _show_mic_badge(open: bool) -> void:
	_mic_badge.visible = open


## A bússola no topo; os avisos descem para ficar abaixo dela.
func _build_compass() -> void:
	_compass = Compass.new()
	_compass.name = "Compass"
	add_child(_compass)
	_minimap = MapView.new()
	_minimap.name = "Minimap"
	_minimap.follow_player = true
	_minimap.show_area_name = true
	_minimap.custom_minimum_size = MINIMAP_SIZE
	_minimap.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_minimap.offset_left = -MINIMAP_SIZE.x - 12.0
	_minimap.offset_right = -12.0
	_minimap.offset_top = 12.0
	_minimap.offset_bottom = 12.0 + MINIMAP_SIZE.y
	add_child(_minimap)
	AppConfig.settings_changed.connect(func(section: String, key: String) -> void:
		if section == "video" and key == "show_map":
			_apply_map_visibility())


## Em casa a bússola e o minimapa somem (eles falam do mundo lá fora).
func set_indoors(on: bool) -> void:
	_indoors = on
	_apply_map_visibility()


func _apply_map_visibility() -> void:
	var on := AppConfig.get_show_map() and not _indoors
	_compass.visible = on
	_minimap.visible = on
	_toasts.offset_top = TOASTS_TOP + (Compass.SIZE_PX.y + TOASTS_GAP if on else 0.0)
	# O título fica abaixo do espaço de TITLE_BAND_TOASTS avisos. Se a pilha
	# passar disso (um aviso a mais, ou avisos longos), ele cede a vez (some ou
	# nem aparece) em vez de cruzar.
	_district_title.set_band(get_title_band_top(), func() -> bool:
		return get_toasts_bottom() + TITLE_GAP > get_title_band_top() + 0.5)


## Onde começa a faixa do título do bairro (px, do alto da tela): abaixo do
## espaço de TITLE_BAND_TOASTS avisos comuns (título + uma linha), mais TITLE_GAP.
func get_title_band_top() -> float:
	return _toasts.offset_top + TITLE_BAND_TOASTS * Toast.nominal_height() \
			+ (TITLE_BAND_TOASTS - 1) * TOASTS_GAP + TITLE_GAP


## Até onde a pilha de avisos chega agora (px, do alto da tela). Usa o tamanho
## já arrumado da pilha: no quadro em que um aviso entra, o tamanho mínimo dele
## ainda é provisório (o texto não quebrou as linhas) e dá centenas de px.
func get_toasts_bottom() -> float:
	if _visible_toasts().is_empty():
		return _toasts.offset_top
	return _toasts.offset_top + _toasts.size.y


func get_minimap() -> MapView:
	return _minimap


func get_district_title() -> DistrictTitle:
	return _district_title


func get_compass() -> Compass:
	return _compass


func _make_label(variation: StringName) -> Label:
	var label := HubTheme.label("", variation)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## Anel da mira: um círculo vazado com contorno escuro (aparece em qualquer fundo).
class Ring:
	extends Control

	var color: Color = Color.WHITE

	func _draw() -> void:
		var center := size / 2.0
		var radius := minf(size.x, size.y) / 2.0 - 1.0
		draw_arc(center, radius, 0.0, TAU, 32, Color(0.0, 0.0, 0.0, 0.5), 3.5, true)
		draw_arc(center, radius, 0.0, TAU, 32, color, 2.0, true)
