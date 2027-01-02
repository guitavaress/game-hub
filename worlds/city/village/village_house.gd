class_name VillageHouse
extends PortalShell
## UMA CASA DA VILA (Fase 26.3), montada com as peças do VillageKit a partir da
## largura, do fundo, dos andares e de uma semente. A mesma entrada dá sempre a
## mesma casa.
##
## Com um jogo ("game"), ela tem a porta do jogo, a tabuleta com a capa, a placa
## com o nome e dois lampiões. Sem jogo, é uma casa de cenário. As duas
## aparências trocam na hora, sem refazer nada, com set_lit():
##   acesa    tabuleta colorida, janelas e lampiões com luz, fumaça na chaminé;
##   apagada  geada na tabuleta, janela em brasa, lampião frio, neve na porta.
##
## Com "installable" ligado (a vila liga), quem manda é o portal: a casa acende e apaga
## quando o estado dele muda (26.8). Ela não lê arquivo da Steam. Com o jogador por perto, o jogo
## que fica pronto acende a casa aos poucos: a janela, os lampiões, a tabuleta, e a neve
## da porta cai. O sinal light_came_on diz que a luz acendeu.
##
## O que nunca muda (paredes, telhado) vai para um VillageKit.Batch. A vila dá o dela em
## "batch", ANTES de pôr a casa na cena, e chama o build() depois da última casa. Sem
## isso, a casa desenha as suas peças. O que é do morador (porta do jogo, tabuleta,
## lampiões) é nó da casa: set_resident() troca só isso, com a vila pronta.
##
## Como em toda PortalShell, a frente é o +Z e "size" é o espaço que ela ocupa:
## as paredes mais VillagePlan.EAVES de cada lado. Nada passa desse espaço, nem a
## tabuleta: é o que deixa o caminho e os postes livres.
##
## Uso:
##   var house := VillageHouse.create(lot.walls(), 2, 7, game)
##   house.transform = lot.place
##   house.batch = village_batch
##   add_child(house)
##   house.set_lit(false)                    # só sem "installable"
##   house.set_resident(other_game)          # null = casa de cenário

## A luz da casa acabou de acender (o jogo ficou pronto). Na sequência, sai quando a última
## luz acende. Uma casa que já nasce acesa não avisa.
signal light_came_on

## A sequência da luz: em que segundo cada parte começa, quanto leva para acender, e o fim.
const WINDOWS_AT: float = 0.0
const LAMPS_AT: float = 0.5
const SIGN_AT: float = 1.0
const SNOW_AT: float = 1.4
const PART_SECONDS: float = 0.35
const SNOW_SECONDS: float = 0.7
const SEQUENCE_END: float = 2.6
## Cada luz nasce mais forte e assenta neste tempo (s); de dia, é o que a faz aparecer.
const FLASH_SECONDS: float = 0.9
const FLASH_BOOST: float = 0.9
## Até onde o jogador está "por perto" (m). E, logo depois de o hub acordar, o que ficou
## pronto enquanto ele dormia não encena nada (o mesmo prazo da equipe da luz).
const NEAR: float = 45.0
const CATCH_UP_MS: int = 2000
const WINDOW_SOUND: AudioStream = preload("res://assets/kenney/rpg-audio/metalClick.ogg")
const LAMP_SOUND: AudioStream = preload("res://assets/kenney/music-jingles/jingles_PIZZI01.ogg")
const SNOW_SOUND: AudioStream = preload("res://assets/kenney/impact-sounds/impactSoft_heavy_001.ogg")

## A força da luz das janelas à noite, acesa e em brasa: com todas iguais, não dá
## para ver de longe qual casa abre o jogo. É a do ponto mais claro: a acesa enche a janela,
## e a brasa só ocupa o pé dela (WINDOW_SHADER).
const WINDOW_LIT: float = 2.4
const WINDOW_EMBER: float = 0.42
## De dia, a acesa ainda mostra a luz lá dentro, atrás do vidro escuro.
const WINDOW_DAY: float = 0.9
## A casa de cenário tem luz mais fraca: do alto, a mais forte é sempre a de um jogo.
const WINDOW_SCENERY: float = 0.45
const WINDOW_LIT_COLOR: Color = Color(1.0, 0.68, 0.34)
const WINDOW_EMBER_COLOR: Color = Color(1.0, 0.42, 0.16)
const GLASS_COLOR: Color = Color(0.045, 0.05, 0.06)

const LAMP_COLOR: Color = Color(1.0, 0.62, 0.26)
const LAMP_COLD_COLOR: Color = Color(0.32, 0.38, 0.45)
const LAMP_GLOW_DAY: float = 0.7
const LAMP_GLOW_NIGHT: float = 6.0
const LIGHT_COLOR: Color = Color(1.0, 0.66, 0.34)
const LIGHT_ENERGY: float = 3.0
const LIGHT_RANGE: float = 8.0
## Longe, a luz do lampião não se nota e é desligada aos poucos (Corte 3 da 28.14: até 45 m).
const LIGHT_FADE_BEGIN: float = 35.0
const LIGHT_FADE_LENGTH: float = 10.0
const LAMP_SCALE: float = 1.35

## A luz própria da capa e da placa: de dia, de noite e na casa apagada.
const SIGN_GLOW_DAY: float = 0.75
const SIGN_GLOW_NIGHT: float = 0.95
const SIGN_GLOW_FROST: float = 0.16
const LOGO_GLOW_FROST: float = 0.3
## Quanto tudo o que brilha cresce no fim da carga da porta.
const CHARGE_BOOST: float = 0.8

