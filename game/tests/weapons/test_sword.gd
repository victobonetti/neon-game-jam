extends "res://tests/test_case.gd"
## ADR-63: espada de neon. Raspa à esquerda carregando; clique dá um corte vertical pela
## esquerda (preparo, corte, volta); pega quem passa na faixa da esquerda; a aura apara e trava;
## a lâmina descendo corta balas.

const JoustReferee := preload("res://src/joust/joust_referee.gd")
const DT := 1.0 / 120.0
var rules := JoustRules.new()


class Dummy:
	extends Node3D
	var sim: BikeSim
	var lance_state := LanceState.new()
	var sword: SwordState = null


## Atacante (0, com espada) e alvo (1) vindo de frente, a `lateral` m à esquerda do atacante e
## `ahead` m à frente.
func _duel(lateral: float = 2.3, ahead: float = 1.0) -> Array:
	var track := RingTrack.new()
	var stats := preload("res://src/vehicle/bike_stats_default.tres")
	var ref := JoustReferee.new()
	ref.rules = rules
	var a := Dummy.new()
	a.sim = BikeSim.new(stats, track)
	a.sim.direction = 1
	a.sim.s = 50.0
	a.sim.speed = 25.0
	a.sword = SwordState.new()
	var d := Dummy.new()
	d.sim = BikeSim.new(stats, track)
	d.sim.direction = -1
	d.sim.s = 50.0 + ahead
	d.sim.speed = 25.0
	# Lado da pista que é a esquerda do atacante.
	for side: float in [1.0, -1.0]:
		d.sim.x = a.sim.x + side * lateral
		if (a.sim.pose().affine_inverse() * d.sim.world_position()).x < 0.0:
			break
	ref.add_fighter(a, Color.RED)
	ref.add_fighter(d, Color.BLUE)
	return [ref, a, d]


func _free(duel: Array) -> void:
	duel[1].free()
	duel[2].free()
	duel[0].free()


## Leva o golpe até o começo do corte ativo (mais `extra` s).
func _to_active(sword: SwordState, extra: float = 0.0) -> void:
	assert_true(sword.swing(), "golpe começou")
	var t := 0.0
	while t < rules.sword_windup + extra + 0.0001:
		sword.step(DT, rules, true, true, 25.0)
		t += DT
	assert_true(sword.is_active(), "no corte")


func test_scraping_charges_the_blade() -> void:
	var s := SwordState.new()
	for i in int(rules.sword_charge_time / DT * 0.5):
		s.step(DT, rules, true, true, 25.0)
	assert_true(s.scraping, "raspando no chão")
	assert_almost_eq(s.charge, 0.5, 0.02, "metade em metade do tempo")
	for i in int(rules.sword_charge_time / DT):
		s.step(DT, rules, true, true, 25.0)
	assert_eq(s.charge, 1.0, "cheia")
	var slow := SwordState.new()
	for i in 120:
		slow.step(DT, rules, true, true, 3.0)
	assert_eq(slow.charge, 0.0, "parado não raspa")
	var air := SwordState.new()
	for i in 120:
		air.step(DT, rules, true, false, 25.0)
	assert_eq(air.charge, 0.0, "no ar não raspa")
	var hungry := SwordState.new()
	var fast := WeaponStats.rules_for(rules, WeaponCatalog.SWORD, [["sword_charge_time", "*", 0.5]])
	for i in int(rules.sword_charge_time / DT * 0.5):
		hungry.step(DT, fast, true, true, 25.0)
	assert_almost_eq(hungry.charge, 1.0, 0.02, "LÂMINA FAMINTA: 2x mais rápido")


func test_swing_phases_and_cooldown() -> void:
	var s := SwordState.new()
	s.charge = 0.8
	assert_true(s.swing())
	assert_eq(s.charge, 0.0, "a carga vai toda no golpe")
	assert_almost_eq(s.swing_charge, 0.8, 0.001)
	assert_false(s.swing(), "não emenda no meio do golpe")
	var seen := {}
	var t := 0.0
	while s.is_swinging() and t < 3.0:
		seen[s.phase] = true
		s.step(DT, rules, true, true, 25.0)
		t += DT
	assert_true(seen.has(SwordState.Phase.WINDUP) and seen.has(SwordState.Phase.ACTIVE) and seen.has(SwordState.Phase.RECOVER), "preparo, corte e volta")
	assert_almost_eq(t, rules.sword_windup + rules.sword_active + rules.sword_recover, 0.03, "duração do golpe")
	assert_false(s.can_swing(), "espera o fôlego")
	for i in int(rules.sword_cooldown / DT) + 2:
		s.step(DT, rules, true, true, 25.0)
	assert_true(s.can_swing(), "pronto de novo")


