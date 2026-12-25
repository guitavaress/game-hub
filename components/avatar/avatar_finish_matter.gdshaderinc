// A conta do neon, do ouro e da argila (Fase 25.10), usada pelo corpo (avatar_finish) e pelo
// vidro do visor (avatar_finish_glass).

// Os números do AvatarFinish: 1 neon, 2 ouro, 3 argila.
uniform int finish = 1;

const vec3 GOLD = vec3(1.0, 0.70, 0.27);
// A argila cinza de escultor. A vermelha, na luz da casa, parecia pele: gente sem roupa.
const vec3 CLAY = vec3(0.27, 0.215, 0.175);
// À noite quase não há o que refletir na rua: um fio de luz própria segura a cor dos dois.
const float GOLD_NIGHT = 0.07;
const float CLAY_NIGHT = 0.09;
// A luz do espelho é forte e o filme dele desbota: sem isto, a argila sai branca.
const float CLAY_IN_MIRROR = 0.7;
// O neon de quem não tem cor (o esqueleto, o astronauta branco).
const vec3 NEON_PLAIN = vec3(0.05, 0.75, 1.0);
const float NEON_RIM = 1.5;
const float NEON_LINE = 1.6;
// A largura (m) do traço aceso, de perto; de longe ele tem pelo menos um ponto da tela.
const float NEON_LINE_WIDTH = 0.0022;

// A cor média da pintura inteira.
varying flat vec3 accent;

struct Matter {
	vec3 normal;
	vec3 albedo;
	float metallic;
	float roughness;
	float specular;
	vec3 emission;
};

void vertex() {
	built_part = COLOR.g;
	built_mask = COLOR.r;
	built_above = UV2.x;
	accent = built ? outfit_tone : zones ? shirt_color : textureLod(paint, vec2(0.5), 20.0).rgb * tint.rgb;
}

// Uma cor da pintura no máximo de brilho e de cor. O cinza não tem cor: vale a "plain".
vec3 vivid(vec3 color, vec3 plain) {
	float most = max(color.r, max(color.g, color.b));
	float least = min(color.r, min(color.g, color.b));
	float strength = most > 0.0 ? (most - least) / most : 0.0;
	vec3 pure = most > least ? (color - least) / (most - least) : plain;
	return mix(plain, pure * 0.92 + 0.08, smoothstep(0.25, 0.55, strength) * smoothstep(0.01, 0.05, most));
}

// Onde a pintura muda de cor de repente: é o traço que acende.
float paint_line(vec2 uv, vec3 point) {
	float reach = max(1.0, NEON_LINE_WIDTH / max(length(dFdx(point)), 1e-6)) * 0.5;
	vec2 x = dFdx(uv) * reach;
	vec2 y = dFdy(uv) * reach;
	vec3 across = sqrt(painted(uv + x).rgb) - sqrt(painted(uv - x).rgb);
	vec3 along = sqrt(painted(uv + y).rgb) - sqrt(painted(uv - y).rgb);
	return smoothstep(0.12, 0.45, sqrt(dot(across, across) + dot(along, along)));
}

// A SALA QUE O ESPELHO NÃO TEM: a câmera dele não vê reflexo nenhum, e um metal ali fica
// preto. Esta é uma sala de mentira (o teto claro, o chão escuro e uma janela), que a luz
// de verdade ainda acende e apaga.
float studio(vec3 toward) {
	float room = mix(0.16, 0.62, smoothstep(-0.7, 0.75, toward.y));
	float horizon = 0.75 * smoothstep(0.16, 0.0, abs(toward.y - 0.02));
	float window = 1.9 * smoothstep(0.80, 0.93, dot(toward, normalize(vec3(0.55, 0.62, 0.56))));
	float other = 0.9 * smoothstep(0.86, 0.95, dot(toward, normalize(vec3(-0.72, 0.35, -0.6))));
	return room * (1.0 - horizon * 0.6) + window + other;
}

Matter matter(vec2 uv, vec3 normal, vec3 point, vec3 view, vec3 average, mat4 to_world, uint seen_layers) {
	Matter m;
	m.normal = normal;
	m.metallic = 0.0;
	m.emission = vec3(0.0);
	if (detail) {
		m.normal = map_normal(m.normal, point, uv);
	}
	float light = lightness(uv);
	// A câmera do espelho é a única que não vê a camada 1, a da sala.
	bool mirrored = (seen_layers & 1u) == 0u;
	if (finish == 1) {
		vec3 near_color = zones || built ? painted(uv).rgb : textureLod(paint, uv, 4.0).rgb * tint.rgb;
		vec3 glow = vivid(near_color, vivid(average, NEON_PLAIN));
		// Uma peça inteira preta (o remendo do pescoço) não acende.
		glow *= smoothstep(0.03, 0.05, max(average.r, max(average.g, average.b)));
		float rim = pow(1.0 - clamp(dot(normal, view), 0.0, 1.0), 3.5);
		m.albedo = glow * 0.012 + 0.006;
		m.roughness = 0.38;
		m.specular = 0.5;
		m.emission = glow * (rim * NEON_RIM + (detail ? paint_line(uv, point) * NEON_LINE : 0.0) + light * 0.02);
	} else if (finish == 2) {
		if (detail) {
			m.normal = paint_normal(m.normal, point, uv, 0.004);
		}
		m.albedo = GOLD * mix(0.2, 1.0, smoothstep(0.05, 0.55, light));
		m.roughness = mix(0.46, 0.34, light);
		m.specular = 0.5;
		m.metallic = 1.0;
		vec3 toward = (to_world * vec4(reflect(-view, m.normal), 0.0)).xyz;
		if (mirrored) {
			m.albedo *= GOLD * studio(toward) * 0.75;
			m.metallic = 0.0;
		} else {
			m.emission = m.albedo * studio(toward) * GOLD_NIGHT;
		}
	} else {
		if (detail) {
			m.normal = paint_normal(m.normal, point, uv, 0.0025);
		}
		m.albedo = CLAY * mix(0.5, 1.0, smoothstep(0.05, 0.5, light));
		if (mirrored) {
			m.albedo *= CLAY_IN_MIRROR;
		} else {
			m.emission = m.albedo * CLAY_NIGHT;
		}
		m.roughness = 0.95;
		m.specular = 0.2;
	}
	return m;
}
