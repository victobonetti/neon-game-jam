extends "res://tests/test_case.gd"
## ADR-133: teclas à escolha do jogador.


## Arquivo próprio: os testes rodam em paralelo e não mexem nas teclas de verdade.
func _use(name: String) -> void:
	KeyBindings.path = "user://teste_teclas_%s.cfg" % name
	KeyBindings.reset()


func _done() -> void:
	DirAccess.remove_absolute(KeyBindings.path)
	KeyBindings.path = "user://settings.cfg"
	KeyBindings.load_saved()


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	return e


## As de fábrica daqui são as mesmas do project.godot.
func test_factory_keys_match_the_input_map() -> void:
	InputMap.load_from_project_settings()
	for a: Array in KeyBindings.ACTIONS:
		assert_true(InputMap.has_action(a[0]), str(a[0]))
		for code: int in a[2]:
			if code > 0:
				assert_true(InputMap.event_is_action(_key(code as Key), a[0]), "%s em %s" % [KeyBindings.code_name(code), a[0]])


func test_new_key_works_is_saved_and_never_doubles() -> void:
	_use("troca")
	KeyBindings.assign(&"accelerate", 0, KEY_I)
	assert_true(InputMap.event_is_action(_key(KEY_I), &"accelerate"))
	assert_false(InputMap.event_is_action(_key(KEY_W), &"accelerate"), "a antiga sai")
	assert_eq(KeyBindings.assign(&"brake", 0, KEY_F), &"parry", "avisa de quem era")
	assert_eq(KeyBindings.codes(&"parry"), [-MOUSE_BUTTON_RIGHT, KEY_S], "e as duas trocam")
	assert_false(InputMap.event_is_action(_key(KEY_F), &"parry"))
	KeyBindings.assign(&"slow_motion", 1, -MOUSE_BUTTON_XBUTTON1)
	KeyBindings.load_saved()
	assert_eq(KeyBindings.codes(&"accelerate"), [KEY_I, 0], "guardado")
	assert_eq(KeyBindings.labels(&"slow_motion"), ["ESPAÇO", "MOUSE 4"] as Array[String])
	var pad := InputMap.action_get_events(&"accelerate").filter(func(e: InputEvent) -> bool: return e is InputEventJoypadMotion)
	assert_eq(pad.size(), 1, "o controle continua valendo")
	KeyBindings.reset()
	assert_eq(KeyBindings.codes(&"accelerate"), [KEY_W, 0], "padrão de volta")
	_done()


func test_panel_takes_a_key_and_refuses_the_browsers() -> void:
	_use("painel")
	var panel := ControlsPanel.open((Engine.get_main_loop() as SceneTree).root)
	if panel.get_child_count() == 0:
		panel._ready()
	panel._ask(&"parry", 1)
	panel.take(_key(KEY_F5))
	assert_eq(KeyBindings.codes(&"parry")[1], KEY_F, "F5 é do sistema")
	panel.take(_key(KEY_G))
	assert_eq(KeyBindings.codes(&"parry")[1], KEY_G)
	panel._ask(&"parry", 1)
	panel.take(_key(KEY_ESCAPE))
	assert_eq(KeyBindings.codes(&"parry")[1], KEY_G, "Esc desiste")
	panel._ask(&"parry", 1)
	panel.take(_key(KEY_DELETE))
	assert_eq(KeyBindings.codes(&"parry")[1], 0, "Delete esvazia")
	assert_true(KeyBindings.refusal(KEY_CTRL, true) != "" and KeyBindings.refusal(KEY_CTRL, false) == "", "Ctrl + W fecharia a aba")
	panel.free()
	_done()


## Pular lição no N não pode atrapalhar quem pôs um comando no N.
func test_tutorial_shortcut_gives_way() -> void:
	_use("tutorial")
	assert_eq(KeyBindings.first_free([KEY_N, KEY_HOME]), KEY_N)
	KeyBindings.assign(&"parry", 1, KEY_N)
	assert_eq(KeyBindings.first_free([KEY_N, KEY_HOME]), KEY_HOME)
	_done()