## A capa na tabuleta (a proporção das capas da Steam, 2 por 3) e a moldura (m).
const COVER_SIZE: Vector2 = Vector2(0.78, 1.17)
const FRAME: float = 0.05
## Embaixo da tabuleta se passa a pé, com folga.
const SIGN_BOTTOM: float = 2.75
## A tabuleta fica de lado para a rua, desta distância da parede em diante.
const SIGN_FROM_WALL: float = 0.11
## A placa do nome, em cima da porta: a madeira e o que cabe nela.
const PLAQUE_SIZE: Vector2 = Vector2(1.80, 0.56)
const PLAQUE_TEXT_SIZE: Vector2 = Vector2(1.62, 0.42)
const PLAQUE_Y: float = 2.96
const NAME_FONT_SIZE: int = 96
const NAME_COLOR: Color = Color(1.0, 0.88, 0.68)
const NAME_COLOR_FROST: Color = Color(0.62, 0.68, 0.74)
const SIGN_WOOD_TINT: Color = Color(0.62, 0.42, 0.28)

## A fumaça da chaminé: ela não recebe luz, então a cor segue a hora.
const SMOKE_DAY: Color = Color(0.80, 0.82, 0.86)
const SMOKE_NIGHT: Color = Color(0.20, 0.22, 0.28)
const SMOKE_SECONDS: float = 7.0
## O pó da neve que cai, pela mesma razão.
const SNOW_PUFF_DAY: Color = Color(0.95, 0.97, 1.0)
const SNOW_PUFF_NIGHT: Color = Color(0.92, 0.80, 0.68)

## As peças do kit saem da linha da parede até aqui (m).
const WALL_FACE: float = 0.12
## Do meio da parede até o chão da porta do jogo: dá para parar embaixo do beiral,
## e quem só passa pelo caminho não abre nada.
const PORTAL_FROM_WALL: float = 0.7
## O batente do kit começa 0,55 m à esquerda do meio da porta.
const DOOR_HINGE: float = -0.55
## A argola, a partir do meio da porta e da linha da parede (m): é onde a mão alcança.
const HANDLE: Vector3 = Vector3(0.25, 1.0, 0.09)
## As duas têm uma argola de ferro à altura da mão (a 1 m do chão).
const DOORS: Array[StringName] = [&"Door_4_Round", &"Door_8_Round"]
## A largura do rastro numa parede sem janela (m).
const TRACE_WIDTH: float = 0.95
## Meia largura, altura e meio fundo do monte de neve na porta (m).
const DOOR_SNOW: Vector3 = Vector3(1.45, 0.62, 0.68)
const CHIMNEY_SCALE: float = 0.8
const BALCONY_DEPTH: float = 0.85
## Os tons do reboco: cada casa tem o seu.
const PLASTER_TINTS: Array[Color] = [Color(1.0, 1.0, 1.0), Color(1.0, 0.90, 0.74), Color(0.86, 0.90, 0.95),
		Color(0.98, 0.84, 0.76), Color(0.88, 0.92, 0.82)]

const WINDOW_SHADER: Shader = preload("res://worlds/city/village/village_window.gdshader")
## A lareira atrás da janela: só a casa acesa tem, e só se ouve chegando perto (m).
const HEARTH_SOUND: AudioStream = preload("res://assets/generated/fire_crackle.wav")
const HEARTH_VOLUME: float = -7.0
const HEARTH_REACH: float = 11.0
const SIGN_SHADER: Shader = preload("res://worlds/city/village/village_sign.gdshader")

## As paredes, em metros e em módulos de 2 m: x = a frente, y = o fundo. Precisa
## haver um telhado desse tamanho no kit (VillagePlan.HOUSE_SIZES).
var walls: Vector2 = Vector2(6.0, 8.0)
var floors: int = 2
var house_seed: int = 0
## Para onde vão as peças que nunca mudam. As posições são as do nó pai da casa.
var batch: VillageKit.Batch = null

var _lit: bool = true
var _night: float = 0.0
var _windows: float = 0.0
var _charge: float = 0.0
## Há quantos segundos a luz começou a acender (INF = já acabou).
var _lit_for: float = INF
## Os sons e o pó de neve da sequência (null fora dela).
var _stage: Node3D = null
var _woke_ms: int = -CATCH_UP_MS

## O meio da porta e da tabuleta, ao longo da frente (x).
var _door_x: float = 0.0
var _sign_x: float = 0.0
## Há uma janela logo ao lado da porta, do lado da tabuleta?
var _window_by_sign: bool = false
## O gancho do lampião da porta.
var _door_lamp: Vector3 = Vector3.ZERO
var _tint: Color = Color.WHITE
var _place: Transform3D = Transform3D.IDENTITY
## Os vidros das janelas trocam de cor juntos.
var _glass_batch: VillageKit.Batch = VillageKit.Batch.new()
## Tudo o que sai com o morador, menos o portal.
var _resident_nodes: Array[Node] = []

var _glass_material: ShaderMaterial
var _lamp_material: StandardMaterial3D
var _cover_material: ShaderMaterial
var _logo_material: StandardMaterial3D
var _name_labels: Array[Label3D] = []
var _cover: MeshInstance3D
var _lights: Array[OmniLight3D] = []
## O que só existe na casa apagada: a neve na porta e em cima da tabuleta, nesta ordem.
var _door_snow: Array[MeshInstance3D] = []
var _smoke: GPUParticles3D
var _hearth: AmbientEmitter

static var _shared_meshes: Dictionary[StringName, Mesh] = {}


## O vidro de uma janela, com a luz de um cômodo atrás. Quem usa muda "glow" e "room".
static func window_glass() -> ShaderMaterial:
	var glass := ShaderMaterial.new()
	glass.shader = WINDOW_SHADER
	glass.set_shader_parameter("glass_color", GLASS_COLOR)
	glass.set_shader_parameter("glow_color", WINDOW_LIT_COLOR)
	return glass


static func create(house_walls: Vector2, house_floors: int, seed_value: int, house_game: SteamGame = null) -> VillageHouse:
	var house := VillageHouse.new()
	house.walls = house_walls
	house.floors = house_floors
	house.house_seed = seed_value
	house.game = house_game
	return house


