extends "res://tests/test_case.gd"
## ADR-77: placar, cartas e melhorias do duelo.


func test_best_of_needs_majority() -> void:
	var m := PvpMatch.new(3, 1)
	assert_eq(m.needed(), 2)
	m.finish_round(0)
	assert_eq(m.winner(), -1)
	assert_true(m.is_match_point())
	m.finish_round(-1)
	assert_eq(m.scores[0], 1, "empate não pontua")
	m.finish_round(1)
	m.finish_round(1)
	assert_eq(m.winner(), 1)
	assert_eq(PvpMatch.new(4, 1).best_of, 5, "melhor de 4 não existe")


func test_endless_draws_still_end() -> void:
	var m := PvpMatch.new(3, 1)
	m.finish_round(1)
	for i in 5:
		m.finish_round(-1)
	assert_eq(m.winner(), 1, "quem está na frente leva")


func test_maps_rotate_through_all() -> void:
	var m := PvpMatch.new(5, 7)
	var seen := {}
	for i in 3:
		seen[m.map_id()] = true
		m.finish_round(-1)
	assert_eq(seen.size(), 3)


func test_every_round_gives_a_weapon_and_a_general_card() -> void:
	var m := PvpMatch.new(5, 3)
	m.open_cards()
	assert_eq(m.runs[0].cards.size(), 3)
	assert_true(m.pick(0, 0))
	assert_eq(m.runs[0].cards.size(), 3, "mesa nova")
	assert_true(m.pick(0, 1))
	assert_false(m.pick(0, 1), "já escolheu as duas")
	assert_false(m.pick(1, 9), "carta que não existe")
	m.pick_for_absent()
	assert_true(m.cards_done())
	m.finish_round(0)
	m.open_cards()
	assert_eq(m.picks_left[0], 2)


## ADR-154, ADR-158: a carta de arma é sempre livre, nenhuma arma passa de duas e a raridade de cada mão é igual para todos.
func test_weapon_cards_are_free_and_capped() -> void:
	var A := CampaignRun.ARMS
	var G := CampaignRun.GENERAL
	for plan: Array in [[1, [[CampaignRun.CHOICE, G]]], [3, [[A, G], [CampaignRun.CHOICE, G], [A, G]]],
			[5, [[A, G], [A, G], [CampaignRun.CHOICE, G], [A, G], [A, G]]]]:
		var m := PvpMatch.new(plan[0], 8, PvpMatch.ARENA, 3)
		for run in m.runs:
			run.start_as(SkillCatalog.TEMPO)
		for r: Array in plan[1]:
			m.open_cards()
			assert_eq(m.runs[0].hands.map(func(h: StringName) -> String: return str(h)), r.map(func(h: StringName) -> String: return str(h)), "melhor de %d" % plan[0])
			m.pick_for_absent()
			m.round_index += 1
	for s in 25:
		var m := PvpMatch.new(7, s, PvpMatch.ARENA, 3)
		for run in m.runs:
			run.start_as(SkillCatalog.IDS[s % 3])
		for r in 7:
			m.open_cards()
			while not m.cards_done():
				for slot in 3:
					assert_eq(m.runs[slot].forced_tier, m.runs[0].forced_tier)
				for slot in 3:
					for i in 3:
						m.reroll(slot, i)
					m.pick(slot, (s + slot) % 3)
			m.round_index += 1
		for run in m.runs:
			var by := {}
			for id in run.taken:
				var u := UpgradeCatalog.find(id)
				if UpgradeCatalog.is_for_weapon(u):
					by[UpgradeCatalog.group(u)] = int(by.get(UpgradeCatalog.group(u), 0)) + 1
			for g: StringName in by:
				assert_true(by[g] <= PvpMatch.WEAPON_CAP, "%s com %d" % [g, by[g]])


