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


func test_ghost_hits_harder_and_nothing_hurts() -> void:
	_arena(SkillCatalog.FANTASMA)
	ref._drag(0, SkillCatalog.PULSE_DRAG, 5.0)
	ref._open_guard(0, 5.0, 1.5)
	ref.use_skill()
	assert_almost_eq(ref.energy, 0.0, 0.001, "gasta a carga inteira")
	assert_false(f[0].opened(ref.clock), "solta do Pulso")
	assert_true(bikes[0].sim.boost_speed > bikes[0].sim.stats.max_speed, "mais rápido")
	assert_eq(_hit(0, 1), 0.0, "intocável")
	assert_almost_eq(_hit(1, 0), 12.0, 0.01, "e bate mais forte")
	var had: float = f[1].rider
	ref._hurt(1, 0, 10.0, 0.0, &"fire")
	assert_almost_eq(had - f[1].rider, 14.0, 0.01, "fogo ganha mais")
	ref.energy = 1.0
	ref.use_skill()
	assert_eq(ref.energy, 1.0, "não usa duas de uma vez")
	_wait(0.3)
	for b in bikes:
		assert_almost_eq(b.sim.pace, 1.0, 0.001, "ninguém fica lento")
	_wait(SkillCatalog.GHOST_TIME - 0.25)
	assert_eq(bikes[0].sim.boost_speed, 0.0)
	assert_true(_hit(0, 1) > 0.0, "acabou")
	assert_almost_eq(_hit(1, 0), 12.0, 0.01, "o golpe forte ainda vale")
	_wait(SkillCatalog.GHOST_LINGER)
	assert_almost_eq(_hit(1, 0), 10.0, 0.01, "por 2 s")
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
			assert_almost_eq(f[1].rider, 100.0 - SkillCatalog.GHOST_TOUCH * 1.45, 0.01, "fere uma vez só")
		else:
			assert_eq(f[1].rider, 100.0)
		_done()


func test_pulse_drops_the_guard_of_who_is_near() -> void:
	_arena(SkillCatalog.PULSO, [], 15.0)
	bikes[1].lance_state.shielding = true
	ref.use_skill()
	assert_false(bikes[1].lance_state.shielding, "aura apagada")
	bikes[1].lance_state.step(false, true, DT, ref.rules)
	assert_false(bikes[1].lance_state.shielding, "e não acende")
	assert_almost_eq(_hit(1, 0), 10.0, 0.01, "sem dano a mais")
	_wait(0.3)
	assert_almost_eq(bikes[1].sim.pace, SkillCatalog.PULSE_DRAG, 0.001, "moto a 20%")
	assert_almost_eq(bikes[2].sim.pace, 1.0, 0.001, "o de longe não")
	assert_almost_eq(bikes[0].sim.pace, 1.0, 0.001, "nem quem usou")
	_wait(SkillCatalog.PULSE_TIME)
	assert_almost_eq(bikes[1].sim.pace, 1.0, 0.001, "passou")
	bikes[1].lance_state.guard_lock = 0.0
	_done()
	_arena(SkillCatalog.PULSO, [&"onda_larga", &"ponto_fraco", &"descarga"] as Array[StringName], 13.0)
	ref.use_skill()
	assert_almost_eq(f[2].rider, 100.0 - SkillCatalog.PULSE_SHOCK * 1.5, 0.01, "alcança 28 m e dá choque")
	assert_almost_eq(_hit(2, 0), 15.0, 0.01, "+50%")
	_done()


## A moto quase para; as armas e o sumiço do desequilíbrio seguem no tempo normal.
func test_pulse_slows_only_the_bike() -> void:
	_arena(SkillCatalog.PULSO)
	var full := BikeIntent.new(1.0, 0.0, 0.0)
	var moved := []
	for pace: float in [1.0, SkillCatalog.PULSE_DRAG]:
		var sim: BikeSim = bikes[1].sim
		sim.speed = sim.stats.max_speed
		sim.pace = pace
		sim.stagger = 0.4
		var from := sim.world_position()
		for i in 60:
			sim.step(full, DT)
		moved.append(from.distance_to(sim.world_position()))
		assert_almost_eq(sim.stagger, 0.0, 0.001, "o controle volta na hora de sempre")
	assert_almost_eq(moved[1] / moved[0], 0.2, 0.03, "%.1f m contra %.1f m" % [moved[1], moved[0]])
	_done()
	_arena(SkillCatalog.PULSO, [], 15.0)
	f[1].is_boss = true
	ref.use_skill()
	_wait(0.3)
	assert_almost_eq(bikes[1].sim.pace, SkillCatalog.PULSE_DRAG_BOSS, 0.001, "chefe resiste")
	ref.grant_boost(1)
	assert_almost_eq(bikes[1].sim.pace, 1.0, 0.001, "o boost solta")
	_done()


