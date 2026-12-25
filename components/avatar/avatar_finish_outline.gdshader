// A LINHA EM VOLTA do contorno de desenho (Fase 25.10): o corpo de novo, um pouco maior e só
// com o lado de trás. O que sobra em volta do corpo da frente é a linha.
//
// A largura é da TELA, e não do corpo: de perto ela não engrossa. De longe ela afina até o
// limite de um ponto, e por isso não some nem vira um borrão.
shader_type spatial;
render_mode cull_front, unshaded, shadows_disabled;
#include "res://components/avatar/avatar_finish.gdshaderinc"

uniform vec3 line_color : source_color = vec3(0.055, 0.045, 0.07);
// Acima de 1, a linha brilha (o neon do Clássico, que não tem traços na pintura).
uniform float strength = 1.0;
// A largura, em partes da altura da tela (0,0022 = 2,4 pontos em 1080), e a maior no corpo (m).
uniform float width = 0.0022;
uniform float most_meters = 0.011;

varying vec3 body_point;
varying float pixel_meters;

void vertex() {
	built_part = COLOR.g;
	built_mask = COLOR.r;
	built_above = UV2.x;
	body_point = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec4 spot = PROJECTION_MATRIX * vec4(body_point, 1.0);
	pixel_meters = 2.0 * abs(spot.w) / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float pixels = max(1.0, min(width * VIEWPORT_SIZE.y, most_meters / pixel_meters));
	vec2 out_ward = (PROJECTION_MATRIX * vec4(MODELVIEW_NORMAL_MATRIX * NORMAL, 0.0)).xy * VIEWPORT_SIZE;
	spot.xy += out_ward / max(length(out_ward), 1e-6) * 2.0 * pixels / VIEWPORT_SIZE * spot.w;
	// Na sombra, a linha não existe: a sombra é a do corpo.
	POSITION = IN_SHADOW_PASS ? vec4(0.0, 0.0, 0.0, 1.0) : spot;
}

void fragment() {
	// A cabeça escondida do Clássico (1ª pessoa) é um ponto só: alargado, viraria uma mancha.
	// Ali o corpo quase não anda de um ponto da tela para o outro.
	bool collapsed = length(fwidth(body_point)) < pixel_meters * 0.25;
	if (collapsed || (cut > 0.0 && painted(UV).a < cut)) {
		discard;
	}
	ALBEDO = line_color * strength;
}
