class_name DayNight
extends Node
## Dia e noite seguindo o RELÓGIO do PC.
##
## A opção "Hora" do menu diz que hora a cidade mostra:
##   - "relogio": a hora do PC;
##   - "ciclo" (Fase 24.17): o dia inteiro passa em CYCLE_MINUTES minutos, a
##     partir da hora que está na tela (ou da hora do PC, ao abrir o hub);
##   - "dia", "tarde" e "noite": a cidade fica parada numa hora.
## Trocar de modo passa as horas para a frente, em poucos segundos, como o F8.
##
## A cada segundo, olha a hora e ajusta o sol (posição, cor e força), o céu
## (mistura de três fotos HDRI: dia, pôr do sol e noite, veja sky_blend.gdshader),
## a neblina e a luz ambiente. Quando escurece, avisa pelo sinal night_changed
## (0 = dia, 1 = noite), e a cidade acende os postes, as janelas etc.
##
## O dia é uma lista de MOMENTOS (Fase 19.4; profiles/day_cycle.tres, veja
## DayCycleSpec): madrugada (5h30), nascer do sol (6h30, rosado, com o brilho
## no leste), manhã (8h30, luz fria e limpa), meio-dia (11h às 14h30, o dia da
## Fase 17.6), tarde (16h15, luz dourada), pôr do sol (18h), anoitecer (18h30),
## hora azul (19h) e noite (19h45). Este relógio só mistura o momento de antes
## com o de depois.
##
## O "quanto é noite" (night_amount) NÃO vem dos momentos e não mudou: os
## postes acendem às 18h, como antes. As janelas e as vitrines dos prédios têm
## uma curva só delas (windows_amount, Fase 24.16): começam às 16h45 e estão
## todas acesas às 18h30.
##
## F8 adianta o relógio da cidade em 3 horas (para testar sem esperar).
##
## O tempo (nublado, chuva) fecha o céu por cima do momento: veja
## set_weather_overlay (quem chama é o WeatherDirector, Fase 19.6).
##
## Com o céu "sky3d" (opção Céu do menu), o sol, a lua, as estrelas e o céu
## são do addon Sky3D: este relógio repassa a hora a ele, a força e a cor do
## sol do momento, e continua cuidando da neblina, da exposição e do aviso
## night_changed.
##
## A luz de cinema (Fase 22, só na Alta e na Média): o glow se alarga com a
## noite (glow_spread) e a exposição automática mira o brilho do momento
## (auto_exposure_scale, nos camera_attributes que a cidade põe nos dois céus).

## Quanto está de noite: 0.0 = dia claro, 1.0 = noite fechada.
signal night_changed(night: float)
## Quanto das janelas e das vitrines dos prédios está aceso (0 a 1; veja
## windows_amount).
signal windows_changed(amount: float)
## O relógio da cidade foi adiantado com F8 (hora nova, de 0 a 24).
signal clock_advanced(hour: float)
## Entrou um momento novo do dia (o id do day_cycle.tres, ex.: "tarde"). Não
## sai na primeira hora aplicada, só nas trocas (revisão da 19.4: a janela da
## casa refaz o retrato da cidade).
signal moment_changed(id: String)
## Uma hora acabou de ser aplicada (a cada segundo, no F8, na troca de céu): o
## sol e a lua já estão no lugar novo. A cidade avisa a casa por onde o sol
## entra pela janela (Fase 23.5).
signal hour_applied

## De quanto em quanto tempo a luz toda é refeita (o céu, a névoa, a luz
## ambiente e os avisos aos grupos). No Ciclo a hora anda 24 vezes mais depressa:
## o passo é menor, e o sol, que mexe a sombra, anda a cada quadro (_process).
const UPDATE_INTERVAL: float = 1.0
const CYCLE_UPDATE_INTERVAL: float = 0.25
## Quantos minutos de verdade dura o dia inteiro no Ciclo.
const CYCLE_MINUTES: float = 60.0
const HOURS_PER_F8: float = 3.0
## As janelas dos prédios começam a acender a esta hora (Fase 24.16) e estão
## todas acesas nesta outra.
const WINDOWS_START_HOUR: float = 16.75
const WINDOWS_ALL_ON_HOUR: float = 18.5
## Quanto tempo as 3 horas do F8 levam para passar (Fase 19.4).
const ADVANCE_SECONDS: float = 2.0
## O máximo que uma passagem de horas leva, por mais horas que tenha.
const PASSAGE_MAX_SECONDS: float = 4.0
## Chegar a menos disto (em horas, um minuto) do destino já é ter chegado: sem
## isso, um arredondamento daria uma volta de 24 horas.
const ARRIVED_HOURS: float = 1.0 / 60.0
## Horas usadas quando a opção "Hora" é "dia", "tarde" ou "noite" (menu de pausa).
const FIXED_DAY_HOUR: float = 14.0
const FIXED_AFTERNOON_HOUR: float = 17.5
const FIXED_NIGHT_HOUR: float = 22.0

