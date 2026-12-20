extends "res://tests/test_case.gd"
## ADR-48: boost da esfera (imortal, choque que machuca, sem armas) e braços com IK.

const JoustReferee := preload("res://src/joust/joust_referee.gd")
const RiderArmsModel := preload("res://src/characters/rider_arms_model.gd")


class Dummy extends Node3D:
	var sim: BikeSim
	var lance_state := LanceState.new()
	var boosting := false


func _make(track: RingTrack, s: float, x: float, dir: int) -> Dummy:
	var d := Dummy.new()
	d.sim = BikeSim.new(BikeStats.new(), track)
	d.sim.s = s
	d.sim.x = x
	d.sim.direction = dir
	d.sim.speed = 30.0
	return d


func _referee() -> JoustReferee:
	var track := RingTrack.new()
	var ref := JoustReferee.new()
	ref.rules = JoustRules.new()
	ref.add_fighter(_make(track, 10.0, 0.0, 1), Color.RED)
	ref.add_fighter(_make(track, 10.5, 0.3, -1), Color.BLUE)
	return ref


func test_boost_makes_immortal_and_ends() -> void:
	var ref := _referee()
	ref.grant_boost(0)
	assert_true(ref.fighters[0].node.boosting, "moto avisada")
	assert_true(ref.fighters[0].sim.boost_speed > ref.fighters[0].sim.stats.max_speed, "velocidade acima da máxima")
	var e := EncounterResolver.Effect.new()
	e.rider_damage = 50.0
	e.bike_damage = 50.0
	ref._apply_effect(e, 0, 1)
	assert_eq(ref.fighters[0].rider, ref.fighters[0].max_rider, "imortal no boost")
	ref.clock += ref.rules.boost_time + 0.1
	ref._step_boosts()
	assert_false(ref.fighters[0].node.boosting, "boost acabou")
	assert_eq(ref.fighters[0].sim.boost_speed, 0.0, "velocidade normal")
	for f: JoustReferee.Fighter in ref.fighters:
		f.node.free()


func test_ram_hurts_only_the_other() -> void:
	var ref := _referee()
	ref.grant_boost(0)
	ref._ram(0, 1, Vector3.ZERO)
	assert_eq(ref.fighters[0].machine, ref.fighters[0].max_machine, "quem está de boost não sofre")
	assert_true(ref.fighters[1].rider < ref.fighters[1].max_rider, "quem leva perde piloto")
	assert_true(ref.fighters[1].machine <= ref.fighters[1].max_machine - ref.rules.boost_ram_bike + 0.01, "e moto")
	for f: JoustReferee.Fighter in ref.fighters:
		f.node.free()


func test_sim_accelerates_to_boost_speed() -> void:
	var sim := BikeSim.new(BikeStats.new(), RingTrack.new())
	sim.speed = sim.stats.max_speed
	sim.boost_speed = sim.stats.max_speed * 1.4
	for i in 240:
		sim.step(BikeIntent.new(1.0, 0.0, 0.0), 1.0 / 120.0)
	assert_true(sim.speed > sim.stats.max_speed * 1.3, "passa da máxima no boost")


func test_arm_ik_reaches_the_hand() -> void:
	var root := Node3D.new()
	var rig := RiderArmsModel.Rig.new(root, Vector3(0, 1.2, 0), Vector3(0, 1.1, -0.5), 0.33, 0.31, Vector3(0, -1, 0.2))
	var target := Vector3(0.05, 1.05, -0.45)
	var reached := rig.solve(Vector3(0.02, 1.21, 0.0), target, Vector3(0, -1, 0.2))
	assert_true(reached.distance_to(target) < 0.002, "punho chega ao alvo dentro do alcance")
	assert_true((rig.fore.transform * rig.w0).distance_to(reached) < 0.002, "antebraço termina no punho")
	assert_true((rig.upper.transform * rig.e0).distance_to(rig.fore.transform * rig.e0) < 0.002, "cotovelo junto")
	var far := rig.solve(Vector3.ZERO, Vector3(0, 0, -5.0), Vector3.DOWN)
	assert_true(far.length() <= 0.64 + 0.001, "fora do alcance: para no braço esticado")
	root.free()


func test_weapon_stays_in_the_hand() -> void:
	var body: Node3D = RiderArmsModel.new()
	var holder := Node3D.new()
	holder.add_child(body)
	body.call("_ready")
	var want := Transform3D(Basis.IDENTITY, LanceState.HAND + Vector3(0, 0, -3.0))  # longe demais
	body.call("animate", 0.016, {"lance": want})
	var got: Transform3D = body.get("lance_xf")
	assert_true(got.origin.distance_to(want.origin) > 0.5, "não teleporta a lança até onde a mão não chega")
	var hand: Node3D = body.get("_hand_l")
	var expected: Transform3D = hand.transform * RiderArmsModel.lance_hand_frame().affine_inverse()
	assert_true(got.origin.distance_to(expected.origin) < 0.001, "a lança fica presa à mão")
	holder.free()
