extends "res://tests/test_case.gd"
## ADR-32: a legenda mostra as teclas que o InputMap usa de verdade.

const Hints := preload("res://src/ui/control_hints.gd")


func test_keyboard_labels_come_from_input_map() -> void:
	assert_eq(Hints.key_label(&"accelerate", false), "W", "acelerar")
	assert_eq(Hints.key_label(&"slow_motion", false), "E", "skill")
	assert_eq(Hints.key_label(&"aim_up", false), "I", "lança para cima")


func test_gamepad_labels() -> void:
	assert_eq(Hints.key_label(&"slow_motion", true), "A", "skill no gamepad")
	assert_eq(Hints.key_label(&"dash", false), "ESPAÇO", "esquiva")
	assert_eq(Hints.key_label(&"lock", false), "F", "travar a mira")
	assert_eq(Hints.key_label(&"accelerate", true), "L↑", "analógico esquerdo anda")


func test_every_row_has_a_label() -> void:
	for row: Array in Hints.ROWS:
		for action: StringName in row[0]:
			assert_true(InputMap.has_action(action), "%s existe" % action)
			assert_true(Hints.key_label(action, false) != "?", "%s tem tecla" % action)


func test_mouse_rows_mix_labels_and_actions() -> void:
	for row: Array in Hints.MOUSE_ROWS:
		for key: Variant in row[0]:
			if key is StringName:
				assert_true(InputMap.has_action(key), "%s existe" % key)
