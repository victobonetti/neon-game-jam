// O painel do escudo de choque (ADR-136): favos de luz que acendem com a velocidade e falham conforme a
// força acaba. Soma luz (não tapa a vista) e o meio fica quase limpo para quem pilota.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float force = 1.0;  // 0 a 1
uniform float heat = 0.0;  // 0 a 1: quanto a batida vale agora
uniform float flash = 0.0;  // golpe segurado
uniform float unfold = 1.0;  // 0 a 1: abrindo do meio para fora
uniform float clear_view = 0.0;  // 1 = visto por quem pilota
uniform vec3 cold : source_color = vec3(0.1, 0.62, 1.0);
uniform vec3 hot : source_color = vec3(1.0, 0.55, 0.1);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5);
}

// xy = distância à borda do favo e ao centro; zw = qual favo
vec4 hex(vec2 p) {
	vec2 r = vec2(1.0, 1.7320508);
	vec2 h = r * 0.5;
	vec2 a = mod(p, r) - h;
	vec2 b = mod(p - h, r) - h;
	vec2 g = dot(a, a) < dot(b, b) ? a : b;
	vec2 q = abs(g);
	return vec4(0.5 - max(dot(q, normalize(r)), q.x), length(g), p - g);
}

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float t = mod(TIME, 300.0);
	vec4 cell = hex(vec2(c.x * 5.2, c.y * 4.0));
	float id = hash(floor(vec2(cell.z * 2.0, cell.w / 0.8660254) + 0.5));
	// Contorno chanfrado.
	float edge = max(max(abs(c.x), abs(c.y)), (abs(c.x) + abs(c.y)) * 0.72);
	float inside = step(edge, 1.0) * step(length(c) * 0.72, unfold);
	float rim = smoothstep(0.9, 0.975, edge) + 0.5 * smoothstep(0.72, 1.0, edge) * 0.5;
	// Fraco, os favos vão morrendo um a um e os que sobram piscam.
	float alive = step(id, force * 1.1);
	float blink = mix(step(0.35, fract(id * 7.0 + t * (6.0 + 9.0 * id))), 1.0, smoothstep(0.15, 0.7, force));
	float line = smoothstep(0.075, 0.02, cell.x);
	float body = 0.1 + 0.12 * sin(t * 5.0 + id * 40.0);
	float wave = smoothstep(0.12, 0.0, abs(fract(length(c) * 0.8 - t * (0.8 + 1.6 * heat)) - 0.5)) * 0.25;
	float quiet = mix(1.0, smoothstep(0.1, 0.95, length(c * vec2(1.0, 0.9))) * 0.75 + 0.07, clear_view);
	float light = (line * 0.75 + max(body, 0.0) + wave) * alive * blink * quiet * (0.3 + 0.7 * force) + rim * (0.12 + 0.68 * force) * mix(1.0, blink, 0.5);
	vec3 tone = mix(cold, hot, heat);
	light *= 0.8 + 0.25 * heat;
	light += flash * (0.25 + line) * mix(1.0, 0.45, clear_view);
	light *= inside;
	ALBEDO = mix(tone, vec3(1.0), clamp(flash * 0.6 + rim * 0.25, 0.0, 1.0)) * max(light, 1.0);
	ALPHA = clamp(light, 0.0, 1.0);
}
