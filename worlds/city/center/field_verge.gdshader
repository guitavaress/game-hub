// A BEIRA DAS RUAS (Fase 28.3): terra pisada entre o asfalto e a grama, que some para
// fora em línguas. UV = 0 no asfalto, 1 no fim da faixa; na quina, as duas contam.
shader_type spatial;

uniform sampler2D dirt_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 dirt_tint : source_color = vec3(0.44, 0.38, 0.29);
uniform float dirt_meters = 3.1;

const mat2 TURN = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));

varying vec3 world_position;

#include "res://worlds/city/center/field_noise.gdshaderinc"

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 at = world_position.xz;
	float jag = noise(at * 0.55) * 0.5 + noise(TURN * at * 1.7) * 0.3 + noise(at * 4.6) * 0.2;
	ALBEDO = texture(dirt_albedo, TURN * at / dirt_meters).rgb * dirt_tint;
	NORMAL_MAP = texture(dirt_normal, TURN * at / dirt_meters).rgb;
	ROUGHNESS = 0.95;
	SPECULAR = 0.25;
	ALPHA = 1.0 - smoothstep(-0.12, 0.20, length(UV) - jag * 0.95);
}
