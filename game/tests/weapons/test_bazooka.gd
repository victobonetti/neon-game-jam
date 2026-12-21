extends "res://tests/test_case.gd"
## ADR-55: bazuca. Um foguete; recarga lenta só com reserva (caixas na pista) e na mão; dano
## absurdo em área; todo mundo perto voa e cai de volta na pista.

const JoustReferee := preload("res://src/joust/joust_referee.gd")
var rules := JoustRules.new()


class Dummy:
	extends Node3D
	var sim: BikeSim
	var lance_state := LanceState.new()


func _arena(gap: float = 40.0) -> Array:
	var track := RingTrack.new()
	var stats := preload("res://src/vehicle/bike_stats_default.tres")
	var ref := JoustReferee.new()
	ref.rules = rules
	var nodes: Array[Dummy] = []
	for i in 3:
		var d := Dummy.new()
		d.sim = BikeSim.new(stats, track)
		d.sim.direction = 1
		d.sim.speed = 30.0
		nodes.append(d)
	nodes[1].sim.s = gap
	nodes[2].sim.s = gap + 3.0
	nodes[2].sim.x = 2.0
	for d in nodes:
		ref.add_fighter(d, Color.RED)
	return [ref, nodes]


func _free(arena: Array) -> void:
	for d: Dummy in arena[1]:
		d.free()
	arena[0].free()


func test_one_rocket_and_slow_reload_needs_ammo() -> void:
	var b := BazookaState.new()
	assert_true(b.fire(), "um foguete")
	assert_false(b.fire(), "só um")
	b.step(10.0, rules, true)
	assert_false(b.loaded, "sem reserva não recarrega")
	assert_true(b.add_rocket(rules), "caixa: foguete de reserva")
	b.step(rules.bazooka_reload * 0.5, rules, false)
	assert_false(b.loaded, "no coldre não recarrega")
	for i in int(rules.bazooka_reload / 0.1) + 2:
		b.step(0.1, rules, true)
	assert_true(b.loaded, "na mão, depois de %.1f s, carregada" % rules.bazooka_reload)
	assert_eq(b.reserve, 0, "gastou a reserva")
	for i in rules.bazooka_reserve_max:
		b.add_rocket(rules)
	assert_false(b.add_rocket(rules), "reserva cheia: a caixa fica na pista")


func test_rocket_hits_damages_area_and_throws_everyone() -> void:
	var arena := _arena()
	var ref: Node = arena[0]
	var nodes: Array = arena[1]
	var fighters: Array = ref.get("fighters")
	var origin: Vector3 = ref.call("chest_of", 0)
	var target: Vector3 = ref.call("chest_of", 1)
	ref.call("fire_rocket", 0, origin + (target - origin).normalized(), (target - origin).normalized())
	for i in 240:
		ref.call("_step_rockets", 1.0 / 120.0)
		if (ref.get("rockets") as Array).is_empty():
			break
	assert_true((ref.get("rockets") as Array).is_empty(), "explodiu")
	var direct: float = 100.0 - fighters[1].rider
	assert_true(direct >= rules.blast_rider, "em cheio: dano absurdo no piloto (%.0f)" % direct)
	assert_true(fighters[1].machine < 100.0 - rules.blast_machine, "e na moto")
	assert_true(fighters[2].rider < 100.0, "quem estava do lado também leva")
	assert_true(fighters[2].rider > fighters[1].rider, "mas menos")
	assert_eq(nodes[1].sim.mode, BikeSim.Mode.AIR, "voou")
	assert_eq(nodes[2].sim.mode, BikeSim.Mode.AIR, "o vizinho também voou")
	assert_true(nodes[1].sim.air_vel.y > 5.0, "para cima")
	assert_eq(fighters[0].rider, 100.0, "quem atirou não se machuca")
	_free(arena)


func test_boost_is_immune_and_far_is_safe() -> void:
	var arena := _arena(60.0)
	var ref: Node = arena[0]
	var fighters: Array = ref.get("fighters")
	fighters[2].boost_until = 999.0
	ref.call("explode", 0, (ref.call("chest_of", 1) as Vector3), 1)
	assert_true(fighters[1].rider < 100.0)
	assert_eq(fighters[2].rider, 100.0, "boost: imortal")
	ref.call("explode", 0, Vector3(0, 0, 500), -1)
	assert_eq(fighters[0].machine, 100.0, "longe: nada")
	_free(arena)


func test_thrown_bike_lands_back_on_the_ring() -> void:
	var track := RingTrack.new()
	var sim := BikeSim.new(preload("res://src/vehicle/bike_stats_default.tres"), track)
	sim.speed = 30.0
	sim.direction = 1
	sim.blast(Vector3.UP * rules.blast_lift + track.outward(0.0) * -12.0)
	var events: Array[StringName] = []
	for i in 1200:
		sim.step(BikeIntent.new(), 1.0 / 120.0)
		events.append_array(sim.events)
		if sim.mode == BikeSim.Mode.TRACK:
			break
	assert_eq(sim.mode, BikeSim.Mode.TRACK, "caiu de volta na pista")
	assert_true(absf(sim.x) <= track.half_width, "dentro da pista")
	assert_true(events.has(&"hard_land") or events.has(&"crooked_land"), "pouso que dói")


func test_bazooka_reward_fills_the_holsters_and_asks() -> void:
	var run := CampaignRun.start_at(5)
	assert_eq(run.weapons, [WeaponCatalog.GUN, WeaponCatalog.FIRE] as Array[StringName], "luta 6: pistola e fogo")
	run.win(80.0, 80.0, 0.0)
	assert_eq(run.pending_weapon, WeaponCatalog.BAZOOKA, "a bazuca pede lugar: ARSENAL CHEIO")
	var skip := CampaignRun.start_at(6)
	assert_true(skip.weapons.has(WeaponCatalog.BAZOOKA) and skip.weapons.has(WeaponCatalog.FIRE), "pelo código, a mais nova entra")
	assert_false(skip.weapons.has(WeaponCatalog.GUN), "no lugar da mais velha")


## ADR-59: foguete mais rápido, explosão maior e tremor que cai com a distância.
func test_faster_rocket_and_quake_falloff() -> void:
	var rules := JoustRules.new()
	assert_true(rules.rocket_speed >= 120.0, "foguete rápido (%.0f m/s)" % rules.rocket_speed)
	assert_true(rules.blast_radius >= 10.0, "explosão mais ampla")
	var RocketFx := preload("res://src/weapons/rocket_fx.gd")
	assert_almost_eq(RocketFx.quake_at(0.0), 1.0, 0.001, "no centro, tremor cheio")
	assert_true(RocketFx.quake_at(20.0) > RocketFx.quake_at(40.0), "mais longe, menos")
	assert_eq(RocketFx.quake_at(RocketFx.QUAKE_RANGE + 1.0), 0.0, "longe demais, nada")