func test_blade_scrapes_left_and_swings_overhead_to_the_front() -> void:
	var s := SwordState.new()
	var rest := s.blade(rules)
	var tip: Vector3 = rest[0] + (rest[1] as Vector3) * rules.sword_length
	assert_true(tip.y >= 0.0 and tip.y < 0.25, "em repouso a ponta raspa no chão (%.2f)" % tip.y)
	assert_true(tip.x < -1.0, "à esquerda")
	assert_true(tip.z < -2.0, "à frente, onde o piloto vê")
	s.swing()
	var highest := -INF
	var front_low := false
	for i in int((rules.sword_windup + rules.sword_active) / DT):
		s.step(DT, rules, true, true, 25.0)
		var b := s.blade(rules)
		var p: Vector3 = b[0] + (b[1] as Vector3) * rules.sword_length
		highest = maxf(highest, p.y)
		if s.is_active() and p.z < -2.0 and p.y < 1.4:
			front_low = true
			assert_true(p.x < -1.6, "o corte desce pela esquerda, na linha do rival (%.2f)" % p.x)
	assert_true(highest > 3.5, "a lâmina enorme passa por cima (%.1f m)" % highest)
	assert_true(front_low, "e desce pela frente")


func test_reach_is_the_left_lane() -> void:
	assert_true(SwordState.in_reach(Vector3(-rules.ideal_distance, 0, 0), rules), "rival na linha da justa, do lado")
	assert_true(SwordState.in_reach(Vector3(-rules.ideal_distance, 0, -2.5), rules), "um pouco à frente")
	assert_false(SwordState.in_reach(Vector3(rules.ideal_distance, 0, 0), rules), "à direita não")
	assert_false(SwordState.in_reach(Vector3(-5.0, 0, 0), rules), "longe demais")
	assert_false(SwordState.in_reach(Vector3(-2.0, 0, -8.0), rules), "ainda chegando")
	assert_eq(SwordState.zone_for(0.1), HitZones.Zone.HELMET, "cedo: vem do alto")
	assert_eq(SwordState.zone_for(0.5), HitZones.Zone.CHEST)
	assert_eq(SwordState.zone_for(0.9), HitZones.Zone.BIKE, "tarde: já baixa")


func test_slash_hits_once_per_swing_and_scales_with_charge() -> void:
	var duel := _duel()
	var ref: Node = duel[0]
	var a: Dummy = duel[1]
	var fighters: Array = ref.get("fighters")
	var hits: Array = []
	ref.connect("slashed", func(o: int, t: int, r: EncounterResolver.Result, _p: Vector3) -> void: hits.append([o, t, r]))
	a.sword.charge = 1.0
	_to_active(a.sword)
	ref.call("_step_swords")
	ref.call("_step_swords")
	assert_eq(hits.size(), 1, "um corte por golpe")
	assert_eq(hits[0][1], 1)
	assert_eq(hits[0][2].attacker.outcome, EncounterResolver.Outcome.CRIT, "começo do corte: capacete")
	var lost: float = 100.0 - fighters[1].rider
	assert_almost_eq(lost, rules.sword_helmet_rider * rules.sword_charge_max_mult * (1.0 + ref.call("impact_bonus", 0, 1)), 0.5, "carga cheia: dano máximo")
	var weak := JoustReferee.slash_result(HitZones.Zone.HELMET, 0.0, rules.sword_charge_min_mult, rules)
	assert_true(weak.defender.rider_damage < lost, "sem carga bate menos")
	var bike := JoustReferee.slash_result(HitZones.Zone.BIKE, 0.0, 1.0, rules)
	assert_eq(bike.defender.rider_damage, 0.0, "baixo: só na moto")
	assert_true(bike.defender.bike_damage > 0.0)
	_free(duel)


