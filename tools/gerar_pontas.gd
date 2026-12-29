extends SceneTree
## Gera as cinco pontas do centro como dado (Fase 28.1): profiles/tips/<id>.tres, e a
## lista delas no profiles/world_profile.tres.
##
## Rodar à mão:
##   godot --headless --path . -s res://tools/gerar_pontas.gd
##   godot --headless --path . -s res://tools/gerar_pontas.gd -- --refazer
##
## Sem argumento, só grava a ponta que ainda NÃO existe: um .tres que já existe pode ter
## sido afinado no Inspector. Com --refazer, regrava os cinco com os valores daqui, dentro
## do mesmo recurso: o uid:// do arquivo não muda.
##
## A ordem é a do relógio, a partir do norte. As categorias seguem a ROADMAP (itens 14 a 18).

const FOLDER: String = "res://profiles/tips"
const WORLD: String = "res://profiles/world_profile.tres"
const TIPS: Array[Dictionary] = [
	{"id": "vila", "name": "Vila", "heading": 0.0, "categories": ["rpg"]},
	{"id": "mata", "name": "Mata", "heading": 72.0, "categories": ["aventura", "sobrevivencia"]},
	{"id": "galpoes", "name": "Galpões", "heading": 144.0, "categories": ["acao", "esportes"]},
	{"id": "torres", "name": "Torres", "heading": 216.0, "categories": ["estrategia", "simulacao"]},
	{"id": "sobrados", "name": "Sobrados", "heading": 288.0, "categories": ["casual", "cartas", "outros"]},
]


func _initialize() -> void:
	var again: bool = "--refazer" in OS.get_cmdline_user_args()
	var error: int = DirAccess.make_dir_recursive_absolute(FOLDER)
	var tips: Array[TipSpec] = []
	for data: Dictionary in TIPS:
		var path: String = "%s/%s.tres" % [FOLDER, data["id"]]
		var is_new: bool = not FileAccess.file_exists(path)
		if error == OK and (is_new or again):
			var tip: TipSpec = TipSpec.new() if is_new else load(path) as TipSpec
			tip.id = data["id"]
			tip.display_name = data["name"]
			tip.heading = data["heading"]
			tip.categories.assign(data["categories"])
			tip.arch = StringName("arch_%s" % data["id"])
			error = ResourceSaver.save(tip, path)
			print("Gravado: %s (resultado %d)" % [path, error])
		tips.append(load(path) as TipSpec)
	var world: WorldProfile = load(WORLD) as WorldProfile
	if error == OK and world.tips != tips:
		world.tips = tips
		error = ResourceSaver.save(world, WORLD)
		print("Ligado: %s lista as pontas (resultado %d)" % [WORLD, error])
	if error != OK:
		push_error("Não consegui gravar as pontas (erro %d)." % error)
	quit(0 if error == OK else 1)
