// Miolo da lâmina do Machado do Vazio (ADR-94): luz sólida, branca no gume e roxa na raiz, com veios correndo
// da raiz para o gume. O contorno é empurrado pela mesma onda da casca (`void_energy.gdshader`).
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform float unstable = 0.0;  // 0 a 1: carga e golpe
// Cor da raiz e do meio: roxo no Machado do Vazio, azul no do Antípoda (ADR-115).
uniform vec3 deep = vec3(0.5, 0.08, 1.0);
uniform vec3 bright = vec3(0.8, 0.5, 1.0);
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;

// Quanto o contorno sai do lugar em cada ponto do gume, em metros: ondas que correm e nunca se repetem.
float boil(float side, float t) {
	float w = sin(side * 7.0 - t * 9.0) * 0.5 + sin(side * 17.0 + t * 15.0) * 0.3 + sin(side * 31.0 - t * 27.0 + sin(t * 3.0)) * 0.35;
	return w * (0.012 + 0.03 * unstable);
}

void vertex() {
	float push = boil(UV.x, mod(TIME, 600.0)) * smoothstep(0.4, 1.0, UV.y);
	VERTEX += vec3(UV2.x, 0.0, -UV2.y) * push;
}

void fragment() {
	float flow = texture(detail_tex, vec2(UV.x * 1.3, UV.y * 0.5 - TIME * 1.6)).g * 0.6 + texture(detail_tex, vec2(UV.x * 3.1 + 0.3, UV.y * 0.9 - TIME * 2.7)).g * 0.4;
	float hot = smoothstep(0.1, 0.9, UV.y + (flow - 0.5) * (0.7 + 0.5 * unstable) + 0.15 * unstable);
	vec3 c = mix(deep, bright, smoothstep(0.0, 0.45, hot));
	ALBEDO = mix(c, vec3(1.0, 0.93, 1.0), smoothstep(0.5, 0.95, hot));
}
