extends "res://tests/test_case.gd"
## ADR-21: modelo de pilotagem. Valores de referência em bike_stats.gd.

const DT := 1.0 / 120.0


func _new_sim() -> BikeSim:
	return BikeSim.new(BikeStats.new(), RingTrack.new())


func _run(sim: BikeSim, intent: BikeIntent, seconds: float) -> void:
	for i in int(round(seconds / DT)):
		sim.step(intent, DT)


func test_accelerates_close_to_top_speed_without_exceeding_it() -> void:
	var sim := _new_sim()
	var full := BikeIntent.new(1.0)
	_run(sim, full, 4.0)
	assert_true(sim.speed > sim.stats.max_speed * 0.75, "75%% da máxima em 4 s (v=%.1f)" % sim.speed)
	_run(sim, full, 20.0)
	assert_true(sim.speed <= sim.stats.max_speed + 0.001, "não passa da máxima no plano")
	assert_true(sim.speed > sim.stats.max_speed * 0.97, "chega perto da máxima")


func test_brakes_to_a_stop_quickly() -> void:
	var sim := _new_sim()
	sim.speed = sim.stats.max_speed
	_run(sim, BikeIntent.new(0.0, 1.0), 2.5)
	assert_almost_eq(sim.speed, 0.0, 0.001, "parada em 2,5 s com freio total")


func test_coasting_slows_down() -> void:
	var sim := _new_sim()
	sim.speed = 40.0
	_run(sim, BikeIntent.new(), 2.0)
	assert_true(sim.speed < 40.0 and sim.speed > 0.0, "solta e perde velocidade aos poucos")


func test_s_wraps_around_the_ring() -> void:
	var sim := _new_sim()
	sim.speed = sim.stats.max_speed
	_run(sim, BikeIntent.new(1.0), 12.0)
	assert_true(sim.s >= 0.0 and sim.s < sim.track.length(), "s dentro de [0, comprimento)")


func test_steering_right_moves_to_riders_right_in_both_directions() -> void:
	for dir: int in [1, -1]:
		var sim := _new_sim()
		sim.direction = dir
		sim.speed = 30.0
		_run(sim, BikeIntent.new(0.5, 0.0, 1.0), 0.5)
		# Com direction +1 a direita é o lado externo (x+); com −1 é o interno (x−).
		assert_true(sim.x * dir > 0.5, "direita do piloto com direction %d (x=%.2f)" % [dir, sim.x])


func test_u_turn_reverses_direction_and_keeps_some_speed() -> void:
	var sim := _new_sim()
	sim.speed = 40.0
	sim.step(BikeIntent.new(0.0, 1.0, 1.0), DT)
	assert_true(sim.is_u_turning(), "freio total + direção toda inicia a meia-volta")
	_run(sim, BikeIntent.new(), sim.stats.u_turn_duration + 0.05)
	assert_false(sim.is_u_turning(), "meia-volta termina")
	assert_eq(sim.direction, -1, "sentido invertido")
	assert_true(absf(sim.heading) < 0.1, "rumo alinhado ao novo sentido (%.3f)" % sim.heading)
	assert_true(sim.speed > 10.0, "mantém parte da velocidade (%.1f)" % sim.speed)
	assert_true(absf(sim.x) < 6.0, "não atravessa a pista na derrapagem (x=%.2f)" % sim.x)
	var before := sim.s
	_run(sim, BikeIntent.new(0.5), 0.5)
	assert_true(wrapf(sim.s - before, -100.0, 100.0) < 0.0, "agora anda no sentido de s decrescente")


func test_walls_hold_the_bike_inside_the_track() -> void:
	var sim := _new_sim()
	sim.speed = 50.0
	_run(sim, BikeIntent.new(1.0, 0.0, -1.0), 3.0)
	assert_true(absf(sim.x) <= sim.track.half_width - sim.stats.wall_margin + 0.001, "dentro dos muros")
	assert_true(sim.x < 0.0, "encostou no muro interno")


func _climb_and_descend(descent_bonus: float) -> Array[float]:
	var stats := BikeStats.new()
	stats.coast_drag = 0.0
	stats.descent_bonus = descent_bonus
	var sim := BikeSim.new(stats, RingTrack.new())
	sim.speed = 30.0
	sim.x = sim.track.bank_start
	var start := sim.speed
	var lowest := sim.speed
	_run(sim, BikeIntent.new(0.0, 0.0, 1.0), 0.45)  # sobe a parede (direita = externo)
	assert_false(sim.hit_wall, "não encosta no muro ao subir")
	lowest = minf(lowest, sim.speed)
	_run(sim, BikeIntent.new(0.0, 0.0, -1.0), 1.5)  # desce de volta ao plano
	return [start, lowest, sim.speed, sim.x]


func test_bank_costs_speed_going_up_and_returns_more_going_down() -> void:
	var neutral := _climb_and_descend(1.0)
	assert_true(neutral[1] < neutral[0], "subir a parede custa velocidade")
	assert_true(neutral[3] < RingTrack.new().bank_start, "voltou ao plano (x=%.2f)" % neutral[3])
	assert_almost_eq(neutral[2], neutral[0], 0.5, "sem bônus, energia conservada")
	var bonus := _climb_and_descend(2.0)
	assert_true(bonus[2] > bonus[0] + 0.5, "com bônus, descer dá impulso (%.2f → %.2f)" % [bonus[0], bonus[2]])


func test_same_inputs_give_the_same_state() -> void:
	var a := _new_sim()
	var b := _new_sim()
	var script: Array[BikeIntent] = [BikeIntent.new(1.0), BikeIntent.new(1.0, 0.0, 0.7), BikeIntent.new(0.0, 0.4, -0.3)]
	for i in 600:
		var intent := script[i / 200]
		a.step(intent, DT)
		b.step(intent, DT)
	assert_eq([a.s, a.x, a.speed, a.heading, a.direction], [b.s, b.x, b.speed, b.heading, b.direction], "determinismo")


func test_lean_follows_steering_quickly_even_when_stopped() -> void:
	# ADR-24 R-07: inclinar o celular inclina a moto na hora, mesmo parado.
	var sim := _new_sim()
	_run(sim, BikeIntent.new(0.0, 0.0, 1.0), 0.15)
	assert_true(sim.lean > 0.95, "segue a direção em 0,15 s (lean=%.2f)" % sim.lean)
	_run(sim, BikeIntent.new(0.0, 0.0, -0.5), 0.2)
	assert_almost_eq(sim.lean, -0.5, 0.001, "acompanha a direção parcial")
