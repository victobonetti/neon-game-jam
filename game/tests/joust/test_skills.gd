extends "res://tests/test_case.gd"
## ADR-97: as três skills e as melhorias de cada uma, no árbitro.

const JoustReferee := preload("res://src/joust/joust_referee.gd")
const RivalBike := preload("res://src/vehicle/rival_bike.gd")
const DT := 1.0 / 120.0

var ref: Node
var bikes: Array[Node3D] = []
var f: Array


## Jogador e dois rivais de frente, longe um do outro.
func _arena(skill: StringName, perks: Array[StringName] = [], gap := 20.0) -> void:
	var track := RingTrack.new()
	ref = JoustReferee.new()
	ref.rules = JoustRules.new()
	bikes = []
	for i in 3:
		var b: Node3D = RivalBike.new()
		b.server_side = true
		b.setup(track, BikeStats.new(), null, ref.rules, gap * i, 0.0, 1 if i == 0 else -1)
		bikes.append(b)
		ref.add_fighter(b, Color.RED)
	f = ref.get("fighters")
	f[0].skill = skill
	f[0].perks = perks
	ref.energy = 1.0


func _done() -> void:
	for b in bikes:
		b.free()
	ref.free()


func _hit(target: int, owner: int) -> float:
	var before: float = f[target].rider
	ref._hurt(target, owner, 10.0, 0.0, &"melee")
	return before - f[target].rider


func _wait(seconds: float) -> void:
	for i in ceili(seconds / DT):
		for b in bikes:
			b.sim.hit_wall = false
		ref.step(DT)


func test_ghost_slows_the_others_and_nothing_hurts() -> void:
	_arena(SkillCatalog.FANTASMA)
	f[2].is_boss = true
	ref.use_skill()
	assert_almost_eq(ref.energy, 0.0, 0.001, "gasta a carga inteira")
	assert_almost_eq(bikes[1].time_rate, SkillCatalog.DRAG, 0.001)
	assert_almost_eq(bikes[2].time_rate, SkillCatalog.DRAG_BOSS, 0.001, "chefe resiste")
	assert_almost_eq(bikes[0].time_rate, 1.0, 0.001)
	assert_true(bikes[0].sim.boost_speed > bikes[0].sim.stats.max_speed, "mais rápido")
	assert_eq(_hit(0, 1), 0.0, "intocável")
	assert_eq(_hit(1, 0), 10.0, "mas bate")
	ref.energy = 1.0
	ref.use_skill()
	assert_eq(ref.energy, 1.0, "não usa duas de uma vez")
	_wait(SkillCatalog.GHOST_TIME + 0.05)
	assert_almost_eq(bikes[1].time_rate, 1.0, 0.001)
	assert_eq(bikes[0].sim.boost_speed, 0.0)
	assert_true(_hit(0, 1) > 0.0, "acabou")
	_done()


## A mesma arrancada, lado a lado: quem usou abre distância.
func test_ghost_wins_a_race() -> void:
	_arena(SkillCatalog.FANTASMA)
	for b in bikes:
		b.sim.speed = b.sim.stats.max_speed
	var from := [bikes[0].sim.s, bikes[1].sim.s]
	ref.use_skill()
	var full := BikeIntent.new(1.0, 0.0, 0.0)
	for i in 120:
		for b in bikes:
			b.sim.step(full, DT * b.time_rate)
	var half: float = bikes[0].sim.track.length() * 0.5
	var mine := absf(wrapf(bikes[0].sim.s - from[0], -half, half))
	var theirs := absf(wrapf(bikes[1].sim.s - from[1], -half, half))
	assert_true(mine > theirs * 2.0, "%.0f m contra %.0f m em 1 s" % [mine, theirs])
	_done()


func test_ghost_passes_through_bikes() -> void:
	for haunts: bool in [false, true]:
		var perks: Array[StringName] = []
		if haunts:
			perks.append(&"assombracao")
		_arena(SkillCatalog.FANTASMA, perks, 30.0)
		bikes[1].sim.s = 0.2
		ref.use_skill()
		for i in 10:
			ref._check_collisions(DT)
		assert_eq(f[0].rider, 100.0, "não bate")
		if haunts:
			assert_almost_eq(f[1].rider, 100.0 - SkillCatalog.GHOST_TOUCH * 1.25, 0.01, "fere uma vez só")
		else:
			assert_eq(f[1].rider, 100.0)
		_done()


