extends "res://tests/test_case.gd"
## ADR-17: tabela de pedra, papel e tesoura, faixas de alcance e crítico.

const ATTACK := EncounterResolver.Stance.ATTACK
const SHIELD := EncounterResolver.Stance.SHIELD
const NONE := EncounterResolver.Stance.NONE
const O := EncounterResolver.Outcome

var rules := JoustRules.new()


func _resolve(stance_a: int, stance_b: int, lateral: float = 2.0, speed_a: float = 0.5, speed_b: float = 0.5) -> EncounterResolver.Result:
	return EncounterResolver.resolve(EncounterResolver.Rider.new(speed_a, stance_a), EncounterResolver.Rider.new(speed_b, stance_b), lateral, rules)


func test_attack_beats_doing_nothing() -> void:
	var r := _resolve(ATTACK, NONE)
	assert_eq(r.a.outcome, O.HIT, "A acerta")
	assert_true(r.b.rider_damage > 0.0, "piloto B toma dano")
	assert_eq(r.a.rider_damage + r.a.bike_damage, 0.0, "A sai ileso")


func test_shield_parries_attack_onto_attackers_bike() -> void:
	var r := _resolve(ATTACK, SHIELD)
	assert_eq(r.a.outcome, O.PARRIED, "ataque de A é aparado")
	assert_eq(r.a.bike_damage, rules.ricochet_bike_damage, "a moto de A toma o ricochete")
	assert_eq(r.b.rider_damage + r.b.bike_damage, 0.0, "B sai ileso")


func test_shield_against_nothing_does_nothing() -> void:
	var r := _resolve(SHIELD, NONE)
	assert_eq([r.a.outcome, r.b.outcome], [O.NONE, O.NONE], "nada acontece")
	assert_eq(r.a.rider_damage + r.a.bike_damage + r.b.rider_damage + r.b.bike_damage, 0.0, "sem dano")


func test_both_attacking_trade_hits() -> void:
	var r := _resolve(ATTACK, ATTACK)
	assert_eq([r.a.outcome, r.b.outcome], [O.HIT, O.HIT], "os dois acertam")
	assert_true(r.a.rider_damage > 0.0 and r.b.rider_damage > 0.0, "os dois tomam dano")


func test_faster_attack_hurts_more() -> void:
	var slow := _resolve(ATTACK, NONE, 1.5, 0.2)
	var fast := _resolve(ATTACK, NONE, 1.5, 0.7)
	assert_true(fast.b.rider_damage > slow.b.rider_damage, "dano cresce com a velocidade")


func test_crit_needs_alignment_and_speed() -> void:
	assert_eq(_resolve(ATTACK, NONE, rules.ideal_distance, 0.9).a.outcome, O.CRIT, "linha perfeita e rápido = crítico")
	assert_eq(_resolve(ATTACK, NONE, rules.ideal_distance, 0.5).a.outcome, O.HIT, "devagar não é crítico")
	assert_eq(_resolve(ATTACK, NONE, rules.ideal_distance + 0.8, 0.9).a.outcome, O.HIT, "desalinhado não é crítico")
	var crit := _resolve(ATTACK, NONE, rules.ideal_distance, 0.9).b.rider_damage
	var hit := _resolve(ATTACK, NONE, rules.ideal_distance + 0.8, 0.9).b.rider_damage
	assert_almost_eq(crit, hit * rules.crit_multiplier, 0.001, "crítico multiplica o dano")
	assert_true(EncounterResolver.would_crit(0.9, rules.ideal_distance, rules), "✦ aparece quando o crítico está garantido")
	assert_false(EncounterResolver.would_crit(0.9, -rules.ideal_distance, rules), "sem ✦ do lado errado")


func test_reach_bands() -> void:
	var close := _resolve(ATTACK, NONE, rules.collision_distance - 0.1)
	assert_eq([close.a.outcome, close.b.outcome], [O.COLLISION, O.COLLISION], "perto demais = colisão")
	assert_true(close.a.bike_damage > 0.0 and close.b.bike_damage > 0.0, "colisão danifica as duas motos")
	var far := _resolve(ATTACK, NONE, rules.max_reach + 0.1)
	assert_eq(far.a.outcome, O.TOO_FAR, "longe demais")
	assert_eq(far.b.rider_damage, 0.0, "sem dano longe demais")
	var wrong := _resolve(ATTACK, NONE, -2.0)
	assert_eq(wrong.a.outcome, O.WRONG_SIDE, "rival à direita = lado errado")
	assert_eq(wrong.b.rider_damage, 0.0, "sem dano do lado errado")


func test_stance_from_commands() -> void:
	assert_eq(EncounterResolver.stance_from(1.0, 0.0, rules), ATTACK, "acelerar = ataque")
	assert_eq(EncounterResolver.stance_from(0.0, 1.0, rules), SHIELD, "frear = escudo")
	assert_eq(EncounterResolver.stance_from(1.0, 1.0, rules), SHIELD, "freio vence o acelerador")
	assert_eq(EncounterResolver.stance_from(0.0, 0.0, rules), NONE, "embalado = nada")


func test_decision_window_is_time_based() -> void:
	# Playtest M2: a 100 m/s de aproximação, 40 m duravam 0,4 s; a janela agora é por tempo.
	assert_true(rules.in_decision(110.0, 100.0), "1,1 s antes do contato já decide")
	assert_false(rules.in_decision(150.0, 100.0), "1,5 s antes ainda não")
	assert_true(rules.in_warning(250.0, 100.0), "2,5 s antes a HUD avisa")
	assert_true(rules.in_decision(10.0, 2.0), "encontro lento decide pela distância mínima")
