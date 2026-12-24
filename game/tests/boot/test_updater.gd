extends "res://tests/test_case.gd"
## ADR-126: o executável que se atualiza. A troca de ponta a ponta, no Windows, é testada no CI.

const DIR := "user://test_update"


func _manifest(build: int) -> Dictionary:
	return {"build": build, "version": "0.2.0", "windows": {"file": "JustaDeNeon.zip", "sha256": "a".repeat(64)}}


func test_only_a_newer_build_counts() -> void:
	assert_eq(Updater.newer(_manifest(8), 7, "windows").build, 8)
	assert_true(Updater.newer(_manifest(7), 7, "windows").is_empty(), "a mesma")
	assert_true(Updater.newer(_manifest(6), 7, "windows").is_empty(), "nunca volta para trás")
	assert_true(Updater.newer(_manifest(8), 7, "linux").is_empty(), "não publicada para esta plataforma")


func test_bad_answers_are_ignored() -> void:
	for bad: Variant in [null, [], "oi", {}, {"build": 9, "windows": 3}]:
		assert_true(Updater.newer(bad, 7, "windows").is_empty())
	var m := _manifest(9)
	m.windows.file = "../outro.zip"
	assert_true(Updater.newer(m, 7, "windows").is_empty(), "só arquivos da própria pasta do site")
	m = _manifest(9)
	m.windows.sha256 = ""
	assert_true(Updater.newer(m, 7, "windows").is_empty(), "sem hash não há como conferir")


func test_editor_and_hand_made_builds_stay_put() -> void:
	assert_eq(Updater.build(), 0)
	assert_false(Updater.can_update())


func test_swap_keeps_the_old_one_aside() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	_put("jogo", "velho")
	_put("novo", "novo")
	assert_true(Updater.swap(DIR + "/novo", DIR + "/jogo"))
	assert_eq(FileAccess.get_file_as_string(DIR + "/jogo"), "novo")
	assert_eq(FileAccess.get_file_as_string(DIR + "/jogo.old"), "velho")
	assert_false(Updater.swap(DIR + "/nao_existe", DIR + "/jogo"), "sem arquivo novo")
	assert_eq(FileAccess.get_file_as_string(DIR + "/jogo"), "novo", "e o jogo continua inteiro")
	for f in ["jogo", "jogo.old", "novo"]:
		DirAccess.remove_absolute(DIR + "/" + f)
	DirAccess.remove_absolute(DIR)


func _put(file: String, text: String) -> void:
	var f := FileAccess.open(DIR + "/" + file, FileAccess.WRITE)
	f.store_string(text)
	f.close()
