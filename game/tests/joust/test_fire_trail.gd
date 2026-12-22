extends "res://tests/test_case.gd"
## ADR-51: rastro de fogo — tanque, chamas, contato, queimadura e as exceções.

const JoustReferee := preload("res://src/joust/joust_referee.gd")
const DT := 1.0 / 120.0


class Dummy extends Node3D:
	var sim: BikeSim
	var lance_state := LanceState.new()
	var flame_wanted := false


func _make(track: RingTrack, s: float, x: float, dir: int) -> Dummy:
	var d := Dummy.new()
	d.sim = BikeSim.new(BikeStats.new(), track)
	d.sim.s = s
	d.sim.x = x
	d.sim.direction = dir
	return d


func _referee(nodes: Array) -> Node:
	var ref: Node = JoustReferee.new()
	ref.rules = JoustRules.new()
	for n in nodes:
		ref.call("add_fighter", n, Color.WHITE)
	return ref


func _tick(ref: Node, nodes: Array, ticks: int, speed: float = 20.0) -> void:
	for i in ticks:
		for n: Dummy in nodes:
			if speed >= 0.0:
				n.sim.speed = speed
			n.sim.step(BikeIntent.new(0.5), DT)
		ref.call("_physics_process", DT)


func test_tank_drains_while_holding_and_refills_after() -> void:
	var track := RingTrack.new()
	var a := _make(track, 0.0, 0.0, 1)
	var b := _make(track, 300.0, 0.0, 1)
	var ref := _referee([a, b])
	var me: Object = ref.get("fighters")[0]
	me.set("fire_owned", true)
	a.flame_wanted = true
	var rules: JoustRules = ref.get("rules")
	_tick(ref, [a, b], 120)
	assert_almost_eq(float(me.get("fuel")), 1.0 - 1.0 / rules.fire_fuel_time, 0.03, "1 s gasta 1/%.1f do tanque" % rules.fire_fuel_time)
	var trails: FireTrails = ref.call("fires")
	assert_true(trails.flames.size() > 10, "deixou chamas (%d)" % trails.flames.size())
	_tick(ref, [a, b], int(rules.fire_fuel_time * 120.0) + 240)
	assert_almost_eq(float(me.get("fuel")), 0.0, 0.001, "segurando vazio não enche (ADR-60)")
	assert_almost_eq(float(me.get("fuel")), 0.0, 0.001, "segurando, esvazia")
	a.flame_wanted = false
	_tick(ref, [a, b], int(rules.fire_regen_delay * 100.0))
	assert_almost_eq(float(me.get("fuel")), 0.0, 0.001, "espera antes de encher")
	_tick(ref, [a, b], 360)
	assert_true(float(me.get("fuel")) > 0.3, "enche sozinho depois")
	ref.free()
	a.free()
	b.free()


func test_contact_burns_and_owner_is_immune() -> void:
	var track := RingTrack.new()
	var owner := _make(track, 0.0, 0.0, 1)
	var victim := _make(track, 0.0, 0.0, 1)
	var ref := _referee([owner, victim])
	var fo: Object = ref.get("fighters")[0]
	var fv: Object = ref.get("fighters")[1]
	fo.set("fire_owned", true)
	var trails: FireTrails = ref.call("fires")
	trails.lay(0, track.to_world(40.0, 0.0), 20.0, 0.0, 40.0, 0.0, true)
	owner.sim.s = 40.0
	victim.sim.s = 300.0
	_tick(ref, [owner, victim], 60, 0.0)
	assert_almost_eq(float(fo.get("rider")), 100.0, 0.001, "o dono passa no próprio fogo sem queimar")
	owner.sim.s = 120.0
	victim.sim.s = 40.0
	_tick(ref, [owner, victim], 2, 0.0)
	assert_true(float(fv.get("rider")) < 100.0 - 4.0, "contato tira vida")
	assert_true(fv.call("burning", float(ref.get("clock"))), "pegou fogo")
	victim.sim.s = 200.0
	var after_touch: float = fv.get("rider")
	_tick(ref, [owner, victim], 240, 0.0)
	assert_true(float(fv.get("rider")) < after_touch - 4.0, "continua queimando longe da chama")
	_tick(ref, [owner, victim], 240, 0.0)
	assert_false(fv.call("burning", float(ref.get("clock"))), "a queimadura acaba")
	ref.free()
	owner.free()
	victim.free()


