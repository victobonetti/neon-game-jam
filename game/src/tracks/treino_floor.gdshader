// O chão do simulador (ADR-114): grade acesa num piso escuro. UV = (s, x) da pista, em m.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec3 base : source_color = vec3(0.12, 0.1, 0.17);
uniform vec3 fine : source_color = vec3(0.62, 0.54, 0.7);
uniform vec3 edge : source_color = vec3(0.95, 0.12, 0.18);
uniform float half_width = 14.0;

float grid(float v, float every, float w) {
	float d = abs(fract(v / every + 0.5) - 0.5) * every;
	float f = max(fwidth(v), 0.001);
	return (1.0 - smoothstep(w, w + f, d)) * clamp(w * 2.5 / f, 0.0, 1.0);
}

void fragment() {
	float far = smoothstep(15.0, 110.0, length(VERTEX));
	vec3 col = base * (1.0 + 0.6 * step(0.5, fract(UV.x / 20.0)));
	col = mix(col, fine, 0.75 * max(grid(UV.x, 5.0, 0.04), grid(UV.y, 3.5, 0.04)) * (1.0 - 0.6 * far));
	// Riscos do meio, que dão a noção de velocidade, e as beiras vermelhas.
	float mid = step(abs(UV.y), 0.12) * step(0.55, fract(UV.x / 10.0));
	col = mix(col, vec3(0.93, 0.87, 0.8), mid * 0.9);
	col = mix(col, edge, smoothstep(1.0, 0.0, half_width - abs(UV.y)) * 0.9);
	ALBEDO = col;
}
