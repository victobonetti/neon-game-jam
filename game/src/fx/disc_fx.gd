class_name DiscFx
extends Node3D
## Os escudos arremessados (ADR-137): um disco de luz que gira deitado, com um risco atrás. Só existem nós
## para os que já voaram ao mesmo tempo (um por piloto).

const GLOW := Color(0.25, 0.85, 1.0)

var referee: Node
var _nodes: Array[Node3D] = []
var _time := 0.0


func _ready() -> void:
	top_level = true
	_nodes.append(_make())  # já pronto: o aquecimento desenha antes do primeiro arremesso


func _process(delta: float) -> void:
	_time += delta
	if referee == null:
		return
	var discs: Array = referee.get("discs")
	while _nodes.size() < discs.size():
		_nodes.append(_make())
	for i in _nodes.size():
		var node := _nodes[i]
		node.visible = i < discs.size()
		if not node.visible:
			continue
		var d: Dictionary = discs[i]
		var dir := (d.vel as Vector3).normalized()
		var up: Vector3 = d.up
		if absf(dir.dot(up)) > 0.95:
			continue
		node.global_transform = Transform3D(Basis.looking_at(dir, up) * Basis(Vector3.RIGHT, 0.4), d.pos)  # empinado: de trás se vê a face
		(node.get_child(0) as Node3D).rotation.y = _time * 26.0


func _make() -> Node3D:
	var node := Node3D.new()
	add_child(node)
	var spin := Node3D.new()
	node.add_child(spin)
	spin.scale = Vector3.ONE * 1.6  # tem de ser visto de longe
	var rim := LowPoly.material(GLOW, 0.0, 2.6)
	LowPoly.part(spin, LowPoly.lathe(Vector3.ZERO, Vector3.UP, PackedVector2Array([Vector2(-0.03, 0.5), Vector2(0.0, 0.56), Vector2(0.03, 0.5), Vector2(0.0, 0.44), Vector2(-0.03, 0.5)]), 6), rim)
	LowPoly.part(spin, LowPoly.lathe(Vector3.ZERO, Vector3.UP, PackedVector2Array([Vector2(-0.01, 0.0), Vector2(-0.01, 0.46), Vector2(0.03, 0.44), Vector2(0.07, 0.0)]), 6), LowPoly.material(Color(GLOW, 0.4), 0.0, 1.2))
	for k in 3:
		var a := TAU * k / 3.0
		LowPoly.part(spin, LowPoly.box(Vector3(cos(a), 0.12, sin(a)) * 0.25, Vector3(0.42, 0.03, 0.05), Basis(Vector3.UP, -a)), rim)
	var tail := StandardMaterial3D.new()
	tail.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tail.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tail.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	tail.cull_mode = BaseMaterial3D.CULL_DISABLED
	tail.vertex_color_use_as_albedo = true
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: Vector3 in [Vector3.RIGHT * 0.5, Vector3.UP * 0.1]:
		for p: Array in [[side * 1.2, 0.22], [-side * 1.2, 0.22], [Vector3.BACK * 6.0, 0.0]]:
			st.set_color(Color(GLOW, p[1]))
			st.add_vertex(p[0])
	LowPoly.part(node, st.commit(), tail)
	node.visible = false
	return node