func _ready() -> void:
	# O relógio da cidade (DayNight) avisa a hora por estes grupos.
	add_to_group("city_night")
	add_to_group("city_windows")
	var rng := RandomNumberGenerator.new()
	rng.seed = house_seed
	var own_batch: bool = batch == null
	if own_batch:
		batch = VillageKit.Batch.new()
	else:
		_place = transform
	_tint = PLASTER_TINTS[rng.randi_range(0, PLASTER_TINTS.size() - 1)]
	_door_x = VillageKit.MODULE * (floorf(walls.x / 4.0) + 0.5) - walls.x / 2.0
	# A tabuleta fica no meio da parede, do lado da porta em que há mais parede.
	var sign_side: float = -1.0 if _door_x > 0.0 or rng.randf() < 0.5 else 1.0
	_sign_x = _door_x + sign_side
	_door_lamp = Vector3(_door_x - sign_side, 2.62, walls.y / 2.0 + 0.42)
	# Na casa estreita, este lugar é a quina de pedra, que sai mais da parede.
	if absf(_door_lamp.x) > walls.x / 2.0 - 0.5:
		_door_lamp.z += 0.24
	_make_materials()

	var balcony_x: float = INF
	if floors > 1 and walls.x >= 6.0 and rng.randf() < 0.5:
		balcony_x = -sign_side * (walls.x / 2.0 - 1.0)
		_build_balcony(balcony_x)
	_build_walls(rng, balcony_x)
	var top := _build_roof(rng)
	size = Vector3(walls.x + VillagePlan.EAVES * 2.0, top, walls.y + VillagePlan.EAVES * 2.0)
	_build_drifts(rng)
	_build_collision()
	_build_hearth()

	# Todos os vidros desta casa viram uma única malha (em vez de 2–3 MultiMeshes por casa, Fase 28.14).
	while _glass_batch.build_merged_next(self, 0.0, _glass_material, false, false):
		pass
	if own_batch:
		batch.build(self, 0.0)
	GameArt.art_ready.connect(_on_art_ready)
	HubWindow.woke_up.connect(func() -> void: _woke_ms = Time.get_ticks_msec())
	if game != null:
		_build_resident()
	_apply_look()
	set_process(false)


func _process(delta: float) -> void:
	_advance_light(delta)


## Acende ou apaga a casa, na hora. Com "installable", quem manda é o portal.
func set_lit(on: bool) -> void:
	_end_sequence()
	if on == _lit:
		return
	_lit = on
	if is_node_ready():
		_apply_look()


func is_lit() -> bool:
	return _lit


## Troca o morador com a casa pronta (null = vira casa de cenário). Só mudam a tabuleta, a
## placa, os lampiões e o portal, que nasce de novo: trocar o app_id de um portal montado não
## avisa ninguém.
func set_resident(new_game: SteamGame) -> void:
	_end_sequence()
	_clear_resident()
	game = new_game
	if game != null:
		_build_resident()
	_apply_look()


# --- O que a equipe da luz precisa da casa (no espaço do portal, LightCrew.Site) ----------

## O fundo do lampião da porta.
func lamp_spot() -> Vector3:
	return _door_lamp + Vector3.UP * VillageKit.lantern().get_aabb().position.y * LAMP_SCALE - portal_position()


## A face da parede, onde a escada encosta (z).
func wall_z() -> float:
	return WALL_FACE - PORTAL_FROM_WALL


## O lado livre da porta, para a caixa: -1 ou 1, o da tabuleta (o outro é o do lampião).
func free_side() -> float:
	return signf(_sign_x - _door_x)


## 0 = dia, 1 = noite.
func set_night(night: float) -> void:
	_night = clampf(night, 0.0, 1.0)
	_apply_look()


## Quanto das janelas da cidade está aceso (DayNight.windows_amount): começa antes da noite.
func set_windows(amount: float) -> void:
	_windows = clampf(amount, 0.0, 1.0)
	_apply_look()


func portal_position() -> Vector3:
	return Vector3(_door_x, 0.0, walls.y / 2.0 + PORTAL_FROM_WALL)


## A parte da frente que fica por igual dos dois lados da porta: assim o alvo não
## entra na casa vizinha.
func portal_look_size() -> Vector3:
	return Vector3(walls.x - absf(_door_x) * 2.0, floors * VillageKit.FLOOR_HEIGHT, 1.0)


## A vila não tem calçada: em frente à porta é a neve das ruas (Village.GROUND_TOP).
func portal_floor() -> float:
	return BiomeBuilder.COVER_TOP


## O rastro vai sempre do lado da tabuleta, que pende acima da cabeça: do outro ficam o lampião,
## a escada da equipe da luz e o apoio da sacada. Ele ocupa a parede entre o arco da porta e a
## janela; sem janela, até TRACE_WIDTH. A pedra fica no zero da peça (o que sai dela é a viga).
func portal_trace() -> AABB:
	var from := VillageKit.mesh(&"DoorFrame_Round_Brick").get_aabb().end.x
	var to := from + TRACE_WIDTH
	if _window_by_sign:
		to = VillageKit.MODULE - VillageKit.mesh(&"Window_Wide_Round1").get_aabb().end.x
	return AABB(Vector3(from if free_side() > 0.0 else -to, 0.9, -PORTAL_FROM_WALL), Vector3(to - from, 1.45, 0.05))


func _on_portal_charge(ratio: float) -> void:
	_charge = ratio
	_apply_look()


# --- A luz que acende --------------------------------------------------------

func _on_portal_state(state: GamePortal.State) -> void:
	var on: bool = state == GamePortal.State.READY
	if on == _lit:
		return
	set_lit(on)
	if not on:
		return
	if _is_watched():
		_begin_sequence()
	else:
		light_came_on.emit()


## Tem alguém por perto para ver a luz acender? Não com o hub dormindo nem logo que ele acorda.
func _is_watched() -> bool:
	if HubWindow.is_sleeping or Time.get_ticks_msec() - _woke_ms < CATCH_UP_MS:
		return false
	var player := get_tree().get_first_node_in_group("player") as Node3D
	return player != null and player.global_position.distance_to(global_position) < NEAR


