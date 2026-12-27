class_name ClimbWall
extends RefCounted
## A cara das paredes de subir (ADR-172, ADR-173), igual em todo mapa para ser reconhecida de longe:
## painel escuro com costelas de luz e borda rosa no alto. Sem setas nem placas (ADR-180). O painel clareia
## até a altura que a sua velocidade segura.
## A forma sai da pista: onde se vê é onde a roda anda.

const STEP := 2.0  ## m entre fatias
const COLUMNS := 12
const LIP := 0.35  ## m da borda de cima, para fora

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

static var _panel: ShaderMaterial


## Acende o painel até a altura que `sim` segura agora.
static func show_reach(sim: BikeSim) -> void:
	if _panel == null:
		return
	var a := BikeSim.hold_angle(sim.speed)
	var foot := sim.track.wall_angle(0.0, sim.track.wall_from)
	_panel.set_shader_parameter("reach", 99.0 if a >= PI * 0.5 - 0.01 else maxf(0.0, a - foot) * sim.track.wall_radius)


## `shade(ponto, normal, cor) -> Color` é a luz pintada do mapa.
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
				_strip(st, last, row)
			last = row
	_panel = _add(parent, st, PANEL, "ClimbWall")
	_panel.set_shader_parameter("detail_tex", SceneLook.detail())


static func _strip(st: SurfaceTool, last: Array, row: Array) -> void:
	for j in row.size() - 1:
		for q: Array in [[last, j], [row, j], [row, j + 1], [last, j], [row, j + 1], [last, j + 1]]:
			var p: Array = q[0][q[1]]
			st.set_color(p[1])
			st.set_uv(p[2])
			st.set_uv2(p[3])
			st.add_vertex(p[0])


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
