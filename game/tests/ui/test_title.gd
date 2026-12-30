extends "res://tests/test_case.gd"
## Tela de início (ADR-96).


## ADR-123: quatro modos, nesta ordem; embaixo, o histórico (ADR-134).
func test_menu_order() -> void:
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
	screen._bikes.choose(BikeCatalog.chosen)
	assert_eq(done.size(), 1)
	assert_eq(int(screen.code.level), 3)
	assert_eq(int(screen.code.seed), 8)
	SkillCatalog.choose(before)
	screen.free()


func test_logo_letters_are_valid_polygons() -> void:
	var all := TitleLogo.LETTERS.merged(TitleLogo.EXTRA)
	for letter: String in all:
		for stroke: Array in all[letter]:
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


## ADR-162: os nomes na ordem pedida, fora da lista de modos.
func test_credits_names_in_order() -> void:
	var screen := CreditsPage.new()
	var words := screen.words.lines.map(func(l: Array) -> String: return l[0])
	assert_eq(words, ["CRÉDITOS", "MARCO AD", "M CORALLI", "V BONETTI"])
	for letter: String in "".join(words).replace(" ", ""):
		assert_true(TitleLogo.LETTERS.has(letter) or TitleLogo.EXTRA.has(letter), "falta a letra %s" % letter)
	screen.free()
	var boot: Node = (load("res://src/boot/boot.tscn") as PackedScene).instantiate()
	assert_true(boot.has_node("CreditsButton"), "no rodapé do menu")
	boot.free()


func test_studio_logo_opens_the_game() -> void:
	var main := str(ProjectSettings.get_setting("application/run/main_scene"))
	assert_true(ResourceLoader.exists(main) and ResourceLoader.exists(StudioIntro.MENU), "as duas cenas existem")
	var intro: Node = (load(main) as PackedScene).instantiate()
	assert_true(intro is StudioIntro, "o jogo abre na logo")
	intro.free()
	var tap := InputEventScreenTouch.new()
	assert_false(StudioIntro.skips(tap), "soltar não pula")
	tap.pressed = true
	assert_true(StudioIntro.skips(tap), "tocar pula")
	assert_false(StudioIntro.skips(InputEventMouseMotion.new()), "mexer o mouse não pula")


## ADR-163: tela de menu não inventa cor; usa as do menu principal ou as de MenuPage.
func test_menu_screens_use_the_menu_palette() -> void:
	var loose := RegEx.create_from_string("Color\\(\\s*[0-9\"]")
	var seen := 0
	for file in DirAccess.get_files_at("res://src/ui"):
		var menu := file == "room_rules.gd" or file == "pvp_lobby.gd" or file == "skill_select.gd"
		if not file.ends_with(".gd") or not (menu or file.ends_with("_page.gd") or file.ends_with("_panel.gd")) or file == "menu_page.gd":
			continue
		seen += 1
		var found := loose.search(FileAccess.get_file_as_string("res://src/ui/" + file))
		assert_true(found == null, "%s tem cor solta: %s" % [file, "" if found == null else found.get_string()])
	assert_true(seen >= 9, "achou as telas")