## ADR-139: no Fantasma, escudo aberto bate; fechado, atravessa.
func test_ghost_bashes_with_the_shield_open() -> void:
	for open: bool in [false, true]:
		_arena(SkillCatalog.FANTASMA, [], 30.0)
		var g := ShieldState.new()
		g.open = open
		f[0].guard = g
		bikes[0].sim.speed = 58.0
		bikes[1].sim.speed = 20.0
		bikes[1].sim.s = bikes[0].sim.track.wrap_s(bikes[0].sim.s + bikes[0].sim.direction * 1.2)
		ref.use_skill()
		ref._check_collisions(DT)
		assert_eq(f[1].rider < 90.0, open, "aberto %s: %.0f" % [open, f[1].rider])
		assert_eq(f[0].rider, 100.0)
		_done()


## ADR-139: o Pulso ajuda a colar, não a acertar a bomba.
func test_pulse_brakes_and_lets_go_of_the_nuke() -> void:
	_arena(SkillCatalog.PULSO, [], 15.0)
	ref.use_skill()
	_wait(0.3)
	assert_eq(bikes[0].sim.brake_scale, SkillCatalog.PULSE_BRAKE)
	assert_eq(bikes[1].sim.brake_scale, 1.0)
	assert_almost_eq(bikes[1].sim.pace, SkillCatalog.PULSE_DRAG, 0.001)
	ref.call_nuke(0, bikes[2].sim.world_position())
	_wait(0.3)
	assert_almost_eq(bikes[1].sim.pace, 1.0, 0.001, "a bomba solta")
	assert_true(f[1].opened(ref.clock), "mas segue sem guarda")
	ref.energy = 1.0
	ref.use_skill()
	_wait(0.3)
	assert_almost_eq(bikes[1].sim.pace, 1.0, 0.001, "com a bomba no ar não prende")
	_done()
	_arena(SkillCatalog.PULSO, [], 15.0)
	ref.use_skill()
	ref.explode(0, bikes[1].sim.world_position())
	_wait(0.3)
	assert_almost_eq(bikes[1].sim.pace, 1.0, 0.001, "explosão solta")
	_wait(SkillCatalog.PULSE_TIME)
	assert_eq(bikes[0].sim.brake_scale, 1.0, "o freio volta")
	_done()


