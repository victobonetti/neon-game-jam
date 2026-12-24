// Cortina da zona (ADR-124): energia magenta que sobe, forte no chão e sumindo no alto.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform float strength = 1.0;

void fragment() {
	float up = 1.0 - UV.y;  // 0 no chão
	vec2 p = vec2(UV.x * 46.0, up * 25.0);
	float lines = smoothstep(0.86, 1.0, abs(fract(p.y * 0.5 - TIME * 0.9) * 2.0 - 1.0));
	float posts = smoothstep(0.9, 1.0, abs(fract(p.x * 0.25 + 0.06 * sin(p.y * 0.7 + TIME * 3.0)) * 2.0 - 1.0));
	float wave = 0.5 + 0.5 * sin(p.x * 0.6 + TIME * 2.0 + sin(p.y * 0.5 - TIME * 1.4) * 2.0);
	vec3 c = mix(vec3(0.55, 0.05, 1.0), vec3(1.0, 0.15, 0.55), wave);
	ALBEDO = c + vec3(0.5) * max(lines, posts);
	ALPHA = strength * (1.0 - smoothstep(0.35, 1.0, up)) * (0.34 + 0.16 * wave + 0.45 * max(lines, posts));
}