## No céu de fotos, o sol e a "lua" são a mesma luz (Fase 24.17): o sol apaga e
## se põe até PHOTO_SUNSET_HOUR, e a lua acende dali em diante, já no lugar dela.
## De manhã é o contrário. Antes a luz girava de um lugar ao outro, e a sombra
## varria a rua. Quando uma troca pela outra, a força é zero.
const PHOTO_SUNRISE_HOUR: float = 6.1
const PHOTO_SUNSET_HOUR: float = 18.5
## Em quantas horas o sol apaga (ou acende), e em quantas a lua faz o mesmo.
const PHOTO_SUN_FADE_HOURS: float = 0.65
const PHOTO_MOON_FADE_HOURS: float = 0.5
## Quanto do sol o asfalto espelha com ele baixo (1 = tudo, como ao meio-dia):
## às 17h30, a mancha dele nas ruas que olham para o oeste estourava.
const PHOTO_LOW_SUN_SPECULAR: float = 0.2

## O luar (Fase 17.5): uma luz fraca e fria, do alto, sem sombra, que só existe
## à noite. No Sky3D a lua segue o céu de verdade (fase e hora em que nasce), e
## em muitas noites ela está abaixo do horizonte: sem o luar, a neve e o chão
## ficariam pretos. Quando a lua do Sky3D está no céu, o luar diminui o tanto
## que ela já ilumina (a soma fica parecida). No céu de fotos, a "lua" é o
## próprio sol da cena (a cor e a força da noite no ciclo), e o luar não é usado.
## Quanto dele acende em cada hora é o "moonlight" do momento (0 a 1).
const MOONLIGHT_COLOR: Color = Color(0.62, 0.72, 0.95)
const MOONLIGHT_ENERGY: float = 0.4
## De onde vem o luar: a mesma lua do céu de fotos (50° de altura).
const MOONLIGHT_ELEVATION_DEG: float = 50.0
const MOONLIGHT_YAW_DEG: float = 30.0
## O céu fechado (set_weather_overlay = 1): o que sobra da força do sol, da sombra e
## do brilho do céu; quanto a névoa engrossa e puxa para o cinza; quanto a cor
## perde de saturação.
const OVERCAST_SUN: float = 0.3
const OVERCAST_SHADOW: float = 0.35
const OVERCAST_SKY: float = 0.5
## Quanto a foto do céu perde a cor no céu fechado (0 a 1; sky_blend.gdshader).
const OVERCAST_SKY_GREY: float = 0.9
const OVERCAST_FOG: float = 2.6
const OVERCAST_FOG_GREY: Color = Color(0.56, 0.59, 0.63)
const OVERCAST_FOG_GREY_AMOUNT: float = 0.6
const OVERCAST_SATURATION: float = 0.78
## O Sky3D pinta as nuvens com a cor do sol no horizonte, e a deixava laranja
## mesmo com o sol já posto (em dezembro, até as 20h). Aqui ela passa do laranja
## do addon para o azul da hora azul (24.17) enquanto o sol desce abaixo do
## horizonte: a passagem acaba quando o seno da altura dele chega a menos isto
## (uns 7 graus).
const SKY3D_SUNSET_LIGHT: Color = Color(0.98, 0.523, 0.294)
const SKY3D_DUSK_LIGHT: Color = Color(0.34, 0.44, 0.72)
const SKY3D_DUSK_DEPTH: float = 0.12
## Quanto da névoa cobre o céu fechado (0 a 1).
const OVERCAST_SKY_FOG: float = 0.85
## No Sky3D, o céu fechado são as nuvens cobrindo quase tudo e o azul do ar
## puxado para o cinza (o reflexo no asfalto molhado vem desse céu).
const OVERCAST_SKY3D_CLOUDS: float = 0.95
const OVERCAST_SKY3D_TINT: Color = Color(0.62, 0.64, 0.67)
## A forma do glow largo (Fase 22.1, "luz de cinema"): como fica o glow quando
## o glow_spread do momento é 1 (a noite). Com 0 fica o glow de sempre, que são
## os padrões da Godot (força 1, nível 4 em 0,1, nível 6 em 0, sem bloom); no
## meio, uma mistura. Só vale na Alta e na Média (GraphicsQuality.cinema_light);
## na Leve o glow fica nos padrões, como antes da fase.
##   força: o halo inteiro mais forte;
##   nível 4 e nível 6 (índices 3 e 5 do set_glow_level): as camadas largas do
##     halo, que espalham a luz dos néons e dos postes;
##   bloom: um pouco de brilho em tudo, não só no que passa do limiar.
const WIDE_GLOW_STRENGTH: float = 1.25
const WIDE_GLOW_LEVEL_4: float = 1.0
const WIDE_GLOW_LEVEL_6: float = 0.8
const WIDE_GLOW_BLOOM: float = 0.05
## O nível 6 nunca chega a 0 exato na luz de cinema: com 0 a Godot pula essa
## camada e o número de passos do glow mudaria ao longo do dia. Com este piso
## (invisível) o trabalho da placa fica o mesmo a qualquer hora.
const WIDE_GLOW_LEVEL_6_FLOOR: float = 0.01
## Os índices do set_glow_level (0 a 6) dos níveis 4 e 6 do Inspector.
const GLOW_LEVEL_4_INDEX: int = 3
const GLOW_LEVEL_6_INDEX: int = 5
## A exposição automática (Fase 22.2, "luz de cinema"): o "olho" da câmera se
## acostuma com a claridade, como o de verdade. Só na Alta e na Média
## (GraphicsQuality.cinema_light); na Leve fica desligada.
##   sensibilidade: até onde o olho abre (cena escura) e fecha (cena clara);
##   velocidade: o quanto ele se acerta por segundo.
## O brilho que ele mira é o auto_exposure_scale do momento do dia.
## Fase 23.5 (a 23.1 mediu): com 50 a 400 e a velocidade 2,0, o olho se
## acertava em menos de 0,25 s e, às 13h, travava no mesmo limite dentro e fora
## de casa (o "olho se acostumando" não aparecia). Com a faixa de 25 a 1600 e a
## velocidade 0,7, a saída de casa de dia começa clara e assenta em ~3 s; à
## noite, começa um pouco escura e clareia.
const AUTO_EXPOSURE_MIN_SENSITIVITY: float = 25.0
const AUTO_EXPOSURE_MAX_SENSITIVITY: float = 1600.0
const AUTO_EXPOSURE_SPEED: float = 0.7
## Sem piscar (veja settle_exposure): por SETTLE_SECONDS a velocidade fica em
## SETTLE_SPEED, e o olho se acerta em poucos quadros, ainda debaixo da
## cortina (a da abertura ou a da volta de um jogo, que some em 0,8 s).
const SETTLE_SPEED: float = 30.0
const SETTLE_SECONDS: float = 0.5

