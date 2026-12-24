shader_type spatial;
render_mode cull_disabled, diffuse_toon, specular_disabled;
// Pontas da faixa na cintura (ADR-112). UV.y: 0 no nó, 1 na ponta; UV.x: de que lado da fita; UV2.x: qual ponta.
uniform vec4 cloth : source_color = vec4(0.6, 0.1, 0.12, 1.0);
uniform vec4 trim : source_color = vec4(0.88, 0.7, 0.25, 1.0);
uniform float wind = 0.0;  // 0 parada, 1 a toda
uniform float swing = 0.0;  // para onde a curva joga
uniform float beat = 0.0;  // fase, anda mais rápido com o vento

void vertex() {
	float t = UV.y;
	float len = 0.62 + 0.16 * UV2.x;
	float wave = beat - t * 5.5 + UV2.x * 1.9;
	float up = mix(-1.35, 0.12, sqrt(wind)) + sin(wave) * 0.32 * t * (0.25 + wind);
	float side = swing * t + sin(wave * 0.83 + 1.0) * 0.16 * t * wind + (UV2.x - 0.5) * 0.35 * t;
	vec3 along = normalize(vec3(side, up, 1.0));
	float twist = sin(wave * 0.7) * 0.7 * t * wind;
	vec3 across = vec3(cos(twist), sin(twist), 0.0);
	VERTEX += along * len * t + across * (UV.x - 0.5) * mix(0.055, 0.1, t);
	NORMAL = normalize(cross(along, across));
}

void fragment() {
	float edge = step(0.93, UV.y) + step(0.86, abs(UV.x - 0.5) * 2.0);
	ALBEDO = mix(cloth.rgb, trim.rgb, clamp(edge, 0.0, 1.0));
	ROUGHNESS = 0.85;
}
