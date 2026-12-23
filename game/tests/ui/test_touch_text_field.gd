extends "res://tests/test_case.gd"
## ADR-88: o campo nativo do celular alimenta a caixa de texto do jogo.


func test_does_nothing_outside_the_browser() -> void:
	var edit := LineEdit.new()
	assert_true(TouchTextField.attach(edit) == null, "só existe no navegador com toque")
	assert_eq(edit.get_child_count(), 0)
	edit.free()


func test_typed_text_reaches_the_box_and_enter_submits() -> void:
	var edit := LineEdit.new()
	edit.max_length = 4
	var sent := []
	edit.text_submitted.connect(func(t: String) -> void: sent.append(t))
	TouchTextField.receive(edit, "text", "ABCDEF")
	assert_eq(edit.text, "ABCD", "respeita o tamanho máximo")
	assert_eq(sent.size(), 0, "digitar não envia")
	TouchTextField.receive(edit, "submit", "WXYZ")
	assert_eq(sent, ["WXYZ"], "Enter envia")
	edit.free()


func test_place_is_a_fraction_of_the_screen() -> void:
	assert_eq(TouchTextField.share(Rect2(64, 36, 320, 90), Vector2(640, 360)), Rect2(0.1, 0.1, 0.5, 0.25))
