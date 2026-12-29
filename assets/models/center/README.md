# As peças do centro (Fase 28.2)

A arcada, os cinco arcos e o portão deles, a fonte e o que mobilia a praça de pedra. Tudo sai de `tools/blender/gerar_centro.py`, sem nada baixado. Os modelos são do projeto, **MIT**. O `tests/check_center_kit.gd` confere na malha as medidas escritas aqui.

**Quem usa pede ao [`CenterKit`](../../../worlds/city/center/center_kit.gd)**, que põe os materiais e junta as peças do kit da vila:

```gdscript
var batch := CenterKit.Batch.new()
batch.add(&"arch_vila", place)
batch.add(&"awning", place, Color(0.7, 0.16, 0.12))
batch.build(self)
```

Medidas em metros, Y para cima. A origem fica no chão, no meio da peça, e **a frente é o +Z** (nos arcos, o lado do centro). Cada `.glb` tem um nó com o nome da peça e uma superfície por material; o vidro que acende vem num segundo nó, `<peça>_glass`.

| Peça | O que é | O tom da cópia pinta |
|---|---|---|
| `arcade` | um módulo de 2 m, com o forro da galeria (1,7 m para trás) e o chão da sacada em cima (3,16 m, avança 0,95 m); a linha da parede é o z = 0 | nada |
| `arch_vila`, `arch_mata`, `arch_galpoes`, `arch_torres`, `arch_sobrados` | vão livre de 5,5 × 5,7 m nos cinco; a placa, lisa, no pilar da direita de quem olha do centro | nada |
| `arch_gate` | o portão de ferro fechado, no mesmo lugar do arco | nada |
| `fountain` | 3,1 m de raio e 1,1 m de altura; a beira é um banco. A água é da Godot (`FOUNTAIN_WATER`) | nada |
| `bench`, `cafe_chair` | o assento na altura da pose de sentar (`VillageStops.BENCH_SEAT`) | nada |
| `cafe_table` | com duas xícaras e um vasinho | as flores |
| `lamp_post` | a luz vai em `LAMP_LIGHT` | nada |
| `awning` | um módulo de 1,92 m, de 2,3 a 2,98 m do chão | as listras coloridas |
| `flower_box` | 1,2 m de comprimento, com a base no y = 0 e a folhagem caída na frente | as flores |
| `metro_mouth` | nas medidas da escada de `MetroEntrance`, dentro do `footprint()` dela. A escada continua no chão da Godot | a faixa da placa |

Na cor do vértice, `rgb` é o tom de cada pedra com os cantos escuros, dividido por 1,6 (como em `trail/`), e o **alfa diz quanto o tom da cópia pinta** (nas folhas, que são recortadas, é sempre 1). O UV tem 0,5 volta por metro, como as paredes do kit da vila.
