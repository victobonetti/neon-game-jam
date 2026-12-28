extends "res://tests/test_case.gd"
## ADR-182: a moto sem rodas. WASD em relação à mira, esquiva com carga e um instante intocável, e os bots com a
## mesma física: contornam, cruzam sem curva e esquivam.

const JoustReferee := preload("res://src/joust/joust_referee.gd")
const RivalBike := preload("res://src/vehicle/rival_bike.gd")
const DT := 1.0 / 60.0


class Dummy extends Node3D:
	var sim: BikeSim
	var lance_state := LanceState.new()


func _bike(track: RingTrack = null) -> BikeSim:
	var sim := BikeSim.new(BikeStats.new(), track if track != null else RingTrack.new())
	sim.s = 100.0
	sim.follow = 0.0
	sim.float_on()
	return sim


func _go(sim: BikeSim, stick: Vector2, seconds: float) -> void:
	for i in roundi(seconds / DT):
		sim.step(BikeIntent.new(maxf(0.0, stick.y), maxf(0.0, -stick.y), stick.x), DT)


## Cada tecla leva a moto para o lado dela, e a mira não sai do lugar.
func test_the_stick_moves_and_the_aim_stays() -> void:
	for way: Vector2 in [Vector2(0, 1), Vector2(0, -1), Vector2(1, 0), Vector2(-1, 0), Vector2(1, 1).normalized()]:
		var sim := _bike(RingTrack.new(90.0, 40.0, 0.0, 0.0))
		var from := sim.world_position()
		var look := sim.aim
		var right := look.cross(Vector3.UP)
		_go(sim, way, 0.6)
		var went := (sim.world_position() - from).normalized()
		assert_true(went.dot(look * way.y + right * way.x) > 0.93, "%s: foi para %s" % [way, went])
		assert_true(sim.aim.angle_to(look) < 0.02, "%s: continua olhando para o mesmo lugar" % way)
		if way.y >= 0.0:
			assert_true(sim.hull_vector().dot(went) > 0.9, "%s: a moto vira para onde anda" % way)
		else:
			assert_true(sim.hull_vector().dot(look) > 0.98, "de ré ela só recua")
		sim.square_up()
		_go(sim, way, 0.2)
		assert_true(sim.hull_vector().dot(look) > 0.98, "%s: atacou, volta para a mira" % way)


func test_turning_the_aim_does_not_turn_the_ride() -> void:
	var sim := _bike(RingTrack.new(90.0, 40.0, 0.0, 0.0))
	_go(sim, Vector2(0, 1), 1.0)
	var going := sim.forward_vector()
	sim.turn_aim(0.8)
	assert_true(sim.forward_vector().angle_to(going) < 0.01, "o embalo fica")
	assert_true(sim.hull_vector().angle_to(going) < 0.05, "e a moto também")
	assert_almost_eq(sim.aim.angle_to(going), 0.8, 0.05, "a mira vira")


## Segurar em frente ganha embalo aos poucos; a esquiva para a frente dá um impulso que passa.
func test_rush_and_surge() -> void:
	var sim := _bike(RingTrack.new(90.0, 4000.0, 0.0, 0.0))
	_go(sim, Vector2(0, 1), 1.0)
	var early := sim.speed
	assert_true(early > sim.stats.max_speed * 0.85, "arranca: %.1f" % early)
	_go(sim, Vector2(0, 1), 3.0)
	assert_true(sim.speed > sim.stats.max_speed * 1.1, "embala: %.1f" % sim.speed)
	var slow := _bike(RingTrack.new(90.0, 4000.0, 0.0, 0.0))
	_go(slow, Vector2(0, 1), 0.3)
	var before := slow.speed
	_dash(slow, Vector2(0, 1))
	assert_true(slow.speed > before + 8.0, "impulso: %.1f → %.1f" % [before, slow.speed])
	_dash(sim, Vector2(1, 0))
	assert_eq(sim.surge, 0.0, "para o lado não")


func test_let_go_and_it_stops() -> void:
	var sim := _bike()
	_go(sim, Vector2(-1, 0), 0.3)
	assert_true(sim.speed > 15.0, "%.1f m/s" % sim.speed)
	_go(sim, Vector2.ZERO, 1.2)
	assert_true(sim.speed < 1.5, "%.1f m/s" % sim.speed)


func _dash(sim: BikeSim, stick: Vector2) -> void:
	var i := BikeIntent.new(maxf(0.0, stick.y), maxf(0.0, -stick.y), stick.x)
	i.dash = true
	sim.step(i, DT)