func test_kit_is_always_valid() -> void:
	for id in SkillCatalog.IDS:
		assert_eq(SkillCatalog.clean_kit(id), Array(SkillCatalog.DATA[id].kit, TYPE_STRING_NAME, &"", null), "sem escolha, a recomendada")
		assert_eq(WeaponCatalog.slot_of(SkillCatalog.DATA[id].heavy), WeaponCatalog.HEAVY)
	var odd := SkillCatalog.clean_kit(SkillCatalog.PULSO, [WeaponCatalog.NUKE, 7, "x"])
	assert_eq(odd, [WeaponCatalog.SWORD, WeaponCatalog.SHOTGUN] as Array[StringName], "pedido estranho pela rede")
	assert_eq(SkillCatalog.clean_kit(SkillCatalog.TEMPO, "nada").size(), 2)
	assert_eq(SkillCatalog.clean_kit(SkillCatalog.TEMPO, ["machado", "rastro"]), [WeaponCatalog.AXE, WeaponCatalog.FIRE] as Array[StringName])
	assert_eq(SkillCatalog.clean_kit(SkillCatalog.PULSO, ["espada", "pistola"], PvpRules.banned_weapons({"arsenal": 1})), [WeaponCatalog.SWORD] as Array[StringName], "sala só de corpo a corpo")
	assert_eq(SkillCatalog.clean_kit(SkillCatalog.PULSO, ["espada", "pistola"], PvpRules.banned_weapons({"arsenal": 4})), [WeaponCatalog.LANCE] as Array[StringName], "sala só de bastonete")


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
		var u := run.pick_upgrade(k % 3, CampaignRun.Want.SELF)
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
	if screen.get_child_count() == 0:
		screen._ready()
	screen._choose(SkillCatalog.FANTASMA)
	assert_eq(picked, [], "faltam a moto e as armas")
	var rode := BikeCatalog.chosen
	assert_eq(screen._bikes.cards[0].bike, BikeCatalog.ESTRELA, "a recomendada é a primeira")
	assert_true(screen._bikes.cards[0].best)
	screen._bikes.choose(BikeCatalog.JAVALI)
	var had := SkillCatalog.kit_of(SkillCatalog.FANTASMA)
	assert_eq(screen._kit.cards.size(), 5)
	assert_eq(screen._kit.at, 0)
	assert_eq(screen._kit.cards[0].weapon, WeaponCatalog.SHIELD, "a recomendada é a primeira")
	assert_true(screen._kit.cards[0].best)
	screen._kit.choose(WeaponCatalog.BAT)
	assert_eq(picked, [], "falta a secundária")
	assert_eq(screen._kit.cards.size(), 5)
	screen._kit.back()
	assert_eq(screen._kit.step, 0, "voltar mostra a primária de novo")
	screen._kit.choose(WeaponCatalog.BAT)
	screen._kit.choose(WeaponCatalog.GUN)
	assert_eq(picked, [SkillCatalog.FANTASMA])
	assert_eq(SkillCatalog.kit_of(SkillCatalog.FANTASMA), [WeaponCatalog.BAT, WeaponCatalog.GUN] as Array[StringName])
	SkillCatalog.choose_kit(SkillCatalog.FANTASMA, had)
	assert_eq(CampaignRun.start(3).skill, SkillCatalog.FANTASMA, "a corrida nasce com ela")
	assert_eq(CampaignRun.current.bike, BikeCatalog.JAVALI, "e com a moto")
	BikeCatalog.choose(rode)
	SkillCatalog.choose(before)
	CampaignRun.current = null


## ADR-141: as alterações de skill.
func test_changed_skills() -> void:
	var run := CampaignRun.new()
	run.apply(&"tempo_picado")
	assert_almost_eq(run.stats.skill_cost, 0.5, 0.001)
	assert_almost_eq(SkillCatalog.slow_stretch([&"tempo_picado"]), 0.5, 0.001, "metade da carga, metade do tempo")
	# VOLTA EXPLOSIVA: 1 s a menos, e o fim fere quem está perto, uma vez.
	_arena(SkillCatalog.FANTASMA, [&"estouro"] as Array[StringName], 5.0)
	for b in bikes:
		b.sim.speed = 0.0
	var had: float = f[1].rider
	ref._start_ghost(0, ref.clock + SkillCatalog.ghost_time(f[0].perks))
	assert_almost_eq(f[0].ghost_until - ref.clock, SkillCatalog.GHOST_TIME - 1.0, 0.001)
	ref.clock = f[0].ghost_until + 0.01
	ref._step_skills()
	var hurt: float = had - f[1].rider
	assert_true(hurt > 1.0 and hurt < 30.0, "explodiu: %.1f" % hurt)
	assert_eq(f[0].rider, f[0].max_rider, "quem explode não se fere")
	ref._step_skills()
	assert_almost_eq(had - f[1].rider, hurt, 0.001, "uma vez só")
	_done()
	# BURACO NEGRO: puxa, abre a guarda e não deixa lento.
	_arena(SkillCatalog.PULSO, [&"buraco_negro"] as Array[StringName], 14.0)
	for b in bikes:
		b.sim.speed = 0.0
	var far: float = bikes[1].sim.world_position().distance_to(bikes[0].sim.world_position())
	ref.use_skill()
	assert_true(f[1].opened(ref.clock), "sem guarda")
	assert_eq(f[1].drag_rate, 1.0, "não fica lento")
	assert_eq(bikes[1].sim.mode, BikeSim.Mode.AIR)
	assert_true(bikes[1].sim.air_vel.dot(bikes[0].sim.world_position() - bikes[1].sim.world_position()) > 0.0, "vem na direção de quem usou")
	assert_true(far > 5.0)
	_done()
