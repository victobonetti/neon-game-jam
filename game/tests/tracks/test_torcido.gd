extends "res://tests/test_case.gd"
## ADR-103: a fita do Universo Torcido. Fecha sem quina, passa por cima dela mesma com folga, e a moto
## anda, voa e cai na gravidade do asfalto.

const DT := 1.0 / 60.0


func _sim(track: TorcidoTrack, s: float, x: float = 0.0, direction: int = 1) -> BikeSim:
	var sim := BikeSim.new(BikeStats.new(), track)
	sim.s = track.wrap_s(s)
	sim.x = x
	sim.direction = direction
	return sim


func _middle(track: TorcidoTrack, zone: StringName) -> float:
	for i in track.zones.size():
		if track.zones[i][1] == zone:
			var from := float(track.zones[i][0])
			var to := float(track.zones[i + 1][0]) if i + 1 < track.zones.size() else track.length() + float(track.zones[0][0])
			return track.wrap_s((from + to) * 0.5)
	return -1.0


func test_ribbon_is_smooth_and_closed() -> void:
	var t := TorcidoTrack.new()
	var n := int(t.length())
	for i in n:
		var a := float(i)
		assert_true(t.to_world(a, 0.0).distance_to(t.to_world(a + 1.0, 0.0)) < 1.05, "sem salto em %d" % i)
		assert_true(t.up_at(a).angle_to(t.up_at(a + 1.0)) < 0.06, "vira aos poucos em %d" % i)
		assert_true(absf(t.up_at(a).dot(t.tangent(a))) < 0.01 and absf(t.up_at(a).dot(t.outward(a))) < 0.01, "eixos em esquadro")
		assert_true(t.tangent(a).cross(t.up_at(a)).dot(t.outward(a)) > 0.99, "x cresce para a direita")
		if get_failures().size() > 0:
			return


func test_gravity_goes_all_the_way_round() -> void:
	var t := TorcidoTrack.new()
	for zone: StringName in TorcidoTrack.ZONES:
		assert_true(_middle(t, zone) >= 0.0, "tem o trecho %s" % zone)
	assert_true(t.up_at(_middle(t, &"normal")).y > 0.95, "NORMAL em pé")
	assert_true(absf(t.up_at(_middle(t, &"parede")).y) < 0.6, "PAREDE de lado")
	assert_true(t.up_at(_middle(t, &"teto")).y < -0.95, "TETO de cabeça para baixo")


## Os andares têm folga para duas motos, e há mesmo um teto em cima da reta.
func test_decks_overlap_with_room() -> void:
	var t := TorcidoTrack.new()
	var mirrored := 0
	for i in range(0, t.points.size(), 2):
		for j in range(i + 30, t.points.size(), 2):
			if t.points.size() - (j - i) < 30:
				continue
			for x: float in [-9.0, 0.0, 9.0]:
				var a := t.points[i] + t.rights[i] * x
				var q := (a - t.points[j])
				if absf(q.dot(t.rights[j])) < t.half_width and absf(q.dot(t.tangents[j])) < 2.0:
					var gap := absf(q.dot(t.ups[j]))
					assert_true(gap > 8.0, "folga de %.1f m entre %d e %d" % [gap, i * 2, j * 2])
					if gap < 25.0 and t.ups[i].dot(t.ups[j]) < -0.9:
						mirrored += 1
	assert_true(mirrored > 40, "chão e teto se olham no espelho (%d)" % mirrored)


func test_project_finds_the_right_deck() -> void:
	var t := TorcidoTrack.new()
	for i in 90:
		var s := t.length() * i / 90.0
		for x: float in [-8.0, 0.0, 8.0]:
			var p := t.to_world(s, x) + t.up_at(s) * 1.2
			for q: Vector2 in [t.project(p), t.project(p, s + 9.0)]:
				assert_true(absf(wrapf(q.x - s, -t.length() * 0.5, t.length() * 0.5)) < 1.6 and absf(q.y - x) < 0.5, "s %.0f x %.0f deu %s" % [s, x, q])


func test_bike_rides_the_whole_ribbon() -> void:
	var t := TorcidoTrack.new()
	for direction: int in [1, -1]:
		var sim := _sim(t, 5.0, 0.0, direction)
		var gas := BikeIntent.new(1.0, 0.0, 0.0)
		var lowest := INF
		var highest := 0.0
		for i in 60 * 24:
			sim.step(gas, DT)
			assert_false(sim.is_off_track(), "gruda na fita")
			if i > 300:
				lowest = minf(lowest, sim.speed)
				highest = maxf(highest, sim.speed)
			assert_true(sim.pose().basis.y.dot(t.up_at(sim.s)) > 0.7, "em pé no asfalto")
			if get_failures().size() > 0:
				return
		assert_true(highest > lowest + 5.0, "a descida embala e a subida segura (%.0f a %.0f)" % [lowest, highest])
		assert_true(lowest > 38.0, "a subida não para a moto (%.0f)" % lowest)


