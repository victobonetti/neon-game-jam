extends "res://tests/test_case.gd"
## ADR-124: a zona que fecha no online.


func _zone() -> ArenaZone:
	return ArenaZone.make(20.0, 600.0, 50.0)


func test_it_only_shrinks_and_ends_closed() -> void:
	var z := _zone()
	var last := 1.0
	for i in 1500:
		var now := z.part(i * 0.1)
		assert_true(now <= last + 1e-6)
		last = now
	assert_eq(z.part(49.0), 1.0, "antes da hora, a pista toda")
	assert_eq(z.part(130.0), 0.0, "no fim, nada")
	assert_true(z.outside(20.0, 130.0), "nem o centro escapa")


func test_outside_wraps_around_the_start_line() -> void:
	var z := _zone()
	var t := 65.0  # 60%: 180 m para cada lado
	assert_almost_eq(z.half(t), 180.0, 0.01)
	assert_false(z.outside(590.0, t), "do outro lado da linha de largada, perto")
	assert_true(z.outside(320.0, t))
	assert_false(z.outside(320.0, 40.0), "antes de fechar ninguém está fora")


func test_storm_hurts_more_and_more() -> void:
	var z := _zone()
	assert_true(z.hurt(52.0) < z.hurt(90.0) and z.hurt(90.0) < z.hurt(125.0))
	assert_true(z.hurt(52.0) < 0.05, "uma escapada no começo custa pouco")


func test_pickups_are_born_inside() -> void:
	var z := _zone()
	for s in [0.0, 150.0, 320.0, 500.0]:
		assert_false(z.outside(z.inside(s, 80.0), 88.0), "s %.0f" % s)
	assert_almost_eq(z.inside(150.0, 10.0), 150.0, 0.01, "sem zona, onde ia nascer")


func test_way_back_is_the_short_one() -> void:
	var z := _zone()
	var t := 65.0
	assert_eq(ZoneHud.way_back(z, 230.0, 1, t)[1], true, "passou da borda andando para a frente: volta")
	assert_eq(ZoneHud.way_back(z, 230.0, -1, t)[1], false)
	assert_almost_eq(ZoneHud.way_back(z, 230.0, 1, t)[0], 30.0, 0.01)


## Raspar no muro não tira mais vida nenhuma.
func test_walls_do_not_hurt() -> void:
	var track := RingTrack.new()
	var ref: Node = load("res://src/joust/joust_referee.gd").new()
	ref.set("rules", JoustRules.new())
	var nodes := []
	for i in 2:
		var b := ServerBike.new()
		b.setup(track, BikeStats.new(), ref.get("rules"), PvpRun.new(), [200.0 * i, 0.0, 1])
		nodes.append(b)
		ref.call("add_fighter", b, Color.WHITE)
	var f: Object = ref.get("fighters")[0]
	for i in 60:
		nodes[0].sim.hit_wall = true
		nodes[0].sim.speed = 50.0
		ref.call("step", 1.0 / 60.0)
	assert_eq(f.get("machine"), f.get("max_machine"))
	for n in nodes:
		n.free()
	ref.free()


## Entre jogadores o golpe fere 25% menos, e a ficha da carta diz o mesmo número; na caçada vale inteiro.
func test_melee_is_softer_between_players() -> void:
	assert_eq(PvpRun.base_rules(PvpMatch.DUEL).melee_scale, PvpRun.MELEE)
	assert_eq(PvpRun.base_rules(PvpMatch.HUNT).melee_scale, 1.0)
	var run := PvpRun.new()
	run.use_rules(PvpRules.defaults(), PvpMatch.ARENA, 3)
	var copy := PvpRun.new()
	copy.load_state(run.state(false))
	assert_eq(copy.card_rules().melee_scale, PvpRun.MELEE)
	var base := JoustRules.new()
	for id: StringName in [WeaponCatalog.LANCE, WeaponCatalog.SWORD]:
		var here: float = WeaponStats.lines(id, WeaponStats.rules_for(copy.card_rules(), id))[0].value
		assert_almost_eq(here, float(WeaponStats.lines(id, WeaponStats.rules_for(base, id))[0].value) * PvpRun.MELEE, 0.01, str(id))
