extends "res://tests/test_case.gd"
## ADR-62: miolo livre da Serra — borda de dentro aberta, platô de neve, fenda com cristas de
## salto naturais, queda do mapa com volta à pista.

const DT := 1.0 / 120.0


func _sim(track: SerraTrack, s: float, x: float, speed: float, direction: int = 1) -> BikeSim:
	var sim := BikeSim.new(BikeStats.new(), track)
	sim.s = s
	sim.x = x
	sim.speed = speed
	sim.direction = direction
	return sim


## Moto já solta no platô, no ponto (x, z), com rumo `yaw` (0 = −z).
func _field_sim(track: SerraTrack, x: float, z: float, yaw: float, speed: float) -> BikeSim:
	var sim := _sim(track, 0.0, 0.0, speed)
	sim.mode = BikeSim.Mode.FIELD
	sim.field_pos = Vector3(x, track.field.height(x, z), z)
	sim.yaw = yaw
	sim.safe_s = 30.0
	sim.safe_x = -6.0
	sim._surface_vy = NAN
	return sim


func _ride(sim: BikeSim, intent: BikeIntent, ticks: int, stop_on: Array[StringName] = []) -> Array[StringName]:
	var seen: Array[StringName] = []
	for i in ticks:
		sim.step(intent, DT)
		for e in sim.events:
			seen.append(e)
			if stop_on.has(e):
				return seen
	return seen


func test_terrain_meets_the_track_and_gorge_crosses_the_middle() -> void:
	var track := SerraTrack.new()
	var f := track.field
	var edge := track.to_world(30.0, -track.half_width)
	assert_almost_eq(f.height(edge.x, edge.z), 0.0, 0.01, "neve encosta na borda da pista na mesma altura")
	assert_false(f.solid(0.0, f.center_z(0.0)), "fenda no meio do platô")
	assert_true(f.solid(0.0, 40.0) and f.solid(0.0, -40.0), "chão dos dois lados")
	var lip := f.center_z(0.0) + f.half_gap(0.0) + 0.01
	assert_true(f.height(0.0, lip) > SerraField.LIP * 0.8, "crista alta na boca (%.2f m)" % f.height(0.0, lip))
	assert_true(f.contains(Vector3(0.0, 0.0, 60.0)), "o miolo é platô")
	assert_false(f.contains(track.to_world(30.0, 0.0)), "a pista não é platô")


func test_inner_edge_is_open() -> void:
	var track := SerraTrack.new()
	var sim := _sim(track, 20.0, -10.0, 20.0)
	sim.heading = -0.5
	var seen := _ride(sim, BikeIntent.new(0.5), 240, [&"field_in"])
	assert_true(seen.has(&"field_in"), "saiu da pista pela borda de dentro, sem muro")
	assert_eq(sim.mode, BikeSim.Mode.FIELD, "solta no platô")
	assert_true(track.field.contains(sim.world_position() + track.outward(sim.s) * -0.01), "está do lado de dentro")


func test_only_the_gorge_mouth_is_guarded() -> void:
	var track := SerraTrack.new()
	var mouth := track.project(Vector3(track.radius, 0.0, track.field.center_z(track.radius - track.half_width))).x
	assert_true(track.field.guarded(mouth), "mureta na boca da fenda")
	assert_false(track.field.guarded(track.straight + 30.0), "grampo norte aberto (ADR-90)")
	assert_false(track.field.guarded(20.0), "resto da reta aberto")
	var sim := _sim(track, mouth - 1.0, -10.0, 20.0)
	sim.heading = -0.5
	var seen := _ride(sim, BikeIntent.new(0.5), 24)  # até o fim da mureta
	assert_false(seen.has(&"field_in"), "não cai da pista na fenda")
	assert_eq(sim.mode, BikeSim.Mode.TRACK)


