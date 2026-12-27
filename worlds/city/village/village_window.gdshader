// O VIDRO DAS JANELAS DA VILA (Fase 26.14): escuro e liso, com o reflexo do céu, e a luz de
// um cômodo LÁ DENTRO. A luz fica num plano atrás do vidro: quem anda na rua a vê deslizar.
//   room = 1  a sala acesa: a luz enche a janela e é mais forte num ponto (a lareira);
//   room = 0  a brasa: só um resto de fogo no pé da janela, com falhas.
// "glow" é a força no ponto mais claro. Quem manda nele é a hora (VillageHouse, Village).
shader_type spatial;

uniform vec3 glass_color : source_color = vec3(0.045, 0.05, 0.06);
uniform vec3 glow_color : source_color = vec3(1.0, 0.62, 0.27);
uniform float glow = 0.0;
uniform float room : hint_range(0.0, 1.0) = 1.0;

// A luz fica a esta distância atrás do vidro, e no máximo desliza este tanto (m).
const float ROOM_DEPTH = 0.55;
const float MAX_SLIDE = 0.7;
// O peitoril e a verga das janelas do kit, no espaço da peça (m).
const float SILL = 1.06;
const float LINTEL = 2.55;

varying vec2 pane;
varying vec3 look;
// Um sorteio por janela: nenhuma tem a luz no mesmo lugar.
varying flat float luck;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	pane = VERTEX.xy;
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	look = transpose(mat3(MODEL_MATRIX)) * (at - CAMERA_POSITION_WORLD);
	luck = hash(floor(MODEL_MATRIX[3].xz * 4.0) + floor(MODEL_MATRIX[3].y * 7.0));
}

void fragment() {
	vec3 ray = normalize(look);
	vec2 slide = ray.xy / max(abs(ray.z), 0.2) * ROOM_DEPTH;
	vec2 inside = pane + clamp(slide, vec2(-MAX_SLIDE), vec2(MAX_SLIDE));
	float height = clamp((inside.y - SILL) / (LINTEL - SILL), 0.0, 1.0);

	// A sala: um ponto claro, e o resto do cômodo iluminado por ele.
	vec2 source = vec2((luck - 0.5) * 0.9, mix(1.4, 1.8, fract(luck * 7.0)));
	float hearth = exp(-dot(inside - source, inside - source) * 2.6);
	float lit = (0.30 + 0.70 * hearth) * mix(1.0, 0.72, height);

	// A brasa: um brilho baixo e macio que sobe do pé da janela e some no escuro. Sem recorte:
	// com a mancha marcada, de perto parecia um incêndio.
	float coals = noise(inside * vec2(2.2, 1.6) + luck * 31.0);
	float side = inside.x - source.x;
	float ember = pow(1.0 - height, 3.5) * mix(0.35, 0.75, coals) * mix(0.45, 1.0, exp(-side * side * 3.0));

	float power = mix(ember, lit, room);
	// O fogo respira, cada janela no seu tempo.
	power *= 1.0 + 0.07 * sin(TIME * (1.7 + luck) + luck * 40.0) * sin(TIME * 0.9 + luck * 17.0);
	ALBEDO = glass_color;
	ROUGHNESS = 0.08;
	SPECULAR = 0.6;
	// Onde a luz é fraca ela é mais vermelha, como a do fogo.
	EMISSION = glow_color * mix(vec3(1.0, 0.74, 0.58), vec3(1.0), clamp(power * 1.4, 0.0, 1.0)) * power * glow;
}
