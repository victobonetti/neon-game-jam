extends "res://tests/test_case.gd"
## ADR-155: bots numa sala fechada, com as regras de todo jogador.

const TestRoom := preload("res://tests/net/test_pvp_room.gd")

var room: PvpRoom
var now := 100.0


func _open(mode: StringName, bots: int, people: int = 1) -> void:
	now = 100.0
	room = PvpRoom.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(room)
	room.mode = mode
	room.by_hand = true
	room.now = now
	for k in people:
		room.add_seat("ANA", "t%d" % k, TestRoom.Peer.new())
	room.handle(0, {"m": "bots", "n": bots}, now)


func _done() -> void:
	room.free()


## Escolhe a 1ª carta e fica pronto por quem é gente.
func _tick(seconds: float, until: Callable = Callable()) -> void:
	var end := now + seconds
	while now < end and not room.dead and not (until.is_valid() and until.call()):
		now += 1.0 / 60.0
		if room.phase == PvpRoom.Phase.CARDS and room.game.picks_left[0] > 0:
			room.handle(0, {"m": "pick", "i": 0}, now)
		if room.phase == PvpRoom.Phase.LOADING and room.seats[0].bot == null:
			room.handle(0, {"m": "ready", "n": room.game.round_index}, now)
		room.tick(now, 1.0 / 60.0)


func test_host_adds_and_removes_bots_and_people_come_first() -> void:
	_open(PvpMatch.ARENA, 9)
	assert_eq(room.bots(), 3, "só até encher")
	assert_eq(room.seats[0].nick, "ANA")
	assert_true(room.has_place(), "um bot dá o lugar a quem chega")
	room.add_seat("BIA", "tb", TestRoom.Peer.new())
	assert_eq([room.seats.size(), room.bots(), room.seats[1].nick], [4, 2, "BIA"])
	room.handle(1, {"m": "bots", "n": 0}, now)
	assert_eq(room.bots(), 2, "só o dono mexe")
	room.handle(0, {"m": "bots", "n": 1}, now)
	assert_eq(room.bots(), 1)
	room.leave(0, now)
	assert_eq(room.seats[0].nick, "BIA", "o dono é sempre gente")
	assert_eq(room._host(), 0)
	room.leave(0, now)
	assert_true(room.dead, "sem gente a sala fecha")
	_done()


func test_quick_match_has_no_bots() -> void:
	_open(PvpMatch.ARENA, 0)
	room.public = true
	room.handle(0, {"m": "bots", "n": 2}, now)
	assert_eq(room.bots(), 0)
	_done()


## Parado, o jogador é derrubado pelo bot; o bot nunca tem foto recusada nem arma que não é dele.
func test_bot_plays_a_duel_like_a_player() -> void:
	_open(PvpMatch.DUEL, 1)
	assert_true(room.seats[1].nick.begins_with("BOT"))
	# Mapa e armas fixos: com tudo ao acaso, um em cada oito bots passava dos 90 s sem achar quem está parado; assim, um em cada cem.
	room.rules_set.maps = ["anel"]
	room.seats[1].kit = ["espada", "pistola"]
	room.handle(0, {"m": "start"}, now)
	_tick(20.0, func() -> bool: return room.phase == PvpRoom.Phase.PLAYING)
	assert_eq(room.phase, PvpRoom.Phase.PLAYING, "escolheu as cartas e carregou")
	assert_true(room.game.runs[1].taken.size() >= 2, "duas escolhas (PILHAGEM e PACTO dão mais de graça)")
	assert_eq(room.referee.get("fighters")[1].get("max_rider"), room.game.runs[1].stats.max_rider, "a vida é a das cartas dele")
	var from := room.bikes[1].sim.world_position()
	var end := now + 180.0
	while now < end and room.phase == PvpRoom.Phase.PLAYING:
		if now > room.t0:
			var p := BikeSample.new()
			p.t = room.slow.at(now - room.t0)
			p.s = room._spawn(0)[0]
			p.x = room._spawn(0)[1]
			p.weapon = room.game.runs[0].weapons[0]
			room.sample(0, p.write(), now)
			assert_true(now < room.t0 + 0.3 or room.bikes[1].eliminated or room.bikes[1].last_t > room.slow.at(now - room.t0) - 0.1, "todas as fotos valem")
			assert_true(room.game.runs[1].weapons.has(room.bikes[1].weapon))
		now += 1.0 / 60.0
		room.tick(now, 1.0 / 60.0)
	assert_true(from.distance_to(room.bikes[1].sim.world_position()) > 5.0, "andou")
	assert_eq(room.phase, PvpRoom.Phase.RESULT)
	assert_eq(room.game.scores[1], 1, "ganhou de quem não se mexe")
	_done()


## Quando a gente sai no meio, a sala fecha mesmo com bots de pé.
func test_room_dies_when_the_last_person_leaves() -> void:
	_open(PvpMatch.ARENA, 3)
	room.handle(0, {"m": "start"}, now)
	_tick(20.0, func() -> bool: return room.phase == PvpRoom.Phase.PLAYING)
	_tick(5.0)
	room.leave(0, now)
	assert_true(room.dead)
	_done()


## O tranco que o árbitro dá chega na moto do bot na hora, sem passar pela rede.
func test_kicks_reach_the_bot_bike() -> void:
	_open(PvpMatch.DUEL, 1)
	room.handle(0, {"m": "start"}, now)
	_tick(20.0, func() -> bool: return room.phase == PvpRoom.Phase.PLAYING)
	var bike := room.bikes[1]
	bike.sim.blast(Vector3(0.0, 9.0, 3.0))
	assert_eq(room.seats[1].bot.sim.mode, BikeSim.Mode.AIR)
	assert_true(bike.sim.kicks.is_empty())
	_done()
