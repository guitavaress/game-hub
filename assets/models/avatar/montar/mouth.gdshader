shader_type spatial;
// Os DENTES e a LÍNGUA (Fase 25.13). A boca é uma caverna: quase não recebe a luz do céu, senão o
// dente fica azul. A língua do pacote vem com as faces ao contrário: desenha os dois lados.
render_mode cull_disabled, shadows_disabled;

uniform sampler2D paint : source_color, filter_linear_mipmap;
uniform vec3 tone : source_color = vec3(1.0, 0.95, 0.88);

void fragment() {
	ALBEDO = texture(paint, UV).rgb * tone;
	ROUGHNESS = 0.4;
	SPECULAR = 0.08;
	AO = 0.7;
}

// Luz macia e igual para todos: na comum, os dentes da sombra ficavam cinza e os outros estouravam.
void light() {
	float shade = LIGHT_IS_DIRECTIONAL ? mix(0.55, 0.85, ATTENUATION) : ATTENUATION;
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * shade * 0.45;
}
