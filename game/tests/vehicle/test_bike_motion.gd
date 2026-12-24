extends "res://tests/test_case.gd"
## ADR-112: o peso da moto. ADR-113: freio e curvas novos.

const RivalModel := preload("res://src/characters/rival_model.gd")


func _run(p: Dictionary, seconds: float = 1.0) -> BikeMotion:
	var m := BikeMotion.new()
	for i in int(seconds * 60.0):
		m.step(1.0 / 60.0, p)
	return m


func test_brake_dives_and_throttle_squats() -> void:
	var brake := _run({"speed": 30.0, "accel": -47.0})
	assert_true(brake.front > 0.05 and brake.rear < 0.0, "a frente afunda (%.3f, %.3f)" % [brake.front, brake.rear])
	assert_true((brake.body() * Vector3(0, 1, -1)).y < 0.97, "o bico desce")
	var gas := _run({"speed": 5.0, "accel": 21.0})
	assert_true(gas.rear > 0.03 and gas.lift > 0.08, "a traseira senta e a frente levanta")


func test_bars_counter_steer_in_a_slide() -> void:
	assert_true(_run({"speed": 6.0, "yaw_rate": 1.0}).steer > 0.1, "virando à esquerda, o guidão vai à esquerda")
	assert_true(_run({"speed": 14.0, "yaw_rate": 2.5, "slide": 1.0}).steer < -0.2, "derrapando à esquerda, contraesterço")


func test_landing_compresses() -> void:
	var m := _run({"speed": 40.0, "air": true, "fall": 8.0})
	assert_true(m.front < 0.0 and m.rear < 0.0, "no ar as rodas pendem")
	var deepest := 0.0
	for i in 20:
		m.step(1.0 / 60.0, {"speed": 40.0})
		deepest = maxf(deepest, m.rear)
	assert_true(deepest > 0.04, "no pouso ela afunda (%.3f)" % deepest)


func test_wheels_stay_on_the_ground() -> void:
	# A roda compensa o que o quadro desce, menos na empinada, que é para sair do chão.
	for p: Dictionary in [{"speed": 6.0, "accel": -29.0}, {"speed": 40.0, "accel": 9.0}, {"speed": 30.0, "yaw_rate": 0.5, "lean": 0.6}]:
		var m := _run(p)
		var axle := m.body() * m.bars() * m.slider() * BikeMotion.FRONT_AXLE
		assert_true(absf(axle.y - 0.32) < 0.012, "roda da frente a %.3f" % axle.y)
		var back := m.body() * m.arm() * Vector3(0, 0.32, 0.72)
		assert_true(absf(back.y - 0.32) < 0.012, "roda de trás a %.3f" % back.y)


func test_lance_ignores_the_suspension() -> void:
	# O que se vê da lança é o que a física usa, mesmo com a moto mergulhando.
	var m: Node3D = RivalModel.new()
	m.set("sim", BikeSim.new(BikeStats.new(), RingTrack.new()))
	(Engine.get_main_loop() as SceneTree).root.add_child(m)
	if m.get("lance_pivot") == null:
		m._ready()
	m.set_process(false)
	for i in 60:
		(m.get("ride") as BikeMotion).step(1.0 / 60.0, {"speed": 30.0, "accel": -47.0})
	var lance := LanceState.new()
	var rules := JoustRules.new()
	m.call("show_lance", lance, rules, 0.5)
	m.transform = (m.get("ride") as BikeMotion).body()
	var seen: Vector3 = m.transform * (m.get("lance_pivot") as Node3D).transform * Vector3(0, 0, -3)
	var real := Transform3D(lance.basis(rules, 0.5) * lance.parry_basis(), LanceState.HAND) * Vector3(0, 0, -3)
	assert_true(seen.distance_to(real) < 0.02, "a ponta está a %.3f m da de verdade" % seen.distance_to(real))
	m.free()


func test_new_brake_is_the_default() -> void:
	var sim := BikeSim.new(BikeStats.new(), RingTrack.new())
	sim.speed = 40.0
	var t := 0.0
	while sim.speed > 0.5 and t < 3.0:
		sim.step(BikeIntent.new(0.0, 1.0, 0.0), 1.0 / 60.0)
		t += 1.0 / 60.0
	assert_true(t < 0.9, "de 144 km/h a zero em menos de 0,9 s (%.2f)" % t)
	for u in UpgradeCatalog.ALL:
		for mod: Array in u.get("bike", []):
			assert_true(mod[0] != "brake_deceleration", "nenhuma carta vende o freio que já é de fábrica")
