extends "res://tests/test_case.gd"
## ADR-68 e ADR-69: os chefes não parecem rivais comuns. Peças a mais, luz própria e mudança na fase 2.

const RivalModel := preload("res://src/characters/rival_model.gd")
const TruckModel := preload("res://src/vehicle/truck_model.gd")


func _count_meshes(n: Node) -> int:
	var c := 1 if n is MeshInstance3D else 0
	for child in n.get_children():
		c += _count_meshes(child)
	return c


func _model(style: StringName) -> Node3D:
	var m: Node3D = RivalModel.new()
	m.set("style", style)
	m._ready()
	return m


func test_bosses_have_their_own_parts() -> void:
	var plain := _model(&"")
	var ram := _model(&"ariete")
	var queen := _model(&"rainha")
	var base := _count_meshes(plain)
	assert_true(_count_meshes(ram) > base + 8, "Aríete: chifres, cabeça de aríete, placas, fornalha")
	assert_true(_count_meshes(queen) > base + 8, "Rainha: coroa, capa, asas")
	assert_true(ram.scale.x > 1.05, "o Aríete é maior")
	assert_true(queen.get("_crown") != null, "coroa de neon")
	assert_eq((queen.get("_cape") as Array).size(), 6, "capa em tiras")
	assert_true(plain.get("_boss_light") == null and ram.get("_boss_light") != null, "luz só nos chefes")
	plain.free()
	ram.free()
	queen.free()


func test_phase_two_changes_the_look() -> void:
	var queen := _model(&"rainha")
	var mat: StandardMaterial3D = queen.get("_crown_mat")
	queen.call("set_phase", 2)
	assert_true(mat.albedo_color.r > 0.9 and mat.albedo_color.b < 0.3, "coroa vermelha na fúria")
	queen.free()
	var ram := _model(&"ariete")
	assert_eq((ram.get("_boss_plates") as Array).size(), 6, "seis placas nos flancos")
	ram.free()


func test_truck_model_has_turret_spikes_and_rider_api() -> void:
	var t: Node3D = TruckModel.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(t)
	if t.get("turret") == null:
		t._ready()  # no runner a árvore ainda não roda o _ready
	assert_true(t.get("turret") != null, "torre da metralhadora")
	assert_true(_count_meshes(t) > 15, "espinhos, rodas, barras de luz")
	for m: String in ["show_lance", "show_gun", "show_torch", "torch_nozzle", "knock", "flash", "set_damage", "detach_rider", "gun_kick", "run_over", "set_overdrive", "wreck"]:
		assert_true(t.has_method(m), "interface do rival: %s" % m)
	t.call("aim_turret", Vector3(1, 0, 0))
	assert_almost_eq((t.get("turret") as Node3D).rotation.y, -PI / 2, 0.01, "torre gira para a direita")
	t.call("set_damage", 0.8, 0.8)
	t.free()


## ADR-71: o Sahur é um tronco com cara e usa o bastão no lugar da espada de neon.
func test_sahur_skin_and_bat() -> void:
	var plain := _model(&"")
	var sahur := _model(&"sahur")
	assert_true(_count_meshes(sahur) != _count_meshes(plain), "corpo próprio")
	assert_true((sahur.get("_plates") as Array).is_empty(), "sem placas de armadura: é madeira")
	plain.free()
	sahur.free()
	var bat: Node3D = load("res://src/weapons/bat_model.gd").new()
	bat._ready()
	for prop: String in ["length", "charge", "swinging", "scraping"]:
		assert_true(prop in bat, "mesma interface da espada: %s" % prop)
	bat.call("pose", Vector3(-0.45, 0.85, -0.4), Vector3(0, -0.5, -1))
	assert_true(_count_meshes(bat) >= 5, "cabo, corpo, anéis")
	bat.free()
	assert_true(Sfx.NAMES.has(&"tung"), "tung tung tung")


## ADR-83: a lataria do Blindado fecha para fora (antes dava para ver por dentro dela).
func test_truck_hull_faces_point_outward() -> void:
	var t: Node3D = TruckModel.new()
	var verts: PackedVector3Array = (t.call("_hull") as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var inside := Vector3(0.0, 0.9, 0.0)
	for i in range(0, verts.size(), 3):
		var n := (verts[i + 2] - verts[i]).cross(verts[i + 1] - verts[i])
		assert_true(n.dot(verts[i] - inside) > 0.0, "face %d para fora" % (i / 3))
	t.free()
