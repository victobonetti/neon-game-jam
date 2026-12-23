extends "res://tests/test_case.gd"
## ADR-50: o mapa da Serra — circuito em estádio, vento na barragem e gelo na encosta.

const SerraArena := preload("res://src/tracks/serra_arena.gd")


func test_stadium_is_continuous_and_not_a_ring() -> void:
	var track := SerraTrack.new()
	assert_almost_eq(track.length(), 2.0 * 170.0 + TAU * 44.0, 0.01, "duas retas + dois grampos")
	var step := 0.5
	var s := 0.0
	var radii := []
	while s < track.length():
		var a := track.to_world(s, 3.0)
		var b := track.to_world(s + step, 3.0)
		assert_true(a.distance_to(b) < step * 1.2, "sem saltos em s=%.1f" % s)
		var mid := track.to_world(s + step * 0.5, 0.0)
		var est := (track.to_world(s + step, 0.0) - track.to_world(s, 0.0)).normalized()
		assert_true(est.dot(track.tangent(s + step * 0.5)) > 0.99, "tangente confere em s=%.1f" % s)
		assert_almost_eq(track.tangent(s).cross(Vector3.UP).dot(track.outward(s)), 1.0, 0.001, "fora à direita")
		radii.append(Vector2(mid.x, mid.z).length())
		s += 7.0
	var spread: float = radii.max() - radii.min()
	assert_true(spread > 60.0, "longe de um círculo (variação de raio %.0f m)" % spread)


func test_project_inverts_to_world() -> void:
	var track := SerraTrack.new()
	for s: float in [3.0, 90.0, 169.0, 200.0, 300.0, 400.0, 520.0, 600.0]:
		for x: float in [-11.0, 0.0, 9.0]:
			var p := track.to_world(s, x)
			var back := track.project(p)
			assert_almost_eq(back.x, track.wrap_s(s), 0.01, "s de volta (%s, %s)" % [s, x])
			assert_almost_eq(back.y, x, 0.01, "x de volta (%s, %s)" % [s, x])
	var ring := RingTrack.new()
	var q := ring.project(ring.to_world(123.0, -4.0))
	assert_almost_eq(q.x, 123.0, 0.01, "anel: s")
	assert_almost_eq(q.y, -4.0, 0.01, "anel: x")


func test_sections() -> void:
	var track := SerraTrack.new()
	assert_true(track.on_dam(10.0), "começa na barragem")
	assert_true(track.in_tunnel(track.straight + 20.0), "grampo norte é o túnel")
	assert_eq(track.section_at(track.straight + track.arc_length() + 5.0), 2, "depois vem a encosta")
	assert_eq(track.section_at(track.length() - 1.0), 3, "termina no grampo sul")


func test_wind_warns_then_pushes_only_on_the_dam() -> void:
	var track := SerraTrack.new()
	var w := SerraWeather.new(track)
	assert_almost_eq(w.gust(2.0), 0.0, 0.001, "calmo no começo da luta")
	var warn_at := SerraWeather.FIRST_GUST - SerraWeather.WARN * 0.5
	assert_true(w.warning(warn_at), "aviso antes da rajada")
	assert_almost_eq(w.gust(warn_at), 0.0, 0.001, "o aviso não empurra")
	var peak := SerraWeather.FIRST_GUST + SerraWeather.GUST * 0.5
	assert_true(w.push_at(50.0, peak) > 5.0, "empurra na barragem")
	assert_almost_eq(w.push_at(track.straight + track.arc_length() + 30.0, peak), 0.0, 0.001, "não empurra na encosta")
	assert_true(w.gust(peak + SerraWeather.GUST_PERIOD) > 0.9, "rajadas se repetem")
	var sim := BikeSim.new(BikeStats.new(), track)
	sim.s = 60.0
	sim.speed = 20.0
	var x0 := sim.x
	for i in 240:
		w.apply(sim, peak - 0.5 + i / 120.0, 1.0 / 120.0)
		sim.step(BikeIntent.new(0.6), 1.0 / 120.0)
	assert_true(sim.x > x0 + 2.0, "a rajada leva a moto para o abismo (%.2f m)" % (sim.x - x0))


func test_ice_kills_grip_and_steering() -> void:
	var track := SerraTrack.new()
	var w := SerraWeather.new(track)
	var r: Rect2 = w.ice_rects()[1]
	var c := r.get_center()
	assert_almost_eq(w.grip_at(c.x, c.y), SerraWeather.ICE_GRIP, 0.001, "gelo no centro da placa")
	assert_almost_eq(w.grip_at(c.x, r.end.y + 1.0), 1.0, 0.001, "asfalto ao lado")
	var turned := []
	for grip: float in [1.0, SerraWeather.ICE_GRIP]:
		var sim := BikeSim.new(BikeStats.new(), track)
		sim.s = c.x - 10.0
		sim.speed = 25.0
		for i in 60:
			sim.grip = grip
			sim.step(BikeIntent.new(0.5, 0.0, 1.0), 1.0 / 120.0)
		turned.append(absf(sim.heading))
	assert_true(turned[1] < turned[0] * 0.5, "no gelo a moto mal vira (%.3f vs %.3f)" % [turned[1], turned[0]])


func test_arena_builds_and_campaign_uses_it_after_four_fights() -> void:
	var arena: Node3D = SerraArena.new()
	arena.build(SerraTrack.new())
	var meshes := 0
	for child in arena.get_children():
		if child is MeshInstance3D:
			meshes += 1
	# ADR-87: 8 são os pedaços da rua, para a câmera descartar os que não vê.
	assert_true(meshes <= 30, "poucas malhas: %d" % meshes)
	assert_true(arena.get_node_or_null(^"Snow") != null, "neve caindo")
	arena.call("set_wind", 1.0)
	arena.free()
	for i in 4:
		assert_eq(CampaignRun.map_of(i), &"anel", "as 4 primeiras lutas no anel (%d)" % i)
	for i in [4, 5, 6, 7]:
		assert_eq(CampaignRun.map_of(i), &"serra", "luta %d na Serra (ADR-64)" % (i + 1))
	for i in [8, 9, 10, 11]:
		assert_eq(CampaignRun.map_of(i), &"brejo", "luta %d no Brejo (ADR-67)" % (i + 1))
