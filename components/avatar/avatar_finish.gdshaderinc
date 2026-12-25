// A PINTURA ORIGINAL DO AVATAR (Fase 25.10), lida por todos os acabamentos: a imagem do
// personagem; no Clássico, a cor de cada faixa do UV (como no avatar_palette.gdshader); e, no
// montado, a de cada parte (avatar_built.gdshaderinc, que pede três linhas no vertex()).
// Quem preenche os valores é o AvatarFinish.
#include "res://components/avatar/avatar_built.gdshaderinc"

uniform sampler2D paint : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
// Abaixo deste alfa o ponto é furo (o recorte do cabelo e da roupa). 0 = sem recorte.
uniform float cut = 0.0;
// Falso na qualidade Leve: sem o relevo da pintura, que lê a imagem mais vezes.
uniform bool detail = true;

uniform bool built = false;
uniform bool zones = false;
uniform vec4 zone_limits = vec4(0.2, 0.36, 0.5, 0.72);
uniform vec3 skin_color : source_color = vec3(1.0);
uniform vec3 eyes_color : source_color = vec3(1.0);
uniform vec3 hair_color : source_color = vec3(1.0);
uniform vec3 shirt_color : source_color = vec3(1.0);
uniform vec3 pants_color : source_color = vec3(1.0);

vec3 zone_color(float v) {
	if (v < zone_limits.x) {
		return skin_color;
	} else if (v < zone_limits.y) {
		return eyes_color;
	} else if (v < zone_limits.z) {
		return hair_color;
	} else if (v < zone_limits.w) {
		return shirt_color;
	}
	return pants_color;
}

vec4 painted(vec2 uv) {
	if (built) {
		return built_color(uv);
	}
	return zones ? vec4(zone_color(uv.y), 1.0) : texture(paint, uv) * tint;
}

// O quanto um ponto da pintura é claro, como o olho vê (0 a 1).
float lightness(vec2 uv) {
	return sqrt(dot(painted(uv).rgb, vec3(0.2126, 0.7152, 0.0722)));
}

// O RELEVO DO MODELO, para quem tem (o astronauta e o tigre). O eixo sai do próprio desenho
// na tela: assim a malha não precisa de tangentes.
vec3 map_normal(vec3 normal, vec3 point, vec2 uv) {
	vec3 px = dFdx(point);
	vec3 py = dFdy(point);
	vec2 ux = dFdx(uv);
	vec2 uy = dFdy(uv);
	vec3 along_x = cross(py, normal);
	vec3 along_y = cross(normal, px);
	vec3 tangent = along_x * ux.x + along_y * uy.x;
	vec3 down = along_x * ux.y + along_y * uy.y;
	float size = max(dot(tangent, tangent), dot(down, down));
	if (size <= 0.0) {
		return normal;
	}
	float turn = sign(dot(px, along_x)) * inversesqrt(size);
	vec2 slope = texture(relief_map, uv).xy * 2.0 - 1.0;
	return normalize(normal + (tangent * slope.x - down * slope.y) * turn);
}

// O RELEVO DA PINTURA: o claro fica alto e o escuro, fundo ("height", em metros). A
// inclinação tem um limite, para um traço preto virar um sulco, e não um rasgo.
vec3 paint_normal(vec3 normal, vec3 point, vec2 uv, float height) {
	vec3 px = dFdx(point);
	vec3 py = dFdy(point);
	float here = lightness(uv);
	float rise_x = lightness(uv + dFdx(uv)) - here;
	float rise_y = lightness(uv + dFdy(uv)) - here;
	vec3 along_x = cross(py, normal);
	vec3 along_y = cross(normal, px);
	float area = dot(px, along_x);
	vec3 slope = (rise_x * along_x + rise_y * along_y) * height * sign(area) / max(abs(area), 1e-9);
	return normalize(normal - slope / (1.0 + length(slope)));
}
