shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// O clarão na cabeça de quem está cego (ADR-156): miolo branco, halo e raios que giram devagar.

uniform vec3 tint : source_color = vec3(1.0, 0.95, 0.78);
uniform float power = 1.0;  // cai com a cegueira
uniform float spin = 0.0;
uniform float least = 0.085;  // tamanho mínimo na tela, para se ver de longe

void vertex() {
	vec3 center = (VIEW_MATRIX * MODEL_MATRIX[3]).xyz;
	float size = max(length(MODEL_MATRIX[0].xyz), -center.z * least);
	POSITION = PROJECTION_MATRIX * vec4(center + vec3(VERTEX.xy * size, 0.32), 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x) + spin;
	float core = smoothstep(0.34, 0.12, r);
	float halo = pow(max(0.0, 1.0 - r), 2.6);
	float rays = pow(abs(cos(a * 4.0)), 26.0) * max(0.0, 1.0 - r) * 0.9;
	ALBEDO = mix(tint, vec3(1.0), core) * (core * 1.2 + halo * 0.8 + rays) * power;
}