func test_aura_and_boost_block_and_put_out_the_fire() -> void:
	var track := RingTrack.new()
	var owner := _make(track, 300.0, 0.0, 1)
	var victim := _make(track, 40.0, 0.0, 1)
	var ref := _referee([owner, victim])
	var fv: Object = ref.get("fighters")[1]
	var trails: FireTrails = ref.call("fires")
	trails.lay(0, track.to_world(40.0, 0.0), 20.0, 0.0, 40.0, 0.0, true)
	victim.lance_state.shielding = true
	_tick(ref, [owner, victim], 30, 0.0)
	assert_almost_eq(float(fv.get("rider")), 100.0, 0.001, "aura acesa: o fogo não pega")
	victim.lance_state.shielding = false
	fv.set("burn_until", 99.0)
	fv.set("burn_owner", 0)
	ref.call("grant_boost", 1)
	_tick(ref, [owner, victim], 2, 0.0)
	assert_false(fv.call("burning", float(ref.get("clock"))), "boost apaga")
	ref.free()
	owner.free()
	victim.free()


func test_airborne_rider_flies_over_the_fire() -> void:
	var rules := JoustRules.new()
	var trails := FireTrails.new(rules)
	trails.lay(0, Vector3(0, 0, 0), 10.0, 0.0, 0.0, 0.0, true)
	assert_eq(trails.touching(Vector3(0.5, 0.0, 0.0), 1, 1.0), 0, "no chão, encosta")
	assert_eq(trails.touching(Vector3(0.5, 2.5, 0.0), 1, 1.0), -1, "no ar, passa por cima")
	assert_eq(trails.touching(Vector3(0.5, 0.0, 0.0), 1, 0.1), -1, "chama recém-posta ainda não queima")
	assert_eq(trails.touching(Vector3(0.5, 0.0, 0.0), 1, rules.fire_life + 0.1), -1, "e um dia apaga")
	trails.step(rules.fire_life + 0.1)
	assert_true(trails.flames.is_empty(), "chama apagada sai da lista")


func test_ai_sees_fire_in_its_line() -> void:
	var track := RingTrack.new()
	var rules := JoustRules.new()
	var trails := FireTrails.new(rules)
	trails.lay(0, track.to_world(60.0, 2.0), 20.0, 0.0, 60.0, 2.0, true)
	var sim := BikeSim.new(BikeStats.new(), track)
	sim.s = 40.0
	sim.x = 1.0
	assert_almost_eq(trails.blocking_x(sim, 1, 40.0, 2.4), 2.0, 0.001, "chama 20 m à frente na linha")
	sim.direction = -1
	assert_true(is_nan(trails.blocking_x(sim, 1, 40.0, 2.4)), "atrás não conta")
	var brain := RivalBrain.new(sim, BikeSim.new(BikeStats.new(), track), rules)
	brain.fire_block_x = 1.5
	sim.direction = 1
	sim.speed = 30.0
	brain.call("_cruise", 1.5)
	assert_true(brain.get("_intent").steer != 0.0, "desvia da linha com fogo")


## ADR-60: o tanque dura bem mais que antes (3,5 s).
func test_tank_lasts_long_enough_to_read() -> void:
	assert_true(JoustRules.new().fire_fuel_time >= 7.0)


## ADR-60: o jato para a frente queima quem está no cone; atrás ou de lado, não.
func test_spray_cone() -> void:
	var rules := JoustRules.new()
	var o := Vector3.ZERO
	var f := Vector3.FORWARD
	assert_true(JoustReferee.in_spray(o, f, Vector3(0, 0, -6), rules), "à frente")
	assert_true(JoustReferee.in_spray(o, f, Vector3(2.5, 0, -9), rules), "um pouco de lado, longe: o cone abre")
	assert_false(JoustReferee.in_spray(o, f, Vector3(0, 0, -rules.fire_spray_range - 1.0), rules), "além do alcance")
	assert_false(JoustReferee.in_spray(o, f, Vector3(0, 0, 4), rules), "atrás")
	assert_false(JoustReferee.in_spray(o, f, Vector3(5, 0, -3), rules), "do lado, perto")


## ADR-72: o pós-combustor cospe o fogo para trás: queima quem vem atrás, não quem está na frente.
func test_spray_burns_rival_behind() -> void:
	var track := RingTrack.new()
	var a := _make(track, 0.0, 0.0, 1)
	var b := _make(track, 0.0, 0.0, 1)
	b.sim.s = a.sim.s - 6.0 * signf(a.sim.forward_vector().dot(track.tangent(a.sim.s)))
	var ref := _referee([a, b])
	var fa: Object = ref.get("fighters")[0]
	var fb: Object = ref.get("fighters")[1]
	fa.set("fire_owned", true)
	a.flame_wanted = true
	_tick(ref, [a, b], 6, 0.0)
	assert_true(float(fb.get("rider")) < 100.0, "o jato pegou o rival atrás")
	assert_true(fb.call("burning", float(ref.get("clock"))), "e ele pega fogo")
	assert_true(bool(ref.get("player_spray_hit")), "o aviso QUEIMANDO ATRÁS acende")
	ref.free()
	a.free()
	b.free()
