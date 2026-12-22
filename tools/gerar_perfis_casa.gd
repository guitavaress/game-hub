extends SceneTree
## Gera profiles/homes/loft.tres (o tema loft) pela própria Godot, para não
## errar um dígito de cor à mão (como na Fase 7.1).
##
##   godot --headless --path . -s res://tools/gerar_perfis_casa.gd
##
## História: na 13.1 este script lia as constantes do home.gd de antes da 13.2
## e também gravava o catálogo. Depois, o loft foi afinado no inspetor (17.2 e
## 17.9.1) sem passar por aqui, e as constantes saíram do home.gd. Na 23.2 o
## script volta a ser a fonte do loft: os valores abaixo são os do loft.tres de
## então, mais o endereço ("torre"). Ele não grava mais o catálogo
## (profiles/home_catalog.tres), que guarda também a cabana e as disposições.

const LOFT_PATH: String = "res://profiles/homes/loft.tres"


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var loft := HomeProfile.new()
	loft.id = "loft"
	loft.display_name = "Loft"
	# O loft mora no alto da torre da praça (23.2).
	loft.address = "torre"
	# Piso de tábuas; teto de concreto escuro; tijolo aparente na parede da
	# janela; reboco nas outras (aceita a cor escolhida); vigas de aço.
	loft.floor = _surface("wood", Color(0.32, 0.2, 0.12), "", 1.0, 0.32, true)
	loft.ceiling = _surface("pbr", Color(0.16, 0.16, 0.18), "Concrete048", 4.0)
	loft.feature_wall = _surface("pbr", Color(0.82, 0.62, 0.5), "Bricks097", 1.6)
	loft.walls = _surface("pbr", Color(0.66, 0.58, 0.48), "Concrete048", 3.0, 0.5, false, true)
	loft.skirting = _surface("matte", Color(0.12, 0.1, 0.09), "", 1.0, 0.6)
	loft.beams = _surface("metal", Color(0.09, 0.09, 0.1), "", 1.0, 0.55)
	# A luz (17.2 e 17.9.1): pendentes quentes e fortes; de dia, a janela manda.
	loft.lamp_color = Color(1.0, 0.7, 0.42)
	loft.lamp_energy = 7.0
	loft.background_color = Color(0.015, 0.015, 0.02)
	# A força é a da sonda da sala (23.5.2, medida com tools/medir_sonda.gd):
	# perto da claridade de antes, agora com a cor do tema e sem a luz do céu.
	loft.ambient_night_color = Color(0.3, 0.36, 0.48)
	loft.ambient_night_energy = 0.9
	loft.ambient_day_color = Color(0.62, 0.64, 0.68)
	loft.ambient_day_energy = 3.0
	loft.daylight_color = Color(0.86, 0.9, 0.98)
	loft.daylight_energy = 3.0
	loft.sun_color = Color(1.0, 0.95, 0.86)
	loft.sun_energy = 8.0
	loft.sun_bounce = 0.4
	# 23.5.1: as luminárias de dia acima das da noite (Home.LAMP_NIGHT_SCALE):
	# a sala mais clara faz o olho abrir menos, e a janela das 13h não estoura.
	loft.lamp_day_scale = 0.9
	loft.window_shader = "res://worlds/home/home_window.gdshader"
	loft.window_view_zoom = 1.0
	loft.window_view_pitch_degrees = 0.0
	loft.window_frame = _surface("metal", Color(0.09, 0.09, 0.1), "", 1.0, 0.5)
	loft.window_sill = _surface("pbr", Color(0.7, 0.7, 0.7), "Concrete034", 1.5)
	loft.door = _surface("wood", Color(0.2, 0.12, 0.07), "", 1.0, 0.45)
	loft.door_frame = _surface("matte", Color(0.1, 0.08, 0.07), "", 1.0, 0.5)
	loft.door_handle = _surface("metal", Color(0.75, 0.62, 0.35), "", 1.0, 0.3)
	loft.neon_color = Color(0.95, 0.25, 0.8)
	loft.neon_energy = 4.0
	loft.neon_light_energy = 0.45
	loft.decor_script = "res://worlds/home/themes/loft_decor.gd"
	loft.footstep = "wood"
	_save(loft, LOFT_PATH)
	print("Loft gravado.")
	quit()


func _surface(kind: String, color: Color, folder: String = "", meters: float = 1.0,
		roughness: float = 0.5, planks: bool = false, paintable: bool = false) -> HomeSurface:
	var surface := HomeSurface.new()
	surface.kind = kind
	surface.color = color
	surface.folder = folder
	surface.meters = meters
	surface.roughness = roughness
	surface.planks = planks
	surface.paintable = paintable
	return surface


func _save(resource: Resource, path: String) -> void:
	var error := ResourceSaver.save(resource, path)
	if error != OK:
		push_error("Não consegui gravar %s (erro %d)." % [path, error])