## O momento de agora (a mistura do de antes com o de depois). Antes da
## primeira hora, um meio-dia (os valores padrão do DayMoment).
var _moment: DayMoment = DayMoment.new()
## O céu fechado pelo tempo (0 a 1; Fase 19.6). Veja set_weather_overlay.
var _overcast: float = 0.0
## As nuvens e o tom do Sky3D antes do céu fechado (para voltar a eles).
var _sky3d_base: Dictionary = {}
var _fog_overlay_weight: float = 0.0
var _fog_overlay_scale: float = 1.0
var _fog_overlay_tint: Color = Color.WHITE
var _fog_overlay_tint_amount: float = 0.0
var _fog_overlay_height: float = 0.0
var _fog_overlay_height_density: float = 0.0
var _base_fog_height: float = 0.0
var _base_fog_height_density: float = 0.0
## Um Environment novo, sem nada mudado: de onde vêm os padrões do glow da
## Godot (o glow "de sempre", que a Leve mantém).
static var _glow_defaults: Environment

## Quem este relógio controla (a cidade preenche antes de adicionar à cena).
## Ao substituir o ambiente, mantém a mistura e guarda a altura original dele.
var environment: Environment:
	set(value):
		if environment == value:
			return
		environment = value
		if environment != null:
			_base_fog_height = environment.fog_height
			_base_fog_height_density = environment.fog_height_density
			_apply_fog()
## Os atributos de câmera do mundo (Fase 22.2): a cidade cria e põe no
## WorldEnvironment dos dois céus; este relógio liga o automático segundo a
## qualidade e escreve nele o brilho do momento. Vazio = sem exposição
## automática (um teste pode deixar assim).
var camera_attributes: CameraAttributesPractical
var sky_material: ShaderMaterial
var sun: DirectionalLight3D
## O céu do addon Sky3D, quando é ele o céu (aí sky_material e sun ficam vazios).
var sky3d: Sky3D
## O luar (veja MOONLIGHT_ENERGY): a cidade cria junto com o Sky3D e põe aqui.
## Este relógio só regula a força e a direção.
var moonlight: DirectionalLight3D
## O dia em momentos. Vazio = o do perfil (Profiles.day_cycle()); um teste
## pode pôr outro.
var cycle: DayCycleSpec

## Horas somadas ao relógio do PC com F8. Quem muda de fora (o menu, um teste,
## a captura) interrompe a passagem do F8 que estiver andando.
var hour_offset: float = 0.0:
	set(value):
		hour_offset = value
		if not _advancing:
			_pass_seconds = 0.0
## Onde fica o brilho do sol na foto do pôr do sol (0 a 1, da esquerda para a
## direita da foto panorâmica). O céu gira essa foto para o brilho ficar do lado
## do sol: oeste à tarde, leste de manhã. Quem escolhe a foto informa.
var sunset_glow_u: float = 0.5

var _night: float = -1.0
var _windows: float = -1.0
## O id do momento da última hora aplicada ("" antes da primeira).
var _moment_id: String = ""
## A passagem das horas (veja _pass_hours): o deslocamento sem dar a volta nas
## 24 h, de onde ele saiu e até onde vai; quantos segundos a passagem leva (0 =
## nenhuma andando) e quantos já foram; e se é ela que mexe no hour_offset.
var _advance_value: float = 0.0
var _advance_from: float = 0.0
var _advance_target: float = 0.0
var _pass_seconds: float = 0.0
var _pass_elapsed: float = 0.0
var _advancing: bool = false
## A opção "Hora" que está valendo, e de onde o Ciclo começou: a hora da cidade
## e o relógio do programa (em ms) naquele instante.
var _mode: String = "relogio"
var _cycle_start_hour: float = 0.0
var _cycle_start_ms: int = 0
var _cycle_step: bool = false
var _natural_tick: bool = false
var _timer: Timer
## Sobe a cada settle_exposure: só o último pedido devolve a velocidade normal.
var _settle_generation: int = 0


