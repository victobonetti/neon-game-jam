// O chão do campo de provas (ADR-179): grade de 5 m e linhas fortes a cada 25 m, na posição do mundo.
shader_type spatial;
render_mode unshaded;

uniform vec3 base : source_color = vec3(0.12, 0.1, 0.17);
uniform vec3 fine : source_color = vec3(0.62, 0.54, 0.7);
varying vec2 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float grid(vec2 v, float every, float w) {
	vec2 d = abs(fract(v / every + 0.5) - 0.5) * every;
	vec2 f = max(fwidth(v), vec2(0.001));
	vec2 on = (1.0 - smoothstep(vec2(w), vec2(w) + f, d)) * clamp(vec2(w * 2.5) / f, 0.0, 1.0);
	return max(on.x, on.y);
}

void fragment() {
	float far = smoothstep(20.0, 200.0, length(VERTEX));
	vec2 tile = step(0.5, fract(at / 50.0));
	vec3 col = base * (1.0 + 0.45 * abs(tile.x - tile.y));
	col = mix(col, fine, 0.55 * grid(at, 5.0, 0.03) * (1.0 - far));
	col = mix(col, fine, 0.7 * grid(at, 25.0, 0.09) * (1.0 - 0.7 * far));
	ALBEDO = col;
}