## A raridade é a mesma dos dois lados; quem perdeu troca cada carta duas vezes.
func test_same_tier_and_loser_bonus() -> void:
	for s in 20:
		var m := PvpMatch.new(5, s)
		m.finish_round(0)
		m.open_cards()
		assert_eq(m.runs[0].forced_tier, m.runs[1].forced_tier)
		assert_true(m.reroll(0, 0))
		assert_false(m.reroll(0, 0), "vencedor: uma troca")
		assert_true(m.reroll(1, 0))
		assert_true(m.reroll(1, 0))
		assert_false(m.reroll(1, 0), "perdedor: duas")


func test_banned_upgrades_never_show_up() -> void:
	for id in PvpRun.banned_in(PvpMatch.DUEL, 2):
		assert_false(UpgradeCatalog.find(id).is_empty(), "%s existe" % id)
	for s in 60:
		var run := PvpRun.new()
		run.rng.seed = s
		run.forced_tier = s % 3
		run.deal()
		for i in 3:
			run.reroll(i)
		for c in run.cards:
			assert_false(c.has("id") and PvpRun.banned_in(PvpMatch.DUEL, 2).has(c.id), str(c.get("id")))


func test_mirror_matches_server_run() -> void:
	var m := PvpMatch.new(5, 11)
	for r in 6:
		m.open_cards()
		m.pick_for_absent()
		m.finish_round(r % 2)
	m.open_cards()
	var mirror := PvpRun.new()
	mirror.load_state(JSON.parse_string(JSON.stringify(m.runs[0].state(true))))
	assert_eq(mirror.weapons, m.runs[0].weapons)
	assert_eq(mirror.taken, m.runs[0].taken)
	assert_eq(mirror.cards.size(), 3)
	for key: String in mirror.stats:
		assert_eq(str(mirror.stats[key]), str(m.runs[0].stats[key]), key)
	assert_eq(PvpMatch.new(5, 11).runs[0].stats.max_rider, PvpRun.HEALTH, "antes das cartas")


## ADR-140: a pesada vem na metade, para todos, e só ela.
func test_heavy_comes_in_the_middle() -> void:
	for pair: Array in [[1, 0], [3, 1], [5, 2], [7, 3]]:
		var m := PvpMatch.new(pair[0], 4)
		for run in m.runs:
			run.start_as(SkillCatalog.TEMPO)
		for r in int(pair[1]) + 2:
			m.open_cards()
			for run in m.runs:
				assert_eq(run.choosing_heavy(), r == pair[1], "melhor de %d, round %d" % [pair[0], r + 1])
			m.pick_for_absent()
			m.round_index += 1
		assert_eq(m.runs[1].weapons.size(), 3)
	var bare := PvpMatch.new(5, 4, PvpMatch.DUEL, 2, {"cards": 0})
	assert_eq(bare.picks_after_open(), 0)
	bare.round_index = 2
	assert_eq(bare.picks_after_open(), 1, "sem cartas, a pesada ainda vem")
	bare = PvpMatch.new(5, 4, PvpMatch.DUEL, 2, {"cards": 0, "arsenal": 2})
	bare.round_index = 2
	assert_eq(bare.picks_after_open(), 0, "sem pesadas na sala, não")
	var hunt := PvpMatch.new(5, 4, PvpMatch.HUNT, 2)
	hunt.stage = 2
	hunt.open_cards()
	assert_true(hunt.runs[0].choosing_heavy())


func _arena(players: int = 4, rounds: int = 5) -> PvpMatch:
	return PvpMatch.new(rounds, 5, PvpMatch.ARENA, players)


