extends "res://tests/test_case.gd"
## ADR-118: golpe de espada, bastão e machado bate mais forte quanto mais rápido o choque.

const JoustReferee := preload("res://src/joust/joust_referee.gd")
const MELEE: Array[StringName] = [WeaponCatalog.SWORD, WeaponCatalog.BAT, WeaponCatalog.AXE]


class Dummy extends Node3D:
	var sim: BikeSim
	var lance_state := LanceState.new()
	var sword := SwordState.new()
	var boosting := false
	var melee: StringName = &"espada"

	func melee_id() -> StringName:
		return melee

	func rules_of(id: StringName) -> JoustRules:
		return WeaponStats.rules_for(JoustRules.new(), id, [])


## Um golpe de verdade, pelo árbitro. Devolve [dano no piloto e na moto, bônus].
func _hit(id: StringName, mine: float, theirs: float, head_on: bool, human := true) -> Array:
	var track := RingTrack.new()
	var ref := JoustReferee.new()
	ref.rules = JoustRules.new()
	var root := (Engine.get_main_loop() as SceneTree).root
	root.add_child(ref)
	var both := []
	for i in 2:
		var d := Dummy.new()
		d.melee = id
		d.sim = BikeSim.new(BikeStats.new(), track)
		d.sim.s = 40.0
		d.sim.x = 0.0 if i == 0 else -2.0
		d.sim.direction = -1 if i == 1 and head_on else 1
		d.sim.speed = mine if i == 0 else theirs
		root.add_child(d)
		ref.add_fighter(d, Color.RED)
		both.append(d)
	var a: JoustReferee.Fighter = ref.fighters[0]
	var b: JoustReferee.Fighter = ref.fighters[1]
	a.aim_help = human
	b.max_rider = 1000.0
	b.rider = 1000.0
	b.machine = 1000.0
	var extra: float = ref.impact_bonus(0, 1)
	var own := a.rules_for(id, ref.rules)
	a.sword.swing()
	for i in 60:
		a.sword.step(1.0 / 60.0, own, true, true, 0.0)
		ref._step_swords()
	var dealt := 2000.0 - b.rider - b.machine
	for n: Node in both + [ref]:
		n.free()
	return [dealt, extra]


func test_faster_clash_hurts_more() -> void:
	for id in MELEE:
		var slow := _hit(id, 15.0, 15.0, true)
		var mid := _hit(id, 35.0, 35.0, true)
		var fast := _hit(id, 55.0, 55.0, true)
		assert_true(slow[0] > 0.0, "%s acerta" % id)
		assert_almost_eq(slow[1], 0.0, 0.001, "devagar, o dano de sempre")
		assert_true(mid[1] > 0.05 and mid[1] < fast[1], "cresce com a velocidade")
		assert_almost_eq(fast[1], WeaponStats.TABLE[id].sword_impact_bonus, 0.001, "%s: bônus inteiro" % id)
		assert_almost_eq(fast[0] / slow[0], 1.0 + fast[1], 0.01, "%s: e chega ao dano (%.0f → %.0f)" % [id, slow[0], fast[0]])


func test_only_the_closing_speed_counts() -> void:
	assert_almost_eq(_hit(WeaponCatalog.SWORD, 55.0, 50.0, false)[1], 0.0, 0.001, "lado a lado, não há choque")
	assert_true(_hit(WeaponCatalog.SWORD, 55.0, 0.0, false)[1] > 0.05, "em cheio num rival parado, há")


func test_rivals_get_half() -> void:
	var me := _hit(WeaponCatalog.BAT, 55.0, 55.0, true)
	var bot := _hit(WeaponCatalog.BAT, 55.0, 55.0, true, false)
	assert_almost_eq(bot[1], me[1] * 0.5, 0.001)


func test_heavier_weapons_gain_more_and_the_card_tells() -> void:
	assert_true(WeaponStats.TABLE.bastao.sword_impact_bonus > WeaponStats.TABLE.machado.sword_impact_bonus)
	assert_true(WeaponStats.TABLE.machado.sword_impact_bonus >= WeaponStats.TABLE.espada.sword_impact_bonus)
	for id in MELEE:
		var labels := WeaponStats.lines(id, WeaponStats.rules_for(JoustRules.new(), id)).map(func(l: Dictionary) -> String: return l.label)
		assert_true(labels.has("VELOCIDADE"), "a ficha do %s mostra" % id)
