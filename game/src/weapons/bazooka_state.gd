class_name BazookaState
extends RefCounted
## Munição da bazuca (ADR-55): um foguete no tubo, e mais só achando caixas na pista. Recarregar
## demora `bazooka_reload` s e só anda com a bazuca na mão.

var loaded := true
var reserve := 0
var reload_left := 0.0  ## s até o foguete novo entrar; 0 = parado


## Começo de luta: um foguete no tubo e a reserva inicial.
func refill(rules: JoustRules) -> void:
	loaded = true
	reserve = rules.bazooka_reserve_start
	reload_left = 0.0


func can_fire() -> bool:
	return loaded


func fire() -> bool:
	if not loaded:
		return false
	loaded = false
	reload_left = 0.0
	return true


## Avança a recarga. Só com a bazuca na mão e com foguete de reserva.
func step(dt: float, rules: JoustRules, in_hand: bool) -> void:
	if loaded or reserve <= 0 or not in_hand:
		if not in_hand:
			reload_left = 0.0  # guardou a bazuca no meio: recomeça
		return
	if reload_left <= 0.0:
		reload_left = rules.bazooka_reload
	reload_left -= dt
	if reload_left <= 0.0:
		reload_left = 0.0
		reserve -= 1
		loaded = true


## 0 a 1 da recarga (para a animação e a barra).
func reload_progress(rules: JoustRules) -> float:
	if reload_left <= 0.0:
		return 0.0
	return 1.0 - reload_left / rules.bazooka_reload


## Pegou uma caixa: um foguete de reserva. Falso se já está cheio.
func add_rocket(rules: JoustRules) -> bool:
	if reserve >= rules.bazooka_reserve_max:
		return false
	reserve = mini(rules.bazooka_reserve_max, reserve + rules.bazooka_crate_rockets)
	return true
