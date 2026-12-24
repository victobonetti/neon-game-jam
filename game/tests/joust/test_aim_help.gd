extends "res://tests/test_case.gd"
## ADR-98: ajuda de acerto para quem joga.

const JoustReferee := preload("res://src/joust/joust_referee.gd")
var rules := JoustRules.new()


class Dummy:
	extends Node3D
	var sim: BikeSim
	var lance_state := LanceState.new()


func _duel(gap: float, x: float, same_way: bool = false) -> Node:
	var track := RingTrack.new()
	var ref := JoustReferee.new()
	ref.rules = rules
	for spot: Array in [[0.0, 0.0, 1], [gap, x, 1 if same_way else -1]]:
		var d := Dummy.new()
		d.sim = BikeSim.new(BikeStats.new(), track)
		d.sim.s = spot[0]
		d.sim.x = spot[1]
		d.sim.direction = spot[2]
		ref.add_fighter(d, Color.WHITE)
	return ref


func _drop(ref: Node) -> void:
	for f: Object in ref.get("fighters"):
		(f.get("node") as Node).free()
	ref.free()


## Dispara errando `degrees` para o lado e diz quanto dano fez.
func _shot(helped: bool, degrees: float, weapon: StringName) -> float:
	var ref := _duel(60.0, 0.0)
	if helped:
		AimHelp.apply(ref.get("fighters")[0])
	var from: Vector3 = ref.call("chest_of", 0)
	var dir: Vector3 = ((ref.call("chest_of", 1) as Vector3) - from).normalized().rotated(Vector3.UP, deg_to_rad(degrees))
	ref.call("fire", 0, from, dir, 1.0, weapon)
	for i in 30:
		ref.call("step", 1.0 / 60.0)
	var hurt: float = 200.0 - ref.get("fighters")[1].rider - ref.get("fighters")[1].machine
	_drop(ref)
	return hurt


func test_near_miss_bends_to_the_chest() -> void:
	for weapon: StringName in [WeaponCatalog.GUN, WeaponCatalog.MACHINE_GUN]:
		assert_almost_eq(_shot(true, 2.0, weapon), rules.gun_damage_rider * rules.bullet_keep(60.0), 0.6, "%s: quase na mira acerta" % weapon)
		assert_eq(_shot(false, 2.0, weapon), 0.0, "%s: os rivais não têm ajuda" % weapon)
		assert_eq(_shot(true, 9.0, weapon), 0.0, "%s: longe da mira erra" % weapon)


## A ajuda não dá capacete de graça nem tira o de quem mirou nele.
func test_grazes_never_count_as_helmet() -> void:
	var over := Vector3(0.0, 1.55 + HitZones.HELMET_RADIUS + 0.15, 0.0)
	var graze := AimHelp.hit(over + Vector3(0, 0, -3), over + Vector3(0, 0, 3), AimHelp.REACH)
	assert_eq(graze[0], HitZones.Zone.CHEST, "raspão no alto")
	var low := Vector3(0.27 + 0.2, 0.6, 0.0)
	assert_eq(AimHelp.hit(low + Vector3(0, 0, -3), low + Vector3(0, 0, 3), AimHelp.REACH)[0], HitZones.Zone.BIKE, "raspão embaixo")
	var head := HitZones.HELMET_CENTER
	assert_eq(AimHelp.hit(head + Vector3(0, 0, -3), head + Vector3(0, 0, 3), AimHelp.REACH)[0], HitZones.Zone.HELMET, "em cheio")
	assert_eq(AimHelp.hit(head + Vector3(0, 0, -0.45), head + Vector3(0, 0, -0.3), AimHelp.REACH)[0], HitZones.Zone.NONE, "espera o golpe chegar no capacete")