## Sobreviver paga por adversário que caiu antes; derrubar e bater mais também pagam.
func test_arena_points() -> void:
	var m := _arena()
	m.finish_arena([INF, 30.0, 20.0, 10.0], [-1, 0, 1, 1], [50.0, 90.0, 5.0, 0.0], [true, true, true, true])
	assert_eq(m.scores, [4, 5, 1, 0] as Array[int], "3+1 / 2+2+1 / 1 / 0")
	assert_eq(m.kills, [1, 2, 0, 0] as Array[int])
	assert_eq(m.bonus, [0, 0, 1, 2] as Array[int], "quem está atrás troca mais")
	assert_eq(m.leader(), 1)
	# Derrubar o líder vale um a mais.
	m.finish_arena([INF, 5.0, 6.0, 7.0], [-1, 3, -1, -1], [0.0, 0.0, 0.0, 9.0], [true, true, true, true])
	assert_eq(m.last_gain[3], 2 + 2 + 1)


func test_arena_ties_and_absent() -> void:
	var m := _arena(3)
	m.finish_arena([20.0, 20.0, -1.0], [-1, -1, -1], [0.0, 0.0, 0.0], [true, true, false])
	assert_eq(m.scores, [0, 0, 0] as Array[int], "caíram juntos e o terceiro nem jogou")
	assert_eq(m.leader(), -1)


func test_arena_last_round_is_double_and_ends() -> void:
	var m := _arena(2, 3)
	for i in 2:
		m.finish_arena([INF, 5.0], [-1, 0], [10.0, 1.0], [true, true])
	assert_false(m.is_over())
	assert_true(m.is_match_point())
	m.finish_arena([5.0, INF], [1, -1], [1.0, 10.0], [true, true])
	assert_true(m.is_over())
	assert_eq(m.last_gain[1], 2 * 3, "sobreviver, derrubar e derrubar o líder, em dobro")
	assert_eq(m.winner(), 1)


func test_hunt_stages_lives_and_growth() -> void:
	var solo := PvpMatch.new(5, 2, PvpMatch.HUNT, 1)
	var four := PvpMatch.new(5, 2, PvpMatch.HUNT, 4)
	assert_true(four.boss_health() > solo.boss_health() * 2.5)
	assert_true(four.boss_health() < solo.boss_health() * 4.0, "em equipe rende um pouco mais")
	assert_eq(solo.stages[3], [&"blindado"])
	assert_eq(solo.stages[4].size(), 2)
	solo.open_cards()
	assert_eq(solo.picks_left[0], 2)
	solo.finish_hunt(false, [], [10.0])
	assert_eq([solo.stage, solo.lives, solo.picks_after_open()], [0, 2, 1], "repetir a etapa dá só a geral")
	for i in 5:
		assert_false(solo.is_over())
		solo.finish_hunt(true, [0], [10.0])
	assert_true(solo.is_over())
	assert_eq(solo.winner(), 0)
	for i in 3:
		four.finish_hunt(false, [], [0.0, 0.0, 0.0, 0.0])
	assert_true(four.is_over())
	assert_eq(four.winner(), -1)


func test_crowd_upgrades_only_with_a_crowd() -> void:
	assert_true(PvpRun.banned_in(PvpMatch.ARENA, 2).has(&"ricochete"))
	assert_false(PvpRun.banned_in(PvpMatch.ARENA, 4).has(&"ricochete"))
	assert_true(PvpRun.banned_in(PvpMatch.ARENA, 4).has(&"caca_chefes"))
	assert_false(PvpRun.banned_in(PvpMatch.HUNT, 1).has(&"caca_chefes"))


## ADR-158: a raridade não depende do round, só a do que pode decidir é melhor.
func test_rarity_is_the_same_every_round() -> void:
	var m := PvpMatch.new(5, 21)
	for r in 2:
		m.round_index = r
		var n := [0, 0, 0]
		for k in 3000:
			n[m._roll_tier()] += 1
		for t in 3:
			assert_almost_eq(n[t] / 30.0, PvpMatch.TIERS[t], 4.0, "round %d, raridade %d" % [r + 1, t])
	m.scores[0] = 2
	for k in 100:
		assert_true(m._roll_tier() > UpgradeCatalog.SILVER)
