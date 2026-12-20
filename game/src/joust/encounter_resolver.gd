class_name EncounterResolver
extends RefCounted
## Efeito de cada golpe e de cada choque (ADR-17, ADR-27). Puro e testável.
## O ONDE vem da física (HitZones + LanceState); aqui se decide o QUE acontece.

enum Stance { NONE, ATTACK, SHIELD }

enum Outcome { NONE, CRIT, CHEST, ARM, BIKE, WHEEL, SHAFT, PARRIED, PERFECT_PARRY, COLLISION }


## Consequências para um dos lados.
class Effect:
	var outcome: int = Outcome.NONE  ## o que este lado CAUSOU (atacante) ou SOFREU (alvo)
	var rider_damage := 0.0
	var bike_damage := 0.0
	var stagger := 0.0  ## s com a direção sem resposta total
	var wobble := 0.0  ## rad de balanço da moto
	var push := 0.0  ## m/s de empurrão lateral, para longe do outro
	var knockback := 0.0  ## 0 a 1: piloto jogado para trás (animação)
	var lance_breaks := false
	var speed_keep := 1.0  ## fração da velocidade mantida


class Result:
	var attacker := Effect.new()
	var defender := Effect.new()


## Postura a partir dos comandos (ADR-17: acelerar = ataque, frear = escudo; o freio vence).
static func stance_from(throttle: float, brake: float, rules: JoustRules) -> int:
	if brake >= rules.shield_brake:
		return Stance.SHIELD
	if throttle >= rules.attack_throttle:
		return Stance.ATTACK
	return Stance.NONE


## Golpe da lança do atacante que tocou `zone` do alvo.
## `shaft`: tocou com o meio da lança, não com a ponta. `shield_time`: s com a aura acesa (0 = sem escudo).
static func strike(zone: int, shaft: bool, attacker_speed_ratio: float, shield_time: float, rules: JoustRules) -> Result:
	var r := Result.new()
	if zone == HitZones.Zone.NONE:
		return r
	if shield_time > 0.0:
		var perfect := shield_time <= rules.perfect_parry_window
		r.attacker.outcome = Outcome.PERFECT_PARRY if perfect else Outcome.PARRIED
		r.defender.outcome = r.attacker.outcome
		r.attacker.bike_damage = rules.perfect_parry_damage if perfect else rules.ricochet_bike_damage
		r.attacker.wobble = 0.35 if perfect else 0.15
		r.attacker.stagger = 0.7 if perfect else 0.25
		r.attacker.push = 3.0 if perfect else 1.2
		return r
	if shaft:
		r.attacker.outcome = Outcome.SHAFT
		r.defender.outcome = Outcome.SHAFT
		r.attacker.wobble = 0.12
		r.defender.wobble = 0.12
		r.defender.push = 1.5
		return r
	var power := rules.hit_base + rules.hit_speed_bonus * clampf(attacker_speed_ratio, 0.0, 1.0)
	match zone:
		HitZones.Zone.HELMET:
			r.attacker.outcome = Outcome.CRIT
			r.defender.rider_damage = power * rules.crit_multiplier
			r.defender.knockback = 1.0
			r.defender.wobble = 0.25
			r.defender.stagger = 1.2
			r.defender.speed_keep = 0.6
			r.attacker.lance_breaks = true
		HitZones.Zone.CHEST:
			r.attacker.outcome = Outcome.CHEST
			r.defender.rider_damage = power
			r.defender.knockback = 0.6
			r.defender.wobble = 0.22
			r.defender.stagger = 0.4
			r.defender.speed_keep = 0.85
			r.attacker.lance_breaks = true
		HitZones.Zone.ARM:
			r.attacker.outcome = Outcome.ARM
			r.defender.rider_damage = power * rules.arm_multiplier
			r.defender.knockback = 0.25
			r.defender.wobble = 0.1
		HitZones.Zone.BIKE:
			r.attacker.outcome = Outcome.BIKE
			r.defender.bike_damage = power * rules.bike_hit_multiplier
			r.defender.wobble = 0.25
			r.defender.push = 2.0
		HitZones.Zone.WHEEL:
			r.attacker.outcome = Outcome.WHEEL
			r.defender.bike_damage = power * rules.wheel_multiplier
			r.defender.wobble = 0.35
			r.defender.stagger = 0.8
			r.defender.push = 4.0
			r.defender.speed_keep = 0.8
	r.defender.outcome = r.attacker.outcome
	return r


## Bala que acertou `zone` (ADR-46). Desgasta sem derrubar: não joga o piloto para trás.
## `shield_time` > 0: aura acesa: a bala é desviada (aparada) ou devolvida (perfeita).
static func shot(zone: int, shield_time: float, rules: JoustRules, reflected: bool = false) -> Result:
	var r := Result.new()
	if zone == HitZones.Zone.NONE:
		return r
	if shield_time > 0.0:
		var perfect := shield_time <= rules.perfect_parry_window
		r.attacker.outcome = Outcome.PERFECT_PARRY if perfect else Outcome.PARRIED
		r.defender.outcome = r.attacker.outcome
		return r
	var k := rules.reflect_multiplier if reflected else 1.0
	match zone:
		HitZones.Zone.HELMET:
			r.attacker.outcome = Outcome.CRIT
			r.defender.rider_damage = rules.gun_damage_rider * rules.gun_helmet_multiplier * k
			r.defender.wobble = 0.12
		HitZones.Zone.CHEST:
			r.attacker.outcome = Outcome.CHEST
			r.defender.rider_damage = rules.gun_damage_rider * k
			r.defender.wobble = 0.06
		HitZones.Zone.ARM:
			r.attacker.outcome = Outcome.ARM
			r.defender.rider_damage = rules.gun_damage_rider * rules.gun_arm_multiplier * k
		HitZones.Zone.BIKE, HitZones.Zone.WHEEL:
			r.attacker.outcome = Outcome.BIKE
			r.defender.bike_damage = rules.gun_damage_bike * k
			r.defender.wobble = 0.08
	r.defender.outcome = r.attacker.outcome
	return r


## Choque entre as motos: dano nas duas, cada uma jogada para um lado, controle perdido.
static func collision(speed_ratio_a: float, speed_ratio_b: float, rules: JoustRules) -> Result:
	var r := Result.new()
	var closing := clampf((speed_ratio_a + speed_ratio_b) * 0.5, 0.0, 1.0)
	for e: Effect in [r.attacker, r.defender]:
		e.outcome = Outcome.COLLISION
		e.bike_damage = rules.collision_base + rules.collision_speed_bonus * closing
		e.push = rules.collision_push + rules.collision_push_speed * closing
		e.wobble = 0.3 + 0.2 * closing
		e.stagger = 0.6 + 0.5 * closing
		e.speed_keep = rules.collision_speed_keep
		e.knockback = 0.3 + 0.4 * closing
	return r


## Força com que um golpe arranca o piloto da moto (ADR-35): passa de `unseat_threshold`, cai.
## `rider_ratio`: vida que sobrou ao piloto (0 a 1), já com o dano deste golpe.
static func unseat_impact(knockback: float, attacker_speed_ratio: float, rider_ratio: float, rules: JoustRules) -> float:
	var speed := rules.unseat_speed_base + rules.unseat_speed_weight * clampf(attacker_speed_ratio, 0.0, 1.0)
	return knockback * speed + rules.unseat_damage_weight * (1.0 - clampf(rider_ratio, 0.0, 1.0))
