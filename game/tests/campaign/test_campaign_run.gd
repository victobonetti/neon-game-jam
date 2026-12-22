extends "res://tests/test_case.gd"
## ADR-45, ADR-64 e ADR-67: corrida do roguelike: 12 lutas geradas em 3 atos (Anel, Serra,
## Brejo), chefe na 4ª luta de cada ato, melhorias e cura entre lutas.


func test_twelve_generated_fights_bosses_fourth_on_each_map() -> void:
	var maps: Array[StringName] = [&"anel", &"serra", &"brejo"]
	for seed_value in [0, 7, 1234, 9999]:
		var levels := CampaignRun.generate(seed_value)
		assert_eq(levels.size(), 12, "12 lutas")
		var bosses: Array[StringName] = []
		for i in 12:
			var l: Dictionary = levels[i]
			assert_eq(l.map, maps[i / 4], "4 lutas por mapa (%d)" % (i + 1))
			assert_eq(l.has("boss"), i % 4 == 3, "chefe só na 4ª luta de cada mapa (%d)" % (i + 1))
			if l.has("boss"):
				bosses.append(l.boss)
			else:
				assert_true(l.rivals.size() >= 1 and l.rivals.size() <= 3, "1 a 3 rivais")
				for r: StringName in l.rivals:
					assert_true(CampaignRun.RIVALS.has(r), "perfil %s existe" % r)
			assert_true(l.name != "" and l.hint != "", "nome e dica")
		assert_eq(bosses.size(), 3, "um chefe por ato")
		var first_two := [bosses[0], bosses[1]]
		assert_true(bosses[0] != bosses[1], "sem repetir")
		for b: StringName in first_two:
			assert_true(b in [&"ariete", &"rainha", &"sahur"], "atos 1 e 2: Aríete, Rainha ou o raro Sahur")
		assert_eq(bosses[2], &"blindado", "o Blindado só pode sair no 3º ato (ADR-68)")


## ADR-68: um chefe só sai a partir do ato dele; os outros sorteiam a ordem.
func test_boss_pool_respects_first_act() -> void:
	var firsts := {}
	for seed_value in range(40):
		var r := RandomNumberGenerator.new()
		r.seed = seed_value
		var picked := CampaignRun.pick_bosses(r)
		assert_true(picked[0] != &"blindado" and picked[1] != &"blindado", "Blindado fora dos atos 1 e 2")
		firsts[picked[0]] = true
	assert_true(firsts.has(&"ariete") and firsts.has(&"rainha"), "Aríete e Rainha se revezam no 1º ato")


func test_generation_is_random_but_reproducible() -> void:
	var a := CampaignRun.generate(42)
	var b := CampaignRun.generate(42)
	assert_eq(str(a), str(b), "mesma semente, mesmas lutas")
	var different := 0
	for seed_value in range(1, 30):
		if str(CampaignRun.generate(seed_value)) != str(a):
			different += 1
	assert_true(different >= 25, "sementes diferentes, corridas diferentes (%d)" % different)


func test_later_fights_are_harder() -> void:
	for seed_value in range(0, 20):
		var levels := CampaignRun.generate(seed_value)
		var cost := func(l: Dictionary) -> int:
			var total := 0
			for r: StringName in l.rivals:
				total += int(CampaignRun.POOL[r].cost)
			return total
		assert_true(cost.call(levels[0]) < cost.call(levels[6]), "a luta 7 pesa mais que a 1")
		assert_true(levels[7].health_scale > levels[3].health_scale, "o segundo chefe vem mais forte")
		assert_true(levels[7].dmg_scale > levels[3].dmg_scale, "e bate mais")


func test_weapons_drop_without_repeating() -> void:
	var levels := CampaignRun.generate(5)
	var seen: Array = []
	for l: Dictionary in levels:
		if l.has("reward"):
			assert_false(seen.has(l.reward), "arma não repete")
			assert_true(CampaignRun.WEAPON_POOL.has(l.reward))
			seen.append(l.reward)
	assert_eq(seen.size(), CampaignRun.WEAPON_POOL.size(), "todas as seis armas numa corrida de 12 lutas (ADR-72)")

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


func test_extended_magazine_needs_the_pistol() -> void:
	var run := CampaignRun.start()
	for k in 30:
		for u: Dictionary in run.offer():
			assert_true(u.id != &"pente", "sem pistola, sem pente")
	run.receive(&"pistola")
	var seen := false
	for k in 60:
		for u: Dictionary in run.offer():
			seen = seen or u.id == &"pente"
	assert_true(seen, "com a pistola, o pente aparece")


