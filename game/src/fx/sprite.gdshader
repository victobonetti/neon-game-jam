// Partículas de luz e tinta (ADR-85), todas neste shader para o navegador compilar um só:
// 0 risco de faísca, 1 centelha de quatro pontas, 2 anel de choque em pincelada, 3 mancha no chão
// (sangue, fuligem). Em CPUParticles3D, INSTANCE_CUSTOM.x é o sorteio e .y a idade (0 a 1);
// fora delas, `seed` e `age`.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform int mode = 0;
uniform vec4 tint : source_color = vec4(1.0, 0.7, 0.3, 1.0);
uniform float seed = 0.0;
uniform float age = 0.0;
uniform bool particle = true;
uniform bool billboard = false;
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;

varying float v_age;
varying float v_seed;

void vertex() {
	v_age = particle ? INSTANCE_CUSTOM.y : age;
	v_seed = particle ? INSTANCE_CUSTOM.x : seed;
	if (mode == 0) {
		VERTEX.xz *= 1.0 - v_age * 0.6;
	}
	if (billboard) {
		mat4 m = VIEW_MATRIX * MODEL_MATRIX;
		float s = length(MODEL_MATRIX[0].xyz);
		float c = cos(v_seed * 6.3);
		float k = sin(v_seed * 6.3);
		vec2 at = vec2(VERTEX.x * c - VERTEX.y * k, VERTEX.x * k + VERTEX.y * c) * s;
		MODELVIEW_MATRIX = mat4(vec4(1, 0, 0, 0), vec4(0, 1, 0, 0), vec4(0, 0, 1, 0), m[3]);
		VERTEX = vec3(at, 0.0);
	}
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float fade = 1.0 - v_age;
	if (mode == 0) {
		// Cabeça branca, corpo na cor, cauda que esfria.
		float along = 1.0 - UV.y;  // 0 na cauda, 1 na cabeça
		float body = pow(along, 1.6) * (1.0 - smoothstep(0.86, 1.0, along));
		float line = 1.0 - smoothstep(0.1, 0.32, abs(p.x));
		float halo = pow(1.0 - abs(p.x), 3.0) * 0.45;
		vec3 cool = mix(tint.rgb, tint.rgb * vec3(1.0, 0.35, 0.2), v_age);
		float a = body * smoothstep(0.0, 0.25, fade);
		ALBEDO = (mix(cool, vec3(1.0), line * pow(along, 3.0) * fade * 0.85) * line + cool * halo) * a * 1.2;
		ALPHA = line * a * 0.85;
	} else if (mode == 1) {
		vec2 q = abs(p);
		float star = max(0.0, 1.0 - (sqrt(q.x) + sqrt(q.y)));
		float dot_ = 1.0 - smoothstep(0.12, 0.26, length(p));
		float twinkle = 0.65 + 0.35 * sin(v_age * 40.0 + v_seed * 20.0);
		float a = max(smoothstep(0.0, 0.2, star), dot_) * smoothstep(0.0, 0.35, fade);
		ALBEDO = mix(tint.rgb, vec3(1.0), max(dot_, star) * 0.8 * fade) * a * 1.3 * twinkle + tint.rgb * pow(max(0.0, 1.0 - length(p)), 3.0) * 0.4 * fade;
		ALPHA = a * 0.8;
	} else if (mode == 2) {
		// Pincelada: largura que varia em volta e falhas de tinta seca.
		float r = length(p);
		float ang = atan(p.y, p.x) / 6.2832 + 0.5;
		float brush = texture(detail_tex, vec2(ang * 2.0 + v_seed, r * 0.5)).b;
		float bristle = texture(detail_tex, vec2(ang * 1.0 + v_seed, r * 9.0)).r;
		float width = mix(0.04, 0.2, brush) * (0.35 + 0.65 * fade);
		float ring = smoothstep(0.96 - width, 0.96 - width * 0.55, r) * (1.0 - smoothstep(0.93, 0.98, r));
		float dry = smoothstep(v_age * 0.95 - 0.1, v_age * 0.95 + 0.2, bristle * 0.7 + brush * 0.3);
		float a = ring * dry * smoothstep(0.0, 0.3, fade);
		ALBEDO = mix(tint.rgb, vec3(1.0), smoothstep(0.915, 0.945, r) * 0.7) * a;
		ALPHA = a * 0.85;
	} else {
		// Mancha: contorno mordido por ruído, gotas soltas em volta e um brilho molhado.
		float r = length(p);
		float ang = atan(p.y, p.x);
		float n = texture(detail_tex, p * 0.22 + v_seed).g;
		float lobes = 0.52 + 0.16 * sin(ang * 5.0 + v_seed * 30.0) + 0.1 * sin(ang * 11.0 + v_seed * 11.0);
		float blob = smoothstep(0.02, 0.08, lobes - r + (n - 0.5) * 0.35);
		float drops = smoothstep(0.7, 0.74, texture(detail_tex, p * 0.5 + v_seed * 3.0).g) * (1.0 - smoothstep(0.75, 0.95, r));
		float a = max(blob, drops) * tint.a * smoothstep(0.0, 0.3, fade);
		float wet = smoothstep(0.56, 0.62, n) * blob * 0.25;
		ALBEDO = (tint.rgb * (0.7 + 0.5 * n) + vec3(wet) * (0.4 + tint.r)) * a;
		ALPHA = a;
	}
}