func _begin_sequence() -> void:
	_lit_for = 0.0
	_stage = Node3D.new()
	_stage.name = "Lighting"
	_stage.position = Vector3(_door_x, 0.0, walls.y / 2.0)
	add_child(_stage)
	_play(WINDOW_SOUND, -4.0, 0.7)
	_smoke.preprocess = 0.0  # a fumaça começa a subir agora
	_smoke.restart()
	_apply_look()
	set_process(true)


## Fim da sequência, no fim dela ou no meio: a casa fica como o estado manda.
func _end_sequence() -> void:
	if _stage == null:
		return
	_lit_for = INF
	_stage.queue_free()
	remove_child(_stage)
	_stage = null
	_smoke.preprocess = SMOKE_SECONDS
	set_process(false)
	_apply_look()


func _advance_light(delta: float) -> void:
	var before := _lit_for
	_lit_for += delta
	if before < LAMPS_AT and _lit_for >= LAMPS_AT:
		_play(LAMP_SOUND, 0.0, 1.0)
	if before < SNOW_AT and _lit_for >= SNOW_AT:
		_play(SNOW_SOUND, -8.0, 1.3)
		_stage.add_child(_snow_puff())
		light_came_on.emit()
	if _lit_for >= SEQUENCE_END:
		_end_sequence()
	else:
		_apply_look()


func _play(stream: AudioStream, volume: float, pitch: float) -> void:
	var sound := AudioStreamPlayer3D.new()
	sound.stream = stream
	sound.bus = &"Efeitos"
	sound.volume_db = volume
	sound.pitch_scale = pitch
	sound.max_distance = NEAR * 1.5
	sound.position.y = 2.0
	_stage.add_child(sound)
	sound.play()


## Quanto de uma parte já acendeu: 0 com a casa apagada, 1 fora da sequência.
func _shown(from: float, seconds: float = PART_SECONDS) -> float:
	return smoothstep(from, from + seconds, _lit_for) if _lit else 0.0


## O clarão de quando a parte acende (1 no começo, 0 depois).
func _flash(from: float) -> float:
	return clampf(1.0 - (_lit_for - from) / FLASH_SECONDS, 0.0, 1.0) if _lit_for >= from else 0.0


