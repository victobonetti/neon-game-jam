extends "res://tests/test_case.gd"
## ADR-120: guidão ágil no contraesterço, derrapagem que ataca e as chaves para voltar atrás.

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


## Entrar na curva continua gradual (ADR-84): só o lado oposto ficou rápido.
func test_entering_a_curve_is_unchanged() -> void:
	var a := BikeSim.new(BikeStats.new(), RingTrack.new())
	var b := BikeSim.new(BikeStats.new(), RingTrack.new())
	b.nimble = true
	for sim: BikeSim in [a, b]:
		sim.speed = 45.0
		for i in 30:
			sim.step(BikeIntent.new(1.0, 0.0, 1.0), DT)
	assert_almost_eq(a.heading, b.heading, 0.0001)
	assert_almost_eq(a.lean, b.lean, 0.0001)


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


func test_classic_handling_turns_it_off() -> void:
	var before := ViewMode.nimble
	ViewMode.nimble = false
	assert_eq(_clash(0.3)[2], 0)
	ViewMode.nimble = before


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
