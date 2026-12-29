// Acabamento das motos, armaduras e armas (ADR-85): matéria de verdade (verniz, aço escovado,
// borracha, couro, madeira) com o traço do mangá da arte original (sombra em dois tons, hachura,
// brilho recortado, reflexo em faixas no cromado).
// A textura vem do lugar do ponto na peça: nenhuma malha precisa de UV. As peças têm a normal de cada
// face e as quinas chanfradas ligam uma à outra; no meio do chanfro a normal interpolada encurta, e
// é assim que o shader acha as quinas para gastar a tinta.
//
// `baked` = várias peças numa malha só (LowPoly.fuse): cor em COLOR.rgb e sombra em COLOR.a;
// UV = (matéria, metal); UV2 = (aspereza, pintura de equipe). Solta: tudo vem dos parâmetros.
uniform vec4 albedo : source_color = vec4(1.0);
uniform float metal = 0.0;
uniform float rough = 0.4;
uniform float kind = 0.0;  // 0 verniz, 1 aço, 2 borracha e couro, 3 madeira, 4 pneu, 5 pano, 6 liso, 7 ferrugem
uniform bool baked = false;
uniform float heat = 0.0;  // brasa (canos e pontas quentes)
uniform float heat_tint : hint_range(0.0, 1.0) = 0.0;  // quanto a própria cor já virou brasa
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;
// Pintura de equipe: R traço preto, G emblema, B cor da equipe, A cor clara.
uniform sampler2D livery_tex : filter_linear_mipmap_anisotropic, repeat_disable, hint_default_transparent;
uniform int livery = 0;  // 0 nenhuma, 1 dos lados
uniform vec4 emblem : source_color = vec4(0.88, 0.7, 0.25, 1.0);
uniform vec4 team : source_color = vec4(0.05, 0.22, 0.9, 1.0);
uniform vec4 pale : source_color = vec4(0.88, 0.85, 0.76, 1.0);

global uniform bool lite;  // qualidade baixa (ADR-107): sem reflexos nem textura fina

varying vec3 obj;
varying vec3 onrm;
varying vec4 mat;  // matéria, metal, aspereza, pintura
varying vec4 tone;  // cor e sombra pintada

#ifdef RIGGED
uniform vec4 lamps = vec4(1.0);  // força dos canais acesos: farol, turbina, respiros, freio
uniform float neon = 1.0;
uniform float hurt = 0.0;  // 0 a 1: a tinta risca, descasca e queima conforme a moto apanha (ADR-188)
uniform sampler2D livery_top : filter_linear_mipmap_anisotropic, repeat_disable, hint_default_transparent;  // a mesma pintura vista de cima (ADR-187)
#endif

void vertex() {
	obj = VERTEX;
	onrm = NORMAL;
	if (baked) {
		mat = vec4(UV, UV2);
		tone = vec4(pow(COLOR.rgb, vec3(2.2)), COLOR.a);
#ifdef RIGGED
		mat.w = mod(UV2.y + 0.1, 2.0) - 0.1;
		VERTEX = rig_point(UV2.y, VERTEX);
		NORMAL = rig_way(UV2.y, NORMAL);
#endif
	} else {
		mat = vec4(kind, metal, rough, 1.0);
		tone = vec4(albedo.rgb, COLOR.r);
	}
}

vec4 livery_at(vec3 p, vec3 n) {
#ifdef RIGGED
	if (livery == 1) {
		vec2 at = vec2(n.x > 0.0 ? 1.3 - p.z : p.z + 1.7, 1.15 - p.y) / vec2(3.0, 1.05);
		at = clamp(at, 0.002, 0.998);
		at.y = at.y * 0.5 + (n.x > 0.0 ? 0.0 : 0.5);
		vec4 side = texture(livery_tex, at) * smoothstep(0.3, 0.45, abs(n.x));
		vec4 top = texture(livery_top, clamp(vec2(p.x / 0.7 + 0.5, (p.z + 1.7) / 3.0), 0.002, 0.998));
		return max(side, top * smoothstep(0.5, 0.7, n.y));
	}
#endif
	vec2 at = vec2(n.x > 0.0 ? 1.1 - p.z : p.z + 1.1, 1.15 - p.y) / vec2(2.2, 1.05);
	at = clamp(at, 0.002, 0.998);
	at.y = at.y * 0.5 + (n.x > 0.0 ? 0.0 : 0.5);
	return texture(livery_tex, at) * smoothstep(0.3, 0.45, abs(n.x));
}

