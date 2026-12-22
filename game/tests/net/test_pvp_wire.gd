extends "res://tests/test_case.gd"
## ADR-76: o que viaja na rede chega igual, e o que não presta é recusado.


func _sample() -> BikeSample:
	var p := BikeSample.new()
	p.t = 12.5
	p.s = 100.25
	p.x = -3.5
	p.speed = 44.0
	p.direction = -1
	p.weapon = WeaponCatalog.BAZOOKA
	p.steer = -0.5
	p.shield = true
	p.events = BikeSample.event_bits([&"launch", &"blast", &"respawn"] as Array[StringName])
	p.shots = [{"kind": BikeSample.Shot.ROCKET, "t": 12.49, "origin": Vector3(1, 2, 3), "dir": Vector3.FORWARD}]
	return p


func test_sample_round_trip() -> void:
	var p := BikeSample.read(_sample().write())
	assert_true(p != null)
	assert_almost_eq(p.t, 12.5, 0.001)
	assert_almost_eq(p.s, 100.25, 0.001)
	assert_eq(p.direction, -1)
	assert_eq(p.weapon, WeaponCatalog.BAZOOKA)
	assert_almost_eq(p.steer, -0.5, 0.01)
	assert_true(p.shield and not p.attack)
	assert_eq(p.event_names(), [&"launch", &"respawn"] as Array[StringName])
	assert_eq(p.shots.size(), 1)
	assert_almost_eq((p.shots[0].origin as Vector3).z, 3.0, 0.001)


func test_bad_samples_are_refused() -> void:
	var good := _sample().write()
	assert_true(BikeSample.read(good.slice(0, good.size() - 1)) == null, "cortada")
	assert_true(BikeSample.read(PackedByteArray()) == null)
	var weird := good.duplicate()
	weird[2] = 77
	assert_true(BikeSample.read(weird) == null, "modo que não existe")
	var nan_sample := _sample()
	nan_sample.x = NAN
	assert_true(BikeSample.read(nan_sample.write()) == null, "NaN")
	var many := good.duplicate()
	many[BikeSample.HEAD_BYTES - 1] = 200
	assert_true(BikeSample.read(many) == null, "tiros demais")


func test_effect_and_event_round_trip() -> void:
	var r := EncounterResolver.strike(HitZones.Zone.HELMET, false, 0.9, 0.0, JoustRules.new())
	var back := PvpWire.result(JSON.parse_string(JSON.stringify(PvpWire.pack(r))))
	assert_eq(back.attacker.outcome, r.attacker.outcome)
	assert_almost_eq(back.defender.rider_damage, r.defender.rider_damage, 0.1)
	assert_eq(PvpWire.seen_by(["struck", 0, 1, "x"], 1, 2), ["struck", 1, 0, "x"])
	assert_eq(PvpWire.seen_by(["struck", 0, 1, "x"], 0, 2), ["struck", 0, 1, "x"])


func test_names_and_codes_are_cleaned() -> void:
	assert_false(PvpWire.clean_nick("<script>[b]").contains("<"))
	assert_true(PvpWire.clean_nick("A".repeat(50)).length() <= PvpWire.NICK_MAX)
	assert_eq(PvpWire.clean_code(" ab cd "), "ABCD")


func test_server_address() -> void:
	assert_eq(PvpClient.clean_url("https://x.exemplo.com/"), "wss://x.exemplo.com")
	assert_eq(PvpClient.clean_url("x.exemplo.com"), "wss://x.exemplo.com")
	assert_eq(PvpClient.clean_url("localhost:9080"), "ws://localhost:9080")
	assert_eq(PvpClient.clean_url("  "), "")
