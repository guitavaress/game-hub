// OS ACABAMENTOS DE MATÉRIA (Fase 25.10): neon, ouro e argila, num shader só. O contorno de
// desenho tem o dele (avatar_finish_toon), porque muda a conta da luz.
shader_type spatial;
#include "res://components/avatar/avatar_finish.gdshaderinc"
#include "res://components/avatar/avatar_finish_matter.gdshaderinc"

void fragment() {
	if (painted(UV).a < cut) {
		discard;
	}
	Matter m = matter(UV, NORMAL, VERTEX, VIEW, accent, INV_VIEW_MATRIX, CAMERA_VISIBLE_LAYERS);
	NORMAL = m.normal;
	ALBEDO = m.albedo;
	METALLIC = m.metallic;
	ROUGHNESS = m.roughness;
	SPECULAR = m.specular;
	EMISSION = m.emission;
}
