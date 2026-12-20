extends Node
## Controlador do jogador (ADR-12): junta teclado/gamepad, controles na tela e inclinação
## num BikeIntent. No celular a direção (e a altura da lança, ADR-31) vem do polegar esquerdo (ADR-28); a inclinação só
## entra se o jogador ligar (botão DIREÇÃO).

@export var touch_controls: Control
@export var tilt_reader: Node

var _intent := BikeIntent.new()


func get_intent() -> BikeIntent:
	var throttle := Input.get_action_strength(&"accelerate")
	var brake := Input.get_action_strength(&"brake")
	var steer := Input.get_axis(&"steer_left", &"steer_right")
	var aim := Input.get_axis(&"aim_down", &"aim_up")
	var tilt_on := tilt_reader != null and bool(tilt_reader.get("enabled"))
	if touch_controls != null:
		touch_controls.set("steer_enabled", not tilt_on)
		throttle = maxf(throttle, float(touch_controls.get("gas")))
		brake = maxf(brake, float(touch_controls.get("brake")))
		if absf(steer) < 0.01:
			steer = float(touch_controls.get("steer"))
		if absf(aim) < 0.01:
			aim = float(touch_controls.get("aim"))
	if absf(steer) < 0.01 and tilt_on and bool(tilt_reader.call("is_active")):
		steer = float(tilt_reader.get("steer"))
	_intent.throttle = throttle
	_intent.brake = brake
	_intent.steer = steer
	_intent.aim = aim
	_intent.aim_side = Input.get_axis(&"aim_left", &"aim_right")
	return _intent


## O jogador pediu para ligar/desligar a câmera lenta (ADR-29): tecla, botão ou toque.
func take_slow_request() -> bool:
	var asked := Input.is_action_just_pressed(&"slow_motion")
	if touch_controls != null and bool(touch_controls.call("take_slow_request")):
		asked = true
	return asked
