class_name FlashState
extends RefCounted
## As granadas de luz no cinto (ADR-142): quantas restam e quanto falta para a próxima voltar.

const BETWEEN := 0.45  ## s entre dois arremessos

var ammo := 2
var back_in := 0.0  ## s até uma voltar; 0 = cinto cheio
var cooldown := 0.0


func refill(rules: JoustRules) -> void:
	ammo = rules.flash_ammo
	back_in = 0.0
	cooldown = 0.0


func throw(rules: JoustRules) -> bool:
	if ammo <= 0 or cooldown > 0.0:
		return false
	ammo -= 1
	cooldown = BETWEEN
	if back_in <= 0.0:
		back_in = rules.flash_regen
	return true


func step(dt: float, rules: JoustRules) -> void:
	cooldown = maxf(0.0, cooldown - dt)
	if ammo >= rules.flash_ammo:
		back_in = 0.0
		return
	back_in -= dt
	if back_in <= 0.0:
		ammo += 1
		back_in = rules.flash_regen if ammo < rules.flash_ammo else 0.0


func progress(rules: JoustRules) -> float:
	return 1.0 if back_in <= 0.0 else 1.0 - back_in / rules.flash_regen
