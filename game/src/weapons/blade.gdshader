// Lâmina de luz (ADR-85): energia que corre do cabo para a ponta, com o miolo claro e a borda
// recortada, como raio de mangá. No espaço da lâmina: −Z para a ponta, X é a largura.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.25, 1.0, 0.95, 1.0);
uniform float power = 0.4;
uniform float half_width = 0.14;
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;

varying vec3 at;

void vertex() { at = VERTEX; }

void fragment() {
	float across = clamp(abs(at.x) / half_width, 0.0, 1.0);
	float flow = texture(detail_tex, vec2(at.x * 1.6, at.z * 0.35 + TIME * 1.9)).g * 0.6 + texture(detail_tex, vec2(at.x * 4.0 + 0.4, at.z * 0.8 + TIME * 3.3)).g * 0.4;
	float veil = pow(1.0 - across, 1.4);
	float bolt = smoothstep(0.045, 0.0, abs(flow - 0.5 - across * 0.12)) * (1.0 - across * 0.6);
	float cel = smoothstep(0.42, 0.5, veil + (flow - 0.5) * 0.7);
	ALBEDO = mix(tint.rgb, vec3(1.0), bolt * 0.7) * (veil * 0.55 + cel * 0.45 + bolt * 0.9) * power;
}
