extends "res://tests/test_case.gd"
## NOVA MOBILIDADE TEST (ADR-179).

const DT := 1.0 / 120.0


func _run(sim: MobilitySim, stick: Vector2, seconds: float, slide := false, view := 0.0) -> void:
	for i in roundi(seconds / DT):
		sim.step(stick, view, slide, false, DT)


func _launched(i := 3) -> MobilitySim:
	var sim := MobilitySim.new(MobilityTune.profile(i))
	_run(sim, Vector2(0, 1), 1.0)
	return sim


## Os números medidos do guia, página 11.
func test_vespera_hits_the_guide() -> void:
	var sim := MobilitySim.new(MobilityTune.profile(3))
	_run(sim, Vector2(0, 1), 0.5)
	assert_almost_eq(sim.speed() * 3.6, 133.0, 3.0)
	_run(sim, Vector2(0, 1), 0.5)
	assert_almost_eq(sim.speed() * 3.6, 234.0, 3.0)
	_run(sim, Vector2.ZERO, 0.5)
	assert_almost_eq(sim.speed() * 3.6, 193.0, 3.0)
	var turn := MobilityTrials.time_to_turn(MobilityTune.profile(3))
	assert_almost_eq(turn.x, 0.71, 0.04)
	assert_true(turn.y > 0.3, "a trajetória abre")
	assert_eq(MobilityTrials.run(MobilityTune.profile(3)).size(), 8)


func test_current_bike_goes_where_the_nose_points() -> void:
	assert_true(MobilityTrials.time_to_turn(MobilityTune.profile(1)).y < 0.06)
	var sim := _launched(1)
	assert_almost_eq(sim.speed() * 3.6, 52.0, 3.0)


func test_tap_slides_and_comes_back() -> void:
	for stick: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2(0, 1), Vector2(0, -1), Vector2.ZERO]:
		var sim := _launched()
		var before := sim.speed()
		var out := 0.0
		for i in 60:
			sim.step(stick, 0.0, i < 6, false, DT)
			out = maxf(out, absf(sim.yaw))
			if sim.move == MobilitySim.Move.NONE:
				break
		assert_eq(sim.ended, MobilitySim.Move.SLIDE)
		assert_true(out > 0.6, "a traseira escapa")
		assert_almost_eq(sim.yaw, 0.0, 0.01)
		assert_almost_eq(sim.speed() / before, 0.94, 0.01)


func test_hold_leaves_toward_the_stick() -> void:
	for spec: Array in [[Vector2.LEFT, -PI / 2], [Vector2.RIGHT, PI / 2], [Vector2(0, 1), 0.0], [Vector2(0, -1), PI], [Vector2.ZERO, PI]]:
		var sim := _launched()
		var before := sim.speed()
		var t := 0.0
		while t < 1.0:
			sim.step(spec[0], 0.0, true, false, DT)
			t += DT
			if sim.move == MobilitySim.Move.NONE:
				break
		assert_eq(sim.ended, MobilitySim.Move.SPIN)
		assert_almost_eq(t, 0.48, 0.02)
		assert_almost_eq(absf(wrapf(sim.yaw - float(spec[1]), -PI, PI)), 0.0, 0.01, str(spec[0]))
		assert_almost_eq(absf(sim.slip()), 0.0, 0.01, "sai alinhada")
		assert_almost_eq(sim.speed() / before, 0.78, 0.01)
		_run(sim, Vector2.ZERO, 0.3, true)
		assert_eq(sim.move, MobilitySim.Move.NONE, "segurar não repete")


func test_dash_moves_without_turning() -> void:
	var sim := _launched()
	var x := sim.pos.x
	sim.step(Vector2.LEFT, PI, false, true, DT)  # câmera virada para trás: A é a direita do mundo
	assert_almost_eq(sim.energy, 80.0, 0.5)
	var yaw := sim.yaw
	assert_true(absf(yaw) < 0.02, "o chassi não vira")
	while sim.move == MobilitySim.Move.DASH:
		sim.step(Vector2.ZERO, 0.0, false, false, DT)
	assert_almost_eq(sim.pos.x - x, 7.0, 0.6)
	sim.energy = 5.0
	sim.step(Vector2.LEFT, 0.0, false, true, DT)
	assert_eq(sim.move, MobilitySim.Move.NONE)
	assert_true(sim.events.has(&"empty"))


func test_walls_hold_at_any_speed() -> void:
	var sim := MobilitySim.new(MobilityTune.profile(3))
	sim.walls = [PackedVector2Array([Vector2(-50, -20), Vector2(50, -20)])]
	sim.vel = Vector2(0, -400)
	sim.step(Vector2.ZERO, 0.0, false, false, 0.05)
	assert_true(sim.pos.y > -20.0)
	assert_true(sim.events.has(&"wall"))
	sim = MobilitySim.new(MobilityTune.profile(3))
	sim.bound = 30.0
	_run(sim, Vector2(0, 1), 3.0)
	assert_almost_eq(sim.pos.y, -30.0, 0.01)