## Jogada para o alto no teto, volta para o teto (e não para o andar de baixo).
func test_blast_lands_on_the_same_deck() -> void:
	var t := TorcidoTrack.new()
	for zone: StringName in [&"normal", &"parede", &"teto"]:
		var sim := _sim(t, _middle(t, zone))
		sim.speed = 25.0
		var from := sim.s
		sim.blast(t.up_at(sim.s) * 8.0)
		assert_eq(sim.mode, BikeSim.Mode.AIR, "voou")
		var time := 0.0
		while sim.mode == BikeSim.Mode.AIR and time < 5.0:
			sim.step(BikeIntent.new(), DT)
			time += DT
		assert_eq(sim.mode, BikeSim.Mode.TRACK, "%s: pousou" % zone)
		assert_true(time > 0.5 and time < 3.0, "%s: em %.1f s" % [zone, time])
		assert_true(absf(wrapf(sim.s - from, -t.length() * 0.5, t.length() * 0.5)) < 90.0, "%s: no mesmo andar" % zone)


func test_thrown_over_the_edge_falls_and_comes_back() -> void:
	var t := TorcidoTrack.new()
	var sim := _sim(t, _middle(t, &"teto"), 8.0)
	sim.speed = 20.0
	sim.blast(t.outward(sim.s) * 14.0 + t.up_at(sim.s) * 5.0)
	var fell := false
	for i in 60 * 8:
		sim.step(BikeIntent.new(), DT)
		fell = fell or sim.events.has(&"fall")
		if fell and sim.mode == BikeSim.Mode.TRACK:
			break
	assert_true(fell, "caiu na cidade")
	assert_eq(sim.mode, BikeSim.Mode.TRACK, "e voltou para a fita")


func test_other_decks_stop_bullets() -> void:
	var t := TorcidoTrack.new()
	var s := _middle(t, &"teto")
	var p := t.to_world(s, 3.0)
	var up := t.up_at(s)
	assert_true(t.blocks(p + up * 2.0, p - up * 2.0), "o asfalto segura")
	assert_false(t.blocks(p + up * 1.0, p + up * 1.2 + t.tangent(s) * 4.0), "rente ao asfalto passa")
	assert_false(RingTrack.new().blocks(Vector3(90, 1, 0), Vector3(90, -1, 0)), "nas outras pistas nada muda")


## O corpo arrancado no teto para deitado no teto.
func test_rider_tumbles_on_the_ceiling() -> void:
	var t := TorcidoTrack.new()
	var s := _middle(t, &"teto")
	var body := RiderTumble.new()
	body.track = t
	body.position = t.to_world(s, 0.0) + t.up_at(s) * 1.5
	body.velocity = t.tangent(s) * 12.0 + t.up_at(s) * 4.0
	for i in 60 * 5:
		body.step(DT)
	assert_true(absf(body.above(body.position) - RiderTumble.BODY_RADIUS) < 0.1, "no chão do teto (%.2f)" % body.above(body.position))
	assert_true(body.grounded, "parado")
	body.free()


func test_next_zone_follows_the_way_you_ride() -> void:
	var t := TorcidoTrack.new()
	var s := _middle(t, &"parede")
	assert_eq(GravityGauge.next_zone(t, s, 1)[0], &"teto", "indo, vem o teto")
	assert_eq(GravityGauge.next_zone(t, s, -1)[0], &"normal", "voltando, a reta")


func test_nuke_circle_lies_on_the_road() -> void:
	var t := TorcidoTrack.new()
	var c := t.to_world(_middle(t, &"parede"), 0.0)
	for k in 12:
		var p := NukeState.around(t, c, TAU * k / 12.0, 20.0)
		assert_true(absf(t.over(p, t.project(p).x)) < 0.3, "encostado no asfalto")
		assert_true(p.distance_to(c) < 21.0, "dentro do raio")


## Playtest: na borda, o puxão lateral prendia a moto no muro e o atrito vencia o acelerador até a curva acabar.
func test_edge_never_holds_the_bike() -> void:
	var track := TorcidoTrack.new()
	for case: Array in [["reto", 1.0, 0.0], ["forçando a borda", 1.0, 1.0], ["acelerador pela metade", 0.5, 0.0]]:
		var worst := INF
		var where := ""
		for way: int in [1, -1]:
			for side: int in [1, -1]:
				for start in range(0, int(track.length()), 30):
					var b := BikeSim.new(BikeStats.new(), track)
					b.direction = way
					b.x = side * track.half_width
					b.s = start
					b.speed = 2.0
					var gone := 0.0
					for i in 360:
						var before := b.s
						b.step(BikeIntent.new(case[1], 0.0, float(case[2]) * side * b.direction), 1.0 / 60.0)
						gone += wrapf(b.s - before, -50.0, 50.0)
					if absf(gone) < worst:
						worst = absf(gone)
						where = "%s, s=%d, sentido %d, lado %d" % [track.zone_at(start), start, way, side]
		assert_true(worst > 60.0, "%s: em 6 s saindo devagar andou só %.0f m (%s)" % [case[0], worst, where])
