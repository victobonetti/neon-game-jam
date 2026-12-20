extends "res://tests/test_case.gd"
## ADR-46: pistola, balas, aparada que desvia e aparada perfeita que devolve.

const JoustReferee := preload("res://src/joust/joust_referee.gd")
var rules := JoustRules.new()


class Dummy:
	extends Node3D
	var sim: BikeSim
	var lance_state := LanceState.new()


func test_gun_fires_until_empty_then_reloads() -> void:
	var gun := GunState.new(rules)
	gun.owned = true
	gun.drawn = true
	var shots := 0
	for i in 200:
		if gun.fire(rules):
			shots += 1
		gun.step(0.01, rules)
		if gun.reload_left > 0.0:
			break
	assert_eq(shots, rules.gun_ammo, "um pente inteiro")
	assert_false(gun.can_fire(), "recarregando")
	gun.step(rules.gun_reload + 0.01, rules)
	assert_eq(gun.ammo, rules.gun_ammo, "pente cheio de novo")


func test_holstered_gun_does_not_fire() -> void:
	var gun := GunState.new(rules)
	gun.owned = true
	assert_false(gun.fire(rules), "no coldre não atira")


func test_shot_damage_by_zone_and_no_unseat() -> void:
	var chest := EncounterResolver.shot(HitZones.Zone.CHEST, 0.0, rules)
	var head := EncounterResolver.shot(HitZones.Zone.HELMET, 0.0, rules)
	var bike := EncounterResolver.shot(HitZones.Zone.BIKE, 0.0, rules)
	assert_eq(chest.defender.rider_damage, rules.gun_damage_rider)
	assert_true(head.defender.rider_damage > chest.defender.rider_damage, "cabeça dói mais")
	assert_eq(bike.defender.bike_damage, rules.gun_damage_bike)
	assert_eq(chest.defender.knockback, 0.0, "bala não derruba")


func test_lance_is_holstered_with_the_gun() -> void:
	var lance := LanceState.new()
	lance.holstered = true
	lance.step(true, false, 1.0, rules)
	assert_eq(lance.lowered, 0.0, "no coldre a lança não baixa")


func _arena() -> Array:
	var track := RingTrack.new()
	var stats := preload("res://src/vehicle/bike_stats_default.tres")
	var ref := JoustReferee.new()
	ref.rules = rules
	var a := Dummy.new()
	a.sim = BikeSim.new(stats, track)
	a.sim.s = 0.0
	a.sim.direction = 1
	var b := Dummy.new()
	b.sim = BikeSim.new(stats, track)
	b.sim.s = 20.0
	b.sim.direction = -1
	b.sim.x = a.sim.x
	ref.add_fighter(a, Color.RED)
	ref.add_fighter(b, Color.BLUE)
	return [ref, a, b]


func _fire_at_chest(ref: Node, from: int, to: int) -> void:
	var origin: Vector3 = ref.call("chest_of", from) + Vector3.UP * 0.0
	var target: Vector3 = ref.call("chest_of", to)
	var dir := (target - origin).normalized()
	ref.call("fire", from, origin + dir * 1.0, dir)
	for i in 120:
		ref.call("_step_bullets", 1.0 / 120.0)


func _free(arena: Array) -> void:
	arena[1].free()
	arena[2].free()
	arena[0].free()


func test_bullet_hits_the_chest() -> void:
	var arena := _arena()
	var ref: Node = arena[0]
	_fire_at_chest(ref, 0, 1)
	assert_almost_eq(ref.get("fighters")[1].rider, 100.0 - rules.gun_damage_rider, 0.01, "acertou o peito")
	assert_eq((ref.get("bullets") as Array).size(), 0, "a bala some")
	_free(arena)


func test_normal_parry_deflects_and_perfect_returns() -> void:
	var arena := _arena()
	var ref: Node = arena[0]
	var target_lance: LanceState = ref.get("fighters")[1].lance
	target_lance.shielding = true
	target_lance.shield_time = rules.perfect_parry_window + 0.1  # aparada comum
	_fire_at_chest(ref, 0, 1)
	assert_eq(ref.get("fighters")[1].rider, 100.0, "desviada: sem dano")
	assert_eq(ref.get("fighters")[0].rider, 100.0, "e não volta")
	target_lance.shield_time = 0.02  # perfeita
	_fire_at_chest(ref, 0, 1)
	assert_eq(ref.get("fighters")[1].rider, 100.0, "perfeita: sem dano em quem apara")
	assert_true(ref.get("fighters")[0].rider < 100.0, "a bala voltou para quem atirou")
	_free(arena)
