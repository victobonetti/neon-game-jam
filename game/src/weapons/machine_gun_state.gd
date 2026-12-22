class_name MachineGunState
extends RefCounted
## Metralhadora (ADR-72): arma PESADA. Segurando o clique ela dispara sem parar, na cadência
## `mg_rate`, até esvaziar o pente enorme (`mg_ammo`); aí recarrega por `mg_reload` s (demora),
## se houver um pente de reserva. Os pentes vêm das caixas da pista, como os foguetes (ADR-73).
## Puro, como GunState: a moto lê e mexe aqui; as balas vivem no árbitro.

var ammo := 45
var reserve := 0  ## pentes cheios guardados
var cooldown := 0.0  ## s até a próxima bala
var reload_left := 0.0  ## s de recarga; > 0 = recarregando
var heat := 0.0  ## 0 a 1: cano esquentando com a rajada (brilho e erro maior)


func _init(rules: JoustRules = null) -> void:
	if rules != null:
		refill(rules)


## Começo de luta: pente cheio e a reserva inicial.
func refill(rules: JoustRules) -> void:
	ammo = rules.mg_ammo
	reserve = rules.mg_reserve_start
	reload_left = 0.0


## Quantas balas saem neste passo com o gatilho apertado (pode ser mais de uma com dt grande).
func pull(dt: float, rules: JoustRules, trigger: bool) -> int:
	cooldown -= dt
	if reload_left > 0.0 or not trigger:
		cooldown = maxf(cooldown, 0.0)
		return 0
	var shots := 0
	while cooldown <= 0.0 and ammo > 0:
		cooldown += 1.0 / rules.mg_rate
		ammo -= 1
		shots += 1
	if ammo <= 0:
		cooldown = 0.0
		_start_reload(rules)
	return shots


## Pente vazio e reserva na mão: começa a trocar.
func _start_reload(rules: JoustRules) -> void:
	if ammo <= 0 and reserve > 0 and reload_left <= 0.0:
		reload_left = rules.mg_reload


## Pegou uma caixa: `mg_crate_mags` pentes. Falso se já não cabe nenhum.
func add_mags(rules: JoustRules) -> bool:
	if reserve >= rules.mg_reserve_max:
		return false
	reserve = mini(rules.mg_reserve_max, reserve + rules.mg_crate_mags)
	_start_reload(rules)
	return true


## Sem bala nenhuma: nem no pente, nem na reserva.
func is_dry() -> bool:
	return ammo <= 0 and reserve <= 0


func step(dt: float, rules: JoustRules, firing: bool) -> void:
	heat = clampf(heat + (dt * 0.6 if firing else -dt * 0.8), 0.0, 1.0)
	if reload_left > 0.0:
		reload_left -= dt
		if reload_left <= 0.0:
			reload_left = 0.0
			reserve -= 1
			ammo = rules.mg_ammo


func reload_progress(rules: JoustRules) -> float:
	return 1.0 if reload_left <= 0.0 else 1.0 - reload_left / rules.mg_reload
