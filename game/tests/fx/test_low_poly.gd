extends "res://tests/test_case.gd"
## ADR-15: malhas procedurais com faces voltadas para fora (senão somem com o culling).


func _outward_ratio(mesh: ArrayMesh, center_of: Callable) -> float:
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var out := 0
	var total := 0
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i in range(0, index.size(), 3):
		var a := verts[index[i]]
		var b := verts[index[i + 1]]
		var c := verts[index[i + 2]]
		# Godot: frente = sentido horário visto pela câmera; normal da face = (c − a) × (b − a).
		var n := (c - a).cross(b - a)
		if n.length_squared() < 1e-12:
			continue
		var mid := (a + b + c) / 3.0
		total += 1
		var painted := normals[index[i]] + normals[index[i + 1]] + normals[index[i + 2]]
		if n.dot(mid - center_of.call(mid)) > 0.0 and n.dot(painted) > 0.0:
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


## ADR-83: tubo com mais de dois pontos continua passando por eles e não engorda no caminho.
func test_smooth_tube_keeps_its_size() -> void:
	var points := PackedVector3Array([Vector3(0, 0, 0), Vector3(0, 0.1, -1), Vector3(0, 0, -2)])
	var mesh := LowPoly.tube(points, PackedVector2Array([Vector2(0.2, 0.2), Vector2(0.4, 0.4), Vector2(0.1, 0.1)]), 8)
	var box := mesh.get_aabb()
	assert_almost_eq(box.size.x, 0.8, 0.03)
	assert_almost_eq(box.size.z, 2.0, 0.1)


## ADR-83: juntar peças não perde nem mexe em geometria, e poupa as que se movem.
func test_fuse_joins_same_material() -> void:
	var root := Node3D.new()
	var red := LowPoly.material(Color.RED)
	var blue := LowPoly.material(Color.BLUE)
	LowPoly.part(root, LowPoly.box(Vector3.ZERO, Vector3.ONE), red)
	var moved := LowPoly.part(root, LowPoly.box(Vector3.ZERO, Vector3.ONE), red)
	moved.position = Vector3(3, 0, 0)
	var loose := LowPoly.part(root, LowPoly.box(Vector3.ZERO, Vector3.ONE), red)
	LowPoly.part(root, LowPoly.box(Vector3.ZERO, Vector3.ONE), blue)
	LowPoly.fuse(root, [loose])
	assert_eq(root.get_child_count(), 3)
	assert_almost_eq((root.get_child(0) as MeshInstance3D).mesh.get_aabb().size.x, 4.0, 0.001)
	assert_true(is_instance_valid(loose))
	root.free()
