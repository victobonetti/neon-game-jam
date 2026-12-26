class_name ClimbWall
extends RefCounted
## O painel das paredes de subir (ADR-172), igual em todo mapa para ser reconhecido de longe: aço escuro,
## setas ciano que sobem do asfalto e um tubo rosa no alto. A forma sai da pista: onde se vê é onde a roda anda.

const STEP := 2.0  ## m entre fatias
const COLUMNS := 12
const APRON := 2.6  ## m de setas no asfalto antes da curva
const LIP := 0.35  ## m da borda de cima, para fora

const PANEL := """
shader_type spatial;
render_mode unshaded, cull_disabled;
// UV = (s, m desde o começo da curva); UV2 = (altura da parede ali, quanto ela já subiu)
uniform vec3 up_color = vec3(0.1, 0.95, 1.0);
uniform vec3 top_color = vec3(1.0, 0.22, 0.6);
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;
void fragment() {
	float y = UV.y;
	float cell = 3.0;
	float u = fract(UV.x / cell) - 0.5;
	// Setas: um V deitado que sobe, para quem vem de qualquer lado.
	float v = fract((y - abs(u) * -1.6) / 1.7 - TIME * 0.9);
	float w = fwidth(y) / 1.7 + 0.01;
	float arrow = smoothstep(0.0, w, v) * (1.0 - smoothstep(0.2, 0.2 + w, v)) * step(abs(u), 0.3);
	float grow = smoothstep(0.05, 0.6, UV2.y);
	float floor_part = 1.0 - step(0.0, y);
	arrow *= grow * mix(1.0, smoothstep(-2.6, -0.6, y), floor_part);
	if (floor_part > 0.5 && arrow < 0.15) { discard; }
	vec2 seam = abs(fract(vec2(UV.x / 4.0, (y + 0.1) / 1.35)) - 0.5);
	float line = max(smoothstep(0.485, 0.497, seam.x), smoothstep(0.475, 0.492, seam.y));
	float worn = texture(detail_tex, UV * 0.07).g * 0.6 + texture(detail_tex, UV * 0.4).r * 0.4;
	vec3 c = COLOR.rgb * (0.7 + 0.6 * worn) * (1.0 - 0.6 * line);
	float top = smoothstep(UV2.x - 0.17, UV2.x - 0.12, y);
	c = mix(c, top_color * 1.25, top);
	c = mix(c, up_color * mix(0.55, 1.0, clamp(y / UV2.x, 0.0, 1.0)), arrow * 0.85 * (1.0 - top));
	c += up_color * 0.05 * grow * (1.0 - floor_part);
	ALBEDO = c;
}
"""


## Uma malha por mapa. `shade(ponto, normal, cor) -> Color` é a luz pintada do mapa.
static func build(parent: Node3D, track: RingTrack, shade: Callable, base: Color) -> void:
	if track.walls.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for wall in track.walls:
		var slices := ceili((wall.y - wall.x) / STEP)
		var last: Array = []
		for i in slices + 1:
			var row := _slice(track, lerpf(wall.x + 0.05, wall.y - 0.05, float(i) / slices), shade, base)
			if not last.is_empty():
				for j in row.size() - 1:
					for q: Array in [[last, j], [row, j], [row, j + 1], [last, j], [row, j + 1], [last, j + 1]]:
						var p: Array = q[0][q[1]]
						st.set_color(p[1])
						st.set_uv(p[2])
						st.set_uv2(p[3])
						st.add_vertex(p[0])
			last = row
	var m := ShaderMaterial.new()
	m.shader = ShaderCache.from_code(PANEL)
	m.set_shader_parameter("detail_tex", SceneLook.detail())
	var node := MeshInstance3D.new()
	node.name = "ClimbWall"
	node.mesh = st.commit()
	node.material_override = m
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)


## Pontos de uma fatia, do asfalto à borda de cima: [lugar, cor, uv, uv2].
static func _slice(track: RingTrack, s: float, shade: Callable, base: Color) -> Array:
	var out := []
	var limit := track.limit_at(s)
	var k := track.lift_at(s)
	var high := maxf(0.4, limit - track.wall_from)
	for j in range(-2, COLUMNS + 1):
		var x := track.wall_from + (APRON * j / 2.0 if j < 0 else high * j / COLUMNS)
		var n := track.surface_normal(s, x)
		var p := track.to_world(s, x) + n * 0.03
		out.append([p, shade.call(p + n * 0.1, n, base), Vector2(s, x - track.wall_from), Vector2(high, k)])
	var tip: Array = out[-1]
	out.append([(tip[0] as Vector3) + track.outward(s) * LIP, (tip[1] as Color).darkened(0.3), tip[2], tip[3]])
	return out
