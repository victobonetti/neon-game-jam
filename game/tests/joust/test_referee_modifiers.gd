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


## ADR-57: no celular o jogador leva menos dano, causa mais e os rivais demoram mais para atirar.
func test_mobile_assist_favors_the_player() -> void:
	var me := JoustReferee.Fighter.new(_dummy(), Color.RED)
	var rival := JoustReferee.Fighter.new(_dummy(), Color.BLUE)
	var rules := JoustRules.new()
	var telegraph := rules.gun_telegraph
	me.dmg_in = 0.8  # melhoria da campanha continua valendo junto
	MobileAssist.apply(rules, me)
	assert_almost_eq(rules.gun_telegraph, telegraph * MobileAssist.TELEGRAPH, 0.001, "laser dos rivais mais longo")
	var ref := JoustReferee.new()
	ref.fighters = [me, rival]
	ref.rules = rules
	var e := EncounterResolver.Effect.new()
	e.rider_damage = 10.0
	e.bike_damage = 10.0
	ref.call("_apply_effect", e, 0, 1)
	assert_almost_eq(me.machine, 100.0 - 10.0 * 0.8 * MobileAssist.DAMAGE_IN, 0.001, "jogador leva menos")
	ref.call("_apply_effect", e, 1, 0)
	assert_almost_eq(rival.machine, 100.0 - 10.0 * MobileAssist.DAMAGE_OUT, 0.001, "jogador bate mais")
	ref.call("_hurt", 0, 1, 10.0, 0.0, &"fire")
	assert_almost_eq(me.rider, 100.0 - 10.0 * 0.8 * MobileAssist.DAMAGE_IN * 2.0, 0.001, "fogo e explosão também")
	ref.free()
	me.node.free()
	rival.node.free()


## ADR-58: no celular as zonas do rival crescem para os seus golpes; a lança que passava raspando acerta.
func test_mobile_reach_turns_near_miss_into_hit() -> void:
	# Segmento que passa 0,12 m ao lado do peito (meia largura 0,21).
	var a := Vector3(0.33, 1.22, -2.0)
	var b := Vector3(0.33, 1.22, 2.0)
	assert_true(HitZones.first_hit(a + Vector3(0.2, 0, 0), b + Vector3(0.2, 0, 0))[0] == HitZones.Zone.NONE, "longe: passa")
	var plain := HitZones.first_hit(a + Vector3(0.1, 0, 0), b + Vector3(0.1, 0, 0))
	assert_eq(plain[0], HitZones.Zone.NONE, "sem ajuda, raspa e passa")
	var helped := HitZones.first_hit(a + Vector3(0.1, 0, 0), b + Vector3(0.1, 0, 0), MobileAssist.LANCE_REACH)
	assert_true(helped[0] != HitZones.Zone.NONE, "com a ajuda, pega")
	var me := JoustReferee.Fighter.new(_dummy(), Color.RED)
	var rules := JoustRules.new()
	var spread := rules.player_gun_spread
	MobileAssist.apply(rules, me)
	assert_almost_eq(me.assist_reach, MobileAssist.LANCE_REACH, 0.001)
	assert_almost_eq(me.assist_shot_reach, MobileAssist.SHOT_REACH, 0.001)
	assert_true(rules.player_gun_spread < spread, "tiro do jogador mais preciso")
	me.node.free()
