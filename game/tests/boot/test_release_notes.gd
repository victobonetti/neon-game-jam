extends "res://tests/test_case.gd"
## ADR-157: as notas de cada versão e quem as vê.

const PATH := "user://test_notes.cfg"


func _clean() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


func test_newest_first_and_never_empty() -> void:
	for i in ReleaseNotes.ALL.size():
		var note := ReleaseNotes.ALL[i]
		assert_true(note.title != "" and not note.lines.is_empty(), note.v)
		if i > 0:
			assert_true(str(ReleaseNotes.ALL[i - 1].v).naturalnocasecmp_to(note.v) > 0, "a mais nova no topo")


func test_shown_once_after_an_update_and_not_to_newcomers() -> void:
	_clean()
	assert_true(ReleaseNotes.take_unseen(PATH).is_empty(), "primeira vez no jogo")
	assert_true(ReleaseNotes.take_unseen(PATH).is_empty())
	var config := ConfigFile.new()
	config.set_value("notes", "seen", ReleaseNotes.ALL[1].v)
	config.save(PATH)
	assert_eq(ReleaseNotes.take_unseen(PATH).map(func(n: Dictionary) -> String: return n.v), [ReleaseNotes.ALL[0].v], "só as novas")
	assert_true(ReleaseNotes.take_unseen(PATH).is_empty(), "uma vez só")
	config = ConfigFile.new()
	config.set_value("skill", "chosen", "tempo")
	config.save(PATH)
	assert_true(ReleaseNotes.take_unseen(PATH).size() >= 1, "quem já jogava antes das notas")
	config.load(PATH)
	assert_eq(config.get_value("skill", "chosen"), "tempo", "não mexe no resto")
	_clean()


func test_page_lists_them() -> void:
	var page := NotesPage.open((Engine.get_main_loop() as SceneTree).root, ReleaseNotes.ALL)
	if page.get_child_count() == 0:
		page._ready()
	assert_true(page.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text.contains(ReleaseNotes.ALL[0].title)))
	page.free()
