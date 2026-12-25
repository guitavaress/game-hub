shader_type spatial;
// A SOBRANCELHA e os CÍLIOS do avatar montado (Fase 25.13): a pintura diz só onde há fio.
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 tone : source_color = vec3(0.1, 0.06, 0.04);
uniform sampler2D strands : filter_linear_mipmap_anisotropic;
uniform float strength = 1.0;

void fragment() {
	ALBEDO = tone;
	ALPHA *= clamp(texture(strands, UV).r * strength, 0.0, 1.0);
	ROUGHNESS = 0.8;
	SPECULAR = 0.1;
}