func test_codes_jump_to_level_and_keep_the_seed() -> void:
	for i in CampaignRun.CODES.size():
		assert_eq(CampaignRun.level_for_code(CampaignRun.CODES[i]), i, "código %s leva à luta %d" % [CampaignRun.CODES[i], i + 1])
	assert_eq(CampaignRun.level_for_code("  gatilho "), 4, "minúsculas e espaços")
	assert_eq(CampaignRun.level_for_code("faísca"), 1, "acento")
	assert_eq(CampaignRun.level_for_code("xyz"), -1, "inválido")
	assert_eq(CampaignRun.parse_code("chifre-1234"), {"level": 3, "seed": 1234}, "com semente")
	assert_true(CampaignRun.parse_code("chifre-abc").is_empty(), "número inválido")
	var run := CampaignRun.start(77)
	assert_eq(run.levels[2].code, "MURALHA-77", "o código mostrado traz a semente")
	var again := CampaignRun.start_at(2, 77)
	assert_eq(str(again.level_data()), str(run.levels[2]), "o código refaz a mesma luta")


func test_start_at_grants_skipped_rewards() -> void:
	var run := CampaignRun.start_at(4, 321)
	assert_eq(run.level, 4, "começa na luta 5")
	var expected := 0
	for i in 4:
		if run.levels[i].has("reward"):
			expected += 1
	assert_eq(run.weapons.size(), mini(expected, Loadout.MAX_SLOTS), "ganha as armas das lutas puladas")
	assert_eq(run.taken.size(), 4, "uma melhoria por luta pulada")
	assert_eq(run.rider, run.stats.max_rider, "vida cheia")
	var first := CampaignRun.start_at(0)
	assert_true(first.weapons.is_empty() and first.taken.is_empty(), "luta 1 sem bônus")


## ADR-65: a vida dos rivais varia com a luta. O primeiro chefe vem enfraquecido, o segundo
## reforçado, qualquer que seja a ordem.
func test_health_scales_with_the_level() -> void:
	for i in range(1, CampaignRun.LEVEL_COUNT):
		if i % 4 == 3 or i % 4 == 0:
			continue  # cada chefe tem a vida acertada à mão; o ato seguinte recomeça a curva
		assert_true(CampaignRun.health_scale(i) > CampaignRun.health_scale(i - 1), "luta %d mais forte que a %d" % [i + 1, i])
	assert_true(CampaignRun.health_scale(3) < 1.0, "primeiro chefe enfraquecido")
	assert_true(CampaignRun.health_scale(7) > 1.0, "segundo chefe reforçado")
	assert_true(CampaignRun.health_scale(4) > CampaignRun.health_scale(2), "a Serra começa acima do Anel")
	assert_true(CampaignRun.health_scale(8) > CampaignRun.health_scale(6), "o Brejo começa acima da Serra")
	for seed_value in [3, 42]:
		var levels := CampaignRun.generate(seed_value)
		var first: float = CampaignRun.RIVALS[levels[3].boss].health * float(levels[3].health_scale)
		var second: float = CampaignRun.RIVALS[levels[7].boss].health * float(levels[7].health_scale)
		assert_true(second > first, "o segundo chefe tem mais vida que o primeiro (%.0f > %.0f)" % [second, first])


## ADR-71: Tung Tung Tung Sahur é raro: nunca no sorteio normal, só em ~8% das corridas no
## lugar do chefe do 1º ou 2º ato; o código SAHUR leva direto a ele.
func test_sahur_is_rare_and_reachable_by_code() -> void:
	var count := 0
	for seed_value in range(400):
		var levels := CampaignRun.generate(seed_value)
		var seen := 0
		for i in [3, 7, 11]:
			if levels[i].boss == &"sahur":
				seen += 1
				assert_true(i != 11, "nunca no lugar do Blindado")
		assert_true(seen <= 1, "no máximo um por corrida")
		count += seen
	assert_true(count >= 12 and count <= 60, "raro: %d em 400 corridas" % count)
	var r := RandomNumberGenerator.new()
	for k in 30:
		r.seed = k
		assert_false(CampaignRun.pick_bosses(r).has(&"sahur"), "fora do sorteio normal")
	var code := CampaignRun.parse_code("sahur-12")
	assert_eq(int(code.level), 3)
	assert_eq(int(code.seed), 12)
	assert_true(code.get("sahur", false))
	var run := CampaignRun.start_at(int(code.level), int(code.seed))
	run.make_sahur(3)
	assert_eq(run.level_data().boss, &"sahur")
	assert_eq(run.level_data().name, "TUNG TUNG TUNG SAHUR")
	assert_true(CampaignRun.RIVALS[&"sahur"].has("sword"), "usa o bastão (mecânica da espada)")
	assert_almost_eq(float(CampaignRun.RIVALS[&"sahur"].read), float(CampaignRun.RIVALS[&"lacaio"].read), 0.001, "cérebro de lacaio")
	CampaignRun.current = null
