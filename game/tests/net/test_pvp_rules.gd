extends "res://tests/test_case.gd"
## ADR-104: mapas e regras escolhidos pelo dono da sala.

const Peer := preload("res://tests/net/test_pvp_room.gd").Peer

var room: PvpRoom
var a: Peer
var b: Peer
var now := 20.0


func _rules(change: Dictionary) -> Dictionary:
	var out := PvpRules.defaults()
	out.merge(change, true)
	return out


func _open(rules: Dictionary, mode: StringName = PvpMatch.DUEL) -> void:
	now = 20.0
	room = PvpRoom.new()
	room.mode = mode
	room.by_hand = true
	(Engine.get_main_loop() as SceneTree).root.add_child(room)
	a = Peer.new()
	b = Peer.new()
	room.add_seat("ANA", "ta", a)
	room.waiting_changed(now)
	room.add_seat("BIA", "tb", b)
	room.waiting_changed(now)
	# Pela rede tudo vira texto e volta: os números chegam como float.
	room.handle(0, JSON.parse_string(JSON.stringify({"m": "config", "rules": rules})), now)


func _to_fight() -> void:
	room.handle(0, {"m": "start"}, now)
	room.game.pick_for_absent()
	room.tick(now, 0.02)
	for i in 2:
		room.handle(i, {"m": "ready", "n": room.game.round_index}, now)


func _tick(time: float) -> void:
	var end := now + time
	while now < end and room.phase == PvpRoom.Phase.PLAYING:
		now += 1.0 / 60.0
		for i in 2:
			if now >= room.t0 and not room.bikes[i].eliminated:
				var p := BikeSample.new()
				var spawn := room._spawn(i)
				p.t = room.slow.at(now - room.t0)
				p.s = spawn[0]
				p.x = spawn[1]
				p.direction = spawn[2]
				p.weapon = room.game.runs[i].weapons[0]
				room.sample(i, p.write(), now)
		room.tick(now, 1.0 / 60.0)


func test_clean_accepts_anything() -> void:
	var usual := PvpRules.defaults()
	for junk: Variant in [null, 3, "x", [], {"maps": []}, {"maps": ["lua", 4]}, {"life": 99, "cards": -1, "damage": "2", "maps": {}}]:
		assert_eq(PvpRules.clean(junk), usual, "lixo vira o padrão: %s" % [junk])
	assert_eq(PvpRules.clean({"maps": ["torcido", "anel", "anel"], "life": 3.0}), _rules({"maps": ["anel", "torcido"], "life": 3}))


func test_order_is_followed_round_by_round() -> void:
	var order := ["torcido", "anel", "torcido", "serra"]
	assert_eq(PvpRules.clean({"order": order}).order, order)
	assert_eq(PvpRules.clean({"order": ["lua", 3, "anel"]}).order, ["anel"], "só mapas que existem")
	assert_eq(PvpRules.clean({"order": range(99).map(func(_i: int) -> String: return "anel")}).order.size(), PvpRules.ORDER_SIZE)
	for mode: StringName in [PvpMatch.DUEL, PvpMatch.HUNT]:
		var game := PvpMatch.new(7, -1, mode, 2, _rules({"maps": ["brejo"], "order": order}))
		for k in 6:
			assert_eq(str(game.map_id()), order[k % 4], "%s, round %d" % [mode, k + 1])
			game.round_index += 1
			game.stage += 1


func test_panel_builds_an_order() -> void:
	var panel := RoomRules.new()
	var sent: Array[Dictionary] = []
	panel.changed.connect(func(r: Dictionary) -> void: sent.append(r))
	panel.show_rules(_rules({"maps": ["anel", "serra"], "rounds": 1}), PvpMatch.DUEL, true)
	panel._toggle_order()
	assert_eq(sent.back().order.slice(0, 3), ["anel", "serra", "anel"], "começa dos mapas acesos")
	for id: String in ["torcido", "torcido", "brejo"]:
		panel._toggle_map(id)
	assert_eq(sent.back().order.slice(0, 3), ["torcido", "torcido", "brejo"], "cada toque preenche um round")
	panel._toggle_map("anel")
	assert_eq(sent.back().order.slice(0, 3), ["anel", "torcido", "brejo"], "depois do último, volta ao primeiro")
	assert_eq(PvpRules.clean(JSON.parse_string(JSON.stringify(sent.back()))), sent.back(), "chega igual do outro lado")
	panel._toggle_order()
	assert_eq(sent.back().order, [], "volta ao sorteio")
	assert_eq(sent.back().maps, ["anel", "serra"], "com os mesmos mapas acesos")
	panel.show_rules(_rules({"order": ["anel"]}), PvpMatch.DUEL, true, false)
	assert_eq(panel.rules.order, [], "servidor antigo: só sorteio")
	panel.free()


