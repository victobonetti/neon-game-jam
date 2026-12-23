extends "res://tests/test_case.gd"
## Tela de início (ADR-96).


func test_menu_keeps_every_mode() -> void:
	var boot: Node = (load("res://src/boot/boot.tscn") as PackedScene).instantiate()
	for id: String in ["%CampaignButton", "%PvpButton", "%JoustButton", "%SandboxButton", "%CodeButton"]:
		assert_true(boot.get_node_or_null(id) is Button, id)
	assert_true(boot.get_node_or_null("%CodeEdit") is LineEdit, "código da luta")
	boot.free()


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
