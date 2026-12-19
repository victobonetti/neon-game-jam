extends "res://tests/test_case.gd"
## ADR-27: o efeito de cada golpe depende da zona tocada; escudo apara; choque empurra os dois.

const Z := HitZones.Zone
const O := EncounterResolver.Outcome

var rules := JoustRules.new()


func _strike(zone: int, shaft: bool = false, shield_time: float = 0.0, speed: float = 0.8) -> EncounterResolver.Result:
	return EncounterResolver.strike(zone, shaft, speed, shield_time, rules)


func test_helmet_is_the_heaviest_blow_and_breaks_the_lance() -> void:
	var crit := _strike(Z.HELMET)
	var chest := _strike(Z.CHEST)
	assert_eq(crit.attacker.outcome, O.CRIT, "capacete = crítico")
	assert_almost_eq(crit.defender.rider_damage, chest.defender.rider_damage * rules.crit_multiplier, 0.01, "dano dobrado")
	assert_true(crit.defender.knockback > chest.defender.knockback, "joga o piloto mais para trás")
	assert_true(crit.attacker.lance_breaks and chest.attacker.lance_breaks, "golpe sólido parte a lança")


func test_arm_is_a_graze_that_keeps_the_lance() -> void:
	var arm := _strike(Z.ARM)
	assert_eq(arm.attacker.outcome, O.ARM)
	assert_true(arm.defender.rider_damage < _strike(Z.CHEST).defender.rider_damage, "raspão dói menos")
	assert_false(arm.attacker.lance_breaks, "raspão não parte a lança")


func test_bike_and_wheel_hurt_the_machine_and_push_it() -> void:
	for zone: int in [Z.BIKE, Z.WHEEL]:
		var r := _strike(zone)
		assert_true(r.defender.bike_damage > 0.0 and r.defender.rider_damage == 0.0, "dano só na moto")
		assert_true(r.defender.push > 0.0, "a moto é empurrada")
	assert_true(_strike(Z.WHEEL).defender.stagger > _strike(Z.BIKE).defender.stagger, "a roda derrapa mais")


func test_faster_attacker_hits_harder() -> void:
	assert_true(_strike(Z.CHEST, false, 0.0, 1.0).defender.rider_damage > _strike(Z.CHEST, false, 0.0, 0.3).defender.rider_damage)


func test_shaft_only_deflects() -> void:
	var r := _strike(Z.CHEST, true)
	assert_eq(r.attacker.outcome, O.SHAFT, "haste desvia")
	assert_eq(r.defender.rider_damage + r.defender.bike_damage, 0.0, "sem dano")
	assert_false(r.attacker.lance_breaks)


func test_shield_parries_onto_the_attacker() -> void:
	var r := _strike(Z.HELMET, false, 0.6)
	assert_eq(r.attacker.outcome, O.PARRIED)
	assert_eq(r.attacker.bike_damage, rules.ricochet_bike_damage, "ricochete na moto de quem atacou")
	assert_eq(r.defender.rider_damage + r.defender.bike_damage, 0.0, "quem aparou sai ileso")


func test_late_shield_is_a_perfect_parry() -> void:
	var perfect := _strike(Z.CHEST, false, rules.perfect_parry_window * 0.5)
	var early := _strike(Z.CHEST, false, rules.perfect_parry_window + 0.3)
	assert_eq(perfect.attacker.outcome, O.PERFECT_PARRY, "aura acesa no último instante")
	assert_true(perfect.attacker.bike_damage > early.attacker.bike_damage, "pune mais")
	assert_true(perfect.attacker.stagger > early.attacker.stagger, "desequilibra mais")


func test_collision_hurts_both_and_pushes_both() -> void:
	var r := EncounterResolver.collision(0.8, 0.8, rules)
	assert_eq([r.attacker.outcome, r.defender.outcome], [O.COLLISION, O.COLLISION])
	assert_true(r.attacker.bike_damage > 0.0 and r.defender.bike_damage > 0.0, "as duas motos sofrem")
	assert_true(r.attacker.push > 0.0 and r.defender.push > 0.0, "cada uma vai para um lado")


func test_stance_from_commands() -> void:
	assert_eq(EncounterResolver.stance_from(1.0, 0.0, rules), EncounterResolver.Stance.ATTACK)
	assert_eq(EncounterResolver.stance_from(1.0, 1.0, rules), EncounterResolver.Stance.SHIELD, "o freio vence")
	assert_eq(EncounterResolver.stance_from(0.2, 0.0, rules), EncounterResolver.Stance.NONE)


func test_decision_and_warning_windows_are_time_based() -> void:
	assert_true(rules.in_decision(110.0, 100.0), "1,1 s antes do contato já decide")
	assert_false(rules.in_decision(150.0, 100.0), "1,5 s antes ainda não")
	assert_true(rules.in_warning(250.0, 100.0), "2,5 s antes já avisa")
	assert_true(rules.in_decision(10.0, 2.0), "encontro lento decide pela distância mínima")
