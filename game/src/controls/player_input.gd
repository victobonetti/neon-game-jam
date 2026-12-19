extends Node
## Controlador do jogador (ADR-12): junta teclado/gamepad, controles na tela e inclinação
## num BikeIntent. No celular a direção vem do polegar esquerdo (ADR-28); a inclinação só
## entra se o jogador ligar (botão DIREÇÃO).

@export var touch_controls: Control
@export var tilt_reader: Node

var _intent := BikeIntent.new()


func get_intent() -> BikeIntent:
	var throttle := Input.get_action_strength(&"accelerate")
	var brake := Input.get_action_strength(&"brake")
	var steer := Input.get_axis(&"steer_left", &"steer_right")
	var tilt_on := tilt_reader != null and bool(tilt_reader.get("enabled"))
	if touch_controls != null:
		touch_controls.set("steer_enabled", not tilt_on)
		throttle = maxf(throttle, float(touch_controls.get("gas")))
		brake = maxf(brake, float(touch_controls.get("brake")))
		if absf(steer) < 0.01:
			steer = float(touch_controls.get("steer"))
	if absf(steer) < 0.01 and tilt_on and bool(tilt_reader.call("is_active")):
		steer = float(tilt_reader.get("steer"))
	_intent.throttle = throttle
	_intent.brake = brake
	_intent.steer = steer
	return _intent
