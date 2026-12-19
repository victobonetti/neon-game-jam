extends Node
## Controlador do jogador (ADR-12): junta teclado/gamepad, toque e inclinação num BikeIntent.

@export var touch_pads: Control
@export var tilt_reader: Node

var _intent := BikeIntent.new()


func get_intent() -> BikeIntent:
	var throttle := Input.get_action_strength(&"accelerate")
	var brake := Input.get_action_strength(&"brake")
	var steer := Input.get_axis(&"steer_left", &"steer_right")
	if touch_pads != null:
		throttle = maxf(throttle, float(touch_pads.get("gas")))
		brake = maxf(brake, float(touch_pads.get("brake")))
	if absf(steer) < 0.01 and tilt_reader != null and bool(tilt_reader.call("is_active")):
		steer = float(tilt_reader.get("steer"))
	_intent.throttle = throttle
	_intent.brake = brake
	_intent.steer = steer
	return _intent
