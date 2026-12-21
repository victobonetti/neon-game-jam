shader_type spatial;
// Chama do rastro de fogo (ADR-51): dois quads cruzados, forma de língua de fogo recortada
// por ruído que sobe, aditiva. INSTANCE_CUSTOM.x = fase, .y = força (0 a 1).
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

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
	float t = TIME * 2.6 + v_phase * 17.0;
	float h = 1.0 - uv.y;  // 0 embaixo, 1 em cima
	float n = noise(vec2(uv.x * 5.0 + v_phase * 3.0, uv.y * 3.0 + t)) * 0.6 + noise(vec2(uv.x * 11.0, uv.y * 7.0 + t * 1.7)) * 0.4;
	float width = (1.0 - h) * 0.55 + 0.05;
	float body = 1.0 - smoothstep(width - 0.08, width + 0.04, abs(uv.x - 0.5) + (n - 0.5) * 0.3);
	float top = 1.0 - smoothstep(0.35, 0.95, h + n * 0.35 - 0.1);
	float a = body * top * v_power;
	// PS1: corta em degraus (sem degradê liso).
	a = floor(a * 4.0) / 4.0;
	vec3 core = vec3(1.0, 0.92, 0.55);
	vec3 edge = vec3(1.0, 0.32, 0.05);
	ALBEDO = mix(edge, core, clamp((1.0 - h) * body * 1.4 - 0.3, 0.0, 1.0)) * a * 1.3;
	ALPHA = a;
}
