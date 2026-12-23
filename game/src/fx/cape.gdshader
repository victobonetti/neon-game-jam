// Capa da Rainha (ADR-86): pano por fora, forro claro por dentro, barra dourada e a borda rasgada.
shader_type spatial;
render_mode cull_disabled;

uniform vec4 outside : source_color = vec4(0.62, 0.08, 0.32, 1.0);
uniform vec4 inside : source_color = vec4(0.18, 0.03, 0.1, 1.0);
uniform vec4 trim : source_color = vec4(1.0, 0.85, 0.4, 1.0);
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;

void fragment() {
	vec4 wide = texture(detail_tex, UV * vec2(0.8, 1.2));
	float tear = 0.93 + 0.07 * wide.g + 0.025 * sin(UV.x * 40.0) - 0.05 * step(0.62, wide.r);
	if (UV.y > tear) {
		discard;
	}
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	float fold = sin(UV.x * 34.0 + sin(UV.y * 5.0) * 1.5) * smoothstep(0.0, 0.5, UV.y);
	NORMAL = normalize(n + (VIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz * fold * 0.18);
	vec3 col = FRONT_FACING ? inside.rgb : outside.rgb;
	col *= 0.86 + 0.18 * fold + (wide.g - 0.5) * 0.3;
	float side = min(UV.x, 1.0 - UV.x);
	float band = max(1.0 - smoothstep(0.03, 0.036, side), smoothstep(0.86, 0.865, UV.y) * (1.0 - smoothstep(0.895, 0.9, UV.y)));
	col = mix(col, trim.rgb, band);
	float line = smoothstep(tear - 0.012, tear - 0.004, UV.y) + 1.0 - smoothstep(0.006, 0.012, side);
	col *= 1.0 - clamp(line, 0.0, 1.0) * 0.85;
	ALBEDO = clamp(col, 0.0, 1.0);
	METALLIC = band * 0.5;
	ROUGHNESS = mix(0.8, 0.4, band);
}

#include "res://src/fx/manga_light.gdshaderinc"
