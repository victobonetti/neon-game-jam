class_name RobotBrain
extends RivalBrain
## O jeito de lutar do Antípoda (ADR-131). O dos rivais supõe uma moto leve: cruzou, dá meia-volta. Ele, com
## uma pesada, passava metade da luta manobrando no muro. Aqui:
## - de frente, vem com tudo, na distância em que o machado pega;
## - você foge: ele persegue, emparelha e bate por trás, `BLOWS` séries. Recua uns metros para tomar
##   fôlego (é de lá que arremessa e puxa, ADR-169), volta a bater e só depois vira;
## - você colado atrás: ele segura a moto para você entrar no machado, e só então vira.

const STRIKE_SIDE := 2.6  ## m de lado na passada: dentro do machado, sem bater moto com moto
const CHASE_FROM := 150.0  ## m: mais longe que isso, voltar pelo outro lado é mais rápido
const CHASE_EXTRA := 32.0  ## m/s a mais que você na perseguição
const STAY := 4.0  ## m atrás de você em que ele se mantém, batendo
const PASSED := 9.0  ## m depois de cruzar: já começa a volta
const BAIT := 16.0  ## m: com você colado atrás, freia em vez de virar
const BAIT_TIME := 1.2  ## s
const BLOWS := 2  ## séries por perseguição; furioso, uma a mais
const CHASE_TIME := 7.0  ## s sem conseguir bater: desiste
const BREATH := 2.4  ## s recuado, entre uma investida e outra
const BREATH_BACK := 24.0  ## m atrás de você, recuado

var furious := false
var blows := 0  ## nesta perseguição
var _bait := 0.0
var _chasing := 0.0
var _spent_for := 0.0
var _rounds := 0  ## vezes que já tomou fôlego nesta perseguição


## Já bateu o que podia por trás: hora de virar.
func spent() -> bool:
	return blows >= BLOWS + int(furious) or _chasing > CHASE_TIME


## Encontro novo: começa de novo.
func fresh() -> void:
	blows = 0
	_chasing = 0.0
	_spent_for = 0.0


func think(dt: float) -> BikeIntent:
	if hold or boosting or target == null or me.is_off_track() or _turn_sign != 0:
		return super(dt)
	_turn_cooldown = maxf(0.0, _turn_cooldown - dt)
	_intent.throttle = 0.0
	_intent.brake = 0.0
	_intent.steer = 0.0
	lance_down = false
	shield_up = false
	var ahead := along_distance(me, target)
	if head_on():
		_bait = 0.0
		_rounds = 0
		fresh()
		if ahead < -PASSED:
			_turn()
		else:
			_cruise(target.x + me.direction * (STRIKE_SIDE + _line_offset))
			_intent.throttle = 1.0
	elif ahead > 0.0 and ahead < CHASE_FROM:
		_bait = 0.0
		_chasing += dt
		if spent():
			_spent_for += dt
			if _spent_for > (1.4 if furious else BREATH):
				if _rounds >= (4 if furious else 2):
					_turn()
					return _intent
				_rounds += 1
				fresh()
		_chase(ahead)
	elif ahead <= 0.0 and ahead > -BAIT and _bait < BAIT_TIME:
		_bait += dt
		_cruise(target.x + me.direction * STRIKE_SIDE)
		_intent.throttle = 0.0
		_intent.brake = 1.0 if me.speed > maxf(8.0, target.speed - 12.0) else 0.0
	else:
		_turn()
	return _intent


func _chase(ahead: float) -> void:
	_cruise(target.x + me.direction * STRIKE_SIDE)
	var stay := BREATH_BACK if spent() else STAY  # sem fôlego, fica para trás
	var want := target.speed + clampf((ahead - stay) * 1.2, -8.0, CHASE_EXTRA)
	_intent.throttle = 1.0 if me.speed < want else 0.0
	_intent.brake = 0.6 if me.speed > want + 4.0 else 0.0


## Meia-volta para o lado com mais pista.
func _turn() -> void:
	if _turn_cooldown > 0.0 or me.speed < 6.0:
		_cruise(0.0)
		_intent.throttle = 1.0
		return
	_turn_sign = 1 if me.x * me.direction < 0.0 else -1
	_turn_from = me.direction
	_turn_cooldown = 2.0
	_bait = 0.0
	_rounds = 0
	fresh()
	_pick_line()
	_steer_around()