func test_code_round_trip() -> void:
	var a := MobilityTune.profile(2)
	a.scheme = MobilityTune.CAMERA
	a.put(&"grip", 7.3)
	a.put(&"top", 9999.0)
	var b := MobilityTune.new()
	b.use(3)
	assert_true(b.read("  " + a.code() + "\n"))
	assert_eq(b.values, a.values)
	assert_eq(b.scheme, a.scheme)
	assert_eq(b.num(&"top"), 420.0)
	assert_eq(b.title(), "PESADA*")
	for bad: String in ["", "NM1:", "NM1:OUTRO;camera", "NM1:PESADA;camera;grip", "NM1:PESADA;camera;x=1", "NM1:PESADA;camera;grip=nan", "PESADA"]:
		var was := b.code()
		assert_true(not b.read(bad) or bad.ends_with("nan"), bad)
		assert_eq(b.code() if not bad.ends_with("nan") else was, was)
		assert_true(is_finite(b.num(&"grip")))


func test_every_profile_fits_the_table() -> void:
	for i in MobilityTune.PROFILES.size():
		assert_eq(MobilityTune.PROFILES[i].size(), MobilityTune.ROWS.size() + 1)
		var t := MobilityTune.profile(i)
		for row in MobilityTune.ROWS:
			var v := t.num(row[1])
			t.put(row[1], v)
			assert_almost_eq(t.num(row[1]), v, 0.0001, "%s %s" % [MobilityTune.NAMES[i], row[1]])


## Separado do jogo: a pasta não usa a sessão, o árbitro nem a rede, e o jogo não usa a pasta.
func test_stays_apart_from_the_game() -> void:
	for file in DirAccess.get_files_at("res://src/mobility"):
		if file in ["mobility_net.gd", "mobility_lobby.gd"]:  # endereço e apelido do online (ADR-181)
			continue
		if file.ends_with(".gd"):
			var text := FileAccess.get_file_as_string("res://src/mobility/" + file)
			for word: String in ["PvpClient", "PvpMatch", "src/core/", "MatchLoader", "CampaignRun"]:
				assert_false(text.contains(word), "%s usa %s" % [file, word])
	for file: String in ["res://src/vehicle/bike_sim.gd", "res://src/vehicle/bike.gd", "res://src/vehicle/bike_stats.gd"]:
		assert_false(FileAccess.get_file_as_string(file).contains("Mobility"), file)


func test_menu_opens_it() -> void:
	var boot: Node = (load("res://src/boot/boot.tscn") as PackedScene).instantiate()
	assert_true(boot.has_node("%MobilityButton"))
	boot.free()
	assert_true(ResourceLoader.exists("res://src/mobility/mobility_test.tscn"))
	var panel := MobilityPanel.new(MobilityTune.profile(3))
	for name: String in ["PLANADOR", "MOTOR", "DIREÇÃO", "MANOBRAS", "CORPO E CÂMERA", MobilityPanel.TESTS]:
		panel.show_group(name)
		assert_true(panel._list.get_child_count() > 3, name)
	panel.free()


# --- PLANADOR (ADR-181) ------------------------------------------------------------------------------

## Apertar para o lado desliza para o lado; o nariz fica onde a mira está.
func test_hover_slides_without_turning() -> void:
	for view: float in [0.0, 1.2, -2.5]:
		var sim := MobilitySim.new(MobilityTune.profile(MobilityTune.HOVERING))
		sim.reset(Vector2.ZERO, view)
		_run(sim, Vector2.LEFT, 1.0, false, view)
		assert_almost_eq(sim.yaw, view, 0.001)
		var left := MobilitySim.dir(view - PI / 2)
		assert_true(sim.pos.normalized().dot(left) > 0.999, "anda reto para a esquerda da mira")
		assert_true(sim.pos.length() > 15.0)
		assert_true(sim.lean < -0.2, "deita para o lado em que vai")
		_run(sim, Vector2.ZERO, 2.0, false, view)
		assert_eq(sim.speed(), 0.0)


func test_hover_nose_follows_the_aim() -> void:
	var sim := MobilitySim.new(MobilityTune.profile(MobilityTune.HOVERING))
	_run(sim, Vector2(0, 1), 1.0)
	_run(sim, Vector2(0, 1), 0.25, false, PI / 2)
	assert_almost_eq(sim.yaw, PI / 2, 0.03)
	var now := MobilityTune.profile(MobilityTune.NOW)
	var fresh := MobilityTune.profile(MobilityTune.HOVERING)
	assert_true(MobilityTrials.sidestep(fresh, 0.4) > 4.0 * MobilityTrials.sidestep(now, 0.4), "sai de lado bem antes da moto de hoje")
	assert_eq(MobilityTrials.run(fresh).size(), 8)


func test_hover_space_dashes() -> void:
	var sim := MobilitySim.new(MobilityTune.profile(MobilityTune.HOVERING))
	sim.step(Vector2.RIGHT, 0.0, true, false, DT)
	assert_eq(sim.move, MobilitySim.Move.DASH)
	assert_almost_eq(sim.energy, 75.0, 0.5)


