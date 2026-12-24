extends "res://tests/test_case.gd"
## ADR-72: metralhadora (rajada contínua, pente grande, recarga demorada) e as cápsulas no chão.

const CasingFx := preload("res://src/weapons/casing_fx.gd")


func test_holding_the_trigger_empties_the_mag_then_reloads_slowly() -> void:
	var rules := JoustRules.new()
	var mg := MachineGunState.new(rules)
	var shots := 0
	var t := 0.0
	while mg.reload_left <= 0.0 and t < 10.0:
		shots += mg.pull(1.0 / 120.0, rules, true)
		mg.step(1.0 / 120.0, rules, true)
		t += 1.0 / 120.0
	assert_eq(shots, rules.mg_ammo, "pente inteiro numa rajada")
	assert_almost_eq(t, rules.mg_ammo / rules.mg_rate, 0.1, "na cadência")
	assert_true(mg.heat > 0.5, "o cano esquentou")
	assert_true(rules.mg_reload > rules.gun_reload * 1.5, "recarga bem mais demorada que a da pistola")
	assert_eq(mg.pull(0.5, rules, true), 0, "recarregando, nada sai")
	for i in int((rules.mg_reload + 0.1) * 120.0):
		mg.step(1.0 / 120.0, rules, false)
	assert_eq(mg.ammo, rules.mg_ammo, "pente cheio de novo")
	assert_eq(mg.pull(1.0 / 120.0, rules, false), 0, "sem gatilho, sem tiro")


## ADR-73: os pentes vêm das caixas, como os foguetes da bazuca. Cada caixa enche um pente.
func test_needs_ammo_from_crates() -> void:
	var rules := JoustRules.new()
	var mg := MachineGunState.new(rules)
	assert_eq(mg.reserve, rules.mg_reserve_start)
	mg.reserve = 0
	mg.ammo = 1
	mg.pull(1.0, rules, true)
	mg.step(10.0, rules, false)
	assert_eq(mg.ammo, 0, "sem reserva não recarrega")
	assert_true(mg.is_dry())
	assert_true(mg.add_mags(rules), "pegou uma caixa")
	assert_true(mg.reload_left > 0.0, "e já começa a trocar o pente")
	mg.step(rules.mg_reload + 0.1, rules, false)
	assert_eq(mg.ammo, rules.mg_ammo, "um pente inteiro")
	assert_eq(mg.reserve, 0, "gastou a reserva")
	for k in rules.mg_reserve_max:
		mg.add_mags(rules)
	assert_false(mg.add_mags(rules), "reserva cheia: a caixa fica na pista")


func test_burst_damage_beats_the_pistol() -> void:
	var rules := JoustRules.new()
	# Contando a recarga (ADR-119): vale o espaço da arma pesada, sem atropelar as outras.
	var mg_per_second := rules.mg_ammo * rules.mg_damage / (rules.mg_ammo / rules.mg_rate + rules.mg_reload)
	var gun_per_second := rules.gun_ammo / (rules.gun_ammo * rules.gun_cooldown + rules.gun_reload)
	assert_true(mg_per_second > gun_per_second * 1.2, "mais dano por segundo (%.1f × %.1f)" % [mg_per_second, gun_per_second])
	assert_true(mg_per_second < gun_per_second * 1.6, "mas não de longe")
	assert_true(rules.mg_damage < 1.0, "mas cada bala dói menos")


func test_casings_fall_and_stay_on_the_ground() -> void:
	var fx: Node3D = CasingFx.new()
	fx._ready()
	for k in 30:
		fx.call("eject", Vector3(0, 1.1, 0), Vector3(3.0, 2.5, -30.0), Vector3.ZERO, Vector3.UP)
	assert_eq(int(fx.call("count")), 30)
	for i in 240:
		fx._process(1.0 / 60.0)
	var pos: PackedVector3Array = fx.get("_pos")
	var flying: PackedByteArray = fx.get("_flying")
	var resting := 0
	for i in 30:
		if absf(pos[i].y - 0.012) < 0.02 and flying[i] == 0:
			resting += 1
	assert_eq(resting, 30, "todas deitadas no chão")
	var far := pos[0]
	assert_true(far.z < -2.0 and far.z > -40.0, "andaram um pouco com a moto e pararam (z=%.1f)" % far.z)
	for i in CasingFx.MAX_CASINGS:
		fx.call("eject", Vector3.UP, Vector3.ZERO, Vector3.ZERO, Vector3.UP)
	assert_eq(int(fx.call("count")), CasingFx.MAX_CASINGS, "limite: as mais antigas dão lugar")
	fx.free()
