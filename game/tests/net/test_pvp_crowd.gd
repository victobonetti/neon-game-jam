extends "res://tests/test_case.gd"
## ADR-78: arena de quatro e caçada aos chefes no servidor, com jogadores de mentira.

const Peer := preload("res://tests/net/test_pvp_room.gd").Peer

var room: PvpRoom
var peers: Array[Peer] = []
var now := 0.0
var edit := Callable()  ## (lugar, foto): mexe na foto antes de mandar


func _open(mode: StringName, count: int) -> void:
	now = 50.0
	edit = Callable()
	room = PvpRoom.new()
	room.mode = mode
	(Engine.get_main_loop() as SceneTree).root.add_child(room)
	peers.clear()
	for i in count:
		peers.append(Peer.new())
		room.add_seat("P", "t%d" % i, peers[i])
		room.waiting_changed(now)


func _fight(mode: StringName, count: int) -> void:
	_open(mode, count)
	room.handle(0, {"m": "start"}, now)
	_next_round()


func _next_round() -> void:
	room.game.pick_for_absent()
	room.tick(now, 0.02)
	for i in room.seats.size():
		if room.seats[i].peer != null:
			room.handle(i, {"m": "ready", "n": room.game.round_index}, now)


func _run(time: float) -> void:
	var end := now + time
	while now < end and room.phase == PvpRoom.Phase.PLAYING:
		now += 1.0 / 60.0
		for i in room.seats.size():
			if room.seats[i].peer == null or now < room.t0 or room.bikes[i].eliminated:
				continue
			var p := BikeSample.new()
			var spawn := room._spawn(i)
			p.t = room.slow.at(now - room.t0)
			p.s = spawn[0]
			p.x = spawn[1]
			p.direction = spawn[2]
			p.weapon = room.game.runs[i].weapons[0]
			if edit.is_valid():
				edit.call(i, p)
			room.sample(i, p.write(), now)
			if room.phase != PvpRoom.Phase.PLAYING:
				return
		room.tick(now, 1.0 / 60.0)


func _kill(i: int, by: int = -1) -> void:
	var f: Object = room.referee.get("fighters")[i]
	f.set("phoenix_used", true)
	f.set("rider", 0.0)
	f.set("last_hit_by", by)


func test_room_waits_for_host() -> void:
	_open(PvpMatch.ARENA, 3)
	assert_eq(room.phase, PvpRoom.Phase.WAITING)
	assert_eq(peers[2].last("room").players.size(), 3)
	assert_eq(room.seats[1].nick, "P 2", "nomes iguais ganham número")
	room.handle(1, {"m": "start"}, now)
	assert_eq(room.phase, PvpRoom.Phase.WAITING, "só o dono começa")
	room.handle(0, {"m": "config", "best_of": 7}, now)
	assert_eq(int(peers[1].last("room").best_of), 7)
	room.leave(0, now)
	assert_true(bool(peers[1].last("room").host), "o dono saiu: o próximo assume")
	room.handle(0, {"m": "start"}, now)
	assert_eq(room.phase, PvpRoom.Phase.CARDS)
	room.free()


func test_public_room_starts_alone() -> void:
	_open(PvpMatch.ARENA, 1)
	room.public = true
	peers.append(Peer.new())
	room.add_seat("Q", "q", peers[1])
	room.waiting_changed(now)
	assert_almost_eq(float(peers[0].last("room").starts), PvpRoom.PUBLIC_START, 0.1)
	room.tick(now + PvpRoom.PUBLIC_START + 0.1, 0.02)
	assert_eq(room.phase, PvpRoom.Phase.CARDS)
	room.free()


func test_four_way_round() -> void:
	_fight(PvpMatch.ARENA, 4)
	assert_eq(room.phase, PvpRoom.Phase.PLAYING)
	assert_eq(peers[3].last("round").spawns.size(), 4)
	_run(PvpRoom.COUNTDOWN + 1.0)
	_kill(3, 0)
	_run(0.5)
	assert_eq(room.phase, PvpRoom.Phase.PLAYING, "três de pé: segue")
	assert_eq(int(peers[3].events("down")[0][1]), 0, "quem caiu se vê como 0")
	assert_eq(int(peers[0].events("down")[0][1]), 3)
	_kill(2)
	_run(0.5)
	room.drop(1, now)
	assert_eq(room.phase, PvpRoom.Phase.RESULT, "só sobrou um")
	assert_eq(room.game.scores, [4, 2, 1, 0] as Array[int])
	assert_eq(int(peers[0].last("round_end").winner), 0)
	assert_eq(peers[3].last("round_end").scores, [0.0, 4.0, 2.0, 1.0])
	# O que caiu da conexão some de vez; os outros três seguem.
	now += PvpRoom.GRACE + 1.0
	room.tick(now, 0.02)
	room.tick(now, 0.02)
	assert_true(room.seats[1].gone)
	assert_eq(room.phase, PvpRoom.Phase.CARDS)
	_next_round()
	assert_eq(room.phase, PvpRoom.Phase.PLAYING)
	assert_eq(peers[0].last("round").here, [true, false, true, true])
	assert_true(room.bikes[1].eliminated)
	room.leave(2, now)
	assert_eq(room.phase, PvpRoom.Phase.PLAYING)
	room.leave(3, now)
	assert_eq(int(peers[0].last("match_end").winner), 0, "ficou sozinho: ganhou")
	room.free()


