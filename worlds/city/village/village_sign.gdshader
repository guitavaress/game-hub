// A capa na tabuleta de uma casa da vila (Fase 26.3), nas duas aparências:
//   frost = 0  a casa acesa: a capa colorida, com luz própria;
//   frost = 1  a casa apagada: cores frias e geada só na BORDA (a capa continua
//              legível; na primeira versão do protótipo a geada cobria tudo).
shader_type spatial;

uniform sampler2D art : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float frost : hint_range(0.0, 1.0) = 0.0;
// A luz própria da capa (o VillageHouse muda com a hora).
uniform float glow = 0.75;

const vec3 ICE = vec3(0.70, 0.78, 0.86);
// Até onde a geada entra (0 = a borda, 0.5 = o meio da capa) e quanto ela serrilha.
const float FROST_DEPTH = 0.13;
const float FROST_JAG = 0.15;
// Quanto a capa apagada perde de cor.
const float FADE = 0.45;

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
	vec3 color = texture(art, UV).rgb;
	float gray = dot(color, vec3(0.3, 0.59, 0.11));
	color = mix(color, gray * vec3(0.72, 0.84, 1.0), FADE * frost);

	// A distância até a borda mais perto. A capa é 2 por 3: o y conta uma vez e meia.
	vec2 edge = min(UV, 1.0 - UV) * vec2(1.0, 1.5);
	float jag = noise(UV * vec2(16.0, 24.0)) * 0.55 + noise(UV * vec2(60.0, 90.0)) * 0.45;
	float ice = 1.0 - smoothstep(0.01, FROST_DEPTH, min(edge.x, edge.y) + (jag - 0.5) * FROST_JAG);
	ice *= 0.9 * frost;

	// Acesa, a capa é um painel de luz: quase toda a cor vem do brilho, para o sol
	// não a estourar. Apagada, ela é madeira pintada e depende da luz de fora.
	ALBEDO = mix(color * mix(0.25, 0.8, frost), ICE, ice);
	EMISSION = color * glow * (1.0 - ice);
	ROUGHNESS = mix(0.5, 0.85, ice);
}
