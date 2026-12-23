extends "res://tests/test_case.gd"
## ADR-103: nada da cidade atravessa a fita do Universo Torcido, em nenhum andar.

const Arena := preload("res://src/tracks/torcido_arena.gd")


func test_nothing_crosses_the_road() -> void:
	var t := TorcidoTrack.new()
	var arena := Arena.new()
	arena.build(t)
	var hits := {}
	for node: Node in arena.get_children():
		var part := node as MeshInstance3D
		if part == null or part.name.begins_with("Road") or part.name.begins_with("FlyingCar") or part.name == "Street" or part.mesh.get_surface_count() == 0:
			continue
		var shape := part.mesh.generate_triangle_mesh()
		if shape == null:
			continue
		for y: float in [0.5, 1.5, 3.0, 4.5]:  # de fora a fora, para pegar o que é pequeno
			var s := 0.0
			while s < t.length():
				var hit := shape.intersect_segment(t.to_world(s, -9.6) + t.up_at(s) * y, t.to_world(s, 9.6) + t.up_at(s) * y)
				if not hit.is_empty() and not _is_glow(part):
					hits["%s em s %d" % [part.name, int(s)]] = (hit.position as Vector3).round()
				s += 1.0
		for x: float in [-9.4, -5.0, 0.0, 5.0, 9.4]:
			for y: float in [0.6, 2.5, 4.5]:
				var s := 0.0
				while s < t.length():
					var from := t.to_world(s, x) + t.up_at(s) * y
					var to := t.to_world(s + 4.0, x) + t.up_at(s + 4.0) * y
					var hit := shape.intersect_segment(from, to)
					if not hit.is_empty() and not _is_glow(part):
						hits["%s em s %d, x %d" % [part.name, int(s), int(x)]] = (hit.position as Vector3).round()
					s += 4.0
	assert_eq(hits.size(), 0, "pista livre: %s" % [hits])
	arena.free()


## Clarões somados à imagem não são obstáculo.
func _is_glow(part: MeshInstance3D) -> bool:
	return String(part.name).contains("Halo") or String(part.name).contains("Glow")
