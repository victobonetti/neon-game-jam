extends Node3D
## Desenho da virada do Antípoda (ADR-115): o alvo azul no asfalto onde ele vai cair, a onda que corre do
## ponto do pouso e os efeitos de quem leva ou apara. Tudo numa malha só, rente ao piso torcido da fita.

const BLUE := Color(0.1, 0.45, 1.0)
const BEAM := 26.0  ## m do facho sobre o alvo: é o que se vê de longe
const TRAIL_LIFE := 1.3
const STEPS := 48

var referee: Node
var boss: Node3D
var _mesh := ImmediateMesh.new()
var _time := 0.0
var _filled := false
var _trail: Array = []  ## [ponto, para cima, idade] de onde ele passou voando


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
	var mark: Dictionary = boss.get("marker") if is_instance_valid(boss) else {}
	_follow(delta)
	if quakes.is_empty() and mark.is_empty() and _trail.is_empty() and not _filled:
		return
	_mesh.clear_surfaces()
	_filled = false
	if not mark.is_empty():
		var beat := 0.65 + 0.35 * sin(_time * lerpf(10.0, 34.0, mark.k))
		_ring(mark.s, mark.x, mark.reach - 0.9, mark.reach, 0.0, Color(BLUE, 0.5 * beat), Color(0.5, 0.85, 1.0, beat))
		_ring(mark.s, mark.x, 0.0, mark.reach, 0.0, Color(BLUE, 0.2), Color(BLUE, 0.4 * beat))
		_beam(mark.s, mark.x, 0.5 + 0.5 * float(mark.k))
		var close: float = mark.reach * (1.0 - float(mark.k))  # fecha até a hora da queda
		_ring(mark.s, mark.x, close, close + 0.35, 0.0, Color(0.8, 0.95, 1.0, 0.9), Color(BLUE, 0.4))
	_draw_trail()
	for q: Dictionary in quakes:
		var fade := 1.0 - 0.6 * float(q.r) / float(q.reach)
		_ring(q.s, q.x, maxf(0.0, float(q.r) - 4.0), q.r, 0.0, Color(BLUE, 0.0), Color(BLUE, 0.7 * fade))
		_ring(q.s, q.x, maxf(0.0, float(q.r) - 0.3), q.r, 1.3 * fade, Color(BLUE, 0.15), Color(0.85, 0.96, 1.0, fade))


## Guarda por onde ele voou e deixa o rastro sumir.
func _follow(delta: float) -> void:
	for p: Array in _trail:
		p[2] += delta
	while not _trail.is_empty() and float(_trail[0][2]) > TRAIL_LIFE:
		_trail.pop_front()
	if is_instance_valid(boss):
		var sim: BikeSim = boss.get("sim")
		if sim.flip_up != Vector3.ZERO:
			_trail.append([sim.world_position() + sim.flip_up * 1.8, sim.flip_up, 0.0])


func _draw_trail() -> void:
	if _trail.size() < 2:
		return
	for turn in 2:  # duas fitas cruzadas: aparece de qualquer lado
		_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in _trail.size():
			var p: Array = _trail[i]
			var along := ((_trail[mini(i + 1, _trail.size() - 1)][0] as Vector3) - (_trail[maxi(i - 1, 0)][0] as Vector3)).normalized()
			var across := along.cross(p[1] as Vector3).normalized() if turn == 0 else p[1] as Vector3
			var k := 1.0 - float(p[2]) / TRAIL_LIFE
			for side: float in [-1.0, 1.0]:
				_mesh.surface_set_color(Color(0.3, 0.75, 1.0, k))
				_mesh.surface_add_vertex((p[0] as Vector3) + across * side * 1.5 * k)
		_mesh.surface_end()
	_filled = true


## Facho em pé sobre o alvo, em duas folhas cruzadas.
func _beam(s: float, x: float, power: float) -> void:
	var track: RingTrack = (boss.get("sim") as BikeSim).track
	var foot := track.to_world(s, x)
	var up := track.up_at(s) * BEAM
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for axis: Vector3 in [track.outward(s), track.tangent(s)]:
		for side: float in [-1.0, 1.0]:
			var out := axis * side * 2.4
			for v: Array in [[foot, 1.0], [foot + out, 0.1], [foot + out + up, 0.0], [foot, 1.0], [foot + out + up, 0.0], [foot + up, 0.0]]:
				_mesh.surface_set_color(Color(0.45, 0.85, 1.0, float(v[1]) * power))
				_mesh.surface_add_vertex(v[0])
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
	ImpactFx.streaks(get_parent(), point, BLUE, 70, 18.0, 0.5)
	ImpactFx.light_flash(get_parent(), point, BLUE, 9.0, 20.0, 0.3)
	var me: Object = referee.get("fighters")[0]
	var near := 1.0 - clampf((me.get("sim") as BikeSim).world_position().distance_to(point) / 70.0, 0.0, 1.0)
	if near > 0.0 and (me.get("node") as Node).has_method("feel_strike"):
		(me.get("node") as Node).call("feel_strike", 0.14 * near)
		(me.get("node") as Node).call("quake", near)


func _on_hit(_owner: int, target: int, point: Vector3) -> void:
	Sfx.play_at(get_parent(), &"crash", point, -2.0, 1.1)
	ImpactFx.streaks(get_parent(), point, BLUE, 40, 12.0, 0.4)
	if target == 0:
		(referee.get("fighters")[0].get("node") as Node).call("feel_strike", 0.2)


func _on_parried(_target: int, perfect: bool, point: Vector3) -> void:
	Sfx.play_at(get_parent(), &"zap", point, -2.0, 1.2 if perfect else 1.0)
	ImpactFx.star(get_parent(), point, ImpactFx.PARRY_CYAN, 0.9 if perfect else 0.6)
	ImpactFx.light_flash(get_parent(), point, ImpactFx.PARRY_CYAN, 5.0, 8.0, 0.2)
