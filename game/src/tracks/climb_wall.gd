class_name ClimbWall
extends RefCounted
## A cara das paredes de subir (ADR-172, ADR-173), igual em todo mapa para ser reconhecida de longe:
## painel escuro com costelas de luz, borda rosa no alto, faixa de setas no asfalto antes de cada ponta e
## uma placa com a seta que sobe. As setas do painel acendem até a altura que a sua velocidade segura.
## A forma sai da pista: onde se vê é onde a roda anda.

const STEP := 2.0  ## m entre fatias
const COLUMNS := 12
const LIP := 0.35  ## m da borda de cima, para fora
const RUNWAY := 60.0  ## m de setas no asfalto antes da parede
const LANE := 4.2  ## m de largura dessa faixa

const PANEL := """
shader_type spatial;
render_mode unshaded, cull_disabled;
// UV = (s, m desde o começo da curva); UV2 = (altura da parede ali, quanto ela já subiu)
uniform vec3 up_color = vec3(0.1, 0.95, 1.0);
uniform vec3 top_color = vec3(1.0, 0.22, 0.6);
uniform float reach = 99.0;
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;
void fragment() {
	float y = UV.y;
	float grow = smoothstep(0.0, 0.25, UV2.y);
	float worn = texture(detail_tex, UV * 0.07).g * 0.6 + texture(detail_tex, UV * 0.4).r * 0.4;
	vec2 seam = abs(fract(vec2(UV.x / 4.0, (y + 0.1) / 1.35)) - 0.5);
	float line = max(smoothstep(0.485, 0.497, seam.x), smoothstep(0.475, 0.492, seam.y));
	vec3 c = COLOR.rgb * (0.7 + 0.6 * worn) * (1.0 - 0.5 * line);
	// Até onde a sua velocidade segura: aceso; dali para cima, apagado.
	float held = 1.0 - smoothstep(reach - 0.15, reach + 0.15, y);
	c += up_color * (0.05 + 0.13 * held) * grow;
	float u = fract(UV.x / 4.0) - 0.5;
	float v = fract((y + abs(u) * 2.2) / 1.9 - TIME * 1.1 * held);
	float w = fwidth(y) / 1.9 + 0.01;
	float arrow = smoothstep(0.0, w, v) * (1.0 - smoothstep(0.3, 0.3 + w, v)) * step(abs(u), 0.36) * grow;
	c = mix(c, mix(up_color * 0.22, up_color * 1.25, held), arrow);
	// Costelas de luz de baixo até o alto: a curva da parede aparece de longe.
	float rib = abs(fract(UV.x / 8.0) - 0.5) * 8.0;
	float rw = max(0.09, fwidth(UV.x) * 0.7);
	c = mix(c, up_color * 1.3, (1.0 - smoothstep(rw, rw * 1.6, rib)) * grow);
	float foot = 1.0 - smoothstep(0.1, 0.16 + fwidth(y), y);
	c = mix(c, up_color * 1.4, foot * grow);
	float top = smoothstep(UV2.x - 0.26 - fwidth(y), UV2.x - 0.2, y);
	c = mix(c, top_color * 1.4, top);
	ALBEDO = c;
}
"""
## UV = (m que faltam para a parede, 0 a 1 de dentro para fora)
const RUN := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 up_color = vec3(0.1, 0.95, 1.0);
void fragment() {
	float side = abs(UV.y - 0.5);
	float near = 1.0 - clamp(UV.x / 60.0, 0.0, 1.0);
	float v = fract((UV.x - (0.5 - side) * 3.6) / 5.0 + TIME * 1.6);
	float w = fwidth(UV.x) / 5.0 + 0.01;
	float arrow = smoothstep(0.0, w, v) * (1.0 - smoothstep(0.34, 0.34 + w, v)) * step(side, 0.4);
	float edge = smoothstep(0.455, 0.47, side);
	if (max(arrow, edge) < 0.3) { discard; }
	ALBEDO = up_color * mix(0.55, 1.35, near);
}
"""
## A placa: uma seta que vem deitada e vira para cima. UV = (para fora, para baixo)
const SIGN := """
shader_type spatial;
render_mode unshaded, cull_back;
uniform vec3 up_color = vec3(0.1, 0.95, 1.0);
uniform vec3 top_color = vec3(1.0, 0.22, 0.6);
float seg(vec2 p, vec2 a, vec2 b) { vec2 d = b - a; return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0)); }
void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	float d = seg(p, vec2(-0.66, -0.52), vec2(-0.12, -0.52));
	vec2 q = p - vec2(-0.12, 0.0);
	if (q.x > 0.0 && q.y < 0.0) { d = min(d, abs(length(q) - 0.52)); }
	d = min(d, seg(p, vec2(0.4, 0.0), vec2(0.4, 0.3)));
	float ink = 1.0 - smoothstep(0.12, 0.12 + fwidth(p.x) * 1.5, d);
	vec2 h = p - vec2(0.4, 0.74);
	ink = max(ink, step(abs(h.x), -h.y * 0.75) * step(-0.44, h.y));
	float flow = 0.75 + 0.25 * sin((p.x + p.y) * 5.0 - TIME * 7.0);
	float rim = step(0.9, max(abs(p.x), abs(p.y)));
	ALBEDO = mix(mix(vec3(0.02, 0.03, 0.07), up_color * 1.35 * flow, ink), top_color * 1.3, rim);
}
"""

static var _panel: ShaderMaterial


## Acende o painel até a altura que `sim` segura agora.
static func show_reach(sim: BikeSim) -> void:
	if _panel == null:
		return
	var a := BikeSim.hold_angle(sim.speed)
	var foot := sim.track.wall_angle(0.0, sim.track.wall_from)
	_panel.set_shader_parameter("reach", 99.0 if a >= PI * 0.5 - 0.01 else maxf(0.0, a - foot) * sim.track.wall_radius)


## `shade(ponto, normal, cor) -> Color` é a luz pintada do mapa. `sign_size` e `sign_at` (x, altura): a placa.
static func build(parent: Node3D, track: RingTrack, shade: Callable, base: Color, sign_size: float, sign_at: Vector2) -> void:
	if track.walls.is_empty():
		return
	var st := SurfaceTool.new()
	var run := SurfaceTool.new()
	var boards := SurfaceTool.new()
	for t: SurfaceTool in [st, run, boards]:
		t.begin(Mesh.PRIMITIVE_TRIANGLES)
	for wall in track.walls:
		var slices := ceili((wall.y - wall.x) / STEP)
		var last: Array = []
		for i in slices + 1:
			var row := _slice(track, lerpf(wall.x + 0.05, wall.y - 0.05, float(i) / slices), shade, base)
			if not last.is_empty():
				_strip(st, last, row)
			last = row
		for way: float in [1.0, -1.0]:  # as duas pontas: cada uma avisa quem vem de lá
			var end := wall.x if way > 0.0 else wall.y
			var before: Array = []
			for i in ceili(RUNWAY / STEP) + 1:
				var gone := i * STEP - track.wall_taper * 0.4
				var row := []
				for j in 5:
					var x := track.wall_from - 0.15 - LANE * (1.0 - j / 4.0)
					var s := end - way * gone
					row.append([track.to_world(s, x) + track.surface_normal(s, x) * 0.05, Color.WHITE, Vector2(gone + track.wall_taper * 0.4, j / 4.0), Vector2.ZERO])
				if not before.is_empty():
					_strip(run, before, row)
				before = row
			_board(boards, track, end - way * 1.0, way, sign_size, sign_at)
	_panel = _add(parent, st, PANEL, "ClimbWall")
	_panel.set_shader_parameter("detail_tex", SceneLook.detail())
	_add(parent, run, RUN, "ClimbRunway")
	_add(parent, boards, SIGN, "ClimbSigns")


static func _strip(st: SurfaceTool, last: Array, row: Array) -> void:
	for j in row.size() - 1:
		for q: Array in [[last, j], [row, j], [row, j + 1], [last, j], [row, j + 1], [last, j + 1]]:
			var p: Array = q[0][q[1]]
			st.set_color(p[1])
			st.set_uv(p[2])
			st.set_uv2(p[3])
			st.add_vertex(p[0])


static func _board(st: SurfaceTool, track: RingTrack, s: float, way: float, size: float, at: Vector2) -> void:
	var c := track.flat_to_world(s, at.x)
	c.y = at.y
	var out := track.outward(s) * size * 0.5
	var up := Vector3.UP * size * 0.5
	var corners := [[c - out + up, Vector2(0, 0)], [c + out + up, Vector2(1, 0)], [c + out - up, Vector2(1, 1)], [c - out - up, Vector2(0, 1)]]
	var order := [0, 1, 2, 0, 2, 3]
	if way < 0.0:  # de quem vem no outro sentido, o lado de fora fica à esquerda
		order = [0, 2, 1, 0, 3, 2]
	for i: int in order:
		st.set_uv(corners[i][1])
		st.add_vertex(corners[i][0])


static func _add(parent: Node3D, st: SurfaceTool, code: String, node_name: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = ShaderCache.from_code(code)
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = st.commit()
	node.material_override = m
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return m


## Pontos de uma fatia, do começo da curva à borda de cima: [lugar, cor, uv, uv2].
static func _slice(track: RingTrack, s: float, shade: Callable, base: Color) -> Array:
	var out := []
	var k := track.lift_at(s)
	var high := maxf(0.4, track.limit_at(s) - track.wall_from)
	for j in COLUMNS + 1:
		var x := track.wall_from + high * j / COLUMNS
		var n := track.surface_normal(s, x)
		var p := track.to_world(s, x) + n * 0.03
		out.append([p, shade.call(p + n * 0.1, n, base), Vector2(s, x - track.wall_from), Vector2(high, k)])
	var tip: Array = out[-1]
	out.append([(tip[0] as Vector3) + track.outward(s) * LIP, (tip[1] as Color).darkened(0.3), tip[2], tip[3]])
	return out
