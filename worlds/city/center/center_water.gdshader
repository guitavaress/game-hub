// A ÁGUA DA FONTE (Fase 28.5): o espelho do tanque e o da taça. Rasa e clara, com o fundo de pedra
// à vista; as ondas saem de onde a água cai, e ali ela espuma.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec3 shallow : source_color = vec3(0.16, 0.34, 0.36);
uniform vec3 foam_color : source_color = vec3(0.86, 0.93, 0.95);
// A que distância do meio a água cai (m), e quanto ela agita o espelho.
uniform float fall = 1.03;
uniform float strength = 1.0;
// A luz quente da fonte, à noite.
uniform vec3 lamp : source_color = vec3(1.0, 0.70, 0.38);
uniform float glow = 0.0;

varying vec2 spot;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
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

float height_at(vec2 p) {
	float r = length(p);
	float away = abs(r - fall);
	float rings = sin(away * 24.0 - TIME * 8.0) * exp(-away * 1.7) * 0.012;
	float chop = noise(p * 5.0 + vec2(TIME * 0.7, -TIME * 0.5)) + 0.5 * noise(p * 11.0 - vec2(TIME * 0.9, TIME * 0.6));
	return (rings + chop * 0.014) * strength;
}

void vertex() {
	spot = VERTEX.xz;
}

void fragment() {
	const float STEP = 0.02;
	float here = height_at(spot);
	vec2 slope = vec2(height_at(spot + vec2(STEP, 0.0)) - here, height_at(spot + vec2(0.0, STEP)) - here) / STEP;
	float pixel = length(fwidth(spot));
	slope *= 1.0 - smoothstep(0.03, 0.12, pixel);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-slope.x, 1.0, -slope.y)), 0.0)).xyz);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	float ring = exp(-abs(length(spot) - fall) * 13.0);
	float foam = ring * smoothstep(0.35, 0.75, noise(spot * 17.0 + vec2(TIME * 1.4, TIME * 1.1)) + ring * 0.25) * strength;
	ALBEDO = mix(shallow, foam_color, foam);
	ALPHA = clamp(mix(0.42, 0.94, edge) + foam * 0.5, 0.0, 0.97);
	ROUGHNESS = mix(0.03, 0.5, foam);
	SPECULAR = 0.6;
	// De noite a luz entra na água e aparece mais onde ela está mexida.
	EMISSION = lamp * glow * (0.05 + 0.10 * ring + 0.9 * max(slope.x + slope.y, 0.0));
}
