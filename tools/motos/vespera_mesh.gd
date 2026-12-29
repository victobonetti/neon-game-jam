extends SceneTree
## Segunda metade de `vespera.py`: guarda as peças convertidas como a malha que o jogo carrega.
## Cada superfície é uma peça de uma matéria só, com o nome "PEÇA:matéria:objeto da Véspera"; a sombra dos cantos fica em COLOR.r.


func _initialize() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	var mesh := ArrayMesh.new()
	for key: String in data:
		var g: Dictionary = data[key]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _points(g.v)
		arrays[Mesh.ARRAY_NORMAL] = _points(g.n)
		var shade := PackedColorArray()
		for a: float in g.ao:
			shade.append(Color(a, a, a))
		arrays[Mesh.ARRAY_COLOR] = shade
		var index := PackedInt32Array()
		for i in range(0, (g.i as Array).size(), 3):  # no Godot a frente é o sentido do relógio
			index.append_array([int(g.i[i]), int(g.i[i + 2]), int(g.i[i + 1])])
		arrays[Mesh.ARRAY_INDEX] = index
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_name(mesh.get_surface_count() - 1, key)
	print(mesh.get_surface_count(), " superfícies ", error_string(ResourceSaver.save(mesh, "res://src/vehicle/models/vespera.res", ResourceSaver.FLAG_COMPRESS)))
	quit()


static func _points(flat: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in range(0, flat.size(), 3):
		out.append(Vector3(flat[i], flat[i + 1], flat[i + 2]))
	return out
