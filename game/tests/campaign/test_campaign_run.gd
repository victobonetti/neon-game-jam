extends "res://tests/test_case.gd"
## ADR-45: corrida da campanha: 8 lutas com 2 chefes, melhorias e cura entre lutas.


func test_eight_fights_with_two_bosses() -> void:
	assert_eq(CampaignRun.LEVELS.size(), 8, "8 lutas")
	var bosses := CampaignRun.LEVELS.filter(func(l: Dictionary) -> bool: return l.has("boss"))
	assert_eq(bosses.size(), 2, "2 chefes")
	for l: Dictionary in CampaignRun.LEVELS:
		for r: StringName in l.rivals:
			assert_true(CampaignRun.RIVALS.has(r), "perfil %s existe" % r)
		assert_true(l.rivals.size() <= 4, "no máximo 4 rivais (ADR-16)")


func test_offer_gives_three_different_upgrades() -> void:
	var run := CampaignRun.start()
	for k in 20:
		var offer := run.offer()
		assert_eq(offer.size(), 3, "três opções")
		assert_true(offer[0].id != offer[1].id and offer[1].id != offer[2].id and offer[0].id != offer[2].id, "sem repetir")


func test_once_upgrades_do_not_come_back() -> void:
	var run := CampaignRun.start()
	run.apply(&"titanio")
	for k in 30:
		for u: Dictionary in run.offer():
			assert_true(u.id != &"titanio", "titânio não volta")


func test_upgrades_change_stats() -> void:
	var run := CampaignRun.start()
	run.apply(&"couraca")
	assert_eq(run.stats.max_rider, 125.0, "couraça sobe a vida máxima")
	assert_eq(run.rider, 125.0, "e enche o que subiu")
	run.apply(&"recarga")
	assert_almost_eq(run.stats.cooldown_scale, 0.7, 0.001)
	run.apply(&"placas")
	assert_almost_eq(run.stats.dmg_in, 0.8, 0.001)


func test_win_keeps_health_and_heals_a_bit() -> void:
	var run := CampaignRun.start()
	run.win(40.0, 90.0, 55.0)
	assert_eq(run.rider, 40.0 + CampaignRun.HEAL_RIDER, "cura o piloto")
	assert_eq(run.machine, 100.0, "sem passar do máximo")
	assert_eq(run.dealt, 55.0, "soma o dano")
	run.advance()
	assert_eq(run.level, 1, "próxima luta")


func test_first_boss_gives_the_pistol() -> void:
	# ADR-46: a pistola é o prêmio do Aríete; o pente estendido só aparece depois dela.
	var run := CampaignRun.start()
	for k in 30:
		for u: Dictionary in run.offer():
			assert_true(u.id != &"pente", "sem pistola, sem pente")
	run.level = 3
	run.win(50.0, 50.0, 0.0)
	assert_true(run.weapons.has(&"pistola"), "ganhou a pistola")
	assert_eq(run.last_reward, &"pistola")


func test_codes_jump_to_level() -> void:
	var seen := {}
	for i in CampaignRun.LEVELS.size():
		var code: String = CampaignRun.LEVELS[i].code
		assert_false(seen.has(code), "códigos únicos")
		seen[code] = true
		assert_eq(CampaignRun.level_for_code(code), i, "código %s leva à luta %d" % [code, i + 1])
	assert_eq(CampaignRun.level_for_code("  gatilho "), 4, "minúsculas e espaços")
	assert_eq(CampaignRun.level_for_code("faísca"), 1, "acento")
	assert_eq(CampaignRun.level_for_code("xyz"), -1, "inválido")


func test_start_at_grants_skipped_rewards() -> void:
	var run := CampaignRun.start_at(4)
	assert_eq(run.level, 4, "começa na luta 5")
	assert_true(run.weapons.has(&"pistola"), "ganha a pistola do Aríete")
	assert_eq(run.taken.size(), 4, "uma melhoria por luta pulada")
	assert_eq(run.rider, run.stats.max_rider, "vida cheia")
	var first := CampaignRun.start_at(0)
	assert_true(first.weapons.is_empty() and first.taken.is_empty(), "luta 1 sem bônus")
