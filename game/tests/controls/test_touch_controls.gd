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


## ADR-130: skill no canto, botões de arma acima dela; tudo à direita.
func test_right_column_layout() -> void:
	var slow := TouchControls.slow_center(VIEW)
	assert_true(slow.x > VIEW.x * 0.85 and slow.y > VIEW.y * 0.8, "skill no canto de baixo à direita")
	var last := TouchControls.weapon_rect(2, 3, VIEW)
	assert_true(last.end.y < slow.y - TouchControls.SLOW_RADIUS, "armas acima da câmera lenta")
	assert_true(TouchControls.weapon_rect(0, 4, VIEW).position.y > VIEW.y * TouchControls.ZONE_TOP, "quatro botões (ADR-61) fora do terço de cima")
	assert_true(TouchControls.weapon_rect(0, 5, VIEW).position.y > VIEW.y * TouchControls.ZONE_TOP, "cinco botões (ADR-63) fora do terço de cima")
	assert_eq(TouchControls.weapon_at(TouchControls.weapon_rect(1, 3, VIEW).get_center(), 3, VIEW), 1)
	assert_eq(TouchControls.weapon_at(Vector2(VIEW.x * 0.6, VIEW.y * 0.6), 3, VIEW), -1)


## ADR-130: para cima acelera, para baixo freia; curvando com o dedo caindo um pouco, o gás fica.
func test_left_thumb_is_gas_and_brake() -> void:
	var touch: Control = TouchControls.new()
	var at := Vector2(150, 260)
	touch.set("clock", 10.0)
	touch.call("_update")
	assert_eq(_pedals(touch), [0.0, 0.0], "sem dedo não acelera")
	_touch(touch, 0, at, true)
	assert_eq(_pedals(touch), [0.0, 0.0], "encostar não acelera")
	_drag(touch, 0, at + Vector2(0, -20))
	assert_eq(_pedals(touch), [1.0, 0.0])
	_drag(touch, 0, at + Vector2(60, 2))
	assert_eq(_pedals(touch), [1.0, 0.0], "curvando com a mão torta, segue acelerando")
	assert_eq(float(touch.get("steer")), 1.0)
	_drag(touch, 0, at + Vector2(60, 12))
	assert_eq(_pedals(touch), [0.0, 0.0], "abaixo do centro solta")
	_drag(touch, 0, at + Vector2(60, 24))
	assert_eq(_pedals(touch), [0.0, 1.0], "e puxando freia")
	_touch(touch, 0, at, false)
	assert_eq(_pedals(touch), [0.0, 0.0], "soltar solta tudo")
	touch.free()


func _pedals(touch: Control) -> Array:
	return [float(touch.get("gas")), float(touch.get("brake"))]


## ADR-130 com ADR-122: puxar para baixo e para o lado derrapa; jogar o dedo para cima completa a meia-volta.
func test_drift_and_flick_with_one_thumb() -> void:
	MobileMode.force(1)
	var touch: Control = TouchControls.new()
	var input: Node = PlayerInput.new()
	input.set("touch_controls", touch)
	var sim := BikeSim.new(BikeStats.new(), RingTrack.new(90.0, 40.0, 0.0, 0.0))
	sim.nimble = true
	sim.s = 50.0
	sim.speed = 45.0
	var from := sim.direction
	var at := Vector2(150, 260)
	touch.set("clock", 10.0)
	_touch(touch, 0, at, true)
	_drag(touch, 0, at + Vector2(0, -28))
	var flipped := false
	for i in 240:
		touch.set("clock", 10.0 + i / 120.0)
		if i == 20:
			_drag(touch, 0, at + Vector2(56, 30))
		elif i == 60:
			_drag(touch, 0, at + Vector2(56, 0))  # o dedo leva 0,1 s para subir
		elif i == 72:
			_drag(touch, 0, at + Vector2(56, -28))
		sim.step(input.call("get_intent"), 1.0 / 120.0)
		touch.set("flipping", sim.flipping)
		flipped = flipped or sim.flipping
	assert_true(flipped, "o toque no gás completa a volta")
	assert_eq(sim.direction, -from, "meia-volta dada")
	assert_true(absf(sim.heading) < 0.1, "e sai reta, com o dedo ainda de lado (%.2f)" % sim.heading)
	assert_true(sim.speed > 8.0, "sem parar a moto (%.1f)" % sim.speed)
	MobileMode.force(-1)
	input.free()
	touch.free()


