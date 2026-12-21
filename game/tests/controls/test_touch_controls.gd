extends "res://tests/test_case.gd"
## ADR-28/ADR-56: controles na tela. Polegar esquerdo pilota; polegar direito luta.

const TouchControls := preload("res://src/controls/touch_controls.gd")
const PlayerInput := preload("res://src/controls/player_input.gd")
const VIEW := Vector2(640, 360)


func test_drag_steers_with_dead_zone_and_full_lock() -> void:
	assert_eq(TouchControls.steer_from_drag(0.0), 0.0)
	assert_eq(TouchControls.steer_from_drag(TouchControls.STEER_DEAD - 1.0), 0.0, "zona morta")
	assert_almost_eq(TouchControls.steer_from_drag(TouchControls.STEER_RANGE), 1.0, 0.001, "direita toda")
	assert_almost_eq(TouchControls.steer_from_drag(-TouchControls.STEER_RANGE * 2.0), -1.0, 0.001, "esquerda, limitada")
	var half := TouchControls.steer_from_drag(TouchControls.STEER_RANGE * 0.5)
	assert_true(half > 0.0 and half < 0.5, "fino no meio do curso (%.2f)" % half)


func test_touches_drive_the_controls() -> void:
	var touch: Control = TouchControls.new()
	_touch(touch, 0, Vector2(150, 280), true)
	_drag(touch, 0, Vector2(150 + TouchControls.STEER_RANGE, 280))
	assert_almost_eq(float(touch.get("steer")), 1.0, 0.001, "polegar esquerdo vira")
	_touch(touch, 0, Vector2(150, 280), false)
	assert_eq(float(touch.get("steer")), 0.0, "soltar endireita")
	_touch(touch, 2, Vector2(150, 40), true)
	_drag(touch, 2, Vector2(250, 40))
	assert_eq(float(touch.get("steer")), 0.0, "terço de cima é da interface")
	touch.free()


## ADR-56: freio pequeno no canto, câmera lenta acima, botões de arma acima dela; tudo à direita.
func test_right_column_layout() -> void:
	var brake := TouchControls.brake_center(VIEW)
	var slow := TouchControls.slow_center(VIEW)
	assert_true(brake.x > VIEW.x * 0.85 and brake.y > VIEW.y * 0.8, "freio no canto de baixo à direita")
	assert_true(brake.distance_to(slow) > TouchControls.BRAKE_RADIUS + TouchControls.SLOW_RADIUS, "não se sobrepõem")
	var last := TouchControls.weapon_rect(2, 3, VIEW)
	assert_true(last.end.y < slow.y - TouchControls.SLOW_RADIUS, "armas acima da câmera lenta")
	assert_true(TouchControls.weapon_rect(0, 4, VIEW).position.y > VIEW.y * TouchControls.ZONE_TOP, "quatro botões (ADR-61) fora do terço de cima")
	assert_true(TouchControls.weapon_rect(0, 5, VIEW).position.y > VIEW.y * TouchControls.ZONE_TOP, "cinco botões (ADR-63) fora do terço de cima")
	assert_eq(TouchControls.weapon_at(TouchControls.weapon_rect(1, 3, VIEW).get_center(), 3, VIEW), 1)
	assert_eq(TouchControls.weapon_at(Vector2(VIEW.x * 0.6, VIEW.y * 0.6), 3, VIEW), -1)


## ADR-56: a moto acelera sozinha; o freio corta.
func test_auto_gas_and_small_brake() -> void:
	var touch: Control = TouchControls.new()
	touch.call("_update")
	assert_eq(float(touch.get("gas")), 1.0, "acelera sozinha")
	_touch(touch, 0, TouchControls.brake_center(VIEW), true)
	assert_eq([float(touch.get("gas")), float(touch.get("brake"))], [0.0, 1.0], "freando, sem gás")
	_touch(touch, 0, TouchControls.brake_center(VIEW), false)
	assert_eq(float(touch.get("gas")), 1.0)
	touch.free()


