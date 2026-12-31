// O PISO DO CENTRO (Fase 28.5): paralelepípedos assentados em roda em volta da fonte, e em
// fiadas atravessadas nas ruas curtas. Cada pedra é uma conta, e não um pedaço de textura: não há
// ladrilho que se repita. Faixas de pedra clara marcam a volta da fonte, os cinco caminhos e o pé
// das fachadas. Na borda faltam pedras, uma a uma, até sobrar só a grama do campo.
//
// UV2.x: 0 = a praça (o UV é x, z do mundo); 1 = uma rua (o UV é a distância do meio, o quanto se
// andou desde a fonte).
shader_type spatial;
render_mode depth_draw_opaque, cull_back;

uniform sampler2D grain : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 stone_a : source_color = vec3(0.60, 0.535, 0.44);
uniform vec3 stone_b : source_color = vec3(0.50, 0.455, 0.39);
uniform vec3 stone_c : source_color = vec3(0.645, 0.545, 0.445);
uniform vec3 light_stone : source_color = vec3(0.79, 0.725, 0.61);
uniform vec3 joint : source_color = vec3(0.25, 0.225, 0.185);
// O raio do piso, a volta da fonte (de, até), a metade de um caminho e a da rua (m).
uniform float reach = 24.0;
uniform vec2 loop = vec2(4.8, 7.2);
uniform float lane_half = 2.0;
uniform float street_half = 4.3;
// Quantos arcos há em volta (os caminhos saem para eles, o primeiro no norte).
uniform float exits = 5.0;
// Quanto é noite e quanto o chão está molhado (CityDecor).
uniform float night = 0.0;
uniform float wet = 0.0;

// A altura de uma fiada, a largura de uma pedra comum e a de uma pedra de faixa (m).
const float ROW = 0.2;
const float STONE = 0.24;
const float LONG = 0.62;
// Metade da junta e o quanto a pedra é arredondada (m).
const float GAP = 0.008;
const float ROUND = 0.03;
// A cor média da textura do grão.
const float GRAIN_MEAN = 0.60;