## Vai para o lado apertado; sem nada, para a frente. Uma a cada 3 s.
func test_dash_goes_where_you_push_and_recharges() -> void:
	for way: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2(-1, 0), Vector2(0, -1)]:
		var sim := _bike()
		var from := sim.world_position()
		var push := sim.aim if way == Vector2.ZERO else sim.aim * way.y + sim.aim.cross(Vector3.UP) * way.x
		_dash(sim, way)
		assert_true(sim.events.has(&"dash") and sim.untouchable(), "saiu, e nada a acerta")
		_go(sim, Vector2.ZERO, sim.stats.dash_time)
		var went := sim.world_position() - from
		assert_true(went.normalized().dot(push) > 0.95 and went.length() > 5.0, "%s: %.1f m" % [way, went.length()])
		_go(sim, Vector2.ZERO, 0.2)
		assert_false(sim.untouchable(), "só por um instante")
		_dash(sim, way)
		assert_false(sim.events.has(&"dash"), "ainda carregando")
		_go(sim, Vector2.ZERO, 2.7)
		_dash(sim, way)
		assert_true(sim.events.has(&"dash"), "carregada em 3 s")


## A mesma lança que acerta quem está parado atravessa quem esquivou.
func test_dash_goes_through_a_lance() -> void:
	assert_eq(_lance_hits(false), 1)
	assert_eq(_lance_hits(true), 0)


func _lance_hits(dodge: bool) -> int:
	var track := RingTrack.new(90.0, 40.0, 0.0, 0.0)
	var ref := JoustReferee.new()
	ref.rules = JoustRules.new()
	var both := []
	for i in 2:
		var d := Dummy.new()
		d.sim = BikeSim.new(BikeStats.new(), track)
		d.sim.s = 20.0 + 9.0 * i
		d.sim.x = 0.0 if i == 0 else -ref.rules.ideal_distance
		d.sim.direction = 1 - 2 * i
		d.sim.float_on()
		ref.add_fighter(d, Color.RED)
		both.append(d)
	both[0].sim.speed = 40.0
	both[0].lance_state.lowered = 1.0
	var hits := [0]
	ref.struck.connect(func(a: int, _d: int, _r: Object, _p: Vector3) -> void: hits[0] += int(a == 0))
	for i in 30:
		both[0].lance_state.step(true, false, DT, ref.rules)
		both[0].sim.step(BikeIntent.new(1.0), DT)
		if dodge:
			both[1].sim.dodge = 0.2
		ref.step(DT)
	for n: Node in both + [ref]:
		n.free()
	return hits[0]


## Motos longe uma da outra não se chocam, estejam olhando para onde estiverem.
func test_looking_sideways_is_not_touching() -> void:
	var ref := JoustReferee.new()
	ref.rules = JoustRules.new()
	var track := RingTrack.new()
	var both := []
	for i in 2:
		var d := Dummy.new()
		d.sim = BikeSim.new(BikeStats.new(), track)
		d.sim.s = 40.0 + 60.0 * i
		d.sim.float_on()
		d.sim.turn_aim(PI * 0.5)
		ref.add_fighter(d, Color.RED)
		both.append(d)
	var hits := [0]
	ref.collided.connect(func(_a: int, _b: int, _p: Vector3) -> void: hits[0] += 1)
	for i in 10:
		ref.step(DT)
	assert_eq(hits[0], 0)
	for n: Node in both + [ref]:
		n.free()


# --- Bots ----------------------------------------------------------------------------------------

## Um rival contra quem anda de `stick`, sempre de olho nele. Devolve o que ele fez em `seconds`.
func _duel(stick: Vector2, seconds: float, setup: Callable = Callable()) -> Dictionary:
	var track := RingTrack.new()
	var me := _bike(track)
	var foe: Node3D = RivalBike.new()
	foe.server_side = true
	foe.setup(track, BikeStats.new(), me, JoustRules.new(), 190.0, 0.0, -1, {}, 5)
	if setup.is_valid():
		setup.call(foe)
	var out := {"passes": 0, "side": 0.0, "dash": 0, "shots": 0, "edge": 0.0, "watch": 0.0}
	foe.connect("fired", func(_o: Vector3, _d: Vector3) -> void: out.shots += 1)
	var near := false
	for i in roundi(seconds / DT):
		var gap := me.gap_to(foe.sim)
		me.turn_aim(clampf(me.aim.signed_angle_to(FloatPilot.world(me, gap).normalized(), Vector3.UP), -0.1, 0.1))
		_go(me, stick, DT)
		foe._physics_process(DT)
		if gap.length() < 8.0 and not near:
			out.passes += 1
		near = gap.length() < (14.0 if near else 8.0)
		if gap.length() < 60.0:
			out.watch += DT
			out.side += DT * absf(foe.sim.course().normalized().dot(FloatPilot.right(gap.normalized())))
		out.dash += int(foe.sim.events.has(&"dash"))
		out.edge = maxf(out.edge, absf(foe.sim.x))
	foe.free()
	return out


