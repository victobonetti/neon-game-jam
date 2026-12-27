extends "res://tests/test_case.gd"
## ADR-73: comportamentos das melhorias no árbitro.

const JoustReferee := preload("res://src/joust/joust_referee.gd")
const DT := 1.0 / 120.0


class Dummy:
	extends Node3D
	var sim: BikeSim
	var lance_state := LanceState.new()
	var sword := SwordState.new()
	var melee := WeaponCatalog.SWORD
	var base := JoustRules.new()
	var flame_wanted := false

	func rules_of(_id: StringName) -> JoustRules:
		return base

	func melee_id() -> StringName:
		return melee


var ref: Node
var bikes: Array[Dummy] = []
var f: Array


## Jogador em s=0 e dois rivais à frente, na mesma faixa.
func _arena(perks: Array[StringName], gap := 30.0) -> void:
	var track := RingTrack.new()
	ref = JoustReferee.new()
	ref.rules = JoustRules.new()
	bikes = []
	for i in 3:
		var d := Dummy.new()
		d.sim = BikeSim.new(BikeStats.new(), track)
		d.sim.s = gap * i
		d.sim.speed = 20.0
		bikes.append(d)
		ref.add_fighter(d, Color.RED)
	f = ref.get("fighters")
	f[0].perks = perks


func _done() -> void:
	for d in bikes:
		d.free()
	ref.free()


func _shoot(weapon: StringName, damage := 1.0) -> void:
	var from: Vector3 = ref.chest_of(0)
	ref.fire(0, from, ref.chest_of(1) - from, damage, weapon)
	for i in 60:
		ref._step_bullets(DT)


func _hit(target := 1, amount := 10.0) -> float:
	var before: float = f[target].rider
	ref._hurt(target, 0, amount, 0.0, &"melee")
	return before - f[target].rider


func test_damage_multipliers() -> void:
	_arena([&"executor"])
	assert_almost_eq(_hit(), 10.0, 0.01)
	f[1].rider = 30.0
	assert_almost_eq(_hit(), 14.0, 0.01, "executor")
	_done()
	_arena([&"primeiro_sangue"])
	assert_almost_eq(_hit(), 14.0, 0.01, "primeiro golpe")
	assert_almost_eq(_hit(), 10.0, 0.01, "segundo já não")
	_done()
	_arena([&"cercado"])
	assert_almost_eq(_hit(), 11.5, 0.01, "dois rivais de pé")
	_done()
	_arena([&"caca_chefes"])
	f[1].is_boss = true
	assert_almost_eq(_hit(), 12.5, 0.01, "chefe")
	assert_almost_eq(_hit(2), 10.0, 0.01, "lacaio não")
	_done()
	_arena([&"senhor_tempo"])
	ref.slow_active = true
	assert_almost_eq(_hit(), 13.0, 0.01, "câmera lenta")
	_done()
	_arena([&"troca_rapida"])
	ref.weapon_swapped()
	assert_almost_eq(_hit(), 13.5, 0.01, "acabou de trocar")
	_done()


func test_vampire_and_damage_kinds() -> void:
	_arena([&"vampiro"])
	f[0].rider = 50.0
	_hit(1, 20.0)
	assert_almost_eq(f[0].rider, 52.0, 0.01, "10% do dano")
	f[0].in_kind = {&"bullet": 0.6}
	ref._hurt(0, 1, 10.0, 0.0, &"bullet")
	assert_almost_eq(f[0].rider, 46.0, 0.01, "colete")
	_done()


func test_kill_rewards() -> void:
	_arena([&"ferro_velho", &"folego", &"frenesi", &"reacao"])
	f[0].rider = 50.0
	f[0].machine = 50.0
	_hit(1, 200.0)
	ref._check_end()
	assert_true(f[1].down)
	assert_almost_eq(f[0].rider, 65.0, 0.01)
	assert_almost_eq(f[0].machine, 75.0, 0.01)
	assert_almost_eq(_hit(2), 14.0, 0.01, "frenesi")
	bikes[2].sim.s = bikes[1].sim.s + 4.0
	var before: float = f[2].rider
	for i in 40:
		ref._step_rockets(DT)
	assert_true(f[2].rider < before - 5.0, "o derrubado explodiu no vizinho")
	_done()


