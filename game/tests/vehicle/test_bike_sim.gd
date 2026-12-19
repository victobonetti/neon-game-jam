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
	_run(sim, BikeIntent.new(0.0, 0.0, 1.0), 0.8)  # sobe a parede (direita = externo)
	assert_false(sim.hit_wall, "não encosta no muro ao subir")
	lowest = minf(lowest, sim.speed)
	_run(sim, BikeIntent.new(0.0, 0.0, -1.0), 2.0)  # desce de volta ao plano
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


func test_lean_grows_with_speed() -> void:
	# Legado (bank_max): parada a moto fica em pé; na máxima inclina bastante.
	var sim := _new_sim()
	_run(sim, BikeIntent.new(0.0, 0.0, 1.0), 1.0)
	assert_true(sim.lean < deg_to_rad(1.0), "parada não inclina (%.1f°)" % rad_to_deg(sim.lean))
	var fast := _new_sim()
	fast.speed = fast.stats.max_speed
	_run(fast, BikeIntent.new(1.0, 0.0, 1.0), 1.5)
	assert_true(fast.lean > deg_to_rad(35.0), "na máxima inclina mais de 35° (%.1f°)" % rad_to_deg(fast.lean))
	var mid := _new_sim()
	mid.speed = mid.stats.max_speed * 0.3
	_run(mid, BikeIntent.new(0.0, 0.0, 1.0), 1.5)
	assert_true(mid.lean > sim.lean and mid.lean < fast.lean, "intermediária fica no meio")


func test_steering_is_smooth_at_speed() -> void:
	# Na máxima o guidão é pesado: nada de virar de uma vez (ADR-21 revisão).
	var sim := _new_sim()
	sim.speed = sim.stats.max_speed
	_run(sim, BikeIntent.new(1.0, 0.0, 1.0), 0.1)
	assert_true(sim.steering < 0.4, "guidão leva tempo para chegar ao fim (%.2f em 0,1 s)" % sim.steering)
	assert_true(sim.lean < deg_to_rad(10.0), "inclinação cresce aos poucos (%.1f° em 0,1 s)" % rad_to_deg(sim.lean))
	_run(sim, BikeIntent.new(1.0, 0.0, 1.0), 2.0)
	var lateral := sim.speed * sin(sim.heading)
	assert_true(lateral < 12.0, "deriva lateral contida na máxima (%.1f m/s)" % lateral)


func test_turns_tighter_when_slow() -> void:
	var slow := _new_sim()
	slow.speed = 10.0
	var fast := _new_sim()
	fast.speed = fast.stats.max_speed
	_run(slow, BikeIntent.new(0.0, 0.0, 1.0), 0.3)
	_run(fast, BikeIntent.new(0.0, 0.0, 1.0), 0.3)
	assert_true(slow.heading > fast.heading * 2.0, "devagar aponta mais rápido (%.2f vs %.2f rad)" % [slow.heading, fast.heading])


func test_releasing_steering_straightens_out() -> void:
	var sim := _new_sim()
	sim.speed = 30.0
	_run(sim, BikeIntent.new(0.0, 0.0, 1.0), 0.8)
	_run(sim, BikeIntent.new(), 2.0)
	assert_true(absf(sim.heading) < 0.05, "volta ao rumo da pista (%.3f rad)" % sim.heading)
	assert_true(absf(sim.lean) < deg_to_rad(2.0), "volta a ficar em pé")


func test_rider_head_never_goes_through_the_walls() -> void:
	# Playtest 2026-12-19: inclinada contra o muro, a câmera atravessava a parede.
	for side: float in [-1.0, 1.0]:
		for dir: int in [1, -1]:
			var sim := _new_sim()
			sim.direction = dir
			sim.speed = sim.stats.max_speed
			var limit := sim.track.half_width - sim.stats.head_margin
			var worst := 0.0
			for i in 360:
				sim.speed = sim.stats.max_speed
				sim.step(BikeIntent.new(1.0, 0.0, side * dir), DT)
				worst = maxf(worst, absf(sim.head_x()))
			assert_true(worst <= limit + 0.001, "cabeça dentro do anel (lado %+d, sentido %+d: %.2f m de %.2f)" % [side, dir, worst, limit])


func test_impact_pushes_sideways_then_settles() -> void:
	# ADR-27: choques e golpes jogam a moto para o lado; o empurrão some sozinho.
	var sim := _new_sim()
	sim.speed = 30.0
	sim.apply_impact(5.0, 0.3, 0.0)
	_run(sim, BikeIntent.new(), 0.3)
	assert_true(sim.x > 0.6, "foi empurrada para +x (%.2f m)" % sim.x)
	var x_after := sim.x
	_run(sim, BikeIntent.new(), 2.0)
	assert_true(sim.x - x_after < 1.0 and absf(sim.lateral_velocity) < 0.1, "o empurrão se esgota")
	assert_true(absf(sim.wobble_angle()) < 0.01, "o balanço some")


func test_stagger_dulls_the_steering() -> void:
	var steady := _new_sim()
	var dazed := _new_sim()
	steady.speed = 30.0
	dazed.speed = 30.0
	dazed.apply_impact(0.0, 0.2, 1.0)
	_run(steady, BikeIntent.new(0.0, 0.0, 1.0), 0.5)
	_run(dazed, BikeIntent.new(0.0, 0.0, 1.0), 0.5)
	assert_true(dazed.heading < steady.heading * 0.5, "desequilibrada quase não vira (%.3f vs %.3f)" % [dazed.heading, steady.heading])


func test_impact_can_cost_speed() -> void:
	var sim := _new_sim()
	sim.speed = 30.0
	sim.apply_impact(0.0, 0.0, 0.0, 0.5)
	assert_almost_eq(sim.speed, 15.0, 0.001)
