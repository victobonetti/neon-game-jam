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


## Quanto mais rápido, mais alto a moto se segura; sem degrau em velocidade nenhuma.
func test_height_follows_speed() -> void:
	var last := 0.0
	for v in 60:
		var a := BikeSim.hold_angle(float(v))
		assert_true(a >= last and (v == 0 or a - last < 0.09), "sem degrau a %d m/s" % v)
		last = a
	assert_almost_eq(BikeSim.hold_angle(BikeSim.WALL_SPEED), PI * 0.5, 0.02, "WALL_SPEED sai da conta")
	for t in _tracks():
		var m := _middle(t)
		var rest: Array[float] = []
		for v: float in [6.0, 14.0, 20.0, 40.0]:
			var sim := _sim(t, v, t.limit_at(m) - 0.8, m)
			for i in 300:
				sim.s = m  # sempre no meio do trecho
				sim.speed = v
				sim.step(BikeIntent.new(), 1.0 / 60.0)
			rest.append(sim.x)
		assert_true(rest[0] < rest[1] and rest[1] < rest[2] and rest[2] < rest[3], "alturas %s" % [rest])


## Tirar a mão ou frear na parede faz descer rolando: nunca solta, nem pula de lugar, nem dói.
func test_losing_speed_rolls_down_gently() -> void:
	for t in _tracks():
		var m := _middle(t) - 8.0
		for brake: float in [0.0, 1.0]:
			var sim := _sim(t, 34.0, t.limit_at(m) - 0.8, m)
			var worst := 0.0
			for i in 240:
				var before := sim.world_position()
				var v := sim.speed
				sim.step(BikeIntent.new(0.0, brake), 1.0 / 60.0)
				worst = maxf(worst, before.distance_to(sim.world_position()) * 60.0 - v * 1.25)
				if sim.mode != BikeSim.Mode.TRACK or not sim.events.is_empty():
					assert_true(false, "caiu: %s" % [sim.events])
					return
			assert_true(worst < 7.0, "desce sem tranco (%.1f m/s)" % worst)
			assert_true(sim.on_wall() < 0.2, "e termina embaixo")


## Uma explosão lá em cima joga na pista, inteira.
func test_a_blast_on_the_wall_lands_on_the_road() -> void:
	for t in _tracks():
		var m := _middle(t) - 10.0
		var sim := _sim(t, 40.0, t.limit_at(m) - 0.8, m)
		sim.blast(Vector3.UP * 2.0)
		for i in 150:
			sim.step(BikeIntent.new(), 1.0 / 60.0)
			if sim.mode == BikeSim.Mode.TRACK:
				break
		assert_true(sim.mode == BikeSim.Mode.TRACK and sim.on_wall() < 0.5 and sim.stagger < 0.1, "pousou (x = %.1f)" % sim.x)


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
