// O caminho de pedra da vila (Fase 26.5): pedra pisada no meio e a neve entrando
// pelas beiradas, até sumir na neve do chão. UV.x vai de 0 a 1 na largura.
shader_type spatial;

uniform sampler2D stone_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 stone_tint : source_color = vec3(0.70, 0.72, 0.77);
uniform float stone_meters = 2.8;
uniform sampler2D snow_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 snow_tint : source_color = vec3(0.737, 0.773, 0.824);
uniform float snow_meters = 3.0;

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

// Três tamanhos de mancha, cada um girado: sem o giro, a borda saía em degraus retos.
float patches(vec2 p) {
	const mat2 TURN = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	float sum = noise(p * 0.45) * 0.5;
	p = TURN * p;
	sum += noise(p * 1.3) * 0.32;
	p = TURN * p;
	return sum + noise(p * 4.1) * 0.18;
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float edge = abs(UV.x - 0.5) * 2.0;
	vec2 at = world_position.xz;
	vec3 stone = texture(stone_albedo, at / stone_meters).rgb;
	// A neve fica primeiro nas juntas, que são a parte escura da pedra.
	float joints = 1.0 - smoothstep(0.05, 0.35, dot(stone, vec3(0.333)));
	float snow = smoothstep(0.42, 0.74, edge + (patches(at) - 0.5) * 0.95 + joints * 0.14);
	ALBEDO = mix(stone * stone_tint, texture(snow_albedo, at / snow_meters).rgb * snow_tint, snow);
	NORMAL_MAP = texture(stone_normal, at / stone_meters).rgb;
	NORMAL_MAP_DEPTH = mix(1.2, 0.15, snow);
	ROUGHNESS = mix(0.6, 0.88, snow);
	ALPHA = 1.0 - smoothstep(0.80, 1.0, edge);
}
