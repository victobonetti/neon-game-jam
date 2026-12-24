extends "res://tests/test_case.gd"
## Giro das armas de golpe com o ataque seguro (ADR-106).

const DT := 1.0 / 60.0

var base := JoustRules.new()


func _own(id: StringName) -> JoustRules:
	return WeaponStats.rules_for(base, id, [])


## Já girando, `extra` s depois do primeiro corte.
func _spinning(own: JoustRules, extra: float = 0.0) -> SwordState:
	var s := SwordState.new()
	s.charge = 1.0
	s.swing()
	for i in ceili((own.sword_windup + own.sword_active + extra) / DT) + 1:
		s.step(DT, own, true, true, 25.0, true)
	return s


func test_holding_never_stops_and_letting_go_does() -> void:
	for id: StringName in [WeaponCatalog.SWORD, WeaponCatalog.BAT, WeaponCatalog.AXE]:
		var own := _own(id)
		var s := _spinning(own)
		for i in 300:
			assert_true(s.is_active(), "%s: sempre valendo" % id) if not s.is_active() else null
			s.step(DT, own, true, true, 25.0, true)
		assert_eq(s.phase, SwordState.Phase.SPIN)
		assert_eq(s.turns, int(5.0 / own.sword_spin_time), "%s: voltas em 5 s" % id)
		assert_almost_eq(s.damage_mult(own), own.sword_spin_mult, 0.001, "girando não leva a carga")
		assert_eq(s.charge, 0.0, "nem carrega")
		s.step(DT, own, true, true, 25.0, false)
		assert_false(s.is_active(), "soltou, parou")
		assert_true(s.is_swinging(), "e ainda volta ao repouso, sem aparar")


func test_one_cut_per_turn() -> void:
	var own := _own(WeaponCatalog.SWORD)
	var s := _spinning(own)
	var cuts := 0
	for i in int(2.0 / DT):
		if s.can_cut(1):
			s.mark_cut(1, own)
			cuts += 1
		s.step(DT, own, true, true, 25.0, true)
	assert_true(cuts >= 4 and cuts <= 5, "uma por volta em 2 s (%d)" % cuts)
	assert_true(s.can_cut(2), "o outro rival conta à parte")


func test_charged_blow_still_wins() -> void:
	for id: StringName in [WeaponCatalog.SWORD, WeaponCatalog.BAT, WeaponCatalog.AXE]:
		var own := _own(id)
		assert_true(own.sword_charge_max_mult > own.sword_spin_mult * 1.5, "na hora certa vale bem mais")


func test_spin_only_guards_bullets_part_of_the_turn() -> void:
	for id: StringName in [WeaponCatalog.SWORD, WeaponCatalog.AXE]:
		var own := _own(id)
		var s := _spinning(own)
		var guarded := 0
		for i in 600:
			guarded += 1 if s.is_guarding(own) else 0
			s.step(DT, own, true, true, 25.0, true)
		assert_true(guarded > 180 and guarded < 330, "%s: %d de 600" % [id, guarded])


func test_blade_moves_without_jumps() -> void:
	for id: StringName in [WeaponCatalog.SWORD, WeaponCatalog.BAT, WeaponCatalog.AXE]:
		for stop in [0.0, 0.13, 0.31, 0.47]:
			for parried in [false, true]:
				var own := _own(id)
				var s := _spinning(own, stop)
				var last: Vector3 = s.blade(own)[1]
				if parried:
					s.parry(own)
				var worst := 0.0
				for i in 150:
					var now: Vector3 = s.blade(own)[1]
					worst = maxf(worst, rad_to_deg(last.angle_to(now)))
					last = now
					s.step(DT, own, true, true, 25.0, false)
				assert_true(worst < 40.0, "%s solto em %.2f: salto de %.0f graus" % [id, stop, worst])


func test_rival_swords_are_unchanged() -> void:
	var s := SwordState.new()
	s.swing()
	for i in 60:
		s.step(DT, base, true, true, 25.0)
		assert_true(s.phase != SwordState.Phase.SPIN) if s.phase == SwordState.Phase.SPIN else null
