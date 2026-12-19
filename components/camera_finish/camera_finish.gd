class_name CameraFinish
extends CanvasLayer
## O acabamento de câmera (Fase 22.4): vinheta, grão animado e franja de cor
## leves por cima do 3D, para a imagem parecer filmada (camera_finish.gdshader).
##
## É uma camada de tela inteira, ABAIXO do HUD (camada 1) e de tudo o que é
## interface (a luneta 4, o mapa 38, a busca 40, a pausa 50, o ScreenFade 100):
## o texto fica nítido, sem grão nem vinheta. Fica também abaixo da tela padrão
## (camada 0), onde mora qualquer Control solto na janela.
##
## Quando aparece: só com a luz de cinema (GraphicsQuality.cinema_light: Alta e
## Média) e a opção "Efeito de câmera" ligada (AppConfig.get_camera_effect).
## Escondida, a camada não desenha nada e não custa nada.
##
## Dois jeitos de usar:
##   - follow_config = true (padrão; o jogador): segue o AppConfig sozinho e
##     troca na hora quando a qualidade ou a opção mudam no menu. Some também
##     com o hub dormindo (um jogo aberto): o grão usa o TIME, e um shader com
##     TIME faria a Godot redesenhar a janela coberta sem parar;
##   - follow_config = false (a ferramenta de captura): quem criou chama
##     apply(qualidade, ligado) com a qualidade e a opção da captura.

## A camada: abaixo da tela padrão (0) e do HUD (1). Não use número >= 1.
const LAYER: int = -1
const SHADER: Shader = preload("res://components/camera_finish/camera_finish.gdshader")

## true: segue o AppConfig e o sono do hub sozinho. Mude antes de entrar na árvore.
var follow_config: bool = true

## A tela inteira com o shader.
var _screen: ColorRect
## O que a qualidade e a opção pedem (o sono do hub é conferido à parte).
var _wanted: bool = false


func _ready() -> void:
	layer = LAYER
	_screen = ColorRect.new()
	_screen.name = "Acabamento"
	# Só desenha: os cliques passam direto para o mundo e para as telas 3D.
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var material := ShaderMaterial.new()
	material.shader = SHADER
	_screen.material = material
	add_child(_screen)
	if follow_config:
		# O menu pausa a árvore: a camada segue o sono do hub mesmo assim.
		process_mode = Node.PROCESS_MODE_ALWAYS
		AppConfig.settings_changed.connect(_on_settings_changed)
		apply(AppConfig.get_quality(), AppConfig.get_camera_effect())
	else:
		set_process(false)
		visible = _wanted


## O acabamento aparece com esta qualidade e esta opção? (Alta ou Média, e ligado.)
static func is_wanted(level: String, enabled: bool) -> bool:
	return enabled and GraphicsQuality.cinema_light(level)


## Mostra ou esconde pela qualidade e pela opção.
func apply(level: String, enabled: bool) -> void:
	_wanted = is_wanted(level, enabled)
	_update_visible()


## O acabamento está na tela? (para o teste)
func is_shown() -> bool:
	return visible


func _on_settings_changed(section: String, key: String) -> void:
	if section == "video" and (key == "quality" or key == "camera_effect"):
		apply(AppConfig.get_quality(), AppConfig.get_camera_effect())


## O hub dorme por vários caminhos (a porta de um jogo, um jogo aberto por
## fora, um app da mesa): pergunta-se ao próprio estado, a cada quadro (é só
## um bool), e não a cada caminho.
func _process(_delta: float) -> void:
	_update_visible()


func _update_visible() -> void:
	var show := _wanted
	if follow_config and HubWindow.is_sleeping:
		show = false
	if visible != show:
		visible = show