func test_phoenix_rises_once() -> void:
	_arena([&"fenix"])
	f[0].rider = -5.0
	ref._check_end()
	assert_false(f[0].down, "levantou")
	assert_almost_eq(f[0].rider, 25.0, 0.01)
	assert_false(f[0].boosted(ref.clock), "sem fúria de brinde")
	assert_true(f[0].phoenix_used)
	_done()


func test_total_reflex_and_ice() -> void:
	_arena([&"reflexo_total", &"gelo"])
	bikes[0].lance_state.shielding = true
	bikes[0].lance_state.shield_time = 0.4
	assert_true(f[0].shield_now() < 0.01, "toda aparada é perfeita")
	ref.energy = 0.1
	f[0].rider = 50.0
	var from: Vector3 = ref.chest_of(1)
	ref.fire(1, from, ref.chest_of(0) - from)
	for i in 30:
		ref._step_bullets(DT)
	assert_true(ref.energy >= 0.6 and ref.energy < 1.0, "gelo: mais meia carga (%.2f)" % ref.energy)
	assert_almost_eq(f[0].rider, 58.0, 0.01)
	assert_true(f[1].rider < 100.0, "a bala voltou")
	_done()


func test_pistol_perks() -> void:
	_arena([&"ricochete", &"incendiaria"])
	_shoot(WeaponCatalog.GUN)
	assert_true(f[1].rider < 100.0, "acertou")
	assert_true(f[2].rider < 100.0 or f[2].machine < 100.0, "e saltou para o outro")
	assert_true(f[1].burning(ref.clock), "pegando fogo")
	_done()


func test_machine_gun_pierces() -> void:
	_arena([], 5.0)
	_shoot(WeaponCatalog.MACHINE_GUN)
	var plain: float = f[2].rider + f[2].machine
	_done()
	_arena([&"atravessa"], 5.0)
	_shoot(WeaponCatalog.MACHINE_GUN)
	assert_true(f[1].rider < 100.0, "acertou o primeiro")
	assert_eq(plain, 200.0, "sem a melhoria para no primeiro")
	assert_true(f[2].rider + f[2].machine < 200.0, "atravessou")
	_done()


func test_bat_does_not_cut_bullets_unless_home_run() -> void:
	for perk: bool in [false, true]:
		var perks: Array[StringName] = []
		if perk:
			perks.append(&"homerun")
		_arena(perks)
		bikes[0].melee = WeaponCatalog.BAT
		bikes[0].sword.phase = SwordState.Phase.ACTIVE
		var from: Vector3 = ref.chest_of(1)
		ref.fire(1, from, ref.chest_of(0) - from)
		for i in 30:
			ref._step_bullets(DT)
		assert_eq(f[0].rider < 100.0, not perk, "sem home run a bala entra; com, não")
		assert_eq(f[1].rider < 100.0, perk, "com home run ela volta")
		_done()


## ADR-138: os bônus somam. Entre jogadores (vida 150), o melhor golpe do bastonete com uma carta a mais não
## derruba quem está inteiro.
func test_bonuses_add() -> void:
	_arena([&"primeiro_sangue", &"executor"])
	f[0].dmg_bonus = 0.5
	f[0].counter_until = 1.0
	f[0].swap_until = 1.0
	assert_almost_eq(_hit(), 32.5, 0.01, "1 + 0,5 + 1 + 0,35 + 0,4")
	_done()
	var r := PvpRun.base_rules()
	var top := (r.hit_base + r.hit_speed_bonus) * r.melee_scale
	assert_true(top * 1.8 * (1.0 + 0.5 + 0.4) < PvpRun.HEALTH, "CANHÃO + PRIMEIRO SANGUE")
	assert_true(top * 2.5 * 1.4 < PvpRun.HEALTH, "QUEBRA-ELMO + PRIMEIRO SANGUE")


