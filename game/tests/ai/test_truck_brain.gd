extends "res://tests/test_case.gd"
## ADR-116: o Blindado derrapa, bate no muro de propósito, fecha a pista e espreme, sempre com aviso e saída.

const TruckBoss := preload("res://src/vehicle/truck_boss.gd")
const JoustReferee := preload("res://src/joust/joust_referee.gd")
const BIKE_STATS := preload("res://src/vehicle/bike_stats_default.tres")
const DT := 1.0 / 60.0

const M := TruckBrain.Move


func _sim(track: RingTrack, s: float, x: float, dir: int, speed: float) -> BikeSim:
	var stats: BikeStats = BIKE_STATS.duplicate()
	if dir < 0 or speed > 40.0:
		stats = TruckBoss.truck_stats(stats)
	var sim := BikeSim.new(stats, track)
	sim.s = s
	sim.x = x
	sim.direction = dir
	sim.speed = speed
	return sim


func _brain(track: RingTrack, target: BikeSim, s: float, x: float, dir: int, seed_value: int = 3) -> TruckBrain:
	var sim := _sim(track, s, x, dir, 40.0)
	sim.stats = TruckBoss.truck_stats(BIKE_STATS)
	return TruckBrain.new(sim, target, JoustRules.new(), seed_value)


func _step(b: TruckBrain) -> void:
	b.me.step(b.think(DT), DT)


func test_he_bashes_walls_on_purpose() -> void:
	var track := RingTrack.new()
	var target := _sim(track, 0.0, 0.0, 1, 0.0)
	var b := _brain(track, target, track.length() * 0.5, 2.0, -1)
	b._start_sway()
	for i in 150:
		_step(b)
	assert_eq(b.bashes, 1, "encostou de propósito")
	assert_eq(b.move, M.RIDE, "e voltou para a pista")


## Meia-volta de corpo inteiro: inverte o sentido sem a frente saltar de um lado para o outro.
func test_handbrake_turn_reverses_without_a_jump() -> void:
	var track := RingTrack.new()
	var target := _sim(track, 300.0, 0.0, 1, 30.0)
	var b := _brain(track, target, 100.0, 0.0, -1)
	b._start_spin()
	var nose := b.me.pose().basis.z
	var most := 0.0
	var time := 0.0
	while b.move == M.SPIN and time < 6.0:
		_step(b)
		time += DT
		most = maxf(most, nose.angle_to(b.me.pose().basis.z))
		nose = b.me.pose().basis.z
	assert_eq(b.me.direction, 1, "saiu no outro sentido")
	assert_true(time < 3.0, "em menos de 3 s (%.1f)" % time)
	assert_true(most < 0.15, "girando sem salto (%.2f rad num quadro)" % most)


func test_broadside_closes_the_lane_but_leaves_the_ends() -> void:
	var track := RingTrack.new()
	var ref := JoustReferee.new()
	ref.rules = JoustRules.new()
	var root := (Engine.get_main_loop() as SceneTree).root
	var bikes := []
	for x: float in [0.0, 3.0, 8.5]:
		var d := Node3D.new()
		d.set_script(preload("res://tests/vehicle/test_truck_boss.gd").Dummy)
		d.sim = _sim(track, 40.0, x, 1, 30.0)
		root.add_child(d)
		ref.add_fighter(d, Color.RED)
		bikes.append(d)
	var t: Node3D = TruckBoss.new()
	t.server_side = true
	t.setup(track, BIKE_STATS, bikes[0].sim, ref.rules, 40.0, 0.0, -1, {}, 3)
	root.add_child(t)
	ref.add_fighter(t, Color.BLUE)
	var truck: JoustReferee.Fighter = ref.fighters[3]
	assert_false(JoustReferee.hull_touches(truck, ref.fighters[1]), "de frente, a 3 m de lado passa")
	t.sim.slip = TruckBrain.BROADSIDE_SLIP
	assert_true(JoustReferee.hull_touches(truck, ref.fighters[1]), "atravessado, não")
	assert_false(JoustReferee.hull_touches(truck, ref.fighters[2]), "a ponta fica livre")
	for n: Node in bikes + [t]:
		n.free()
	ref.free()


## O aviso vem à sua frente. Quem segue reto leva; quem freia o vê bater no muro e ficar zonzo.
func test_squeeze_is_announced_and_braking_dodges_it() -> void:
	for brakes: bool in [false, true]:
		var track := RingTrack.new()
		var target := _sim(track, 100.0, -3.0, 1, 34.0)
		var b := _brain(track, target, 80.0, 3.0, 1)
		b.me.speed = 40.0
		b._spin_wait = 0.0
		b._to(M.CHASE)
		var touched := false
		var warned := 0.0
		var ahead := 0.0
		var stunned := false
		for i in 60 * 9:
			_step(b)
			var slow := brakes and b.move in [M.WINDUP, M.LUNGE]
			target.speed = move_toward(target.speed, 12.0 if slow else 34.0, 30.0 * DT)
			target.s = track.wrap_s(target.s + target.speed * DT)
			if b.move == M.WINDUP:
				warned += DT
				ahead = -RivalBrain.along_distance(b.me, target)
			if b.move == M.LUNGE:
				var at := b.me.pose().affine_inverse() * target.world_position()
				touched = touched or (absf(at.x) < TruckBoss.HULL.x + 0.55 and absf(at.z) < TruckBoss.HULL.y + 0.85)
			if b.move == M.STUN:
				stunned = true
				assert_true(b.exposed() > 1.0, "zonzo, leva mais")
				break
		assert_true(warned > 0.6, "avisa antes (%.1f s)" % warned)
		assert_true(ahead > 2.0, "onde dá para ver (%.1f m à frente)" % ahead)
		assert_true(stunned, "acaba no muro")
		assert_eq(touched, not brakes, "freou: %s" % brakes)


func test_he_stays_off_the_open_edge_of_the_serra() -> void:
	var track := SerraTrack.new()
	var target := _sim(track, 0.0, 0.0, 1, 0.0)
	for k in 20:
		var b := _brain(track, target, track.length() * k / 20.0, -3.0, -1)
		b._start_sway()
		assert_true(b.has_wall(b.side), "só encosta onde há muro")