// O mesmo desenho sem as texturas finas, o relevo e a hachura: cor, pintura de equipe, cromado e traço.
void plain(vec3 n, vec3 wr, float ndv, float near, out vec3 col, out float m, out float r) {
	col = tone.rgb;
	m = mat.y;
	r = mat.z;
	if (mat.w > 0.5 && livery > 0) {
		vec4 paint = livery_at(obj, n);
		col = mix(mix(col, team.rgb, paint.b), pale.rgb, paint.a);
		col = mix(mix(col, emblem.rgb, paint.g), vec3(0.012, 0.01, 0.018), paint.r);
	}
	float band = mix(0.5, 1.5, smoothstep(-0.05, 0.02, wr.y)) * mix(1.0, 0.6, smoothstep(0.05, 0.12, wr.y) - smoothstep(0.3, 0.75, wr.y));
	col *= mix(1.0, band, m * clamp((0.75 - r) * 2.2, 0.0, 1.0) * 0.85);
	col *= mix(1.0, 0.25, smoothstep(0.24, 0.1, ndv) * near);
}

void fragment() {
	int k = int(mat.x + 0.5);
	float near = 1.0 - smoothstep(6.0, 16.0, -VERTEX.z);
	vec3 n = normalize(onrm);
#ifdef RIGGED
	if (k >= 8) {  // canal aceso: a cor é a da luz
		float on = k == 12 ? neon : lamps[k - 8];
		ALBEDO = tone.rgb * 0.25;
		ROUGHNESS = 0.4;
		EMISSION = mix(tone.rgb, vec3(1.0), clamp(on * 0.12 - 0.22, 0.0, 0.6)) * on;
	} else
#endif
	if (lite) {
		vec3 c;
		float mm;
		float rr;
		plain(n, normalize((INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz), clamp(dot(NORMAL, VIEW), 0.0, 1.0), near, c, mm, rr);
		if (k == 7) {  // a ferrugem é a cor da peça: fica, com uma leitura só
			vec2 q = abs(n.y) > max(abs(n.x), abs(n.z)) ? obj.xz : (abs(n.x) > abs(n.z) ? obj.zy : obj.xy);
			float low = texture(detail_tex, q * 0.8).g;
			float grit = texture(detail_tex, q * 6.0).r;
			float run = texture(detail_tex, vec2(q.x * 4.0, q.y * 0.5 + 0.17)).g;
			float eat = low * 0.45 + grit * 0.35 + run * 0.4 + (1.0 - tone.a) * 0.3;
			c = mix(c * (0.75 + grit * 0.4), vec3(0.42, 0.15, 0.045) * (0.55 + grit * 0.8), smoothstep(0.48, 0.78, eat));
			mm = 0.0;
			rr = 0.9;
		}
#ifdef RIGGED
		c *= 1.0 - hurt * 0.5 * smoothstep(0.1, 0.8, sin(obj.x * 9.0 + obj.y * 7.0) * sin(obj.z * 6.0 + obj.y * 5.0));
#endif
		ALBEDO = clamp(mix(c, vec3(0.8, 0.3, 0.12), heat_tint), 0.0, 1.0) * tone.a;
		METALLIC = mm * 0.9;
		ROUGHNESS = rr;
		SPECULAR = 0.5;
		AO = mix(0.6, 1.0, tone.a);
		EMISSION = vec3(1.0, 0.35, 0.1) * heat;
	} else {
	vec3 an = abs(n);
	// Eixo do lado para onde a face olha: um plano só por ponto.
	vec2 at = an.y > max(an.x, an.z) ? obj.xz : (an.x > an.z ? obj.zy : obj.xy);
	float edge = clamp((1.0 - dot(onrm, onrm)) * 2.3 - 0.18, 0.0, 1.0);
	vec3 col = tone.rgb;
	float ao = tone.a;
	float m = mat.y;
	float r = mat.z;
	vec4 wide = texture(detail_tex, at * 1.7);
	vec4 fine = texture(detail_tex, at * 7.3 + 0.31);
	float bump = 0.0;
	float glint = 0.0;
	if (mat.w > 0.5 && livery > 0) {
		vec4 paint = livery_at(obj, n);
		float worn = smoothstep(0.3, 0.42, wide.g * 0.6 + fine.r * 0.4);
		col = mix(col, team.rgb, paint.b * worn);
		col = mix(col, pale.rgb, paint.a * worn);
		col = mix(col, emblem.rgb, paint.g);
		m = mix(m, 0.55, paint.g);
		col = mix(col, vec3(0.012, 0.01, 0.018), paint.r);
		r = mix(r, 0.6, paint.r);
	}
	if (k == 0) {
		// Verniz: manchas leves, riscos finos e a tinta gasta até o aço nas quinas.
		col *= 1.0 + (wide.g - 0.5) * 0.24;
		float scratch = texture(detail_tex, vec2(at.x * 0.9 + at.y * 0.35, at.y * 13.0 - at.x * 4.0)).b;
		float gash = 0.0;
#ifdef RIGGED
		gash = hurt;
#endif
		scratch = smoothstep(0.74 - gash * 0.14, 0.82 - gash * 0.1, scratch) * near * (0.45 + gash);
		float chip = smoothstep(0.5, 0.62, edge * 0.42 + fine.r * 0.55 + (wide.r - 0.5) * 0.3) * step(0.04, edge);
		chip = max(chip, smoothstep(0.78, 0.84, wide.r * 0.6 + fine.r * 0.4 + gash * 0.24) * gash);
		float soot = smoothstep(0.62, 0.42, texture(detail_tex, at * 0.9 + 0.13).g + (1.0 - gash) * 0.4);
		float bare = max(chip * 0.85, scratch * 0.6);
		col = mix(col, vec3(0.5, 0.49, 0.5), bare * 0.8);
		m = mix(m, 0.7, bare);
		col *= 1.0 - soot * 0.5 * gash;
		r = clamp(r + (wide.r - 0.5) * 0.22 + (1.0 - ao) * 0.2, 0.12, 0.9);
		glint = edge * (1.0 - chip) * 0.5;
	} else if (k == 1) {
		// Aço: escovado no comprimento da peça, manchas de óleo e quinas polidas.
		float brush = texture(detail_tex, vec2(at.x * 1.1, at.y * 46.0)).r;
		col *= 0.86 + brush * 0.22 + (wide.g - 0.5) * 0.35;
		r = clamp(r + (brush - 0.5) * 0.28 + (wide.b - 0.5) * 0.25, 0.14, 0.8);
		float oil = smoothstep(0.55, 0.75, wide.g + (1.0 - ao) * 0.25);
		col *= mix(1.0, 0.76, oil);
		r = mix(r, 0.6, oil * 0.6);
		glint = edge * 0.9;
		col = mix(col, vec3(0.9, 0.9, 0.93) * max(max(col.r, col.g), col.b) * 1.3, edge * 0.6);
	} else if (k == 2) {
		// Borracha, couro e polímero: grão miúdo e quinas esbranquiçadas.
		bump = fine.r * near * 0.35;
		col = col * (0.9 + fine.r * 0.2) + vec3(0.05) * edge * wide.g;
		r = clamp(0.62 + (fine.r - 0.5) * 0.4, 0.3, 0.95);
		glint = edge * 0.22;
	} else if (k == 3) {
		// Madeira: veios que seguem o comprimento (Z) e nós.
		float warp = texture(detail_tex, vec2(obj.z * 0.4, atan(obj.x, obj.y) * 0.32)).g;
		float ring = sin((length(obj.xy) * 60.0 + warp * 26.0 + obj.z * 1.5));
		float fibre = texture(detail_tex, vec2(obj.z * 0.7, atan(obj.x, obj.y) * 5.0)).r;
		col *= 0.78 + 0.16 * ring + fibre * 0.34;
		bump = fibre * near;
		r = 0.5 + fibre * 0.3;
	} else if (k == 4) {
		// Pneu: sulcos em V na banda e letras gastas no flanco. A roda gira em volta do eixo X.
		float ang = atan(obj.y, obj.z);
		float groove = abs(fract(ang * 7.0 + abs(obj.x) * 9.0) - 0.5);
		float w = fwidth(ang * 7.0) + 0.02;
		float tread = (1.0 - smoothstep(0.07, 0.07 + w, groove)) * smoothstep(0.35, 0.6, 1.0 - an.x) * clamp(0.3 / w, 0.0, 1.0);
		float worn = smoothstep(0.7, 0.95, 1.0 - an.x);
		col = mix(col * (0.85 + fine.r * 0.4), col * 1.5 + 0.015, worn * 0.6);
		col = mix(col, vec3(0.004), tread);
		r = 0.8;
		bump = fine.r * near * 0.6;
	} else if (k == 6) {
		// Liso (ADR-148): a cor pura, fosca, só com as quinas claras.
		r = 0.8;
		glint = edge * 0.5;
	} else if (k == 7) {
		// Ferrugem (ADR-169): tinta velha descascando em placas, aço oxidado por baixo e lágrimas escorridas.
		float drip = texture(detail_tex, vec2(at.x * 5.0, at.y * 0.7 + 0.17)).g;
		float low = texture(detail_tex, at * 0.8).g;
		float eaten = low * 0.4 + fine.r * 0.35 + wide.r * 0.2 + drip * 0.15 + edge * 0.5 + (1.0 - ao) * 0.35;
		float rust = smoothstep(0.5, 0.72, eaten);
		float deep = smoothstep(0.64, 0.95, eaten + (fine.g - 0.5) * 0.3);
		float tears = smoothstep(0.56, 0.72, drip) * (1.0 - rust) * 0.6;
		vec3 oxide = mix(vec3(0.42, 0.15, 0.045), vec3(0.17, 0.06, 0.03), deep) * (0.75 + fine.r * 0.6);
		col = mix(col * (0.8 + wide.b * 0.35), oxide, max(rust, tears));
		float lip = smoothstep(0.45, 0.5, eaten) * (1.0 - smoothstep(0.5, 0.54, eaten));
		col = mix(col, col * 1.7 + 0.03, lip * 0.7);  // a borda da tinta levantada
		m = mix(m, 0.15, rust);
		r = mix(0.55, 0.95, rust);
		bump = (rust * 0.6 + fine.r * 0.7) * near;
		glint = edge * (1.0 - rust) * 0.4;
	} else {
		// Pano: trama fina e dobras largas.
		float weave = sin(at.x * 900.0) * sin(at.y * 900.0) * near * 0.05;
		col *= 0.86 + (wide.g - 0.5) * 0.5 + weave + fine.r * 0.12;
		bump = wide.g * 2.0 * near;
		r = 0.85;
	}
	// Relevo tirado da própria textura.
	if (bump > 0.0) {
		vec3 dpx = dFdx(VERTEX);
		vec3 dpy = dFdy(VERTEX);
		vec3 r1 = cross(dpy, NORMAL);
		vec3 r2 = cross(NORMAL, dpx);
		float det = dot(dpx, r1);
		vec3 grad = sign(det) * (dFdx(bump) * r1 + dFdy(bump) * r2);
		NORMAL = normalize(abs(det) * NORMAL - grad * 0.0011);
	}
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 wr = normalize((INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz);
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	// Cromado de aerógrafo: chão escuro, linha clara do horizonte, faixa escura e céu claro.
	float y = wr.y + (wide.g - 0.5) * 0.16;
	float band = mix(0.34, 0.8, smoothstep(-0.7, -0.05, y));
	band = mix(band, 1.75, smoothstep(-0.05, 0.0, y));
	band = mix(band, 0.5, smoothstep(0.07, 0.12, y));
	band = mix(band, 1.45, smoothstep(0.3, 0.75, y));
	float shiny = clamp((0.75 - r) * 2.2, 0.0, 1.0);
	col *= mix(1.0, band, m * shiny * 0.85);
	// Verniz: um reflexo claro e recortado no ombro da peça.
	float window = smoothstep(0.5, 0.54, wr.y) * (1.0 - smoothstep(0.7, 0.78, wr.y)) * (1.0 - m) * shiny;
	vec3 shine = vec3(1.0, 0.98, 0.95) * (window * (0.05 + 0.16 * pow(1.0 - ndv, 2.0)) + glint * 0.16 * (0.35 + 0.65 * smoothstep(-0.3, 0.6, wn.y)));
	// Hachura na sombra: traços na diagonal que somem de longe.
	float dark = 1.0 - smoothstep(-0.55, 0.12, wn.y + (ao - 1.0) * 0.6);
	float h = (at.x + at.y) * 95.0;
	float hw = fwidth(h);
	float hatch = 1.0 - smoothstep(0.16, 0.16 + hw * 1.5, abs(fract(h) - 0.5));
	col *= 1.0 - hatch * dark * 0.4 * clamp(0.45 / hw - 0.6, 0.0, 1.0) * (1.0 - m * 0.5) * (k == 6 ? 0.0 : 1.0);
	// Traço de nanquim onde a superfície vira.
	col *= mix(1.0, 0.25, smoothstep(0.24, 0.1, ndv) * near * (1.0 - edge));
	ALBEDO = clamp(mix(col, vec3(0.8, 0.3, 0.12), heat_tint), 0.0, 1.0) * ao;
	METALLIC = m * 0.9;
	ROUGHNESS = r;
	SPECULAR = k == 6 ? 0.03 : 0.5;
	AO = mix(0.6, 1.0, ao);
	EMISSION = shine * ao + vec3(1.0, 0.35, 0.1) * heat;
	}
}

#include "res://src/fx/manga_light.gdshaderinc"
