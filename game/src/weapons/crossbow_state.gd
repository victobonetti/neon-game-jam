class_name CrossbowState
extends RefCounted
## A besta de neon (ADR-142): segura para carregar, solta para atirar, e um tempo para rearmar.

var charge := 0.0
var cooldown := 0.0


func refill() -> void:
	charge = 0.0
	cooldown = 0.0


## Um passo com o gatilho `held`. Devolve a carga (0 a 1) do virote que saiu agora, ou −1.
func step(dt: float, rules: JoustRules, held: bool) -> float:
	if cooldown > 0.0:
		cooldown = maxf(0.0, cooldown - dt)
		charge = 0.0
		return -1.0
	if held:
		charge = minf(1.0, charge + dt / rules.xb_charge)
		return -1.0
	if charge <= 0.0:
		return -1.0
	var out := charge
	charge = 0.0
	cooldown = rules.xb_reload
	return out


func progress(rules: JoustRules) -> float:
	return 1.0 - cooldown / rules.xb_reload


## Parte do dano cheio que um virote com esta carga leva.
static func power(rules: JoustRules, charge: float) -> float:
	return lerpf(rules.xb_min, 1.0, clampf(charge, 0.0, 1.0))