func test_rivals_cross_come_back_and_go_around() -> void:
	for stick: Vector2 in [Vector2.ZERO, Vector2(0, 1), Vector2(1, 0)]:
		var d := _duel(stick, 40.0)
		assert_true(d.passes >= 3, "%s: volta sempre (%d)" % [stick, d.passes])
		assert_true(d.side / d.watch > 0.3, "%s: anda de lado em volta de você (%.2f)" % [stick, d.side / d.watch])
		assert_true(d.edge < RingTrack.new().half_width, "%s: sem cair da pista (%.1f)" % [stick, d.edge])


func test_rivals_dodge_when_watched_and_shoot_going_around() -> void:
	assert_eq(_duel(Vector2.ZERO, 30.0).dash, 0, "sem leitura, não esquiva")
	assert_true(_duel(Vector2.ZERO, 30.0, func(f: Node3D) -> void: f.brain.dodge_chance = 0.6).dash >= 2)
	assert_true(_duel(Vector2.ZERO, 30.0, func(f: Node3D) -> void: f.arm_gun(2.0)).shots >= 5)


# --- O que já valia ------------------------------------------------------------------------------

func test_the_curve_setting_goes_around() -> void:
	var was := ViewMode.curve
	var seen: Array[float] = []
	for i in 3:
		ViewMode.next_curve()
		seen.append(ViewMode.follow())
	assert_eq(ViewMode.curve, was)
	seen.sort()
	assert_eq(seen, [0.0, 0.5, 1.0] as Array[float])


## Segurar gasta a carga aos poucos; acabou, só liga de novo quem soltar, e a esquiva espera encher.
func test_holding_burns_the_charge_little_by_little() -> void:
	var sim := _bike(RingTrack.new(90.0, 4000.0, 0.0, 0.0))
	var i := BikeIntent.new(1.0, 0.0, 0.0)
	i.burst = true
	for k in roundi(sim.stats.burst_time * 0.5 / DT):
		sim.step(i, DT)
	assert_almost_eq(sim.dash_ready(), 0.5, 0.02, "na metade do tempo, metade da carga")
	assert_true(sim.bursting and not sim.untouchable(), "corre, mas pode ser atingida")
	for k in roundi(sim.stats.burst_time * 0.48 / DT):
		sim.step(i, DT)
	assert_true(sim.speed > sim.stats.max_speed * 1.25, "%.1f m/s" % sim.speed)
	for k in roundi(1.0 / DT):
		sim.step(i, DT)
	assert_false(sim.bursting, "acabou, e segurar não religa")
	_dash(sim, Vector2(0, 1))
	assert_false(sim.events.has(&"dash"), "sem carga cheia não esquiva")
	_go(sim, Vector2.ZERO, sim.stats.dash_wait)
	_dash(sim, Vector2(0, 1))
	assert_true(sim.events.has(&"dash"))


## Câmera solta (ADR-185): girar a mira e atacar não mexem no casco, e todo lado é a frente dele.
func test_free_hull_ignores_the_aim() -> void:
	var sim := _bike(RingTrack.new(90.0, 4000.0, 0.0, 0.0))
	sim.free_hull = true
	var way := sim.hull_vector()
	for k in 60:
		sim.turn_aim(0.05)
		sim.square_up()
		sim.step(BikeIntent.new(), DT)
	assert_true(sim.hull_vector().angle_to(way) < 0.02, "parada, continua para onde estava")
	assert_true(sim.aim.angle_to(way) > 2.5)
	sim.square_up()
	_go(sim, Vector2(0, -1), 1.5)
	assert_true(sim.hull_vector().dot(sim.aim) < -0.98, "S: vira de frente para a câmera")
	assert_true(sim.speed > sim.stats.max_speed * 0.85, "e anda tão depressa quanto para a frente")
