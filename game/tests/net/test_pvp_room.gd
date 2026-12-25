extends "res://tests/test_case.gd"
## ADR-76, ADR-77: a sala do servidor com dois jogadores de mentira, no relógio do teste.


class Peer:
	extends RefCounted
	var msgs: Array[Dictionary] = []
	var bytes := 0

	func send_json(d: Dictionary) -> void:
		msgs.append(JSON.parse_string(JSON.stringify(d)))

	func send_bytes(_b: PackedByteArray) -> void:
		bytes += 1

	func last(kind: String) -> Dictionary:
		for i in range(msgs.size() - 1, -1, -1):
			if msgs[i].m == kind:
				return msgs[i]
		return {}

	func events(kind: String) -> Array:
		var out := []
		for m in msgs:
			if m.m == "ev":
				out.append_array((m.l as Array).filter(func(e: Array) -> bool: return e[0] == kind))
		return out


var room: PvpRoom
var a: Peer
var b: Peer
var now := 0.0
var send_a := Callable()  ## mexe na foto antes de mandar
var send_b := Callable()


func _start(weapon: StringName = &"") -> void:
	now = 100.0
	send_a = Callable()
	send_b = Callable()
	room = PvpRoom.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(room)
	a = Peer.new()
	b = Peer.new()
	room.add_seat("ANA", "ta", a)
	room.add_seat("BIA", "tb", b)
	room.begin(now)
	room.game.maps = [&"anel", &"anel", &"anel"] as Array[StringName]
	if weapon != &"":
		room.game.runs[0].take({"weapon_id": weapon})
	for seat in 2:
		for k in 2:
			# Fica com uma melhoria que não mexe nos números do teste.
			room.game.runs[seat].cards = [UpgradeCatalog.find(&"tanque"), UpgradeCatalog.find(&"tanque"), UpgradeCatalog.find(&"tanque")] as Array[Dictionary] \
					if not UpgradeCatalog.find(&"tanque").is_empty() else room.game.runs[seat].cards
			room.handle(seat, {"m": "pick", "i": 0}, now)
	room.handle(0, {"m": "ready", "n": 0}, now)
	room.handle(1, {"m": "ready", "n": 0}, now)


## Roda `time` s com os dois parados onde nasceram (ou onde `send_*` puser).
func _run(time: float) -> void:
	var end := now + time
	while now < end and room.phase == PvpRoom.Phase.PLAYING:
		now += 1.0 / 60.0
		for seat in 2:
			if room.bikes.size() < 2 or now < room.t0:
				continue
			var p := BikeSample.new()
			var spawn := room._spawn(seat)
			p.t = now - room.t0
			p.s = spawn[0]
			p.x = spawn[1]
			p.direction = spawn[2]
			p.weapon = room.game.runs[seat].weapons[0]
			var edit := send_a if seat == 0 else send_b
			if edit.is_valid():
				edit.call(p)
			room.sample(seat, p.write(), now)
		room.tick(now, 1.0 / 60.0)


func _end() -> void:
	room.free()


func test_flow_from_cards_to_fight() -> void:
	_start()
	assert_eq(a.last("match").players, ["ANA", "BIA"])
	assert_eq(b.last("match").players, ["BIA", "ANA"], "cada um se vê primeiro")
	assert_eq(str(b.last("round").map), "anel")
	assert_eq(room.phase, PvpRoom.Phase.PLAYING)
	assert_almost_eq(float(a.last("go").t0), now + PvpRoom.COUNTDOWN, 0.001)
	_run(PvpRoom.COUNTDOWN + 1.0)
	assert_true(a.bytes > 60, "fotos do rival e placar de vida chegam")
	assert_true(room.t > 0.7, "árbitro anda atrás do relógio: %.2f" % room.t)
	_end()


