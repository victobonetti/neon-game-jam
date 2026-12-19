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


func test_response_curve_is_fine_near_center_and_full_at_the_end() -> void:
	# ADR-18 §8: metade do curso dá bem menos que metade da direção.
	assert_almost_eq(TiltSteering.response_curve(1.0, 1.7), 1.0, 0.001, "fim do curso")
	assert_almost_eq(TiltSteering.response_curve(-1.0, 1.7), -1.0, 0.001, "fim do curso à esquerda")
	assert_true(TiltSteering.response_curve(0.5, 1.7) < 0.32, "metade do curso = menos de um terço")
	assert_almost_eq(TiltSteering.response_curve(0.0, 1.7), 0.0, 0.001, "centro")


func test_smoothing_filters_jitter_but_follows_steady_tilt() -> void:
	var value := 0.0
	for i in 6:  # tremor de ±5° a 60 Hz
		value = TiltSteering.smooth(value, 5.0 if i % 2 == 0 else -5.0, 10.0, 1.0 / 60.0)
	assert_true(absf(value) < 1.5, "tremor atenuado (%.2f°)" % value)
	for i in 60:
		value = TiltSteering.smooth(value, 20.0, 10.0, 1.0 / 60.0)
	assert_almost_eq(value, 20.0, 0.1, "inclinação mantida é seguida em 1 s")
