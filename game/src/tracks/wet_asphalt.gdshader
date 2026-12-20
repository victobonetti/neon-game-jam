// Asfalto molhado do coliseu (ADR-30).
// - Pintura da pista calculada em coordenadas do anel (s, x): faixas tracejadas, linha amarela.
// - Luz pintada nos vértices (COLOR guarda luz / 2).
// - Reflexo de espelho falso: o raio refletido é cruzado com o plano do teto (painéis laranja,
//   cortados pelos arcos) e com o cilindro da fachada (vitrines e neon). Só contas, sem textura de
//   reflexo: barato no celular e dá o chão molhado da concept art.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float ring_radius = 90.0;
uniform float half_width = 14.0;
uniform float bank_start = 4.0;
uniform float roof_y = 26.0;
uniform float roof_center_x = 3.5;
uniform float roof_half = 7.5;
uniform float arch_spacing = 18.85;
uniform float panel_length = 4.71;
uniform float facade_x = 32.0;
uniform float facade_bottom = 12.8;
uniform float facade_top = 29.0;
uniform float reflection = 0.35;  // ADR-30 §8: 0.8 → 0.35, chão menos espelhado

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec2 ring_coords(vec3 p) {
	float r = length(p.xz);
	float s = -atan(p.z, p.x) * ring_radius;
	return vec2(s, r - ring_radius);
}

vec3 roof_color(vec3 hit) {
	vec2 sx = ring_coords(hit);
	float x = sx.y - roof_center_x;
	if (abs(x) > roof_half) {
		return vec3(0.0);
	}
	float u = fract((x + roof_half) / (2.0 * roof_half) * 3.0);
	float v = fract(sx.x / panel_length);
	float panel = step(0.07, u) * step(u, 0.93) * step(0.08, v) * step(v, 0.92);
	float arch = step(0.05, fract(sx.x / arch_spacing + 0.025));
	return vec3(1.0, 0.52, 0.16) * panel * arch * 1.5;
}

vec3 facade_color(vec3 p, vec3 rd) {
	// Cilindro r = R + facade_x, centrado na origem.
	float rf = ring_radius + facade_x;
	vec2 o = p.xz;
	vec2 d = rd.xz;
	float a = dot(d, d);
	if (a < 1e-5) {
		return vec3(0.0);
	}
	float b = 2.0 * dot(o, d);
	float c = dot(o, o) - rf * rf;
	float disc = b * b - 4.0 * a * c;
	if (disc < 0.0) {
		return vec3(0.0);
	}
	float t = (-b + sqrt(disc)) / (2.0 * a);
	vec3 hit = p + rd * t;
	if (hit.y < facade_bottom || hit.y > facade_top) {
		return vec3(0.0);
	}
	float level = (hit.y - facade_bottom) / 5.5;
	float in_level = fract(level);
	float shop = step(0.12, in_level) * step(in_level, 0.75);
	float s = -atan(hit.z, hit.x) * ring_radius;
	float cell = floor(s / 9.0) + floor(level) * 7.0;
	float h = fract(sin(cell * 12.9898) * 43758.5453);
	vec3 col = vec3(1.0, 0.62, 0.3) * 0.55 * shop;
	if (h > 0.82) {
		col += vec3(1.0, 0.3, 0.7) * 0.45 * step(0.75, in_level);
	} else if (h > 0.68) {
		col += vec3(0.3, 1.0, 0.9) * 0.4 * step(0.75, in_level);
	}
	return col;
}

void fragment() {
	vec2 sx = ring_coords(world_pos);
	float s = sx.x;
	float x = sx.y;

	// Asfalto: base escura com manchas.
	float n1 = texture(noise_tex, world_pos.xz * 0.021).r;
	float n2 = texture(noise_tex, world_pos.xz * 0.11).r;
	vec3 base = mix(vec3(0.16, 0.16, 0.2), vec3(0.22, 0.21, 0.25), n2);
	base *= 0.85 + 0.3 * n1;
	// Parede inclinada: concreto mais claro.
	float bank = smoothstep(bank_start - 0.3, bank_start + 0.6, x);
	base = mix(base, vec3(0.3, 0.29, 0.32) * (0.9 + 0.2 * n2), bank);

	// Pintura (pixel grosso: lo-fi).
	float paint = 0.0;
	vec3 paint_col = vec3(0.92, 0.9, 0.85);
	if (abs(x) < 0.13 && fract(s / 9.0) < 0.45) paint = 1.0;
	if ((abs(x - 7.0) < 0.1 || abs(x + 7.0) < 0.1) && fract(s / 9.0 + 0.5) < 0.33) paint = 1.0;
	if (abs(x + 13.0) < 0.12) { paint = 1.0; paint_col = vec3(0.95, 0.75, 0.2); }
	if (x > half_width - 0.9) {
		paint = 1.0;
		paint_col = fract(s / 2.0 + x * 0.3) < 0.5 ? vec3(0.95, 0.75, 0.18) : vec3(0.08, 0.08, 0.08);
	}
	base = mix(base, paint_col * (0.85 + 0.15 * n2), paint * 0.9);

	vec3 lit = base * COLOR.rgb * 2.0;

	// Reflexo.
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 v = normalize(world_pos - cam);
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec2 ripple = (texture(noise_tex, world_pos.xz * 0.15).rg - 0.5);
	n = normalize(n + vec3(ripple.x, 0.0, ripple.y) * 0.015);
	vec3 rd = reflect(v, n);
	vec3 refl = vec3(0.0);
	if (rd.y > 0.0) {
		float t = (roof_y - world_pos.y) / rd.y;
		refl = roof_color(world_pos + rd * t);
		refl += facade_color(world_pos, rd);
	}
	float puddle = smoothstep(0.2, 0.8, texture(noise_tex, world_pos.xz * 0.009 + vec2(0.3, 0.7)).r);
	float wet = mix(0.15, 1.0, puddle) * (1.0 - bank * 0.6) * (1.0 - paint * 0.5);
	float fres = mix(0.05, 0.6, pow(1.0 - clamp(dot(-v, n), 0.0, 1.0), 3.0));
	vec3 col = lit * (1.0 - 0.15 * puddle) + refl * fres * wet * reflection;
	// Pastel (ADR-35, mesmos números de ArenaLight.pastel): menos saturação, véu lilás claro.
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, vec3(lum), 0.4);
	ALBEDO = mix(col, vec3(0.74, 0.7, 0.8), 0.2);
}
