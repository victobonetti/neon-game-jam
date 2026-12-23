// Tela de início em duas tintas (ADR-96): o que o 3D desenhou vira preto, vermelho e salmão pela luz.
shader_type canvas_item;

uniform sampler2D scr : hint_screen_texture, filter_linear;
uniform float reveal = 0.0;  // 0 = só o vermelho liso, enquanto o mapa é montado

const vec3 INK = vec3(0.035, 0.008, 0.016);
const vec3 DEEP = vec3(0.4, 0.02, 0.05);
const vec3 RED = vec3(0.89, 0.09, 0.13);
const vec3 PALE = vec3(1.0, 0.44, 0.38);

void fragment() {
	float l = dot(texture(scr, SCREEN_UV).rgb, vec3(0.4, 0.45, 0.15));
	vec3 c = mix(INK, DEEP, smoothstep(0.03, 0.24, l));
	c = mix(c, RED, smoothstep(0.24, 0.5, l));
	c = mix(c, PALE, smoothstep(0.62, 0.92, l));
	COLOR = vec4(mix(RED * (1.0 - 0.35 * SCREEN_UV.y), c, reveal), 1.0);
}