func test_only_chosen_maps_show_up() -> void:
	for mode: StringName in [PvpMatch.DUEL, PvpMatch.ARENA, PvpMatch.HUNT]:
		var game := PvpMatch.new(7, 5, mode, 2, _rules({"maps": ["brejo", "torcido"]}))
		var seen := {}
		for k in 5:
			seen[game.map_id()] = true
			game.round_index += 1
			game.stage += 1
		assert_eq(seen.size(), 2, "%s passa pelos dois" % mode)
		assert_true(seen.has(&"brejo") and seen.has(&"torcido"))


func test_host_waits_and_guests_see_the_rules() -> void:
	_open(_rules({"maps": ["serra"], "rounds": 3}))
	assert_eq(room.phase, PvpRoom.Phase.WAITING, "o duelo espera o dono")
	assert_eq(PvpRules.clean(b.last("room").rules), _rules({"maps": ["serra"], "rounds": 3}), "o convidado vê")
	assert_eq(int(b.last("room").best_of), 7)
	room.handle(1, {"m": "config", "rules": _rules({"rounds": 0})}, now)
	assert_eq(room.best_of, 7, "só o dono muda")
	_to_fight()
	assert_true(room.track is SerraTrack, "corre no mapa escolhido")
	room.handle(0, {"m": "config", "rules": _rules({"rounds": 0})}, now)
	assert_eq(room.best_of, 7, "no meio da partida nada muda")
	room.free()


func test_old_client_duel_still_starts_alone() -> void:
	_open(PvpRules.defaults())
	room.phase = PvpRoom.Phase.WAITING
	room.by_hand = false
	room.waiting_changed(now)
	assert_eq(room.phase, PvpRoom.Phase.CARDS)
	room.free()


func test_life_and_damage() -> void:
	_open(_rules({"life": 3, "damage": 3}))
	_to_fight()
	var f: Object = room.referee.get("fighters")[0]
	# Uma carta sorteada pode tirar vida (CANHÃO DE VIDRO, −30): a regra vale na base, e o lutador entra com ela já com as cartas.
	assert_almost_eq(room.game.runs[0].health, PvpRun.HEALTH * 2.0, 0.01)
	assert_almost_eq(float(f.get("max_rider")), room.game.runs[0].stats.max_rider, 0.01)
	assert_true(float(f.get("max_rider")) >= PvpRun.HEALTH * 1.5, "bem mais vida (%s)" % f.get("max_rider"))
	assert_true(float(f.get("dmg_out")) >= 2.5, "dano brutal")
	var mirror := PvpRun.new()
	mirror.load_state(JSON.parse_string(JSON.stringify(room.game.runs[0].state(false))))
	assert_eq(mirror.stats.max_rider, room.game.runs[0].stats.max_rider, "o cliente mostra a mesma vida")
	room.free()


func test_no_cards_no_skill_no_boost() -> void:
	_open(PvpRules.with_preset(PvpRules.defaults(), "JUSTA CLÁSSICA"))
	room.handle(0, {"m": "start"}, now)
	room.tick(now, 0.02)
	assert_eq(room.phase, PvpRoom.Phase.LOADING, "sem cartas: direto para a pista")
	for i in 2:
		room.handle(i, {"m": "ready", "n": 0}, now)
		assert_eq(room.game.runs[i].weapons, [WeaponCatalog.LANCE] as Array[StringName])
	_tick(PvpRoom.COUNTDOWN + 45.0)
	assert_eq(room.phase, PvpRoom.Phase.PLAYING)
	assert_eq(a.events("orb").size(), 0, "nenhuma esfera em 45 s")
	room.focus[0] = 1.0
	room.handle(0, {"m": "skill"}, now)
	assert_eq(a.last("slow"), {}, "a skill não liga")
	room.free()