## Tiro de pistola à queima-roupa: o servidor acerta, tira vida e avisa os dois com os índices certos.
func test_shot_hits_and_both_are_told() -> void:
	_start(WeaponCatalog.GUN)
	var fired := [0]
	send_b = func(p: BikeSample) -> void:
		p.s = 20.0
		p.x = -3.0
	send_a = func(p: BikeSample) -> void:
		p.weapon = WeaponCatalog.GUN
		if p.t > 1.0 and fired[0] == 0:
			fired[0] += 1
			var sim := room.bikes[0].sim
			var from := sim.world_position() + Vector3.UP * 1.2
			var to := sim.track.to_world(20.0, -3.0) + Vector3.UP * 1.2
			p.shots = [{"kind": BikeSample.Shot.GUN, "t": p.t - 0.005, "origin": from, "dir": (to - from).normalized()}]
	room.bikes[1].sim.s = 20.0
	_run(PvpRoom.COUNTDOWN + 2.0)
	assert_eq(a.events("shot_hit").size(), 1)
	assert_eq(int(a.events("shot_hit")[0][1]), 0, "Ana se vê como 0")
	assert_eq(int(b.events("shot_hit")[0][1]), 1, "Bia vê Ana como 1")
	assert_eq(b.events("shot").size(), 1, "só o rival recebe o tiro para desenhar")
	assert_eq(a.events("shot").size(), 0)
	var f: Object = room.referee.get("fighters")[1]
	assert_true(f.rider < f.max_rider or f.machine < f.max_machine)
	assert_true(not b.events("kick").is_empty() and a.events("kick").is_empty(), "o tranco vai só para quem levou")
	_end()


## O cliente pode mentir; o servidor não acredita.
func test_cheats_are_ignored() -> void:
	_start()
	send_a = func(p: BikeSample) -> void:
		if p.t > 0.5:
			p.shots = [{"kind": BikeSample.Shot.ROCKET, "t": p.t, "origin": Vector3.ZERO, "dir": Vector3.FORWARD}]
	_run(PvpRoom.COUNTDOWN + 1.5)
	assert_eq(b.events("shot").size(), 0, "foguete sem bazuca")
	var bike := room.bikes[0]
	var p := BikeSample.new()
	p.t = now - room.t0 + 0.01
	p.s = 250.0
	assert_false(bike.receive(p, now - room.t0), "teleporte")
	p.s = 0.0
	p.x = -3.0
	p.weapon = WeaponCatalog.BAZOOKA
	assert_false(bike.receive(p, now - room.t0), "arma que não tem")
	p.weapon = WeaponCatalog.LANCE
	p.t = now - room.t0 + 5.0
	assert_false(bike.receive(p, now - room.t0), "foto do futuro")
	assert_false(room.sample(0, PackedByteArray([1, 2, 3]), now), "lixo")
	_end()


## Escopeta (ADR-91): dois tiros valem, o terceiro não; e os chumbos ferem no servidor.
func test_shotgun_fires_twice_then_reloads() -> void:
	_start(WeaponCatalog.SHOTGUN)
	send_b = func(p: BikeSample) -> void:
		p.s = 8.0
		p.x = -3.0
	room.bikes[1].sim.s = 8.0
	send_a = func(p: BikeSample) -> void:
		p.weapon = WeaponCatalog.SHOTGUN
		var from := room.bikes[0].sim.world_position() + Vector3.UP * 1.2
		var to := room.bikes[0].sim.track.to_world(8.0, -3.0) + Vector3.UP * 1.2
		if p.t > 0.5:
			p.shots = [{"kind": BikeSample.Shot.SHOTGUN, "t": p.t, "origin": from, "dir": (to - from).normalized()}]
	_run(PvpRoom.COUNTDOWN + 1.5)
	assert_eq(b.events("shot").size(), 2, "dois cartuchos")
	var foe: Object = room.referee.get("fighters")[1]
	assert_true(foe.rider + foe.machine < foe.max_rider + foe.max_machine)
	_end()


## NUKE (ADR-92): uma bomba, o alvo no máximo até onde a mira vai, e todos sabem da explosão.
func test_nuke_is_called_once_and_never_too_far() -> void:
	_start(WeaponCatalog.NUKE)
	send_a = func(p: BikeSample) -> void:
		p.weapon = WeaponCatalog.NUKE
		if p.t > 0.3:
			p.shots = [{"kind": BikeSample.Shot.NUKE, "t": p.t, "origin": Vector3(900.0, 0.0, 900.0), "dir": Vector3.DOWN}]
	var called: Array[Vector3] = []
	room.referee.connect("nuke_called", func(_o: int, at: Vector3) -> void: called.append(at))
	_run(PvpRoom.COUNTDOWN + 3.0)
	assert_eq(called.size(), 1, "uma bomba só")
	assert_true(called[0].distance_to(room.bikes[0].sim.world_position()) < NukeState.REACH_MAX + 15.0)
	assert_eq(b.events("shot").size(), 1)
	assert_eq(a.events("exploded").size(), 1)
	_end()


