// Energia do Machado do Vazio (ADR-89): plasma que jorra do gancho da haste e se abre em meia-lua. Nada aqui
// é forma pronta: o contorno sai, a cada pixel, de um campo torcido por ruído que corre para fora.
// UV = posição no plano da lâmina em metros (x para fora da haste, y para a ponta), a partir do gancho.
// UV2.x = fase da folha (são várias, em leque, para ter volume de qualquer lado).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform float unstable = 0.0;  // 0 a 1: carga e golpe
uniform float grow = 1.0;
uniform float lit = 1.0;  // 0 apagada, 1 acesa
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

void fragment() {
	float t = mod(TIME, 600.0);
	float phase = UV2.x;
	vec2 p = UV / grow;
	float far = length(p);
	// Duas torções: ondas largas e lentas, línguas finas e rápidas. Crescem longe do gancho e com a carga.
	vec2 big = texture(noise_tex, p * 0.3 + vec2(phase * 0.37 - t * 0.31, t * 0.23)).rg - 0.5;
	vec2 small = texture(noise_tex, p * 0.8 + vec2(phase * 0.71 - t * 1.1, t * 0.45)).gb - 0.5;
	float loose = smoothstep(0.05, 0.6, far) * (0.8 + 0.7 * unstable);
	vec2 q = p + (big * 0.55 + small * 0.26) * loose;
	float r = length(q);
	float a = atan(q.y, q.x + 0.12);
	// Surto: a lâmina inteira incha e murcha aos trancos.
	float surge = texture(noise_tex, vec2(t * 0.83, 0.13 + phase * 0.05)).r - 0.5 + 0.7 * (texture(noise_tex, vec2(t * 2.7, 0.61)).g - 0.5);
	float edge = (0.86 + 0.12 * unstable) * (1.0 + surge * (0.35 + 0.4 * unstable)) * lit * (1.0 + 1.2 * lit * (1.0 - lit));
	edge *= 1.0 - 0.06 * a * a;
	// Jatos do gancho até o gume, sempre correndo para fora.
	float jet = texture(noise_tex, vec2(a * 0.2 + phase * 0.23, r * 0.33 - t * 1.1)).r;
	float jet_fine = texture(noise_tex, vec2(a * 0.5 - phase * 0.4, r * 0.6 - t * 1.9)).g;
	float flow = clamp((jet * 0.6 + jet_fine * 0.4 - 0.5) * 1.7 + 0.5, 0.0, 1.0);
	float span = smoothstep(1.62, 1.05, abs(a));
	float d = r - edge;
	float rim = exp(-pow(d / (d > 0.0 ? 0.075 : 0.17), 2.0));
	float tongues = d > 0.0 ? exp(-d / 0.16) * smoothstep(0.5, 0.95, flow) : 0.0;
	float fill = d < 0.0 ? smoothstep(0.35, 0.9, flow) * (0.25 + 0.45 * smoothstep(0.0, 0.8, r)) : 0.0;
	float root = exp(-far * far / 0.018) * (0.7 + 0.6 * flow);
	float heat = (rim * (0.6 + 0.75 * flow) + tongues * 0.8 + fill) * span * step(0.01, lit) + root * lit;
	heat *= 1.0 - smoothstep(1.2, 1.42, max(length(UV) * 0.95, far));
	// Fios de raio no meio do plasma, trocando de lugar.
	float thread = texture(noise_tex, q * 0.4 + vec2(floor(t * 14.0) * 0.137, phase * 0.3)).b;
	float bolt = smoothstep(0.014, 0.0, abs(thread - 0.5)) * smoothstep(0.12, 0.5, heat) * (0.5 + 0.5 * unstable);
	vec3 c = mix(vec3(0.16, 0.0, 0.42), vec3(0.52, 0.05, 1.0), smoothstep(0.1, 0.5, heat));
	c = mix(c, vec3(0.88, 0.32, 1.0), smoothstep(0.55, 0.95, heat));
	c = mix(c, vec3(1.0, 0.88, 1.0), max(smoothstep(0.95, 1.4, heat), bolt));
	ALBEDO = c * 1.15;
	ALPHA = clamp(smoothstep(0.08, 0.55, heat) * 0.72 + bolt * 0.6, 0.0, 0.92);
}
