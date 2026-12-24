// Contorno de nanquim dos personagens: como `ink.gdshader`, e some junto com a placa que caiu.
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;

uniform vec4 ink : source_color = vec4(0.02, 0.015, 0.03, 1.0);
uniform vec4 far_ink : source_color = vec4(0.02, 0.015, 0.03, 1.0);
uniform float width = 1.0;
uniform float lost = 0.0;

global uniform bool lite;

varying float dist;

void vertex() {
	float plate = floor(COLOR.r * 10.2 + 0.5);
	dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	VERTEX += normalize(NORMAL) * clamp(dist * 0.0016, 0.0012, 0.03) * width * (lite ? 2.0 : 1.0);
	if (plate > 0.5 && plate <= lost + 0.1) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	ALBEDO = mix(ink.rgb, far_ink.rgb, smoothstep(12.0, 40.0, dist));
}
