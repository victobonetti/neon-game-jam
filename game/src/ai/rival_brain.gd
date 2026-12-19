class_name RivalBrain
extends RefCounted
## Bot simples de justa (M2; regras da IA completas ficam para o ADR-25).
## Controlador intercambiável (ADR-12): lê o estado e devolve um BikeIntent, como o jogador.
##
## Ciclo: vem de frente → alinha para passar com o jogador à SUA esquerda, perto da linha
## ideal → ao entrar na distância de decisão escolhe ataque, escudo ou nada e mantém
## (telegrafando de forma honesta, ADR-17) → cruza → depois de um tempo faz meia-volta.

var me: BikeSim
var target: BikeSim
var rules: JoustRules
var rng := RandomNumberGenerator.new()

## Chances de cada postura no encontro (ataque, escudo, nada).
var attack_weight := 0.55
var shield_weight := 0.3
var none_weight := 0.15
var cruise_ratio := 0.8  ## fração da velocidade máxima na aproximação
var line_error := 0.5  ## m de erro na linha escolhida (habilidade)

var stance: int = EncounterResolver.Stance.NONE
var decided := false

var _line_offset := 0.0
var _turn_cooldown := 0.0
var _intent := BikeIntent.new()


func _init(p_me: BikeSim, p_target: BikeSim, p_rules: JoustRules, seed_value: int = 7) -> void:
	me = p_me
	target = p_target
	rules = p_rules
	rng.seed = seed_value
	_pick_line()


## Distância ao alvo medida ao longo do anel, positiva se ele está à frente no meu sentido.
static func along_distance(from: BikeSim, to: BikeSim) -> float:
	var length := from.track.length()
	var d := wrapf(to.s - from.s, -length * 0.5, length * 0.5)
	return d * from.direction


func head_on() -> bool:
	return me.direction != target.direction


func think(dt: float) -> BikeIntent:
	_turn_cooldown = maxf(0.0, _turn_cooldown - dt)
	_intent.throttle = 0.0
	_intent.brake = 0.0
	_intent.steer = 0.0
	if me.is_u_turning():
		return _intent
	var ahead := along_distance(me, target)
	if not head_on() or ahead < -2.0:
		# Mesmo sentido, ou já cruzou: segue um pouco e dá meia-volta para o próximo encontro.
		_reset_encounter()
		if _turn_cooldown <= 0.0 and me.speed > 8.0 and (not head_on() or ahead < -25.0):
			_intent.brake = 1.0
			_intent.steer = 1.0 if rng.randf() < 0.5 else -1.0
			_turn_cooldown = 3.0
			return _intent
		_cruise(target.x)
		return _intent
	# De frente: alinha para o alvo passar à minha esquerda (esquerda = −x no meu sentido).
	var desired_x := target.x + me.direction * (rules.ideal_distance + _line_offset)
	_cruise(desired_x)
	if rules.in_decision(ahead, me.speed + target.speed):
		if not decided:
			stance = _choose_stance()
			decided = true
		match stance:
			EncounterResolver.Stance.ATTACK:
				_intent.throttle = 1.0
			EncounterResolver.Stance.SHIELD:
				_intent.throttle = 0.0
				_intent.brake = 0.6  # abaixo de 0,8: escudo sem disparar a meia-volta
			_:
				_intent.throttle = 0.0
	return _intent


func _cruise(desired_x: float) -> void:
	var limit := me.track.half_width - 2.0
	var goal := clampf(desired_x, -limit, limit)
	var error_right := (goal - me.x) * me.direction
	_intent.steer = clampf(error_right * 0.3 - me.heading * 2.5, -1.0, 1.0)
	_intent.throttle = 1.0 if me.speed < me.stats.max_speed * cruise_ratio else 0.3


func _choose_stance() -> int:
	var total := attack_weight + shield_weight + none_weight
	var roll := rng.randf() * total
	if roll < attack_weight:
		return EncounterResolver.Stance.ATTACK
	if roll < attack_weight + shield_weight:
		return EncounterResolver.Stance.SHIELD
	return EncounterResolver.Stance.NONE


func _reset_encounter() -> void:
	if decided:
		decided = false
		stance = EncounterResolver.Stance.NONE
		_pick_line()


func _pick_line() -> void:
	_line_offset = rng.randf_range(-line_error, line_error)
