// As peças da vila com NEVE por cima (Fase 26.3): a textura da peça (pelo UV
// dela) e, onde a face olha para cima, a mesma neve do chão. A borda da neve é
// quebrada por ruído, para o telhado mostrar telha em pedaços.
// Serve a todos os materiais do kit; quem escolhe os valores é o VillageKit.
shader_type spatial;

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float roughness = 0.9;
// Quantas vezes a textura repete em cada volta do UV da peça.
uniform float uv_scale = 1.0;
// O claro e escuro do entalhe da peça (em cinza, no UV original) e quanto dele fica.
uniform sampler2D shade_map : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float shade_amount = 0.0;
// O relevo segue o UV original (a peça entalhada) ou o UV repetido (a parede)?
uniform bool carved_normal = false;
// Quanto o tom sorteado de cada casa pinta esta peça (o reboco e a telha).
uniform float house_tint = 0.0;

// 0 = nenhuma neve; 1 = até nas faces quase em pé.
uniform float snow = 0.5;
uniform sampler2D snow_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 snow_tint : source_color = vec3(0.737, 0.773, 0.824);
uniform float snow_meters = 3.0;

// Uma face mais em pé que isto (ou virada para baixo) não segura neve nenhuma.
const float STEEPEST = 0.12;
// O cinza do meio do entalhe: o que é mais claro que ele clareia, o resto escurece.
const float SHADE_MIDDLE = 0.36;

varying vec3 world_position;
varying vec3 world_normal;
varying flat vec3 instance_tint;
// 0 = esta cópia está debaixo de um teto (VillageKit.Batch: o alfa do tom).
varying flat float open_sky;

float hash(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

// Ruído em 3D: num plano só (xz), as manchas esticavam na descida do telhado.
float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
			mix(mix(hash(i), hash(i + vec3(1.0, 0.0, 0.0)), f.x),
					mix(hash(i + vec3(0.0, 1.0, 0.0)), hash(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
			mix(mix(hash(i + vec3(0.0, 0.0, 1.0)), hash(i + vec3(1.0, 0.0, 1.0)), f.x),
					mix(hash(i + vec3(0.0, 1.0, 1.0)), hash(i + vec3(1.0, 1.0, 1.0)), f.x), f.y), f.z);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	// O tom da casa vem na cópia da MultiMesh (VillageKit.Batch).
	instance_tint = mix(vec3(1.0), INSTANCE_CUSTOM.rgb, house_tint);
	open_sky = INSTANCE_CUSTOM.a;
}

void fragment() {
	vec3 normal = normalize(world_normal);
	vec2 uv = UV * uv_scale;
	vec3 color = texture(albedo_map, uv).rgb * tint * instance_tint;
	color *= mix(1.0, clamp(texture(shade_map, UV).r / SHADE_MIDDLE, 0.35, 1.5), shade_amount);

	// COLOR.r = 0 nas ripas finas demais para segurar neve (tools/gerar_pecas_vila.py).
	float patches = noise(world_position * 0.9) * 0.65 + noise(world_position * 3.7) * 0.35;
	float cover = smoothstep(0.0, 0.14, normal.y - (1.0 - snow) + (patches - 0.5) * 0.75);
	// A normal suavizada mente nas quinas: embaixo do beiral, a ponta da telha
	// parecia virada para cima. Quem decide é a face de verdade.
	vec3 face = normalize(cross(dFdy(world_position), dFdx(world_position)));
	cover *= step(STEEPEST, min(face.y, normal.y)) * step(0.001, snow) * COLOR.r * open_sky;

	// A neve olhada pelos três lados, para não esticar no telhado inclinado.
	vec3 side = pow(abs(normal), vec3(4.0));
	side /= side.x + side.y + side.z;
	vec3 at = world_position / snow_meters;
	vec3 white = texture(snow_albedo, at.zy).rgb * side.x + texture(snow_albedo, at.xz).rgb * side.y
			+ texture(snow_albedo, at.xy).rgb * side.z;

	ALBEDO = mix(color, white * snow_tint, cover);
	ROUGHNESS = mix(roughness, 0.85, cover);
	NORMAL_MAP = texture(normal_map, carved_normal ? UV : uv).rgb;
	NORMAL_MAP_DEPTH = mix(1.0, 0.25, cover);
}
