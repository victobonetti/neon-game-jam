extends "res://tests/test_case.gd"
## ADR-120: guidão ágil no contraesterço, derrapagem que ataca e meia-volta (ADR-122).

const JoustReferee := preload("res://src/joust/joust_referee.gd")
const DT := 1.0 / 60.0


class Dummy extends Node3D:
	var sim: BikeSim
	var lance_state := LanceState.new()


## s para a moto deitada à direita ficar deitada à esquerda.
func _flip_time(nimble: bool, speed: float) -> float:
	var sim := BikeSim.new(BikeStats.new(), RingTrack.new())
	sim.nimble = nimble
	for i in 60:
		sim.speed = speed
		sim.step(BikeIntent.new(0.5, 0.0, 1.0), DT)
	for i in 120:
		sim.speed = speed
		sim.x = 0.0
		sim.step(BikeIntent.new(0.5, 0.0, -1.0), DT)
		if sim.lean < -0.2:
			return i * DT
	return INF


func test_countersteer_is_quicker_only_when_on() -> void:
	for speed: float in [30.0, 50.0]:
		var old := _flip_time(false, speed)
		var now := _flip_time(true, speed)
		assert_true(now < old * 0.75, "a %d m/s: %.2f → %.2f s" % [speed, old, now])


## s segurando a direção até apontar 15 graus.
func _turn_in(nimble: bool, speed: float, agility := 1.0) -> float:
	var sim := BikeSim.new(BikeStats.new(), RingTrack.new())
	sim.nimble = nimble
	sim.agility = agility
	for i in 120:
		sim.speed = speed
		sim.step(BikeIntent.new(1.0, 0.0, 1.0), DT)
		if absf(sim.heading) >= deg_to_rad(15.0):
			return i * DT
	return INF


## ADR-125: quem joga entra na curva bem antes, sem estalo, e a sensibilidade muda isso.
func test_the_bike_answers_sooner() -> void:
	for speed: float in [30.0, 45.0, 57.0]:
		var now := _turn_in(true, speed)
		assert_true(now < _turn_in(false, speed) * 0.7 and now > 0.15, "a %d m/s: %.2f s" % [speed, now])
		assert_true(_turn_in(true, speed, ViewMode.AGILITY[2]) < now and _turn_in(true, speed, ViewMode.AGILITY[0]) > now, "sensibilidade")


## Um toque rápido corrige a linha, não atravessa a pista; e a moto endireita sozinha.
func test_a_tap_is_a_small_correction() -> void:
	var sim := BikeSim.new(BikeStats.new(), RingTrack.new(90.0, 40.0, 0.0, 0.0))
	sim.nimble = true
	for i in 90:
		sim.speed = 55.0
		sim.step(BikeIntent.new(1.0, 0.0, 1.0 if i < 6 else 0.0), DT)
	assert_true(absf(sim.x) > 0.3 and absf(sim.x) < 1.2, "%.2f m" % sim.x)
	assert_true(absf(sim.heading) < 0.02)


func test_it_takes_a_while_to_reach_top_speed() -> void:
	var sim := BikeSim.new(BikeStats.new(), RingTrack.new(90.0, 40.0, 0.0, 0.0))
	var t := 0.0
	while sim.speed < 52.0 and t < 15.0:
		sim.step(BikeIntent.new(1.0), DT)
		t += DT
	assert_true(t > 5.0 and t < 7.0, "%.1f s até 90%%" % t)


## [dano na moto do rival, dano em mim, golpes, perfeito] de um encontro com a derrapada já com `age` s.
func _clash(age: float, human := true, seconds := 0.1, speed := 30.0) -> Array:
	var track := RingTrack.new()
	var ref := JoustReferee.new()
	ref.rules = JoustRules.new()
	var root := (Engine.get_main_loop() as SceneTree).root
	root.add_child(ref)
	var both := []
	for i in 2:
		var d := Dummy.new()
		d.sim = BikeSim.new(BikeStats.new(), track)
		d.sim.s = 40.0
		d.sim.x = 0.0 if i == 0 else 1.3  # fora do choque comum, dentro da moto atravessada
		d.sim.speed = speed
		root.add_child(d)
		ref.add_fighter(d, Color.RED)
		both.append(d)
	ref.fighters[0].aim_help = human
	var seen := [0, false]
	ref.slid.connect(func(_a: int, _b: int, precise: bool, _p: Vector3) -> void: seen[0] += 1; seen[1] = precise)
	both[0].sim.slide = 1.0
	ref.fighters[0].slide_for = age
	for i in ceili(seconds / DT):
		ref._check_collisions(DT)
	var out := [100.0 - ref.fighters[1].machine, 200.0 - ref.fighters[0].machine - ref.fighters[0].rider, seen[0], seen[1]]
	for n: Node in both + [ref]:
		n.free()
	return out


func test_slide_hits_once_and_leaves_you_whole() -> void:
	var early := _clash(0.02, true, 0.05)
	assert_eq(early[2], 1)
	assert_almost_eq(early[0], 12.0, 0.01, "lado a lado: o mínimo")
	assert_eq(early[1], 0.0, "quem derrapa não se fere")
	var timed := _clash(0.3)
	assert_true(timed[3], "na hora certa")
	assert_almost_eq(timed[0], 18.0, 0.01, "uma vez e meia")
	assert_eq(_clash(0.02, true, 3.0)[2], 1, "uma vez por derrapagem")
	assert_eq(_clash(1.2)[2], 0, "girar sem parar não vale")
	assert_eq(_clash(0.3, true, 0.1, 4.0)[2], 0, "nem quase parado")
	assert_eq(_clash(0.3, false)[2], 0, "os rivais não têm")


