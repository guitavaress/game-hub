shader_type spatial;
// A PELÍCULA do olho (Fase 25.13): só soma o reflexo da luz. É ela que dá vida ao olhar.
render_mode blend_add, depth_draw_never, shadows_disabled;

void fragment() {
	ALBEDO = vec3(0.0);
	ROUGHNESS = 0.08;
	SPECULAR = 0.9;
}
