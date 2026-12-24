extends "res://tests/test_case.gd"
## ADR-135: 2 s sem atirar completam o pente; atirar cancela.

const DT := 1.0 / 120.0


func _wait(state: Object, rules: JoustRules, seconds: float, in_hand: bool = true) -> void:
	for i in roundi(seconds / DT):
		if state is ShotgunState:
			state.step(DT, rules, in_hand)
		else:
			state.step(DT, rules)


func _pistol(rules: JoustRules) -> GunState:
	var gun := GunState.new(rules)
	gun.owned = true
	gun.drawn = true
	gun.tops_up = true
	return gun


func test_pistol_tops_up_when_idle() -> void:
	var rules := JoustRules.new()
	var gun := _pistol(rules)
	_wait(gun, rules, 5.0)
	assert_eq(gun.reload_left, 0.0, "pente cheio não recarrega")
	gun.fire(rules)
	_wait(gun, rules, GunState.IDLE_RELOAD - 0.1)
	assert_eq(gun.reload_left, 0.0, "ainda não")
	_wait(gun, rules, 0.2)
	assert_true(gun.reload_left > 0.0, "começou sozinha")
	_wait(gun, rules, rules.gun_reload)
	assert_eq(gun.ammo, rules.gun_ammo)


func test_trigger_cancels_but_empty_mag_still_waits() -> void:
	var rules := JoustRules.new()
	var gun := _pistol(rules)
	gun.fire(rules)
	_wait(gun, rules, GunState.IDLE_RELOAD + 0.3)
	assert_true(gun.reload_left > 0.0 and gun.fire(rules), "atira no meio da recarga")
	assert_eq([gun.ammo, gun.reload_left], [rules.gun_ammo - 2, 0.0], "com o que restava")
	while gun.ammo > 0:
		_wait(gun, rules, rules.gun_cooldown + 0.02)
		gun.fire(rules)
	_wait(gun, rules, rules.gun_reload * 0.5)
	assert_false(gun.fire(rules), "vazia, espera")


func test_shotgun_tops_up_only_in_hand() -> void:
	var rules := JoustRules.new()
	var sg := ShotgunState.new()
	sg.refill(rules)
	sg.tops_up = true
	sg.fire(rules)
	_wait(sg, rules, 5.0, false)
	assert_eq([sg.ammo, sg.reload_left], [1, 0.0], "no coldre, nada")
	_wait(sg, rules, GunState.IDLE_RELOAD + 0.8)
	assert_true(sg.reload_left > 0.0)
	assert_false(sg.air_shot(rules), "sem tiro de graça no ar")
	assert_true(sg.fire(rules), "o segundo cano sai na hora")
	assert_true(sg.ammo == 0 and sg.reload_left == rules.sg_reload and sg.air_ready, "e aí vem a recarga inteira")


## Os rivais usam o mesmo estado, mas o jeito deles não muda.
func test_rivals_do_not_top_up() -> void:
	var rules := JoustRules.new()
	var gun := _pistol(rules)
	gun.tops_up = false
	gun.fire(rules)
	_wait(gun, rules, 6.0)
	assert_eq(gun.ammo, rules.gun_ammo - 1)
