// Rastro da granada no ar (ADR-159): fio claro no meio, cor dela em volta, some para trás.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0, 0.8, 0.36, 1.0);
uniform bool ball = false; // o clarão em volta dela, em vez da fita

void fragment() {
	if (ball) {
		float r = length(UV * 2.0 - 1.0);
		ALBEDO = tint.rgb * pow(max(0.0, 1.0 - r), 2.0) * 0.9 + vec3(pow(max(0.0, 1.0 - r), 7.0));
	} else {
		float side = abs(UV.y * 2.0 - 1.0);
		float back = pow(1.0 - UV.x, 1.6);
		float core = 1.0 - smoothstep(0.1, 0.32, side);
		float glow = pow(1.0 - side, 2.2) * 0.75;
		ALBEDO = (mix(tint.rgb, vec3(1.0), 0.7) * core + tint.rgb * glow) * back;
	}
}
