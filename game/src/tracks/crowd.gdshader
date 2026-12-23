// Público do coliseu (ADR-30): MultiMesh com um boneco de caixas.
// Cor da instância: rgb = casaco já com a luz pintada; a = luz / 1,4 para calça, pele e cabelo.
// UV.x do vértice diz a parte: 0 casaco, 1 calça, 2 pele, 3 cabelo. Cada um pula no seu ritmo.
// (A cor da instância chega multiplicada em COLOR, também no renderizador de compatibilidade.)
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform float jump = 0.12;
uniform float excitement = 0.6;

varying vec3 v_col;

void vertex() {
	float id = float(INSTANCE_ID);
	float h = fract(sin(id * 12.9898) * 43758.5453);
	float hop = max(0.0, sin(TIME * (3.0 + h * 3.0) + h * 40.0));
	float active = step(1.0 - excitement, fract(h * 7.31));
	VERTEX.y += hop * hop * jump * active;
	VERTEX.y += UV.y * active * 1.05 * smoothstep(0.15, 0.6, hop);  // braços para cima (ADR-87)
	float part = UV.x;
	float light = COLOR.a * 1.4;
	vec3 skin = mix(vec3(0.62, 0.45, 0.33), vec3(0.45, 0.3, 0.22), fract(h * 3.7));
	vec3 other = part < 1.5 ? vec3(0.2, 0.19, 0.23) : (part < 2.5 ? skin : vec3(0.08, 0.06, 0.06));
	v_col = part < 0.5 ? COLOR.rgb : other * light;
}

void fragment() {
	ALBEDO = v_col;
}