## Granada de luz (ADR-142): duas no cinto, e os dois sabem do estouro e de quem ficou cego.
func test_flash_grenades_are_counted_and_everyone_knows() -> void:
	_start(WeaponCatalog.FLASH)
	send_a = func(p: BikeSample) -> void:
		p.weapon = WeaponCatalog.FLASH
		if p.t > 0.3:
			p.shots = [{"kind": BikeSample.Shot.FLASH, "t": p.t, "origin": room.bikes[0].sim.world_position() + Vector3.UP * 1.4, "dir": room.bikes[0].sim.forward_vector()}]
	_run(PvpRoom.COUNTDOWN + 3.0)
	assert_eq(b.events("shot").size(), 2, "duas granadas")
	assert_eq(a.events("flash_burst").size(), 2)
	assert_eq(b.events("flash_burst").size(), 2)
	for e: Array in a.events("blinded"):
		assert_true(int(e[1]) in [0, 1] and int(e[2]) == 0 and float(e[3]) > 0.0)
	_end()


## Besta (ADR-142): a carga vai no byte do tiro e o servidor não aceita carga que não coube no tempo.
func test_crossbow_charge_fits_in_the_time() -> void:
	_start(WeaponCatalog.CROSSBOW)
	send_a = func(p: BikeSample) -> void:
		p.weapon = WeaponCatalog.CROSSBOW
		if p.t > 1.0:
			p.shots = [{"kind": BikeSample.Shot.BOLT, "t": p.t, "origin": room.bikes[0].sim.world_position() + Vector3.UP * 1.4, "dir": Vector3.UP, "power": 1.0}]
	_run(PvpRoom.COUNTDOWN + 3.5)
	var shots := b.events("shot")
	assert_true(shots.size() == 2 or shots.size() == 3, "%d virotes" % shots.size())
	assert_almost_eq(float(shots[0][6]), 1.0, 0.01, "o primeiro teve tempo")
	assert_true(float(shots[1][6]) < 0.7, "o segundo não: %s" % shots[1][6])
	_end()


## Drone (ADR-142): um só, nasce no servidor e atira em quem encontra.
func test_drone_is_born_on_the_server() -> void:
	_start(WeaponCatalog.DRONE)
	room.bikes[1].sim.s = 30.0
	send_b = func(p: BikeSample) -> void:
		p.s = 30.0
	send_a = func(p: BikeSample) -> void:
		p.weapon = WeaponCatalog.DRONE
		if p.t > 0.3:
			p.shots = [{"kind": BikeSample.Shot.DRONE, "t": p.t, "origin": room.bikes[0].sim.world_position() + Vector3.UP * 1.4, "dir": room.bikes[1].sim.world_position() - room.bikes[0].sim.world_position()}]
	_run(PvpRoom.COUNTDOWN + 4.0)
	assert_eq(a.events("drone").size(), 1, "uma carga só")
	assert_eq(int(b.events("drone")[0][1]), 1, "para o outro, quem soltou é o rival")
	assert_eq(int(b.events("drone_locked")[0][1]), 0, "e o alvo é ele")
	assert_eq(int(b.events("drone_locked")[0][2]), int(a.events("drone")[0][2]), "o mesmo drone nas duas telas")
	assert_true(b.events("drone_shot").size() > 1)
	var foe: Object = room.referee.get("fighters")[1]
	assert_true(foe.rider + foe.machine < foe.max_rider + foe.max_machine)
	_end()


## Segurar o gatilho mais rápido que a arma atira não gasta nem acerta a mais.
func test_fire_rate_is_enforced() -> void:
	_start(WeaponCatalog.GUN)
	send_a = func(p: BikeSample) -> void:
		p.weapon = WeaponCatalog.GUN
		p.shots = [{"kind": BikeSample.Shot.GUN, "t": p.t, "origin": room.bikes[0].sim.world_position() + Vector3.UP, "dir": Vector3.UP}]
	_run(PvpRoom.COUNTDOWN + 1.0)
	var shots := b.events("shot").size()
	assert_true(shots >= 1 and shots <= 12, "%d tiros em 1 s" % shots)
	_end()


