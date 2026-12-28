extends "res://tests/test_case.gd"
## A trava flexível, o ímã que respeita a altura e a sensibilidade da mira (ADR-184).

const Bike := preload("res://src/vehicle/bike.gd")
const DT := 1.0 / 60.0
const ROOM := Vector2(0.08, 0.06)


func _hold(from: Vector2, at: Vector2, settling: bool, steps: int = 60) -> Vector2:
	var look := from
	for i in steps:
		look = Bike.leash(look, at, at, ROOM, 0.72, settling, DT, 9.0 * DT)
	return look


func test_inside_the_slack_the_aim_is_yours() -> void:
	var aimed := Vector2(0.05, 0.04)  # na cabeça
	assert_almost_eq(_hold(aimed, Vector2.ZERO, false).distance_to(aimed), 0.0, 0.0001, "não puxa de volta")
	var far := _hold(Vector2(0.6, -0.4), Vector2.ZERO, false)
	assert_almost_eq(far.x, ROOM.x, 0.005, "passou da folga: volta até a beira")
	assert_almost_eq(far.y, -ROOM.y, 0.005, "e na altura também")
	assert_true(_hold(Vector2(0.3, 0.2), Vector2.ZERO, true).length() < 0.01, "ao travar vai até o peito")


func test_a_moving_target_must_be_led() -> void:
	var look := Vector2.ZERO
	var at := Vector2.ZERO
	for i in 6:
		var next := at + Vector2(0.03, 0.0)
		look = Bike.leash(look, next, at, ROOM, 0.72, false, DT, 9.0 * DT)
		at = next
	assert_almost_eq(at.x - look.x, 0.18 * 0.28, 0.002, "o resto é da mão de quem mira")
	assert_almost_eq(Bike.leash(Vector2.ZERO, Vector2(0.03, 0), Vector2.ZERO, ROOM, 1.0, false, DT, 9.0 * DT).x, 0.03, 0.0001, "de perto, segue tudo")


func test_locked_magnet_helps_less() -> void:
	var target: Array = [[Vector3(0, 0, -30), false]]
	var way := Vector3(0, 0, -1).rotated(Vector3.UP, deg_to_rad(AimHelp.MAGNET[AimHelp.MAGNET.keys()[0]][0] * 0.8))
	var weapon: Variant = AimHelp.MAGNET.keys()[0]
	var free: Vector3 = AimHelp.bend(Vector3.ZERO, way, weapon, target)
	var locked: Vector3 = AimHelp.bend(Vector3.ZERO, way, weapon, target, AimHelp.LOCKED)
	assert_true(free.angle_to(way) > locked.angle_to(way) + 0.001, "travado, quem acerta é você")


func test_sensitivity_steps_and_stops_at_the_ends() -> void:
	var was := ViewMode.look
	ViewMode.look = 100
	ViewMode.step_look(1)
	assert_eq(ViewMode.look, 110)
	for i in 40:
		ViewMode.step_look(-1)
	assert_eq(ViewMode.look, ViewMode.LOOK_STEPS[0])
	ViewMode.look = was
	ViewMode._save("look", was)