## ADR-56: polegar direito — toque estoca/atira, segurar baixa a lança, deslizar para cima apara.
func test_right_thumb_gestures() -> void:
	var touch: Control = TouchControls.new()
	var at := Vector2(VIEW.x * 0.7, VIEW.y * 0.6)
	touch.set("clock", 10.0)
	_touch(touch, 3, at, true)
	touch.set("clock", 10.1)
	assert_false(bool(touch.call("attack_held")), "ainda não é segurar")
	_touch(touch, 3, at, false)
	assert_true(bool(touch.call("take_tap")), "toque rápido = estocada/tiro")
	assert_false(bool(touch.call("take_tap")), "lido uma vez só")
	_touch(touch, 3, at, true)
	touch.set("clock", 10.5)
	assert_true(bool(touch.call("attack_held")), "segurar = lança baixada")
	_touch(touch, 3, at, false)
	assert_false(bool(touch.call("take_tap")), "soltar depois de segurar não estoca")
	assert_false(bool(touch.call("attack_held")))
	_touch(touch, 4, at, true)
	touch.set("clock", 10.6)
	_drag(touch, 4, at + Vector2(4, -TouchControls.SWIPE_UP - 6))
	assert_true(bool(touch.call("shield_held")), "deslizar para cima = aparar")
	assert_false(bool(touch.call("attack_held")), "o deslize não baixa a lança")
	_touch(touch, 4, at + Vector2(4, -40), false)
	assert_false(bool(touch.call("take_tap")), "nem estoca")
	touch.set("clock", 10.6 + TouchControls.PARRY_TIME + 0.05)
	assert_false(bool(touch.call("shield_held")), "a aparada dura um instante")
	touch.free()


## ADR-56: os botões de arma escolhem a arma; não contam como gesto.
func test_weapon_buttons_select() -> void:
	var touch: Control = TouchControls.new()
	touch.set("weapon_count", 3)
	_touch(touch, 1, TouchControls.weapon_rect(2, 3, VIEW).get_center(), true)
	assert_eq(int(touch.call("take_select")), 2)
	assert_eq(int(touch.call("take_select")), -1, "lido uma vez só")
	_touch(touch, 1, TouchControls.weapon_rect(2, 3, VIEW).get_center(), false)
	assert_false(bool(touch.call("take_tap")), "botão não estoca")
	touch.free()


## ADR-56: no celular o controlador acelera sozinho e leva os gestos ao BikeIntent.
func test_player_input_reads_gestures_on_mobile() -> void:
	MobileMode.force(1)
	var touch: Control = TouchControls.new()
	var input: Node = PlayerInput.new()
	input.set("touch_controls", touch)
	touch.call("_update")
	var at := Vector2(VIEW.x * 0.7, VIEW.y * 0.6)
	touch.set("clock", 5.0)
	_touch(touch, 2, at, true)
	_touch(touch, 2, at, false)
	var intent: BikeIntent = input.call("get_intent")
	assert_eq(intent.throttle, 1.0, "acelera sozinha")
	assert_true(intent.thrust and intent.attack, "toque = estocada e um tiro")
	intent = input.call("get_intent")
	assert_false(intent.thrust, "uma vez só")
	touch.call("mark_aim", 1.0)
	assert_eq(input.call("get_intent").aim, 1.0, "marca de capacete na câmera lenta vira a mira")
	MobileMode.force(0)
	assert_eq(input.call("get_intent").throttle, 0.0, "fora do celular, sem acelerar sozinho")
	MobileMode.force(-1)
	input.free()
	touch.free()


func _touch(node: Control, index: int, pos: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = pos
	e.pressed = pressed
	node.call("_handle", e, VIEW)


func _drag(node: Control, index: int, pos: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = pos
	node.call("_handle", e, VIEW)


## ADR-31: o mesmo polegar da direção mira a lança na vertical.
func test_vertical_drag_aims_the_lance() -> void:
	assert_eq(TouchControls.aim_from_drag(TouchControls.AIM_DEAD - 1.0), 0.0, "zona morta")
	assert_almost_eq(TouchControls.aim_from_drag(TouchControls.AIM_RANGE), 1.0, 0.001, "para cima: capacete")
	assert_almost_eq(TouchControls.aim_from_drag(-TouchControls.AIM_RANGE * 2.0), -1.0, 0.001, "para baixo: moto")


## ADR-56: no celular a câmera vira um pouco sozinha para o rival à frente, nunca para trás.
func test_camera_hint_turns_toward_rival_ahead() -> void:
	var bike: Node3D = preload("res://src/vehicle/bike.gd").new()
	var sim := BikeSim.new(BikeStats.new(), RingTrack.new())
	bike.set("sim", sim)
	assert_eq(bike.call("hint_look"), Vector2.ZERO, "sem alvo, olha reto")
	var forward := sim.forward_vector()
	var left := sim.surface_up().cross(forward).normalized()
	bike.set("look_hint", sim.world_position() + forward * 30.0 + left * 10.0)
	var look: Vector2 = bike.call("hint_look")
	assert_true(look.x > 0.05, "vira para a esquerda, onde está o rival (%.2f)" % look.x)
	assert_true(look.x <= deg_to_rad(22.0) + 0.001, "pouco: no máximo o limite")
	bike.set("look_hint", sim.world_position() - forward * 30.0)
	assert_eq(bike.call("hint_look"), Vector2.ZERO, "rival atrás não puxa a câmera")
	bike.free()
