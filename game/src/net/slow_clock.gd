class_name SlowClock
extends RefCounted
## O relógio da luta com câmera lenta (ADR-81). Entra o tempo de verdade desde o "já!" e sai o tempo
## da luta. Servidor e clientes têm a mesma lista de usos, então dobram o tempo igual, sem combinar
## nada a cada quadro.

const SCALE := 0.15  ## velocidade do tempo no meio da câmera lenta
const RAMP_IN := 0.15  ## s para desacelerar
const HOLD := 2.3  ## s no fundo, sem melhoria
const RAMP_OUT := 0.4
const RAMPS := RAMP_IN + RAMP_OUT

var starts: Array[float] = []  ## instantes (tempo de verdade) em que alguém ligou
var holds: Array[float] = []  ## quanto cada um dura no fundo (AMPULHETA, ADR-97)


func reset() -> void:
	starts.clear()
	holds.clear()


## Só no futuro: mudar o passado faria a luta andar para trás.
func begin(at: float, hold: float = HOLD) -> void:
	starts.append(at)
	holds.append(hold)


## Quando o último uso acaba.
func last_end() -> float:
	return starts.back() + holds.back() + RAMPS if not starts.is_empty() else 0.0


func at(real: float) -> float:
	var out := real
	for i in starts.size():
		out -= _loss(real - starts[i], holds[i])
	return out


func rate(real: float) -> float:
	for i in starts.size():
		var u := real - starts[i]
		var total := holds[i] + RAMPS
		if u > 0.0 and u < total:
			return 1.0 - (1.0 - SCALE) * minf(1.0, minf(u / RAMP_IN, (total - u) / RAMP_OUT))
	return 1.0


func active(real: float) -> bool:
	return not starts.is_empty() and real >= starts.back() and real < last_end()


## O contrário de `at`: quando, de verdade, a luta passou por `clock`. `near`: um tempo de verdade
## um pouco depois desse instante.
func real_of(clock: float, near: float) -> float:
	var straight := clock + near - at(near)
	if starts.is_empty() or straight >= last_end():
		return straight
	var low := near - 2.0
	var high := near
	for k in 14:
		var mid := (low + high) * 0.5
		if at(mid) < clock:
			low = mid
		else:
			high = mid
	return high


## Quanto tempo de luta já foi perdido `u` s depois de ligar.
static func _loss(u: float, hold: float) -> float:
	if u <= 0.0:
		return 0.0
	var a := minf(u, RAMP_IN)
	var b := clampf(u - RAMP_IN - hold, 0.0, RAMP_OUT)
	return (1.0 - SCALE) * (a * a / (2.0 * RAMP_IN) + clampf(u - RAMP_IN, 0.0, hold) + b - b * b / (2.0 * RAMP_OUT))