## Volta no meio do round: espera o próximo.
func test_rejoin_mid_round_waits() -> void:
	_fight(PvpMatch.ARENA, 3)
	_run(PvpRoom.COUNTDOWN + 0.5)
	room.drop(2, now)
	assert_eq(room.phase, PvpRoom.Phase.PLAYING)
	var back := Peer.new()
	room.rejoin(2, back, now)
	assert_false(back.last("wait").is_empty())
	assert_eq(int(back.events("down")[0][1]), 0)
	room.free()


func test_hunt_players_do_not_hurt_each_other() -> void:
	_fight(PvpMatch.HUNT, 2)
	_run(PvpRoom.COUNTDOWN + 0.3)
	var ref := room.referee
	var f: Array = ref.get("fighters")
	assert_true(f[2].is_boss)
	assert_true(ref.call("allied", 0, 1) and not ref.call("allied", 0, 2))
	var before: float = f[1].rider + f[1].machine
	ref.call("explode", 0, f[1].sim.world_position(), 1)
	assert_almost_eq(f[1].rider + f[1].machine, before, 0.01, "explosão de companheiro")
	var boss: float = f[2].rider
	ref.call("explode", 0, f[2].sim.world_position() + Vector3.UP, 2)
	assert_true(f[2].rider < boss)
	assert_true(float(ref.get("dealt")[0]) > 10.0)
	room.free()


## Cada chefe entra na segunda fase, manda fotos e cai; a equipe vence as cinco etapas.
func test_hunt_all_stages() -> void:
	_fight(PvpMatch.HUNT, 2)
	for stage in 5:
		assert_eq(room.phase, PvpRoom.Phase.PLAYING)
		assert_eq(peers[0].last("round").bots.size(), 2 if stage == 4 else 1)
		var bytes := peers[0].bytes
		_run(PvpRoom.COUNTDOWN + 1.0)
		assert_true(peers[0].bytes - bytes > 40)
		for b in room.hunt.bots.duplicate():
			b.fighter.set("rider", b.fighter.get("max_rider") * 0.4)
		for f: Object in room.referee.get("fighters").slice(0, 2):
			f.set("dmg_in", 0.0)
			f.set("unseat_scale", 0.0)
		_run(3.0)
		assert_eq(room.phase, PvpRoom.Phase.PLAYING)
		for b in room.hunt.bots:
			assert_true(b.phase == 2 or not b.boss, str(b.profile))
			_kill(b.index, 1)
		_run(0.5)
		assert_eq(room.phase, PvpRoom.Phase.RESULT, "etapa %d" % stage)
		now += PvpRoom.RESULT_TIME_CROWD + 0.1
		room.tick(now, 0.02)
		if stage < 4:
			_next_round()
	assert_eq(room.phase, PvpRoom.Phase.DONE)
	assert_eq(int(peers[1].last("match_end").winner), 0)
	assert_true(int(peers[1].last("match_end").kills[0]) >= 6)
	room.free()


## Parados, os dois apanham até cair: a equipe perde uma vida e tenta de novo a mesma etapa.
func test_hunt_boss_beats_idle_team() -> void:
	_open(PvpMatch.HUNT, 1)
	room.handle(0, {"m": "start"}, now)
	room.game.stages[0] = [&"ariete"]
	_next_round()
	_run(PvpRoom.COUNTDOWN + 0.5)
	for f: Object in room.referee.get("fighters").slice(1):
		f.set("machine", 1e6)  # às vezes o chefe se quebra sozinho, na moto parada ou no muro
	_run(300.0)
	assert_eq(room.phase, PvpRoom.Phase.RESULT)
	assert_eq([room.game.lives, room.game.stage], [2, 0])
	print("      parado contra %s: caiu em %.0f s" % [room.game.bosses(), room.t])
	room.free()


