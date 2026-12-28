extends Node3D
## A esquiva vista no mundo (ADR-182, ADR-184), na moto de qualquer um: um sopro claro para trás e riscos de vento
## esticados pelo caminho, que correm para o fim dele e somem.

const STREAKS := 14
const FADE := 0.26  ## s

var referee: Node  ## joust_referee.gd
var _puffs: PuffCloud
var _was := {}  ## índice → quanto faltava da esquiva no quadro anterior
var _pool: Array[MeshInstance3D] = []
var _live: Array[Dictionary] = []  ## {node, sim, way, t}
var _next := 0
var _trail_in := 0.0


func _ready() -> void:
	_puffs = PuffCloud.new()
	_puffs.max_puffs = 160
	add_child(_puffs)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	var mesh := _streaks()
	for i in 5:
		var m := MeshInstance3D.new()
		m.mesh = mesh
		m.material_override = mat
		m.top_level = true
		m.visible = false
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		_pool.append(m)


## Lâminas finas ao longo de +z (para trás), de 0 a 1, em volta da moto.
static func _streaks() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 182
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	for i in STREAKS:
		var a := TAU * i / STREAKS + rng.randf_range(-0.2, 0.2)
		var at := Vector3(cos(a) * rng.randf_range(0.45, 0.95), 0.75 + sin(a) * rng.randf_range(0.4, 0.8), 0.0)
		var from := rng.randf_range(0.0, 0.25)
		var to := rng.randf_range(0.6, 1.0)
		var bright := rng.randf_range(0.35, 0.8)
		for wide: Vector3 in [Vector3(0.022, 0, 0), Vector3(0, 0.022, 0)]:
			var head := at + Vector3(0, 0, from)
			var tail := at + Vector3(0, 0, to)
			for v: Array in [[head - wide, bright], [head + wide, bright], [tail, 0.0]]:
				points.append(v[0])
				colors.append(Color(0.85, 0.93, 1.0, v[1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _process(delta: float) -> void:
	if referee == null:
		return
	var fighters: Array = referee.get("fighters")
	for i in fighters.size():
		var sim: BikeSim = fighters[i].get("sim")
		var now := sim.dodge if not fighters[i].get("down") else 0.0
		if now > float(_was.get(i, 0.0)) + 0.05:
			_burst(sim, i)
		_was[i] = now
		if sim.bursting and not fighters[i].get("down"):
			_trail(sim, delta)
	for one: Dictionary in _live.duplicate():
		one.t += delta
		var node: MeshInstance3D = one.node
		if one.t >= FADE:
			node.visible = false
			_live.erase(one)
			continue
		var sim: BikeSim = one.sim
		var k: float = one.t / FADE
		var length := lerpf(sim.stats.dash_distance * smoothstep(0.0, 0.3, k), 0.5, smoothstep(0.35, 1.0, k))
		var up := sim.surface_up()
		var look := Basis.looking_at(one.way, up)
		node.global_transform = Transform3D(Basis(look.x, look.y, look.z * length), sim.world_position() + up * sim.lift)


## O turbo deixa um fio de sopro atrás da moto.
func _trail(sim: BikeSim, delta: float) -> void:
	_trail_in -= delta
	if _trail_in > 0.0:
		return
	_trail_in = 0.035
	var up := sim.surface_up()
	var way := sim.hull_vector()
	_puffs.emit(sim.world_position() + up * 0.5 - way * 1.2 + way.cross(up) * randf_range(-0.25, 0.25), -way * randf_range(3.0, 8.0) + up * randf_range(0.0, 0.8),
			randf_range(0.2, 0.4), 0.2, randf_range(0.6, 1.1), Color(0.95, 0.96, 1.0, 0.4), Color(0.75, 0.8, 0.95, 0.0), 3.0, 0.3)


func _burst(sim: BikeSim, i: int) -> void:
	var up := sim.surface_up()
	var at := sim.world_position() + up * 0.35
	var way := sim.dash_way()
	var side := way.cross(up)
	for k in 14:
		var out := side * randf_range(-3.0, 3.0) - way * randf_range(4.0, 12.0) + up * randf_range(0.2, 1.4)
		_puffs.emit(at + side * randf_range(-0.4, 0.4), out, randf_range(0.25, 0.5), 0.25, randf_range(0.9, 1.6),
				Color(0.95, 0.96, 1.0, 0.45), Color(0.75, 0.8, 0.95, 0.0), 3.0, 0.3)
	var node := _pool[_next]
	_next = (_next + 1) % _pool.size()
	_live = _live.filter(func(one: Dictionary) -> bool: return one.node != node)
	_live.append({"node": node, "sim": sim, "way": (way - up * way.dot(up)).normalized(), "t": 0.0})
	node.visible = true
	ImpactFx.light_flash(self, at, Color.WHITE, 4.0, 6.0, 0.12)
	if i > 0:
		Sfx.play_at(self, &"whoosh", at, -3.0, 1.15)
