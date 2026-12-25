shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
// Linha de luz da granada (ADR-151): apagada é um sulco escuro; ao armar, a luz corre do topo até embaixo.
uniform vec4 tint : source_color = vec4(1.0, 0.8, 0.36, 1.0);
uniform float sweep = 0.0; // 0 apagada, 1 toda acesa
uniform float level = 1.0; // brilho por cima do normal
uniform float radius = 0.048;
varying float down;

void vertex() {
	down = 0.5 - VERTEX.y / radius * 0.5;
}

void fragment() {
	float head = sweep * 1.35;
	float on = 1.0 - smoothstep(head - 0.12, head, down);
	float front = exp(-pow((down - head + 0.08) * 9.0, 2.0)) * (1.0 - smoothstep(0.9, 1.0, sweep));
	float core = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	vec3 lit = mix(tint.rgb, vec3(1.0), 0.25 + 0.5 * core) * min(level, 1.6);
	ALBEDO = mix(vec3(0.012, 0.012, 0.018), lit, on) + vec3(front);
}