func test_steering_is_free_on_the_snow() -> void:
	var track := SerraTrack.new()
	var sim := _field_sim(track, 0.0, 60.0, 0.0, 15.0)
	var most := 0.0
	for i in 8:
		_ride(sim, BikeIntent.new(0.4, 0.0, 1.0), 30)
		most = maxf(most, absf(wrapf(sim.yaw, -PI, PI)))
	assert_true(most > 1.5, "virou mais de 90° sem limite de rumo (%.2f)" % most)
	var fast := _field_sim(track, 0.0, 110.0, 0.0, 55.0)
	_ride(fast, BikeIntent.new(1.0), 120)
	assert_true(fast.speed < 50.0, "a neve segura quem entra rápido (%.1f m/s)" % fast.speed)


func test_back_to_track_from_the_field() -> void:
	var track := SerraTrack.new()
	var sim := _field_sim(track, 20.0, 60.0, PI * 0.35, 18.0)
	var seen := _ride(sim, BikeIntent.new(0.5), 240, [&"field_out"])
	assert_true(seen.has(&"field_out"), "voltou à pista")
	assert_eq(sim.mode, BikeSim.Mode.TRACK)
	assert_true(absf(sim.x) <= track.half_width, "dentro da pista")


func test_crest_launches_over_the_gorge_at_speed() -> void:
	var track := SerraTrack.new()
	var f := track.field
	for v: float in [16.0, 27.0, 36.0]:
		var z := f.center_z(10.0) + f.half_gap(10.0) + SerraField.RUN + 6.0
		var sim := _field_sim(track, 10.0, z, 0.0, v)
		var seen := _ride(sim, BikeIntent.new(0.6), 600, [&"land", &"hard_land", &"crooked_land", &"fall"])
		assert_true(seen.has(&"launch"), "decolou na crista a %.0f m/s" % v)
		assert_false(seen.has(&"fall"), "cruzou a fenda a %.0f m/s: %s" % [v, seen])
		assert_eq(sim.mode, BikeSim.Mode.FIELD, "pousou na neve")
		assert_eq(f.bank_side(sim.field_pos.x, sim.field_pos.z), -1, "do outro lado")


func test_slow_rider_falls_and_comes_back_to_the_track() -> void:
	var track := SerraTrack.new()
	var f := track.field
	var z := f.center_z(10.0) + f.half_gap(10.0) + 4.0
	var sim := _field_sim(track, 10.0, z, 0.0, 10.0)
	var seen := _ride(sim, BikeIntent.new(0.0), 400, [&"fall"])
	assert_true(seen.has(&"fall"), "devagar cai na fenda: %s" % [seen])
	assert_eq(sim.mode, BikeSim.Mode.FALLEN)
	assert_true(sim.untouchable(), "caindo ninguém acerta")
	seen = _ride(sim, BikeIntent.new(0.0), int(BikeSim.FALL_TIME / DT) + 5, [&"respawn"])
	assert_true(seen.has(&"respawn"), "voltou")
	assert_eq(sim.mode, BikeSim.Mode.TRACK, "na pista")
	assert_true(sim.world_position().distance_to(sim.fall_point) < 60.0, "no trecho mais perto da queda")
	assert_true(sim.ghost > 0.0 and sim.untouchable(), "imune piscando logo depois de voltar")
	var dead := _field_sim(track, 10.0, z, 0.0, 10.0)
	dead.respawn = false
	_ride(dead, BikeIntent.new(0.0), 900)
	assert_eq(dead.mode, BikeSim.Mode.FALLEN, "moto sem piloto não volta")


