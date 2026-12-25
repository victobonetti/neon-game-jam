extends "res://tests/test_case.gd"
## Tela de início (ADR-96).


## ADR-123: quatro modos, nesta ordem; embaixo, o histórico (ADR-134).
func test_menu_has_the_four_modes() -> void:
	var boot: Node = (load("res://src/boot/boot.tscn") as PackedScene).instantiate()
	var names := boot.get_node("Menu").get_children().map(func(n: Node) -> String: return (n as Button).text)
	assert_eq(names, ["ONLINE", "ROGUELIKE", "TUTORIAL", "SANDBOX", "HISTÓRICO"])
	boot.free()


## O código da luta mora na escolha da skill do roguelike.
func test_fight_code_is_read_with_the_skill() -> void:
	var root := (Engine.get_main_loop() as SceneTree).root
	var before := SkillCatalog.chosen
	var done := []
	var screen := SkillSelect.open(root, func() -> void: done.append(true), true, false)
	if screen.get_child_count() == 0:
		screen._ready()
	screen._edit.text = "nada disso"
	screen._choose(SkillCatalog.TEMPO)
	assert_eq(done.size(), 0, "código errado não começa a corrida")
	screen._edit.text = "%s-0008" % CampaignRun.CODES[3]
	screen._choose(SkillCatalog.TEMPO)
	assert_eq(done.size(), 1)
	assert_eq(int(screen.code.level), 3)
	assert_eq(int(screen.code.seed), 8)
	SkillCatalog.choose(before)
	screen.free()


func test_logo_letters_are_valid_polygons() -> void:
	for letter: String in TitleLogo.LETTERS:
		for stroke: Array in TitleLogo.LETTERS[letter]:
			var points := PackedVector2Array()
			for k in range(0, stroke.size(), 2):
				points.append(Vector2(stroke[k], stroke[k + 1]))
			assert_true(not Geometry2D.triangulate_polygon(points).is_empty(), letter)


func test_panel_never_covers_the_pair() -> void:
	var frame := TitleFrame.new()
	for wide: float in [480.0, 640.0, 780.0, 860.0]:
		frame.size = Vector2(wide, 360.0)
		assert_true(frame.cut(0.0) > frame.cut(360.0), "corte inclinado")
		assert_true(frame.cut(216.0) < wide * 0.72, "sobra tela para o 3D em %d" % int(wide))
	frame.free()
