extends "res://tests/test_case.gd"
## ADR-83: resolução do 3D com teto e degraus, sempre suavizada.


func test_scale_respects_the_ceiling() -> void:
	assert_almost_eq(RenderQuality.scale_for(720.0, 0, false), 1.0, 0.001, "tela pequena: resolução cheia")
	assert_almost_eq(RenderQuality.scale_for(2160.0, 0, false), 0.5, 0.001, "4K desenha 1080 linhas")
	assert_almost_eq(RenderQuality.scale_for(1440.0, 0, true), 0.5, 0.001, "celular: 720 linhas")


func test_each_step_is_lighter_and_never_jagged() -> void:
	for i in RenderQuality.STEPS.size():
		assert_true(int(RenderQuality.STEPS[i][1]) != Viewport.MSAA_DISABLED, "degrau %d suavizado" % i)
		if i > 0:
			assert_true(float(RenderQuality.STEPS[i][0]) < float(RenderQuality.STEPS[i - 1][0]), "degrau %d mais leve" % i)


func test_slow_frames_are_noticed() -> void:
	assert_false(RenderQuality.too_slow(1.5, 90), "60 quadros por segundo")
	assert_true(RenderQuality.too_slow(1.5, 45), "30 quadros por segundo")
	assert_eq(RenderQuality.next_step(0, 1.0 / 30.0), 1, "lento: um degrau")
	assert_eq(RenderQuality.next_step(0, 0.3), 2, "muito lento: dois")
	assert_eq(RenderQuality.next_step(3, 0.3), 4, "sem passar do último")


## A malha do cenário leva para o shader as normais, a medida das faces e a marca das acesas.
func test_scenery_detail_channels() -> void:
	var batch := SceneryBatch.new()
	batch.box(Vector3.ZERO, Basis.from_scale(Vector3(1.0, 2.0, 0.5)), Color.GRAY)
	batch.quad(Vector3.ZERO, Vector3.RIGHT, Vector3.ONE, Vector3.UP, Color.RED, false)
	var arrays := batch.commit(func(_p: Vector3, _n: Vector3, c: Color) -> Color: return c, 0.0, true).surface_get_arrays(0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var sizes: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	assert_eq(colors[0].a, 1.0, "face iluminada")
	assert_eq(colors[colors.size() - 1].a, 0.0, "face acesa")
	assert_true(sizes[0].x > 0.0 and sizes[sizes.size() - 1] == Vector2.ZERO, "só faces de caixa têm quinas")
	assert_eq((arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array).size(), colors.size())
