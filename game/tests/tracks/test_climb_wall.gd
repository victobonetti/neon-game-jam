extends "res://tests/test_case.gd"
## Paredes de subir (ADR-172): a forma, a subida, o escorregão, o salto e quem não sobe.

const STATS := preload("res://src/vehicle/bike_stats_default.tres")


func _tracks() -> Array[RingTrack]:
	return [RingTrack.with_walls(), MetroTrack.new()]


func _sim(track: RingTrack, speed: float, x: float, s: float) -> BikeSim:
	var sim := BikeSim.new(STATS, track)
	sim.s = track.wrap_s(s)
	sim.x = x
	sim.speed = speed
	return sim


func _middle(track: RingTrack) -> float:
	return (track.walls[0].x + track.walls[0].y) * 0.5


func test_only_marked_stretches_climb() -> void:
	assert_true(RingTrack.new().walls.is_empty(), "o treino não tem")
	assert_true(SerraTrack.new().walls.is_empty() and BrejoTrack.new().walls.is_empty() and TorcidoTrack.new().walls.is_empty(), "nem os outros mapas, por enquanto")
	for t in _tracks():
		var covered := 0.0
		for w in t.walls:
			covered += w.y - w.x
			assert_eq(t.limit_at(w.x - 1.0), t.half_width, "fora do trecho, a borda de sempre")
			assert_true(t.limit_at((w.x + w.y) * 0.5) > t.half_width + 1.5, "no meio, parede")
		assert_true(covered < t.length() * 0.5, "poucos trechos: %.0f de %.0f m" % [covered, t.length()])


## Sem degraus: nem o lugar nem a inclinação pulam, ao longo da parede e subindo por ela.
func test_the_surface_has_no_steps() -> void:
	for t in _tracks():
		var w := t.walls[0]
		for i in 120:
			var s := lerpf(w.x - 2.0, w.y + 2.0, i / 119.0)
			var x := t.wall_from - 1.0
			while x < t.limit_at(s) - 0.1:
				var a := t.to_world(s, x)
				var b := t.to_world(s, x + 0.1)
				if a.distance_to(b) > 0.14 or t.surface_normal(s, x).angle_to(t.surface_normal(s, x + 0.1)) > 0.12:
					assert_true(false, "degrau em s=%.1f x=%.1f" % [s, x])
					return
				x += 0.1
	assert_true(true, "liso")


func test_a_point_on_the_wall_is_found_back() -> void:
	for t in _tracks():
		var w := t.walls[0]
		var worst := 0.0
		for i in 40:
			var s := lerpf(w.x + t.wall_taper * 0.5, w.y - t.wall_taper * 0.5, i / 39.0)
			for k: float in [0.3, 0.6, 0.9]:
				var x := lerpf(t.wall_from, t.limit_at(s), k)
				var q := t.wall_point(t.to_world(s, x))
				worst = maxf(worst, absf(q.y - x) + absf(q.z))
		assert_true(worst < 0.15, "erro de %.3f" % worst)
		var m := _middle(t)
		var up := t.surface_normal(m, t.limit_at(m) - 1.0)
		assert_true(t.wall_point(t.to_world(m, t.limit_at(m) - 1.0) - up).z < -0.9, "atrás da parede")


func test_fast_bikes_climb_and_come_back_down() -> void:
	for t in _tracks():
		for way: int in [1, -1]:
			var w := t.walls[0]
			var sim := _sim(t, 42.0, t.wall_from - 1.0, w.x - 6.0 if way > 0 else w.y + 6.0)
			sim.direction = way
			var top := 0.0
			for i in 400:
				var inside := t.wall_index(sim.s) >= 0
				sim.step(BikeIntent.new(1.0, 0.0, float(way) if t.lift_at(sim.s) > 0.3 and top < 0.9 else 0.0), 1.0 / 60.0)
				top = maxf(top, sim.on_wall())
				if inside and t.wall_index(sim.s) < 0:
					break
			assert_true(top > 0.9, "subiu (%.2f)" % top)
			assert_true(sim.x <= t.half_width and sim.mode == BikeSim.Mode.TRACK, "voltou à pista")
			assert_true(sim.speed > 40.0, "sem perder o embalo (%.0f)" % sim.speed)


