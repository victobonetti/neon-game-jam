class_name JoustRules
extends Resource
## Números do combate (ADR-17, ADR-27). Calibrados no protótipo sem mudar as regras.

@export_group("Linha de passagem")
@export var ideal_distance: float = 2.3  ## m entre os centros das motos: a ponta foi feita para essa linha
@export var collision_distance: float = 1.0  ## m: mais perto que isso as motos se chocam

@export_group("Lança (ADR-27)")
@export var lance_length: float = 4.55  ## m da mão à ponta
@export var lance_lower_time: float = 0.6  ## s para baixar de erguida a nivelada
@export var lance_raise_time: float = 0.35  ## s para erguer ao soltar
@export var lance_raised_angle: float = 20.0  ## graus acima da linha nivelada (passa por cima do rival, mesmo inclinando)
@export var lance_fatigue_start: float = 1.6  ## s nivelada até a ponta começar a pesar
@export var lance_fatigue_span: float = 2.5  ## s até a queda máxima
@export var lance_max_droop: float = 9.0  ## graus abaixo da linha com fadiga total (acerta a moto/roda)
@export var lance_wobble: float = 0.5  ## graus de tremor base (cresce com fadiga e velocidade)
@export var lance_assist: float = 4.0  ## graus que o braço corrige para os lados, mirando o peito
@export var scoring_length: float = 0.8  ## m finais da lança que contam como ponta; o resto é haste

@export_group("Decisão e leitura")
@export var decision_time: float = 1.2  ## s até o contato: o rival escolhe a postura
@export var decision_distance: float = 15.0  ## m: mínimo, para encontros lentos
@export var warning_time: float = 3.0  ## s até o contato: aproximação (chevron colorido)
@export var attack_throttle: float = 0.5  ## acelerador mínimo para baixar a lança
@export var shield_brake: float = 0.5  ## freio mínimo para acender a aura
@export var perfect_parry_window: float = 0.25  ## s: aura acesa há menos que isso = aparada perfeita
@export var slow_motion_lookahead: float = 0.6  ## s: brilho dourado se a ponta vai acertar o capacete

@export_group("Câmera lenta do jogador (ADR-29)")
@export var focus_time_scale: float = 0.3  ## velocidade do tempo com a câmera lenta ligada
@export var focus_drain_per_second: float = 0.3  ## energia gasta por segundo real (cheia ≈ 3,3 s)
@export var focus_min_to_start: float = 0.15  ## energia mínima para ligar
@export var focus_passive_gain: float = 0.01  ## energia por segundo de jogo, sem fazer nada
## Energia ganha por golpe dado (resultado do atacante) e por defesa (resultado do defensor).
@export var focus_gain_attack := {
	EncounterResolver.Outcome.CRIT: 0.45, EncounterResolver.Outcome.CHEST: 0.3, EncounterResolver.Outcome.ARM: 0.12,
	EncounterResolver.Outcome.BIKE: 0.15, EncounterResolver.Outcome.WHEEL: 0.15, EncounterResolver.Outcome.SHAFT: 0.03,
}
@export var focus_gain_defend := {
	EncounterResolver.Outcome.PARRIED: 0.2, EncounterResolver.Outcome.PERFECT_PARRY: 0.4,
}

@export_group("Dano")
@export var hit_base: float = 16.0  ## no piloto (peito)
@export var hit_speed_bonus: float = 20.0  ## a mais com o atacante na velocidade máxima
@export var crit_multiplier: float = 2.0  ## capacete
@export var arm_multiplier: float = 0.5  ## raspão no braço
@export var bike_hit_multiplier: float = 0.5  ## golpe na moto (lança cansada: segurar direto não compensa)
@export var wheel_multiplier: float = 0.35  ## golpe na roda (pouco dano, muita derrapagem)
@export var ricochet_bike_damage: float = 20.0  ## na moto de quem atacou um escudo
@export var perfect_parry_damage: float = 35.0  ## aparada perfeita
@export var collision_base: float = 10.0  ## na moto, para os dois
@export var collision_speed_bonus: float = 18.0
@export var wall_damage_per_second: float = 4.0  ## raspando no muro em velocidade

@export_group("Escudeiros (rearmar)")
@export var rack_count: int = 4
@export var rack_reach: float = 4.0  ## m ao longo do anel
@export var rack_lane: float = 3.5  ## m a partir do muro externo


## Tempo até o contato a partir da distância e da velocidade de aproximação.
static func time_to_contact(distance: float, closing_speed: float) -> float:
	return distance / maxf(closing_speed, 0.1)


func in_decision(distance: float, closing_speed: float) -> bool:
	return distance <= decision_distance or time_to_contact(distance, closing_speed) <= decision_time


func in_warning(distance: float, closing_speed: float) -> bool:
	return in_decision(distance, closing_speed) or time_to_contact(distance, closing_speed) <= warning_time
