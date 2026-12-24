// Reflexo das luzes da rua no asfalto molhado (ADR-87), o chão riscado de cor da concept art. Espelho
// falso: o raio refletido é cruzado com duas "paredes de luz" que acompanham a pista em estádio (a de
// fora e a de dentro), feitas de lanternas e neon a cada `glow_step` m. Só contas, uma textura de ruído.
global uniform bool lite;  // qualidade baixa (ADR-107): o asfalto seca
uniform float track_radius = 52.0;
uniform float track_half = 75.0;  // metade da reta
uniform float wall_out = 17.0;  // m da linha central até as luzes de fora
uniform float wall_in = 17.0;
uniform float glow_height = 5.5;
uniform float glow_step = 3.2;
uniform float glow_neon = 0.4;  // quanto é neon (o resto é lanterna e lâmpada quente)
uniform float glow_power = 1.0;

float street_hash(float x) {
	return fract(sin(x * 12.9898) * 43758.5453);
}

// Onde o raio cruza a parede de raio `r`: (s aproximado, altura, distância). Distância < 0: não cruza.
vec3 street_wall(vec3 p, vec3 rd, float r, bool inner) {
	float side = p.x >= 0.0 ? 1.0 : -1.0;
	if (!inner) {
		side = rd.x >= 0.0 ? 1.0 : -1.0;
	}
	float t = (side * r - p.x) / (abs(rd.x) < 1e-4 ? 1e-4 : rd.x);
	float z = p.z + rd.z * t;
	if (t > 0.0 && abs(z) <= track_half) {
		return vec3(z + side * 400.0, p.y + rd.y * t, t);
	}
	float cz = (inner ? p.z : rd.z) >= 0.0 ? track_half : -track_half;
	vec2 o = vec2(p.x, p.z - cz);
	float a = max(dot(rd.xz, rd.xz), 1e-5);
	float b = dot(o, rd.xz);
	float disc = b * b - a * (dot(o, o) - r * r);
	if (disc < 0.0) {
		return vec3(-1.0);
	}
	t = (-b + (inner ? -1.0 : 1.0) * sqrt(disc)) / a;
	vec2 hit = o + rd.xz * t;
	if (inner && hit.y * sign(cz) < 0.0) {
		return vec3(-1.0);
	}
	return vec3(atan(hit.y, hit.x) * r + sign(cz) * 900.0, p.y + rd.y * t, t);
}

vec3 street_lights(vec3 hit, float seed) {
	if (hit.z < 0.0) {
		return vec3(0.0);
	}
	float at = hit.x / glow_step;
	float id = floor(at) + seed;
	float h = street_hash(id);
	float k = street_hash(id + 17.3);
	float across = (fract(at) - 0.3 - 0.4 * k) * glow_step;
	float width = 0.25 + 0.5 * h + hit.z * 0.006;
	float up = (hit.y - glow_height * (0.7 + 0.7 * k)) / (1.6 + hit.z * 0.05);
	float power = exp(-across * across / (width * width)) * exp(-up * up) * step(0.22, h);
	vec3 warm = mix(vec3(1.0, 0.3, 0.12), vec3(1.0, 0.66, 0.28), k);
	vec3 neon = k < 0.4 ? vec3(1.0, 0.22, 0.6) : (k < 0.75 ? vec3(0.2, 0.9, 1.0) : vec3(0.65, 0.35, 1.0));
	return (h > 1.0 - glow_neon ? neon : warm) * power;
}

// `ripple` = −0.5 a 0.5: o que entorta o espelho.
vec3 street_glow(vec3 p, vec3 cam, vec3 n, vec2 ripple) {
	if (lite) {
		return vec3(0.0);
	}
	vec3 v = normalize(p - cam);
	n = normalize(n + vec3(ripple.x, 0.0, ripple.y) * 0.035);
	vec3 rd = reflect(v, n);
	if (rd.y < 0.002) {
		return vec3(0.0);
	}
	vec3 c = street_lights(street_wall(p, rd, track_radius + wall_out, false), 3.0);
	float inward = dot(rd.xz, abs(p.z) > track_half ? vec2(p.x, p.z - sign(p.z) * track_half) : vec2(p.x, 0.0));
	if (inward < 0.0) {
		vec3 near = street_wall(p, rd, track_radius - wall_in, true);
		if (near.z > 0.0) {
			c = street_lights(near, 71.0);
		}
	}
	float fres = mix(0.12, 1.0, pow(1.0 - clamp(dot(-v, n), 0.0, 1.0), 3.0));
	return c * fres * glow_power;
}