## Parada de tempo (ADR-81, ADR-97): vale para a partida toda, com recarga por pessoa e pausa entre usos.
func test_slow_motion_is_shared() -> void:
	for mode: StringName in [PvpMatch.DUEL, PvpMatch.ARENA, PvpMatch.HUNT]:
		_fight(mode, 2)
		_run(PvpRoom.COUNTDOWN + 2.0)
		for run in room.game.runs:  # a carta sorteada no começo pode baratear ou recarregar a câmera lenta
			run.stats.skill_cost = 1.0
			run.stats.skill_refill = 0.0
			run.stats.skill_recharge = 1.0
			run.taken.clear()
		room.focus.fill(0.5)  # a carta também pode começar com mais carga
		room.handle(0, {"m": "skill"}, now)
		assert_true(peers[1].last("slow").is_empty(), "carga pela metade: ainda não")
		room.focus.fill(1.0)
		var before := room.t
		room.handle(0, {"m": "skill"}, now)
		assert_eq(int(peers[0].last("slow").i), 0)
		assert_eq(int(peers[1].last("slow").i), 1)
		_run(2.0)
		assert_true(room.t - before < 0.8, "%s andou %.2f s em 2" % [mode, room.t - before])
		assert_eq(room.referee.get("slow_by"), 0)
		assert_true(room.focus[0] < 0.2)
		peers[0].last("slow").clear()
		room.handle(1, {"m": "skill"}, now)
		assert_eq(room.slow.starts.size(), 1, "o outro espera acabar e a pausa")
		_run(1.0 + PvpRoom.FOCUS_GAP)
		assert_eq(room.phase, PvpRoom.Phase.PLAYING)
		assert_eq(room.referee.get("slow_by"), -1)
		assert_true(room.delay < 0.15, "a rede não parece pior por causa dela: %.2f" % room.delay)
		room.handle(1, {"m": "skill"}, now)
		assert_eq(room.slow.starts.size(), 2)
		room.free()


## As cartas da parada de tempo: gastar menos, durar mais.
func test_time_stop_cards() -> void:
	_fight(PvpMatch.ARENA, 2)
	_run(PvpRoom.COUNTDOWN + 1.0)
	for r in room.game.runs:  # a carta sorteada no começo pode ser uma destas
		r.stats.skill_cost = 1.0
		r.taken.clear()
	room.game.runs[0].apply(&"senhor_tempo")
	room.game.runs[0].apply(&"ampulheta")
	room.focus.fill(0.65)
	room.handle(1, {"m": "skill"}, now)
	assert_eq(room.slow.starts.size(), 0)
	room.handle(0, {"m": "skill"}, now)
	assert_eq(room.slow.starts.size(), 1, "gasta 60% da carga")
	assert_almost_eq(room.focus[0], 0.05, 0.02)
	assert_almost_eq(float(peers[1].last("slow").hold), SlowClock.HOLD * 1.35, 0.01, "todos sabem que dura mais")
	assert_true(room.slow.last_end() - room.slow.starts[0] > 3.5)
	room.free()


func _clean_fight(mode: StringName, count: int, skill: StringName) -> void:
	_open(mode, count)
	room.handle(0, {"m": "skill", "skill": str(skill)}, now)
	if room.phase == PvpRoom.Phase.WAITING:
		room.handle(0, {"m": "start"}, now)
	else:
		room.game.runs[0].skill = skill  # o duelo já começou sozinho
	_next_round()
	for r in room.game.runs:  # a carta sorteada no começo pode ser de skill
		r.stats.skill_cost = 1.0
	_run(PvpRoom.COUNTDOWN + 0.5)
	for f: Object in room.referee.get("fighters"):
		f.set("perks", [] as Array[StringName])


## FANTASMA (ADR-138): não mexe nos outros.
func test_ghost_online() -> void:
	_clean_fight(PvpMatch.ARENA, 3, SkillCatalog.FANTASMA)
	assert_eq(room.game.runs[0].skill, SkillCatalog.FANTASMA, "escolhida na espera")
	assert_eq(room.game.runs[1].skill, SkillCatalog.TEMPO)
	room.focus.fill(1.0)
	room.handle(0, {"m": "skill"}, now)
	_run(0.2)
	assert_eq(room.slow.starts.size(), 0, "o relógio de todos segue normal")
	assert_true(room.focus[0] < 0.1, "gastou")
	assert_almost_eq(room.bikes[1].sim.pace, 1.0, 0.001)
	assert_true(room.bikes[0].sim.boost_speed > 0.0)
	assert_eq(int(peers[1].events("skill")[0][1]), 1, "o rival sabe de quem é")
	assert_eq(peers[1].events("drag").size(), 0, "e ninguém fica lento")
	var life: float = room.referee.get("fighters")[0].get("rider")
	room.referee.call("_hurt", 0, 1, 30.0, 30.0, &"melee")
	assert_eq(float(room.referee.get("fighters")[0].get("rider")), life, "nada fere")
	_run(SkillCatalog.GHOST_TIME + 0.3)
	assert_eq(room.bikes[0].sim.boost_speed, 0.0)
	room.free()