func _ready() -> void:
	# O menu e o mapa pausam a árvore, e a cidade continua à vista atrás deles:
	# o relógio anda também ali. Com o hub dormindo ele para (veja _tick).
	process_mode = Node.PROCESS_MODE_ALWAYS
	_timer = Timer.new()
	_timer.timeout.connect(_tick)
	add_child(_timer)
	_set_mode(AppConfig.get_time_of_day(), _pc_hour())
	AppConfig.settings_changed.connect(_on_settings_changed)
	# A volta ao hub, por qualquer caminho (um jogo pela porta ou aberto por
	# fora, um app pela mesa): quem dorme e acorda é sempre o HubWindow.
	HubWindow.woke_up.connect(_on_hub_woke_up)
	update_now()


## O passo do relógio: refaz a luz toda na hora de agora. Durante uma passagem
## de horas, quem refaz é ela, a cada quadro.
func _tick() -> void:
	if not HubWindow.is_sleeping and not is_advancing():
		_natural_tick = true
		_cycle_step = _mode == "ciclo"
		update_now()
		_cycle_step = false
		_natural_tick = false


## true durante os avisos de um passo natural do relógio (o tempo passou sozinho,
## sem menu, sem F8 e sem acordar o hub). O TowerClock usa para a hora cheia.
func is_natural_tick() -> bool:
	return _natural_tick


## true durante os avisos de um passo normal do Ciclo: a hora andou só um
## tico, e a cidade pode passar o aviso adiante aos poucos. Numa hora nova de
## uma vez (o F8, a troca da "Hora", acordar) é false: todos mudam juntos.
func is_cycle_step() -> bool:
	return _cycle_step


