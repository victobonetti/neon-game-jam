// Clarão da boca e estrela de impacto (ADR-85): estrela de pontas desiguais, recortada como no mangá,
// com miolo branco, corpo quente e um fio escuro na borda. Sempre de frente para a câmera.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.62, 0.2, 1.0);
uniform float seed = 0.0;
uniform float age : hint_range(0.0, 1.0) = 0.0;
uniform float spikes = 9.0;
uniform bool face_camera = true;

float hash(float n) { return fract(sin(n * 91.7 + seed * 13.1) * 43758.5); }

void vertex() {
	if (face_camera) {
		mat4 m = VIEW_MATRIX * MODEL_MATRIX;
		float s = length(MODEL_MATRIX[0].xyz);
		float c = cos(seed * 6.3);
		float k = sin(seed * 6.3);
		vec3 at = vec3(VERTEX.x * c - VERTEX.y * k, VERTEX.x * k + VERTEX.y * c, 0.0) * s;
		MODELVIEW_MATRIX = mat4(vec4(1, 0, 0, 0), vec4(0, 1, 0, 0), vec4(0, 0, 1, 0), m[3]);
		VERTEX = at;
	}
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = (atan(p.y, p.x) / 6.2832 + 0.5) * spikes;
	float i = floor(a);
	float tip = 1.0 - abs(fract(a) - 0.5) * 2.0;
	float reach = mix(0.45, 0.98, hash(i)) * mix(0.75, 1.0, 1.0 - age);
	float edge = mix(0.2, reach, tip * tip) ;
	float w = fwidth(r) + 0.01;
	float body = 1.0 - smoothstep(edge - w, edge + w, r);
	float hollow = smoothstep(age * 1.15 - 0.25, age * 1.15, r + 0.02);  // abre do meio para fora
	float core = 1.0 - smoothstep(edge * 0.42, edge * 0.5, r);
	float halo = pow(max(0.0, 1.0 - r), 2.5) * 0.5 * (1.0 - age);
	float cover = body * mix(1.0, hollow, step(0.05, age));
	vec3 col = mix(tint.rgb, mix(tint.rgb, vec3(1.0), 0.93), core);
	col = mix(col, tint.rgb * 0.45, smoothstep(edge * 0.86, edge * 0.93, r));
	ALBEDO = col * 1.35 * cover + tint.rgb * halo;
	ALPHA = clamp(cover, 0.0, 1.0);
}
