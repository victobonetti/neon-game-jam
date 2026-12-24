// Acabamento dos personagens (ADR-86): o relevo, a sombra e as quinas foram gravados da escultura
// (tools/personagens); aqui entram as cores da equipe, a matéria (pano, couro, aço, verniz, vidro) e o
// traço do mangá, no mesmo jeito de `paint.gdshader`.
//   n: normal (xy), sombra, quina (0,5 = plano)     m: cor da equipe, clara, dourado, escura
//   s: metal, aspereza, pano, luz acesa             e: um emblema de equipe por canal
// Nas três últimas o alfa vai invertido: a importação apaga a cor onde o alfa é 0.
// O que nenhuma cor cobre é couro preto ou, onde há metal, aço.
// Metal e pano ao mesmo tempo é pele (ADR-93): aí a cor da equipe vira o rosado e a clara, a unha.
shader_type spatial;

uniform sampler2D map_n : filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D map_m : filter_linear_mipmap_anisotropic, hint_default_black;
uniform sampler2D map_s : filter_linear_mipmap, hint_default_black;
uniform sampler2D map_e : filter_linear_mipmap_anisotropic, hint_default_black;
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 team : source_color = vec4(0.05, 0.22, 0.9, 1.0);
uniform vec4 pale : source_color = vec4(0.88, 0.85, 0.76, 1.0);
uniform vec4 gold : source_color = vec4(0.88, 0.7, 0.25, 1.0);
uniform vec4 dark : source_color = vec4(0.08, 0.12, 0.34, 1.0);
uniform vec4 steel : source_color = vec4(0.62, 0.63, 0.68, 1.0);
uniform vec4 leather : source_color = vec4(0.06, 0.055, 0.065, 1.0);
uniform vec4 flesh : source_color = vec4(0.82, 0.57, 0.42, 1.0);
uniform vec4 lamp : source_color = vec4(1.0, 0.55, 0.15, 1.0);
uniform float lamp_energy = 2.2;
uniform float gold_metal = 0.75;  // 0 = tinta (madeira do Sahur)
uniform float wood = 0.0;
uniform vec4 emblem_on = vec4(0.0);
uniform float detail_scale = 14.0;  // repetições da textura fina na folha inteira
uniform float lost = 0.0;  // quantas placas já caíram
// Pisca de golpe e contorno de luz na cor da equipe (ADR-39, ADR-83).
uniform vec4 flash_tint : source_color = vec4(1.0);
uniform vec4 glow_team : source_color = vec4(1.0);
uniform float flash = 0.0;
uniform float rim_far = 1.0;

global uniform bool lite;  // qualidade baixa (ADR-107): sem reflexos nem textura fina

varying vec3 wpos;

void vertex() {
	float plate = floor(COLOR.r * 10.2 + 0.5);
	if (plate > 0.5 && plate <= lost + 0.1) {
		VERTEX = vec3(0.0);  // placa caída: some sem mais um desenho
	}
	wpos = VERTEX;
}

