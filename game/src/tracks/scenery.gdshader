// Cenário (ADR-83). A luz vem pintada nos vértices (COLOR), calculada na geração do mapa; aqui entram
// a textura (grão, manchas, escorridos), as quinas gastas e o tom pálido que faz os pilotos saltarem.
// COLOR.a = 0: superfície acesa (neon, lâmpada), sem textura. UV2: medida da face da caixa, em m.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;
uniform float grain = 0.3;
uniform float stains = 0.4;
uniform float pale = 0.35;  // quanto perde de cor
uniform float lift = 0.12;  // quanto vai na direção do véu
uniform vec3 veil = vec3(0.6, 0.6, 0.7);
uniform float gain = 1.0;

global uniform bool lite;  // qualidade baixa (ADR-107): sem reflexos nem textura fina

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = NORMAL;
}

void fragment() {
	vec3 an = abs(world_normal);
	bool flat_face = an.y > max(an.x, an.z);
	vec2 at = flat_face ? world_pos.xz : (an.x > an.z ? world_pos.zy : world_pos.xy);
	float fine = lite ? 0.5 : texture(detail_tex, at * 0.55).r;
	float wide = texture(detail_tex, at * 0.07).g;
	float k = 1.0 + (fine - 0.5) * grain + (wide - 0.5) * stains;
	if (!flat_face && !lite) {
		// Escorridos: a mesma textura esticada na vertical.
		k += (texture(detail_tex, at * vec2(0.45, 0.035)).b - 0.5) * 0.3;
	}
	if (UV2.x > 0.0 && !lite) {
		vec2 edge = min(UV, 1.0 - UV) * UV2;
		float d = min(edge.x, edge.y);
		float w = max(fwidth(d), 0.002);
		float size = min(0.05, min(UV2.x, UV2.y) * 0.12);
		// Some quando a quina fica menor que um ponto na tela.
		k += (1.0 - smoothstep(size - w, size + w, d)) * 0.28 * clamp(size / w, 0.0, 1.0);
		if (!flat_face) {
			k *= mix(0.72, 1.0, smoothstep(0.0, 0.8, (1.0 - UV.y) * UV2.y / max(0.6, min(UV2.y, 1.6))));
		}
	}
	vec3 lit = COLOR.rgb * k * gain;
	float lum = dot(lit, vec3(0.299, 0.587, 0.114));
	lit = mix(mix(lit, vec3(lum), pale), veil, lift);
	ALBEDO = mix(COLOR.rgb, lit, COLOR.a);
}
