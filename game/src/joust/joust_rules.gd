class_name JoustRules
extends Resource
## Números do combate (ADR-17 §4: calibrados no protótipo sem mudar as regras).

@export_group("Alcance da lança (lado esquerdo)")
@export var collision_distance: float = 1.14  ## m: mais perto que isso é colisão (legado)
@export var max_reach: float = 3.45  ## m: mais longe que isso não há golpe (legado)
@export var ideal_distance: float = 2.3  ## m: linha perfeita para o crítico
@export var crit_tolerance: float = 0.4  ## m em volta da linha perfeita

@export_group("Decisão")
## A janela é por tempo até o contato: a 200 km/h cada um, 40 m duram só 0,4 s (playtest M2).
@export var decision_time: float = 1.2  ## s até o contato: a postura vale e aparece (lança baixada / aura)
@export var decision_distance: float = 15.0  ## m: mínimo, para encontros lentos
@export var warning_time: float = 3.0  ## s até o contato: a HUD da aproximação aparece
@export var attack_throttle: float = 0.5  ## acelerador mínimo para contar como ataque
@export var shield_brake: float = 0.5  ## freio mínimo para contar como escudo

@export_group("Dano")
@export var hit_base: float = 18.0  ## no piloto
@export var hit_speed_bonus: float = 22.0  ## a mais com o atacante na velocidade máxima
@export var crit_multiplier: float = 2.0
@export var crit_min_speed_ratio: float = 0.75  ## fração da velocidade máxima
@export var ricochet_bike_damage: float = 30.0  ## na moto de quem atacou um escudo
@export var collision_base: float = 12.0  ## na moto, para os dois
@export var collision_speed_bonus: float = 20.0
@export var wall_damage_per_second: float = 4.0  ## raspando no muro em velocidade


## Tempo até o contato a partir da distância e da velocidade de aproximação.
static func time_to_contact(distance: float, closing_speed: float) -> float:
	return distance / maxf(closing_speed, 0.1)


func in_decision(distance: float, closing_speed: float) -> bool:
	return distance <= decision_distance or time_to_contact(distance, closing_speed) <= decision_time


func in_warning(distance: float, closing_speed: float) -> bool:
	return in_decision(distance, closing_speed) or time_to_contact(distance, closing_speed) <= warning_time
