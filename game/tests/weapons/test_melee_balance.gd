extends "res://tests/test_case.gd"
## ADR-119: o papel de cada arma de golpe. Espada e bastão rápidos, machado amplo, bastonete comprido.

var base := JoustRules.new()


func _own(id: StringName) -> JoustRules:
	return WeaponStats.rules_for(base, id, [])


func _cycle(r: JoustRules) -> float:
	return r.sword_windup + r.sword_active + r.sword_recover + r.sword_cooldown


func test_short_blades_are_much_faster_than_the_axe() -> void:
	var axe := _own(WeaponCatalog.AXE)
	for id: StringName in [WeaponCatalog.SWORD, WeaponCatalog.BAT]:
		var r := _own(id)
		assert_true(r.sword_reach_out < axe.sword_reach_out, "%s alcança menos" % id)
		assert_true(_cycle(r) < _cycle(axe) * 0.75, "%s golpeia bem mais vezes" % id)
		assert_true(r.sword_spin_time < axe.sword_spin_time * 0.65, "%s gira bem mais rápido" % id)
		assert_true(r.sword_chest_rider * r.sword_spin_mult / r.sword_spin_time > axe.sword_helmet_rider * axe.sword_spin_mult / axe.sword_spin_time, "%s: colado, fere mais que o machado no alto" % id)


func test_lance_outreaches_every_blade() -> void:
	var longest := 0.0
	for id: StringName in [WeaponCatalog.SWORD, WeaponCatalog.BAT, WeaponCatalog.AXE]:
		longest = maxf(longest, maxf(_own(id).sword_reach_out, _own(id).sword_reach_front))
	assert_true(base.lance_length > longest, "nivelada já é a mais longa")
	assert_true(base.lance_length + base.thrust_reach > longest * 1.5, "na estocada, de longe")


## A haste estica no golpe e volta; o toco e a emenda ficam no lugar.
func test_the_shaft_telescopes() -> void:
	var lance: Node3D = load("res://src/joust/lance_model.gd").new()
	lance.call("_ready")
	var far: Node3D = lance.get("_far")
	lance.call("extend", 0.7)
	assert_almost_eq((far.transform * Vector3(0, 0, -4.55)).z, -5.25, 0.001, "ponta")
	assert_almost_eq((far.transform * Vector3(0, 0, -1.2)).z, -1.2, 0.001, "emenda")
	lance.call("extend", -0.2)
	assert_almost_eq((far.transform * Vector3(0, 0, -4.55)).z, -4.55, 0.001, "recolhida")
	lance.free()
