// A FRENTE DE QUEM ESTÁ TRANSPARENTE (Fase 25.14.1): a visita montada que chega ou sai. Ela não
// pinta nada, só marca a profundidade do que está na frente, antes das outras malhas. Assim o que
// fica atrás (a cabeça sob o cabelo, a pele sob a gola) não aparece através do resto. O AvatarBody
// a põe só enquanto há transparência.
shader_type spatial;
render_mode depth_draw_always, cull_disabled, unshaded, shadows_disabled;
#include "res://components/avatar/avatar_built.gdshaderinc"

// O AvatarBuilder.Part.OTHER: a película do olho, os cílios e a boca não tapam nada.
const int PART_OTHER = 7;

void vertex() {
	built_part = COLOR.g;
	built_mask = COLOR.r;
	built_above = UV2.x;
}

void fragment() {
	int part = int(built_part * 8.0 + 0.5);
	if (part == PART_OTHER || (part >= PART_HAIR && built_color(UV).a < 0.5)) {
		discard;
	}
	ALPHA = 0.0;
}
