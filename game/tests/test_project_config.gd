extends "res://tests/test_case.gd"
## Verifica no código os critérios "Como verificar" dos ADRs de configuração.

const GAMEPLAY_ACTIONS: Array[StringName] = [&"accelerate", &"brake", &"steer_left", &"steer_right", &"dash", &"lock", &"slow_motion", &"aim_up", &"aim_down", &"aim_left", &"aim_right", &"parry", &"swap_weapon", &"change_view"]
## Ação só de gamepad: no PC ela é o clique esquerdo, tratado direto em player_input (ADR-35).
const PAD_ONLY_ACTIONS: Array[StringName] = [&"attack"]
## Teclas 1, 2, 3 escolhem a arma (ADR-54); no gamepad, Y passa para a próxima.
const KEY_ONLY_ACTIONS: Array[StringName] = [&"weapon_1", &"weapon_2", &"weapon_3", &"weapon_4", &"weapon_5", &"mute_music"]
const UI_ACTIONS: Array[StringName] = [&"pause"]
const REMOVED_ACTIONS: Array[StringName] = [
	&"brake_front", &"brake_rear", &"shift_up", &"shift_down", &"lance_attack", &"lance_parry",
]


## ADR-17, ADR-18 e ADR-29: três comandos de pilotagem (acelerar, frear, direção), a câmera
## lenta (pedida pelo responsável do projeto) e a pausa. Nada além disso.
func test_input_map_has_only_the_agreed_actions() -> void:
	for action: StringName in GAMEPLAY_ACTIONS + UI_ACTIONS + PAD_ONLY_ACTIONS + KEY_ONLY_ACTIONS:
		assert_true(InputMap.has_action(action), "ação ausente: %s" % action)
	for action: StringName in REMOVED_ACTIONS:
		assert_false(InputMap.has_action(action), "ação removida voltou: %s" % action)
	var custom: Array[StringName] = []
	for action: StringName in InputMap.get_actions():
		if not String(action).begins_with("ui_"):
			custom.append(action)
	assert_eq(custom.size(), GAMEPLAY_ACTIONS.size() + UI_ACTIONS.size() + PAD_ONLY_ACTIONS.size() + KEY_ONLY_ACTIONS.size(), "número de ações próprias")


## ADR-07 e ADR-18: toda ação de jogo tem teclado e gamepad.
func test_gameplay_actions_have_keyboard_and_gamepad() -> void:
	for action: StringName in GAMEPLAY_ACTIONS:
		var has_key := false
		var has_pad := false
		for event: InputEvent in InputMap.action_get_events(action):
			has_key = has_key or event is InputEventKey
			has_pad = has_pad or event is InputEventJoypadButton or event is InputEventJoypadMotion
		assert_true(has_key, "%s sem tecla" % action)
		assert_true(has_pad, "%s sem gamepad" % action)


## ADR-83: a interface continua desenhada em 640×360, mas o 3D usa a resolução da tela, liso.
func test_display_settings() -> void:
	assert_eq(ProjectSettings.get_setting("display/window/size/viewport_width"), 640, "largura base")
	assert_eq(ProjectSettings.get_setting("display/window/size/viewport_height"), 360, "altura base")
	assert_eq(ProjectSettings.get_setting("display/window/stretch/mode"), "canvas_items", "modo de stretch")
	assert_eq(ProjectSettings.get_setting("display/window/stretch/aspect"), "expand", "aspecto")
	assert_true(int(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d")) > 0, "MSAA ligado")
	assert_false(bool(ProjectSettings.get_setting("rendering/shading/overrides/force_vertex_shading")), "luz por pixel")


## ADR-04 e ADR-05: renderer Compatibility (web) e Jolt a 120 Hz.
func test_renderer_and_physics() -> void:
	assert_eq(ProjectSettings.get_setting("rendering/renderer/rendering_method"), "gl_compatibility", "renderer")
	assert_eq(ProjectSettings.get_setting("physics/3d/physics_engine"), "Jolt Physics", "motor de física")
	assert_eq(ProjectSettings.get_setting("physics/common/physics_ticks_per_second"), 120, "ticks de física")
