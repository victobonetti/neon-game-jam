extends "res://tests/test_case.gd"
## ADR-66: no sandbox a luta não termina e o boneco caído é substituído no mesmo lugar.

const Referee := preload("res://src/joust/joust_referee.gd")
const RivalBike := preload("res://src/vehicle/rival_bike.gd")


func test_endless_fight_replaces_downed_rival() -> void:
	var rules := JoustRules.new()
	var track := RingTrack.new()
	var ref: Node = Referee.new()
	ref.rules = rules
	ref.set("endless", true)
	var bikes: Array[Node3D] = []
	for spawn: Array in [[0.0, 1], [60.0, -1], [90.0, -1]]:
		var bike: Node3D = RivalBike.new()
		bike.setup(track, BikeStats.new(), null, rules, spawn[0], 0.0, spawn[1])
		bikes.append(bike)
	ref.call("add_fighter", bikes[0], Color.RED)
	ref.call("add_fighter", bikes[1], Color.BLUE)
	var fighters: Array = ref.get("fighters")
	fighters[1].rider = 0.0
	ref.call("_check_end")
	assert_true(bool(fighters[1].down))
	assert_false(bool(ref.get("over")), "a luta continua")
	ref.call("replace_fighter", 1, bikes[2], Color.BLUE)
	assert_eq(fighters.size(), 2)
	assert_false(bool(fighters[1].down), "boneco novo de pé")
	ref.free()
	for bike in bikes:
		bike.free()


## ADR-150: qualquer aprimoramento, quantos quiser, até os que na corrida não combinam; desligar desfaz tudo.
func test_any_number_of_upgrades() -> void:
	var run := SandboxRun.new()
	run.skill = SkillCatalog.TEMPO
	run.weapons.assign(WeaponCatalog.DATA.keys())
	var all := SandboxRun.options(run.skill).map(func(u: Dictionary) -> StringName: return u.id)
	run.set_taken(all)
	assert_eq(run.taken.size(), all.size(), "todos juntos")
	assert_true(run.taken.has(&"fogo_cerrado") and run.taken.has(&"dupla"), "até os que não combinam")
	assert_true(run.perks().has(&"reflexo_total"), "a aura vale mesmo com o escudo no coldre")
	for u: Dictionary in UpgradeCatalog.ALL:
		if u.get("instant", false) or (u.has("skill") and u.skill != &"" and u.skill != run.skill):
			assert_false(run.taken.has(u.id), "%s não serve aqui" % u.id)
	run.set_taken([&"couraca"])
	assert_eq(run.stats.max_rider, CampaignRun.BASE_HEALTH + 25.0, "uma vez só, mesmo mexendo de novo")
	run.set_taken([])
	assert_eq(run.stats, CampaignRun.new().stats, "vazio: como veio")
	for id in run.weapons:
		var plain := WeaponStats.rules_for(JoustRules.new(), id)
		var now := WeaponStats.rules_for(JoustRules.new(), id, run.weapon_mods(id))
		for field: String in WeaponStats.TABLE[id]:
			assert_eq(now.get(field), plain.get(field), "%s %s" % [id, field])


func test_the_panel_turns_cards_on_and_off() -> void:
	var run := SandboxRun.new()
	run.skill = SkillCatalog.TEMPO
	run.weapons.assign(WeaponCatalog.DATA.keys())
	var panel := SandboxPanel.new(run)
	var got := []
	panel.closed.connect(func(ids: Array) -> void: got.assign(ids))
	var drone := WeaponCatalog.name_of(WeaponCatalog.DRONE)
	panel.show_group(drone)
	assert_eq(panel.rows.size(), DroneForm.PARTS.size(), "todas as do drone na tela")
	(panel.rows[&"faro"] as Button).pressed.emit()
	(panel.rows[&"dupla"] as Button).pressed.emit()
	(panel.rows[&"faro"] as Button).pressed.emit()
	assert_eq(panel.on, [&"dupla"] as Array[StringName])
	panel._toggle_these()
	assert_eq(panel.on.size(), DroneForm.PARTS.size(), "todas deste assunto")
	panel._toggle_these()
	assert_eq(panel.on.size(), 0)
	panel._set_many(panel._all(), true)
	assert_eq(panel.on.size(), SandboxRun.options(run.skill).size(), "nenhuma fica sem lugar na tela")
	panel.free()


