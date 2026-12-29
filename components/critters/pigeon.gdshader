// O POMBO (Fase 28.9): a pose e a cor de cada um, num lote só (MultiMesh). O modelo é o
// assets/models/critters/pigeon.glb, que sai com as asas abertas; o que cada vértice leva está no
// tools/blender/gerar_pombo.py. Quem escreve a pose é o PigeonFlock (_write), 8 números por pombo:
//
//   COLOR.r   a asa: de 0 (fechada) a 1 (aberta, planando), e daí a 2 (batendo com toda a força)
//   COLOR.g   em que ponto da batida ela está, de 0 a 1
//   COLOR.b   em que ponto do passo ele está, de 0 a 1 (um passo com cada pé)
//   COLOR.a   o tamanho do passo (m); de 0 a -1, os pés se recolhem para o voo
//   CUSTOM.r  o bico: 0 = em pé, 1 = no chão; -1 = dormindo, com a cabeça encolhida
//   CUSTOM.g  quanto a cabeça está à frente do corpo (m): o vaivém de quem anda
//   CUSTOM.b  para que lado ele olha (rad)
//   CUSTOM.a  o tom, de 0 a 1: cinza, claro ou malhado
shader_type spatial;
render_mode cull_disabled;

uniform vec3 gray_color : source_color = vec3(0.50, 0.54, 0.60);
uniform vec3 light_color : source_color = vec3(0.84, 0.83, 0.81);
uniform vec3 dark_color : source_color = vec3(0.24, 0.27, 0.33);
uniform vec3 bar_color : source_color = vec3(0.13, 0.14, 0.17);
uniform vec3 rust_color : source_color = vec3(0.52, 0.34, 0.27);
uniform vec3 white_color : source_color = vec3(0.92, 0.92, 0.90);
uniform vec3 green_color : source_color = vec3(0.13, 0.46, 0.36);
uniform vec3 purple_color : source_color = vec3(0.47, 0.22, 0.52);
uniform vec3 foot_color : source_color = vec3(0.80, 0.33, 0.33);
uniform vec3 beak_color : source_color = vec3(0.16, 0.15, 0.17);
uniform vec3 eye_color : source_color = vec3(0.95, 0.45, 0.12);

// As partes (UV2.x) e as juntas dele, em (y, z). O OMBRO é (x, y).
const int HEAD = 1;
const int LEG_LEFT = 2;
const int LEG_RIGHT = 3;
const int WING_LEFT = 4;
const int WING_RIGHT = 5;
const int TAIL = 6;
const vec2 HIP_AT = vec2(0.069, 0.000);
const vec2 NECK_AT = vec2(0.134, 0.056);
const vec2 HEAD_AT = vec2(0.207, 0.088);
const vec2 TAIL_AT = vec2(0.089, -0.098);
const vec2 SHOULDER_AT = vec2(0.036, 0.126);
const float WRIST = 0.45;
const float WRIST_X = 0.154;

varying vec3 rest;
varying flat int part;
varying flat float tone;
varying flat float folded;

// Gira (y, z) em volta de uma junta: positivo leva a frente para baixo.
vec2 pitch(vec2 yz, float angle) {
	return vec2(yz.x * cos(angle) - yz.y * sin(angle), yz.y * cos(angle) + yz.x * sin(angle));
}

// Gira (x, y) em volta de uma junta: positivo levanta a ponta da asa.
vec2 lift(vec2 xy, float angle) {
	return vec2(xy.x * cos(angle) - xy.y * sin(angle), xy.y * cos(angle) + xy.x * sin(angle));
}

