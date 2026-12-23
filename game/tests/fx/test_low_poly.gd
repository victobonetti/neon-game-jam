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


## ADR-85: juntar peças assa todas as pinturas numa malha só, guarda a cor de cada uma, desenha o
## contorno à parte e poupa as que se movem.
func test_fuse_bakes_every_paint_into_one_mesh() -> void:
	var root := Node3D.new()
	var red := LowPoly.material(Color.RED)
	LowPoly.part(root, LowPoly.box(Vector3.ZERO, Vector3.ONE), red)
	var moved := LowPoly.part(root, LowPoly.box(Vector3.ZERO, Vector3.ONE), red)
	moved.position = Vector3(3, 0, 0)
	var loose := LowPoly.part(root, LowPoly.box(Vector3.ZERO, Vector3.ONE), red)
	var hot := LowPoly.part(root, LowPoly.box(Vector3.ZERO, Vector3.ONE), LowPoly.hot(Color.GRAY))
	LowPoly.part(root, LowPoly.box(Vector3.ZERO, Vector3.ONE), LowPoly.material(Color.BLUE, 0.9))
	var body := LowPoly.fuse(root, [loose], Color.BLACK)
	assert_eq(root.get_child_count(), 4, "solta, brasa, corpo e contorno")
	assert_true(is_instance_valid(loose) and is_instance_valid(hot))
	assert_almost_eq(body.mesh.get_aabb().size.x, 4.0, 0.001)
	assert_true(root.get_child(3).has_meta(&"ink"))
	var colors: PackedColorArray = body.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	assert_true(colors[0].r > 0.9 and colors[0].b < 0.1, "a primeira peça continua vermelha")
	assert_true(colors[-1].b > 0.9 and colors[-1].r < 0.1, "e a última, azul")
	root.free()


## Parafusos e furos vão para uma malha que some de longe.
func test_fuse_hides_small_parts_far_away() -> void:
	var root := Node3D.new()
	var mat := LowPoly.material(Color.RED)
	LowPoly.part(root, LowPoly.box(Vector3.ZERO, Vector3.ONE), mat)
	for i in LowPoly.DETAIL_MIN:
		LowPoly.part(root, LowPoly.bolt(Vector3(i * 0.1, 0.5, 0), Vector3.UP), mat)
	var body := LowPoly.fuse(root)
	assert_eq(root.get_child_count(), 2)
	assert_eq(body.visibility_range_end, 0.0)
	assert_eq((root.get_child(1) as MeshInstance3D).visibility_range_end, LowPoly.DETAIL_RANGE)
	root.free()


## ADR-85: nas peças novas, o lado que o motor desenha é o mesmo para onde a normal aponta (chapas
## viradas do avesso apareciam como um buraco preto por causa do contorno).
func test_new_parts_face_their_normals() -> void:
	var notch := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 0.4), Vector2(0.5, 0.2), Vector2(0, 1)])
	var other := notch.duplicate()
	other.reverse()
	var lance: GDScript = load("res://src/joust/lance_model.gd")
	var sword: GDScript = load("res://src/weapons/sword_model.gd")
	var meshes := {
		"chapa": LowPoly.plate(notch, 0.1, 0.01),
		"chapa ao contrário": LowPoly.plate(other, 0.1, 0.01),
		"chapa de lado": LowPoly.plate(notch, 0.1, 0.01, Transform3D(LowPoly.SIDE, Vector3.ONE)),
		"torneada": LowPoly.lathe(Vector3.ZERO, Vector3(1, 2, 0), PackedVector2Array([Vector2(0, 0), Vector2(0, 1), Vector2(1, 0.5), Vector2(1, 0)])),
		"parafuso": LowPoly.bolt(Vector3.ZERO, Vector3.LEFT),
		"mola": LowPoly.coil(Vector3.ZERO, Vector3.UP, 0.1, 0.01, 3.0),
		"haste canelada": lance.call("_fluted", 0.0, -1.0, 0.05, 0.04, 0.0),
		"fita": sword.call("_ribbon", PackedVector3Array([Vector3(1, 0, 0), Vector3(0.8, 0.6, -0.2), Vector3(0.2, 0.9, -0.4)]), PackedVector2Array([Vector2.ONE * 0.1, Vector2.ONE * 0.1, Vector2.ONE * 0.1])),
	}
	for name: String in meshes:
		var arrays := (meshes[name] as ArrayMesh).surface_get_arrays(0)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var wrong := 0
		for i in range(0, index.size(), 3):
			var face := (v[index[i + 2]] - v[index[i]]).cross(v[index[i + 1]] - v[index[i]])
			if face.dot(n[index[i]] + n[index[i + 1]] + n[index[i + 2]]) < -1e-9:
				wrong += 1
		assert_eq(wrong, 0, name)
