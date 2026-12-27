// A barriga de vidro do robô lampião (Fase 26.11), que se enche de luz de
// baixo para cima. Quem manda é um número por robô, sem trocar o material:
//
//   belly.set_instance_shader_parameter("fill", 0.42)   # de 0,0 a 1,0
//
// O modelo guarda a altura no UV: UV.y = 0 embaixo e 1 em cima (UV.x dá a
// volta, com a emenda nas costas). O vidro é opaco de propósito: não entra na
// fila das transparências, e a perna que sobe por dentro do corpo não aparece.
shader_type spatial;

instance uniform float fill : hint_range(0.0, 1.0) = 0.0;

uniform vec3 empty_color : source_color = vec3(0.80, 0.71, 0.58);
uniform vec3 deep_color : source_color = vec3(1.0, 0.50, 0.14);
uniform vec3 surface_color : source_color = vec3(1.0, 0.80, 0.46);
// A força da luz do líquido; com o brilho (glow) do hub, acima de 1 já vaza.
uniform float energy = 1.35;

void fragment() {
	// A superfície balança de leve. Vazia e cheia, a linha sai do vidro.
	float wave = sin(UV.x * TAU * 3.0 + TIME * 1.7) * 0.007 + sin(UV.x * TAU * 2.0 - TIME * 1.1) * 0.006;
	float line = mix(-0.04, 1.04, fill) + wave * smoothstep(0.0, 0.06, fill) * smoothstep(1.0, 0.94, fill);
	float below = line - UV.y;
	float lit = smoothstep(-0.006, 0.006, below);
	// Mais claro perto da superfície, e um redemoinho lento por dentro.
	float near_surface = exp(-max(below, 0.0) * 9.0);
	float swirl = 0.92 + 0.08 * sin(UV.y * 19.0 - TIME * 0.9 + sin(UV.x * TAU * 2.0 + TIME * 0.5) * 1.6);
	// A luz do líquido sobe pelo vidro vazio, logo acima da linha.
	float spill = (1.0 - lit) * exp(min(below, 0.0) * 7.0) * smoothstep(0.0, 0.05, fill);
	// A beirada do vidro mais clara que o meio: ele parece redondo mesmo apagado.
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - facing, 3.0);

	// Vazio, é vidro leitoso, escuro no fundo e em cima (a sombra das rodas).
	float hollow = 0.42 + 0.58 * smoothstep(0.0, 0.35, UV.y) * smoothstep(1.0, 0.65, UV.y);
	ALBEDO = mix(empty_color * (hollow + 0.3 * rim), deep_color * 0.5, lit);
	EMISSION = mix(deep_color, surface_color, max(near_surface, 0.75 * facing * facing * facing)) * energy * swirl * (1.0 - 0.35 * rim) * lit
			+ deep_color * spill * 0.35;
	ROUGHNESS = 0.14;
	SPECULAR = 0.5;
}
