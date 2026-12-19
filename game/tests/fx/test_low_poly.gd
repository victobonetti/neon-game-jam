extends "res://tests/test_case.gd"
## ADR-15: malhas procedurais com faces voltadas para fora (senão somem com o culling).


func _outward_ratio(mesh: ArrayMesh, center_of: Callable) -> float:
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var out := 0
	var total := 0
	for i in range(0, verts.size(), 3):
		var a := verts[i]
		var b := verts[i + 1]
		var c := verts[i + 2]
		# Godot: frente = sentido horário visto pela câmera; normal da face = (c − a) × (b − a).
		var n := (c - a).cross(b - a)
		if n.length_squared() < 1e-12:
			continue
		var mid := (a + b + c) / 3.0
		total += 1
		if n.dot(mid - center_of.call(mid)) > 0.0:
			out += 1
	return float(out) / maxf(1.0, float(total))


func test_tube_faces_point_outward() -> void:
	var mesh := LowPoly.tube(PackedVector3Array([Vector3(0, 0, 0), Vector3(0, 0, -2)]),
			PackedVector2Array([Vector2(0.5, 0.3), Vector2(0.4, 0.2)]), 8)
	var ratio := _outward_ratio(mesh, func(p: Vector3) -> Vector3: return Vector3(0, 0, clampf(p.z, -2.0, 0.0)) if p.z > -2.0 and p.z < 0.0 else Vector3(0, 0, -1))
	assert_almost_eq(ratio, 1.0, 0.001, "todas as faces do tubo para fora")


func test_box_faces_point_outward() -> void:
	var mesh := LowPoly.box(Vector3(1, 2, 3), Vector3(0.4, 0.6, 0.8))
	var ratio := _outward_ratio(mesh, func(_p: Vector3) -> Vector3: return Vector3(1, 2, 3))
	assert_almost_eq(ratio, 1.0, 0.001, "todas as faces da caixa para fora")
