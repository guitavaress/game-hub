// A QUEDA DA FONTE (Fase 28.5): o véu de água que cai da taça no tanque, em fios que descem cada
// vez mais depressa. O UV dá a volta em x (0 a 1) e desce em y (0 na taça, 1 no tanque).
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 water : source_color = vec3(0.80, 0.90, 0.94);
uniform vec3 lamp : source_color = vec3(1.0, 0.72, 0.42);
uniform float glow = 0.0;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// O ruído que dá a volta inteira sem emenda ("around" fios).
float threads(vec2 p, float around) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mod(i.x, around);
	float b = mod(i.x + 1.0, around);
	return mix(mix(hash(vec2(a, i.y)), hash(vec2(b, i.y)), f.x), mix(hash(vec2(a, i.y + 1.0)), hash(vec2(b, i.y + 1.0)), f.x), f.y);
}

void fragment() {
	// Quem cai acelera: o tempo desde a taça cresce com a raiz da altura.
	float fallen = sqrt(UV.y + 0.02);
	float fine = threads(vec2(UV.x * 150.0, fallen * 5.0 - TIME * 7.5), 150.0);
	float broad = threads(vec2(UV.x * 34.0, fallen * 1.6 - TIME * 2.6), 34.0);
	// Embaixo o véu se rasga; em cima ele é inteiro.
	float veil = smoothstep(mix(0.15, 0.52, UV.y), 0.95, fine * 0.6 + broad * 0.55);
	ALBEDO = water;
	ALPHA = veil * mix(0.62, 0.42, UV.y);
	ROUGHNESS = 0.15;
	SPECULAR = 0.6;
	EMISSION = lamp * glow * 0.22;
}
