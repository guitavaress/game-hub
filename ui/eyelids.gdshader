shader_type canvas_item;
// As pálpebras (Fase 23.12): duas faixas escuras, de cima e de baixo, com a
// borda curva e macia. "closed" = 0 aberto, 1 fechado (tudo preto).

uniform float closed : hint_range(0.0, 1.0) = 0.0;
const float SOFT = 0.13;

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	// A abertura é mais alta no meio (o formato do olho), e a pálpebra de cima
	// anda mais que a de baixo: a fresta fecha um pouco abaixo do meio.
	float opening = (1.0 - closed) * (1.0 - 0.3 * x * x);
	float away = abs(UV.y - (0.5 + 0.08 * closed));
	float lid = smoothstep(opening - SOFT, opening, away);
	COLOR = vec4(0.012, 0.008, 0.01, max(lid, closed * 0.35)) * vec4(vec3(1.0 - closed), 1.0);
}
