class_name GunState
extends RefCounted
## Pistola (ADR-46): pente, cadência e recarga. Puro, como LanceState: quem desenha e quem
## atira (bike.gd, rival_bike.gd) leem e mexem aqui; as balas vivem no árbitro.
## A pistola ocupa a mão da lança: com ela na mão, a lança fica no coldre e não golpeia.

var owned := false  ## tem a arma (campanha: ganha depois do primeiro chefe)
var drawn := false  ## está na mão
var ammo := 6
var cooldown := 0.0  ## s até poder atirar de novo
var reload_left := 0.0  ## s de recarga; > 0 = recarregando


func _init(rules: JoustRules = null) -> void:
	if rules != null:
		ammo = rules.gun_ammo


func can_fire() -> bool:
	return owned and drawn and ammo > 0 and cooldown <= 0.0 and reload_left <= 0.0


## Gasta uma bala. Devolve false se não deu para atirar.
func fire(rules: JoustRules) -> bool:
	if not can_fire():
		return false
	ammo -= 1
	cooldown = rules.gun_cooldown
	if ammo <= 0:
		reload_left = rules.gun_reload
	return true


func step(dt: float, rules: JoustRules, ammo_max: int = -1) -> void:
	cooldown = maxf(0.0, cooldown - dt)
	if reload_left > 0.0:
		reload_left -= dt
		if reload_left <= 0.0:
			reload_left = 0.0
			ammo = ammo_max if ammo_max > 0 else rules.gun_ammo


## 0 = começou a recarregar, 1 = pronta (para a interface).
func reload_progress(rules: JoustRules) -> float:
	return 1.0 if reload_left <= 0.0 else 1.0 - reload_left / rules.gun_reload
