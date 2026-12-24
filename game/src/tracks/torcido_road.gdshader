// Asfalto molhado da fita torcida (ADR-103). UV = (s, x) da pista, em m; NORMAL = "para cima" do asfalto,
// que aqui pode ser parede ou teto. COLOR.rgb: luz pintada; COLOR.a: quanto a gravidade está virando
// (setas vermelhas na beira). O reflexo é inventado: o clarão da lua e riscos de janelas e neon.
shader_type spatial;
render_mode unshaded, cull_back;

uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 moon_dir = vec3(0.3, 0.4, -0.8);
uniform vec3 moon : source_color = vec3(1.0, 0.12, 0.2);
uniform vec3 dark : source_color = vec3(0.05, 0.03, 0.09);
uniform float half_width = 10.0;

global uniform bool lite;  // qualidade baixa (ADR-107): sem reflexos nem textura fina

varying vec3 world_pos;
varying vec3 world_normal;

float line(float d, float w) {
	float f = max(fwidth(d), 0.001);
	return (1.0 - smoothstep(w - f, w + f, abs(d))) * clamp(w / f * 2.0, 0.0, 1.0);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = NORMAL;
}

void fragment() {
	vec3 n = normalize(world_normal);
	float ax = abs(UV.y);
	float fine = texture(detail_tex, UV * 0.55).r;
	vec4 wide = texture(detail_tex, UV * vec2(0.03, 0.05));
	float tyre = exp(-pow((ax - 3.0) * 1.3, 2.0)) * texture(detail_tex, vec2(UV.x * 0.006, UV.y * 0.22)).b;
	vec3 col = COLOR.rgb * (1.0 + (fine - 0.5) * 0.35 + (wide.g - 0.5) * 0.5) * (1.0 - 0.3 * tyre);
	// Juntas do tabuleiro, a cada 20 m.
	col *= 1.0 - 0.5 * line(abs(fract(UV.x / 20.0) - 0.5) * 20.0 - 10.0, 0.12);

	// Reflexo da água.
	vec3 v = normalize(world_pos - CAMERA_POSITION_WORLD);
	float far = clamp(length(world_pos - CAMERA_POSITION_WORLD) / 90.0, 0.0, 1.0);
	float wet = smoothstep(0.35, 0.65, wide.b * 0.6 + wide.g * 0.5);
	if (lite) {
		col = mix(col, moon * 0.17 + dark * 0.5, 0.4 * pow(1.0 - clamp(-dot(v, n), 0.0, 1.0), 3.0));
	} else {
	vec2 ripple = texture(detail_tex, UV * 0.12).rg - 0.5;
	vec3 r = reflect(v, normalize(n + 0.09 * vec3(ripple.x, ripple.y, -ripple.x)));
	float graze = pow(1.0 - clamp(-dot(v, n), 0.0, 1.0), 3.0);
	float ang = atan(r.z, r.x);
	vec3 sky = mix(dark * 1.4, moon * 0.17 + dark * 0.5, exp(-abs(r.y) * 3.0));
	vec4 lamps = texture(detail_tex, vec2(ang * 1.3, r.y * 0.35 + UV.x * 0.004));
	float streak = smoothstep(0.56, 0.75, lamps.g) * (0.35 + lamps.r);
	vec3 neon = mix(vec3(1.0, 0.18, 0.36), vec3(0.45, 0.3, 1.0), smoothstep(0.4, 0.6, texture(detail_tex, vec2(ang * 0.7, 0.3)).g));
	sky += neon * streak * 0.6;
	sky += moon * pow(max(dot(r, normalize(moon_dir)), 0.0), 40.0) * 1.6;
	col = mix(col, sky, clamp(graze * (0.35 + 0.6 * wet), 0.0, 0.85));
	}

	// Beira acesa: a linha, o clarão que ela joga no asfalto e as setas onde a gravidade vira.
	float edge = half_width - ax;
	vec3 red = vec3(1.0, 0.1, 0.17);
	col += red * exp(-edge * 1.0) * 0.42 * (0.7 + 0.6 * wet);
	col = mix(col, red * 1.35, line(edge - 0.55, 0.11));
	float dash = step(fract(UV.x / 12.0), 0.4);
	col = mix(col, vec3(0.75, 0.55, 0.62), line(ax, 0.09) * dash * 0.6);
	float blade = fract((UV.x - abs(ax - 7.6) * 1.1) / 3.4 - TIME * 0.7);
	float arrow = smoothstep(0.0, 0.04, blade) * (1.0 - smoothstep(0.36, 0.4, blade)) * step(abs(ax - 7.6), 1.05);
	col = mix(col, red * 1.2, arrow * COLOR.a * (1.0 - far * 0.5));
	ALBEDO = col;
}
