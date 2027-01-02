// As peças da vila com NEVE por cima (Fase 26.3): a textura da peça (pelo UV
// dela) e, onde a face olha para cima, a mesma neve do chão. A neve afina aos poucos, por
// ruído, até o telhado mostrar telha em pedaços (26.14: sem borda dura).
// De dia, a fachada na sombra recebe a luz que a neve do chão devolve (26.14).
// Serve a todos os materiais do kit; quem escolhe os valores é o VillageKit.
shader_type spatial;

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float roughness = 0.9;
// Quantas vezes a textura repete em cada volta do UV da peça.
uniform float uv_scale = 1.0;
// A textura que não é quadrada (28.2, o centro): quanto ela repete a mais em cada lado.
uniform vec2 uv_shape = vec2(1.0);
// 1 = a cor do vértice é o tom de cada pedra e os cantos escuros (as peças do Blender, no
// CenterKit). 0 = ela só diz onde a neve não pousa (o kit da vila).
uniform float vertex_tone = 0.0;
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
// A luz do sol que a neve do chão devolve para cima. 0 à noite (VillageKit.set_day).
uniform vec3 bounce_color : source_color = vec3(0.80, 0.88, 1.0);
uniform float bounce = 0.0;

// Uma face mais em pé que isto (ou virada para baixo) não segura neve nenhuma.
const float STEEPEST = 0.12;
// O Blender grava a cor do vértice dividida por isto (TrailModels.VERTEX_GAIN).
const float VERTEX_GAIN = 1.6;
// O cinza do meio do entalhe: o que é mais claro que ele clareia, o resto escurece.
const float SHADE_MIDDLE = 0.36;
// A que altura (m) a luz devolvida pela neve já caiu à metade, mais ou menos.
const float BOUNCE_HEIGHT = 9.0;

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
	// O tom da casa vem na cópia da MultiMesh (INSTANCE_CUSTOM) ou gravado nos vértices do lote
	// mesclado por material (CUSTOM0, Fase 28.14). O alfa do vértice é 1 no kit da vila; nas peças
	// do Blender ele diz que parte o tom pinta (a listra da lona, a pétala).
	vec4 copy_tone = dot(INSTANCE_CUSTOM, INSTANCE_CUSTOM) > 0.0001 ? INSTANCE_CUSTOM : CUSTOM0;
	instance_tint = mix(vec3(1.0), copy_tone.rgb, house_tint * COLOR.a);
	open_sky = copy_tone.a;
}

void fragment() {
	vec3 normal = normalize(world_normal);
	vec2 uv = UV * uv_scale * uv_shape;
	vec3 color = texture(albedo_map, uv).rgb * tint * instance_tint * mix(vec3(1.0), COLOR.rgb * VERTEX_GAIN, vertex_tone);
	color *= mix(1.0, clamp(texture(shade_map, UV).r / SHADE_MIDDLE, 0.35, 1.5), shade_amount);

	// A normal suavizada mente nas quinas: embaixo do beiral, a ponta da telha
	// parecia virada para cima. Quem decide é a face de verdade.
	vec3 face = normalize(cross(dFdy(world_position), dFdx(world_position)));
	vec3 at = world_position / snow_meters;
	vec3 at_dx = dFdx(at);
	vec3 at_dy = dFdy(at);
	float up = normal.y - (1.0 - snow);
	float cover = 0.0;
	vec3 white = vec3(0.0);
	// A maior parte da vila é parede em pé, sem neve nenhuma: ali não se faz conta nem se lê
	// textura (as manchas somam no máximo 0,31 a "up"). COLOR.r = 0 nas ripas finas demais
	// para segurar neve (tools/gerar_pecas_vila.py).
	if (up > -0.41 && min(face.y, normal.y) >= STEEPEST && snow * COLOR.r * open_sky > 0.001) {
		float patches = noise(world_position * 0.9) * 0.65 + noise(world_position * 3.7) * 0.35;
		// Onde a neve é fina, ela fica primeiro no baixo da telha, que é a parte escura dela.
		float relief = dot(color, vec3(0.333)) * 0.5;
		cover = smoothstep(-0.10, 0.26, up + (patches - 0.5) * 0.62 - relief * 0.5) * COLOR.r * open_sky;
		// A neve olhada pelos três lados, para não esticar no telhado inclinado.
		vec3 side = pow(abs(normal), vec3(4.0));
		side /= side.x + side.y + side.z;
		white = textureGrad(snow_albedo, at.zy, at_dx.zy, at_dy.zy).rgb * side.x
				+ textureGrad(snow_albedo, at.xz, at_dx.xz, at_dy.xz).rgb * side.y
				+ textureGrad(snow_albedo, at.xy, at_dx.xy, at_dy.xy).rgb * side.z;
	}

	ALBEDO = mix(color, white * snow_tint, cover);
	ROUGHNESS = mix(roughness, 0.85, cover);
	NORMAL_MAP = texture(normal_map, carved_normal ? UV : uv).rgb;
	NORMAL_MAP_DEPTH = mix(1.0, 0.25, cover);
	// O chão branco clareia o que olha para o lado ou para baixo, mais perto dele.
	float faces_ground = clamp(0.5 - 0.5 * normal.y, 0.0, 1.0);
	EMISSION = ALBEDO * bounce_color * bounce * faces_ground * open_sky / (1.0 + max(world_position.y, 0.0) / BOUNCE_HEIGHT);
}
