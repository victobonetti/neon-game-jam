extends Node
## Controlador do jogador (ADR-12): junta teclado/gamepad, e controles na tela
## num BikeIntent. No celular pilotar vem do polegar esquerdo e lutar, do direito (ADR-130).

@export var touch_controls: Control

var _intent := BikeIntent.new()

## Modo mouse (ADR-34): clicar no jogo prende o cursor; o mouse gira a câmera e aponta a lança.
## Clique esquerdo seguro baixa a lança; um toque rápido dá a estocada; o direito acende a aura.
const MOUSE_SENSITIVITY := 0.0024  ## rad por pixel
const THRUST_TAP := 0.22  ## s: soltar antes disso é estocada
const PAD_LOOK := 2.8  ## rad/s com o analógico direito no fim
const DASH_BUFFER := 0.15  ## s: apertou um pouco antes de carregar, vale
var _pad := false  ## quem joga está no controle: o analógico direito é a mira (ADR-182)
const DASH_TAP := 0.16  ## s: soltou antes disso, é esquiva; continuou segurando, é turbo (ADR-185)
var _dash_until := -1.0
var _dash_from := -1.0  ## quando apertou; −1 = solto
var _look := Vector2.ZERO
var _left_down := false
var _left_since := 0.0
var _thrust := false
var _right_down := false
var _sent: Array[StringName] = []  ## ações seguras por um botão do mouse
var _swap := false
var _swap_dir := 1
var _captured_at := -1.0
const CAPTURE_SETTLE := 0.15  ## s: o navegador manda um salto falso logo depois de prender o mouse
const MAX_JUMP := 250.0  ## px num só evento: descartado como salto falso


