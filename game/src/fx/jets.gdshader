// Os jatos da moto (ADR-186): turbinas, bocais de manobra e vapor numa malha só. Cada um sai do bocal da sua peça e
// estica com a força dele. NORMAL = para onde cospe, UV = (0 na boca a 1 na ponta, número do jato), COLOR.r = comprimento.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://src/fx/rig.gdshaderinc"

uniform float force[16];
uniform vec3 rim : source_color = vec3(0.25, 0.55, 1.0);
uniform float burn = 0.0;  // turbo: anéis de choque

varying float on;
varying float steam;
varying vec2 way;

void vertex() {
	int id = int(UV.y + 0.5);
	on = force[id];
	steam = step(10.5, UV.y);
	way = vec2(UV.x, UV2.x);
	float wave = 1.0 + 0.1 * sin(TIME * 70.0 + UV.y * 2.1) * (1.0 - steam);
	VERTEX += NORMAL * COLOR.r * UV.x * on * wave;
	VERTEX = on < 0.02 ? vec3(0.0) : rig_point(UV2.y, VERTEX);
	NORMAL = rig_way(UV2.y, NORMAL);
}

void fragment() {
	float t = way.x;
	float core = way.y;  // 1 no miolo, 0 na chama de fora
	float ring = pow(0.5 + 0.5 * cos((t * 5.0 - 0.15) * 6.2832), 4.0) * burn * step(t, 0.75);
	float grain = 0.75 + 0.25 * sin(t * 26.0 - TIME * 60.0);
	vec3 fire = mix(rim, vec3(0.93, 0.98, 1.0), clamp(core * (1.25 - t) + ring * 0.7, 0.0, 1.0));
	float shape = (1.0 - t) * (1.0 - t * 0.35);
	float a = shape * mix(0.5 * grain, 1.0, core) + ring * 0.5 * core;
	ALBEDO = mix(fire * (1.15 + burn * 0.25), vec3(0.92, 0.94, 0.97), steam);
	ALPHA = clamp(mix(a * smoothstep(0.02, 0.3, on), shape * 0.45 * grain * min(on, 1.0), steam), 0.0, 1.0);
}
