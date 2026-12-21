extends "res://tests/test_case.gd"
## ADR-52: salto da represa — geometria do desvio, física do salto e os casos de exceção.

const DT := 1.0 / 120.0


func _sim(track: SerraTrack, s: float, x: float, speed: float, direction: int = 1) -> BikeSim:
	var sim := BikeSim.new(BikeStats.new(), track)
	sim.s = s
	sim.x = x
	sim.speed = speed
	sim.direction = direction
	return sim


## Roda até sair do desvio (ou afundar) e devolve os eventos vistos, na ordem.
func _ride(sim: BikeSim, throttle: float, max_ticks: int = 1500) -> Array[StringName]:
	var seen: Array[StringName] = []
	for i in max_ticks:
		sim.step(BikeIntent.new(throttle), DT)
		for e in sim.events:
			seen.append(e)
		if seen.has(&"route_out") or seen.has(&"splash"):
			break
	return seen


func test_route_joins_both_straights_and_ramp_is_in_the_center() -> void:
	var track := SerraTrack.new()
	var r := track.ramp
	assert_true(r.to_world(0.0, 1.0).distance_to(track.to_world(r.dam_s(), 1.0 + SerraRamp.INNER_X)) < 0.01, "encosta na barragem")
	assert_true(r.to_world(r.length(), 1.0).distance_to(track.to_world(r.slope_s(), 1.0 + SerraRamp.INNER_X)) < 0.01, "encosta na encosta")
	assert_true(r.tangent(0.0).dot(track.tangent(r.dam_s())) > 0.999, "sai na direção da pista")
	assert_true(r.tangent(r.length()).dot(track.tangent(r.slope_s())) > 0.999, "entra na direção da pista")
	var gap_mid := r.to_world((r.lip_u(1) + r.lip_u(-1)) * 0.5, 0.0)
	assert_true(Vector2(gap_mid.x, gap_mid.z).length() < 0.5, "o vão fica no centro do mapa (%s)" % gap_mid)
	assert_false(r.has_surface((r.lip_u(1) + r.lip_u(-1)) * 0.5), "vão sem chão")
	for u: float in [3.0, 20.0, 40.0, 70.0, 90.0]:
		var p := r.to_world(u, 2.0)
		var q := r.project(p)
		assert_almost_eq(q.x, u, 0.01, "u de volta (%s)" % u)
		assert_almost_eq(q.y, 2.0, 0.01, "w de volta (%s)" % u)


func test_fast_rider_in_the_inner_lane_jumps_and_lands_on_the_other_side() -> void:
	var track := SerraTrack.new()
	var sim := _sim(track, track.ramp.dam_s() - 5.0, -8.0, 50.0)
	var seen := _ride(sim, 1.0)
	assert_true(seen.has(&"route_in"), "entrou no desvio")
	assert_true(seen.has(&"scrub"), "chegou rápido demais e a curva segurou")
	assert_true(seen.has(&"launch"), "decolou")
	assert_true(seen.has(&"land"), "pousou limpo: %s" % [seen])
	assert_false(seen.has(&"splash"), "não caiu")
	assert_true(seen.has(&"route_out"), "voltou à pista")
	assert_eq(sim.mode, BikeSim.Mode.TRACK, "na pista")
	assert_eq(track.section_at(sim.s), 2, "do outro lado: reta da encosta")
	assert_eq(sim.direction, 1, "seguindo no mesmo sentido")


func test_outer_lane_never_takes_the_ramp() -> void:
	var track := SerraTrack.new()
	var sim := _sim(track, track.ramp.dam_s() - 5.0, 0.0, 40.0)
	for i in 240:
		sim.step(BikeIntent.new(1.0), DT)
		assert_eq(sim.mode, BikeSim.Mode.TRACK, "faixa de fora segue na pista")
	var wrong_way := _sim(track, track.ramp.dam_s() + 5.0, -8.0, 40.0, -1)
	for i in 240:
		wrong_way.step(BikeIntent.new(1.0), DT)
		assert_eq(wrong_way.mode, BikeSim.Mode.TRACK, "contramão não entra pela barragem")


func test_reverse_direction_jumps_from_the_slope_to_the_dam() -> void:
	var track := SerraTrack.new()
	var sim := _sim(track, track.ramp.slope_s() + 5.0, -8.0, 45.0, -1)
	var seen := _ride(sim, 1.0)
	assert_true(seen.has(&"launch") and seen.has(&"land"), "saltou e pousou: %s" % [seen])
	assert_true(sim.direction == -1 and track.on_dam(sim.s), "saiu na barragem, na contramão")


func test_too_slow_falls_in_the_lake_then_respawns() -> void:
	var track := SerraTrack.new()
	var sim := _sim(track, track.ramp.dam_s() - 1.0, -8.0, 15.0)
	var seen := _ride(sim, 0.0)
	assert_true(seen.has(&"launch"), "saiu da rampa")
	assert_true(seen.has(&"splash"), "devagar não cruza o vão: %s" % [seen])
	assert_eq(sim.mode, BikeSim.Mode.SUNK, "afundada")
	for i in int(BikeSim.SINK_TIME / DT) + 2:
		sim.step(BikeIntent.new(), DT)
	assert_eq(sim.mode, BikeSim.Mode.TRACK, "volta à pista depois de afundar")
	assert_eq(track.section_at(sim.s), 2, "volta na saída do desvio")
	var dead := _sim(track, track.ramp.dam_s() - 1.0, -8.0, 15.0)
	dead.respawn = false
	_ride(dead, 0.0)
	for i in int(BikeSim.SINK_TIME / DT) + 2:
		dead.step(BikeIntent.new(), DT)
	assert_eq(dead.mode, BikeSim.Mode.SUNK, "moto sem piloto fica no fundo")


func test_minimum_jump_speed_matches_the_constant() -> void:
	var track := SerraTrack.new()
	var r := track.ramp
	for v: float in [SerraRamp.MIN_JUMP_SPEED - 1.0, SerraRamp.MIN_JUMP_SPEED + 1.0, SerraRamp.MAX_SPEED]:
		var sim := _sim(track, track.ramp.dam_s() + 1.0, -8.0, v)
		sim.mode = BikeSim.Mode.ROUTE
		sim.route_u = r.lip_u(1) - 0.05
		sim.route_w = 0.0
		sim.route_dir = 1
		sim.speed = v
		var seen := _ride(sim, 0.0, 600)
		var crossed := not seen.has(&"splash")
		assert_eq(crossed, v >= SerraRamp.MIN_JUMP_SPEED, "a %.1f m/s %s" % [v, "cruza" if crossed else "cai"])


func test_off_track_pose_and_coords_are_sane() -> void:
	var track := SerraTrack.new()
	var sim := _sim(track, track.ramp.dam_s() - 5.0, -8.0, 30.0)
	var max_y := 0.0
	for i in 400:
		sim.step(BikeIntent.new(1.0), DT)
		var p := sim.pose().origin
		max_y = maxf(max_y, p.y)
		assert_true(is_finite(sim.s) and is_finite(sim.x), "s e x sempre válidos")
		if sim.mode == BikeSim.Mode.AIR:
			assert_true(sim.x < -track.half_width, "no ar, longe de quem está na pista (x=%.1f)" % sim.x)
	assert_true(max_y > SerraRamp.LIP_HEIGHT, "subiu acima da boca (%.2f m)" % max_y)
