shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
// Névoa de luz em volta de um tubo de néon (ADR-143): cheia no meio, some na borda. Vai numa casca mais grossa que o tubo.
uniform vec4 tint : source_color = vec4(1.0, 0.2, 0.5, 1.0);
uniform float level = 1.0;

void fragment() {
	ALBEDO = tint.rgb;
	ALPHA = min(1.0, pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * 0.55 * level);
}
