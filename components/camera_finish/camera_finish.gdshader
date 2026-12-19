shader_type canvas_item;
// O acabamento de câmera (Fase 22.4): lê a imagem da tela (o 3D já desenhado)
// e aplica três toques leves de lente de cinema, por cima do mundo e por baixo
// do HUD e dos menus:
//   - franja de cor: o vermelho e o azul se afastam um pouquinho do verde, mais
//     nas bordas que no centro (aberração cromática);
//   - vinheta: as bordas escurecem de leve, e o olhar vai para o centro;
//   - grão: um chuvisco fino de filme, que muda a cada quadro.
// Os valores de partida vieram do mock da fase ("combo2", 2026-12-15).

uniform sampler2D screen_texture : hint_screen_texture, filter_linear, repeat_disable;
// Quanto as bordas escurecem (0 = nada; 0.35 = até 35% mais escuro no canto).
uniform float vignette : hint_range(0.0, 1.0) = 0.35;
// Força do grão (0 = sem grão).
uniform float grain : hint_range(0.0, 0.2) = 0.03;
// Quanto o vermelho e o azul se afastam (fração da distância ao centro).
uniform float fringe : hint_range(0.0, 0.02) = 0.003;

// Um número "aleatório" de 0 a 1 por ponto, sem seno (o seno de números
// grandes perde precisão em algumas placas e faz desenhos no grão).
float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	// Do centro da tela até este ponto (-0.5 a 0.5).
	vec2 d = uv - 0.5;
	vec3 color = vec3(
			texture(screen_texture, uv + d * fringe).r,
			texture(screen_texture, uv).g,
			texture(screen_texture, uv - d * fringe).b);
	// A vinheta é um pouco mais larga na horizontal (a tela é larga).
	color *= 1.0 - vignette * smoothstep(0.35, 0.95, length(d * vec2(1.0, 0.7)) * 1.6);
	// O grão muda a cada quadro: o TIME desloca o ponto sorteado.
	float noise = hash(floor(FRAGCOORD.xy) + fract(TIME * 7.13) * 1013.0) - 0.5;
	COLOR = vec4(color + noise * grain, 1.0);
}
