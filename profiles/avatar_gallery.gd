class_name AvatarGallery
extends Resource
## A GALERIA (Fase 25.1): os personagens que vêm com o hub, na ordem da grade, com o Clássico
## primeiro. Arquivo: profiles/avatar_gallery.tres, feito por tools/gerar_avatar_galeria.gd.
## Personagem novo é uma linha lá e um .glb: nada de código.

const PATH: String = "res://profiles/avatar_gallery.tres"
## A faixa da altura (m) de um avatar. Fora dela, vale a ponta.
const MIN_HEIGHT: float = 1.55
const MAX_HEIGHT: float = 1.95

@export var characters: Array[AvatarCharacter] = []

static var _shared: AvatarGallery


## A galeria do hub (lida uma vez).
static func shared() -> AvatarGallery:
	if _shared == null:
		_shared = load(PATH) as AvatarGallery
	if _shared == null:
		_shared = AvatarGallery.new()  # sem o arquivo, sobra o Clássico
	return _shared


## O personagem com este id, ou null.
func find(id: String) -> AvatarCharacter:
	for character in characters:
		if character.id == id:
			return character
	return null
