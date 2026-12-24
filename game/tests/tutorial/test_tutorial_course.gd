extends "res://tests/test_case.gd"
## ADR-114: a lição só fecha com o gesto feito; na prova, quem precisou da resposta repete a pergunta.

const Session := "res://src/core/tutorial_session.gd"

var _saved := []


func _course(from: int = 0) -> TutorialCourse:
	_saved = [TutorialCourse.saved_step(), TutorialCourse.is_done()]
	return TutorialCourse.new(from)


func _restore() -> void:
	TutorialCourse.save(_saved[0], _saved[1])


func _do(c: TutorialCourse) -> void:
	for i in int(c.step().goal):
		c.report(c.step().on)
	c.tick(TutorialCourse.CHEER + 0.1)


func test_only_the_asked_action_counts() -> void:
	var c := _course(2)
	assert_eq(c.step().id, &"virar")
	assert_false(c.report(&"fast"), "acelerar não conta na lição de curva")
	for i in 3:
		assert_true(c.report(&"gate"))
	c.tick(10.0)
	assert_eq(c.step().id, &"virar", "faltando um portão, não passa")
	c.report(&"gate")
	assert_true(c.cheer > 0.0)
	assert_false(c.report(&"gate"), "comemorando, nada conta")
	c.tick(TutorialCourse.CHEER + 0.1)
	assert_eq(c.step().id, &"drift")
	_restore()


func test_exam_hides_the_key_and_repeats_what_was_told() -> void:
	var c := _course(TutorialCourse.LESSONS.size())
	var total := c.steps.size()
	assert_true(c.is_exam() and not c.told)
	c.tick(float(c.step().time) + 0.1)
	assert_true(c.told, "acabou o tempo: mostra a resposta")
	_do(c)
	assert_eq(c.steps.size(), total + 1, "a pergunta volta")
	assert_eq(c.steps[-2].id, &"p_drift", "no fim da prova, antes do duelo")
	_do(c)
	assert_eq(c.steps.size(), total + 1, "a que acertou de primeira não volta")
	_restore()


func test_the_whole_course_ends_and_is_remembered() -> void:
	var c := _course()
	TutorialCourse.save(0, false)
	var guard := 0
	while not c.over and guard < 60:
		_do(c)
		guard += 1
	assert_eq(guard, c.steps.size())
	assert_true(TutorialCourse.is_done(), "fica guardado no aparelho")
	assert_eq(TutorialCourse.saved_step(), 0, "refazer começa do começo")
	_restore()


func test_skip_goes_both_ways() -> void:
	var c := _course(1)
	c.skip(-1)
	assert_eq(c.index, 0)
	c.skip(-1)
	assert_eq(c.index, 0, "não passa do começo")
	c.skip()
	assert_eq(c.index, 1)
	_restore()


## Todo comando citado existe, em cada aparelho; e toda meta é observada pela sessão.
func test_texts_and_goals_are_wired() -> void:
	var source := FileAccess.get_file_as_string(Session)
	var c := _course()
	for s in c.steps:
		assert_true(source.contains("report(&\"%s\"" % s.on), "a sessão observa %s" % s.on)
		assert_true(s.has("do") and s.has("touch") and not s.arms.is_empty(), "%s completo" % s.id)
		for device in [TutorialPanel.Device.KEYBOARD, TutorialPanel.Device.GAMEPAD]:
			var line := TutorialPanel.spell(s.get("pad", s.do) if device == TutorialPanel.Device.GAMEPAD else s.do, device)
			assert_false(line.contains("?") or line.contains("{"), "%s: %s" % [s.id, line])
	_restore()


func test_arena_is_light() -> void:
	var arena: Node3D = load(MatchLoader.ARENAS[&"treino"]).new()
	arena.call("build", RingTrack.new())
	assert_true(arena.get_child_count() <= 5, "o mundo simples tem poucos desenhos (%d)" % arena.get_child_count())
	arena.free()
