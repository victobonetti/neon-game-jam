extends "res://tests/test_case.gd"
## ADR-35: golpe forte arranca o piloto; o corpo voa, quica e para deitado; motos se repelem.

var rules := JoustRules.new()


func test_helmet_at_speed_unseats() -> void:
	var r := EncounterResolver.strike(HitZones.Zone.HELMET, false, 1.0, 0.0, rules)
	var impact := EncounterResolver.unseat_impact(r.defender.knockback, 1.0, 0.7, rules)
	assert_true(impact >= rules.unseat_threshold, "crítico em alta velocidade derruba (%.2f)" % impact)


func test_first_chest_hit_keeps_rider_but_a_worn_rider_falls() -> void:
	var r := EncounterResolver.strike(HitZones.Zone.CHEST, false, 1.0, 0.0, rules)
	var fresh := EncounterResolver.unseat_impact(r.defender.knockback, 1.0, 0.8, rules)
	var worn := EncounterResolver.unseat_impact(r.defender.knockback, 1.0, 0.3, rules)
	assert_true(fresh < rules.unseat_threshold, "primeiro golpe no peito não derruba (%.2f)" % fresh)
	assert_true(worn >= rules.unseat_threshold, "piloto já machucado cai (%.2f)" % worn)


func test_slow_hits_unseat_less() -> void:
	var fast := EncounterResolver.unseat_impact(0.6, 1.0, 0.5, rules)
	var slow := EncounterResolver.unseat_impact(0.6, 0.2, 0.5, rules)
	assert_true(slow < fast, "a velocidade dá peso ao golpe")


func test_collision_repels_hard() -> void:
	var r := EncounterResolver.collision(0.8, 0.8, rules)
	assert_true(r.attacker.push >= 15.0, "empurrão forte (%.1f m/s)" % r.attacker.push)
	assert_true(r.attacker.speed_keep <= 0.4, "o choque freia")
	assert_true(r.defender.knockback > 0.3, "e sacode o piloto")


func test_thrown_body_lands_and_lies_still() -> void:
	var track := RingTrack.new()
	var body := RiderTumble.new()
	body.track = track
	body.position = track.to_world(0.0, 0.0) + Vector3.UP * 1.2
	body.velocity = track.tangent(0.0) * 14.0 + Vector3.UP * 4.0
	body.spin = Vector3.RIGHT * 5.0
	var start := body.position
	for i in 120 * 6:
		body.step(1.0 / 120.0)
	assert_true(body.bounces >= 1, "quica no chão")
	assert_true(body.grounded, "termina no chão")
	assert_true(Vector2(body.velocity.x, body.velocity.z).length() < 0.3, "para de arrastar")
	assert_true(body.position.distance_to(start) > 5.0, "voou para longe (%.1f m)" % body.position.distance_to(start))
	assert_true(body.basis.z.y < -0.9, "deitado de costas, rosto para o céu")
	body.free()


func test_body_stays_inside_the_ring() -> void:
	var track := RingTrack.new()
	var body := RiderTumble.new()
	body.track = track
	body.position = track.to_world(0.0, 10.0) + Vector3.UP
	body.velocity = track.outward(0.0) * 25.0
	for i in 240:
		body.step(1.0 / 120.0)
	var x := Vector2(body.position.x, body.position.z).length() - track.radius
	assert_true(x <= track.half_width, "não atravessa o muro externo (x = %.1f)" % x)
	body.free()


## ADR-97: a skill é um golpe especial; a parada de tempo é a que mais demora.
func test_skills_recharge_like_an_ultimate() -> void:
	for id in SkillCatalog.IDS:
		assert_true(SkillCatalog.recharge(id) >= 15.0, "%s em %.0f s" % [id, SkillCatalog.recharge(id)])
		assert_true(SkillCatalog.recharge(id) <= SkillCatalog.recharge(SkillCatalog.TEMPO), "o tempo é a mais lenta")
