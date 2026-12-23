extends "res://tests/test_case.gd"
## ADR-92: NUKE. Um botão, um círculo no chão à frente e uma bomba enorme que cai pouco depois.

const JoustReferee := preload("res://src/joust/joust_referee.gd")
const SerraTrack := preload("res://src/tracks/serra_track.gd")
const DT := 1.0 / 120.0


class Dummy:
	extends Node3D
	var sim: BikeSim
	var lance_state := LanceState.new()
	var own := {}
	var base := JoustRules.new()

	func rules_of(id: StringName) -> JoustRules:
		if not own.has(id):
			own[id] = WeaponStats.rules_for(base, id)
		return own[id]


var ref: Node
var bikes: Array[Dummy] = []
var f: Array
var booms: Array


func _arena(perks: Array[StringName] = []) -> void:
	var track := RingTrack.new()
	ref = JoustReferee.new()
	ref.rules = JoustRules.new()
	bikes = []
	booms = []
	for i in 2:
		var d := Dummy.new()
		d.sim = BikeSim.new(BikeStats.new(), track)
		d.sim.s = 60.0 * i
		bikes.append(d)
		ref.add_fighter(d, Color.RED)
	f = ref.get("fighters")
	f[0].perks = perks
	ref.nuked.connect(func(_o: int, at: Vector3) -> void: booms.append(at))


func _fall(seconds: float) -> void:
	for i in int(seconds / DT):
		ref.clock += DT
		ref._step_nukes(DT)
		ref._step_pending_blasts(DT)


func _done() -> void:
	for d in bikes:
		d.free()
	ref.free()


func test_one_button_one_bomb() -> void:
	var rules := WeaponStats.rules_for(JoustRules.new(), WeaponCatalog.NUKE)
	var nuke := NukeState.new()
	nuke.refill(rules)
	assert_true(nuke.fire(rules))
	nuke.step(5.0)
	assert_false(nuke.fire(rules), "acabou")
	assert_true(nuke.add_bomb(rules) and nuke.add_bomb(rules))
	assert_false(nuke.add_bomb(rules), "não cabe mais")
	assert_eq(WeaponCatalog.slot_of(WeaponCatalog.NUKE), WeaponCatalog.HEAVY)
	assert_almost_eq(JoustRules.new().blast_radius, WeaponStats.TABLE.bazuca.blast_radius, 0.001, "a bazuca continua com o raio dela")


func test_bomb_falls_a_moment_later_and_hits_everyone_in_the_circle() -> void:
	_arena()
	var delay: float = bikes[0].rules_of(WeaponCatalog.NUKE).nuke_delay
	ref.call_nuke(0, bikes[1].sim.world_position() + Vector3(6.0, 0.0, 0.0))
	_fall(delay - 0.1)
	assert_true(booms.is_empty() and f[1].rider == 100.0, "ainda no céu")
	_fall(0.2)
	assert_eq(booms.size(), 1)
	assert_true(f[1].rider < 60.0, "dentro do círculo dói muito: %.1f" % f[1].rider)
	assert_eq(f[0].rider, 100.0)
	_done()


func test_leaving_the_circle_saves_you_and_the_owner_is_safe() -> void:
	_arena()
	ref.call_nuke(0, bikes[0].sim.world_position())
	_fall(2.5)
	assert_eq(booms.size(), 1)
	assert_eq(f[0].rider, 100.0, "não fere quem apertou")
	assert_eq(f[1].rider, 100.0, "a 60 m, nada")
	_done()


func test_living_bomb_chases_and_mirv_repeats() -> void:
	_arena([&"bomba_viva", &"mirv", &"inverno"])
	var hits := [0]
	ref.exploded.connect(func(_o: int, _p: Vector3) -> void: hits[0] += 1)
	var goal := bikes[1].sim.world_position()
	ref.call_nuke(0, bikes[1].sim.track.to_world(30.0, 0.0))
	_fall(4.0)
	assert_true(booms[0].distance_to(goal) < 3.0, "perseguiu")
	assert_eq(hits[0], 6, "a grande e mais cinco")
	assert_true(ref.fires().flames.size() > 0, "chão em chamas")
	_done()


## Olhar para cima afasta o círculo, para baixo aproxima, e ele nunca sai da arena.
func test_aim_circle() -> void:
	assert_almost_eq(NukeState.reach_for(0.0), NukeState.REACH, 0.01)
	assert_true(NukeState.reach_for(0.2) > NukeState.REACH and NukeState.reach_for(-0.2) < NukeState.REACH)
	assert_eq(NukeState.reach_for(1.0), NukeState.REACH_MAX)
	assert_eq(NukeState.reach_for(-1.0), NukeState.REACH_MIN)
	for track: RingTrack in [RingTrack.new(), SerraTrack.new()]:
		for k in 24:
			var p := NukeState.ground(track, Vector3(cos(k), 0.0, sin(k)) * 400.0)
			var t := track.project(p)
			assert_true(t.y <= track.half_width + 1.5, "dentro do muro: %.1f" % t.y)
			assert_true(is_finite(p.y))


func test_bike_presses_the_button_and_the_bomb_goes_where_it_looks() -> void:
	var bike: Node3D = load("res://src/vehicle/bike.gd").new()
	bike.set("sim", BikeSim.new(BikeStats.new(), RingTrack.new()))
	bike.set("_nuke_box", NukeBoxModel.new())
	bike.call("set_weapons", [WeaponCatalog.LANCE, WeaponCatalog.NUKE])
	bike.call("refill_ammo")
	(bike.get("loadout") as Loadout).active = WeaponCatalog.NUKE
	var calls: Array[Vector3] = []
	bike.connect("nuke_pressed", func(p: Vector3) -> void: calls.append(p))
	var click := BikeIntent.new(0.0, 0.0, 0.0)
	assert_false(bike.call("weapon_input", click, true), "o clique não chega na lança")
	bike.call("_step_nuke", 0.05)
	assert_true(calls.is_empty(), "a mão ainda está descendo")
	bike.call("_step_nuke", 0.1)
	assert_eq(calls.size(), 1)
	assert_true(calls[0].distance_to((bike.get("sim") as BikeSim).world_position()) > 25.0, "à frente")
	(bike.get("_nuke_box") as Node).free()
	bike.free()
