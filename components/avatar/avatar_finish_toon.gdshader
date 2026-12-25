// O CONTORNO DE DESENHO (Fase 25.10): a pintura original em três tons de luz. A linha escura
// em volta é outra passada (avatar_finish_outline).
shader_type spatial;
#include "res://components/avatar/avatar_finish.gdshaderinc"

// Onde a luz passa de um tom para o outro, e a suavidade da passagem.
const float MIDDLE_FROM = 0.02;
const float BRIGHT_FROM = 0.55;
const float SOFT = 0.025;
const float MIDDLE = 0.62;

void vertex() {
	built_part = COLOR.g;
	built_mask = COLOR.r;
	built_above = UV2.x;
}

void fragment() {
	vec4 color = painted(UV);
	if (color.a < cut) {
		discard;
	}
	ALBEDO = color.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float facing = dot(NORMAL, LIGHT);
	float tone = MIDDLE * smoothstep(MIDDLE_FROM - SOFT, MIDDLE_FROM + SOFT, facing)
			+ (1.0 - MIDDLE) * smoothstep(BRIGHT_FROM - SOFT, BRIGHT_FROM + SOFT, facing);
	// A sombra do sol também tem a borda dura do desenho.
	float reach = LIGHT_IS_DIRECTIONAL ? smoothstep(0.35, 0.65, ATTENUATION) : ATTENUATION;
	DIFFUSE_LIGHT += tone * reach * LIGHT_COLOR / PI;
}
