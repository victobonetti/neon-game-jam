class_name ShotgunState
extends RefCounted
## Escopeta remendada (ADR-91): dois cartuchos, quase sem espera entre um e outro, e a recarga que
## começa sozinha quando esvazia. Puro, como `GunState`; os chumbos vivem no árbitro.

var tops_up := false  ## completa os cartuchos parada (ADR-135); ligado nas armas de quem joga
var idle := 0.0  ## s na mão desde o último tiro
var ammo := 2
var cooldown := 0.0
var reload_left := 0.0
var air_ready := false  ## DISPARO NO AR: ainda não disparou nesta recarga


func refill(rules: JoustRules) -> void:
	ammo = rules.sg_ammo
	cooldown = 0.0
	reload_left = 0.0
	idle = 0.0
	air_ready = false


func fire(rules: JoustRules) -> bool:
	if ammo <= 0 or cooldown > 0.0:
		return false
	ammo -= 1
	idle = 0.0
	reload_left = 0.0  # ainda havia cartucho: o tiro cancela a recarga
	cooldown = rules.sg_cooldown
	if ammo <= 0:
		reload_left = rules.sg_reload
		air_ready = true
	return true


## Avança o tempo. A recarga só anda com ela na mão: é uma acrobacia, não um bolso.
func step(dt: float, rules: JoustRules, in_hand: bool) -> void:
	cooldown = maxf(0.0, cooldown - dt)
	if reload_left <= 0.0:
		idle = idle + dt if in_hand and tops_up and ammo < rules.sg_ammo else 0.0
		if idle >= GunState.IDLE_RELOAD:
			idle = 0.0
			reload_left = rules.sg_reload
			air_ready = false  # DISPARO NO AR é de quem esvaziou
		return
	if not in_hand:
		reload_left = rules.sg_reload
		return
	reload_left -= dt
	if reload_left <= 0.0:
		reload_left = 0.0
		ammo = rules.sg_ammo


func reload_progress(rules: JoustRules) -> float:
	return 1.0 if reload_left <= 0.0 else 1.0 - reload_left / rules.sg_reload


## O tiro que sai sozinho no alto do arremesso (DISPARO NO AR): um por recarga.
func air_shot(rules: JoustRules, tolerance: float = 0.0) -> bool:
	if not air_ready or reload_left <= 0.0 or reload_progress(rules) < 0.24 - tolerance / rules.sg_reload:
		return false
	air_ready = false
	return true


## Direções dos chumbos: girassol dentro do cone de `spread` graus. Sem sorteio, então o servidor e
## os clientes veem os mesmos chumbos (e o jogador aprende o desenho).
static func pellets(dir: Vector3, count: int, spread: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var f := dir.normalized()
	var right := f.cross(Vector3.UP if absf(f.y) < 0.95 else Vector3.RIGHT).normalized()
	var up := right.cross(f)
	for k in count:
		var r := tan(deg_to_rad(spread)) * sqrt(float(k) / maxf(1.0, count - 1.0))
		var a := k * 2.39996
		out.append((f + right * cos(a) * r + up * sin(a) * r).normalized())
	return out


## Fração do dano de um chumbo depois de `distance` m.
static func falloff(rules: JoustRules, distance: float) -> float:
	return lerpf(1.0, rules.sg_far_keep, clampf((distance - rules.sg_near) / maxf(1.0, rules.sg_range - rules.sg_near), 0.0, 1.0))