## Segura freio e direção até dar meia-volta. Devolve [s, m/s na saída, muro].
func _half_turn(nimble: bool, speed: float, tap_at := INF) -> Array:
	var sim := BikeSim.new(BikeStats.new(), RingTrack.new())
	sim.nimble = nimble
	sim.speed = speed
	var t := 0.0
	var turned := 0.0
	var wall := false
	var last := sim.forward_vector()
	while turned < PI - 0.1 and t < 5.0:
		sim.step(BikeIntent.new(1.0 if t >= tap_at else 0.0, 1.0, 1.0), DT)
		turned += absf(last.signed_angle_to(sim.forward_vector(), Vector3.UP))
		last = sim.forward_vector()
		wall = wall or sim.hit_wall
		t += DT
	return [t, sim.speed, wall, sim]


## ADR-122: mais aberta que a clássica, sem virar espera, e saindo com mais velocidade.
func test_drift_is_wider_and_keeps_more_speed() -> void:
	for speed: float in [15.0, 25.0, 45.0]:
		var old := _half_turn(false, speed)
		var now := _half_turn(true, speed)
		assert_true(now[0] > old[0] + 0.05 and now[0] < 1.4, "a %d m/s: %.2f → %.2f s" % [speed, old[0], now[0]])
		assert_false(now[2], "sem muro a %d" % speed)
		assert_true(now[1] >= old[1] - 0.01)
	assert_true(_half_turn(true, 45.0)[1] > 18.0, "sai com embalo")


func test_gas_in_the_drift_finishes_the_turn_and_stops_there() -> void:
	for speed: float in [15.0, 30.0, 45.0]:
		var tapped := _half_turn(true, speed, 0.35)
		assert_true(tapped[0] < _half_turn(true, speed)[0] - 0.1 and not tapped[2], "a %d: %.2f s" % [speed, tapped[0]])
		var sim: BikeSim = tapped[3]
		for i in 18:
			sim.step(BikeIntent.new(1.0, 1.0, 1.0), DT)
		assert_eq(sim.direction, -1)
		assert_true(absf(sim.heading) < 0.25, "sai reta, mesmo com os botões ainda na mão (%.2f)" % sim.heading)
	assert_almost_eq(_half_turn(false, 30.0, 0.35)[0], _half_turn(false, 30.0)[0], 0.03, "na clássica não existe")


func test_other_side_cancels_the_flip() -> void:
	var sim := BikeSim.new(BikeStats.new(), RingTrack.new())
	sim.nimble = true
	sim.speed = 30.0
	for i in 24:
		sim.step(BikeIntent.new(0.0, 1.0, 1.0), DT)
	assert_true(sim.drift_yaw() > 0.4, "traseira para fora (%.2f)" % sim.drift_yaw())
	sim.step(BikeIntent.new(1.0, 1.0, 1.0), DT)
	assert_true(sim.flipping)
	sim.step(BikeIntent.new(1.0, 0.0, -1.0), DT)
	assert_false(sim.flipping)


## Segue `seconds` s sem mexer no guidão; devolve quanto a moto virou no mundo (rad).
func _hands_off(track: RingTrack, follow: float, seconds := 0.5) -> float:
	var sim := BikeSim.new(BikeStats.new(), track)
	sim.nimble = true
	sim.follow = follow
	sim.s = 130.0  # fora das paredes de subir
	sim.speed = 40.0
	var from := sim.forward_vector()
	for i in int(seconds * 60.0):
		sim.step(BikeIntent.new(1.0), DT)
	return from.angle_to(sim.forward_vector())


## ADR-175: solta, a moto segue reto no mundo; o jeito antigo continua nas configurações.
func test_straight_is_straight() -> void:
	for id: StringName in [&"anel", &"metro"]:
		assert_true(_hands_off(TrackOf.map(id), 0.0) < 0.02, "%s: livre" % id)
	var glued := _hands_off(TrackOf.map(&"anel"), 1.0)
	var half := _hands_off(TrackOf.map(&"anel"), 0.5)
	assert_true(glued > 0.15 and half > glued * 0.3 and half < glued * 0.7, "ajuda %.2f, colada %.2f" % [half, glued])


## Virando para dentro o guidão rende o mesmo que rendia colada: a curva não rouba direção.
func test_free_bike_can_still_take_the_bend() -> void:
	var sim := BikeSim.new(BikeStats.new(), TrackOf.map(&"anel"))
	sim.nimble = true
	sim.follow = 0.0
	sim.s = 100.0
	for i in 60:
		sim.speed = sim.stats.max_speed
		sim.step(BikeIntent.new(1.0, 0.0, -1.0), DT)
	assert_true(sim.x < -1.0, "foi para dentro (x = %.1f)" % sim.x)


func test_the_curve_setting_goes_around() -> void:
	var was := ViewMode.curve
	var seen: Array[float] = []
	for i in 3:
		ViewMode.next_curve()
		seen.append(ViewMode.follow())
	assert_eq(ViewMode.curve, was)
	seen.sort()
	assert_eq(seen, [0.0, 0.5, 1.0] as Array[float])
