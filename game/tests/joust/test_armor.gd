extends "res://tests/test_case.gd"
## ADR-109: couraça pela arma na mão, balas que perdem força e a bazuca abaixo da nuke.

const Referee := preload("res://src/joust/joust_referee.gd")


class Rider extends Node3D:
	var sim: BikeSim
	var lance_state := LanceState.new()
	var sword: SwordState
	var held: StringName = WeaponCatalog.LANCE

	func held_weapon() -> StringName:
		return held


var _made: Array[Node] = []


## Dois lutadores: o 1 com `held` na mão há 2 s.
func _duel(held: StringName) -> Node:
	var ref: Node = Referee.new()
	ref.set("rules", JoustRules.new())
	ref.set("endless", true)
	_made.append(ref)
	for i in 2:
		var r := Rider.new()
		r.sim = BikeSim.new(BikeStats.new(), RingTrack.new())
		r.sim.s = i * 100.0
		r.held = held if i == 1 else WeaponCatalog.GUN
		_made.append(r)
		ref.call("add_fighter", r, Color.WHITE)
	for i in 60:
		ref.call("step", 1.0 / 30.0)
	return ref


func _clean() -> void:
	for n in _made:
		n.free()
	_made.clear()


func _lost(held: StringName, kind: StringName, by: StringName) -> float:
	var ref := _duel(held)
	var f: Object = ref.get("fighters")[1]
	var before: float = f.get("rider")
	ref.call("_hurt", 1, 0, 10.0, 0.0, kind, by)
	var out := before - float(f.get("rider"))
	_clean()
	return out


func test_what_you_hold_changes_what_you_take() -> void:
	assert_almost_eq(_lost(WeaponCatalog.SWORD, &"bullet", WeaponCatalog.MACHINE_GUN), 6.0, 0.01, "primária: a couraça segura o tiro")
	assert_almost_eq(_lost(WeaponCatalog.LANCE, &"blast", WeaponCatalog.BAZOOKA), 7.5, 0.01, "e parte do foguete")
	assert_almost_eq(_lost(WeaponCatalog.AXE, &"bullet", WeaponCatalog.SHOTGUN), 8.0, 0.01, "a escopeta fura mais")
	assert_almost_eq(_lost(WeaponCatalog.BAT, &"melee", &""), 10.0, 0.01, "arma branca contra arma branca: igual")
	assert_almost_eq(_lost(WeaponCatalog.GUN, &"bullet", WeaponCatalog.GUN), 10.0, 0.01, "secundária: nada muda")
	assert_almost_eq(_lost(WeaponCatalog.BAZOOKA, &"melee", &""), 12.0, 0.01, "pesada: descoberto")
	assert_almost_eq(_lost(WeaponCatalog.SWORD, &"blast", WeaponCatalog.NUKE), 10.0, 0.01, "a nuke fura a couraça")


## Trocar no susto não salva: a couraça leva um tempo para fechar e cai na hora.
func test_armor_closes_slowly_and_drops_at_once() -> void:
	assert_true(Armor.step(0.0, WeaponCatalog.SWORD, 0.1) < 0.2)
	assert_eq(Armor.step(0.0, WeaponCatalog.SWORD, Armor.RAISE), 1.0)
	assert_eq(Armor.step(1.0, WeaponCatalog.GUN, 0.01), 0.0)


## Todos os nós que lutam dizem o que têm na mão; o Blindado não tem.
func test_everyone_says_what_is_in_hand() -> void:
	for path in ["res://src/vehicle/bike.gd", "res://src/vehicle/rival_bike.gd", "res://src/vehicle/remote_bike.gd", "res://src/net/server_bike.gd"]:
		var node: Object = (load(path) as GDScript).new()
		assert_true(node.has_method("held_weapon"), path)
		node.free()
	var truck: Object = (load("res://src/vehicle/truck_boss.gd") as GDScript).new()
	assert_eq(truck.call("held_weapon"), &"")
	truck.free()


func test_bullets_fade_with_distance() -> void:
	var rules := JoustRules.new()
	assert_eq(rules.bullet_keep(10.0), 1.0)
	assert_true(rules.bullet_keep(60.0) < 0.8)
	assert_almost_eq(rules.bullet_keep(150.0), rules.bullet_far_keep, 0.001)


## Um foguete em cheio não derruba ninguém inteiro, nem o mais descoberto; dois derrubam até de couraça.
## A nuke derruba quem ficar no meio do círculo.
func test_rocket_needs_two_and_nuke_one() -> void:
	var r := JoustRules.new()
	var nuke := WeaponStats.rules_for(r, WeaponCatalog.NUKE) as JoustRules
	var most := maxf(r.blast_rider, r.blast_machine) * r.blast_direct
	assert_true(most * Armor.EXPOSED < 100.0, "um foguete: %.0f" % (most * Armor.EXPOSED))
	assert_true(most * Armor.PLATED[&"blast"] * 2.0 >= 100.0, "dois, de couraça: %.0f" % (most * Armor.PLATED[&"blast"] * 2.0))
	assert_true(nuke.blast_machine * (1.0 - 5.0 / nuke.blast_radius) >= 100.0, "nuke a 5 m do centro")
	assert_true(nuke.blast_rider > most * 1.5)
