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


func test_opening_gives_two_picks_and_then_one() -> void:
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
	assert_eq(m.picks_left[0], 1)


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
	for id in PvpRun.BANNED:
		assert_false(UpgradeCatalog.find(id).is_empty(), "%s existe" % id)
	for s in 60:
		var run := PvpRun.new()
		run.rng.seed = s
		run.forced_tier = s % 3
		run.deal()
		for i in 3:
			run.reroll(i)
		for c in run.cards:
			assert_false(c.has("id") and PvpRun.BANNED.has(c.id), str(c.get("id")))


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
	assert_true(m.runs[0].stats.max_rider >= PvpRun.HEALTH)
