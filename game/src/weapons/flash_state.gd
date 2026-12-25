class_name FlashState
extends RefCounted
## As granadas de luz no cinto (ADR-142): quantas restam e quanto falta para a próxima voltar.

const BETWEEN := 0.9  ## s entre dois arremessos

var ammo := 2
var back_in := 0.0  ## s até uma voltar; 0 = cinto cheio
var cooldown := 0.0
var out_in := -1.0  ## s até a que o braço já armou sair da mão; negativo = nenhuma


func refill(rules: JoustRules) -> void:
	ammo = rules.flash_ammo
	back_in = 0.0
	cooldown = 0.0
	out_in = -1.0


func throw(rules: JoustRules) -> bool:
	if ammo <= 0 or cooldown > 0.0:
		return false
	ammo -= 1
	cooldown = BETWEEN
	out_in = FlashAnim.TIME * FlashAnim.RELEASE
	if back_in <= 0.0:
		back_in = rules.flash_regen
	return true


## Ainda na mão, com o braço para trás?
func armed() -> bool:
	return out_in >= 0.0


## Verdadeiro no passo em que a armada sai da mão.
func leaves(dt: float) -> bool:
	if not armed():
		return false
	out_in -= dt
	return not armed()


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
