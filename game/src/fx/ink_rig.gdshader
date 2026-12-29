// Contorno de nanquim (ADR-85), na moto de peças que se mexem (ADR-186): a mesma malha um pouco inflada e virada do avesso. O traço tem
// largura quase constante na tela: perto fica fino, de longe ganha a cor da equipe para o piloto
// saltar do fundo.
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;

#include "res://src/fx/rig.gdshaderinc"

uniform vec4 ink : source_color = vec4(0.02, 0.015, 0.03, 1.0);
uniform vec4 far_ink : source_color = vec4(0.02, 0.015, 0.03, 1.0);
uniform float width = 1.0;

global uniform bool lite;  // com poucos pontos na tela o traço fino vira pontilhado: engrossa

varying float dist;

void vertex() {
	VERTEX = rig_point(UV2.y, VERTEX);
	NORMAL = rig_way(UV2.y, NORMAL);
	vec3 v = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	dist = length(v);
	float w = clamp(dist * 0.0016, 0.0012, 0.03) * width * (lite ? 2.0 : 1.0);
	VERTEX += normalize(NORMAL) * w;
}

void fragment() {
	ALBEDO = mix(ink.rgb, far_ink.rgb, smoothstep(12.0, 40.0, dist));
}