## A cada quadro: a passagem das horas, se houver uma; senão, no Ciclo, só o
## sol, porque com o passo do _tick a sombra comprida da tarde andaria aos
## pulos. Com o hub dormindo, nada anda.
func _process(delta: float) -> void:
	if HubWindow.is_sleeping:
		return
	if is_advancing():
		_pass_elapsed = minf(_pass_elapsed + delta, _pass_seconds)
		var value: float = Tween.interpolate_value(_advance_from, _advance_target - _advance_from,
				_pass_elapsed, _pass_seconds, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
		if _pass_elapsed >= _pass_seconds:
			_pass_seconds = 0.0
			value = _advance_target
		_set_advance(value)
	elif _mode == "ciclo":
		var hour := current_hour()
		if sky3d != null:
			sky3d.current_time = hour
		elif sun != null:
			_apply_photo_sun(hour)


## O hub acordou (Fase 22.2): enquanto ele dormia o relógio ficou parado e a
## cidade não foi desenhada, então a luz e o olho estão com a hora de antes.
## A hora de agora entra já (sem esperar o próximo segundo, e sem terminar uma
## passagem que tenha ficado no meio) e o olho se acerta depressa, debaixo da
## cortina que está sumindo.
func _on_hub_woke_up() -> void:
	if is_advancing():
		hour_offset = fposmod(_advance_target, 24.0)
	update_now()
	settle_exposure()


## O olho se acerta depressa por um instante (SETTLE_SECONDS, na velocidade
## SETTLE_SPEED) e depois volta ao passo normal (AUTO_EXPOSURE_SPEED). Para
## quando a cena aparece de uma vez, debaixo de uma cortina: a abertura do hub
## e a volta de um jogo. Sair de casa ou do metrô NÃO chama isto: lá o "olho se
## acostumando" em uns 2 s é de propósito.
func settle_exposure() -> void:
	if camera_attributes == null:
		return
	_settle_generation += 1
	var generation := _settle_generation
	camera_attributes.auto_exposure_speed = SETTLE_SPEED
	if not is_inside_tree():
		return
	await get_tree().create_timer(SETTLE_SECONDS).timeout
	if generation == _settle_generation and camera_attributes != null:
		camera_attributes.auto_exposure_speed = AUTO_EXPOSURE_SPEED


func _unhandled_input(event: InputEvent) -> void:
	# (este nó anda com a árvore pausada; o F8 continua só com o menu fechado)
	if event.is_action_pressed("advance_time") and not get_tree().paused:
		advance_clock(HOURS_PER_F8)


## Adianta o relógio da cidade (F8). As horas passam em ADVANCE_SECONDS por
## toque, e não de uma vez: a luz atravessa os momentos no caminho, sem pulo
## (Fase 19.4). Outro toque no meio soma mais horas ao fim da passagem. O aviso
## clock_advanced sai na hora, com a hora em que o relógio vai parar.
func advance_clock(hours: float) -> void:
	var from := hour_offset
	var to := hour_offset + hours
	if is_advancing():
		from = _advance_value
		to = _advance_target + hours
	clock_advanced.emit(fposmod(current_hour() + to - from, 24.0))
	_pass_hours(from, to)


## Leva o deslocamento do relógio de "from" a "to" (em horas, sem dar a volta
## nas 24), no ritmo do F8 e em no máximo PASSAGE_MAX_SECONDS. A passagem que
## estiver andando para, e esta segue do ponto em que ela estava.
func _pass_hours(from: float, to: float) -> void:
	_advance_from = from
	_advance_target = to
	_pass_elapsed = 0.0
	if not is_inside_tree() or to <= from:
		_pass_seconds = 0.0
		_set_advance(to)
		return
	_pass_seconds = minf(ADVANCE_SECONDS * (to - from) / HOURS_PER_F8, PASSAGE_MAX_SECONDS)
	_move_offset(from)


## Um passo da passagem das horas: põe o relógio no ponto e refaz a luz.
func _set_advance(value: float) -> void:
	_move_offset(value)
	update_now()


func _move_offset(value: float) -> void:
	_advance_value = value
	_advancing = true
	hour_offset = fposmod(value, 24.0)
	_advancing = false


## true enquanto as horas estão passando (o F8 ou a troca da "Hora").
func is_advancing() -> bool:
	return _pass_seconds > 0.0


## Hora da cidade, de 0.0 a 24.0 (ex.: 18.5 = 18:30): a do modo escolhido no
## menu (opção "Hora") mais as horas do F8.
func current_hour() -> float:
	return fposmod(_mode_hour() + hour_offset, 24.0)


## A hora do modo, sem as horas somadas.
func _mode_hour() -> float:
	match _mode:
		"ciclo":
			return _cycle_start_hour + (Time.get_ticks_msec() - _cycle_start_ms) * 24.0 / (CYCLE_MINUTES * 60000.0)
		"dia":
			return FIXED_DAY_HOUR
		"tarde":
			return FIXED_AFTERNOON_HOUR
		"noite":
			return FIXED_NIGHT_HOUR
	return _pc_hour()


func _pc_hour() -> float:
	var now := Time.get_time_dict_from_system()
	return now["hour"] + now["minute"] / 60.0 + now["second"] / 3600.0


## Passa a valer este modo. O Ciclo começa na hora "from".
func _set_mode(mode: String, from: float) -> void:
	_mode = mode
	_cycle_start_hour = from
	_cycle_start_ms = Time.get_ticks_msec()
	_timer.start(CYCLE_UPDATE_INTERVAL if mode == "ciclo" else UPDATE_INTERVAL)


## Trocou a "Hora" no menu: o tempo passa da hora que está na tela até a do modo
## novo, sempre para a frente (sem as horas do F8). O Ciclo parte de onde está.
func _change_mode(mode: String) -> void:
	var shown := current_hour()
	_set_mode(mode, shown)
	var ahead := fposmod(_mode_hour() - shown, 24.0)
	if ahead > 24.0 - ARRIVED_HOURS:
		ahead = 0.0
	_pass_hours(-ahead, 0.0)


func _on_settings_changed(section: String, key: String) -> void:
	if section == "video" and key == "time_of_day":
		_change_mode(AppConfig.get_time_of_day())
	elif section == "video" and key == "quality" and environment != null:
		# A luz de cinema liga ou desliga na hora, no momento que já está na
		# tela (sem pular para outra hora).
		_apply_glow_shape(_moment)
		_apply_auto_exposure(_moment)


## Quanto está de noite (0 a 1) na hora dada.
static func night_amount(hour: float) -> float:
	var daylight := smoothstep(5.5, 7.0, hour) - smoothstep(17.5, 19.0, hour)
	return 1.0 - clampf(daylight, 0.0, 1.0)


## Quanto das janelas e das vitrines dos prédios está aceso (0 a 1) na hora
## dada. Elas têm uma curva só delas porque começam antes da noite (24.16):
## adiantar o night_amount levaria junto o sol (que gira para o lugar da lua),
## os postes e a casa por dentro. De manhã elas seguem o night_amount.
static func windows_amount(hour: float) -> float:
	if hour >= 12.0:
		return smoothstep(WINDOWS_START_HOUR, WINDOWS_ALL_ON_HOUR, hour)
	return clampf(night_amount(hour) / night_amount(WINDOWS_ALL_ON_HOUR), 0.0, 1.0)


func update_now() -> void:
	apply_hour(current_hour())


## O dia em momentos que este relógio usa.
func get_cycle() -> DayCycleSpec:
	if cycle == null:
		cycle = Profiles.day_cycle()
	return cycle


## O momento do dia em que se está, ou o último que passou (ex.: "manha" às
## 10h, "tarde" às 17h). Os ids estão em profiles/day_cycle.tres.
func current_moment() -> String:
	return get_cycle().moment_at(current_hour()).id


## Como a cidade está agora: a mistura dos momentos na última hora aplicada
## (só leitura).
func get_moment() -> DayMoment:
	return _moment


## Põe a cidade na hora dada (0 a 24): o update_now usa a hora do relógio; um
## teste pode chamar direto, minuto a minuto. Com emit_applied = false (ex.:
## set_weather_overlay, que só fecha o céu sem mudar a hora), não avisa hour_applied.
func apply_hour(hour: float, emit_applied: bool = true) -> void:
	var night := night_amount(hour)
	var moment := get_cycle().sample(hour)
	_moment = moment

	if sky3d != null:
		# O Sky3D calcula o sol, a lua e as estrelas pela hora e pela data.
		sky3d.current_time = hour
		sky3d.sun_energy = moment.sky3d_sun_energy * lerpf(1.0, OVERCAST_SUN, _overcast)
		_apply_sky3d_overcast()
		if sky3d.sky != null:
			sky3d.sky.sun_light_color = moment.sky3d_sun_color
			_apply_sky3d_dusk()
	elif sky_material != null and sun != null:
		_apply_photo_sky(hour, moment)
	_apply_moonlight(moment.moonlight)

	# Exposição, neblina, luz ambiente e brilho (glow).
	environment.tonemap_exposure = pow(2.0, moment.exposure_ev)
	_apply_fog()
	environment.ambient_light_energy = moment.ambient_sky3d if sky3d != null else moment.ambient
	_apply_day_contrast(moment)
	environment.glow_intensity = moment.glow
	_apply_glow_shape(moment)
	_apply_auto_exposure(moment)
	# Céu fechado: a névoa cinza cobre a maior parte da foto do céu.
	environment.fog_sky_affect = lerpf(moment.fog_sky_affect, OVERCAST_SKY_FOG, _overcast)

	if absf(night - _night) > 0.005:
		_night = night
		night_changed.emit(night)
	var windows := windows_amount(hour)
	if absf(windows - _windows) > 0.005:
		_windows = windows
		windows_changed.emit(windows)

	var id := get_cycle().moment_at(hour).id
	if id != _moment_id:
		var first := _moment_id.is_empty()
		_moment_id = id
		if not first:
			moment_changed.emit(id)
	if emit_applied:
		hour_applied.emit()


## A forma do glow (Fase 22.1): na Alta e na Média, o glow_spread do momento
## alarga o halo (veja WIDE_GLOW_*); na Leve, força, níveis e bloom ficam nos
## padrões da Godot, exatamente como antes da fase. Só muda números: nenhuma
## chave liga-desliga do Environment muda aqui (trocar uma chave troca o
## shader e dá tranco).
func _apply_glow_shape(moment: DayMoment) -> void:
	if _glow_defaults == null:
		_glow_defaults = Environment.new()
	var base := _glow_defaults
	var strength := base.glow_strength
	var level_4 := base.get_glow_level(GLOW_LEVEL_4_INDEX)
	var level_6 := base.get_glow_level(GLOW_LEVEL_6_INDEX)
	var bloom := base.glow_bloom
	if GraphicsQuality.cinema_light(AppConfig.get_quality()):
		var spread := clampf(moment.glow_spread, 0.0, 1.0)
		strength = lerpf(strength, WIDE_GLOW_STRENGTH, spread)
		level_4 = lerpf(level_4, WIDE_GLOW_LEVEL_4, spread)
		level_6 = lerpf(maxf(level_6, WIDE_GLOW_LEVEL_6_FLOOR), WIDE_GLOW_LEVEL_6, spread)
		bloom = lerpf(bloom, WIDE_GLOW_BLOOM, spread)
	environment.glow_strength = strength
	environment.set_glow_level(GLOW_LEVEL_4_INDEX, level_4)
	environment.set_glow_level(GLOW_LEVEL_6_INDEX, level_6)
	environment.glow_bloom = bloom


## A exposição automática (Fase 22.2): ligada na Alta e na Média, com o brilho
## do momento; na Leve, desligada (a câmera fica como antes da fase). Só a
## troca de qualidade liga ou desliga; a hora muda só o número.
func _apply_auto_exposure(moment: DayMoment) -> void:
	if camera_attributes == null:
		return
	var on := GraphicsQuality.cinema_light(AppConfig.get_quality())
	if camera_attributes.auto_exposure_enabled != on:
		camera_attributes.auto_exposure_enabled = on
	if on:
		camera_attributes.auto_exposure_scale = moment.auto_exposure_scale


## O céu de fotos: mistura as três fotos e põe o sol (ou a "lua") no lugar.
func _apply_photo_sky(hour: float, moment: DayMoment) -> void:
	_set_sky("day_weight", moment.sky_day)
	_set_sky("sunset_weight", moment.sky_sunset)
	_set_sky("night_weight", moment.sky_night)
	_set_sky("energy", moment.sky_energy * lerpf(1.0, OVERCAST_SKY, _overcast))
	_set_sky("overcast_grey", OVERCAST_SKY_GREY * _overcast)
	_set_sky("tint", moment.sky_tint)
	# O brilho da foto do pôr do sol fica do lado do sol: leste de manhã (o
	# nascer do sol), oeste à tarde. Na foto, o oeste (-X) fica em u = 0,25 e o
	# leste (+X) em u = 0,75. A troca ao meio-dia não aparece: o peso da foto
	# do pôr do sol é zero lá.
	var sun_side_u := 0.25 if hour >= 12.0 else 0.75
	_set_sky("sunset_rotation", sunset_glow_u - sun_side_u)
	sun.light_color = moment.sun_color
	sun.shadow_opacity = moment.shadow_opacity * lerpf(1.0, OVERCAST_SHADOW, _overcast)
	_apply_photo_sun(hour)


## Escreve no céu de fotos só o que mudou: cada escrita, mesmo de um valor
## igual, faz a Godot refazer o mapa de reflexos do céu.
func _set_sky(parameter: StringName, value: Variant) -> void:
	if sky_material.get_shader_parameter(parameter) != value:
		sky_material.set_shader_parameter(parameter, value)


## O lugar e a força da luz do céu de fotos. De dia ela é o sol: nasce no leste
## às 6h, fica no alto ao meio-dia e vai para o oeste até as 18h (à tarde ele já
## está baixo: as sombras ficam longas). À noite é a "lua", parada no alto.
func _apply_photo_sun(hour: float) -> void:
	var strength := _moment.sun_energy * lerpf(1.0, OVERCAST_SUN, _overcast)
	if hour <= PHOTO_SUNRISE_HOUR or hour >= PHOTO_SUNSET_HOUR:
		sun.rotation = Vector3(-deg_to_rad(MOONLIGHT_ELEVATION_DEG), deg_to_rad(MOONLIGHT_YAW_DEG), 0.0)
		sun.light_energy = strength * photo_moon_share(hour)
		sun.light_specular = 1.0
		return
	var share := photo_sun_share(hour)
	var arc := clampf((hour - 6.0) / 12.0, 0.0, 1.0)
	# Enquanto apaga ele também desce até o horizonte: o sol que entra na casa
	# olha só a direção, e some junto.
	var height := sin(arc * PI)
	var elevation := deg_to_rad(8.0 + 57.0 * height) * share
	sun.rotation = Vector3(-elevation, lerpf(deg_to_rad(90.0), deg_to_rad(-90.0), arc), 0.0)
	sun.light_energy = strength * share
	sun.light_specular = lerpf(PHOTO_LOW_SUN_SPECULAR, 1.0, smoothstep(0.0, 0.5, height))


## Quanto do sol do céu de fotos está aceso (0 a 1) na hora dada.
static func photo_sun_share(hour: float) -> float:
	return smoothstep(PHOTO_SUNRISE_HOUR, PHOTO_SUNRISE_HOUR + PHOTO_SUN_FADE_HOURS, hour) \
			- smoothstep(PHOTO_SUNSET_HOUR - PHOTO_SUN_FADE_HOURS, PHOTO_SUNSET_HOUR, hour)


## E quanto da lua.
static func photo_moon_share(hour: float) -> float:
	return 1.0 - smoothstep(PHOTO_SUNRISE_HOUR - PHOTO_MOON_FADE_HOURS, PHOTO_SUNRISE_HOUR, hour) \
			+ smoothstep(PHOTO_SUNSET_HOUR, PHOTO_SUNSET_HOUR + PHOTO_MOON_FADE_HOURS, hour)


## O contraste e a saturação do momento (o dia com contraste é da Fase 17.6,
## a C2 da revisão: curva do AgX mais em "S" e cor viva; à noite, os valores
## padrão). O ajuste fica sempre ligado: ligar e desligar troca a variante do
## shader do tonemap, e a troca no meio do pôr do sol podia dar um tranco.
func _apply_day_contrast(moment: DayMoment) -> void:
	environment.tonemap_agx_contrast = moment.agx_contrast
	environment.adjustment_enabled = true
	environment.adjustment_saturation = moment.saturation * lerpf(1.0, OVERCAST_SATURATION, _overcast)


## O luar: acende com a noite (o "moonlight" do momento, que segue o peso das
## estrelas) e desconta a lua do Sky3D, se ela estiver no céu. Apagado, fica
## invisível (não custa nada).
func _apply_moonlight(weight: float) -> void:
	if moonlight == null:
		return
	var real_moon := 0.0
	if sky3d != null and sky3d.moon != null:
		real_moon = sky3d.moon.light_energy
	var energy := maxf(MOONLIGHT_ENERGY * weight - real_moon, 0.0)
	moonlight.light_energy = energy
	moonlight.light_color = MOONLIGHT_COLOR
	moonlight.rotation = Vector3(-deg_to_rad(MOONLIGHT_ELEVATION_DEG), deg_to_rad(MOONLIGHT_YAW_DEG), 0.0)
	moonlight.visible = energy > 0.001


## O TEMPO por cima do céu do momento (Fase 19.6; 0 = o céu do momento, 1 =
## fechado): menos sol e sombra mais fraca, céu mais escuro e cinza (nas fotos
## e no Sky3D, onde as nuvens cobrem quase tudo), névoa mais grossa e cinza,
## cor menos viva. Quem chama é o WeatherDirector (o tempo da cidade toda), que
## sobe e desce o valor aos poucos.
## O contrato: NÃO escreve no momento (get_moment() continua sendo o do
## relógio; no meio-dia parado ele é o próprio momento do day_cycle.tres) e com
## 0 tudo fica exatamente como sem tempo nenhum. A névoa do bioma
## (set_fog_overlay) vem por cima desta. A janela da casa refaz o retrato pelo
## aviso do WeatherDirector (weather_changed), e não por aqui.
func set_weather_overlay(cover: float) -> void:
	cover = clampf(cover, 0.0, 1.0)
	if cover == _overcast:
		return
	_overcast = cover
	if environment != null:
		apply_hour(current_hour(), false)


## Quanto o tempo fecha o céu agora (0 a 1).
func get_weather_overlay() -> float:
	return _overcast


## O que muda no Sky3D enquanto o sol desce abaixo do horizonte (24.17): a cor
## das nuvens, e quanto da luz ambiente vem do céu (de noite, menos: ele é quase
## preto). O addon troca essa luz em 3 segundos no instante em que o sol se
## põe, e no Ciclo a rua clareava de repente; aqui ela segue o sol.
func _apply_sky3d_dusk() -> void:
	var dusk := smoothstep(0.0, SKY3D_DUSK_DEPTH, -sky3d.sun.transform.basis.z.y)
	sky3d.sky.sun_horizon_light_color = SKY3D_SUNSET_LIGHT.lerp(SKY3D_DUSK_LIGHT, dusk)
	if sky3d.night_ambient_boost:
		sky3d.night_ambient_boost = false
	var from_sky := lerpf(1.0, sky3d.night_sky_contribution, dusk)
	if sky3d.sky_contribution != from_sky:
		sky3d.sky_contribution = from_sky


## O céu fechado no Sky3D: guarda as nuvens e o tom dele na primeira vez (de
## cada Sky3D) e mistura com os do céu fechado. Com 0, volta aos guardados.
func _apply_sky3d_overcast() -> void:
	var dome := sky3d.sky
	if dome == null:
		return
	if _sky3d_base.get("owner") != sky3d:
		if _overcast == 0.0:
			return
		_sky3d_base = {"owner": sky3d, "clouds": dome.cumulus_coverage, "tint": dome.atm_day_tint}
	var clouds := lerpf(_sky3d_base["clouds"], OVERCAST_SKY3D_CLOUDS, _overcast)
	if dome.cumulus_coverage != clouds:
		dome.cumulus_coverage = clouds
	var tint: Color = (_sky3d_base["tint"] as Color).lerp(OVERCAST_SKY3D_TINT, _overcast)
	if dome.atm_day_tint != tint:
		dome.atm_day_tint = tint


## Mistura sobre a névoa do relógio, sem multiplicar o resultado anterior.
## Os quatro primeiros argumentos bastam para névoa de profundidade.
## height é a cota global da bruma; density positiva concentra névoa embaixo.
func set_fog_overlay(weight: float, density_scale: float, tint: Color,
		tint_amount: float, height: float = 0.0, height_density: float = 0.0) -> void:
	_fog_overlay_weight = clampf(weight, 0.0, 1.0)
	_fog_overlay_scale = maxf(density_scale, 0.0)
	_fog_overlay_tint = tint
	_fog_overlay_tint_amount = clampf(tint_amount, 0.0, 1.0)
	_fog_overlay_height = height
	_fog_overlay_height_density = maxf(height_density, 0.0)
	_apply_fog()


## A tinta do bioma muda o tom da névoa, mas não o brilho da hora (15.13.3):
## de noite a névoa continua escura, e no pôr do sol não puxa para uma cor fixa.
static func tint_keeping_brightness(base: Color, tint: Color) -> Color:
	var tint_luma := maxf(tint.get_luminance(), 0.001)
	var scale := base.get_luminance() / tint_luma
	return Color(minf(tint.r * scale, 1.0), minf(tint.g * scale, 1.0), minf(tint.b * scale, 1.0))


func _apply_fog() -> void:
	if environment == null:
		return
	var density: float = _moment.fog_density * lerpf(1.0, OVERCAST_FOG, _overcast)
	var color: Color = _moment.fog_color
	if _overcast > 0.0:
		color = color.lerp(tint_keeping_brightness(color, OVERCAST_FOG_GREY),
				OVERCAST_FOG_GREY_AMOUNT * _overcast)
	# Peso zero restaura os valores exatos, inclusive a névoa de altura original.
	environment.fog_density = density
	environment.fog_light_color = color
	environment.fog_height = _base_fog_height
	environment.fog_height_density = _base_fog_height_density
	if _fog_overlay_weight <= 0.0:
		return
	environment.fog_density = density * lerpf(1.0, _fog_overlay_scale, _fog_overlay_weight)
	environment.fog_light_color = color.lerp(tint_keeping_brightness(color, _fog_overlay_tint),
			_fog_overlay_tint_amount * _fog_overlay_weight)
	environment.fog_height = lerpf(_base_fog_height, _fog_overlay_height, _fog_overlay_weight)
	environment.fog_height_density = lerpf(_base_fog_height_density,
			_fog_overlay_height_density, _fog_overlay_weight)


func get_night() -> float:
	return maxf(_night, 0.0)


func get_windows() -> float:
	return maxf(_windows, 0.0)
