# A equipe da luz: os modelos (Fase 26.11)

O robô lampião, o que distingue cada um dos três e as coisas que eles usam. Tudo sai de `tools/blender/gerar_robo_lampiao.py` (12 s; rodar de novo dá os mesmos bytes). Os modelos são do projeto, **MIT**; o desenho é do hub e nada foi baixado. O `tests/check_light_crew_model.gd` confere o que está escrito aqui.

Medidas em metros, Y para cima. **A frente do robô é o +Z** (como o corpo do avatar) e **a esquerda dele é o +X**: para virar o robô, `look_at(alvo, Vector3.UP, true)`.

## Usar
Os `.glb` saem prontos da importação, com os materiais ligados. É só instanciar:

```gdscript
var robot: Node3D = load("res://assets/models/light_crew/robot.glb").instantiate()
var head: Node3D = robot.find_child("head", true, false)
head.add_child(load("res://assets/models/light_crew/hat.glb").instantiate())
var belly: MeshInstance3D = robot.find_child("belly", true, false)
belly.set_instance_shader_parameter("fill", 0.42)  # de 0,0 a 1,0
```

## `robot.glb`: as peças que se mexem
Não há esqueleto: cada nó é uma malha com a origem na junta. Parado, nenhum nó tem giro nem escala. O pivô abaixo está no espaço do robô em pé.

| Nó | Mãe | Material | Pivô | Para quê |
|---|---|---|---|---|
| `body` | raiz | `iron` | (0; 0,150; 0) | subir, descer e inclinar, com os pés parados |
| `body_brass` | `body` | `brass` | o mesmo | enfeite, não se mexe |
| `belly` | `body` | `glass` | (0; 0,200; 0) | a barriga; o vidro vai do pivô até 0,228 acima |
| `key` | `body` | `brass` | (0; 0,312; −0,190) | a corda das costas: gira em **Z** |
| `head` | `body` | `enamel` | (0; 0,472; 0) | olhar (Y), inclinar (X, Z) |
| `visor`, `hood` | `head` | `visor`, `brass` | o de `head` | não se mexem |
| `eyes` | `head` | `eyes` | (0; 0,558; 0) | piscar = `scale.y`; desviar o olhar = `rotation.y`, até uns 0,2 rad |
| `arm_left` / `_right` | `body` | `iron` | (±0,214; 0,447; 0) | o ombro |
| `forearm_left` / `_right` | `arm_…` | `iron` | (±0,214; 0,317; 0) | o cotovelo |
| `hand_left` / `_right` | `forearm_…` | `brass` | (±0,214; 0,182; 0) | o punho |
| `leg_left` / `_right` | raiz | `brass` | (±0,082; 0,150; 0) | o quadril |
| `foot_left` / `_right` | `leg_…` | `iron` | (±0,082; 0,062; 0) | o tornozelo |

- **O braço** em repouso cai reto (−Y): braço de 0,130 e antebraço de 0,135. `rotation.x` negativo o leva para a frente.
- **A mão** fecha em volta do próprio pivô: o que ela segura é filho da mão, na posição zero, com o cabo ao longo do **X**.
- **A perna** é um pistão: ela pode subir até 4 cm, ou o corpo pode subir até 4 cm, sem abrir buraco. As pernas são filhas da raiz, e não do corpo: para sentar, abaixe os dois.
- Os lados esquerdo e direito dividem a mesma malha.

## A barriga que enche
A altura está no UV da malha: `UV.y` vale 0 embaixo e 1 em cima, em linha reta. O `belly.gdshader` acende tudo o que está abaixo de `fill`, com a superfície balançando de leve. `fill` é de cada instância: um material só serve aos três. O vidro é opaco de propósito (sem fila de transparência).

## O que distingue cada um

| Arquivo | Pendurar em | O que é |
|---|---|---|
| `hat.glb` (`hat`) | `head` | o gorro vermelho com pompom |
| `scarf.glb` (`scarf`, `scarf_tail`) | `body` | o cachecol azul; a ponta balança pelo nó, em `scarf_tail` |
| `shovel.glb` (`shovel`) | `body` | a pá de neve amarela, atrás do ombro direito |

Entram na posição zero da mãe.

## As coisas

| Arquivo | Nós | Origem e medidas |
|---|---|---|
| `ladder.glb` | `wood`, `iron` | no chão, entre os montantes, de pé; `rotation.x` a encosta. 2,10 m de altura, 12 degraus de 16 em 16 cm (o primeiro a 16 cm) |
| `toolbox.glb` | `box` → `box_brass`, `tools`, `wrench`, `lid` → `lid_brass`, `handle` | no chão, no meio. A tampa (`lid`) abre com `rotation.x` negativo, até uns −1,75. `handle` é a alça. `wrench` é solta: pode ir para a mão |
| `bulb.glb` | `brass`, `bulb` | o meio da rosca, onde a mão segura; a lâmpada sobe em Y |

## Os materiais
`enamel`, `iron`, `brass`, `wool`, `paint`, `wood` e `glass` são os `<nome>_material.tres` desta pasta, ligados em cada `.glb.import` (seção `_subresources`): a Godot não liga sozinha a cor dos vértices de um `.glb`. `visor`, `eyes` e `bulb` vêm de dentro do arquivo. A cor dos vértices já é a final, **sem** o ganho de 1,6 dos modelos da trilha (`TrailModels.VERTEX_GAIN`). A madeira usa a Wood049 do projeto.

Ao criar um `.glb` novo aqui, ligue os materiais no painel de importação (em cada material, "Use External") ou copie a seção de um vizinho.
