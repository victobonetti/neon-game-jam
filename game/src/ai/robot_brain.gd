class_name RobotBrain
extends RivalBrain
## O jeito de lutar do Antípoda (ADR-131, ADR-182). Ele não para de encarar: vem com tudo até o alcance do machado
## e bate `BLOWS` séries, andando junto com você para qualquer lado. Depois recua uns metros, de frente, para tomar
## fôlego (é de lá que arremessa e puxa, ADR-169), e volta.

const STRIKE_SIDE := 2.6  ## m de lado na passada: dentro do machado, sem bater moto com moto
const STAY := 3.4  ## m de você em que ele se mantém, batendo
const REACH := 60.0  ## m: mais longe que isso, ele só vem
const BLOWS := 2  ## séries por perseguição; furioso, uma a mais
const CHASE_TIME := 7.0  ## s sem conseguir bater: desiste
const BREATH := 3.6  ## s recuado, entre uma investida e outra
const BREATH_BACK := 24.0  ## m de você, recuado

var furious := false
var blows := 0  ## nesta perseguição
var keep := 0.0  ## m: distância que ele guarda enquanto arremessa
var _chasing := 0.0
var _spent_for := 0.0


## Já bateu o que podia por trás: hora de virar.
func spent() -> bool:
	return blows >= BLOWS + int(furious) or _chasing > CHASE_TIME


## Encontro novo: começa de novo.
func fresh() -> void:
	blows = 0
	_chasing = 0.0
	_spent_for = 0.0


func _plan(dt: float) -> BikeIntent:
	jump_chance = 0.0  # pesado demais para saltar
	if hold or boosting or target == null or me.is_off_track() or target.is_off_track():
		return super(dt)
	_intent.throttle = 1.0
	_intent.brake = 0.0
	_intent.steer = 0.0
	lance_down = false
	shield_up = false
	var gap := me.gap_to(target)
	var far := gap.length()
	if far > REACH:
		fresh()
		pilot.duel(self, dt)
		return _intent
	var n := gap / maxf(far, 0.01)
	if spent():
		_spent_for += dt
		pilot.shadow(me, target, -n * BREATH_BACK)
		if _spent_for > (2.0 if furious else BREATH):
			fresh()
		return _intent
	if far < 14.0:
		_chasing += dt
	pilot.shadow(me, target, -n * maxf(STAY, keep) + FloatPilot.right(n) * STRIKE_SIDE * 0.5)
	return _intent
