class_name EncounterResolver
extends RefCounted
## Resolve um encontro de justa no instante em que dois pilotos se cruzam de frente (ADR-17).
## Função pura: recebe o estado dos dois e devolve o que acontece com cada um.
##
## Regras (pedra, papel e tesoura):
## - ataque contra nada: acerta o piloto (dano cresce com a velocidade; crítico com linha perfeita);
## - ataque contra escudo: a lança ricocheteia e danifica a moto de quem atacou (APARADO);
## - escudo contra nada: nada acontece (quem freou só perdeu velocidade);
## - perto demais: colisão, as duas motos tomam dano; longe demais: sem golpe;
## - rival do lado direito: sem golpe (a lança fica na esquerda, ADR-20).

enum Stance { NONE, ATTACK, SHIELD }

enum Outcome { NONE, HIT, CRIT, PARRIED, TOO_FAR, WRONG_SIDE, COLLISION }

const LABELS := {
	Outcome.NONE: "",
	Outcome.HIT: "ACERTO",
	Outcome.CRIT: "CRÍTICO!",
	Outcome.PARRIED: "APARADO",
	Outcome.TOO_FAR: "LONGE DEMAIS",
	Outcome.WRONG_SIDE: "LADO ERRADO",
	Outcome.COLLISION: "COLISÃO",
}


## Estado de um piloto no contato.
class Rider:
	var speed_ratio: float  ## 0 a 1 da velocidade máxima
	var stance: int  ## Stance
	func _init(p_speed_ratio: float = 0.0, p_stance: int = Stance.NONE) -> void:
		speed_ratio = p_speed_ratio
		stance = p_stance


## O que acontece com um lado: o golpe que ele deu e o dano que levou.
class Effect:
	var outcome: int = Outcome.NONE  ## resultado do golpe DESTE piloto
	var rider_damage: float = 0.0  ## dano recebido no piloto
	var bike_damage: float = 0.0  ## dano recebido na moto


class Result:
	var a := Effect.new()
	var b := Effect.new()


## Postura a partir do que o piloto está fazendo (ADR-17: acelerar = ataque, frear = escudo).
static func stance_from(throttle: float, brake: float, rules: JoustRules) -> int:
	if brake >= rules.shield_brake:
		return Stance.SHIELD
	if throttle >= rules.attack_throttle:
		return Stance.ATTACK
	return Stance.NONE


## `lateral_left`: distância lateral do rival medida para a ESQUERDA de A (m).
## Num cruzamento de frente a geometria é simétrica: se B está à esquerda de A, A está à esquerda de B.
static func resolve(a: Rider, b: Rider, lateral_left: float, rules: JoustRules) -> Result:
	var result := Result.new()
	var distance := absf(lateral_left)
	if distance < rules.collision_distance:
		var closing := clampf((a.speed_ratio + b.speed_ratio) * 0.5, 0.0, 1.0)
		var damage := rules.collision_base + rules.collision_speed_bonus * closing
		for side: Effect in [result.a, result.b]:
			side.outcome = Outcome.COLLISION
			side.bike_damage = damage
		return result
	if lateral_left < 0.0:
		_mark_attack(a, result.a, Outcome.WRONG_SIDE)
		_mark_attack(b, result.b, Outcome.WRONG_SIDE)
		return result
	if distance > rules.max_reach:
		_mark_attack(a, result.a, Outcome.TOO_FAR)
		_mark_attack(b, result.b, Outcome.TOO_FAR)
		return result
	var aligned := absf(distance - rules.ideal_distance) <= rules.crit_tolerance
	_strike(a, b, result.a, result.b, aligned, rules)
	_strike(b, a, result.b, result.a, aligned, rules)
	return result


## Verdadeiro quando, nesta linha e velocidade, um ataque seria crítico (para o ✦ dourado, ADR-19).
static func would_crit(speed_ratio: float, lateral_left: float, rules: JoustRules) -> bool:
	return lateral_left > 0.0 and absf(lateral_left - rules.ideal_distance) <= rules.crit_tolerance \
			and speed_ratio >= rules.crit_min_speed_ratio


static func _strike(attacker: Rider, defender: Rider, attacker_side: Effect, defender_side: Effect,
		aligned: bool, rules: JoustRules) -> void:
	if attacker.stance != Stance.ATTACK:
		return
	if defender.stance == Stance.SHIELD:
		attacker_side.outcome = Outcome.PARRIED
		attacker_side.bike_damage += rules.ricochet_bike_damage
		return
	var damage := rules.hit_base + rules.hit_speed_bonus * clampf(attacker.speed_ratio, 0.0, 1.0)
	if aligned and attacker.speed_ratio >= rules.crit_min_speed_ratio:
		attacker_side.outcome = Outcome.CRIT
		damage *= rules.crit_multiplier
	else:
		attacker_side.outcome = Outcome.HIT
	defender_side.rider_damage += damage


static func _mark_attack(rider: Rider, side: Effect, outcome: int) -> void:
	if rider.stance == Stance.ATTACK:
		side.outcome = outcome