func test_slow_bikes_slide_off() -> void:
	for t in _tracks():
		var m := _middle(t)
		var sim := _sim(t, 12.0, t.limit_at(m) - 0.8, m)
		sim.step(BikeIntent.new(), 1.0 / 60.0)
		assert_true(sim.wall_slip > 0.5, "avisa")
		for i in 60:
			sim.step(BikeIntent.new(), 1.0 / 60.0)
		assert_true(sim.on_wall() < 0.3, "escorregou: %.2f" % sim.on_wall())
		var fast := _sim(t, 40.0, t.limit_at(m) - 0.8, m)
		fast.step(BikeIntent.new(1.0), 1.0 / 60.0)
		assert_eq(fast.wall_slip, 0.0, "rápida, segura")


func test_the_brake_jumps_off_the_wall() -> void:
	for t in _tracks():
		var m := _middle(t) - 10.0
		var sim := _sim(t, 40.0, t.limit_at(m) - 0.8, m)
		sim.step(BikeIntent.new(1.0), 1.0 / 60.0)
		sim.step(BikeIntent.new(0.0, 1.0), 1.0 / 60.0)
		assert_eq(sim.mode, BikeSim.Mode.AIR, "largou a parede")
		var bad := false
		for i in 150:
			sim.step(BikeIntent.new(), 1.0 / 60.0)
			bad = bad or sim.events.has(&"hard_land") or sim.events.has(&"crooked_land")
			if sim.mode == BikeSim.Mode.TRACK:
				break
		assert_true(sim.mode == BikeSim.Mode.TRACK and sim.x < t.wall_from, "pousou na pista (x = %.1f)" % sim.x)
		assert_true(not bad and sim.speed > 33.0, "inteira e com embalo (%.0f)" % sim.speed)


func test_heavy_machines_stay_down() -> void:
	for t in _tracks():
		var sim := _sim(t, 40.0, 2.0, t.walls[0].x)
		sim.climbs = false
		for i in 60:
			sim.step(BikeIntent.new(1.0, 0.0, 1.0), 1.0 / 60.0)
			if sim.on_wall() > 0.0:
				assert_true(false, "subiu")
				return
		assert_true(true, "não sobe")


## O rival vai atrás de quem está lá em cima, e às vezes sobe sozinho.
func test_rivals_follow_you_up() -> void:
	for t in _tracks():
		var w := t.walls[0]
		var me := _sim(t, 42.0, 0.0, w.x + t.wall_taper + 2.0)
		me.x = t.limit_at(me.s) - 0.8
		var foe := _sim(t, 42.0, t.wall_from - 2.0, w.x - 12.0)
		var brain := RivalBrain.new(foe, me, JoustRules.new(), 5)
		var top := 0.0
		for i in 120:
			me.step(BikeIntent.new(1.0), 1.0 / 60.0)
			foe.step(brain.think(1.0 / 60.0), 1.0 / 60.0)
			top = maxf(top, foe.on_wall())
		assert_true(top > 0.6, "subiu atrás (%.2f)" % top)


func test_a_rocket_stops_at_the_wall() -> void:
	var t := MetroTrack.new()
	var m := _middle(t)
	var from := t.flat_to_world(m, 0.0) + Vector3.UP * 1.5
	assert_true(t.blocks(from, t.flat_to_world(m, 5.9) + Vector3.UP * 1.5), "a curva segura")
	assert_true(t.wall_normal(from, t.flat_to_world(m, 5.7) + Vector3.UP * 2.5).dot(t.outward(m)) < -0.9, "e devolve para a pista")


## O servidor aceita quem está no alto da parede, e só até ali.
func test_the_server_accepts_a_bike_on_the_wall() -> void:
	for t in _tracks():
		var m := _middle(t)
		var bike := ServerBike.new()
		bike.setup(t, STATS, JoustRules.new(), PvpRun.new(), [m, t.half_width - 1.0, 1])
		var p := BikeSample.new()
		p.weapon = bike.run.weapons[0]
		p.t = 0.2
		p.s = m
		p.x = 99.0
		p.speed = 40.0
		assert_true(bike.receive(p, 0.2), "foto aceita")
		assert_almost_eq(p.x, t.limit_at(m), 0.001, "no alto da parede, não além")
		bike.free()
