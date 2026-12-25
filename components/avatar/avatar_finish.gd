class_name AvatarFinish
extends RefCounted
## OS ACABAMENTOS de um avatar (Fase 25.10): neon, ouro, argila e contorno de desenho, por
## cima de qualquer modelo. O número é o AvatarSpec.finish: contrato de rede, não muda nunca.
##
## O material original do modelo nunca é tocado: o acabamento é uma troca na MeshInstance3D
## (o "surface override"), superfície por superfície, que lê a pintura e o recorte do
## original. Tirar a troca devolve o avatar exatamente como era.

const NONE: int = 0
const NEON: int = 1
const GOLD: int = 2
const CLAY: int = 3
const TOON: int = 4
## O nome de cada um para mostrar, na ordem dos números.
const NAMES: Array[String] = ["Nenhum", "Neon", "Ouro", "Argila", "Desenho"]

## A borda acesa do Clássico: a cor de quem não tem cor (a mesma do shader) e a força.
const NEON_PLAIN: Color = Color(0.25, 0.88, 1.0)
const NEON_STRENGTH: float = 1.6

const MATTER_SHADER: Shader = preload("res://components/avatar/avatar_finish.gdshader")
const TOON_SHADER: Shader = preload("res://components/avatar/avatar_finish_toon.gdshader")
const GLASS_SHADER: Shader = preload("res://components/avatar/avatar_finish_glass.gdshader")
const OUTLINE_SHADER: Shader = preload("res://components/avatar/avatar_finish_outline.gdshader")

static var _warm: Node3D


## PREPARA OS SHADERS, uma vez, antes da primeira troca (o primeiro corpo chama, ainda debaixo
## da tela de abertura). A Godot só compila um shader quando uma malha o usa: num PC que nunca o
## viu, a troca parava a tela por 1,5 s. Com uma malha escondida, ela compila em segundo plano.
static func warm_up() -> void:
	if _warm != null:
		return
	_warm = Node3D.new()
	_warm.name = "AvatarFinishWarmUp"
	_warm.visible = false
	var solid := StandardMaterial3D.new()
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for material: ShaderMaterial in [make(solid, NEON), make(solid, TOON), make(glass, NEON)]:
		var mesh := MeshInstance3D.new()
		mesh.mesh = QuadMesh.new()
		mesh.material_override = material
		_warm.add_child(mesh)
	(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_warm)


## Veste as superfícies da malha de agora, ou as devolve ao original (0). Quem troca a malha
## chama de novo: a malha sem cabeça tem outras superfícies. A "palette" é a do Clássico, que
## não tem imagem: o original dele é ela, por cima da malha inteira. O "painted" é o do montado
## (AvatarModel.painted): o original de cada superfície é a cópia com as cores deste corpo.
static func wear(mesh: MeshInstance3D, finish: int, palette: ShaderMaterial = null, simple: bool = false,
		painted: Dictionary[Material, ShaderMaterial] = {}) -> void:
	for surface in mesh.get_surface_override_material_count():
		var own: Material = mesh.mesh.surface_get_material(surface)
		own = painted.get(own)
		var original: Material = palette if palette != null else own if own != null else mesh.mesh.surface_get_material(surface)
		var dressed: Material = make(original, finish, simple)
		mesh.set_surface_override_material(surface, dressed if dressed != null else own)
	if palette != null:
		mesh.material_override = palette if finish == NONE else null


## O material com este acabamento, ou null (0, um número estranho ou um original que ele não
## sabe ler: nesses casos fica o original). O "simple", da Leve, não tem o relevo da pintura.
static func make(original: Material, finish: int, simple: bool = false) -> ShaderMaterial:
	if finish <= NONE or finish > TOON:
		return null
	var material := ShaderMaterial.new()
	material.shader = TOON_SHADER if finish == TOON else MATTER_SHADER
	if original is ShaderMaterial and (original as ShaderMaterial).shader == AvatarBody.PALETTE_SHADER:
		material.set_shader_parameter("zones", true)
		for parameter: String in ["zone_limits", "skin_color", "eyes_color", "hair_color", "shirt_color", "pants_color"]:
			material.set_shader_parameter(parameter, (original as ShaderMaterial).get_shader_parameter(parameter))
	elif original != null and original.has_meta(AvatarBuilder.BUILT):
		material.set_shader_parameter("built", true)
		var values: Dictionary = original.get_meta(AvatarBuilder.BUILT)
		for parameter: String in values:
			material.set_shader_parameter(parameter, values[parameter])
		if original.get_meta(AvatarBuilder.PIECE) in [&"hair", &"eyebrows", &"far_hair"]:
			material.set_shader_parameter("cut", 0.5)
	elif original is BaseMaterial3D:
		var base := original as BaseMaterial3D
		material.set_shader_parameter("paint", base.albedo_texture)
		material.set_shader_parameter("tint", base.albedo_color)
		if base.normal_enabled:
			material.set_shader_parameter("relief_map", base.normal_texture)
		match base.transparency:
			BaseMaterial3D.TRANSPARENCY_ALPHA, BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS:
				material.shader = GLASS_SHADER
			BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
				material.set_shader_parameter("cut", base.alpha_scissor_threshold)
			BaseMaterial3D.TRANSPARENCY_ALPHA_HASH:
				material.set_shader_parameter("cut", 0.5)
	else:
		return null
	var is_built: bool = material.get_shader_parameter("built") == true
	var lit := finish == NEON and original is ShaderMaterial and not is_built
	if material.shader != TOON_SHADER:
		material.set_shader_parameter("finish", finish)
	if material.shader == TOON_SHADER or lit:
		var line := ShaderMaterial.new()
		line.shader = OUTLINE_SHADER
		for parameter: String in ["paint", "tint", "cut"]:
			line.set_shader_parameter(parameter, material.get_shader_parameter(parameter))
		if is_built:
			line.set_shader_parameter("built", true)
			var values: Dictionary = original.get_meta(AvatarBuilder.BUILT)
			for parameter: String in values:
				line.set_shader_parameter(parameter, values[parameter])
		if lit:
			var shirt: Color = material.get_shader_parameter("shirt_color")
			line.set_shader_parameter("line_color", Color.from_hsv(shirt.h, 0.9, 1.0) if shirt.s > 0.25 else NEON_PLAIN)
			line.set_shader_parameter("strength", NEON_STRENGTH)
		material.next_pass = line
	material.set_shader_parameter("detail", not simple)
	return material
