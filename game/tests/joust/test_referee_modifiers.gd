extends "res://tests/test_case.gd"
## ADR-45: modificadores por lutador (campanha): dano causado/recebido e vida máxima própria.

const JoustReferee := preload("res://src/joust/joust_referee.gd")


func test_damage_is_scaled_by_attacker_and_defender() -> void:
	var a := JoustReferee.Fighter.new(_dummy(), Color.RED)
	var d := JoustReferee.Fighter.new(_dummy(), Color.BLUE)
	a.dmg_out = 2.0
	a.rider_dmg_out = 1.5
	d.dmg_in = 0.5
	var ref := JoustReferee.new()
	ref.fighters = [a, d]
	ref.rules = JoustRules.new()
	var e := EncounterResolver.Effect.new()
	e.rider_damage = 10.0
	e.bike_damage = 10.0
	ref.call("_apply_effect", e, 1, 0)
	assert_almost_eq(d.rider, 100.0 - 15.0, 0.001, "piloto: 10 × 2 × 0,5 × 1,5")
	assert_almost_eq(d.machine, 100.0 - 10.0, 0.001, "moto: 10 × 2 × 0,5")
	ref.free()
	a.node.free()
	d.node.free()


func test_counter_and_adrenaline_multiply() -> void:
	var f := JoustReferee.Fighter.new(_dummy(), Color.RED)
	f.counter_until = 5.0
	assert_almost_eq(f.out_mult(4.0), 2.0, 0.001, "contragolpe dobra")
	assert_almost_eq(f.out_mult(6.0), 1.0, 0.001, "acaba")
	f.adrenaline = true
	f.rider = 20.0
	assert_almost_eq(f.out_mult(6.0), 1.3, 0.001, "adrenalina com pouca vida")
	f.node.free()


class Dummy:
	extends Node3D
	var sim: BikeSim
	var lance_state := LanceState.new()


func _dummy() -> Node3D:
	var n := Dummy.new()
	n.sim = BikeSim.new(preload("res://src/vehicle/bike_stats_default.tres"), RingTrack.new())
	return n
