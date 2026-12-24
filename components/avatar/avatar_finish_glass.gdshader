// O VIDRO DO VISOR com acabamento (Fase 25.10): a mesma matéria do corpo, ainda transparente.
// O número 4 (contorno de desenho) é a pintura original com luz fosca.
shader_type spatial;
#include "res://components/avatar/avatar_finish.gdshaderinc"
#include "res://components/avatar/avatar_finish_matter.gdshaderinc"

void fragment() {
	vec4 color = painted(UV);
	ALPHA = color.a;
	if (finish == 4) {
		ALBEDO = color.rgb;
		ROUGHNESS = 1.0;
	} else {
		Matter m = matter(UV, NORMAL, VERTEX, VIEW, accent, INV_VIEW_MATRIX, CAMERA_VISIBLE_LAYERS);
		ALBEDO = m.albedo;
		METALLIC = m.metallic;
		ROUGHNESS = finish == 3 ? m.roughness : 0.1;
		EMISSION = m.emission;
	}
}