## ADR-160: no treino, com o arsenal inteiro, todo botão de arma responde, e nenhum fica fino demais.
func test_every_weapon_can_be_picked_in_training() -> void:
	for view: Vector2 in [VIEW, Vector2(780, 360)]:
		for count in range(1, WeaponCatalog.DATA.size() + 1):
			var touch: Control = TouchControls.new()
			touch.set("weapon_count", count)
			for i in count:
				var r := TouchControls.weapon_rect(i, count, view)
				assert_true(r.size.y >= 19.0 and r.position.y >= 40.0 and r.end.x <= view.x, "%d de %d: %s" % [i, count, r])
				assert_false(r.has_point(TouchControls.attack_center(view)))
				for down: bool in [true, false]:
					var e := InputEventScreenTouch.new()
					e.index = 1
					e.position = r.get_center()
					e.pressed = down
					touch.call("_handle", e, view)
				assert_eq(int(touch.call("take_select")), i, "arma %d de %d" % [i, count])
			touch.free()


## ADR-160: arrastar mira; toque curto dá um golpe; o vermelho segura o ataque e o ciano, a defesa.
func test_right_thumb_aims_and_fights() -> void:
	var touch: Control = TouchControls.new()
	var at := Vector2(VIEW.x * 0.65, VIEW.y * 0.5)
	touch.set("clock", 10.0)
	_touch(touch, 3, at, true)
	touch.set("clock", 10.1)
	_touch(touch, 3, at, false)
	assert_true(bool(touch.call("take_tap")), "toque curto = estocada/tiro")
	assert_false(bool(touch.call("take_tap")), "lido uma vez só")
	_touch(touch, 3, at, true)
	_drag(touch, 3, at + Vector2(-60, -30))
	var turn: Vector2 = touch.call("take_look")
	assert_true(turn.x > 0.2 and turn.y > 0.1, "dedo para a esquerda e para cima, olhar também: %s" % turn)
	assert_eq(touch.call("take_look"), Vector2.ZERO, "lido uma vez só")
	touch.set("clock", 11.0)
	assert_false(bool(touch.call("attack_held")), "mirar parado não atira")
	_touch(touch, 3, at, false)
	assert_false(bool(touch.call("take_tap")), "nem soltar depois de mirar")
	var red := TouchControls.attack_center(VIEW)
	_touch(touch, 4, red, true)
	assert_true(bool(touch.call("attack_held")), "na hora, como o botão do mouse")
	_drag(touch, 4, red + Vector2(50, 0))
	assert_true((touch.call("take_look") as Vector2).x < -0.1 and bool(touch.call("attack_held")), "atacando, continua mirando")
	touch.set("clock", 12.0)
	_touch(touch, 4, red, false)
	assert_false(bool(touch.call("attack_held")) or bool(touch.call("take_tap")), "soltar depois de segurar não estoca")
	_touch(touch, 5, TouchControls.guard_center(VIEW), true)
	touch.set("clock", 14.0)
	assert_true(bool(touch.call("shield_held")) and not bool(touch.call("attack_held")), "o ciano defende enquanto o dedo estiver nele")
	_touch(touch, 5, TouchControls.guard_center(VIEW), false)
	assert_false(bool(touch.call("shield_held")) or bool(touch.call("take_tap")))
	touch.free()


## ADR-160: nenhum botão do polegar direito cobre outro, nem as armas.
func test_fight_buttons_do_not_overlap() -> void:
	for view: Vector2 in [VIEW, Vector2(780, 360)]:
		var red := TouchControls.attack_center(view)
		var cyan := TouchControls.guard_center(view)
		assert_true(red.distance_to(cyan) > TouchControls.ATTACK_RADIUS + TouchControls.GUARD_RADIUS)
		assert_true(cyan.distance_to(TouchControls.slow_center(view)) > TouchControls.GUARD_RADIUS + TouchControls.SLOW_RADIUS)
		for i in 4:
			var r := TouchControls.weapon_rect(i, 4, view)
			assert_false(r.grow(TouchControls.ATTACK_RADIUS).has_point(red) or r.grow(TouchControls.GUARD_RADIUS).has_point(cyan))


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


## ADR-56: no celular o controlador leva os gestos ao BikeIntent.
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
	assert_eq(intent.throttle, 0.0, "ADR-130: não acelera sozinha")
	assert_true(intent.thrust and intent.attack, "toque = estocada e um tiro")
	intent = input.call("get_intent")
	assert_false(intent.thrust, "uma vez só")
	assert_true(intent.free_aim, "ADR-160: a mira é do dedo, como a do mouse")
	_touch(touch, 2, at, true)
	_drag(touch, 2, at + Vector2(-40, 0))
	assert_true((input.call("get_intent") as BikeIntent).look.x > 0.1)
	assert_eq((input.call("get_intent") as BikeIntent).look, Vector2.ZERO, "parou de arrastar, parou de girar")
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