func test_pulse_drops_the_guard_of_who_is_near() -> void:
	_arena(SkillCatalog.PULSO, [], 25.0)
	bikes[1].lance_state.shielding = true
	ref.use_skill()
	assert_false(bikes[1].lance_state.shielding, "aura apagada")
	bikes[1].lance_state.step(false, true, DT, ref.rules)
	assert_false(bikes[1].lance_state.shielding, "e não acende")
	assert_almost_eq(_hit(1, 0), 14.0, 0.01, "+40%")
	assert_almost_eq(_hit(1, 2), 14.0, 0.01, "de quem for")
	assert_almost_eq(_hit(2, 0), 10.0, 0.01, "o de longe não")
	_wait(SkillCatalog.PULSE_TIME + 0.05)
	assert_almost_eq(_hit(1, 0), 10.0, 0.01, "passou")
	bikes[1].lance_state.guard_lock = 0.0
	_done()
	_arena(SkillCatalog.PULSO, [&"onda_larga", &"ponto_fraco", &"descarga"] as Array[StringName], 20.0)
	ref.use_skill()
	assert_almost_eq(f[2].rider, 100.0 - SkillCatalog.PULSE_SHOCK * 1.8, 0.01, "alcança 40 m e dá choque")
	assert_almost_eq(_hit(2, 0), 18.0, 0.01, "+80%")
	_done()


func test_cards_only_help_the_chosen_skill() -> void:
	for id in SkillCatalog.IDS:
		var tiers := {}
		for u: Dictionary in UpgradeCatalog.ALL:
			if u.get("skill", &"-") == id:
				tiers[int(u.tier)] = true
				for other in SkillCatalog.IDS:
					assert_eq(UpgradeCatalog.fits(u, [WeaponCatalog.LANCE], other), other == id, "%s com %s" % [u.id, other])
		assert_eq(tiers.size(), 3, "%s tem prata, ouro e prismática" % id)
	var run := CampaignRun.new()
	run.skill = SkillCatalog.PULSO
	var seen := {}
	for k in 400:
		run.cards = []
		var u := run.pick_upgrade(k % 3, false)
		if u.has("skill"):
			seen[u.id] = true
	assert_true(seen.has(&"onda_larga") and seen.has(&"descarga") and seen.has(&"ponto_fraco") and seen.has(&"celula"), "as cartas aparecem: %s" % [seen.keys()])
	assert_false(seen.has(&"vulto") or seen.has(&"ampulheta"), "as das outras, não")


func test_refill_and_recharge_cards() -> void:
	_arena(SkillCatalog.PULSO)
	f[0].skill_refill = 0.15
	ref._skill_hit(0)
	assert_almost_eq(ref.energy, 1.0, 0.001)
	ref.use_skill()
	ref._skill_hit(0)
	assert_almost_eq(ref.energy, 0.15, 0.001, "refluxo só com a skill valendo")
	_wait(SkillCatalog.PULSE_TIME + 0.1)
	var now: float = ref.energy
	ref._skill_hit(0)
	assert_almost_eq(ref.energy, now, 0.001)
	ref.energy = 0.0
	f[0].skill_recharge = 0.5
	_wait(3.0)
	assert_almost_eq(ref.energy, 3.0 / (SkillCatalog.recharge(SkillCatalog.PULSO) * 0.5), 0.01)
	_done()
	assert_eq(SkillCatalog.start_charge([&"bateria"]), 1.0)


func test_choosing_starts_the_run_with_it() -> void:
	var before := SkillCatalog.chosen
	var root := (Engine.get_main_loop() as SceneTree).root
	var picked := []
	var screen := SkillSelect.open(root, func() -> void: picked.append(SkillCatalog.chosen))
	screen._choose(SkillCatalog.FANTASMA)
	assert_eq(picked, [SkillCatalog.FANTASMA])
	assert_eq(CampaignRun.start(3).skill, SkillCatalog.FANTASMA, "a corrida nasce com ela")
	SkillCatalog.choose(before)
	CampaignRun.current = null