func test_boost_everywhere() -> void:
	_open(_rules({"boost": 2}))
	_to_fight()
	_tick(PvpRoom.COUNTDOWN + 6.0)
	assert_eq(a.events("orb").size(), 1, "a primeira esfera vem três vezes mais cedo")
	room.free()


func test_arsenal_limits_every_card() -> void:
	for kind in range(1, 4):
		var rules := _rules({"arsenal": kind})
		var out := PvpRules.banned_weapons(rules)
		assert_true(out.size() > 0)
		for seed_value in 12:
			var game := PvpMatch.new(5, seed_value, PvpMatch.DUEL, 2, rules)
			game.open_cards()
			for k in 14:
				for c in game.runs[0].cards:
					assert_false(c.has("weapon_id") and out.has(c.weapon_id), "%s não devia sair" % c.get("weapon_id", ""))
				assert_true(game.runs[0].cards.size() >= 2, "há o que escolher")
				for i in game.runs[0].cards.size():
					game.runs[0].reroll(i)
				game.picks_left[0] = 2
				game.pick(0, k % game.runs[0].cards.size())
		assert_false(PvpRules.banned_weapons(rules).has(WeaponCatalog.LANCE))


func test_double_cards_and_dead_upgrades() -> void:
	var game := PvpMatch.new(5, 3, PvpMatch.ARENA, 3, _rules({"cards": 2, "skill": 1, "boost": 0}))
	assert_eq(game.picks_after_open(), 4)
	game.round_index = 1
	assert_eq(game.picks_after_open(), 4)
	for id: StringName in [&"celula", &"ampulheta", &"ima"]:
		assert_true(game.runs[0].banned.has(id), "%s não serve com estas regras" % id)


func test_hunt_ignores_fight_rules() -> void:
	var game := PvpMatch.new(5, 3, PvpMatch.HUNT, 2, _rules({"cards": 0, "life": 0, "arsenal": 1}))
	assert_eq(game.picks_after_open(), 2)
	assert_eq(game.runs[0].stats.max_rider, PvpRun.HEALTH)
	assert_eq(game.runs[0].banned_weapons.size(), 0)


func test_host_takes_everyone_back_to_the_room() -> void:
	_open(_rules({"rounds": 0}))
	_to_fight()
	_tick(PvpRoom.COUNTDOWN + 0.5)
	room.referee.get("fighters")[1].set("phoenix_used", true)
	room.referee.get("fighters")[1].set("rider", 0.0)
	_tick(1.0)
	room.tick(now + 10.0, 0.02)
	assert_eq(room.phase, PvpRoom.Phase.DONE, "melhor de 1 acaba no primeiro round")
	assert_true(bool(a.last("match_end").host) and not bool(b.last("match_end").host))
	room.handle(1, {"m": "lobby"}, now + 11.0)
	assert_eq(room.phase, PvpRoom.Phase.DONE, "só o dono volta")
	room.handle(0, {"m": "lobby"}, now + 11.0)
	assert_eq(room.phase, PvpRoom.Phase.WAITING)
	assert_eq(b.last("room").players.size(), 2)
	room.handle(0, {"m": "config", "rules": _rules({"maps": ["brejo"]})}, now + 12.0)
	now += 12.0
	_to_fight()
	assert_true(room.track is BrejoTrack, "a partida nova usa as regras novas")
	room.free()


func test_presets_and_panel() -> void:
	for name: String in PvpRules.PRESETS:
		assert_eq(PvpRules.preset_of(PvpRules.with_preset(_rules({"maps": ["anel"], "rounds": 3}), name)), name)
	var panel := RoomRules.new()
	var sent: Array[Dictionary] = []
	panel.changed.connect(func(r: Dictionary) -> void: sent.append(r))
	panel.show_rules(_rules({"maps": ["anel"]}), PvpMatch.DUEL, true)
	panel._toggle_map("anel")
	assert_eq(sent.size(), 0, "sobra sempre um mapa")
	panel._toggle_map("torcido")
	panel.cycle(&"life", -1)
	assert_eq(sent.back(), _rules({"maps": ["anel", "torcido"], "life": 0}))
	panel.show_rules(PvpRules.defaults(), PvpMatch.DUEL, false)
	panel.cycle(&"life", 1)
	assert_eq(sent.size(), 2, "convidado não mexe")
	panel.free()