## PULSO (ADR-97): na caçada só pega os chefes.
func test_pulse_spares_the_team() -> void:
	_clean_fight(PvpMatch.HUNT, 2, SkillCatalog.PULSO)
	var fighters: Array = room.referee.get("fighters")
	var boss: Object = fighters[2]
	var me: BikeSim = fighters[0].get("sim")
	(boss.get("sim") as BikeSim).s = me.s + 5.0
	room.focus.fill(1.0)
	room.handle(0, {"m": "skill"}, now)
	var clock: float = room.referee.get("clock")
	assert_true(bool(boss.call("opened", clock)), "chefe aberto")
	assert_false(bool(fighters[1].call("opened", clock)), "companheiro não")
	_run(0.1)
	assert_eq(peers[1].events("open").size(), 1)
	assert_eq(peers[1].events("drag").size(), 1, "todos sabem quem está lento")
	assert_almost_eq(float(boss.get("drag_rate")), SkillCatalog.PULSE_DRAG_BOSS, 0.001)
	assert_almost_eq(float(fighters[1].get("drag_rate")), 1.0, 0.001)
	room.free()


func test_skill_survives_a_rejoin_state() -> void:
	var run := PvpRun.new()
	run.skill = SkillCatalog.PULSO
	run.apply(&"onda_larga")
	run.apply(&"vulto")
	var mirror := PvpRun.new()
	mirror.load_state(JSON.parse_string(JSON.stringify(run.state(false))))
	assert_eq(mirror.skill, SkillCatalog.PULSO)
	assert_eq(mirror.perks(), [&"onda_larga"] as Array[StringName], "a melhoria de outra skill não vale")
	assert_eq(SkillCatalog.clean("qualquer coisa"), SkillCatalog.TEMPO)


## ADR-140: cada um entra com as armas que pediu na espera; pedido inválido vira o recomendado.
func test_everyone_starts_with_the_weapons_they_asked_for() -> void:
	_open(PvpMatch.ARENA, 3)
	room.handle(0, {"m": "skill", "skill": "pulso", "kit": ["machado", "rastro"]}, now)
	room.handle(1, {"m": "skill", "skill": "fantasma", "kit": ["nuke", "nuke"]}, now)
	room.handle(0, {"m": "start"}, now)
	assert_eq(room.game.runs[0].weapons, [WeaponCatalog.AXE, WeaponCatalog.FIRE] as Array[StringName])
	assert_eq(room.game.runs[1].weapons, [WeaponCatalog.SHIELD, WeaponCatalog.FIRE] as Array[StringName])
	assert_eq(room.game.runs[2].weapons, [WeaponCatalog.LANCE, WeaponCatalog.GUN] as Array[StringName])
	room.free()


## ADR-169: na caçada o Antípoda avisa cada truque, puxa, arremessa a moto na metade da vida e ondula o chão.
func test_hunt_tells_everyone_the_antipoda_tricks() -> void:
	_open(PvpMatch.HUNT, 2)
	room.handle(0, {"m": "start"}, now)
	room.game.stages[0] = [&"antipoda"]
	_next_round()
	_run(PvpRoom.COUNTDOWN + 0.5)
	var bot: Hunt.Bot = room.hunt.bots[0]
	for f: Object in room.referee.get("fighters").slice(0, 2):
		f.set("dmg_in", 0.0)
		f.set("unseat_scale", 0.0)
	assert_eq(room.hunt._sample(bot).weapon, WeaponCatalog.AXE)
	var told := {}
	var robot := bot.node as RobotBoss
	robot.cued.connect(func(what: StringName, _p: Vector3, _s: float) -> void: told[what] = true)
	robot.prey = room.bikes[1].sim
	robot._enter(RobotBoss.Act.PULL)
	robot._tell(&"pull", Vector3.ZERO, 1.0)
	var pull: Array = room._events.back().e
	assert_eq([pull[0], pull[1], pull[2], pull[3]], ["robot", 2, 1, "pull"], "quem é puxado")
	assert_eq(PvpWire.seen_by(pull, 1, 2).slice(1, 3), [2, 0], "o segundo jogador se vê como 0")
	bot.fighter.set("rider", float(bot.fighter.get("max_rider")) * 0.4)
	_run(RobotBoss.LIFT + 0.3)
	assert_true(robot.on_foot, "segue a pé")
	assert_true(told.has(&"lift") and told.has(&"hurl"), "avisou (%s)" % told)
	room.free()


func test_hunt_stages_never_repeat_a_solo_boss() -> void:
	for seed_value in 30:
		var m := PvpMatch.new(5, seed_value, PvpMatch.HUNT, 2)
		assert_eq(m.stages.size(), 5)
		var seen := m.stages.slice(0, 4).map(func(l: Array) -> StringName: return l[0])
		for b: StringName in seen:
			assert_eq(seen.count(b), 1)