varying vec2 ground;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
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
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	// O tamanho de um ponto da tela no chão: longe, as pedras viram a cor média delas.
	float pixel = max(length(dFdx(ground)), length(dFdy(ground)));
	bool is_street = UV2.x > 0.5;

	vec2 size;       // o tamanho desta pedra (ao longo da fiada, de uma fiada à outra)
	vec2 inside;     // onde o ponto cai nela, de 0 a 1
	vec2 id;         // o número dela
	vec2 along;      // para onde a fiada vai, em x e z
	float band = 0.0;
	float missing = 0.0;
	if (is_street) {
		float x = UV.x;
		float row = floor(UV.y / ROW);
		float edge = abs(x) - (street_half - 1.0);
		if (edge > 0.0 && edge < 0.3) {
			// A sarjeta: pedras compridas, uma atrás da outra.
			band = 1.0;
			float shift = hash(vec2(sign(x), 3.0));
			size = vec2(LONG, 0.3);
			inside = vec2(fract(UV.y / LONG + shift), edge / 0.3);
			id = vec2(floor(UV.y / LONG + shift), 900.0 + sign(x));
			along = vec2(0.0, 1.0);
		} else {
			float shift = hash(vec2(row, 5.0));
			size = vec2(STONE, ROW);
			inside = vec2(fract(x / STONE + shift), fract(UV.y / ROW));
			id = vec2(floor(x / STONE + shift), row + 300.0);
			along = vec2(1.0, 0.0);
			missing = 1.0 - (street_half - abs((id.x + 0.5 - shift) * STONE)) / 0.45;
		}
		// O UV da rua está no espaço dela: gira a direção para o mundo.
		vec2 gx = dFdx(ground);
		vec2 gy = dFdy(ground);
		vec2 ux = dFdx(UV);
		vec2 uy = dFdy(UV);
		float det = ux.x * uy.y - uy.x * ux.y;
		vec2 across = (gx * uy.y - gy * ux.y) / (abs(det) > 1e-12 ? det : 1e-12);
		across /= max(length(across), 1e-6);
		vec2 onward = (gy * ux.x - gx * uy.x) / (abs(det) > 1e-12 ? det : 1e-12);
		onward /= max(length(onward), 1e-6);
		along = band > 0.5 ? onward : across;
	} else {
		float r = length(ground);
		vec2 out_dir = ground / max(r, 0.001);
		float row = floor(r / ROW);
		float middle = (row + 0.5) * ROW;
		// Onde o ponto fica em relação ao caminho do arco mais perto.
		float turn = atan(out_dir.x, -out_dir.y) / TAU * exits;
		float aside = (turn - round(turn)) / exits * TAU;
		vec2 lane = vec2(sin(aside), cos(aside)) * r;
		float beside = abs(lane.x) - lane_half + 0.15;
		if (beside > 0.0 && beside < 0.3 && r > loop.y + 0.2 && r < 15.4) {
			band = 1.0;
			size = vec2(LONG, 0.3);
			inside = vec2(fract(lane.y / LONG), beside / 0.3);
			id = vec2(floor(lane.y / LONG), 500.0 + round(turn) * 2.0 + step(0.0, lane.x));
			float axis = round(turn) / exits * TAU;
			along = vec2(sin(axis), -cos(axis));
		} else {
			band = max(step(abs(middle - loop.x + 0.1), 0.15), max(step(abs(middle - loop.y - 0.1), 0.15), step(abs(middle - 15.6), 0.15)));
			float count = max(round(TAU * middle / mix(STONE, LONG, band)), 5.0);
			float angle = (atan(ground.x, ground.y) / TAU + 0.5 + hash(vec2(row, 1.0))) * count;
			size = vec2(TAU * middle / count, ROW);
			inside = vec2(fract(angle), fract(r / ROW));
			id = vec2(mod(floor(angle), count), row);
			along = vec2(out_dir.y, -out_dir.x);
			missing = 1.0 - (reach - middle) / 1.3;
		}
	}
	if (missing > 0.0 && hash(id + 17.0) < missing) {
		discard;
	}
	vec2 onto = vec2(-along.y, along.x);  // de uma fiada à outra
	if (!is_street && dot(onto, ground) < 0.0) {
		onto = -onto;
	}

	// A pedra: um retângulo de cantos redondos. "away" é negativo dentro dela.
	vec2 spot = (inside - 0.5) * size;
	vec2 past = abs(spot) - (size * 0.5 - GAP - ROUND);
	float away = length(max(past, 0.0)) + min(max(past.x, past.y), 0.0) - ROUND;
	float detail = 1.0 - smoothstep(0.05, 0.16, pixel);
	float is_stone = 1.0 - smoothstep(-0.006, 0.006 + pixel * 0.5, away);
	is_stone = mix(0.86, is_stone, detail);

	float luck = hash(id);
	float luck_b = hash(id + 41.0);
	vec3 color = mix(mix(stone_a, stone_b, smoothstep(0.35, 0.65, luck)), stone_c, step(0.78, luck_b));
	color *= 0.86 + 0.28 * hash(id + 71.0);
	vec3 pale = light_stone * (0.90 + 0.18 * luck);
	color = mix(color, pale, band);
	// O grão da pedra, e as manchas largas de uso e de sujeira.
	float speck = texture(grain, ground * 0.9 + luck * 7.0).r / GRAIN_MEAN;
	color *= mix(1.0, clamp(speck, 0.6, 1.4), 0.75 * detail);
	float worn = noise(ground * 0.33) * 0.6 + noise(ground * 1.3 + 9.0) * 0.4;
	color *= 0.84 + 0.30 * worn;
	vec3 dirt = joint * (0.8 + 0.5 * noise(ground * 3.0));
	ALBEDO = mix(dirt, color, is_stone);

	// O relevo: a quina de cada pedra cai para a junta, e nenhuma está bem nivelada.
	vec2 fall = max(past.x, past.y) > 0.0 ? max(past, 0.0) : vec2(step(past.y, past.x), step(past.x, past.y));
	fall = normalize(fall + 1e-5) * sign(spot);
	float lip = smoothstep(-0.034, 0.0, away);
	vec2 tilt = fall * lip * 0.75 + (vec2(luck, luck_b) - 0.5) * 0.09;
	tilt *= detail;
	vec3 bump = normalize(vec3(along.x * tilt.x + onto.x * tilt.y, 1.0, along.y * tilt.x + onto.y * tilt.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(bump, 0.0)).xyz);

	// Molhado: mais escuro, e a água parada nas juntas e nos baixios brilha.
	float pool = wet * clamp((1.0 - is_stone) + smoothstep(0.50, 0.30, worn), 0.0, 1.0);
	ALBEDO *= 1.0 - 0.42 * wet;
	float dry = mix(0.86, 0.60, night) + 0.10 * (1.0 - is_stone);
	ROUGHNESS = mix(mix(dry, 0.34, wet), 0.06, pool);
	SPECULAR = 0.45;
	// A junta é funda: recebe menos céu.
	AO = mix(0.55, 1.0, is_stone);
	AO_LIGHT_AFFECT = 0.25;
}