func test_helmet_shot_is_not_pulled_down() -> void:
	var ref := _duel(40.0, 0.0)
	AimHelp.apply(ref.get("fighters")[0])
	var from: Vector3 = ref.call("chest_of", 0)
	var head: Vector3 = (ref.get("fighters")[1].sim as BikeSim).pose() * HitZones.HELMET_CENTER
	var dir := (head - from).normalized()
	assert_true((ref.call("magnet", 0, from, dir, WeaponCatalog.GUN) as Vector3).is_equal_approx(dir))
	_drop(ref)


## Alcançar alguém por trás com a lança agora acerta, com menos força que de frente.
func test_lance_reaches_a_rival_going_the_same_way() -> void:
	for helped: bool in [true, false]:
		var ref := _duel(12.0, 0.0, true)
		var fighters: Array = ref.get("fighters")
		if helped:
			AimHelp.apply(fighters[0])
		fighters[1].sim.x = -rules.ideal_distance
		fighters[0].sim.speed = 50.0
		fighters[0].lance.lowered = 1.0
		for i in 60:
			for f: Object in fighters:
				(f.get("sim") as BikeSim).step(BikeIntent.new(1.0 if f == fighters[0] else 0.0), 1.0 / 60.0)
			fighters[0].lance.step(true, false, 1.0 / 60.0, rules)
			ref.call("step", 1.0 / 60.0)
		var hurt: float = 200.0 - fighters[1].rider - fighters[1].machine
		assert_true(hurt > 5.0 and hurt < rules.hit_base + rules.hit_speed_bonus if helped else hurt == 0.0, "ajuda %s: %.1f" % [helped, hurt])
		_drop(ref)


func test_lance_snaps_to_the_line_only_near_it() -> void:
	var lance := LanceState.new()
	var goal := lance.snap_to_line(LanceState.level_direction(rules), rules.ideal_distance, 1.0, rules)
	var near := goal.rotated(Vector3.UP, deg_to_rad(7.0))
	assert_true(lance.snap_to_line(near, rules.ideal_distance, 1.0, rules).angle_to(goal) < near.angle_to(goal) * 0.6, "perto: encaixa")
	var far := goal.rotated(Vector3.UP, deg_to_rad(40.0))
	assert_true(lance.snap_to_line(far, rules.ideal_distance, 1.0, rules).is_equal_approx(far), "longe: o olhar manda")


func test_line_steer_points_to_the_ideal_distance() -> void:
	assert_true(AimHelp.line_steer(rules.ideal_distance + 1.5, rules.ideal_distance) < 0.0, "ele passa longe à esquerda: vai para a esquerda")
	assert_true(AimHelp.line_steer(rules.ideal_distance - 1.5, rules.ideal_distance) > 0.0)
	assert_eq(AimHelp.line_steer(12.0, rules.ideal_distance), 0.0, "outra faixa: não mexe")


## Em alguns segundos de luta a metralhadora entrega mais que a pistola e chega perto da escopeta de longe.
func test_machine_gun_is_worth_a_slot() -> void:
	var mg := rules.gun_damage_rider * rules.mg_damage * rules.mg_rate
	var gun := rules.gun_damage_rider / rules.gun_cooldown
	assert_true(mg > gun * 1.2, "dano por segundo %.0f e %.0f" % [mg, gun])
	assert_true(rules.gun_damage_rider * rules.sg_damage * rules.sg_pellets > 36.0, "a escopeta não perdeu força")


## O alvo cruza a tela por 0,5 s com o mouse parado: sobra menos da metade do erro, mas a mira não faz tudo.
func test_aim_follows_part_of_the_target_motion() -> void:
	for start: float in [0.0, 30.0]:
		var look := Vector2(deg_to_rad(start), 0.0)
		var at := Vector2.ZERO
		for i in 60:
			var before := at
			at.x -= deg_to_rad(12.0) / 120.0
			look = AimHelp.follow(look, before, at, 1.0 / 120.0)
		var error := rad_to_deg(look.distance_to(at))
		if start == 0.0:
			assert_true(error > 0.3 and error < 2.8, "perto do alvo sobram %.1f de 6 graus" % error)
		else:
			assert_almost_eq(error, 36.0, 0.05, "longe dele o mouse manda sozinho")
