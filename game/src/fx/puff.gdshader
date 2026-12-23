// Baforada de fumaça ou fogo (ADR-85): um quad de frente para a câmera cujo miolo é comido por ruído
// conforme envelhece. A fumaça tem volume (luz de cima, sombra embaixo) em três tons, como a tinta do
// mangá; o fogo vai do branco ao vermelho escuro pela temperatura. COLOR = cor da baforada;
// INSTANCE_CUSTOM.x = sorteio, .y = idade (0 a 1).
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform bool fire = false;
uniform bool soft = false;  // fogo sem degraus de cor (jato do rastro, ADR-100)
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;

varying float v_age;
varying float v_seed;
varying vec2 spin;

void vertex() {
	v_seed = fract(INSTANCE_CUSTOM.x * 0.731 + 0.17);
	v_age = INSTANCE_CUSTOM.y;
	float turn = v_seed * 6.2832 + (v_seed - 0.5) * v_age * 2.0;
	spin = vec2(cos(turn), sin(turn));
	mat4 m = VIEW_MATRIX * MODEL_MATRIX;
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = mat4(vec4(1, 0, 0, 0), vec4(0, 1, 0, 0), vec4(0, 0, 1, 0), m[3]);
	VERTEX = VERTEX * s;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	vec2 q = mat2(vec2(spin.x, spin.y), vec2(-spin.y, spin.x)) * p;
	float n1 = texture(detail_tex, q * 0.17 + v_seed * 7.0 + vec2(0.0, v_age * 0.12)).g;
	float n2 = texture(detail_tex, q * 0.45 + v_seed * 3.0 - vec2(0.0, v_age * 0.2)).g;
	float n = n1 * 0.65 + n2 * 0.35;
	// Quanto sobra da baforada: some de fora para dentro, com a borda roída.
	float body = (1.0 - r) * 1.25 + (n - 0.5) * 1.5 - v_age * 0.42;
	float cover = smoothstep(0.1, 0.34, body);
	if (fire) {
		float heat = clamp(body * 1.05 + (1.0 - v_age) * 0.62 - 0.35, 0.0, 1.35);
		vec3 deep = COLOR.rgb * vec3(0.5, 0.16, 0.14);
		vec3 col = mix(deep, COLOR.rgb, smoothstep(0.12, 0.4, heat));
		col = mix(col, mix(COLOR.rgb, vec3(1.0, 0.9, 0.5), 0.7), smoothstep(0.45, 0.62, heat));
		col = mix(col, vec3(1.0, 0.98, 0.88), smoothstep(0.78, 0.95, heat));
		float a = cover * COLOR.a;
		float solid = mix(0.55, 0.92, smoothstep(0.1, 0.5, heat));
		if (soft) {
			col = vec3(1.3, 0.2, 0.02) * smoothstep(0.0, 0.5, heat) + vec3(0.7, 0.5, 0.06) * smoothstep(0.3, 1.0, heat) + vec3(0.1, 0.3, 0.3) * smoothstep(0.8, 1.35, heat);
			a = smoothstep(0.0, 0.8, body) * COLOR.a;
			solid = 0.45;
		}
		ALBEDO = col * a * 1.12;
		ALPHA = a * solid;
	} else {
		vec3 nrm = normalize(vec3(p.x + (n1 - 0.5) * 1.6, -p.y + (n2 - 0.5) * 1.6, sqrt(max(0.0, 1.0 - r * r)) + 0.25));
		float l = dot(nrm, normalize(vec3(0.35, 0.8, 0.45)));
		float tone = mix(0.5, 0.82, smoothstep(-0.12, 0.02, l));
		tone = mix(tone, 1.14, smoothstep(0.42, 0.6, l));
		tone *= mix(0.72, 1.0, smoothstep(0.14, 0.4, body));  // traço mais escuro na borda
		float a = cover * COLOR.a;
		ALBEDO = COLOR.rgb * tone * a;
		ALPHA = a;
	}
}
