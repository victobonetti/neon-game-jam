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


class Fake:
	extends Updater
	var answer := ""
	var asked := 0

	func _fetch(_url: String, _to_file: String) -> PackedByteArray:
		asked += 1
		return answer.to_utf8_buffer()


## Nunca falha calado, e a pergunta de rotina não incomoda quem está em dia.
func test_it_says_what_is_going_on() -> void:
	var u := Fake.new()
	u.poll()
	assert_eq(u.state, Updater.State.FAILED)
	assert_true(u.text().contains("TENTAR DE NOVO"))
	u.poll()
	assert_eq(u.asked, 1, "não insiste a cada quadro")
	u.answer = JSON.stringify(_manifest(0))
	u.press()
	assert_eq(u.asked, 2, "o clique tenta já")
	assert_eq(u.text(), "VERSÃO EM DIA")
	u._fine_until = -INF
	u._checked -= Updater.AGAIN + 1.0
	u.answer = ""
	u.poll()
	assert_eq(u.asked, 3, "com o menu parado, pergunta de novo")
	assert_eq(u.text(), "", "sem alarde se a de rotina falhar")
	u.free()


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