func test_bat_hits() -> void:
	_arena([&"tungtung", &"nocaute"])
	var e := EncounterResolver.Effect.new()
	for k in 3:
		e = EncounterResolver.Effect.new()
		e.rider_damage = 10.0
		bikes[0].sword.swing_charge = 0.5
		ref._melee_perks(f[0], f[1], WeaponCatalog.BAT, e, Vector3.ZERO)
	assert_almost_eq(e.rider_damage, 25.0, 0.01, "o terceiro dói ×2,5")
	assert_false(f[1].unseated)
	f[1].rider = 40.0
	bikes[0].sword.swing_charge = 1.0
	ref._melee_perks(f[0], f[1], WeaponCatalog.BAT, e, Vector3.ZERO)
	assert_false(f[1].unseated, "com 40% ainda não")
	f[1].rider = 25.0
	ref._melee_perks(f[0], f[1], WeaponCatalog.BAT, e, Vector3.ZERO)
	assert_true(f[1].unseated, "nocaute")
	_done()


## ADR-89: FOME DO VAZIO arranca parte da vida atual; COLAPSO fere e puxa quem está perto.
func test_axe_hits() -> void:
	_arena([&"fome", &"colapso"], 5.0)
	var e := EncounterResolver.Effect.new()
	e.rider_damage = 10.0
	f[1].rider = 50.0
	bikes[0].sword.swing_charge = 0.5
	ref._melee_perks(f[0], f[1], WeaponCatalog.AXE, e, bikes[1].sim.world_position())
	assert_almost_eq(e.rider_damage, 16.0, 0.01, "+12% da vida atual")
	assert_eq(f[2].rider, 100.0, "sem carga cheia não implode")
	bikes[0].sword.swing_charge = 1.0
	ref._melee_perks(f[0], f[1], WeaponCatalog.AXE, e, bikes[1].sim.world_position())
	assert_almost_eq(f[2].rider, 82.0, 0.01, "o vizinho também sofre")
	assert_eq(f[0].rider, 100.0, "quem bateu não")
	_done()


func test_axe_echo_and_event_horizon() -> void:
	_arena([&"eco"])
	var e := EncounterResolver.Effect.new()
	e.rider_damage = 20.0
	ref._melee_perks(f[0], f[1], WeaponCatalog.AXE, e, Vector3.ZERO)
	ref._step_swords()
	assert_eq(f[1].rider, 100.0, "ainda não")
	ref.clock += 0.7
	ref._step_swords()
	assert_almost_eq(f[1].rider, 88.0, 0.01, "60% de novo")
	_done()
	_arena([])
	f[1].perks = [&"horizonte"] as Array[StringName]
	bikes[1].melee = WeaponCatalog.AXE
	bikes[1].sword.charge = 0.3
	_shoot(WeaponCatalog.GUN)
	assert_eq(f[1].rider, 100.0, "engolida")
	assert_almost_eq(bikes[1].sword.charge, 0.1, 0.001)
	_shoot(WeaponCatalog.GUN)
	assert_true(f[1].rider < 100.0, "sem carga, passa")
	_done()


func test_sword_hits() -> void:
	_arena([&"ladrao_luz", &"eletrica"])
	f[0].rider = 50.0
	var e := EncounterResolver.Effect.new()
	ref._melee_perks(f[0], f[1], WeaponCatalog.SWORD, e, Vector3.ZERO)
	assert_almost_eq(f[0].rider, 57.0, 0.01)
	assert_true(e.stagger >= 1.0 and e.speed_keep <= 0.6)
	_done()


func test_lance_pierces_aura_and_explodes() -> void:
	_arena([&"perfurante"])
	var parried := EncounterResolver.strike(HitZones.Zone.CHEST, false, 1.0, 0.4, ref.rules)
	ref._apply_strike(0, 1, parried, 1.0)
	assert_almost_eq(f[1].rider, 100.0 - (ref.rules.hit_base + ref.rules.hit_speed_bonus) * 0.5, 0.1, "metade passa pela aura")
	_done()
	_arena([&"explosiva"], 5.0)
	ref._apply_strike(0, 1, EncounterResolver.strike(HitZones.Zone.CHEST, false, 1.0, 0.0, ref.rules), 1.0)
	assert_true(f[2].rider < 100.0, "a explosão pega o vizinho")
	_done()