## O pó da neve que cai da porta e da tabuleta.
func _snow_puff() -> CPUParticles3D:
	var puff := CPUParticles3D.new()
	puff.amount = 90
	puff.lifetime = 1.1
	puff.one_shot = true
	puff.explosiveness = 0.8
	puff.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	puff.emission_box_extents = Vector3(1.1, 0.35, 0.3)
	puff.position = Vector3(0.0, 0.5, 0.6)
	puff.direction = Vector3(0.0, 0.7, 1.0)
	puff.spread = 60.0
	puff.initial_velocity_min = 0.5
	puff.initial_velocity_max = 1.8
	puff.gravity = Vector3(0.0, -3.0, 0.0)
	puff.scale_amount_min = 0.5
	puff.scale_amount_max = 1.4
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.7))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	puff.color_ramp = fade
	var flake := QuadMesh.new()
	flake.size = Vector2.ONE * 0.34
	var material := (_smoke.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
	material.albedo_color = SNOW_PUFF_DAY.lerp(SNOW_PUFF_NIGHT, _night)
	flake.material = material
	puff.mesh = flake
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return puff


# --- As duas aparências ------------------------------------------------------

## Tudo o que muda na casa muda aqui: acesa ou apagada, a hora, a carga da porta e cada
## instante da sequência da luz.
func _apply_look() -> void:
	var evening := maxf(_night, _windows * 0.8)
	var boost := (1.0 + CHARGE_BOOST * _charge) * (WINDOW_SCENERY if game == null else 1.0)
	var windows := _shown(WINDOWS_AT)
	var flash := _flash(WINDOWS_AT)
	_glass_material.set_shader_parameter("room", windows)
	_glass_material.set_shader_parameter("glow_color", WINDOW_EMBER_COLOR.lerp(WINDOW_LIT_COLOR, windows))
	_glass_material.set_shader_parameter("glow", boost * (1.0 + FLASH_BOOST * flash) * lerpf(WINDOW_EMBER * evening,
			lerpf(WINDOW_DAY, WINDOW_LIT, maxf(evening, flash)), windows))
	_smoke.visible = _lit
	_smoke.emitting = _lit
	# Tocar e parar, e não pausar: a Godot esquece a pausa de um som que ainda não começou.
	# A casa de cenário fica longe do caminho: dali o fogo não se ouviria.
	var burning := _lit and game != null
	if _hearth.playing != burning:
		_hearth.playing = burning
	(_smoke.material_override as StandardMaterial3D).albedo_color = SMOKE_DAY.lerp(SMOKE_NIGHT, _night)
	if game == null:
		return
	var lamps := _shown(LAMPS_AT)
	flash = _flash(LAMPS_AT)
	var lamp_boost := lamps * boost * (1.0 + FLASH_BOOST * flash)
	_lamp_material.albedo_color = LAMP_COLD_COLOR.lerp(LAMP_COLOR.darkened(0.6), lamps)
	_lamp_material.emission_enabled = lamps > 0.0
	_lamp_material.emission_energy_multiplier = lamp_boost * lerpf(LAMP_GLOW_DAY, LAMP_GLOW_NIGHT, maxf(evening, flash))
	for light: OmniLight3D in _lights:
		light.light_energy = lamp_boost * LIGHT_ENERGY * maxf(evening, flash)
		light.visible = light.light_energy > 0.01
	var sign_on := _shown(SIGN_AT)
	var sign_boost := 1.0 + FLASH_BOOST * _flash(SIGN_AT)
	var glow := lerpf(SIGN_GLOW_DAY, SIGN_GLOW_NIGHT, _night) * sign_boost
	_cover_material.set_shader_parameter("frost", 1.0 - sign_on)
	_cover_material.set_shader_parameter("glow", lerpf(SIGN_GLOW_FROST, glow, sign_on))
	_logo_material.emission_energy_multiplier = lerpf(LOGO_GLOW_FROST, glow, sign_on)
	for label: Label3D in _name_labels:
		label.modulate = NAME_COLOR_FROST.lerp(NAME_COLOR, sign_on)
	_apply_snow(_shown(SNOW_AT, SNOW_SECONDS))


## "fallen": 0 = a neve está lá; 1 = caiu. O monte da porta afunda e se espalha para os lados
## (para a frente, ele sairia do lugar da casa); o friso da tabuleta cai até o chão.
func _apply_snow(fallen: float) -> void:
	for snow: MeshInstance3D in _door_snow:
		snow.visible = fallen < 1.0
	_door_snow[0].scale = DOOR_SNOW * Vector3(1.0 + 0.3 * fallen, maxf(1.0 - fallen, 0.01), 1.0)
	_door_snow[1].position.y = _sign_top() * (1.0 - fallen * fallen)


func _make_materials() -> void:
	_glass_material = window_glass()
	_lamp_material = StandardMaterial3D.new()
	_lamp_material.emission = LAMP_COLOR
	_lamp_material.roughness = 0.2


# --- As paredes e o telhado --------------------------------------------------

## Põe uma peça que nunca muda; o vidro dela, se houver, fica com a casa.
func _put(piece: StringName, place: Transform3D) -> void:
	batch.add(piece, _place * place, _tint)
	var glass := VillageKit.glass(piece)
	if glass != null:
		_glass_batch.add_mesh(glass, place)


func _build_walls(rng: RandomNumberGenerator, balcony_x: float) -> void:
	for level: int in floors:
		for side: int in 4:
			var length: float = walls.x if side % 2 == 0 else walls.y
			var out: float = (walls.y if side % 2 == 0 else walls.x) / 2.0
			var wall := Transform3D(Basis(Vector3.UP, side * PI / 2.0), Vector3(0.0, level * VillageKit.FLOOR_HEIGHT, 0.0))
			var had_shutters := false
			for i: int in roundi(length / VillageKit.MODULE):
				var x := (i + 0.5) * VillageKit.MODULE - length / 2.0
				var place := wall * Transform3D(Basis.IDENTITY, Vector3(x, 0.0, out))
				# A veneziana aberta invade o módulo vizinho: ela não cabe na quina, do
				# lado de outra, nem encostada na porta ou na tabuleta.
				var is_corner: bool = absf(x) > length / 2.0 - VillageKit.MODULE
				var is_free: bool = side != 0 or (absf(x - _door_x) > VillageKit.MODULE and absf(x - _sign_x) > VillageKit.MODULE)
				var shutters: bool = not is_corner and not had_shutters and is_free and rng.randf() < 0.75
				if side == 0 and level == 0 and is_equal_approx(x, _door_x):
					_build_door(rng, place)
				elif side == 0 and level == 1 and is_equal_approx(x, balcony_x):
					_put(&"Wall_Plaster_Door_Flat", place)
					_put(&"DoorFrame_Flat_WoodDark", place)
					_put(&"Door_1_Flat", place * Transform3D(Basis.IDENTITY, Vector3(DOOR_HINGE, 0.0, 0.0)))
				elif rng.randf() < (0.85 if side == 0 else 0.55):
					_build_window(level, place, shutters)
					if side == 0 and level == 0 and is_equal_approx(x, _door_x + free_side() * VillageKit.MODULE):
						_window_by_sign = true
					had_shutters = shutters
					continue
				elif level == 0:
					_put(&"Wall_UnevenBrick_Straight", place)
				else:
					_put([&"Wall_Plaster_Straight", &"Wall_Plaster_Straight_L", &"Wall_Plaster_Straight_R"][rng.randi_range(0, 2)], place)
				had_shutters = false
		for corner: int in 4:
			var spot := Vector2(1.0, 1.0).rotated(-corner * PI / 2.0) * walls / 2.0
			_put(&"Corner_Exterior_Brick" if level == 0 else &"Corner_Exterior_Wood",
					Transform3D(Basis(Vector3.UP, (corner - 1) * PI / 2.0), Vector3(spot.x, level * VillageKit.FLOOR_HEIGHT, spot.y)))


func _build_door(rng: RandomNumberGenerator, place: Transform3D) -> void:
	_put(&"Wall_UnevenBrick_Door_Round", place)
	_put(&"DoorFrame_Round_Brick", place)
	_put(DOORS[rng.randi_range(0, DOORS.size() - 1)], place * Transform3D(Basis.IDENTITY, Vector3(DOOR_HINGE, 0.0, 0.0)))


func _build_window(level: int, place: Transform3D, shutters: bool) -> void:
	_put(&"Wall_UnevenBrick_Window_Wide_Round" if level == 0 else &"Wall_Plaster_Window_Wide_Flat", place)
	_put(&"Window_Wide_Round1" if level == 0 else &"Window_Wide_Flat1", place)
	if shutters:
		_put(&"WindowShutters_Wide_Round_Open" if level == 0 else &"WindowShutters_Wide_Flat_Open", place)


## Uma sacada rasa, só do tamanho do beiral: ela não pode avançar sobre o caminho.
func _build_balcony(x: float) -> void:
	var middle := Transform3D(Basis.IDENTITY, Vector3(x, VillageKit.FLOOR_HEIGHT, walls.y / 2.0 + BALCONY_DEPTH / 2.0))
	var squeeze := BALCONY_DEPTH / VillageKit.MODULE
	_put(&"Floor_WoodDark", middle * Transform3D(Basis.from_scale(Vector3(1.0, 1.0, squeeze)), Vector3.ZERO))
	# A grade do kit fica a 1 m do meio da peça: a da frente recua, as dos lados encurtam.
	_put(&"Balcony_Cross_Straight", middle * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, BALCONY_DEPTH / 2.0 - 1.0)))
	for turn: float in [-PI / 2.0, PI / 2.0]:
		_put(&"Balcony_Cross_Straight", middle * Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(Vector3(squeeze, 1.0, 1.0)), Vector3.ZERO))
	for side: float in [-0.55, 0.55]:
		_put(&"Prop_Support", Transform3D(Basis.from_scale(Vector3(1.0, 1.0, squeeze)), Vector3(x + side, 0.0, walls.y / 2.0)))


