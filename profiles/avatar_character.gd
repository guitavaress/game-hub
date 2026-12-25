class_name AvatarCharacter
extends Resource
## Um PERSONAGEM da galeria (Fase 25.1): a ficha de um avatar pronto. É só dado: quem monta
## o corpo é o AvatarBody, pelo AvatarModel, e quem os junta é o AvatarGallery.
##
## O modelo e o retrato são CAMINHOS, e não recursos: abrir a galeria não pode carregar os
## corpos de todos.

## O nome na receita (AvatarSpec.body): minúsculas, sem espaço. É contrato de rede e de dado
## salvo: não muda nunca.
@export var id: String = ""
## O nome para mostrar.
@export var display_name: String = ""
## O .glb, com o esqueleto humanoide (veja AvatarClips) e a pose de descanso em T.
@export_file("*.glb") var model: String = ""
## Da sola ao topo da cabeça (m), de AvatarGallery.MIN_HEIGHT a MAX_HEIGHT.
@export var height: float = 1.7
## A altura dos olhos (m), em pé e parado: a câmera da primeira pessoa fica nela. 0 = não se sabe.
@export var eyes: float = 0.0
## A imagem da grade ("" = ainda não há).
@export_file("*.png", "*.webp") var portrait: String = ""
## As formas do rosto: a expressão ("blink", "a", "e", "i", "o", "u") → os nomes das formas
## de mistura da malha que a fazem, juntas e inteiras. Sem a linha, o rosto não a tem.
@export var face_shapes: Dictionary[String, PackedStringArray] = {}
## Para quem não tem boca (o astronauta): a voz dele é LUZ. A imagem é a máscara, na pintura
## do modelo, do que acende (branco) com a fala. "" = não acende nada.
@export_file("*.png") var voice_light: String = ""
## O que balança (o rabo, a orelha, a capa), no formato do VrmReader._read_springs. Vazio = nada.
@export var springs: Dictionary = {}
## A licença e quem fez, numa linha.
@export var license: String = ""