func test_right_side_and_far_are_safe() -> void:
	for d: Array in [[2.3, 1.0], [-2.3, 12.0]]:
		var duel := _duel(2.3, d[1])
		var ref: Node = duel[0]
		var a: Dummy = duel[1]
		var target: Dummy = duel[2]
		if d[0] > 0.0:
			target.sim.x = a.sim.x - (target.sim.x - a.sim.x)  # passa para a direita
		_to_active(a.sword)
		ref.call("_step_swords")
		assert_eq(ref.get("fighters")[1].rider, 100.0, "fora da faixa da esquerda não pega")
		_free(duel)


func test_aura_parries_and_staggers_the_swordsman() -> void:
	var duel := _duel()
	var ref: Node = duel[0]
	var a: Dummy = duel[1]
	var d: Dummy = duel[2]
	var parried: Array = []
	ref.connect("slash_parried", func(_o: int, _t: int, perfect: bool, _p: Vector3) -> void: parried.append(perfect))
	d.lance_state.shielding = true
	d.lance_state.shield_time = 0.03
	_to_active(a.sword)
	ref.call("_step_swords")
	assert_eq(parried.size(), 1, "aparou")
	assert_true(parried[0], "na hora: perfeita")
	assert_eq(ref.get("fighters")[1].rider, 100.0, "sem dano")
	assert_true(a.sword.parried and a.sword.phase == SwordState.Phase.RECOVER, "o golpe acabou")
	assert_true(a.sim.stagger > 0.0 or a.sim.wobble != 0.0, "quem bateu balança")
	_free(duel)


func test_falling_blade_cuts_bullets() -> void:
	var duel := _duel(2.3, 30.0)
	var ref: Node = duel[0]
	var a: Dummy = duel[1]
	var cut: Array = []
	ref.connect("bullet_cut", func(o: int, _p: Vector3) -> void: cut.append(o))
	_to_active(a.sword)
	var chest: Vector3 = ref.call("chest_of", 0)
	var left := -(a.sim.pose().basis.x).normalized()
	var origin := chest + left * 6.0
	ref.call("fire", 1, origin, (chest - origin).normalized())
	for i in 10:
		ref.call("_step_bullets", DT)
	assert_eq(cut, [0], "a lâmina cortou a bala")
	assert_eq(ref.get("fighters")[0].rider, 100.0, "sem dano")
	_free(duel)


func test_sword_in_catalog_arena_and_roguelike() -> void:
	assert_true(WeaponCatalog.DATA.has(WeaponCatalog.SWORD))
	assert_true(CampaignRun.RIVALS[&"espadachim"].has("sword"), "o espadachim usa")
	var script: GDScript = load("res://src/core/joust_session.gd")
	var session: Node = script.new()
	assert_true((session.get("player_weapons") as Array).has(WeaponCatalog.SWORD), "arena: arsenal completo")
	session.free()


func test_swordsman_rival_cuts_on_a_real_pass() -> void:
	var track := RingTrack.new()
	var stats := preload("res://src/vehicle/bike_stats_default.tres")
	var ref := JoustReferee.new()
	ref.rules = rules
	var player := Dummy.new()
	player.sim = BikeSim.new(stats, track)
	player.sim.direction = 1
	player.sim.s = 0.0
	player.sim.speed = 22.0
	var rival: Node3D = preload("res://src/vehicle/rival_bike.gd").new()
	rival.setup(track, stats, player.sim, rules, 140.0, 0.0, -1)
	ref.add_fighter(player, Color.RED)
	ref.add_fighter(rival, Color.BLUE)
	rival.call("arm_sword", 1.0)
	ref.get("fighters")[1].sword = rival.get("sword")
	var cuts: Array = []
	ref.connect("slashed", func(o: int, t: int, _r: EncounterResolver.Result, _p: Vector3) -> void: cuts.append([o, t]))
	var swung := false
	for i in int(8.0 / DT):
		player.sim.step(BikeIntent.new(0.0, 0.6, 0.0), DT)
		rival._physics_process(DT)
		ref.call("_step_swords")
		swung = swung or (rival.get("sword") as SwordState).is_swinging()
		if not cuts.is_empty():
			break
	assert_true(swung, "o espadachim golpeou na passada")
	assert_eq(cuts, [[1, 0]], "e cortou o jogador")
	assert_true(ref.get("fighters")[0].rider < 100.0 or ref.get("fighters")[0].machine < 100.0, "com dano")
	player.free()
	rival.free()
	ref.free()
