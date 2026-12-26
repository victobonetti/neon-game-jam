extends "res://tests/test_case.gd"
## ADR-134: a corrida e o histórico guardados no aparelho.


func _use(path: String) -> void:
	RunSave.path = "user://teste_%s_corrida.cfg" % path
	History.path = "user://teste_%s_historico.cfg" % path


func _done() -> void:
	RunSave.clear()
	DirAccess.remove_absolute(History.path)
	RunSave.path = "user://corrida.cfg"
	History.path = "user://historico.cfg"


func test_run_comes_back_the_same() -> void:
	_use("volta")
	var before := CampaignRun.current
	assert_true(RunSave.read() == null, "sem arquivo, sem corrida")
	var run := CampaignRun.start_at(6, 1234)
	run.rider = 41.0
	run.dealt = 512.0
	run.deal()
	run.reroll(1)
	RunSave.store(run)
	var back := RunSave.read()
	for key: String in RunSave.FIELDS + ["levels"]:
		assert_eq(back.get(key), run.get(key), key)
	for key: String in run.stats:  # o arquivo guarda 0,45 onde a conta deu 0,44999…: a última casa pode mudar
		if run.stats[key] is float:
			assert_almost_eq(back.stats[key], run.stats[key], 1e-9, key)
		else:
			assert_eq(back.stats[key], run.stats[key], key)
	run.take(run.cards[0])
	back.take(back.cards[0])
	assert_eq(back.deal(), run.deal(), "a sorte continua a mesma: sair e voltar não muda as cartas")
	RunSave.clear()
	assert_true(RunSave.read() == null)
	CampaignRun.current = before
	_done()


func test_sahur_by_code_survives_the_trip() -> void:
	_use("sahur")
	var before := CampaignRun.current
	for seed_value in 12:
		var run := CampaignRun.start_at(3, seed_value)
		if seed_value % 2 == 0:
			run.make_sahur(3)
		assert_true(run.levels[3].boss != run.levels[7].boss, "sem repetir")
		RunSave.store(run)
		assert_eq(RunSave.read().levels, run.levels)
	CampaignRun.current = before
	_done()


## ADR-170: quem parou no Universo Torcido quando eram 16 lutas continua nele.
func test_run_from_before_the_metro_keeps_its_act() -> void:
	_use("metro")
	var before := CampaignRun.current
	for at: Array in [[11, 11], [12, 16], [15, 19]]:
		RunSave.store(CampaignRun.start_at(at[0], 5))
		assert_eq(RunSave.read().level, at[0], "corrida nova fica onde estava")
		var file := ConfigFile.new()
		file.load(RunSave.path)
		file.erase_section_key("run", "fights")
		file.save(RunSave.path)
		assert_eq(RunSave.read().level, at[1])
	CampaignRun.current = before
	_done()


func test_broken_or_old_file_does_not_break_the_game() -> void:
	_use("ruim")
	var before := CampaignRun.current
	var f := FileAccess.open(RunSave.path, FileAccess.WRITE)
	f.store_string("[run]\nformat=1\nlevel=3\n")
	f.close()
	assert_true(RunSave.read() == null, "arquivo incompleto")
	var run := CampaignRun.start_at(4, 9)
	run.deal()
	RunSave.store(run)
	var file := ConfigFile.new()
	file.load(RunSave.path)
	file.set_value("run", "taken", [&"nao_existe_mais"])
	file.set_value("run", "weapons", [&"arma_extinta"])
	file.set_value("run", "cards", [{"id": &"nao_existe_mais"}])
	file.save(RunSave.path)
	var back := RunSave.read()
	assert_eq(back.taken.size(), 0)
	assert_eq(back.weapons, [WeaponCatalog.LANCE, SkillCatalog.kit_of(back.skill)[1]] as Array[StringName], "corrida antiga ganha a secundária")
	assert_true(back.cards.size() > 0, "outra mão no lugar da que sumiu")
	CampaignRun.current = before
	_done()


func test_history_keeps_the_last_and_sums_all() -> void:
	_use("hist")
	var end := {"winner": 0, "ranks": [0.0, 1.0], "scores": [3.0, 1.0], "kills": [3.0, 1.0], "damage": [420.0, 200.0]}
	for i in History.KEEP + 3:
		History.add_match(PvpMatch.DUEL, ["EU", "ANA"], [3, 1], end)
	History.add_match(PvpMatch.DUEL, ["EU", "ANA"], [0, 2])
	var list := History.entries(History.ONLINE)
	var sums := History.totals(History.ONLINE)
	assert_eq(list.size(), History.KEEP)
	assert_eq([sums.count, sums.wins, sums.streak, sums.best_streak], [History.KEEP + 4, History.KEEP + 3, 0, History.KEEP + 3])
	assert_eq(HistoryPage.match_cells(list[0])[0], "SAIU")
	assert_eq(HistoryPage.match_cells(list[1]).slice(2), ["DUELO", "3 x 1 contra ANA"])
	History.add_match(PvpMatch.HUNT, ["EU", "ANA"], [0, 0], end.merged({"winner": -1, "stage": 2}, true))
	assert_eq(HistoryPage.match_cells(History.entries(History.ONLINE)[0])[0], "DERROTA", "na Caçada não há empate")
	var before := CampaignRun.current
	var run := CampaignRun.start_at(5, 3)
	History.add_run(run, false)
	assert_eq(int(History.totals(History.RUNS).best), 6)
	assert_eq(HistoryPage.run_cells(History.entries(History.RUNS)[0])[0], "CAIU")
	var page := HistoryPage.open((Engine.get_main_loop() as SceneTree).root)
	if page.get_child_count() == 0:
		page._ready()
	page.show_kind(History.RUNS)
	page.free()
	CampaignRun.current = before
	_done()