## O telhado, os dois triângulos da frente e do fundo, a chaminé e a fumaça.
## Devolve a altura da casa.
func _build_roof(rng: RandomNumberGenerator) -> float:
	var base := floors * VillageKit.FLOOR_HEIGHT
	var roof := StringName("Roof_RoundTiles_%dx%d" % [roundi(walls.x), roundi(walls.y)])
	var bounds := VillageKit.mesh(roof).get_aabb()
	# Alguns telhados do kit passam uns 10 cm do beiral de 1 m: encolhem até caber.
	var reach := Vector2(maxf(-bounds.position.x, bounds.end.x), maxf(-bounds.position.z, bounds.end.z))
	var fit := ((walls / 2.0 + Vector2.ONE * VillagePlan.EAVES) / reach).min(Vector2.ONE)
	_put(roof, Transform3D(Basis.from_scale(Vector3(fit.x, 1.0, fit.y)), Vector3(0.0, base, 0.0)))
	for turn: float in [0.0, PI]:
		_put(StringName("Roof_Front_Brick%d" % roundi(walls.x)), Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(Vector3(fit.x, 1.0, 1.0)),
				Vector3(0.0, base, walls.y / 2.0 * cos(turn))))

	var side: float = -1.0 if rng.randf() < 0.5 else 1.0
	var chimney := Vector3(side * walls.x * 0.25, base + walls.x * 0.22, -walls.y * 0.22)
	_put(&"Prop_Chimney", Transform3D(Basis.from_scale(Vector3.ONE * CHIMNEY_SCALE), chimney))
	var chimney_top := chimney + Vector3.UP * VillageKit.mesh(&"Prop_Chimney").get_aabb().end.y * CHIMNEY_SCALE
	_build_smoke(chimney_top)
	return maxf(base + bounds.end.y, chimney_top.y)


## A neve que o vento amontoou no pé das paredes, longe da porta.
func _build_drifts(rng: RandomNumberGenerator) -> void:
	for side: int in 4:
		var length: float = walls.x if side % 2 == 0 else walls.y
		var out: float = (walls.y if side % 2 == 0 else walls.x) / 2.0
		for i: int in 2:
			var half := Vector3(rng.randf_range(0.9, 1.5), rng.randf_range(0.18, 0.4), rng.randf_range(0.6, 0.85))
			var x := rng.randf_range(-1.0, 1.0) * (length / 2.0 - half.x)
			if side == 0 and absf(x - _door_x) < half.x + 1.1:
				continue
			batch.add_mesh(VillageKit.mound(), _place * Transform3D(Basis(Vector3.UP, side * PI / 2.0), Vector3.ZERO)
					* Transform3D(Basis.from_scale(half), Vector3(x, 0.0, out + 0.1)))


## Uma caixa só, na face das paredes. Casa sem interior não precisa de mais.
func _build_collision() -> void:
	var box := BoxShape3D.new()
	box.size = Vector3(walls.x + WALL_FACE * 2.0, floors * VillageKit.FLOOR_HEIGHT, walls.y + WALL_FACE * 2.0)
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.position.y = box.size.y / 2.0
	var body := StaticBody3D.new()
	body.name = "Walls"
	body.add_child(shape)
	add_child(body)


# --- O que é do morador ------------------------------------------------------

func _build_resident() -> void:
	_build_sign()
	_build_plaque()
	_build_lamps()
	_build_door_snow()
	build_portal()
	if installable:
		portal.hand_point.position = Vector3(HANDLE.x, HANDLE.y, HANDLE.z - PORTAL_FROM_WALL)
		_lit = portal.get_state() == GamePortal.State.READY


## O portal sai da cena na hora (e não no fim do quadro): a busca e os amigos perguntam ao
## grupo dele, e o jogo novo não pode ter o vizinho antigo na mesma porta.
func _clear_resident() -> void:
	for node: Node in _resident_nodes + ([portal] if portal != null else []):
		remove_child(node)
		node.queue_free()
	if portal != null:
		portal.charge_changed.disconnect(_on_portal_charge)
		portal.state_changed.disconnect(_on_portal_state)
	portal = null
	_cover = null
	_charge = 0.0
	_resident_nodes.clear()
	_name_labels.clear()
	_lights.clear()
	_door_snow.clear()
	if installable:
		_lit = true  # a casa de cenário parece habitada


func _own(node: Node3D) -> void:
	add_child(node)
	_resident_nodes.append(node)


## Uma peça do morador. A miúda some de longe, como as do lote da vila, e não entra em sombras.
func _own_mesh(mesh: Mesh, place: Transform3D, material: Material = null) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.transform = place
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var reach: Vector3 = mesh.get_aabb().size * place.basis.get_scale()
	if reach[reach.max_axis_index()] < VillageKit.DETAIL_SIZE:
		node.visibility_range_end = VillageKit.DETAIL_RANGE
	_own(node)
	return node


