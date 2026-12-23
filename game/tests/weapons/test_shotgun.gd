extends "res://tests/test_case.gd"
## ADR-91: Escopeta remendada. Dois tiros colados, chumbos em cone contados como um golpe só, recarga
## de malabarista e as melhorias dela.

const JoustReferee := preload("res://src/joust/joust_referee.gd")
const RiderArms := preload("res://src/characters/rider_arms_model.gd")
const DT := 1.0 / 120.0


class Dummy:
	extends Node3D
	var sim: BikeSim
	var lance_state := LanceState.new()
	var base := JoustRules.new()

	func rules_of(_id: StringName) -> JoustRules:
		return base


var ref: Node
var bikes: Array[Dummy] = []
var f: Array
var hits: Array


func _arena(gap: float, perks: Array[StringName] = []) -> void:
	var track := RingTrack.new()
	ref = JoustReferee.new()
	ref.rules = JoustRules.new()
	bikes = []
	hits = []
	for i in 2:
		var d := Dummy.new()
		d.sim = BikeSim.new(BikeStats.new(), track)
		d.sim.s = gap * i
		d.sim.speed = 20.0
		bikes.append(d)
		ref.add_fighter(d, Color.RED)
	f = ref.get("fighters")
	f[0].perks = perks
	ref.shot_hit.connect(func(_o: int, t: int, r: EncounterResolver.Result, _p: Vector3) -> void: hits.append([t, r.defender.rider_damage]))


func _blast() -> void:
	var from: Vector3 = ref.chest_of(0)
	ref.fire_volley(0, from, ref.chest_of(1) - from)
	for i in 20:
		ref._step_bullets(DT)


func _hurt() -> float:
	return 200.0 - f[1].rider - f[1].machine


func _done() -> void:
	for d in bikes:
		d.free()
	ref.free()


func test_two_shots_almost_together_then_the_juggle() -> void:
	var rules := JoustRules.new()
	var sg := ShotgunState.new()
	assert_true(sg.fire(rules))
	assert_false(sg.fire(rules), "quase sem espera, mas não no mesmo instante")
	sg.step(rules.sg_cooldown + 0.001, rules, true)
	assert_true(rules.sg_cooldown < 0.2 and sg.fire(rules), "o segundo sai logo")
	assert_true(sg.reload_left > 0.0, "vazia: recarrega sozinha")
	sg.step(rules.sg_reload * 0.6, rules, true)
	sg.step(0.1, rules, false)
	assert_almost_eq(sg.reload_progress(rules), 0.0, 0.001, "guardou no meio: recomeça")
	sg.step(rules.sg_reload + 0.01, rules, true)
	assert_eq(sg.ammo, 2)


func test_pellets_stay_in_the_cone_and_are_the_same_for_everyone() -> void:
	var dir := Vector3(0.3, -0.1, -1.0)
	var a := ShotgunState.pellets(dir, 9, 4.0)
	assert_eq(a, ShotgunState.pellets(dir, 9, 4.0))
	assert_eq(a.size(), 9)
	for d in a:
		assert_true(rad_to_deg(d.angle_to(dir)) <= 4.01)


func test_damage_fades_with_distance_and_ends_at_the_range() -> void:
	var hurt: Array[float] = []
	for gap: float in [5.0, 25.0, 60.0]:
		_arena(gap)
		_blast()
		hurt.append(_hurt())
		if gap < 50.0:
			assert_eq(hits.size(), 1, "os chumbos contam como um golpe só a %d m" % gap)
		_done()
	assert_true(hurt[0] > 25.0, "de perto arrasa: %.1f" % hurt[0])
	assert_true(hurt[1] < hurt[0] * 0.6 and hurt[1] > 0.0, "a 25 m bem menos: %.1f" % hurt[1])
	assert_eq(hurt[2], 0.0, "a 60 m nada")


## A aura para o tiro inteiro com um aviso só, não um por chumbo.
func test_aura_stops_the_whole_shot_once() -> void:
	_arena(8.0)
	var parried := [0]
	ref.shot_parried.connect(func(_o: int, _t: int, _p: bool, _at: Vector3) -> void: parried[0] += 1)
	bikes[1].lance_state.shielding = true
	bikes[1].lance_state.shield_time = 5.0
	f[1].lance = bikes[1].lance_state
	_blast()
	assert_eq(_hurt(), 0.0)
	assert_eq(parried[0], 1)
	_done()


func test_perks() -> void:
	_arena(6.0)
	_blast()
	_blast()
	var plain := _hurt()
	assert_true(bikes[1].sim.stagger < 0.5)
	_done()
	_arena(6.0, [&"segunda_dose", &"coice_mula", &"cartucho_fogo"])
	_blast()
	_blast()
	assert_almost_eq(_hurt(), plain * 1.3, 0.5, "o segundo tiro causa +60%")
	assert_true(bikes[1].sim.stagger > 0.5, "coice de mula atordoa")
	assert_true(f[1].burning(ref.clock), "cartucho dragão põe fogo")
	_done()


func test_air_shot_fires_once_per_reload() -> void:
	var rules := JoustRules.new()
	var sg := ShotgunState.new()
	for i in 2:
		sg.cooldown = 0.0
		sg.fire(rules)
	assert_false(sg.air_shot(rules), "ainda não subiu")
	sg.step(rules.sg_reload * 0.3, rules, true)
	assert_true(sg.air_shot(rules))
	assert_false(sg.air_shot(rules), "um por recarga")


## A coreografia: nada pula de lugar, a arma gira no alto e a mão a pega pelos canos.
func test_juggle_is_continuous() -> void:
	var hip := Transform3D(Basis.IDENTITY, RiderArms.GUN_HAND)
	var last := ShotgunAnim.at(0.0, hip)
	assert_true((last.gun as Transform3D).origin.distance_to(hip.origin) < 0.001, "começa na mão")
	var top := 0.0
	for k in range(1, 401):
		var now := ShotgunAnim.at(k / 400.0, hip)
		for part: String in ["left", "xf"]:
			assert_true((now[part] as Transform3D).origin.distance_to((last[part] as Transform3D).origin) < 0.03, "%s pulou em %.3f" % [part, k / 400.0])
		var a := (now.gun as Transform3D) * ShotgunAnim.MASS
		assert_true(a.distance_to((last.gun as Transform3D) * ShotgunAnim.MASS) < 0.03, "a arma pulou em %.3f" % (k / 400.0))
		top = maxf(top, a.y)
		last = now
	assert_true(top > hip.origin.y + 0.2, "sobe no ar")
	assert_true((last.gun as Transform3D).origin.distance_to(hip.origin) < 0.001, "termina na mão")
	var caught := ShotgunAnim.caught(1.0)
	assert_true((caught * ShotgunModel.barrel_xf(1.0)).basis.z.y > 0.5, "de ponta-cabeça: os canos para baixo")
