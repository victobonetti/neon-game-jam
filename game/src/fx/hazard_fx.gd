class_name HazardFx
extends Node3D
## Desenho dos perigos de `BossHazards`: o círculo que fecha no chão com o míssil descendo nele, e as minas. Uma
## malha só para os círculos.

const RED := Color(1.0, 0.16, 0.08)
const HOT := Color(1.0, 0.75, 0.4)
const STEPS := 28
const FALL := 60.0  ## m de altura em que o míssil aparece

static var _shapes := {}  ## tipo → [[malha, material]…] prontos

var track: RingTrack
var _items := {}  ## id → {kind, point, left, delay, radius, node, up}
var _mesh := ImmediateMesh.new()
var _drawn := false


func _ready() -> void:
	var node := MeshInstance3D.new()
	node.mesh = _mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 4000.0
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	node.material_override = m
	add_child(node)


func follow(hazards: BossHazards) -> void:
	hazards.placed.connect(add)
	hazards.cleared.connect(remove)


func add(id: int, kind: StringName, point: Vector3, delay: float, radius: float) -> void:
	var up := NukeState.up(track, point)
	var node: Node3D
	if kind == &"mine":
		node = _mine()
	elif kind == &"missile":
		node = _missile()
	if node != null:
		add_child(node)
		var fwd := up.cross(Vector3.RIGHT if absf(up.dot(Vector3.RIGHT)) < 0.9 else Vector3.BACK).normalized()
		node.global_transform = Transform3D(Basis(up.cross(-fwd).normalized(), up, fwd * -1.0).orthonormalized(), point)
	_items[id] = {"kind": kind, "point": point, "left": delay, "delay": delay, "radius": radius, "node": node, "up": up}
	Sfx.play_at(get_parent(), &"lock", point, -4.0, 0.8)


func remove(id: int) -> void:
	if not _items.has(id):
		return
	var node: Node3D = _items[id].node
	if node != null:
		node.queue_free()
	_items.erase(id)


func _process(delta: float) -> void:
	if _items.is_empty() and not _drawn:
		return
	_mesh.clear_surfaces()
	_drawn = not _items.is_empty()
	if not _drawn:
		return
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for id: int in _items.keys():
		var h: Dictionary = _items[id]
		h.left -= delta
		if h.left < -1.0:
			remove.call_deferred(id)  # o aviso de que sumiu se perdeu
		var k := clampf(1.0 - float(h.left) / float(h.delay), 0.0, 1.0)
		if h.kind == &"mine":
			var blink := 1.0 if fposmod(h.left, 0.5) < 0.2 else 0.25
			_ring(h, 1.9, 2.15, Color(RED, 0.75 * blink))
			continue
		var r: float = h.radius
		_ring(h, r - 0.35, r, Color(RED, 0.9))
		_ring(h, 0.0, r, Color(RED, 0.1 + 0.16 * k))
		_ring(h, r * (1.0 - k), r * (1.0 - k) + 0.4, Color(HOT, 0.9))
		if h.node != null:
			(h.node as Node3D).global_position = (h.point as Vector3) + (h.up as Vector3) * (FALL * (1.0 - k) * (1.0 - 0.35 * k))
	_mesh.surface_end()


func _ring(h: Dictionary, a: float, b: float, color: Color) -> void:
	var up: Vector3 = h.up
	var x := up.cross(Vector3.RIGHT if absf(up.dot(Vector3.RIGHT)) < 0.9 else Vector3.BACK).normalized()
	var z := up.cross(x)
	var last := []
	for i in STEPS + 1:
		var t := TAU * i / STEPS
		var d := x * cos(t) + z * sin(t)
		var row := [_stick(h, d * a), _stick(h, d * b)]
		if i > 0:
			for v: Vector3 in [last[0], last[1], row[1], last[0], row[1], row[0]]:
				_mesh.surface_set_color(color)
				_mesh.surface_add_vertex(v)
		last = row


## O círculo acompanha a inclinação da pista.
func _stick(h: Dictionary, off: Vector3) -> Vector3:
	var p: Vector3 = (h.point as Vector3) + off
	if track.twisted:
		return NukeState.ground(track, p) + (h.up as Vector3) * 0.1
	var q := track.project(p)
	if absf(q.y) <= track.half_width:
		p.y = track.to_world(q.x, q.y).y
	return p + Vector3.UP * 0.08


func _missile() -> Node3D:
	if not _shapes.has(&"missile"):
		var holder := Node3D.new()
		var steel := LowPoly.material(Color(0.7, 0.72, 0.76), 0.5)
		LowPoly.part(holder, LowPoly.lathe(Vector3.ZERO, Vector3.UP, PackedVector2Array([Vector2(-0.1, 0), Vector2(0.35, 0.13), Vector2(1.5, 0.15), Vector2(1.6, 0.1), Vector2(1.6, 0)]), 10), steel)
		LowPoly.part(holder, LowPoly.lathe(Vector3.ZERO, Vector3.UP, PackedVector2Array([Vector2(1.6, 0.1), Vector2(2.7, 0.0)]), 8), LowPoly.material(Color(1.0, 0.4, 0.12), 0.0, 6.0))
		for k in 3:
			var b := Basis(Vector3.UP, TAU * k / 3.0)
			LowPoly.part(holder, LowPoly.box(b * Vector3(0.22, 1.4, 0), Vector3(0.26, 0.34, 0.03), b), steel)
		_keep(&"missile", holder)
	return _copy(&"missile")


func _mine() -> Node3D:
	if not _shapes.has(&"mine"):
		var holder := Node3D.new()
		var dark := LowPoly.material(Color(0.12, 0.12, 0.14), 0.6)
		LowPoly.part(holder, LowPoly.lathe(Vector3.ZERO, Vector3.UP, PackedVector2Array([Vector2(0, 0.62), Vector2(0.1, 0.6), Vector2(0.22, 0.36), Vector2(0.24, 0)]), 8), dark)
		LowPoly.part(holder, LowPoly.lathe(Vector3(0, 0.22, 0), Vector3.UP, PackedVector2Array([Vector2(0, 0.2), Vector2(0.1, 0.12), Vector2(0.12, 0)]), 10), LowPoly.material(RED, 0.0, 6.0))
		_keep(&"mine", holder)
	return _copy(&"mine")


static func _keep(kind: StringName, holder: Node3D) -> void:
	LowPoly.fuse(holder)
	_shapes[kind] = holder.get_children().map(func(n: MeshInstance3D) -> Array: return [n.mesh, n.material_override, n.transform])
	holder.free()


static func _copy(kind: StringName) -> Node3D:
	var out := Node3D.new()
	for p: Array in _shapes[kind]:
		LowPoly.part(out, p[0], p[1]).transform = p[2]
	return out
