extends "res://tests/test_case.gd"
## ADR-68 e ADR-69: os chefes não parecem rivais comuns. Peças a mais, luz própria e mudança na fase 2.

const RivalModel := preload("res://src/characters/rival_model.gd")
const TruckModel := preload("res://src/vehicle/truck_model.gd")


func _count_meshes(n: Node) -> int:
	var c := 1 if n is MeshInstance3D else 0
	for child in n.get_children():
		c += _count_meshes(child)
	return c


## As peças de cada nó viram uma malha só (ADR-85): o que conta é a geometria.
func _triangles(n: Node) -> int:
	var c := 0
	if n is MeshInstance3D and (n as MeshInstance3D).mesh is ArrayMesh and not n.has_meta(&"ink"):
		var mesh := (n as MeshInstance3D).mesh as ArrayMesh
		for i in mesh.get_surface_count():
			c += maxi(mesh.surface_get_array_index_len(i), mesh.surface_get_array_len(i)) / 3
	for child in n.get_children():
		c += _triangles(child)
	return c


## Só as peças da moto e do chefe, sem a escultura do piloto: cada uma tem a sua conta de triângulos.
func _parts(m: Node3D) -> int:
	return _triangles(m) - _triangles((m.get("_rider_body") as RiderBody).skin)


func _model(style: StringName) -> Node3D:
	var m: Node3D = RivalModel.new()
	m.set("style", style)
	m._ready()
	return m


func test_bosses_have_their_own_parts() -> void:
	var plain := _model(&"")
	var ram := _model(&"ariete")
	var queen := _model(&"rainha")
	var base := _parts(plain)
	assert_true(_parts(ram) > base + 500, "Aríete: chifres, cabeça de aríete, placas, fornalha")
	assert_true(_parts(queen) > base, "Rainha: coroa, capa, asas")
	for look in 3:
		var clown: Node3D = RivalModel.new()
		clown.set("style", &"palhaco")
		clown.set("palette", preload("res://src/core/campaign_session.gd").CLOWNS[look])
		clown._ready()
		assert_true(_parts(clown) > base + 1500 and _parts(clown) < base + 9000, "palhaço: cara, cabelo, gola, buzina (%d)" % (_parts(clown) - base))
		clown.free()
	assert_true(ram.scale.x > 1.05, "o Aríete é maior")
	assert_true(queen.get("_crown") != null, "coroa de neon")
	assert_true(queen.get("_cape") is Cape, "capa de pano")
	assert_true(plain.get("_boss_light") == null and ram.get("_boss_light") != null, "luz só nos chefes")
	plain.free()
	ram.free()
	queen.free()


## ADR-115: o robô não cabe na moto, e a mão dele alcança o machado.
func test_antipoda_dwarfs_his_bike() -> void:
	var m: Node3D = (load("res://src/characters/robot_model.gd") as GDScript).new()
	m._ready()
	var bot: Node3D = m.get("rider_pivot")
	assert_true(_triangles(bot) > 2000, "robô inteiro de peças")
	var head: Transform3D = bot.transform * (m.get("_trunk") as Node3D).transform * (m.get("_head") as Node3D).transform
	assert_true(head.origin.y > 2.8, "cabeça a %.1f m do chão" % head.origin.y)
	var before := _triangles(m)
	var bike: Node3D = m.call("drop_bike")
	assert_true(_triangles(bike) > 1000, "a moto inteira sai de baixo dele (ADR-169)")
	assert_true(_triangles(m) <= before - _triangles(bike) and not (m.get("_front") as Node3D).get_parent() == m, "e nada dela fica")
	bike.free()
	var axe: Node3D = (load("res://src/weapons/twin_axe_model.gd") as GDScript).new()
	axe.call("set_reach", 4.4)
	axe._ready()
	assert_eq((axe.get("_edge") as Node3D).find_children("*", "MeshInstance3D", false, false).size(), 4, "duas lâminas, miolo e casca")
	assert_true((axe.get("tint") as Color).r > 0.9 and (axe.get("tint") as Color).b < 0.3, "em brasa (ADR-169)")
	axe.free()
	m.free()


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
	assert_true(_count_meshes(t) > 15, "rodas, portas, barras de luz")
	for m: String in ["show_lance", "show_gun", "show_torch", "torch_nozzle", "knock", "flash", "set_damage", "detach_rider", "gun_kick", "run_over", "set_overdrive", "wreck"]:
		assert_true(t.has_method(m), "interface do rival: %s" % m)
	t.call("aim_turret", Vector3(1, 0, 0))
	assert_almost_eq((t.get("turret") as Node3D).rotation.y, -PI / 2, 0.01, "torre gira para a direita")
	t.call("set_damage", 0.4, 0.1)
	assert_true(t.get("plow") == null and not (t.get("plates") as Array).is_empty(), "primeiro cai o limpa-trilho (ADR-167)")
	t.call("set_damage", 0.4, 0.65)
	assert_true((t.get("plates") as Array).is_empty() and t.get("turret") != null, "depois a blindagem, e o núcleo aparece")
	t.call("set_damage", 0.9, 0.8)
	assert_true(t.get("turret") == null, "por último, a torre")
	assert_true((t.call("muzzle_world") as Vector3).is_finite())
	t.free()


