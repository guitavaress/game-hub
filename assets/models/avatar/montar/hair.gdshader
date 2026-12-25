shader_type spatial;
// O CABELO do avatar montado (Fase 25.13). A borda é macia: o miolo escreve a profundidade e a
// ponta do fio se mistura. Debaixo de um chapéu, ele some pela ALTURA acima da barra (UV2.x, em
// metros), e não por triângulo inteiro: o corte sai liso.
render_mode depth_prepass_alpha, cull_disabled, diffuse_burley;

uniform vec3 tone : source_color = vec3(0.2, 0.12, 0.07);
uniform sampler2D strands : source_color, filter_linear_mipmap_anisotropic;
uniform bool under_hat = false;
// O afro: a luz é a da bola inteira, e o avesso é igual ao direito.
uniform bool round_light = false;
uniform float rough = 0.6;

void vertex() {
	if (IN_SHADOW_PASS) {
		VERTEX += NORMAL * 0.005;    // colado na pele, ele fazia uma sombra pontilhada na testa
	}
}

void fragment() {
	vec4 drawn = texture(strands, UV);
	float light = drawn.r / 0.3;
	ALBEDO = min(tone * 0.8 * mix(0.55, 1.0, clamp(light, 0.0, 1.0)) * mix(1.0, light, 0.7), vec3(0.62));
	ALPHA *= smoothstep(0.12, 0.75, drawn.a);
	if (under_hat) {
		ALPHA *= 1.0 - smoothstep(0.0, 0.004, UV2.x);
	}
	if (IN_SHADOW_PASS && ALPHA < 0.5) {
		discard;                     // a franja que mal se vê não faz sombra na testa
	}
	ROUGHNESS = rough;
	SPECULAR = 0.12;
	if (!FRONT_FACING) {
		if (round_light) {
			NORMAL = -NORMAL;
		} else {
			ALBEDO *= 0.6;
		}
	}
}
