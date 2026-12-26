extends Node3D
## Desenho dos golpes do Antípoda (ADR-115, ADR-169): a onda da machadada no chão, o puxão da fornalha do peito e os
## efeitos de quem leva ou apara. Tudo numa malha só, rente ao piso torcido da fita.

const EMBER := Color(1.0, 0.36, 0.08)
const STEPS := 48

var referee: Node
var boss: Node3D
var _mesh := ImmediateMesh.new()
var _time := 0.0
var _filled := false


func _ready() -> void:
	var node := MeshInstance3D.new()
	node.mesh = _mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	node.material_override = m
	add_child(node)
	referee.connect("quake_started", _on_started)
	referee.connect("quake_hit", _on_hit)
	referee.connect("quake_parried", _on_parried)


func _process(delta: float) -> void:
	_time += delta
	var quakes: Array = referee.get("quakes")
	var pulling: bool = is_instance_valid(boss) and bool(boss.get("pulling"))
	if quakes.is_empty() and not pulling and not _filled:
		return
	_mesh.clear_surfaces()
	_filled = false
	_draw_pull()
	for q: Dictionary in quakes:
		var fade := 1.0 - 0.6 * float(q.r) / float(q.reach)
		_ring(q.s, q.x, maxf(0.0, float(q.r) - 4.0), q.r, 0.0, Color(EMBER, 0.0), Color(EMBER, 0.7 * fade))
		_ring(q.s, q.x, maxf(0.0, float(q.r) - 0.3), q.r, 1.3 * fade, Color(EMBER, 0.15), Color(1.0, 0.85, 0.6, fade))


## O puxão: três fios de brasa do peito dele até a sua moto, correndo para ele.
func _draw_pull() -> void:
	if not is_instance_valid(boss) or not bool(boss.get("pulling")):
		return
	var sim: BikeSim = boss.get("sim")
	var prey: BikeSim = boss.get("prey")
	if prey == null:
		return
	var a := sim.pose() * Vector3(0, 2.1, -0.9)
	var b := prey.pose() * Vector3(0, 0.9, 0)
	var along := (b - a).normalized()
	var x := along.cross(sim.world_up()).normalized()
	var y := x.cross(along)
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:
		var last := a
		for i in range(1, 17):
			var u := i / 16.0
			var bend := sin(u * PI) * 0.9
			var turn := TAU * (k / 3.0 + u * 1.5) + _time * 14.0
			var at := a.lerp(b, u) + (x * cos(turn) + y * sin(turn)) * bend
			var hot := 0.35 + 0.65 * pow(0.5 + 0.5 * sin(u * 40.0 + _time * 38.0), 3.0)
			for side: Vector3 in [x, y]:
				for v: Vector3 in [last - side * 0.06, last + side * 0.06, at + side * 0.06, last - side * 0.06, at + side * 0.06, at - side * 0.06]:
					_mesh.surface_set_color(Color(1.0, 0.45 + 0.4 * hot, 0.12, hot))
					_mesh.surface_add_vertex(v)
			last = at
	_mesh.surface_end()
	_filled = true


## Coroa entre os raios `a` e `b` em volta de (s, x), cortada nas bordas da pista; a de fora sobe `lift` m.
func _ring(s: float, x: float, a: float, b: float, lift: float, inside: Color, outside: Color) -> void:
	var track: RingTrack = (boss.get("sim") as BikeSim).track
	var edge := track.half_width - 0.1
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var last := []
	for i in STEPS + 1:
		var t := TAU * i / STEPS
		var row := []
		var open := absf(x + sin(t) * b) <= edge
		for r: float in [a, b]:
			var at := s + cos(t) * r
			row.append(track.to_world(at, clampf(x + sin(t) * r, -edge, edge)) + track.up_at(at) * (0.09 + (lift if r == b else 0.0)))
		if i > 0 and (open or lift <= 0.0):
			for v: Array in [[last[0], inside], [last[1], outside], [row[1], outside], [last[0], inside], [row[1], outside], [row[0], inside]]:
				_mesh.surface_set_color(v[1])
				_mesh.surface_add_vertex(v[0])
		last = row
	_mesh.surface_end()
	_filled = true


func _on_started(_owner: int, point: Vector3) -> void:
	Sfx.play_at(get_parent(), &"boom", point, 5.0, 0.8)
	Sfx.play_at(get_parent(), &"crunch", point, 2.0, 0.5)
	ImpactFx.streaks(get_parent(), point, EMBER, 70, 18.0, 0.5)
	ImpactFx.light_flash(get_parent(), point, EMBER, 9.0, 20.0, 0.3)
	var me: Object = referee.get("fighters")[0]
	var near := 1.0 - clampf((me.get("sim") as BikeSim).world_position().distance_to(point) / 70.0, 0.0, 1.0)
	if near > 0.0 and (me.get("node") as Node).has_method("feel_strike"):
		(me.get("node") as Node).call("feel_strike", 0.14 * near)
		(me.get("node") as Node).call("quake", near)


func _on_hit(_owner: int, target: int, point: Vector3) -> void:
	Sfx.play_at(get_parent(), &"crash", point, -2.0, 1.1)
	ImpactFx.streaks(get_parent(), point, EMBER, 40, 12.0, 0.4)
	if target == 0:
		(referee.get("fighters")[0].get("node") as Node).call("feel_strike", 0.2)


func _on_parried(_target: int, perfect: bool, point: Vector3) -> void:
	Sfx.play_at(get_parent(), &"zap", point, -2.0, 1.2 if perfect else 1.0)
	ImpactFx.star(get_parent(), point, ImpactFx.PARRY_CYAN, 0.9 if perfect else 0.6)
	ImpactFx.light_flash(get_parent(), point, ImpactFx.PARRY_CYAN, 5.0, 8.0, 0.2)