func test_broken_lance_grows_back() -> void:
	_arena([])
	f[0].aim_help = true
	bikes[0].lance_state.broken = true
	f[0].broken_for = ref.rules.lance_regen * 0.5
	ref._dt = 0.0
	ref._check_racks(0)
	assert_true(bikes[0].lance_state.broken, "na metade do tempo ainda falta")
	assert_almost_eq(ref.lance_regen_part(0), 0.5, 0.01, "é o que a barra mostra")
	assert_almost_eq(ref.lance_regen_left(0), ref.rules.lance_regen * 0.5, 0.05)
	f[0].broken_for = ref.rules.lance_regen
	ref._check_racks(0)
	assert_false(bikes[0].lance_state.broken)
	assert_almost_eq(ref.lance_regen_part(0), 1.0, 0.01)
	_done()


func test_player_lance_survives_the_first_chest_hit() -> void:
	_arena([])
	f[0].aim_help = true
	var broke: Array[bool] = []
	for i in 2:
		var hit := EncounterResolver.strike(HitZones.Zone.CHEST, false, 1.0, 0.0, ref.rules)
		ref._spare_lance(f[0], hit.attacker)
		broke.append(hit.attacker.lance_breaks)
	assert_eq(broke, [false, true] as Array[bool], "trinca, depois quebra")
	bikes[0].lance_state.rearm()
	assert_eq(bikes[0].lance_state.cracks, 0, "a nova vem inteira")
	var crit := EncounterResolver.strike(HitZones.Zone.HELMET, false, 1.0, 0.0, ref.rules)
	ref._spare_lance(f[0], crit.attacker)
	assert_true(crit.attacker.lance_breaks, "no capacete quebra na hora")
	var rival := EncounterResolver.strike(HitZones.Zone.CHEST, false, 1.0, 0.0, ref.rules)
	ref._spare_lance(f[1], rival.attacker)
	assert_true(rival.attacker.lance_breaks, "a do rival quebra no primeiro")
	assert_true(ref._lance_regen(f[1]) > ref._lance_regen(f[0]), "e demora mais")
	_done()


func test_spare_lance_rearms() -> void:
	_arena([&"descartavel"])
	bikes[0].lance_state.broken = true
	f[0].broken_for = ref.rules.lance_regen_spare
	ref._check_racks(0)
	assert_false(bikes[0].lance_state.broken)
	_done()


func test_rocket_perks() -> void:
	_arena([&"cacho", &"terra_arrasada"])
	ref._rocket_blast(0, ref.chest_of(1), 1)
	assert_true(ref.fires().flames.size() >= 8, "círculo de fogo (%d)" % ref.fires().flames.size())
	assert_eq(ref._pending_blasts.size(), 4, "quatro explosões em volta")
	for i in 90:
		ref._step_rockets(DT)
	assert_true(ref._pending_blasts.is_empty(), "todas estouraram")
	_done()
	for homing: bool in [false, true]:
		var perks: Array[StringName] = []
		if homing:
			perks.append(&"teleguiado")
		_arena(perks)
		var dir: Vector3 = (ref.chest_of(1) - ref.chest_of(0)).normalized().rotated(Vector3.UP, 0.3)
		ref.fire_rocket(0, ref.chest_of(0), dir)
		for i in 120:
			ref._step_rockets(DT)
		assert_eq(minf(f[1].rider, f[2].rider) < 60.0, homing, "17° fora: só o teleguiado acerta em cheio")
		_done()


func test_dragon_blood_heals_while_burning() -> void:
	_arena([&"dragao"])
	f[0].fire_owned = true
	f[0].rider = 50.0
	bikes[0].flame_wanted = true
	for i in 120:
		ref._step_fire(DT)
	assert_almost_eq(f[0].rider, 55.0, 0.2)
	_done()
