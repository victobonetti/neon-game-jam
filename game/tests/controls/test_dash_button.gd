extends "res://tests/test_case.gd"
## O botão da esquiva (ADR-185): toque esquiva ao soltar, segurar é turbo. E o corpo virado da câmera solta.

const PlayerInput := preload("res://src/controls/player_input.gd")
const RiderOutside := preload("res://src/vehicle/rider_outside.gd")


func test_tap_dodges_and_hold_burns() -> void:
	var input: Node = PlayerInput.new()
	var intent: BikeIntent = input.get("_intent")
	input.call("_read_dash", true, true, 10.0)
	assert_false(intent.dash or intent.burst, "ainda não dá para saber")
	input.call("_read_dash", false, false, 10.08)
	assert_true(intent.dash and not intent.burst, "soltou logo: esquiva")
	input.call("_read_dash", false, false, 10.5)
	assert_false(intent.dash)
	input.call("_read_dash", true, true, 20.0)
	input.call("_read_dash", false, true, 20.2)
	assert_true(intent.burst and not intent.dash, "segurou: turbo")
	input.call("_read_dash", false, false, 21.0)
	assert_false(intent.burst or intent.dash, "soltar depois não esquiva")
	input.call("_read_dash", true, false, 30.0)
	assert_true(intent.dash, "um toque entre dois passos também vale")
	input.free()


## Corpo e braço juntos sempre apontam para o alvo, sem passar do que cada um alcança.
func test_body_and_arm_share_the_turn() -> void:
	for deg in range(-180, 181, 5):
		var yaw := deg_to_rad(deg)
		var parts: Vector2 = RiderOutside.split(yaw, 0.0, true)
		assert_true(absf(wrapf(parts.x + parts.y - yaw, -PI, PI)) < 0.001, "%d°" % deg)
		assert_true(absf(parts.x) <= RiderOutside.TWIST_MAX + 0.001 and parts.y <= 2.05 and parts.y >= -0.86, "%d°: %s" % [deg, parts])
	assert_eq(RiderBody.twist_frame(0.0), Transform3D.IDENTITY)
