// Casca da lâmina do Machado do Vazio (ADR-94): véu roxo rente ao miolo, como o da espada de luz
// (`blade.gdshader`), com línguas curtas que saltam do gume.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform float unstable = 0.0;  // 0 a 1: carga e golpe
uniform vec3 veil_color = vec3(0.6, 0.14, 1.0);
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;

// Quanto o contorno sai do lugar em cada ponto do gume, em metros: ondas que correm e nunca se repetem.
float boil(float side, float t) {
	float w = sin(side * 7.0 - t * 9.0) * 0.5 + sin(side * 17.0 + t * 15.0) * 0.3 + sin(side * 31.0 - t * 27.0 + sin(t * 3.0)) * 0.35;
	return w * (0.012 + 0.03 * unstable);
}

void vertex() {
	float t = mod(TIME, 600.0);
	float lick = sin(UV.x * 23.0 - t * 21.0) * 0.6 + sin(UV.x * 41.0 + t * 33.0) * 0.4;
	float push = boil(UV.x, t) + pow(max(lick, 0.0), 2.0) * (0.03 + 0.07 * unstable);
	VERTEX += vec3(UV2.x, 0.0, -UV2.y) * push * smoothstep(0.4, 1.0, UV.y);
	VERTEX.y *= 1.0 + 0.5 * unstable;
}

void fragment() {
	float veil = smoothstep(0.0, 0.3, UV.y) * smoothstep(1.0, 0.62, UV.y) * smoothstep(1.0, 0.9, abs(UV.x));
	float flow = texture(detail_tex, vec2(UV.x * 2.2, UV.y * 0.6 - TIME * 2.1)).g;
	float bolt = smoothstep(0.05, 0.0, abs(flow - 0.5)) * veil;
	float cel = smoothstep(0.3, 0.4, veil + (flow - 0.5) * 0.5);
	ALBEDO = mix(veil_color, vec3(1.0, 0.85, 1.0), bolt * 0.6) * (veil * 0.5 + cel * 0.35 + bolt * 0.6) * (0.75 + 0.6 * unstable);
}
