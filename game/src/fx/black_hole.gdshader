shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled, blend_mix;
// Buraco negro da granada (ADR-152): disco de luz que gira para dentro. `level` 0 a 1.
uniform vec4 tint : source_color = vec4(0.62, 0.3, 1.0, 1.0);
uniform float level = 1.0;
uniform float core = 0.22; // raio do miolo, × o disco

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float arms = 0.5 + 0.5 * sin(a * 3.0 + 9.0 * log(max(r, 0.02)) + TIME * 9.0);
	float fine = 0.5 + 0.5 * sin(a * 11.0 + 21.0 * log(max(r, 0.02)) + TIME * 15.0);
	float fade = smoothstep(1.0, 0.35, r) * smoothstep(core * 0.75, core, r);
	float hot = smoothstep(core * 2.1, core, r);
	vec3 c = mix(tint.rgb, vec3(1.0, 0.9, 1.0), clamp(hot + 0.35 * fine * arms, 0.0, 1.0));
	ALBEDO = c;
	ALPHA = clamp(fade * (0.18 + 0.62 * arms * (0.5 + 0.5 * fine) + 0.8 * hot), 0.0, 1.0) * level;
}
