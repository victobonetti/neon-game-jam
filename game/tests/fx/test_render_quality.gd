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
	var last := RenderQuality.STEPS.size() - 1
	assert_eq(RenderQuality.next_step(last - 1, 0.3), last, "sem passar do último")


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


func test_fixed_levels_get_lighter() -> void:
	var before := RenderQuality.level
	var last := 2.0
	for i in range(RenderQuality.Level.HIGH, RenderQuality.Level.MINIMUM + 1):
		RenderQuality.level = i
		var use := RenderQuality.now()
		assert_true(float(use[0]) < last, "%s desenha menos pontos" % RenderQuality.LEVEL_NAMES[i])
		last = use[0]
		assert_eq(use[2], i >= RenderQuality.Level.LOW, "modo leve só em BAIXA e MÍNIMA")
		assert_eq(RenderQuality.thin(), i >= RenderQuality.Level.LOW)
	assert_true(RenderQuality.far() < 400.0)
	RenderQuality.level = RenderQuality.Level.HIGH
	assert_eq(RenderQuality.far(), 900.0)
	RenderQuality.level = before
	assert_eq(RenderQuality.LEVEL_NAMES.size(), RenderQuality.Level.size())
	for i in RenderQuality.Level.size():
		assert_true(SettingsPanel.NOTES.has(i), "o painel explica cada nível")


## Sem nada guardado, o jogo abre em BAIXA; o painel sobe (ADR-108).
func test_starts_low() -> void:
	if not FileAccess.file_exists(RenderQuality.PREF):
		assert_eq(RenderQuality.level, RenderQuality.Level.LOW)
	var code := FileAccess.get_file_as_string("res://src/fx/render_quality.gd")
	assert_true(code.contains('_pref("nivel", Level.LOW)'), "o padrão é BAIXA")


func test_minimum_hides_extras_and_brings_them_back() -> void:
	var before := RenderQuality.level
	var session := SessionStub.new()
	session.arena = Node3D.new()
	session.add_child(session.arena)
	for n in ["Crowd", "Crowd3Far", "Floor", "Halos"]:
		var part := Node3D.new()
		part.name = n
		session.arena.add_child(part)
	(session.arena.get_node("Halos") as Node3D).visible = false  # o mapa já tinha escondido
	var quality := RenderQuality.new()
	session.add_child(quality)
	RenderQuality.level = RenderQuality.Level.MINIMUM
	quality._trim_scene()
	assert_false((session.arena.get_node("Crowd") as Node3D).visible)
	assert_false((session.arena.get_node("Crowd3Far") as Node3D).visible)
	assert_true((session.arena.get_node("Floor") as Node3D).visible, "a pista fica")
	RenderQuality.level = RenderQuality.Level.HIGH
	quality._trim_scene()
	assert_true((session.arena.get_node("Crowd") as Node3D).visible, "volta")
	assert_false((session.arena.get_node("Halos") as Node3D).visible, "o que o mapa escondeu continua escondido")
	RenderQuality.level = before
	session.free()


func test_software_drawing_is_noticed() -> void:
	assert_true(RenderQuality.is_software("ANGLE (Google, Vulkan 1.3.0 (SwiftShader Device), SwiftShader driver)"))
	assert_true(RenderQuality.is_software("Microsoft Basic Render Driver"))
	assert_false(RenderQuality.is_software("ANGLE (Intel, Intel(R) UHD Graphics 620 Direct3D11)"))
	assert_false(RenderQuality.is_software(""), "o navegador não disse: sem alarme")


class SessionStub extends Node3D:
	var arena: Node3D