func test_leaving_track_then_falling_returns_where_it_left() -> void:
	var track := SerraTrack.new()
	var sim := _sim(track, 62.0, -10.0, 12.0)
	sim.heading = -0.5
	var seen: Array[StringName] = []
	for i in 1500:
		# Vira para dentro até sair da pista; no platô segue reto, devagar, para a fenda.
		var steer := -1.0 if sim.mode == BikeSim.Mode.TRACK else 0.0
		sim.step(BikeIntent.new(0.3 if sim.speed < 10.0 else 0.0, 0.0, steer), DT)
		seen.append_array(sim.events)
		if seen.has(&"fall"):
			break
	assert_true(seen.has(&"field_in") and seen.has(&"fall"), "saiu da pista e caiu na fenda: %s" % [seen])
	_ride(sim, BikeIntent.new(0.0), int(BikeSim.FALL_TIME / DT) + 5)
	assert_eq(sim.mode, BikeSim.Mode.TRACK)
	assert_true(absf(sim.s - track.project(sim.fall_point).x) < 6.0, "voltou perto de onde caiu (s = %.1f)" % sim.s)
	assert_true(sim.x > -track.half_width + 2.0, "longe da borda")


func test_fall_rules_hit_the_machine() -> void:
	var rules := JoustRules.new()
	assert_true(rules.fall_machine > 0.0, "cair custa moto")
	assert_eq(rules.fall_rider, 0.0, "o piloto volta inteiro")


func test_ai_that_wants_to_jump_leaves_the_track_and_crosses() -> void:
	var track := SerraTrack.new()
	var me := _sim(track, track.length() - 60.0, 0.0, 30.0)
	var target := _sim(track, 160.0, 0.0, 0.0, -1)
	var brain := RivalBrain.new(me, target, JoustRules.new())
	brain.jump_chance = 1.0
	var seen: Array[StringName] = []
	for i in 900:
		me.step(brain.think(DT), DT)
		for e in me.events:
			seen.append(e)
		if seen.has(&"fall") or (seen.has(&"launch") and (seen.has(&"land") or seen.has(&"hard_land"))):
			break
	assert_true(seen.has(&"field_in"), "saiu para o platô: %s" % [seen])
	assert_true(seen.has(&"launch"), "subiu a crista")
	assert_false(seen.has(&"fall"), "cruzou")


## ADR-90: andando solto por todo o mapa, a moto nunca salta de lugar nem gira de uma vez.
func test_no_teleports_anywhere() -> void:
	var stats: BikeStats = load("res://src/vehicle/bike_stats_default.tres")
	var rng := RandomNumberGenerator.new()
	for run in 12:
		rng.seed = run
		var track := SerraTrack.new()
		var sim := BikeSim.new(stats, track)
		sim.s = rng.randf() * track.length()
		sim.speed = 20.0
		sim.direction = 1 if run % 2 else -1
		var steer := 0.0
		var pos := sim.world_position()
		var fwd := sim.forward_vector()
		for i in 120 * 20:
			if i % 50 == 0:
				steer = rng.randf_range(-1.0, 1.0) if rng.randf() < 0.5 else 0.0
				if sim.mode == BikeSim.Mode.TRACK and rng.randf() < 0.5:
					steer = -0.6 * sim.direction
			sim.step(BikeIntent.new(1.0, 0.0, steer), DT)
			if not sim.events.has(&"respawn"):
				var moved := sim.world_position().distance_to(pos)
				assert_true(moved < 75.0 * DT + 0.6, "salto de %.2f m em %s" % [moved, sim.world_position()])
				assert_true(sim.forward_vector().angle_to(fwd) < 0.15, "tranco de rumo em %s" % sim.world_position())
			pos = sim.world_position()
			fwd = sim.forward_vector()


func test_crossing_the_edge_at_speed_keeps_the_wheels_down() -> void:
	var track := SerraTrack.new()
	var sim := _field_sim(track, 10.0, -100.0, 0.0, 36.0)
	var seen := _ride(sim, BikeIntent.new(1.0), 300, [&"field_out"])
	assert_true(seen.has(&"field_out") and not seen.has(&"launch"), "do platô para o grampo norte sem quicar nem bater: %s" % [seen])
	assert_false(sim.hit_wall)
	assert_true(sim.speed > 25.0, "sem perder o embalo")
