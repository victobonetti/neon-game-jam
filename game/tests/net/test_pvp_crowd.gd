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


## Câmera lenta (ADR-81): vale para a partida toda, com recarga por pessoa e pausa entre usos.
func test_slow_motion_is_shared() -> void:
	for mode: StringName in [PvpMatch.DUEL, PvpMatch.ARENA, PvpMatch.HUNT]:
		_fight(mode, 2)
		_run(PvpRoom.COUNTDOWN + 2.0)
		for run in room.game.runs:  # a carta sorteada no começo pode baratear ou recarregar a câmera lenta
			run.stats.focus_drain_scale = 1.0
			run.stats.focus_hit_refill = 0.0
			run.taken.clear()
		room.handle(0, {"m": "slow"}, now)
		assert_true(peers[1].last("slow").is_empty(), "carga pela metade: ainda não")
		room.focus.fill(1.0)
		var before := room.t
		room.handle(0, {"m": "slow"}, now)
		assert_eq(int(peers[0].last("slow").i), 0)
		assert_eq(int(peers[1].last("slow").i), 1)
		_run(2.0)
		assert_true(room.t - before < 0.8, "%s andou %.2f s em 2" % [mode, room.t - before])
		assert_eq(room.referee.get("slow_by"), 0)
		assert_true(room.focus[0] < 0.2)
		peers[0].last("slow").clear()
		room.handle(1, {"m": "slow"}, now)
		assert_eq(room.slow.starts.size(), 1, "o outro espera acabar e a pausa")
		_run(1.0 + PvpRoom.FOCUS_GAP)
		assert_eq(room.phase, PvpRoom.Phase.PLAYING)
		assert_eq(room.referee.get("slow_by"), -1)
		assert_true(room.delay < 0.15, "a rede não parece pior por causa dela: %.2f" % room.delay)
		room.handle(1, {"m": "slow"}, now)
		assert_eq(room.slow.starts.size(), 2)
		room.free()


## As cartas da câmera lenta: gastar menos, bater mais só na sua, recarregar acertando.
func test_slow_motion_cards() -> void:
	_fight(PvpMatch.ARENA, 2)
	_run(PvpRoom.COUNTDOWN + 1.0)
	room.game.runs[0].stats.focus_drain_scale = 1.0  # a carta sorteada no começo pode ser uma destas
	room.game.runs[0].taken.clear()
	room.game.runs[0].apply(&"senhor_tempo")
	room.game.runs[0].apply(&"faminto")
	room.focus.fill(0.5)
	room.handle(1, {"m": "slow"}, now)
	assert_eq(room.slow.starts.size(), 0)
	room.handle(0, {"m": "slow"}, now)
	assert_eq(room.slow.starts.size(), 1, "gasta 40% da carga")
	assert_almost_eq(room.focus[0], 0.1, 0.02)
	_run(0.5)
	var hit := EncounterResolver.Result.new()
	hit.defender.rider_damage = 10.0
	room._hungry(1, hit)
	room._hungry(0, hit)
	assert_true(room.focus[0] > 0.34 and room.focus[1] < 0.6)
	room.free()
