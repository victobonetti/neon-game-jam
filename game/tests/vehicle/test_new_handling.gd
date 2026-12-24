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