void vertex() {
	float open = clamp(COLOR.r, 0.0, 1.0);
	float power = clamp(COLOR.r - 1.0, 0.0, 1.0);
	float beat = COLOR.g * TAU;
	float peck = max(INSTANCE_CUSTOM.r, 0.0);
	float sleep = max(-INSTANCE_CUSTOM.r, 0.0);
	float follow = UV2.y;
	part = int(round(UV2.x));
	tone = INSTANCE_CUSTOM.a;
	folded = 1.0 - open;
	rest = VERTEX;
	vec3 p = VERTEX;
	vec3 n = NORMAL;

	if (part == WING_LEFT || part == WING_RIGHT) {
		float side = part == WING_LEFT ? 1.0 : -1.0;
		p.x *= side;
		n.x *= side;
		// O braço bate, a mão vem atrasada (a ponta dobra ao contrário) e se encolhe ao subir.
		float arm = mix(0.16, 0.34, power) + power * 1.02 * sin(beat);
		float hand = power * 0.5 * (sin(beat - 1.0) - sin(beat));
		if (UV.x > WRIST) {
			p.xy = vec2(WRIST_X, SHOULDER_AT.y) + lift(p.xy - vec2(WRIST_X, SHOULDER_AT.y), hand);
			n.xy = lift(n.xy, hand);
		}
		float reach = 1.0 - 0.28 * power * max(cos(beat), 0.0);
		p.xy = SHOULDER_AT + lift((p.xy - SHOULDER_AT) * vec2(reach, 1.0), arm);
		n.xy = lift(n.xy, arm);
		float unfold = smoothstep(0.0, 1.0, open);
		p = mix(vec3(CUSTOM0.x * side, CUSTOM0.yz), p, unfold);
		n = normalize(mix(vec3(CUSTOM1.x * side, CUSTOM1.yz), n, unfold));
		p.x *= side;
		n.x *= side;
	} else if (part == TAIL) {
		// Aberto em leque no voo; ao subir e ao pousar, ele ainda baixa e freia.
		float fan = open * (0.45 + 0.55 * power);
		p.x *= 1.0 + 2.8 * fan * UV.y;
		p.yz = TAIL_AT + pitch(p.yz - TAIL_AT, -0.35 * fan * power);
	} else if (part == HEAD) {
		float turn = INSTANCE_CUSTOM.b * follow;
		p.xz = vec2(0.0, 0.074) + vec2(p.x * cos(turn) + (p.z - 0.074) * sin(turn), (p.z - 0.074) * cos(turn) - p.x * sin(turn));
		n.xz = vec2(n.x * cos(turn) + n.z * sin(turn), n.z * cos(turn) - n.x * sin(turn));
		p.z += INSTANCE_CUSTOM.g * follow;
		// Ciscando, o pescoço dobra; voando, ele aponta para a frente. A cabeça desfaz uma
		// parte do giro ciscando, e o giro todo voando.
		float level = -(0.50 * peck + 0.62 * open) * smoothstep(0.8, 1.0, follow);
		p.yz = HEAD_AT + pitch(p.yz - HEAD_AT, level);
		float bend = (1.50 * peck + 0.62 * open) * follow;
		p.yz = NECK_AT + pitch(p.yz - NECK_AT, bend);
		n.yz = pitch(n.yz, bend + level);
		// Dormindo: a cabeça afunda no peito, e as penas do pescoço estufam.
		p.yz -= vec2(0.034, 0.020) * sleep * follow;
		p.x *= 1.0 + 0.45 * sleep * follow * (1.0 - follow) * 4.0;
	}

	if (part == LEG_LEFT || part == LEG_RIGHT) {
		float low = clamp(1.0 - p.y / 0.072, 0.0, 1.0);
		if (COLOR.a >= 0.0) {
			// Metade do tempo o pé fica no chão (e o corpo passa por cima dele); na outra, volta no ar.
			float step_at = fract(COLOR.b + (part == LEG_LEFT ? 0.0 : 0.5)) * 2.0;
			float back = step_at < 1.0 ? 0.5 - step_at : smoothstep(0.0, 1.0, step_at - 1.0) - 0.5;
			p.z += COLOR.a * back * low;
			p.y += (step_at < 1.0 ? 0.0 : sin((step_at - 1.0) * PI)) * min(COLOR.a * 0.25, 0.02) * low;
		} else {
			p.yz = HIP_AT + pitch(p.yz - HIP_AT, -1.45 * COLOR.a);
			n.yz = pitch(n.yz, -1.45 * COLOR.a);
			p.y = mix(p.y, 0.066, -0.75 * COLOR.a);  // e somem nas penas da barriga
		}
	} else {
		p.yz = HIP_AT + pitch(p.yz - HIP_AT, 0.40 * peck);
		n.yz = pitch(n.yz, 0.40 * peck);
		p.y -= 0.030 * sleep;
	}
	VERTEX = p;
	NORMAL = n;
}

// Manchas macias, de 0 a 1, para o malhado.
float patches(vec3 at) {
	return 0.5 + 0.5 * sin(at.x + 1.7 * sin(at.y * 0.9 + 0.4)) * sin(at.y * 1.2 + 1.3 * sin(at.z * 0.8)) * sin(at.z * 1.1 + at.x * 0.6 + 1.0) * 1.8;
}

