// A BEIRADA DA NEVE NO ASFALTO (Fase 26.14): uma faixa por cima do encontro da neve do largo
// com as ruas. A neve invade o asfalto em línguas e some, a "reach" metros do largo.
shader_type spatial;

uniform sampler2D snow_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 snow_tint : source_color = vec3(0.737, 0.773, 0.824);
uniform float snow_meters = 3.0;
// O largo, no chão: o meio (x, z) e a metade do tamanho (x, z).
uniform vec4 yard = vec4(0.0, 0.0, 14.0, 40.0);
uniform float reach = 3.4;
// Quanto a faixa entra por cima do largo: ali ela nasce aos poucos, para a emenda não aparecer.
uniform float inset = 2.0;
uniform float normal_strength = 1.6;

varying vec3 world_position;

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

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 at = world_position.xz;
	// Três tamanhos de mancha, cada um girado, para a borda não sair em degraus.
	const mat2 TURN = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	float jag = noise(at * 0.38) * 0.5 + noise(TURN * at * 1.2) * 0.3 + noise(TURN * TURN * at * 4.3) * 0.2;
	ALBEDO = texture(snow_albedo, at / snow_meters).rgb * snow_tint;
	NORMAL_MAP = texture(snow_normal, at / snow_meters).rgb;
	NORMAL_MAP_DEPTH = normal_strength;
	ROUGHNESS = 0.9;
	vec2 beyond = abs(at - yard.xy) - yard.zw;
	float away = length(max(beyond, 0.0)) / reach;
	ALPHA = 1.0 - smoothstep(-0.10, 0.16, away - 0.02 - jag * 0.85);
	ALPHA *= smoothstep(-inset, -0.3, max(beyond.x, beyond.y) + (jag - 0.5) * 0.8);
}