static func mouse_captured() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.4:
		_pad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		_pad = false
	if not mouse_captured():
		_captured_at = -1.0
		return
	var now := Time.get_ticks_msec() / 1000.0
	if _captured_at < 0.0:
		_captured_at = now
	if event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
		# Esc primeiro solta o mouse; só um segundo Esc abre as configurações.
		release_mouse()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		if now - _captured_at < CAPTURE_SETTLE or motion.relative.length() > MAX_JUMP:
			return
		_look += Vector2(-motion.relative.x, -motion.relative.y) * MOUSE_SENSITIVITY * ViewMode.look / 100.0
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		var action := KeyBindings.action_of(-button.button_index)  # à escolha do jogador (ADR-133)
		if action == &"attack":
			if button.pressed:
				_left_down = true
				_left_since = Time.get_ticks_msec() / 1000.0
			elif _left_down:
				_left_down = false
				if Time.get_ticks_msec() / 1000.0 - _left_since < THRUST_TAP:
					_thrust = true
		elif action == &"parry":
			_right_down = button.pressed
		elif action != &"":
			_send(action, button.pressed)
		elif button.pressed and (button.button_index == MOUSE_BUTTON_WHEEL_UP or button.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			_swap = true  # roda do mouse troca de arma (ADR-46); para baixo volta (ADR-54)
			_swap_dir = -1 if button.button_index == MOUSE_BUTTON_WHEEL_DOWN else 1


func _unhandled_input(event: InputEvent) -> void:
	# Clique no jogo (fora dos botões) prende o mouse. Toques emulados como mouse não contam.
	if mouse_captured() or not (event is InputEventMouseButton):
		return
	var button := event as InputEventMouseButton
	if button.pressed and button.device != InputEvent.DEVICE_ID_EMULATION:
		MobileMode.note_touch(false)
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_captured_at = Time.get_ticks_msec() / 1000.0
		get_viewport().set_input_as_handled()


var _attack_since := -1.0


## RB solto rápido também estoca, como o clique.
func _attack_tap() -> bool:
	return _attack_since >= 0.0 and Time.get_ticks_msec() / 1000.0 - _attack_since < THRUST_TAP


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed(&"change_view"):
		ViewMode.toggle()  # primeira ou terceira pessoa (ADR-95)
	if Input.is_action_just_pressed(&"attack"):
		_attack_since = Time.get_ticks_msec() / 1000.0


## Botão do mouse que faz o papel de uma tecla: o resto do jogo só vê a ação.
func _send(action: StringName, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)
	if pressed and not _sent.has(action):
		_sent.append(action)
	elif not pressed:
		_sent.erase(action)


func release_mouse() -> void:
	for action: StringName in _sent.duplicate():
		_send(action, false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_left_down = false
	_right_down = false


func _exit_tree() -> void:
	if mouse_captured():
		release_mouse()


## O mesmo botão faz as duas coisas: um toque esquiva ao soltar; segurar liga o turbo.
func _read_dash(pressed: bool, held: bool, now: float) -> void:
	if pressed:
		_dash_from = now
	if _dash_from >= 0.0 and not held:
		if now - _dash_from < DASH_TAP:
			_dash_until = now + DASH_BUFFER
		_dash_from = -1.0
	_intent.dash = now < _dash_until
	_intent.burst = _dash_from >= 0.0 and now - _dash_from >= DASH_TAP


func get_intent() -> BikeIntent:
	var throttle := Input.get_action_strength(&"accelerate")
	var brake := Input.get_action_strength(&"brake")
	var steer := Input.get_axis(&"steer_left", &"steer_right")
	var aim := Input.get_axis(&"aim_down", &"aim_up")
	var mobile := touch_controls != null and MobileMode.active()
	if touch_controls != null:
		touch_controls.call("_update")  # o que depende de tempo: segurar, o toque no gás
		brake = maxf(brake, float(touch_controls.get("brake")))
		if mobile:
			throttle = maxf(throttle, float(touch_controls.get("gas")))
		if absf(steer) < 0.01:
			steer = float(touch_controls.get("steer"))
	_intent.throttle = throttle
	_intent.brake = brake
	_intent.steer = steer
	_intent.aim = aim
	_intent.aim_side = Input.get_axis(&"aim_left", &"aim_right")
	if mobile:
		_look += (touch_controls.call("take_look") as Vector2) * ViewMode.look / 100.0
	if _pad:
		var tilt := Input.get_vector(&"aim_left", &"aim_right", &"aim_down", &"aim_up")
		_look += Vector2(-tilt.x, tilt.y * 0.6) * tilt.length() * PAD_LOOK * get_physics_process_delta_time() / maxf(Engine.time_scale, 0.05)
	_intent.free_aim = mouse_captured() or mobile or _pad  # no toque e no controle a mira é sua, como no mouse
	var now := Time.get_ticks_msec() / 1000.0
	var pressed := Input.is_action_just_pressed(&"dash")
	var held := Input.is_action_pressed(&"dash")
	if touch_controls != null:
		pressed = bool(touch_controls.call("take_dash")) or pressed
		held = held or bool(touch_controls.call("dash_held"))
	_read_dash(pressed, held, now)
	_intent.look = _look
	# A lança só baixa no clique (ADR-35): botão esquerdo com o mouse preso, RB no gamepad e, no
	# celular, o botão vermelho; um toque rápido estoca ou dá um tiro (ADR-160).
	var tap := false
	var touch_hold := false
	var touch_shield := false
	var touch_select := -1
	if touch_controls != null:
		tap = bool(touch_controls.call("take_tap"))
		touch_hold = bool(touch_controls.call("attack_held"))
		touch_shield = bool(touch_controls.call("shield_held"))
		touch_select = int(touch_controls.call("take_select"))
	_intent.attack = (_left_down and _intent.free_aim) or Input.is_action_pressed(&"attack") or touch_hold or tap
	_intent.thrust = (_thrust and _intent.free_aim) or Input.is_action_just_released(&"attack") and _attack_tap() or tap
	# Aparar (ADR-43): de fábrica, clique direito com o mouse preso, Q ou LB; no celular, o botão ciano.
	_intent.shield = (_right_down and _intent.free_aim) or Input.is_action_pressed(&"parry") or touch_shield
	_intent.swap = _swap or Input.is_action_just_pressed(&"swap_weapon")
	_intent.swap_dir = _swap_dir if _swap else 1
	_intent.select = -1
	_intent.select_pos = touch_select
	for i in 3:  # de fábrica, teclas 1 a 3: primária, secundária, pesada (ADR-73)
		if Input.is_action_just_pressed(StringName("weapon_%d" % (i + 1))):
			_intent.select = i
	_look = Vector2.ZERO
	_thrust = false
	_swap = false
	return _intent


## Pediu para travar ou soltar a mira (ADR-182).
func take_lock_request() -> bool:
	var asked := Input.is_action_just_pressed(&"lock")
	if touch_controls != null and bool(touch_controls.call("take_lock_request")):
		asked = true
	return asked


## O jogador pediu para ligar/desligar a câmera lenta (ADR-29): tecla, botão ou toque.
func take_slow_request() -> bool:
	var asked := Input.is_action_just_pressed(&"slow_motion")
	if touch_controls != null and bool(touch_controls.call("take_slow_request")):
		asked = true
	return asked
