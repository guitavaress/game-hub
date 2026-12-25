// O vidro do espelho (Fase 13.10): mostra a imagem da câmera do espelho
// (um SubViewport), espelhada na horizontal, sem luz própria. Um toque frio e
// um escurecido nas bordas dão cara de vidro.
shader_type spatial;
render_mode unshaded, cull_back;

// A luz do reflexo como ela é (linear, e pode passar de 1): o filme é o da tela.
uniform sampler2D reflection : filter_linear;
// O brilho máximo do vidro: o da barra em cima da moldura. Acima dele, o brilho da tela (glow)
// espalharia um véu: um avatar claro, uma luminária, um refletor da cidade na janela.
uniform float limit = 0.9;
uniform vec3 tint : source_color = vec3(0.93, 0.96, 1.0);

void fragment() {
	// A imagem da câmera vem "de dentro do espelho": a direita dela é a
	// esquerda de quem olha. Por isso o x é invertido.
	vec3 color = texture(reflection, vec2(1.0 - UV.x, UV.y)).rgb;
	// Até o joelho, a luz passa como é; dali em diante ela chega ao limite aos poucos, sem mudar a cor.
	float knee = limit * 0.5;
	float top = max(color.r, max(color.g, color.b));
	if (top > knee) {
		color *= (limit - (limit - knee) * exp((knee - top) / (limit - knee))) / top;
	}
	vec2 edge = min(UV, 1.0 - UV);
	float vignette = smoothstep(0.0, 0.06, min(edge.x, edge.y));
	ALBEDO = color * tint * mix(0.75, 1.0, vignette);
}
