class_name DroneState
extends RefCounted
## Os drones na mão (ADR-142). Os que já voam são do árbitro (`Gadgets`).

var charges := 1
var cooldown := 0.0


func refill(rules: JoustRules) -> void:
	charges = rules.drone_start
	cooldown = 0.0


func launch(rules: JoustRules) -> bool:
	if charges <= 0 or cooldown > 0.0:
		return false
	charges -= 1
	cooldown = rules.drone_cooldown
	return true


func step(dt: float) -> void:
	cooldown = maxf(0.0, cooldown - dt)


func add(rules: JoustRules) -> bool:
	if charges >= rules.drone_max:
		return false
	charges += 1
	return true