# --- PvP (ADR-181) -----------------------------------------------------------------------------------

class Peer:
	extends RefCounted
	var heard: Array[Dictionary] = []
	var states := 0
	func send_json(d: Dictionary) -> void:
		heard.append(d)
	func send_bytes(_b: PackedByteArray) -> void:
		states += 1
	func last(kind: String) -> Dictionary:
		for i in range(heard.size() - 1, -1, -1):
			if heard[i].m == kind:
				return heard[i]
		return {}


func _state(x: float, z: float) -> PackedByteArray:
	return PackedFloat32Array([x, z, 0, 0, 0, 0, 0, 0, 0]).to_byte_array()


func test_room_counts_life_and_score() -> void:
	var room := MobilityRoom.new()
	var a := Peer.new()
	var b := Peer.new()
	room.enter(a, "A", 0.0)
	room.enter(b, "B", 0.0)
	assert_eq(b.last("lab_room").players.size(), 2)
	assert_true((room.seats[0].at as Vector2).distance_to(room.seats[1].at) > 80.0, "nascem longe")
	assert_true(room.state(a, _state(0, 0)) and room.state(b, _state(10, 0)))
	assert_eq(b.states, 1)
	assert_false(room.state(a, _state(NAN, 0)))
	assert_false(room.state(a, _state(500, 0)))
	assert_false(room.state(a, PackedByteArray([1, 2, 3])))
	var shot := {"to": [10.0, 1.0, 0.0], "hit": 1}
	room.fire(a, shot, 1.0)
	assert_eq(room.seats[1].hp, 100, "protegido ao voltar")
	room.fire(a, shot, 2.0)
	assert_eq(room.seats[1].hp, 80)
	room.fire(a, shot, 2.05)
	assert_eq(room.seats[1].hp, 80, "cedo demais")
	room.fire(a, {"to": [60.0, 1.0, 0.0], "hit": 1}, 3.0)
	assert_eq(room.seats[1].hp, 80, "longe do alvo")
	for bad: Dictionary in [{}, {"to": "x"}, {"to": [1, 2]}, {"to": [NAN, 0, 0], "hit": 1}, {"to": [10, 1, 0], "hit": "z"}, {"to": [10, 1, 0], "hit": 7}, {"to": [10, 1, 0], "hit": 0}]:
		room.fire(a, bad, 4.0)
	assert_eq(room.seats[1].hp, 80)
	for i in 4:
		room.fire(a, shot, 5.0 + i)
	assert_eq(room.seats[1].hp, 0)
	assert_eq(int(b.last("lab_kill").by), 0)
	room.fire(b, {"to": [0.0, 1.0, 0.0], "hit": 0}, 8.5)
	assert_eq(room.seats[0].hp, 100, "caído não atira")
	room.tick(9.0)
	assert_eq(room.seats[1].hp, 0)
	room.tick(11.0)
	assert_eq(room.seats[1].hp, 100)
	assert_eq(room.seats[0].k, 1)


func test_room_ends_and_starts_again() -> void:
	var room := MobilityRoom.new()
	var a := Peer.new()
	var b := Peer.new()
	room.enter(a, "A", 0.0)
	room.enter(b, "B", 0.0)
	room.seats[0].k = MobilityRoom.GOAL - 1
	room.state(b, _state(10, 0))
	for i in 5:
		room.fire(a, {"to": [10.0, 1.0, 0.0], "hit": 1}, 2.0 + i)
	assert_eq(int(b.last("lab_end").winner), 0)
	room.tick(7.0)
	assert_eq(room.seats[0].hp, 0)
	room.tick(12.5)
	assert_eq(room.seats[0].k, 0)
	assert_eq(room.seats[0].hp, 100)
	assert_eq(room.seats[1].hp, 100)
	room.leave(a)
	room.leave(b)
	assert_eq(room.count(), 0)


func test_arena_spawns_are_free_and_covers_stop_shots() -> void:
	var field := MobilityField.new(true)
	for i in MobilityRoom.SPAWNS:
		var p := MobilityRoom.spawn(i)
		for w in field.walls:
			assert_true(Geometry2D.get_closest_point_to_segment(Vector2(p[0], p[1]), w[0], w[1]).distance_to(Vector2(p[0], p[1])) > 4.0, "lugar %d livre" % i)
		assert_true(MobilitySim.dir(p[2]).dot(-Vector2(p[0], p[1]).normalized()) > 0.99, "olha para o meio")
	var behind: Array[Vector3] = [Vector3(0, 1, -15)]
	assert_eq(field.aim(Vector3(0, 1.4, 15), Vector3.FORWARD, behind, 1.0)[1], -1, "o bloco do meio segura")
	assert_eq(field.aim(Vector3(0, 1.4, -8), Vector3.FORWARD, behind, 1.0)[1], 0)
	field.free()
