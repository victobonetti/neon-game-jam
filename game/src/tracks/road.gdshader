// Asfalto da Serra (ADR-83): luz pintada nos vértices, grão, remendos, marcas de pneu e o brilho do céu em
// ângulo raso. UV = (s, x) da pista, em m.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 sky = vec3(0.8, 0.62, 0.66);
uniform float shine = 0.35;

#include "res://src/tracks/street_reflection.gdshaderinc"

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float fine = texture(detail_tex, world_pos.xz * 0.6).r;
	vec4 wide = texture(detail_tex, world_pos.xz * 0.045);
	float k = 1.0 + (fine - 0.5) * 0.26 + (wide.g - 0.5) * 0.35;
	// Trilhas de borracha, mais fortes onde todo mundo passa.
	float tyre = exp(-pow((abs(UV.y) - 3.2) * 1.4, 2.0)) * (0.5 + 0.5 * texture(detail_tex, vec2(UV.x * 0.006, UV.y * 0.22)).b);
	k *= 1.0 - 0.28 * tyre;
	vec3 col = COLOR.rgb * k;
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - world_pos);
	float graze = pow(1.0 - clamp(to_eye.y, 0.0, 1.0), 5.0);
	col = mix(col, sky, graze * shine * (0.6 + 0.8 * (wide.b - 0.3)));
	if (!lite) {
	// Reflexo das lâmpadas e do neon (ADR-87): a rampa de concreto, mais seca, quase não reflete.
	float dry = smoothstep(4.0, 6.5, UV.y);
	vec2 ripple = texture(detail_tex, world_pos.xz * 0.13).rg - 0.5;
	col += street_glow(world_pos, CAMERA_POSITION_WORLD, vec3(0.0, 1.0, 0.0), ripple) * (0.35 + wide.b) * (1.0 - 0.75 * dry);
	}
	ALBEDO = col;
}
