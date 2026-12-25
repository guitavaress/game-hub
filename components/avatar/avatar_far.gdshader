// O AVATAR MONTADO DE LONGE (Fase 25.14): a pele, os olhos, a roupa, o calçado e o chapéu numa
// malha só, com um desenho só. O cabelo e a sobrancelha, que têm transparência, são o outro.
shader_type spatial;
render_mode cull_disabled;
#include "res://components/avatar/avatar_built.gdshaderinc"

void vertex() {
	built_part = COLOR.g;
	built_mask = COLOR.r;
	built_above = UV2.x;
}

void fragment() {
	ALBEDO = built_color(UV).rgb;
	ROUGHNESS = built_part < 0.06 ? 0.58 : 0.85;
	SPECULAR = 0.3;
}
