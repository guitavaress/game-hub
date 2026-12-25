shader_type spatial;
// O OLHO do avatar montado (Fase 25.13). A íris da pintura é cinza (a cor média dela vale 0,45) e a
// cor vem de fora. O branco escurece para a borda, como na sombra da pálpebra.
uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 tone : source_color = vec3(0.29, 0.17, 0.09);

void fragment() {
	vec3 color = texture(paint, UV).rgb;
	float far = min(distance(UV, vec2(0.288, 0.709)), distance(UV, vec2(0.702, 0.296)));
	float iris = 1.0 - smoothstep(0.105, 0.122, far);
	vec3 white = color * mix(0.70, 0.38, smoothstep(0.10, 0.24, far));
	ALBEDO = mix(white, min(color / 0.45, vec3(1.7)) * clamp(tone, vec3(0.004), vec3(0.6)) * 0.9, iris);
	ROUGHNESS = 0.22;
	SPECULAR = 0.5;
}
