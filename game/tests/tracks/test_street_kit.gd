extends "res://tests/test_case.gd"
## ADR-87: peças do Coliseu para qualquer pista. A luz pintada, as pernas fora do asfalto e o Brejo à noite.

const SerraArena := preload("res://src/tracks/serra_arena.gd")
const BrejoArena := preload("res://src/tracks/brejo_arena.gd")
const LOOK := {"pale": 0.1, "lift": 0.05, "veil": Vector3(0.2, 0.2, 0.3), "grain": 0.2, "gain": 1.0}


func test_light_reaches_only_what_is_near_and_facing() -> void:
	var kit := StreetKit.new(BrejoTrack.new(), 1)
	kit.add_light(Vector3(10, 5, 10), Color(1.0, 0.5, 0.2), 10.0)
	var below := kit.light_at(Vector3(10, 2, 10), Vector3.UP)
	assert_true(below.r > 0.05 and below.r > below.b, "luz quente embaixo da lanterna (%s)" % below)
	assert_true(kit.light_at(Vector3(10, 2, 10), Vector3.DOWN).r < below.r, "de costas recebe menos")
	assert_almost_eq(kit.light_at(Vector3(40, 2, 10), Vector3.UP).r, 0.0, 0.001, "longe não chega")


func test_empty_kit_adds_nothing() -> void:
	var host := Node3D.new()
	StreetKit.new(SerraTrack.new(), 1).commit(host, func(_p: Vector3, _n: Vector3, c: Color) -> Color: return c, LOOK)
	assert_eq(host.get_child_count(), 0, "sem peças, sem malhas")
	host.free()


## Nada da rua pode ficar no caminho das motos: nem perna de arco, nem prédio, nem gente.
func test_nothing_stands_on_the_road() -> void:
	for pair: Array in [[SerraTrack.new(), SerraArena], [BrejoTrack.new(), BrejoArena]]:
		var track: RingTrack = pair[0]
		var arena: Node3D = pair[1].new()
		arena.call("build", track)
		var blocked := 0
		for node in arena.get_children():
			if node is MeshInstance3D and String(node.name).begins_with("Street") and String(node.name).length() == 7:
				var arrays := (node as MeshInstance3D).mesh.surface_get_arrays(0)
				for v: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
					var q := track.project(v)
					if absf(q.y) < track.half_width - 0.3 and v.y > track.to_world(q.x, q.y).y + 0.3 and v.y < track.to_world(q.x, q.y).y + 3.2:
						blocked += 1
			elif node is MultiMeshInstance3D and String(node.name).begins_with("Crowd"):
				var mm := (node as MultiMeshInstance3D).multimesh
				for i in mm.instance_count:
					var o := mm.get_instance_transform(i).origin
					if absf(track.project(o).y) < track.half_width and o.y < track.bank_height + 2.0:
						blocked += 1
		assert_eq(blocked, 0, "%s: pista livre" % pair[1].resource_path.get_file())
		arena.free()


func test_brejo_is_night_and_serra_is_dusk() -> void:
	var light := {}
	for pair: Array in [["serra", SerraArena], ["brejo", BrejoArena]]:
		var host := Node3D.new()
		pair[1].call("make_environment", host)
		for c in host.get_children():
			if c is WorldEnvironment:
				var sky := (c as WorldEnvironment).environment.sky.sky_material as ShaderMaterial
				light[pair[0]] = (sky.get_shader_parameter("middle") as Color).get_luminance()
		host.free()
	assert_true(light["brejo"] < 0.12, "céu do Brejo escuro (%.2f)" % light["brejo"])
	assert_true(light["serra"] > light["brejo"] * 2.0, "a Serra ainda tem luz do dia")


func test_brejo_has_lanterns_everywhere() -> void:
	var track := BrejoTrack.new()
	var arena: Node3D = BrejoArena.new()
	arena.call("build", track)
	for node_name: String in ["Halos", "Pools", "SkyLanterns", "Signs", "Shopfronts", "CityWindows"]:
		assert_true(arena.get_node_or_null(NodePath(node_name)) != null, "noite de lanternas: %s" % node_name)
	var kit: StreetKit = arena.get("_kit")
	var dark := 0
	for i in 60:
		var at := track.to_world(track.length() * i / 60.0, 0.0) + Vector3.UP
		if kit.light_at(at, Vector3.UP).get_luminance() < 0.01:
			dark += 1
	assert_true(dark <= 12, "quase toda a volta tem luz de lanterna (%d trechos escuros)" % dark)
	arena.free()
