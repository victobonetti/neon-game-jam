shader_type spatial;
// O chão que arde sob o rastro (ADR-100): faixa contínua com miolo em brasa, borda queimada e um
// brilho largo em volta. Ruído do mundo, sem emenda entre trechos. INSTANCE_CUSTOM: hora de nascer,
// duração, 1 = trecho (0 = começo do rastro, redondo).
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float clock = 0.0;

varying float v_power;
varying float v_char;
varying float v_line;
varying vec2 v_world;

void vertex() {
	float age = mod(clock - INSTANCE_CUSTOM.x + 32.0, 32.0);
	float life = INSTANCE_CUSTOM.y;
	v_power = smoothstep(0.0, 0.18, age) * (1.0 - smoothstep(life - 1.0, life, age));
	v_char = smoothstep(0.1, 0.8, age) * (1.0 - smoothstep(life - 0.4, life, age));
	v_line = INSTANCE_CUSTOM.z;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float join = mix(1.0, clamp((1.0 - abs(q.y)) * 1.5, 0.0, 1.0), v_line);  // vizinhas somam 1
	float r = mix(length(q), abs(q.x), v_line);  // 0,5 = borda do que queima
	float n1 = texture(noise_tex, v_world * 0.11 + vec2(clock * 0.05, 0.0)).g - 0.5;
	float n2 = texture(noise_tex, v_world * 0.31 - vec2(0.0, clock * 0.13)).g - 0.5;
	float n = n1 * 1.2 + n2 * 0.8;
	float core = 1.0 - smoothstep(0.2, 0.52, r + n * 0.22);
	float pulse = 0.85 + 0.15 * sin(clock * 9.0 + v_world.x * 1.3 + v_world.y);
	float halo = pow(max(0.0, 1.0 - r), 2.2) * 0.42 * pulse;
	float hot = clamp(core * (0.42 + n * 1.5), 0.0, 1.0);
	vec3 col = mix(vec3(0.5, 0.07, 0.01), vec3(1.15, 0.36, 0.04), smoothstep(0.08, 0.6, hot));
	col = mix(col, vec3(1.2, 0.7, 0.2), smoothstep(0.75, 1.1, hot));
	float burnt = (1.0 - smoothstep(0.36, 0.62, r + n * 0.2)) * v_char;
	ALBEDO = (col * core + vec3(1.0, 0.26, 0.04) * halo) * v_power * join;
	ALPHA = clamp(core * 0.7 * v_power + burnt * 0.32, 0.0, 0.92) * join;
}
