// O CHÃO DO CAMPO (Fase 28.3): grama e terra, com a neve entrando em volta dos lugares
// nevados. A grama é lida em dois tamanhos, um girado, e eles se trocam em manchas: de
// cima, a repetição do ladrilho não aparece.
// COLOR.r (do Field) = quanto de neve há; a borda torta sai daqui, por ruído.
shader_type spatial;

uniform sampler2D grass_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
// A grama muda de tom devagar, entre estes dois.
uniform vec3 grass_low : source_color = vec3(0.50, 0.58, 0.38);
uniform vec3 grass_high : source_color = vec3(0.70, 0.73, 0.50);
uniform vec3 dirt_tint : source_color = vec3(0.50, 0.42, 0.31);
uniform vec3 snow_tint : source_color = vec3(0.737, 0.773, 0.824);
uniform float grass_meters = 4.3;
uniform float dirt_meters = 3.1;
uniform float snow_meters = 3.0;

const mat2 TURN = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));

varying vec3 world_position;
varying vec3 world_normal;

#include "res://worlds/city/center/field_noise.gdshaderinc"

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec2 at = world_position.xz;
	vec2 turned = TURN * at;
	float slow = noise(at * 0.013) * 0.6 + noise(turned * 0.041) * 0.4;
	float patches = noise(at * 0.09) * 0.55 + noise(turned * 0.37) * 0.30 + noise(at * 1.5) * 0.15;

	vec2 near_uv = at / grass_meters;
	vec2 wide_uv = turned / (grass_meters * 2.7);
	float swap = smoothstep(0.38, 0.62, noise(turned * 0.17));
	vec3 color = mix(texture(grass_albedo, near_uv).rgb, texture(grass_albedo, wide_uv).rgb, swap);
	vec3 bump = mix(texture(grass_normal, near_uv).rgb, texture(grass_normal, wide_uv).rgb, swap);
	color *= mix(grass_low, grass_high, smoothstep(0.25, 0.75, slow));

	// Terra onde a grama falha.
	float bare = smoothstep(0.60, 0.74, patches + (slow - 0.5) * 0.35);
	color = mix(color, texture(dirt_albedo, turned / dirt_meters).rgb * dirt_tint, bare * 0.85);
	bump = mix(bump, texture(dirt_normal, turned / dirt_meters).rgb, bare);

	float snow = smoothstep(0.44, 0.60, COLOR.r + (patches - 0.5) * 0.9);
	color = mix(color, texture(snow_albedo, at / snow_meters).rgb * snow_tint, snow);
	bump = mix(bump, texture(snow_normal, at / snow_meters).rgb, snow);

	ALBEDO = color;
	// A textura é vista de cima: a inclinação dela soma na do chão.
	vec3 tilt = bump * 2.0 - 1.0;
	vec3 ground = normalize(world_normal);
	NORMAL = normalize((VIEW_MATRIX * vec4(ground.x + tilt.x, ground.y, ground.z - tilt.y, 0.0)).xyz);
	ROUGHNESS = 0.95;
	SPECULAR = 0.25;
}
