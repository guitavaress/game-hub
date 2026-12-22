extends SceneTree
## Gera profiles/homes/cabana.tres (Fase 13.12) pela própria Godot, do zero,
## e põe a cabana no fim da lista "homes" do profiles/home_catalog.tres (o loft
## continua o primeiro, o padrão). Pode rodar de novo: a cabana antiga do
## catálogo é trocada pela nova.
##
##   godot --headless --path . -s res://tools/gerar_cabana.gd
##
## O script é a fonte da cabana: um ajuste vem para cá e o .tres é regravado
## (na 23.2 ele recebeu os valores afinados na 17.9.2, que tinham ido só para o
## .tres, e o endereço "trilha").

const CABIN_PATH: String = "res://profiles/homes/cabana.tres"
const CATALOG_PATH: String = "res://profiles/home_catalog.tres"
const CABIN_ID: String = "cabana"


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var cabin := HomeProfile.new()
	cabin.id = CABIN_ID
	cabin.display_name = "Cabana"
	# A cabana mora no pé da trilha da montanha, na neve (23.2); sem montanha,
	# a cidade a põe na torre.
	cabin.address = "trilha"
	# Piso de tábuas escuras; teto de tábuas mais claras; paredes de tora (as
	# três comuns aceitam a cor escolhida: viram toras pintadas); vigas de madeira.
	cabin.floor = _surface("wood", Color(0.23, 0.16, 0.11), 0.55, true)
	cabin.ceiling = _surface("wood", Color(0.3, 0.22, 0.16), 0.7, true)
	cabin.feature_wall = _surface("wood", Color(0.4, 0.3, 0.22), 0.75, true, false, true)
	cabin.walls = _surface("wood", Color(0.4, 0.3, 0.22), 0.75, true, true, true)
	cabin.skirting = _surface("wood", Color(0.2, 0.12, 0.07), 0.7)
	cabin.beams = _surface("wood", Color(0.22, 0.15, 0.1), 0.75)
	# Luz quente de lampião (17.9.2: o aconchego do loft); de noite, o ambiente
	# frio da neve lá fora; de dia, a luz da janela manda.
	cabin.lamp_color = Color(1.0, 0.68, 0.38)
	cabin.lamp_energy = 2.4
	cabin.background_color = Color(0.01, 0.012, 0.01)
	# A força é a da sonda da sala (23.5.2, medida com tools/medir_sonda.gd):
	# perto da claridade de antes, agora com a cor do tema e sem a luz do céu.
	cabin.ambient_night_color = Color(0.3, 0.34, 0.44)
	cabin.ambient_night_energy = 0.9
	cabin.ambient_day_color = Color(0.62, 0.64, 0.66)
	cabin.ambient_day_energy = 2.5
	cabin.daylight_color = Color(0.86, 0.9, 0.98)
	cabin.daylight_energy = 3.0
	cabin.sun_color = Color(1.0, 0.95, 0.86)
	cabin.sun_energy = 8.0
	cabin.sun_bounce = 0.4
	# 23.5.1: as luminárias de dia acima das da noite (Home.LAMP_NIGHT_SCALE):
	# a sala mais clara faz o olho abrir menos, e a janela das 13h não estoura.
	cabin.lamp_day_scale = 0.9
	# A janela é um retrato do mundo (17.9.2), como a do loft, olhando mais
	# para cima e mais perto (a cabana fica no nível do chão).
	cabin.window_shader = "res://worlds/home/home_window.gdshader"
	cabin.window_view_zoom = 1.8
	cabin.window_view_pitch_degrees = 3.0
	cabin.window_frame = _surface("wood", Color(0.25, 0.16, 0.09), 0.7)
	cabin.window_sill = _surface("wood", Color(0.3, 0.2, 0.12), 0.6)
	cabin.door = _surface("wood", Color(0.3, 0.18, 0.1), 0.6)
	cabin.door_frame = _surface("wood", Color(0.2, 0.12, 0.07), 0.7)
	var iron := _surface("metal", Color(0.12, 0.11, 0.1), 0.55)
	cabin.door_handle = iron
	# Néon âmbar e fraco (o usuário ainda pode trocar a cor).
	cabin.neon_color = Color(1.0, 0.6, 0.22)
	cabin.neon_energy = 1.8
	cabin.neon_light_energy = 0.14
	cabin.decor_script = "res://worlds/home/themes/cabin_decor.gd"
	cabin.footstep = "wood"
	_save(cabin, CABIN_PATH)

	var catalog: HomeCatalog = load(CATALOG_PATH)
	var saved: HomeProfile = ResourceLoader.load(CABIN_PATH, "", ResourceLoader.CACHE_MODE_REPLACE)
	for old in catalog.homes.duplicate():
		if old.id == CABIN_ID:
			catalog.homes.erase(old)
	catalog.homes.append(saved)
	_save(catalog, CATALOG_PATH)
	print("Cabana gravada; o catálogo tem %d temas." % catalog.homes.size())
	quit()


func _surface(kind: String, color: Color, roughness: float = 0.5, planks: bool = false,
		paintable: bool = false, logs: bool = false) -> HomeSurface:
	var surface := HomeSurface.new()
	surface.kind = kind
	surface.color = color
	surface.roughness = roughness
	surface.planks = planks
	surface.paintable = paintable
	surface.logs = logs
	return surface


func _save(resource: Resource, path: String) -> void:
	var error := ResourceSaver.save(resource, path)
	if error != OK:
		push_error("Não consegui gravar %s (erro %d)." % [path, error])