func test_disconnect_loses_round_and_token_returns() -> void:
	_start()
	_run(PvpRoom.COUNTDOWN + 0.5)
	room.drop(1, now)
	assert_eq(room.phase, PvpRoom.Phase.RESULT)
	assert_eq(room.game.scores, [1, 0] as Array[int])
	assert_false(a.last("rival_offline").is_empty())
	now += PvpRoom.RESULT_TIME + 0.1
	room.tick(now, 0.02)
	assert_eq(room.phase, PvpRoom.Phase.CARDS)
	var back := Peer.new()
	assert_eq(room.by_token("tb"), 1)
	assert_eq(room.by_token("x"), -1)
	room.rejoin(1, back, now)
	assert_false(back.last("cards").is_empty(), "volta na mesa de cartas")
	assert_eq(back.last("match").scores, [0.0, 1.0])
	_end()


func test_gone_for_good_forfeits() -> void:
	_start()
	room.drop(1, now)
	now += PvpRoom.GRACE + 0.5
	room.tick(now, 0.02)
	assert_eq(int(a.last("match_end").winner), 0)
	assert_true(room.dead)
	_end()


## A zona some no fim e derruba os dois (ADR-124). Parados em lados opostos, um sempre fica fora antes.
func test_zone_ends_the_round_then_match_end_and_rematch() -> void:
	var before := PvpRoom.zone_at
	PvpRoom.zone_at = 0.5
	_start()
	assert_eq((a.last("round").zone as Array).size(), 2, "os dois recebem a mesma zona")
	assert_eq(a.last("round").zone, b.last("round").zone)
	room.zone.center = room.bikes[0].sim.s
	_run(PvpRoom.COUNTDOWN + 100.0)
	PvpRoom.zone_at = before
	assert_eq(room.phase, PvpRoom.Phase.RESULT)
	assert_eq(int(a.last("round_end").winner), 0, "ganha quem ficou dentro")
	room.game.scores[0] = 3
	now += PvpRoom.RESULT_TIME + 0.1
	room.tick(now, 0.02)
	assert_eq(int(b.last("match_end").winner), 1)
	room.handle(0, {"m": "rematch"}, now)
	assert_eq(room.phase, PvpRoom.Phase.DONE)
	room.handle(1, {"m": "rematch"}, now)
	assert_eq(room.phase, PvpRoom.Phase.CARDS)
	assert_eq(room.game.scores, [0, 0] as Array[int])
	_end()


func test_cards_time_out() -> void:
	_start()
	room.free()
	room = PvpRoom.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(room)
	room.add_seat("ANA", "ta", a)
	room.add_seat("BIA", "tb", b)
	room.begin(now)
	now += PvpRoom.OPENING_TIME + 0.1
	room.tick(now, 0.02)
	assert_eq(room.phase, PvpRoom.Phase.LOADING)
	now += PvpRoom.LOAD_TIME + 0.1
	room.handle(0, {"m": "ready", "n": 0}, now)
	room.tick(now, 0.02)
	assert_eq(int(a.last("match_end").winner), 0, "quem não carregou perde")
	_end()


## ADR-152: com ANTIMATÉRIA só a primeira granada vira buraco, e as duas telas sabem de quem é.
func test_antimatter_opens_one_hole_on_both_screens() -> void:
	_start(WeaponCatalog.FLASH)
	room.referee.get("fighters")[0].perks.append(&"antimateria")
	send_a = func(p: BikeSample) -> void:
		p.weapon = WeaponCatalog.FLASH
		if p.t > 0.3:
			p.shots = [{"kind": BikeSample.Shot.FLASH, "t": p.t, "origin": room.bikes[0].sim.world_position() + Vector3.UP * 1.4, "dir": room.bikes[0].sim.forward_vector()}]
	_run(PvpRoom.COUNTDOWN + 4.5)
	assert_eq(a.events("hole_opened").size(), 1, "uma vez por luta")
	assert_eq(b.events("hole_opened").size(), 1)
	assert_eq(int(a.events("hole_opened")[0][1]), 0, "ANA vê como dela")
	assert_eq(int(b.events("hole_opened")[0][1]), 1, "BIA vê como do rival")
	assert_eq(a.events("flash_burst").size(), 2)
	_end()
