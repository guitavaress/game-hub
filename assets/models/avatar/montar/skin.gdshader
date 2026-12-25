shader_type spatial;
// A PELE do avatar montado (Fase 25.13). A pintura é só o desenho (a cor média dela vale 0,45), e a
// cor vem de fora: por isso qualquer rosto aceita qualquer pele. O lábio e o corado também não
// estão na pintura: o mapa "zones" diz onde, e a cor deles sai da cor da pele.
render_mode diffuse_burley;

uniform vec3 tone : source_color = vec3(0.78, 0.57, 0.43);
uniform sampler2D body_paint : source_color, filter_linear_mipmap_anisotropic;
// Só na cabeça: a pintura e o relevo do rosto, e o mapa do lábio (r) e do corado (g).
uniform bool has_face = false;
uniform sampler2D face_paint : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D face_relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D zones : filter_linear_mipmap, repeat_disable;
uniform sampler2D pores : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

// Onde o rosto mora na pintura da pele (x, y, largura, altura).
const vec4 FACE = vec4(0.770, 0.350, 0.230, 0.350);
const float MIDDLE = 0.45;

void fragment() {
	vec3 drawn = texture(body_paint, UV).rgb;
	vec2 bump = (texture(pores, UV * 34.0).xy * 2.0 - 1.0) * 0.14;
	float lips = 0.0;
	float blush = 0.0;
	if (has_face) {
		// Na borda do recorte as duas pinturas são iguais; a passagem macia é só para os mipmaps.
		vec2 at = (UV - FACE.xy) / FACE.zw;
		vec2 near = smoothstep(vec2(0.0), vec2(0.03), at) * (1.0 - smoothstep(vec2(0.97), vec2(1.0), at));
		float inside = near.x * near.y;
		drawn = mix(drawn, texture(face_paint, at).rgb, inside);
		bump += (texture(face_relief, at).xy * 2.0 - 1.0) * 0.40 * inside;
		vec2 zone = texture(zones, at).rg * inside;
		lips = zone.r;
		blush = zone.g;
	}
	float light = smoothstep(0.03, 0.42, dot(tone, vec3(0.2126, 0.7152, 0.0722)));
	vec3 detail = drawn / MIDDLE;
	// Uma cor de fora do normal (da rede) não chega ao preto nem ao branco que estoura.
	vec3 skin = clamp(tone, vec3(0.012), vec3(0.78));
	skin *= mix(vec3(1.0), mix(vec3(1.10, 0.93, 0.90), vec3(1.06, 0.86, 0.84), light), blush);
	skin *= mix(vec3(1.0), mix(vec3(1.12, 0.84, 0.88), vec3(0.86, 0.52, 0.52), light), lips);
	ALBEDO = min(skin * detail, vec3(0.85));
	NORMAL_MAP = normalize(vec3(bump, 1.0)) * 0.5 + 0.5;
	// A pele escura mostra mais o reflexo do céu, que é azul: com menos dele, ela fica quente.
	ROUGHNESS = mix(mix(0.62, 0.56, light), 0.42, lips);
	SPECULAR = mix(0.24, 0.36, light);
}
