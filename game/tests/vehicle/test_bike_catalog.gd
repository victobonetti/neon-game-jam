extends "res://tests/test_case.gd"
## ADR-189: a moto escolhida antes da partida.

const STATS := preload("res://src/vehicle/bike_stats_default.tres")
const TestRoom := preload("res://tests/net/test_pvp_room.gd")


func _run(bike: StringName) -> CampaignRun:
	var run := CampaignRun.new()
	run.start_as(SkillCatalog.TEMPO, [], bike)
	return run


func test_leao_is_the_bike_as_it_was() -> void:
	var run := _run(BikeCatalog.LEAO)
	assert_eq(run.stats, CampaignRun.new().stats)
	assert_eq(run.bike_stats(STATS).max_speed, STATS.max_speed)
	assert_eq(run.bike_stats(STATS).acceleration, STATS.acceleration)


## Cada uma ganha em algo, perde em algo, e nada passa de um quarto.
func test_every_other_bike_is_a_light_trade() -> void:
	for id: StringName in [BikeCatalog.ESTRELA, BikeCatalog.JAVALI]:
		var ratios := BikeCatalog.lines(id, CampaignRun.new()).map(func(l: Dictionary) -> float: return l.ratio)
		assert_true(ratios.max() > 1.0 and ratios.min() < 1.0, str(id))
		assert_true(ratios.max() <= 1.26 and ratios.min() >= 0.8, "%s: %s" % [id, ratios])
	assert_eq(STATS.max_speed, 58.0, "os números de todos não mudam")


func test_the_run_starts_full_and_upgrades_add_up() -> void:
	var run := _run(BikeCatalog.JAVALI)
	assert_almost_eq(run.stats.max_machine, CampaignRun.BASE_HEALTH * 1.2, 0.01)
	assert_eq([run.rider, run.machine], [run.stats.max_rider, run.stats.max_machine])
	run.apply(&"chassi")
	run.apply(&"motor")
	assert_almost_eq(run.stats.max_machine, CampaignRun.BASE_HEALTH * 1.2 + 25.0, 0.01)
	assert_almost_eq(run.bike_stats(STATS).max_speed, STATS.max_speed * 0.94 * 1.08, 0.01)


func test_a_saved_run_keeps_its_bike() -> void:
	var was := RunSave.path
	RunSave.path = "user://teste_moto.cfg"
	CampaignRun.start(5)
	var run := CampaignRun.current
	run.start_as(SkillCatalog.TEMPO, [], BikeCatalog.ESTRELA)
	RunSave.store(run)
	var back := RunSave.read()
	assert_eq(back.bike, BikeCatalog.ESTRELA)
	assert_eq(back.stats.max_machine, run.stats.max_machine)
	RunSave.clear()
	RunSave.path = was
	CampaignRun.current = null


func test_the_server_uses_it_and_everyone_sees_it() -> void:
	var room := PvpRoom.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(room)
	room.mode = PvpMatch.DUEL
	room.now = 100.0
	room.add_seat("ANA", "a", TestRoom.Peer.new(), SkillCatalog.TEMPO, [], BikeCatalog.JAVALI)
	room.add_seat("BIA", "b", TestRoom.Peer.new())
	room.handle(1, {"m": "skill", "skill": "pulso", "bike": "estrela"}, 100.0)
	assert_eq(room.seats[1].bike, BikeCatalog.ESTRELA)
	room.handle(1, {"m": "skill", "skill": "pulso", "bike": {"x": 1}}, 100.0)
	assert_eq(room.seats[1].bike, BikeCatalog.LEAO, "o que não existe vira a de sempre")
	room.begin(100.0)
	var run := room.game.runs[0]
	assert_almost_eq(run.stats.max_machine, PvpRun.HEALTH * 1.2, 0.01)
	var mirror := PvpRun.new()
	mirror.load_state(JSON.parse_string(JSON.stringify(run.state(false))))
	assert_eq(mirror.bike, BikeCatalog.JAVALI)
	assert_eq(mirror.stats, run.stats)
	assert_eq(mirror.bike_stats(STATS).max_speed, run.bike_stats(STATS).max_speed)
	room.phase = PvpRoom.Phase.DONE
	room.handle(0, {"m": "skill", "skill": "tempo", "bike": "estrela"}, 101.0)
	assert_eq(room.seats[0].bike, BikeCatalog.ESTRELA, "no fim, troca para a revanche")
	room.free()


func test_sandbox_upgrades_keep_the_bike() -> void:
	var run := SandboxRun.new()
	run.bike = BikeCatalog.ESTRELA
	run.set_taken([&"chassi"])
	assert_almost_eq(run.stats.max_machine, CampaignRun.BASE_HEALTH * 0.9 + 25.0, 0.01)


func test_recommended_comes_first() -> void:
	for skill in SkillCatalog.IDS:
		var ids := BikeCatalog.best_first(skill)
		assert_eq(ids[0], BikeCatalog.FOR_CLASS[skill])
		assert_eq(ids.size(), BikeCatalog.IDS.size())
