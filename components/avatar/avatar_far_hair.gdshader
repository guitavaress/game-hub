// O CABELO E A SOBRANCELHA do avatar montado, de longe (Fase 25.14), num desenho só. A borda, o
// chapéu e a sombra seguem o assets/models/avatar/montar/hair.gdshader.
shader_type spatial;
render_mode depth_prepass_alpha, cull_disabled, diffuse_burley;
#include "res://components/avatar/avatar_built.gdshaderinc"

uniform bool round_light = false;

void vertex() {
	built_part = COLOR.g;
	built_mask = COLOR.r;
	built_above = UV2.x;
	if (IN_SHADOW_PASS) {
		VERTEX += NORMAL * 0.005;
	}
}

void fragment() {
	vec4 color = built_color(UV);
	ALBEDO = color.rgb;
	ALPHA *= color.a;  // ela chega com a transparência da visita
	if (IN_SHADOW_PASS && ALPHA < 0.5) {
		discard;
	}
	ROUGHNESS = round_light ? 0.95 : 0.6;
	SPECULAR = 0.12;
	if (!FRONT_FACING) {
		if (round_light) {
			NORMAL = -NORMAL;
		} else {
			ALBEDO *= 0.6;
		}
	}
}
