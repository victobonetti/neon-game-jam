shader_type spatial;
// Chama do rastro de fogo (ADR-51): dois quads cruzados, forma de língua de fogo recortada
// por ruído que sobe, em tons recortados (ADR-85). INSTANCE_CUSTOM.x = fase, .y = força (0 a 1).
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled;

varying float v_phase;
varying float v_power;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	v_phase = INSTANCE_CUSTOM.x;
	v_power = INSTANCE_CUSTOM.y;
}

void fragment() {
	vec2 uv = UV;
	float t = TIME * 2.2 + v_phase * 17.0;
	float h = 1.0 - uv.y;  // 0 embaixo, 1 em cima
	// Duas camadas de ruído que sobem torcem a língua; a de cima arranca pontas soltas.
	float sway = (noise(vec2(uv.y * 2.4 + t, v_phase * 9.0)) - 0.5) * 0.34 * h;
	float x = uv.x - 0.5 + sway;
	float n = noise(vec2(x * 5.0 + v_phase * 3.0, uv.y * 3.0 + t)) * 0.6 + noise(vec2(x * 13.0, uv.y * 7.0 + t * 1.8)) * 0.4;
	float width = mix(0.4, 0.05, pow(h, 0.8)) + 0.05;
	float body = 1.0 - smoothstep(width - 0.16, width + 0.02, abs(x) + (n - 0.5) * 0.34);
	float top = (1.0 - smoothstep(0.22, 0.84, h + (n - 0.5) * 0.7)) * (1.0 - smoothstep(0.9, 1.0, h));
	top *= smoothstep(-0.02, 0.2, h - (n - 0.35) * 0.22);  // a base também é irregular
	float heat = body * top * v_power * (1.0 - smoothstep(0.86, 1.0, abs(uv.x - 0.5) * 2.0));
	// Tons do mangá: borda vermelha recortada, corpo laranja, miolo amarelo quase branco.
	float a = smoothstep(0.1, 0.2, heat);
	vec3 col = mix(vec3(0.85, 0.12, 0.05), vec3(1.0, 0.45, 0.08), smoothstep(0.24, 0.42, heat));
	col = mix(col, vec3(1.0, 0.8, 0.32), smoothstep(0.6, 0.74, heat));
	col = mix(col, vec3(1.0, 0.97, 0.82), smoothstep(0.9, 0.99, heat) * (1.0 - h) * 0.8);
	ALBEDO = col * a * 1.1;
	ALPHA = a * 0.9;
}
