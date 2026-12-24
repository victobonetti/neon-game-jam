extends "res://tests/test_case.gd"
## ADR-89: Machado do Vazio. Primária de golpe, carrega sozinha, atravessa a aura; a energia só existe com
## a arma na mão.

const JoustReferee := preload("res://src/joust/joust_referee.gd")
const VoidAxeModel := preload("res://src/weapons/void_axe_model.gd")
const DT := 1.0 / 120.0


class Dummy:
	extends Node3D
	var sim: BikeSim
	var lance_state := LanceState.new()
	var sword := SwordState.new()
	var own: JoustRules

	func rules_of(_id: StringName) -> JoustRules:
		return own

	func melee_id() -> StringName:
		return WeaponCatalog.AXE


func test_axe_is_a_swung_primary() -> void:
	assert_eq(WeaponCatalog.slot_of(WeaponCatalog.AXE), WeaponCatalog.PHYSICAL)
	assert_true(WeaponCatalog.is_swung(WeaponCatalog.AXE) and WeaponCatalog.is_swung(WeaponCatalog.SWORD))
	assert_false(WeaponCatalog.is_swung(WeaponCatalog.LANCE) or WeaponCatalog.is_swung(WeaponCatalog.GUN))
	assert_true(WeaponCatalog.self_charging(WeaponCatalog.AXE))


func test_bike_swings_the_axe_with_its_own_rules() -> void:
	var bike: Node3D = load("res://src/vehicle/bike.gd").new()
	var rules := JoustRules.new()
	bike.set("rules", rules)
	bike.call("set_weapons", [WeaponCatalog.AXE, WeaponCatalog.GUN])
	assert_eq(bike.call("melee_id"), WeaponCatalog.AXE)
	assert_true(bike.call("melee_rules").sword_sweep and bike.call("melee_rules").sword_pierce > 0.0)
	assert_eq(rules.sword_pierce, 0.0, "a espada não atravessa")
	bike.free()


## A aparada comum deixa passar parte do dano; a perfeita segura tudo.
func test_void_goes_through_the_aura() -> void:
	for perfect: bool in [false, true]:
		var track := RingTrack.new()
		var ref := JoustReferee.new()
		ref.rules = JoustRules.new()
		var bikes: Array[Dummy] = []
		for i in 2:
			var d := Dummy.new()
			d.own = WeaponStats.rules_for(ref.rules, WeaponCatalog.AXE)
			d.sim = BikeSim.new(BikeStats.new(), track)
			d.sim.s = 50.0 + i
			d.sim.speed = 20.0
			bikes.append(d)
		for side: float in [2.3, -2.3]:
			bikes[1].sim.x = bikes[0].sim.x + side
			if (bikes[0].sim.pose().affine_inverse() * bikes[1].sim.world_position()).x < 0.0:
				break
		for d in bikes:
			ref.add_fighter(d, Color.RED)
		bikes[1].lance_state.shielding = true
		bikes[1].lance_state.shield_time = 0.03 if perfect else 1.0
		assert_true(bikes[0].sword.swing())
		while bikes[0].sword.active_ratio(bikes[0].own) < 0.4:  # a varrida já chegou nos dois lados
			bikes[0].sword.step(DT, bikes[0].own, true, true, 20.0)
		ref.call("_step_swords")
		assert_true(bikes[0].sword.parried, "aparado")
		var hurt: float = 100.0 - ref.get("fighters")[1].rider
		assert_true(hurt == 0.0 if perfect else hurt > 3.0 and hurt < 20.0, "passou %s" % hurt)
		for d in bikes:
			d.free()
		ref.free()


## Apagada ao nascer; acende na mão e apaga quando guardada. O repouso é erguido, fora do chão.
func test_energy_lights_only_in_hand() -> void:
	var axe: Node3D = VoidAxeModel.new()
	axe.set("length", 2.5)
	axe._ready()
	assert_eq(axe.get("lit"), 0.0)
	for i in 30:
		axe.call("burn", true, 1.0 / 60.0)
	assert_eq(axe.get("lit"), 1.0, "acesa")
	axe.call("burn", false, 1.0 / 60.0)
	assert_eq(axe.get("lit"), 0.0, "guardada")
	axe.free()
	var own := WeaponStats.rules_for(JoustRules.new(), WeaponCatalog.AXE)
	var pose := SwordState.new().blade(own)
	assert_true((pose[1] as Vector3).y > 0.3, "aponta para cima")


## ADR-94: o golpe pega os 180° da frente, dos dois lados, e nada atrás.
func test_swing_covers_the_front_half() -> void:
	var own := WeaponStats.rules_for(JoustRules.new(), WeaponCatalog.AXE)
	for deg: float in [-90.0, -45.0, 0.0, 45.0, 90.0]:
		var at := Vector3(sin(deg_to_rad(deg)), 0.0, -cos(deg_to_rad(deg))) * 3.0
		assert_true(SwordState.in_reach(at, own), "a %d graus" % deg)
		assert_true(SwordState.swept(at, 1.0, own), "a lâmina chega a %d graus" % deg)
	assert_false(SwordState.in_reach(Vector3(0, 0, 2.5), own), "atrás não")
	assert_false(SwordState.in_reach(Vector3(-2.0, 0, 2.0), own), "atrás à esquerda não")
	assert_false(SwordState.in_reach(Vector3(0, 0, -4.6), own), "longe demais")
	assert_false(SwordState.swept(Vector3(3, 0, 0), 0.05, own), "começa pela esquerda")
	assert_eq(SwordState.zone_at(Vector3(0, 0, -3), 0.5, own), HitZones.Zone.HELMET)
	assert_eq(SwordState.zone_at(Vector3(-3, 0, 0), 0.5, own), HitZones.Zone.CHEST)
	assert_eq(SwordState.zone_at(Vector3(3, 0, 0), 0.5, own), HitZones.Zone.BIKE)


## A arma nunca pula: do repouso ao fim da volta, cada passo é curto, aparado ou não.
func test_swing_is_one_continuous_movement() -> void:
	var own := WeaponStats.rules_for(JoustRules.new(), WeaponCatalog.AXE)
	for blocked: bool in [false, true]:
		var s := SwordState.new()
		s.swing()
		var last := s.blade(own)
		var seen_front := false
		for i in 400:
			s.step(DT, own, true, true, 20.0)
			if blocked and s.active_ratio(own) > 0.4:
				s.parry(own)
			var now := s.blade(own)
			assert_true((now[0] as Vector3).distance_to(last[0]) < 0.12, "mão no passo %d" % i)
			assert_true((now[1] as Vector3).angle_to(last[1]) < 0.4, "lâmina no passo %d: %s" % [i, (now[1] as Vector3).angle_to(last[1])])
			seen_front = seen_front or (now[1] as Vector3).z < -0.85
			last = now
		assert_true(seen_front or blocked, "passa pela frente")