func _build_sign() -> void:
	var wall := Transform3D(Basis.IDENTITY, Vector3(_sign_x, 0.0, walls.y / 2.0))
	_own_mesh(_sign_mesh(), wall)
	var middle := wall * Transform3D(Basis.IDENTITY, _sign_center())
	# Ela avança sobre a rua: a câmera de trás e a ficha do amigo não entram nela.
	var block := CameraBlock.make_body("SignCameraBlock")
	var shape := CollisionShape3D.new()
	var board := BoxShape3D.new()
	board.size = Vector3(0.12, COVER_SIZE.y + FRAME * 2.0, COVER_SIZE.x + FRAME * 2.0)
	shape.shape = board
	block.add_child(shape)
	block.transform = middle
	_own(block)
	_cover_material = ShaderMaterial.new()
	_cover_material.shader = SIGN_SHADER
	_cover = _own_mesh(_cover_mesh(), middle, _cover_material)
	_cover.name = "Cover"
	_cover.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cover.visible = false
	# Sem a capa ainda (ou jogo sem capa): o nome, dos dois lados da madeira.
	for turn: float in [-PI / 2.0, PI / 2.0]:
		_add_name(middle * Transform3D(Basis(Vector3.UP, turn), Vector3(signf(turn) * 0.05, 0.0, 0.0)), COVER_SIZE * 0.9)

	var art := GameArt.get_art(game.app_id)
	if art != null:
		_on_art_ready(game.app_id, art)


func _on_art_ready(app_id: int, texture: Texture2D) -> void:
	if game == null or app_id != game.app_id:
		return
	_cover_material.set_shader_parameter("art", texture)
	_cover.visible = true
	for label: Label3D in _name_labels:
		label.visible = label.name == &"PlaqueName"


## A placa em cima da porta: o logo do jogo ou, sem logo, o nome escrito.
func _build_plaque() -> void:
	var spot := Transform3D(Basis.IDENTITY, Vector3(_door_x, PLAQUE_Y, walls.y / 2.0))
	_own_mesh(_plaque_mesh(), spot)
	var front := spot * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.205))
	_logo_material = StandardMaterial3D.new()
	var logo := GameArt.get_logo(game.app_id)
	if logo == null:
		_add_name(front, PLAQUE_TEXT_SIZE).name = "PlaqueName"
		return
	_logo_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_logo_material.albedo_texture = logo
	_logo_material.albedo_color = Color(0.5, 0.5, 0.5)
	_logo_material.emission_enabled = true
	_logo_material.emission = Color.WHITE
	_logo_material.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	_logo_material.emission_texture = logo
	var quad := QuadMesh.new()
	var logo_size := Vector2(logo.get_size())
	quad.size = logo_size * minf(PLAQUE_TEXT_SIZE.x / logo_size.x, PLAQUE_TEXT_SIZE.y / logo_size.y)
	var plate := _own_mesh(quad, front, _logo_material)
	plate.name = "Logo"
	plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## O nome do jogo escrito, no maior tamanho que cabe em "space" (m).
func _add_name(place: Transform3D, space: Vector2) -> Label3D:
	var label := Label3D.new()
	label.text = game.name
	label.font = HubFonts.SIGN
	label.font_size = NAME_FONT_SIZE
	label.outline_size = 0
	label.double_sided = false
	label.shaded = true
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	label.line_spacing = -12.0
	label.transform = place
	# Letra menor = mais letras por linha: diminui até o texto quebrado caber na altura.
	var pixel := space.y / NAME_FONT_SIZE
	while pixel > 0.0008:
		var text_size := HubFonts.SIGN.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_CENTER,
				space.x / pixel, NAME_FONT_SIZE) * pixel
		if text_size.x <= space.x and text_size.y <= space.y:
			break
		pixel *= 0.94
	label.pixel_size = pixel
	label.width = space.x / pixel
	label.visibility_range_end = VillageKit.DETAIL_RANGE
	_own(label)
	_name_labels.append(label)
	return label


## Os dois lampiões: um ao lado da porta, do lado que não tem a tabuleta, e um em cima
## dela. Sem sombra: são muitos na rua, e a luz deles é curta.
func _build_lamps() -> void:
	var wall := walls.y / 2.0
	var sign_lamp := Vector3(_sign_x, _sign_center().y + COVER_SIZE.y / 2.0 + 0.85, wall + 0.55)
	for hook: Vector3 in [_door_lamp, sign_lamp]:
		var place := Transform3D(Basis.from_scale(Vector3.ONE * LAMP_SCALE), hook)
		_own_mesh(VillageKit.lantern(), place)
		var arm := hook.z - wall + 0.04
		_own_mesh(_arm_mesh(), Transform3D(Basis.from_scale(Vector3(1.0, 1.0, arm)), Vector3(hook.x, hook.y, wall)))
		_own_mesh(TrailModels.mesh("lookout/lantern", "glass"), place, _lamp_material).cast_shadow = \
				GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var light := OmniLight3D.new()
		light.light_color = LIGHT_COLOR
		light.omni_range = LIGHT_RANGE
		light.omni_attenuation = 1.3
		light.shadow_enabled = false
		light.distance_fade_enabled = true
		light.distance_fade_begin = LIGHT_FADE_BEGIN
		light.distance_fade_length = LIGHT_FADE_LENGTH
		# Um pouco para fora: colada na parede, ela queimaria a pedra num ponto só.
		light.position = hook + Vector3(0.0, -0.38, 0.35)
		_own(light)
		_lights.append(light)


## A neve que ninguém varreu: um monte na porta e um friso em cima da tabuleta.
func _build_door_snow() -> void:
	var wall := walls.y / 2.0
	_door_snow = [_own_mesh(VillageKit.mound(), Transform3D(Basis.from_scale(DOOR_SNOW), Vector3(_door_x, 0.0, wall + 0.3))),
			_own_mesh(VillageKit.mound(), Transform3D(Basis.from_scale(Vector3(0.09, 0.09, COVER_SIZE.x / 2.0 + FRAME)),
			Vector3(_sign_x, _sign_top(), wall + _sign_center().z)))]


# --- A fumaça ----------------------------------------------------------------

