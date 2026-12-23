shader_type spatial;
// Labareda do rastro de fogo (ADR-100): um quad de frente para a câmera, sem contorno, que se funde aos
// vizinhos. A forma vem de ruído do mundo que sobe e se torce; a cor é a de um corpo quente, do vermelho
// escuro ao amarelo claro, e o alto vira fumaça. INSTANCE_CUSTOM: hora de nascer, duração, sorteio,
// 1 = peça do rastro (0 = chama solta, sempre acesa).
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float clock = 0.0;

varying float v_power;
varying float v_seed;
varying float v_scroll;
varying vec2 v_place;
varying float v_near;

void vertex() {
	float age = mod(clock - INSTANCE_CUSTOM.x + 32.0, 32.0);
	float life = INSTANCE_CUSTOM.y;
	v_power = smoothstep(0.0, 0.22, age) * (1.0 - smoothstep(life - 1.3, life, age));
	v_seed = INSTANCE_CUSTOM.z;
	v_scroll = clock;
	vec3 base = MODEL_MATRIX[3].xyz;
	vec3 to_eye = CAMERA_POSITION_WORLD - base;
	float gap = length(to_eye.xz);
	vec3 right = normalize(vec3(to_eye.z, 0.0, -to_eye.x) + vec3(0.0001, 0.0, 0.0));
	float wide = length(MODEL_MATRIX[0].xyz);
	float tall = length(MODEL_MATRIX[1].xyz) * mix(0.35, 1.0, v_power);
	vec3 at = base + right * VERTEX.x * wide + vec3(0.0, VERTEX.y * tall, 0.0);
	// Posição ao longo da tela, em metros do mundo: vizinhas lêem o mesmo ruído.
	v_place = vec2(dot(at, right), VERTEX.y * tall);
	v_near = smoothstep(0.7, 2.6, gap);  // atravessando o fogo, ele não tapa a tela
	VERTEX = at;
	if (v_power < 0.004) {
		VERTEX = vec3(0.0, -900.0, 0.0);
	}
	VERTEX = (VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	MODELVIEW_MATRIX = mat4(1.0);
}

void fragment() {
	float h = 1.0 - UV.y;  // 0 no chão, 1 no alto
	float x = abs(UV.x - 0.5) * 2.0;
	vec2 p = v_place + vec2(v_seed * 1.7, 0.0);
	float t = v_scroll;
	vec2 warp = vec2(texture(noise_tex, vec2(p.x * 0.055, p.y * 0.05 - t * 0.19)).g - 0.5, 0.0);
	float big = texture(noise_tex, vec2(p.x * 0.1, p.y * 0.062 - t * 0.3) + warp * 0.2).g;
	float small = texture(noise_tex, vec2(p.x * 0.27 + v_seed, p.y * 0.15 - t * 0.62) + warp * 0.35).g;
	float n = (big * 0.62 + small * 0.38 - 0.5) * 2.1;
	float side = (1.0 - smoothstep(0.1, 1.0, x)) * mix(0.9, 1.0, big);
	// O calor cai com a altura; o ruído rasga o alto em línguas e deixa o pé cheio.
	float heat = (1.16 - h * 1.5) * side + n * mix(0.24, 0.85, smoothstep(0.0, 0.6, h)) * side;
	float foot = smoothstep(0.02, 0.2 + 0.3 * x * x, h + n * 0.03);  // o pé se esfuma: o corte reto no asfalto não aparece
	heat *= v_power * foot * (1.0 - smoothstep(0.8, 1.0, h));
	float fire = smoothstep(0.12, 0.62, heat);
	vec3 col = vec3(1.5, 0.2, 0.02) * smoothstep(0.08, 0.4, heat);
	col += vec3(0.75, 0.52, 0.05) * smoothstep(0.35, 0.85, heat);
	col += vec3(0.1, 0.36, 0.3) * smoothstep(0.8, 1.35, heat);
	float smoke = smoothstep(0.3, 0.8, h) * (1.0 - smoothstep(0.75, 1.0, h)) * side * side * clamp(0.5 + n, 0.0, 1.0) * v_power;
	// Fagulhas: pontos que sobem mais depressa que a chama.
	vec2 cell = vec2(p.x * 5.0, p.y * 3.2 - t * 7.5);
	vec2 id = floor(cell);
	float pick = fract(sin(dot(id, vec2(12.99, 78.23)) + floor(v_seed * 40.0)) * 43758.5);
	float dot_ = 1.0 - smoothstep(0.04, 0.16, length(fract(cell) - vec2(0.3 + 0.4 * fract(pick * 17.0), 0.5)));
	float ember = dot_ * step(0.955, pick) * side * v_power * (1.0 - h);
	ALBEDO = (col * fire * 0.62 + vec3(1.4, 0.6, 0.15) * ember + vec3(0.03, 0.026, 0.025) * smoke * 0.3) * v_near;
	ALPHA = clamp(fire * 0.5 + smoke * 0.3, 0.0, 1.0) * v_near;
}
