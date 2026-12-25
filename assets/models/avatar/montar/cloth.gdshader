shader_type spatial;
// O PANO do avatar montado (Fase 25.13): roupa, calçado e chapéu. O tom troca a cor e guarda a luz
// da pintura; COLOR.r diz onde ele vale.
render_mode cull_disabled;

uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic;
uniform bool has_relief = false;
uniform bool tinted = false;
uniform vec3 tone : source_color = vec3(1.0);
// A luz média da parte pintada (AvatarPiece.paint_light).
uniform float paint_light = 0.2;
uniform float rough = 0.88;

// O teto da pintura da galeria (Fase 25.3): acima dele, o pano branco estoura no sol.
const float CEILING = 0.55;

void fragment() {
	vec3 color = texture(paint, UV).rgb;
	if (tinted) {
		float light = dot(color, vec3(0.2126, 0.7152, 0.0722)) / max(paint_light, 0.004);
		vec3 dyed = tone * mix(1.0, light, 0.85);
		// Pelo canal mais forte: pela luz média, um vermelho vivo passava muito do branco e brilhava.
		dyed *= min(1.0, CEILING / max(max(dyed.r, max(dyed.g, dyed.b)), 0.001));
		color = mix(color, dyed, COLOR.r);
	}
	ALBEDO = color;
	if (has_relief) {
		NORMAL_MAP = texture(relief, UV).rgb;
	}
	ROUGHNESS = rough;
	SPECULAR = 0.3;
}
