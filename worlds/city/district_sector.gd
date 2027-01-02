class_name DistrictSector
extends RefCounted
## Os quarteirões de um bairro (SectorLayout.of_world). O primeiro recebe o pórtico.

## O primeiro quarteirão dele, guardado mesmo com o bairro vazio (28.3.1). O bairro com lugar
## próprio não tem.
var first: Vector2i = Vector2i.ZERO
var blocks: Array[Vector2i] = []