void fragment() {
	vec4 t = texture(map_n, UV);
	vec4 m = texture(map_m, UV);
	vec4 s = texture(map_s, UV);
	vec4 em = texture(map_e, UV);
	m.a = 1.0 - m.a;
	s.a = 1.0 - s.a;
	em.a = 1.0 - em.a;
	em *= emblem_on;
	float emb = clamp(em.r + em.g + em.b + em.a, 0.0, 1.0);
	float dist = -VERTEX.z;
	if (lite) {
		// As cores, a sombra gravada, os vincos e o contorno de luz; sem texturas finas nem cromado.
		float bare = smoothstep(0.3, 0.6, s.r * s.b);
		m *= 1.0 - bare;
		vec3 c = team.rgb * m.r + pale.rgb * m.g + gold.rgb * m.b + dark.rgb * m.a
				+ mix(leather.rgb, steel.rgb, s.r) * clamp(1.0 - m.r - m.g - m.b - m.a, 0.0, 1.0);
		c = mix(mix(c, flesh.rgb, bare), gold.rgb, emb);
		float glass_only = (1.0 - smoothstep(0.08, 0.14, s.g)) * (1.0 - bare);
		c = mix(c, vec3(0.06, 0.06, 0.14), glass_only);
		c *= 1.0 - smoothstep(0.3, 0.9, clamp((0.45 - t.w) * 4.0, 0.0, 1.0)) * 0.55 * (1.0 - bare * 0.8);
		float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		float away = smoothstep(6.0, 45.0, dist) * rim_far;
		float halo = max(clamp(pow(1.0 - facing, 2.5) * mix(0.35, 1.0, away) * rim_far + away * 0.18, 0.0, 0.85), flash);
		ALBEDO = clamp(c, 0.0, 1.0) * mix(0.42, 1.0, t.z) * (1.0 - halo);
		METALLIC = s.r * (1.0 - bare) * 0.5 * (1.0 - halo);
		ROUGHNESS = max(s.g, 0.3);
		AO = mix(0.5, 1.0, t.z);
		EMISSION = lamp.rgb * s.a * lamp_energy + mix(glow_team.rgb, flash_tint.rgb, clamp(flash * 1.5, 0.0, 1.0)) * halo;
	} else {
	float near = 1.0 - smoothstep(6.0, 16.0, dist);
	vec2 q = t.xy * 2.0 - 1.0;
	vec4 wide = texture(detail_tex, UV * detail_scale * 0.22);
	vec4 fine = texture(detail_tex, UV * detail_scale);
	float skin = smoothstep(0.3, 0.6, s.r * s.b);
	vec2 tone = m.rg * skin;
	m *= 1.0 - skin;
	s.rb *= 1.0 - smoothstep(0.02, 0.3, s.r * s.b);
	float cloth = s.b;
	q += (fine.rg - 0.5) * near * mix(0.05, 0.16, cloth);
	vec3 n = normalize(TANGENT * q.x + BINORMAL * q.y + NORMAL * sqrt(max(0.0, 1.0 - dot(q, q))));
	float ao = t.z;
	float edge = clamp((t.w - 0.56) * 3.6, 0.0, 1.0);  // quina que gasta
	float vale = clamp((0.45 - t.w) * 4.0, 0.0, 1.0);  // vinco e emenda
	float metal = s.r;
	float r = s.g;
	float free = clamp(1.0 - m.r - m.g - m.b - m.a, 0.0, 1.0);
	vec3 col = team.rgb * m.r + pale.rgb * m.g + gold.rgb * m.b + dark.rgb * m.a + mix(leather.rgb, steel.rgb, metal) * free;
	// Pele: rosado nas juntas e nas pontas, manchas leves, unha clara, vincos quentes em vez de pretos.
	vec3 hue = flesh.rgb * mix(vec3(1.0), vec3(1.08, 0.74, 0.7), tone.r);
	hue = mix(hue, flesh.rgb * vec3(1.16, 1.12, 1.16) + 0.04, tone.g);
	hue *= 0.94 + (wide.g - 0.5) * 0.2 + (fine.r - 0.5) * 0.1 * (1.0 - tone.g);
	hue *= mix(vec3(1.0), vec3(0.62, 0.36, 0.3), smoothstep(0.1, 0.9, vale));
	hue *= mix(vec3(0.8, 0.52, 0.46), vec3(1.0), smoothstep(0.1, 0.85, ao));
	col = mix(col, hue, skin);
	metal = mix(metal, gold_metal, m.b);
	col = mix(col, gold.rgb, emb);
	metal = mix(metal, gold_metal * (1.0 - cloth * 0.6), emb);
	r = mix(r, 0.34, emb * (1.0 - cloth));
	float glass = 1.0 - smoothstep(0.08, 0.14, r);
	float hard = (1.0 - cloth) * (1.0 - glass);
	float painted = hard * (1.0 - metal) * clamp(m.r + m.g, 0.0, 1.0) * (1.0 - wood);
	// Pano: manchas largas, trama fina de perto, fundo das dobras mais escuro e saturado.
	float weave = sin(UV.x * 5200.0) * sin(UV.y * 5200.0) * near * 0.05;
	col *= mix(1.0, 0.88 + (wide.g - 0.5) * 0.3 + weave + (fine.r - 0.5) * 0.16, cloth);
	col = mix(col, col * col * 1.4, cloth * vale * 0.6);
	col = mix(col, col * 1.22 + 0.012, cloth * edge * 0.8);
	// Verniz: tinta lascada nas quinas até o aço.
	float chip = smoothstep(0.48, 0.6, edge * 0.5 + fine.r * 0.5 + (wide.r - 0.5) * 0.3) * step(0.05, edge) * painted;
	col = mix(col, vec3(0.5, 0.49, 0.5), chip * 0.8);
	metal = mix(metal, 0.7, chip);
	col *= mix(1.0, 1.0 + (wide.g - 0.5) * 0.22, painted);
	// Aço: escovado, óleo nos vãos e quinas polidas.
	float mt = metal * hard;
	float brush = texture(detail_tex, UV * vec2(2.0, 40.0)).r;
	col *= mix(1.0, 0.84 + brush * 0.2 + (wide.g - 0.5) * 0.35, mt);
	float oil = smoothstep(0.35, 0.85, (1.0 - ao) + (wide.g - 0.5) * 0.5) * mt;
	col *= 1.0 - oil * 0.45;
	r = clamp(r + ((brush - 0.5) * 0.2 + (wide.b - 0.5) * 0.24) * mt + oil * 0.25, 0.05, 0.95);
	col = mix(col, vec3(0.92, 0.92, 0.95) * max(max(col.r, col.g), col.b) * 1.3, edge * mt * 0.6);
	// Couro e borracha: grão e quinas gastas.
	float hide = hard * (1.0 - metal) * free * (1.0 - skin);
	col = col * mix(1.0, 0.85 + fine.r * 0.3, hide) + vec3(0.06) * edge * hide * wide.g;
	NORMAL = n;
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec3 wr = normalize((INV_VIEW_MATRIX * vec4(reflect(-VIEW, n), 0.0)).xyz);
	float ndv = clamp(dot(n, VIEW), 0.0, 1.0);
	// Cromado de aerógrafo, igual ao das motos: chão, horizonte claro, faixa escura, céu.
	float y = wr.y + (wide.g - 0.5) * 0.16;
	float band = mix(0.36, 0.8, smoothstep(-0.7, -0.08, y));
	band = mix(band, 1.65, smoothstep(-0.08, 0.02, y));
	band = mix(band, 0.55, smoothstep(0.05, 0.17, y));
	band = mix(band, 1.45, smoothstep(0.3, 0.75, y));
	float shiny = clamp((0.75 - r) * 2.2, 0.0, 1.0);
	col *= mix(1.0, band, metal * shiny * 0.85);
	float window = smoothstep(0.5, 0.54, wr.y) * (1.0 - smoothstep(0.7, 0.78, wr.y)) * (1.0 - metal) * shiny;
	vec3 shine = vec3(1.0, 0.98, 0.95) * window * (0.05 + 0.16 * pow(1.0 - ndv, 2.0)) * (1.0 - cloth);
	// Viseira: céu e horizonte refletidos em faixas roxas e azuis, como na prancha.
	vec3 sky = mix(vec3(0.05, 0.05, 0.12), vec3(0.42, 0.4, 0.75), smoothstep(-0.02, 0.06, y) * (1.0 - smoothstep(0.16, 0.24, y)));
	sky = mix(sky, vec3(0.75, 0.62, 0.6), smoothstep(0.42, 0.45, y) * (1.0 - smoothstep(0.55, 0.6, y)));
	col = mix(col, vec3(0.012, 0.012, 0.03), glass);
	shine += sky * glass * (0.3 + 0.7 * pow(1.0 - ndv, 2.0));
	metal *= 1.0 - glass;
	// Hachura na sombra: traços na diagonal da folha da peça, que somem de longe.
	float shade = 1.0 - smoothstep(-0.55, 0.12, wn.y + (ao - 1.0) * 0.8);
	float h = (UV.x + UV.y) * 340.0;
	float hw = fwidth(h);
	float hatch = 1.0 - smoothstep(0.16, 0.16 + hw * 1.5, abs(fract(h) - 0.5));
	col *= 1.0 - hatch * shade * 0.35 * clamp(0.45 / hw - 0.6, 0.0, 1.0) * (1.0 - metal * 0.5) * (1.0 - skin * 0.7) * (1.0 - glass);
	// Nanquim: nas emendas, nos vincos fundos e onde a superfície vira.
	col *= 1.0 - smoothstep(0.3, 0.9, vale) * mix(0.75, 0.45, cloth) * (1.0 - skin * 0.8);
	col *= mix(vec3(1.0), mix(vec3(0.25), vec3(0.6, 0.36, 0.32), skin), smoothstep(0.24, 0.1, ndv) * near);
	ALBEDO = clamp(col, 0.0, 1.0) * mix(0.42, 1.0, ao);
	METALLIC = metal * 0.9;
	ROUGHNESS = r;
	AO = mix(0.5, 1.0, ao);
	float edge_glow = pow(1.0 - ndv, 2.5);
	float far = smoothstep(6.0, 45.0, dist) * rim_far;
	float rim = clamp(edge_glow * mix(0.35, 1.0, far) * rim_far + far * 0.18, 0.0, 0.85);
	float mixv = max(rim, flash);
	vec3 tint = mix(glow_team.rgb, flash_tint.rgb, clamp(flash * 1.5, 0.0, 1.0));
	ALBEDO *= 1.0 - mixv;
	METALLIC *= 1.0 - mixv;
	EMISSION = shine * ao * (1.0 - mixv) + lamp.rgb * s.a * lamp_energy + tint * mixv;
	}
}

#include "res://src/fx/manga_light.gdshaderinc"
