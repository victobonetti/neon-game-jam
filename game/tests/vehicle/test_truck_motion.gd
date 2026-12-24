extends "res://tests/test_case.gd"
## ADR-116: a suspensão do Blindado. Só desenho: tomba para fora, mergulha no freio, volta ao lugar.

const DT := 1.0 / 60.0


func _run(m: TruckMotion, seconds: float, velocity: Callable, slip: float = 0.0) -> void:
	for i in int(seconds / DT):
		m.step(DT, velocity.call(i * DT), slip, 1.0, 0.56)


func test_body_leans_away_from_the_push_and_settles() -> void:
	var m := TruckMotion.new()
	_run(m, 0.5, func(t: float) -> Vector3: return Vector3(t * 25.0, 0, -20.0))
	assert_true(m.roll > 0.03, "empurrado para a direita, o casco cai para a esquerda (%.3f)" % m.roll)
	_run(m, 4.0, func(_t: float) -> Vector3: return Vector3(0, 0, -20.0))
	assert_true(absf(m.roll) < 0.03 and absf(m.pitch) < 0.03, "assenta")


func test_braking_dives_and_a_slide_countersteers() -> void:
	var m := TruckMotion.new()
	_run(m, 0.5, func(t: float) -> Vector3: return Vector3(0, 0, -40.0 + t * 38.0))
	assert_true(m.pitch < -0.02, "nariz desce (%.3f)" % m.pitch)
	_run(m, 1.0, func(_t: float) -> Vector3: return Vector3(-12.0, 0, -12.0), 0.8)
	assert_true(m.steer > 0.4, "rodas da frente apontam para onde ele vai (%.2f)" % m.steer)
	assert_true(m.spin_rear > m.spin_front, "e as de trás patinam")


func test_a_slam_rocks_it_and_never_flips_it() -> void:
	var m := TruckMotion.new()
	var most := 0.0
	m.thump(1.0, 1.0)
	for i in 240:
		m.step(DT, Vector3(0, 0, -30.0), 0.0, 1.0, 0.56)
		most = maxf(most, absf(m.roll))
		assert_true(absf(m.tip) <= 1.0, "não capota")
	assert_true(most > 0.08, "balança de verdade (%.2f)" % most)
	assert_true(absf(m.tip) < 0.05, "e volta às quatro rodas")