## ADR-153: o boneco leva dano como um piloto, voa com explosão e volta para o lugar.
func test_the_doll_takes_hits_and_walks_back() -> void:
	var track := RingTrack.new()
	var rules := JoustRules.new()
	var ref: Node = Referee.new()
	ref.rules = rules
	ref.set("endless", true)
	var me: Node3D = RivalBike.new()
	me.setup(track, BikeStats.new(), null, rules, 0.0, 0.0, 1)
	var doll: Node3D = preload("res://src/vehicle/doll_target.gd").new()
	doll.setup(track, BikeStats.new(), null, rules, 90.0, 4.0, -1)
	ref.call("add_fighter", me, Color.RED)
	ref.call("add_fighter", doll, Color.YELLOW)
	var f: Array = ref.get("fighters")
	var sim: BikeSim = doll.sim
	for i in 60:
		doll._physics_process(1.0 / 60.0)
	assert_almost_eq(sim.s, 90.0, 0.01, "parado")
	var had: float = f[1].rider
	ref.call("explode", 0, sim.world_position() + track.tangent(sim.s) * 3.0)
	assert_true(f[1].rider < had, "fere")
	assert_eq(sim.mode, BikeSim.Mode.AIR, "voa")
	for i in 600:
		doll._physics_process(1.0 / 60.0)
	assert_almost_eq(sim.s, 90.0, 0.2, "voltou")
	assert_almost_eq(sim.x, 4.0, 0.2)
	ref.free()
	me.free()
	doll.free()


## ADR-165: todo mapa do jogo pode ser escolhido, e neles o boneco fica parado, dentro da pista e volta de onde for.
func test_every_map_can_be_picked() -> void:
	var picked := []
	var page := MapPage.new(SandboxRun.maps(), &"serra", func(id: StringName) -> void: picked.append(id))
	assert_eq(page.tiles.size(), CampaignRun.MAPS.size() + 1, "o do treino e todos os outros")
	for tile in page.tiles:
		assert_true(MatchLoader.ARENAS.has(StringName(tile.id)) and MapTile.COLORS.has(tile.id), tile.id)
		assert_eq(tile.button_pressed, tile.id == "serra", "aceso só o de agora")
		tile.pressed.emit()
	assert_eq(picked, SandboxRun.maps())
	page.free()


func test_dolls_stand_still_in_every_map() -> void:
	const Session := preload("res://src/core/sandbox_session.gd")
	var tracks := {&"treino": RingTrack, &"anel": RingTrack, &"serra": SerraTrack, &"brejo": BrejoTrack, &"torcido": TorcidoTrack, &"metro": MetroTrack}
	for map in SandboxRun.maps():
		var track: RingTrack = tracks[map].new()
		for spot: Array in Session.dolls_of(map):
			var doll: Node3D = preload("res://src/vehicle/doll_target.gd").new()
			doll.setup(track, BikeStats.new(), null, JoustRules.new(), track.wrap_s(spot[0]), spot[1], -1)
			var sim: BikeSim = doll.sim
			assert_true(absf(sim.x) < track.half_width - 1.0, "%s: na pista" % map)
			for i in 120:
				doll._physics_process(1.0 / 60.0)
			assert_almost_eq(sim.s, track.wrap_s(spot[0]), 0.3, "%s parado" % map)
			assert_almost_eq(sim.x, spot[1], 0.3, "%s parado" % map)
			sim.blast(track.outward(sim.s) * -13.0 + track.up_at(sim.s) * 8.0)
			for i in 1200:
				doll._physics_process(1.0 / 60.0)
			assert_eq(sim.mode, BikeSim.Mode.TRACK, "%s: voltou à pista" % map)
			assert_almost_eq(sim.x, spot[1], 0.4, "%s: voltou ao lugar" % map)
			doll.free()
