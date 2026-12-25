// A COR DO AVATAR MONTADO (Fase 25.14), numa conta só para todas as partes dele. Usam: a malha
// única de longe (avatar_far e avatar_far_hair) e os acabamentos (avatar_finish). De perto, cada
// parte tem o shader dela, em assets/models/avatar/montar/, de onde estas contas foram copiadas.
//
// A parte vem em COLOR.g (o número dela dividido por 8) e COLOR.r diz onde o pano recebe cor.
// Quem inclui este arquivo preenche os três "varying" no vertex().

uniform sampler2D skin_paint : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D face_paint : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D face_zones : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform sampler2D eye_paint : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D outfit_paint : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D shoes_paint : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D hat_paint : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D hair_strands : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D brow_strands : hint_default_white, filter_linear_mipmap_anisotropic;
uniform vec3 skin_tone : source_color = vec3(0.78, 0.57, 0.43);
uniform vec3 eye_tone : source_color = vec3(0.29, 0.17, 0.09);
uniform vec3 hair_tone : source_color = vec3(0.2, 0.12, 0.07);
uniform vec3 brow_tone : source_color = vec3(0.1, 0.06, 0.04);
uniform vec3 outfit_tone : source_color = vec3(1.0);
uniform vec3 shoes_tone : source_color = vec3(1.0);
uniform vec3 hat_tone : source_color = vec3(1.0);
// A luz média da parte pintada: da roupa, do calçado e do chapéu.
uniform vec3 paint_lights = vec3(0.2);
uniform float brow_strength = 1.0;
uniform bool under_hat = false;

varying flat float built_part;
varying float built_mask;
// Quanto (m) o ponto do cabelo está acima da barra do chapéu.
varying float built_above;

// Os números do AvatarBuilder.Part.
const int PART_SKIN = 0;
const int PART_EYES = 1;
const int PART_OUTFIT = 2;
const int PART_SHOES = 3;
const int PART_HAT = 4;
const int PART_HAIR = 5;
const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);

vec3 built_cloth(vec3 color, vec3 tone, float paint_light) {
	vec3 dyed = tone * mix(1.0, dot(color, LUMA) / max(paint_light, 0.004), 0.85);
	dyed *= min(1.0, 0.55 / max(max(dyed.r, max(dyed.g, dyed.b)), 0.001));
	return mix(color, dyed, built_mask);
}

vec3 built_skin(vec2 uv) {
	vec3 drawn = texture(skin_paint, uv).rgb;
	vec2 at = (uv - vec2(0.770, 0.350)) / vec2(0.230, 0.350);
	vec2 near = smoothstep(vec2(0.0), vec2(0.03), at) * (1.0 - smoothstep(vec2(0.97), vec2(1.0), at));
	float inside = near.x * near.y;
	drawn = mix(drawn, texture(face_paint, at).rgb, inside);
	vec2 zone = texture(face_zones, at).rg * inside;
	float light = smoothstep(0.03, 0.42, dot(skin_tone, LUMA));
	vec3 skin = clamp(skin_tone, vec3(0.012), vec3(0.78));
	skin *= mix(vec3(1.0), mix(vec3(1.10, 0.93, 0.90), vec3(1.06, 0.86, 0.84), light), zone.g);
	skin *= mix(vec3(1.0), mix(vec3(1.12, 0.84, 0.88), vec3(0.86, 0.52, 0.52), light), zone.r);
	return min(skin * drawn / 0.45, vec3(0.85));
}

vec3 built_eye(vec2 uv) {
	vec3 color = texture(eye_paint, uv).rgb;
	float far = min(distance(uv, vec2(0.288, 0.709)), distance(uv, vec2(0.702, 0.296)));
	vec3 white = color * mix(0.70, 0.38, smoothstep(0.10, 0.24, far));
	vec3 iris = min(color / 0.45, vec3(1.7)) * clamp(eye_tone, vec3(0.004), vec3(0.6)) * 0.9;
	return mix(white, iris, 1.0 - smoothstep(0.105, 0.122, far));
}

vec4 built_hair(vec2 uv) {
	vec4 drawn = texture(hair_strands, uv);
	float light = drawn.r / 0.3;
	vec3 color = min(hair_tone * 0.8 * mix(0.55, 1.0, clamp(light, 0.0, 1.0)) * mix(1.0, light, 0.7), vec3(0.62));
	float cover = smoothstep(0.12, 0.75, drawn.a);
	return vec4(color, under_hat ? cover * (1.0 - smoothstep(0.0, 0.004, built_above)) : cover);
}

vec4 built_color(vec2 uv) {
	int part = int(built_part * 8.0 + 0.5);
	if (part == PART_SKIN) {
		return vec4(built_skin(uv), 1.0);
	} else if (part == PART_EYES) {
		return vec4(built_eye(uv), 1.0);
	} else if (part == PART_OUTFIT) {
		return vec4(built_cloth(texture(outfit_paint, uv).rgb, outfit_tone, paint_lights.x), 1.0);
	} else if (part == PART_SHOES) {
		return vec4(built_cloth(texture(shoes_paint, uv).rgb, shoes_tone, paint_lights.y), 1.0);
	} else if (part == PART_HAT) {
		return vec4(built_cloth(texture(hat_paint, uv).rgb, hat_tone, paint_lights.z), 1.0);
	} else if (part == PART_HAIR) {
		return built_hair(uv);
	}
	return vec4(brow_tone, clamp(texture(brow_strands, uv).r * brow_strength, 0.0, 1.0));
}
