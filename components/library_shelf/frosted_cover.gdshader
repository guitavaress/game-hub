// A capa apagada da estante (Fase 26.10): cores frias e geada na borda, como a
// tabuleta da casa apagada. A capa acesa não usa isto: é um material comum.
shader_type spatial;

uniform sampler2D art : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// Sem capa ainda, o fundo é esta cor (o nome do jogo vai por cima).
uniform bool has_art = false;
uniform vec3 plain : source_color = vec3(0.16, 0.19, 0.23);

const vec3 ICE = vec3(0.62, 0.74, 0.88);
// Quanto a capa perde de cor, e a força do que sobra. De longe, é isto que separa a
// apagada da acesa; de perto, a geada.
const float FADE = 0.8;
const float DIM = 0.55;
// Até onde a geada entra (0 = a borda, 0.5 = o meio da capa) e quanto ela serrilha.
const float FROST_DEPTH = 0.13;
const float FROST_JAG = 0.15;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec3 color = has_art ? texture(art, UV).rgb : plain;
	float gray = dot(color, vec3(0.3, 0.59, 0.11));
	color = mix(color, gray * vec3(0.72, 0.84, 1.0), FADE) * DIM;

	// A distância até a borda mais perto. A capa é 2 por 3: o y conta uma vez e meia.
	vec2 edge = min(UV, 1.0 - UV) * vec2(1.0, 1.5);
	float jag = noise(UV * vec2(16.0, 24.0)) * 0.55 + noise(UV * vec2(60.0, 90.0)) * 0.45;
	float ice = 1.0 - smoothstep(0.01, FROST_DEPTH, min(edge.x, edge.y) + (jag - 0.5) * FROST_JAG);
	ice *= 0.9;

	ALBEDO = mix(color, ICE, ice);
	ROUGHNESS = mix(0.6, 0.85, ice);
}