void fragment() {
	bool is_light = tone > 0.55 && tone <= 0.78;
	bool is_pied = tone > 0.78;
	float own = fract(tone * 17.3);
	vec3 coat = is_light ? light_color : gray_color * (0.86 + 0.26 * own);
	vec3 dark = is_light ? mix(light_color, rust_color, 0.45) : dark_color;
	vec3 bars = is_light ? rust_color : bar_color;
	bool is_wing = part == WING_LEFT || part == WING_RIGHT;
	// Onde a mancha cai: na asa, pelo desenho dela, para não andar quando ela abre.
	vec3 spot = is_wing ? vec3(UV * vec2(9.0, 5.0), 2.0) : rest * 55.0;
	float white = is_pied ? smoothstep(0.52, 0.60, patches(spot + own * 40.0)) : 0.0;
	vec3 color = coat;
	float rough = 0.85;

	if (is_wing) {
		bool is_under = !FRONT_FACING && folded < 0.6;
		float inner = 1.0 - smoothstep(WRIST - 0.02, WRIST + 0.05, UV.x);
		float feather = abs(fract(UV.x * 16.0) - 0.5) * 2.0;
		float bar = smoothstep(0.55, 0.57, UV.y) * (1.0 - smoothstep(0.67, 0.69, UV.y)) + smoothstep(0.82, 0.84, UV.y) * (1.0 - smoothstep(0.95, 0.97, UV.y));
		color = mix(coat * 1.16, dark, smoothstep(0.52, 0.95, UV.x + UV.y * 0.18));
		color *= 1.0 - 0.16 * smoothstep(0.82, 1.0, feather) * smoothstep(0.35, 0.6, UV.y + UV.x * 0.4);
		color = mix(color, bars, bar * inner);
		color = mix(color, white_color, white * 0.9);
		if (is_under) {
			color = mix(vec3(0.72, 0.74, 0.77), coat * 0.7, smoothstep(0.78, 0.95, max(UV.y, UV.x)));
		}
	} else if (part == TAIL) {
		color = mix(coat * 0.95, bars, smoothstep(0.66, 0.70, UV.y) * (1.0 - 0.7 * smoothstep(0.95, 0.97, UV.y)));
		color = mix(color, white_color, white * 0.7);
	} else if (part == LEG_LEFT || part == LEG_RIGHT) {
		color = mix(foot_color, coat * 0.9, smoothstep(0.038, 0.042, rest.y));
		rough = 0.7;
	} else {
		float neck = smoothstep(0.124, 0.150, rest.y) * smoothstep(0.015, 0.045, rest.z);
		color = mix(color, dark, neck);
		color = mix(color, white_color, white * (1.0 - 0.6 * neck));
		// O furta-cor do pescoço: verde em cima e roxo embaixo, e troca com o ângulo de quem olha.
		float shine = smoothstep(0.130, 0.146, rest.y) * (1.0 - smoothstep(0.180, 0.194, rest.y)) * smoothstep(0.02, 0.05, rest.z);
		float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		vec3 sheen = mix(purple_color, green_color, smoothstep(0.25, 0.75, (rest.y - 0.134) / 0.055 + (facing - 0.6) * 0.9));
		color = mix(color, sheen, shine * (is_light ? 0.35 : 0.8));
		rough = mix(rough, 0.36, shine);
		// O bico, a cera branca em cima dele e o olho.
		if (part == HEAD && rest.y > 0.184) {
			float beak = smoothstep(0.1125, 0.1135, rest.z);
			color = mix(color, beak_color, beak);
			color = mix(color, white_color, beak * (1.0 - smoothstep(0.1185, 0.1195, rest.z)) * step(0.2025, rest.y));
			float eye = length(rest.zy - vec2(0.0985, 0.2115));
			float is_eye = step(0.010, abs(rest.x));
			color = mix(color, white_color * 0.8, is_eye * (1.0 - smoothstep(0.0066, 0.0072, eye)));
			color = mix(color, eye_color, is_eye * (1.0 - smoothstep(0.0052, 0.0058, eye)));
			color = mix(color, vec3(0.01), is_eye * (1.0 - smoothstep(0.0030, 0.0035, eye)));
			rough = mix(rough, 0.25, is_eye * (1.0 - smoothstep(0.0052, 0.0058, eye)));
		}
		// A barriga, embaixo, na sombra do próprio corpo.
		color *= mix(0.62, 1.0, smoothstep(0.046, 0.096, rest.y));
	}
	ALBEDO = color;
	ROUGHNESS = rough;
	SPECULAR = 0.35;
}
