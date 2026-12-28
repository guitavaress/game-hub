class_name PortalShell
extends Node3D
## O "INVÓLUCRO" da porta de um jogo (Fase 7.4): o que se vê em volta do
## GamePortal. Hoje, na cidade, é um prédio (CityBuilding); pode ser um arco
## de pedra (ArchShell) e, no futuro, um boxe de corrida ou uma caverna.
##
## A casca cuida só da aparência. Toda a lógica de abrir o jogo continua no
## GamePortal, que não sabe em que casca está (regra 3 do AGENTS.md).
##
## Convenção: a casca ocupa "size" (largura, altura, profundidade) centrada na
## origem, e a FRENTE fica na face +Z (em z = size.z / 2). É ali que fica a
## porta. Para virar a casca, gire este nó.
##
## Quem cria a casca preenche "game", "category_id", "accent_color" e "size"
## ANTES de adicioná-la à cena; no _ready, cada casca monta a sua aparência e
## chama build_portal().

const PORTAL_SCENE: PackedScene = preload("res://components/game_portal/game_portal.tscn")
## Onde o som do bairro fica, em relação à porta: um pouco acima e à frente.
const AMBIENCE_OFFSET: Vector3 = Vector3(0.0, 2.0, 0.5)

## O jogo desta porta.
var game: SteamGame
## Espaço que a casca ocupa (largura, altura, profundidade), em metros.
var size: Vector3 = Vector3(10.0, 14.0, 10.0)
## Cor do bairro (tom discreto).
var accent_color: Color = Color.GRAY
## Categoria do jogo: dá a cor de néon e o som ambiente da porta.
var category_id: String = ""
## A porta aceita um jogo que não está no disco (veja GamePortal.installable)?
var installable: bool = false
## O GamePortal criado por build_portal().
var portal: GamePortal = null


## Cor viva do néon do bairro (a mesma dos letreiros, da mira e das telas).
func neon_color() -> Color:
	if not category_id.is_empty():
		return GameCategories.get_neon_color(category_id)
	return Color.from_hsv(accent_color.h, 0.7, 1.0)


## Onde fica a porta, no espaço da casca (origem no chão, +Z para fora).
## Padrão: no meio da frente. Uma casca pode trocar.
func portal_position() -> Vector3:
	return Vector3(0.0, 0.0, size.z / 2.0)


## Tamanho do alvo "olhável": olhar para ele mostra o nome do jogo no HUD.
## Padrão: a frente inteira. Uma casca pode trocar.
func portal_look_size() -> Vector3:
	return Vector3(size.x, size.y, 1.0)


## A altura do piso em frente à porta (m), onde os amigos pisam. Padrão: a calçada do
## quarteirão (CityDecor.add_block_ground). Uma casca pode trocar.
func portal_floor() -> float:
	return 0.04


## O pedaço de parede livre, ao lado da porta, onde cabe o RASTRO (os retratos de quem jogou
## há pouco, FriendTrace), no espaço do portal: x e y dizem onde, e o z é a face da parede. Nada
## pode entrar nele: janela, batente, lampião, viga. O meio fica na altura dos olhos (1,6 m).
## Com 0,8 m de largura os três formam um triângulo; com 0,4 m, uma coluna de 1,4 m.
## Prefira o lado esquerdo de quem olha: o primeiro amigo que joga fica em pé no direito.
## Padrão: sem lugar, sem rastro.
func portal_trace() -> AABB:
	return AABB()


## A porta está carregando (ratio 0..1; 0 = parada). Cada casca decide como
## reage (o prédio acende o vão). Por padrão não faz nada.
func _on_portal_charge(_ratio: float) -> void:
	pass


## O estado da porta mudou (só com "installable"). Cada casca decide como se veste. O
## de quando ela nasceu não chega aqui: depois do build_portal(), pergunte
## portal.get_state(). Por padrão não faz nada.
func _on_portal_state(_state: GamePortal.State) -> void:
	pass


## Cria o GamePortal na porta (nome do nó: "GamePortal") e pendura nele o som
## ambiente do bairro.
func build_portal() -> GamePortal:
	portal = PORTAL_SCENE.instantiate() as GamePortal
	portal.name = "GamePortal"
	portal.app_id = game.app_id
	portal.display_name = game.name
	portal.look_size = portal_look_size()
	portal.position = portal_position()
	portal.floor_top = portal_floor()
	portal.installable = installable
	portal.trace_room = portal_trace()
	add_child(portal)
	portal.charge_changed.connect(_on_portal_charge)
	portal.state_changed.connect(_on_portal_state)

	for emitter in CategoryAmbience.create(category_id):
		emitter.position = AMBIENCE_OFFSET
		portal.add_child(emitter)
	return portal