## ADR-71: o Sahur é um tronco com cara e usa o bastão no lugar da espada de neon.
func test_sahur_skin_and_bat() -> void:
	var plain := _model(&"")
	var sahur := _model(&"sahur")
	assert_true(_triangles(sahur) != _triangles(plain), "corpo próprio")
	assert_eq((sahur.get("_rider_body") as RiderBody).plate_count, 0, "sem placas de armadura: é madeira")
	plain.free()
	sahur.free()
	var bat: Node3D = load("res://src/weapons/bat_model.gd").new()
	bat._ready()
	for prop: String in ["length", "charge", "swinging", "scraping"]:
		assert_true(prop in bat, "mesma interface da espada: %s" % prop)
	bat.call("pose", Vector3(-0.45, 0.85, -0.4), Vector3(0, -0.5, -1))
	assert_true(_triangles(bat) > 500, "cabo, corpo, anéis")
	bat.free()
	assert_true(Sfx.NAMES.has(&"tung"), "tung tung tung")


## ADR-83: a lataria do Blindado fecha para fora (antes dava para ver por dentro dela).
func test_truck_hull_faces_point_outward() -> void:
	var t: Node3D = TruckModel.new()
	var arrays := (t.call("_hull") as ArrayMesh).surface_get_arrays(0)
	var verts := PackedVector3Array()
	for i: int in arrays[Mesh.ARRAY_INDEX] as PackedInt32Array:
		verts.append((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)[i])
	var inside := Vector3(0.0, 0.9, 0.0)
	for i in range(0, verts.size(), 3):
		var n := (verts[i + 2] - verts[i]).cross(verts[i + 1] - verts[i])
		assert_true(n.dot(verts[i] - inside) > 0.0, "face %d para fora" % (i / 3))
	t.free()


## ADR-85: as rodas giram com o caminho andado, sem passar do limite em que parecem paradas.
func test_rival_wheels_turn_with_the_road() -> void:
	var m := _model(&"")
	(Engine.get_main_loop() as SceneTree).root.add_child(m)
	var wheel: Node3D = (m.get("_wheels") as Array)[0]
	m.call("_spin_wheels", 0.01)
	m.position += Vector3(0, 0, -0.032)
	m.call("_spin_wheels", 0.01)
	assert_almost_eq(wheel.rotation.x, -0.1, 0.001, "0,032 m numa roda de 0,32 m")
	m.position += Vector3(0, 0, -5.0)
	m.call("_spin_wheels", 0.01)
	assert_true(wheel.rotation.x > -0.4, "a 500 m/s não dispara")
	m.free()


## Cada equipe tem a sua pintura.
func test_teams_have_their_own_livery() -> void:
	var seen := {}
	for palette: Dictionary in RivalModel.PALETTES:
		var m: Node3D = RivalModel.new()
		m.set("palette", palette)
		seen[(m.call("livery") as Dictionary).livery_tex] = true
		m.free()
	assert_eq(seen.size(), RivalModel.PALETTES.size())
