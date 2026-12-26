class_name AvessoFx
extends Node3D
## O que O AVESSO risca no mundo (ADR-168): a fita de luz vermelha atrás da moto e o rasgo no asfalto por onde ele
## vai sair. Uma malha só para ele e para o falso.

const RED := Color(1.0, 0.05, 0.04)
const HOT := Color(1.0, 0.55, 0.35)
const LIFE := 0.75  ## s de rastro
const POINTS := 40
const TEAR := Vector2(1.7, 4.6)  ## m de meia largura e meio comprimento
const TEETH := 18

var bosses: Array[Node3D] = []
var _trails := {}  ## chefe → [[ponto, para cima, lado, idade]…]
var _mesh := ImmediateMesh.new()
var _time := 0.0
var _drawn := false


func _ready() -> void:
	var node := MeshInstance3D.new()
	node.mesh = _mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 4000.0
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	node.material_override = m
	add_child(node)


func follow(boss: Node3D) -> void:
	bosses.append(boss)
	_trails[boss] = []


func _process(delta: float) -> void:
	_time += delta
	_mesh.clear_surfaces()
	var tris: Array = []
	for boss in bosses.duplicate():
		if not is_instance_valid(boss) or not boss.is_inside_tree():
			bosses.erase(boss)
			_trails.erase(boss)
			continue
		_trace(boss, delta, tris)
		var mark: Dictionary = boss.get("marker")
		if not mark.is_empty():
			_tear(mark, tris)
	if tris.is_empty():
		return
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for v: Array in tris:
		_mesh.surface_set_color(v[1])
		_mesh.surface_add_vertex(v[0])
	_mesh.surface_end()


func _trace(boss: Node3D, delta: float, tris: Array) -> void:
	var list: Array = _trails[boss]
	for p: Array in list:
		p[3] += delta
	while not list.is_empty() and float(list.back()[3]) > LIFE:
		list.pop_back()
	var sim: BikeSim = boss.get("sim")
	if int(boss.get("dive")) == 0 and not bool(boss.get("eliminated")):
		var up := sim.surface_up()
		var at := sim.world_position() - sim.forward_vector() * 1.05 + up * 0.78
		if list.is_empty() or (list[0][0] as Vector3).distance_to(at) > 0.8:
			list.push_front([at, up, sim.forward_vector().cross(up), 0.0])
			if list.size() > POINTS:
				list.pop_back()
	for i in list.size() - 1:
		var a: Array = list[i]
		var b: Array = list[i + 1]
		if (a[0] as Vector3).distance_to(b[0]) > 9.0:
			continue  # entre um mergulho e outro não há risco
		var ka := 1.0 - float(a[3]) / LIFE
		var kb := 1.0 - float(b[3]) / LIFE
		for side: float in [-0.16, 0.16]:
			_strip(tris, a, b, side, 0.05, Color(HOT, ka), Color(HOT, kb))
			_strip(tris, a, b, side, 0.13, Color(RED, 0.5 * ka), Color(RED, 0.5 * kb))


func _strip(tris: Array, a: Array, b: Array, side: float, half: float, ca: Color, cb: Color) -> void:
	var pa: Vector3 = (a[0] as Vector3) + (a[2] as Vector3) * side
	var pb: Vector3 = (b[0] as Vector3) + (b[2] as Vector3) * side
	for axis in 2:  # em cruz: aparece de lado e de cima
		var wa: Vector3 = (a[1] if axis == 0 else a[2]) * half
		var wb: Vector3 = (b[1] if axis == 0 else b[2]) * half
		for v: Array in [[pa - wa, ca], [pa + wa, ca], [pb + wb, cb], [pa - wa, ca], [pb + wb, cb], [pb - wb, cb]]:
			tris.append(v)


## O asfalto abre em dentes: borda quente, um halo vermelho e o preto do outro lado.
func _tear(mark: Dictionary, tris: Array) -> void:
	var k := smoothstep(0.0, 0.7, float(mark.k))
	var up: Vector3 = mark.up
	var fwd: Vector3 = mark.forward
	var side := fwd.cross(up)
	var center: Vector3 = (mark.at as Vector3) + up * 0.09
	var pulse := 0.75 + 0.25 * sin(_time * 40.0)
	var last: Array = []
	for i in TEETH + 1:
		var a := TAU * (i % TEETH) / TEETH
		var jag := 1.0 if i % 2 == 0 else 0.62 + 0.08 * sin(_time * 23.0 + i)
		var d := side * cos(a) * TEAR.x * k * jag + fwd * sin(a) * TEAR.y * (0.35 + 0.65 * k) * jag
		var row := [center + d * 0.86, center + d, center + d * 1.5 + d.normalized() * 0.5]
		if i > 0:
			_tri(tris, center, last[0], row[0], Color(0.02, 0.0, 0.01, 0.92))
			_quad(tris, last[0], last[1], row[0], row[1], Color(HOT, pulse), Color(HOT, pulse))
			_quad(tris, last[1], last[2], row[1], row[2], Color(RED, 0.75 * pulse), Color(RED, 0.0))
			if i % 2 == 0:  # língua de luz que sobe da borda: vista de longe
				var top: Vector3 = row[1] + up * (2.0 + 12.0 * k)
				for v: Array in [[row[1] - side * 0.16, Color(HOT, 0.9)], [row[1] + side * 0.16, Color(HOT, 0.9)], [top, Color(RED, 0.0)]]:
					tris.append(v)
		last = row


func _tri(tris: Array, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	for p: Vector3 in [a, b, c]:
		tris.append([p, color])


func _quad(tris: Array, a0: Vector3, a1: Vector3, b0: Vector3, b1: Vector3, inner: Color, outer: Color) -> void:
	for v: Array in [[a0, inner], [a1, outer], [b1, outer], [a0, inner], [b1, outer], [b0, inner]]:
		tris.append(v)
