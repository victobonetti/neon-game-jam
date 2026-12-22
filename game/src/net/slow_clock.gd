class_name SlowClock
extends RefCounted
## O relógio da luta com câmera lenta (ADR-81). Entra o tempo de verdade desde o "já!" e sai o tempo
## da luta. Servidor e clientes têm a mesma lista de usos, então dobram o tempo igual, sem combinar
## nada a cada quadro.

const SCALE := 0.15  ## velocidade do tempo no meio da câmera lenta
const RAMP_IN := 0.15  ## s para desacelerar
const HOLD := 2.3
const RAMP_OUT := 0.4
const TOTAL := RAMP_IN + HOLD + RAMP_OUT

var starts: Array[float] = []  ## instantes (tempo de verdade) em que alguém ligou


func reset() -> void:
	starts.clear()


## Só no futuro: mudar o passado faria a luta andar para trás.
func begin(at: float) -> void:
	starts.append(at)


func at(real: float) -> float:
	var out := real
	for s in starts:
		out -= _loss(real - s)
	return out


func rate(real: float) -> float:
	for s in starts:
		var u := real - s
		if u > 0.0 and u < TOTAL:
			return 1.0 - (1.0 - SCALE) * minf(1.0, minf(u / RAMP_IN, (TOTAL - u) / RAMP_OUT))
	return 1.0


func active(real: float) -> bool:
	return not starts.is_empty() and real >= starts.back() and real < starts.back() + TOTAL


## O contrário de `at`: quando, de verdade, a luta passou por `clock`. `near`: um tempo de verdade
## um pouco depois desse instante.
func real_of(clock: float, near: float) -> float:
	var straight := clock + near - at(near)
	if starts.is_empty() or straight >= starts.back() + TOTAL:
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
static func _loss(u: float) -> float:
	if u <= 0.0:
		return 0.0
	var a := minf(u, RAMP_IN)
	var b := clampf(u - RAMP_IN - HOLD, 0.0, RAMP_OUT)
	return (1.0 - SCALE) * (a * a / (2.0 * RAMP_IN) + clampf(u - RAMP_IN, 0.0, HOLD) + b - b * b / (2.0 * RAMP_OUT))
