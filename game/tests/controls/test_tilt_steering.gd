extends "res://tests/test_case.gd"
## ADR-18: inclinação do aparelho → direção.

const TiltSteering := preload("res://src/controls/tilt_steering.gd")
const G := 9.80665


func test_upright_phone_has_zero_roll_in_portrait_and_landscape() -> void:
	assert_almost_eq(TiltSteering.roll_degrees(Vector3(0, G, 0), 0.0), 0.0, 0.01, "retrato em pé")
	assert_almost_eq(TiltSteering.roll_degrees(Vector3(G, 0, 0), 90.0), 0.0, 0.01, "paisagem em pé")
	assert_almost_eq(TiltSteering.roll_degrees(Vector3(-G, 0, 0), -90.0), 0.0, 0.01, "paisagem invertida")


func test_roll_ignores_how_far_the_phone_leans_back() -> void:
	# Mesmo giro de 20° "como volante", com o celular em pé ou deitado 50° para trás.
	var roll := deg_to_rad(20.0)
	var upright := Vector3(G * sin(roll), G * cos(roll), 0)
	var lean := deg_to_rad(50.0)
	var leaned := Vector3(G * sin(roll), G * cos(roll) * cos(lean), G * cos(roll) * sin(lean))
	assert_almost_eq(TiltSteering.roll_degrees(upright, 0.0), 20.0, 0.01, "em pé")
	assert_almost_eq(TiltSteering.roll_degrees(leaned, 0.0), 20.0, 0.01, "deitado para trás")


func test_steer_reaches_full_lock_at_max_tilt_and_clamps() -> void:
	assert_almost_eq(TiltSteering.steer(30.0, 0.0, 30.0, 0.0, false), 1.0, 0.001, "curso máximo à direita")
	assert_almost_eq(TiltSteering.steer(-30.0, 0.0, 30.0, 0.0, false), -1.0, 0.001, "curso máximo à esquerda")
	assert_almost_eq(TiltSteering.steer(80.0, 0.0, 30.0, 0.0, false), 1.0, 0.001, "limitado a 1")


func test_steer_respects_center_dead_zone_and_invert() -> void:
	assert_almost_eq(TiltSteering.steer(11.0, 10.0, 30.0, 2.0, false), 0.0, 0.001, "dentro da zona morta, após calibrar")
	assert_almost_eq(TiltSteering.steer(40.0, 10.0, 30.0, 0.0, false), 1.0, 0.001, "centro calibrado em 10°")
	assert_almost_eq(TiltSteering.steer(15.0, 0.0, 30.0, 0.0, true), -0.5, 0.001, "invertido")
