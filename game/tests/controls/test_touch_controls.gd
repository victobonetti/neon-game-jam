extends "res://tests/test_case.gd"
## ADR-28: controles na tela. Arrasto do polegar esquerdo vira; pedais à direita.

const TouchControls := preload("res://src/controls/touch_controls.gd")
const VIEW := Vector2(640, 360)


func test_drag_steers_with_dead_zone_and_full_lock() -> void:
	assert_eq(TouchControls.steer_from_drag(0.0), 0.0)
	assert_eq(TouchControls.steer_from_drag(TouchControls.STEER_DEAD - 1.0), 0.0, "zona morta")
	assert_almost_eq(TouchControls.steer_from_drag(TouchControls.STEER_RANGE), 1.0, 0.001, "direita toda")
	assert_almost_eq(TouchControls.steer_from_drag(-TouchControls.STEER_RANGE * 2.0), -1.0, 0.001, "esquerda, limitada")
	var half := TouchControls.steer_from_drag(TouchControls.STEER_RANGE * 0.5)
	assert_true(half > 0.0 and half < 0.5, "fino no meio do curso (%.2f)" % half)


func test_pedals_under_the_right_thumb() -> void:
	var gas := TouchControls.gas_center(VIEW)
	var brake := TouchControls.brake_center(VIEW)
	assert_true(gas.x > VIEW.x * 0.5 and brake.x > VIEW.x * 0.5, "os dois na metade direita")
	assert_true(gas.x > brake.x, "acelerar mais para a borda")
	assert_eq(TouchControls.pedal_at(gas, VIEW), TouchControls.Pedal.GAS)
	assert_eq(TouchControls.pedal_at(brake, VIEW), TouchControls.Pedal.BRAKE)
	assert_eq(TouchControls.pedal_at(Vector2(VIEW.x - 4, VIEW.y - 4), VIEW), TouchControls.Pedal.GAS, "canto = acelerar")
	assert_true(gas.distance_to(brake) > TouchControls.GAS_RADIUS + TouchControls.BRAKE_RADIUS, "não se sobrepõem")


func test_touches_drive_the_controls() -> void:
	var touch: Control = TouchControls.new()
	_touch(touch, 0, Vector2(150, 280), true)
	_drag(touch, 0, Vector2(150 + TouchControls.STEER_RANGE, 280))
	_touch(touch, 1, TouchControls.gas_center(VIEW), true)
	assert_almost_eq(float(touch.get("steer")), 1.0, 0.001, "polegar esquerdo vira")
	assert_eq(float(touch.get("gas")), 1.0, "polegar direito acelera")
	_drag(touch, 1, TouchControls.brake_center(VIEW))
	assert_eq([float(touch.get("gas")), float(touch.get("brake"))], [0.0, 1.0], "deslizou para o freio")
	_touch(touch, 0, Vector2(150, 280), false)
	assert_eq(float(touch.get("steer")), 0.0, "soltar endireita")
	_touch(touch, 2, Vector2(150, 40), true)
	_drag(touch, 2, Vector2(250, 40))
	assert_eq(float(touch.get("steer")), 0.0, "terço de cima é da interface")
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
