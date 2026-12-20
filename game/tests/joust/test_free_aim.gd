extends "res://tests/test_case.gd"
## ADR-34: no modo mouse a lança aponta para onde o piloto olha, sem ímã, e o toque rápido estoca.

const DT := 1.0 / 120.0
const EYE := Vector3(0.0, 1.42, 0.05)

var rules := JoustRules.new()


func _aimed(look_dir: Vector3, attack := true) -> LanceState:
	rules.lance_wobble = 0.0
	var lance := LanceState.new()
	for i in 240:
		lance.free_aim_at(EYE, look_dir, rules, DT)
		lance.step(attack, false, DT, rules)
	return lance


func test_tip_lands_on_the_line_of_sight() -> void:
	var look := Vector3(-0.5, -0.05, -1.0).normalized()
	var tip := _aimed(look).sample_points(rules, 0.0)[0]
	var to_tip := (tip - EYE).normalized()
	assert_true(to_tip.angle_to(look) < deg_to_rad(1.5), "a ponta fica na mira (%.2f°)" % rad_to_deg(to_tip.angle_to(look)))
	assert_almost_eq(tip.distance_to(LanceState.HAND), rules.lance_length, 0.01, "a um comprimento de lança da mão")


func test_arm_limits_clamp_the_lance() -> void:
	var right := _aimed(Vector3(1.0, 0.0, -0.2).normalized()).free_dir
	assert_true(atan2(-right.x, -right.z) >= -deg_to_rad(rules.free_yaw_right) - 0.01, "não cruza demais o corpo")
	var down := _aimed(Vector3(0.0, -1.0, -0.3).normalized()).free_dir
	assert_true(asin(down.y) >= -deg_to_rad(rules.free_pitch_down) - 0.01, "a ponta não enterra no chão")


func test_raised_lance_ignores_the_look() -> void:
	var up := _aimed(Vector3(-1.0, 0.0, -0.3).normalized(), false)
	assert_true(up.lowered < 0.01, "sem clique a lança fica erguida")
	var tip := up.sample_points(rules, 0.0)[0]
	assert_true(tip.y > 2.0, "erguida, aponta para o alto")


func test_free_aim_has_no_magnet() -> void:
	var lance := _aimed(Vector3.FORWARD)
	assert_eq(lance.magnet, 0.0, "sem ímã")
	assert_eq(lance.assist_yaw, 0.0, "sem correção do braço")


func test_thrust_reaches_further_then_returns() -> void:
	var lance := _aimed(Vector3.FORWARD)
	var rest := lance.sample_points(rules, 0.0)[0]
	var tired_before := lance.fatigue
	lance.start_thrust(rules)
	var best := 0.0
	for i in 120:
		lance.step(false, false, DT, rules)
		best = maxf(best, lance.sample_points(rules, 0.0)[0].distance_to(LanceState.HAND))
	assert_almost_eq(best, rules.lance_length + rules.thrust_reach, 0.02, "a estocada alcança mais longe")
	assert_eq(lance.thrust, 0.0, "e volta")
	assert_true(lance.fatigue > tired_before or lance.lowered < 1.0, "cansa o braço")
	assert_true(rest.distance_to(LanceState.HAND) < best, "parada é mais curta")


func test_thrust_from_raised_lowers_the_lance() -> void:
	var lance := _aimed(Vector3.FORWARD, false)
	lance.start_thrust(rules)
	for i in int(rules.thrust_out / DT) + 2:
		lance.step(false, false, DT, rules)
	assert_true(lance.lowered > 0.95, "a estocada baixa a lança na hora")
