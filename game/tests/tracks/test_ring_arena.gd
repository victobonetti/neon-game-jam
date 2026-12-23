extends "res://tests/test_case.gd"
## ADR-30: cenário do coliseu gerado em código, em poucas malhas, com luz pintada.

const RingArena := preload("res://src/tracks/ring_arena.gd")


func test_batch_paints_light_only_on_lit_faces() -> void:
	var batch := SceneryBatch.new()
	batch.quad(Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 1, 0), Vector3(0, 1, 0), Color(1, 1, 1), true)
	batch.quad(Vector3(0, 0, 1), Vector3(1, 0, 1), Vector3(1, 1, 1), Vector3(0, 1, 1), Color(1, 0.5, 0), false)
	var mesh := batch.commit(func(_p: Vector3, _n: Vector3, base: Color) -> Color: return base * 0.25)
	var colors: PackedColorArray = mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	assert_eq(colors.size(), 12, "dois quads = 12 vértices (cores em 8 bits)")
	assert_almost_eq(colors[0].r, 0.25, 0.01, "face acesa pela luz")
	assert_almost_eq(colors[6].g, 0.5, 0.01, "face de neon fica com a cor crua")


func test_light_is_warm_under_the_roof_and_cold_outside() -> void:
	var light := ArenaLight.new(90.0, 3.5, 25.0)
	var under := light.light_at(Vector3(93.5, 0.0, 0.0), Vector3.UP)
	var far := light.light_at(Vector3(300.0, 0.0, 0.0), Vector3.UP)
	assert_true(under.r > far.r + 0.2, "o teto laranja ilumina a pista")
	assert_true(under.r > under.b, "luz quente sob o teto")
	light.add(Vector3(300.0, 1.0, 0.0), Color(1, 0, 0), 5.0)
	assert_true(light.light_at(Vector3(300.0, 0.0, 0.0), Vector3.UP).r > far.r + 0.3, "luz pontual soma por perto")


func test_sign_atlas_fits_and_banners_have_a_pointed_tip() -> void:
	var atlas := ArenaTextures.sign_atlas()
	assert_eq(atlas.rects.size(), ArenaTextures.SIGNS.size(), "um retângulo por letreiro")
	for r: Rect2 in atlas.rects:
		assert_true(r.position.x >= 0.0 and r.end.x <= 1.0 and r.end.y <= 1.0, "letreiro dentro do atlas")
	var banner := ArenaTextures.banner_atlas().get_image()
	assert_almost_eq(banner.get_pixel(1, banner.get_height() - 1).a, 0.0, 0.01, "canto de baixo transparente (ponta em V)")
	assert_almost_eq(banner.get_pixel(banner.get_width() / 4, banner.get_height() * 40 / 96).a, 1.0, 0.01, "miolo do estandarte opaco")


func test_arena_builds_few_meshes_with_crowd() -> void:
	var arena: Node3D = RingArena.new()
	arena.build(RingTrack.new())
	var meshes := 0
	var people := 0
	for child in arena.get_children():
		if child is MeshInstance3D:
			meshes += 1
		elif child is MultiMeshInstance3D and not String(child.name).ends_with("Far"):  # o de longe é a mesma gente
			people += (child as MultiMeshInstance3D).multimesh.instance_count
	assert_true(meshes <= 20, "cenário em poucas malhas (draw calls no celular): %d" % meshes)
	assert_true(people > 2000 and people < 9000, "público cheio mas dentro do orçamento: %d" % people)
	assert_true(arena.light.count() > 100, "lâmpadas e neon registrados na luz pintada")
	arena.free()