func _build_smoke(top: Vector3) -> void:
	var puff := GradientTexture2D.new()
	puff.gradient = Gradient.new()
	puff.gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	puff.gradient.colors = PackedColorArray([Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.2), Color(1, 1, 1, 0.0)])
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(1.0, 0.5)
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = puff

	var motion := ParticleProcessMaterial.new()
	motion.direction = Vector3(0.15, 1.0, 0.0)
	motion.spread = 6.0
	motion.initial_velocity_min = 0.7
	motion.initial_velocity_max = 1.0
	motion.gravity = Vector3(0.12, 0.04, 0.0)
	motion.angle_max = 360.0
	var grow := CurveTexture.new()
	grow.curve = Curve.new()
	grow.curve.max_value = 4.0
	grow.curve.add_point(Vector2(0.0, 0.4))
	grow.curve.add_point(Vector2(1.0, 3.0))
	motion.scale_curve = grow
	var fade := GradientTexture1D.new()
	fade.gradient = Gradient.new()
	fade.gradient.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
	fade.gradient.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.7), Color(1, 1, 1, 0)])
	motion.color_ramp = fade

	_smoke = GPUParticles3D.new()
	_smoke.name = "Smoke"
	_smoke.amount = 36
	_smoke.lifetime = SMOKE_SECONDS
	# A casa que aparece acesa já tem a fumaça inteira.
	_smoke.preprocess = SMOKE_SECONDS
	_smoke.process_material = motion
	var quad := QuadMesh.new()
	_smoke.draw_pass_1 = quad
	_smoke.material_override = material
	_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_smoke.visibility_range_end = 90.0
	_smoke.visibility_aabb = AABB(Vector3(-3.0, -1.0, -3.0), Vector3(10.0, 13.0, 6.0))
	_smoke.position = top
	add_child(_smoke)


## O estalo do fogo, do lado de dentro da parede da frente.
func _build_hearth() -> void:
	_hearth = AmbientEmitter.new()
	_hearth.name = "Hearth"
	_hearth.loop_stream = HEARTH_SOUND
	_hearth.volume_db = HEARTH_VOLUME
	_hearth.unit_size = 2.0
	_hearth.max_distance = HEARTH_REACH
	_hearth.position = Vector3(_door_x, 1.2, walls.y / 2.0)
	add_child(_hearth)


# --- As malhas feitas em código, uma vez para todas as casas -----------------

## O meio da capa, a partir do pé da parede.
static func _sign_center() -> Vector3:
	return Vector3(0.0, SIGN_BOTTOM + FRAME + COVER_SIZE.y / 2.0, SIGN_FROM_WALL + FRAME + COVER_SIZE.x / 2.0)


## O alto da tabuleta, onde a neve se junta.
static func _sign_top() -> float:
	return _sign_center().y + COVER_SIZE.y / 2.0 + FRAME - 0.01


## A madeira da tabuleta com a moldura e, em ferro, o braço que a segura.
static func _sign_mesh() -> Mesh:
	if not _shared_meshes.has(&"sign"):
		var center := _sign_center()
		var board := Vector3(0.07, COVER_SIZE.y + FRAME * 2.0, COVER_SIZE.x + FRAME * 2.0)
		var wood: Array[AABB] = [VillageKit.box(center, board)]
		for side: float in [-1.0, 1.0]:
			wood.append(VillageKit.box(center + Vector3(0.0, side * (COVER_SIZE.y + FRAME) / 2.0, 0.0), Vector3(0.12, FRAME, board.z)))
			wood.append(VillageKit.box(center + Vector3(0.0, 0.0, side * (COVER_SIZE.x + FRAME) / 2.0), Vector3(0.12, COVER_SIZE.y, FRAME)))
		var top := center.y + board.y / 2.0
		var iron: Array[AABB] = [VillageKit.box(Vector3(0.0, top + 0.10, center.z / 2.0 + 0.2), Vector3(0.045, 0.045, center.z + 0.4))]
		for side: float in [-1.0, 1.0]:
			iron.append(VillageKit.box(Vector3(0.0, top + 0.05, center.z + side * 0.28), Vector3(0.02, 0.1, 0.02)))
		_shared_meshes[&"sign"] = VillageKit.boxes([[_sign_wood(), wood], [VillageKit.iron_material(), iron]])
	return _shared_meshes[&"sign"]


static func _plaque_mesh() -> Mesh:
	if not _shared_meshes.has(&"plaque"):
		var wood: Array[AABB] = [VillageKit.box(Vector3(0.0, 0.0, 0.16), Vector3(PLAQUE_SIZE.x, PLAQUE_SIZE.y, 0.08))]
		for side: float in [-1.0, 1.0]:
			wood.append(VillageKit.box(Vector3(0.0, side * (PLAQUE_SIZE.y - 0.05) / 2.0, 0.17), Vector3(PLAQUE_SIZE.x, 0.05, 0.10)))
			wood.append(VillageKit.box(Vector3(side * (PLAQUE_SIZE.x - 0.05) / 2.0, 0.0, 0.17), Vector3(0.05, PLAQUE_SIZE.y - 0.1, 0.10)))
		_shared_meshes[&"plaque"] = VillageKit.boxes([[_sign_wood(), wood]])
	return _shared_meshes[&"plaque"]


## Um braço de ferro de 1 m para a frente (quem usa encurta).
static func _arm_mesh() -> Mesh:
	if not _shared_meshes.has(&"arm"):
		_shared_meshes[&"arm"] = VillageKit.boxes([[VillageKit.iron_material(), [VillageKit.box(Vector3(0.0, 0.0, 0.5), Vector3(0.045, 0.045, 1.0))]]])
	return _shared_meshes[&"arm"]


## A capa nos dois lados da tabuleta, numa malha só.
static func _cover_mesh() -> Mesh:
	if not _shared_meshes.has(&"cover"):
		var quad := QuadMesh.new()
		quad.size = COVER_SIZE
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for side: float in [-1.0, 1.0]:
			tool.append_from(quad, 0, Transform3D(Basis(Vector3.UP, side * PI / 2.0), Vector3(side * 0.045, 0.0, 0.0)))
		_shared_meshes[&"cover"] = tool.commit()
	return _shared_meshes[&"cover"]


static func _sign_wood() -> Material:
	return CityDecor.pbr_material("Wood049", 0.9, SIGN_WOOD_TINT)
