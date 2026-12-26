class_name MetroTrain
extends RefCounted
## O horário do trem da LINHA ZERO (ADR-164). Conta pura sobre o relógio da luta: servidor e clientes fazem a
## mesma a partir da mesma semente, e por isso o trem não viaja pela rede.
## A cada passagem ele sorteia um dos dois túneis e o sentido, e fura o corredor em dois pontos.

const FIRST := 12.0  ## s até o primeiro: os rounds daqui são curtos
const EVERY := 25.0
const JITTER := 4.0  ## s a mais, no máximo
const WARN := 4.0  ## s de aviso antes de o bico sair da parede
const SPEED := 46.0  ## m/s
const LENGTH := 48.0
const HALF := 3.1  ## m: meia largura; o túnel tem 4 de cada lado
const REACH := 0.55  ## m a mais: a moto não é um ponto
const PORTAL := 62.0  ## m do centro: por onde ele entra e sai
const BOSS_BITE := 0.25  ## parte da vida que um chefe perde

var seed_value: int


static func make(p_seed: int) -> MetroTrain:
	var out := MetroTrain.new()
	out.seed_value = p_seed
	return out


func _dice(k: int, salt: int) -> float:
	var h := (seed_value * 7919 + k * 104729 + salt * 1299709) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1103515245 + 12345) & 0x7fffffff
	h = ((h ^ (h >> 11)) * 1103515245 + 12345) & 0x7fffffff
	return float(h ^ (h >> 15)) / float(0x7fffffff)


## Hora em que o bico da passagem `k` sai da parede.
func leaves_at(k: int) -> float:
	return FIRST + EVERY * k + JITTER * _dice(k, 1)


## Sentido da passagem: a boca por onde ele entra é a oposta.
func way(k: int) -> Vector3:
	return MetroField.way(int(_dice(k, 2) * 3.999))


static func crossing() -> float:
	return (PORTAL * 2.0 + LENGTH) / SPEED


## A passagem que está avisando ou acontecendo em `t`; −1 = linha livre.
func pass_at(t: float) -> int:
	var k := maxi(0, floori((t - FIRST - JITTER + WARN) / EVERY))
	for i in [k, k + 1]:
		var at := leaves_at(i)
		if t >= at - WARN and t < at + crossing():
			return i
	return -1


## 0–1 do aviso; 1 com o trem andando; −1 = linha livre.
func alarm(t: float) -> float:
	var k := pass_at(t)
	return -1.0 if k < 0 else clampf((t - leaves_at(k) + WARN) / WARN, 0.0, 1.0)


func moving(t: float) -> bool:
	return alarm(t) >= 1.0


## Onde está o bico, em m ao longo de `way` a partir do centro (antes de sair, fica na parede).
func nose(k: int, t: float) -> float:
	return -PORTAL + maxf(0.0, t - leaves_at(k)) * SPEED


## O trem está em cima de `p`?
func hits(p: Vector3, t: float) -> bool:
	if not moving(t):
		return false
	var k := pass_at(t)
	var front := nose(k, t)
	var along := p.dot(way(k))
	return in_line(p, k, REACH) and along <= front + 0.8 and along >= maxf(-PORTAL, front - LENGTH)


## No caminho da passagem `k`, com `room` m de folga.
func in_line(p: Vector3, k: int, room: float) -> bool:
	var w := way(k)
	return absf(p.x * -w.z + p.z * w.x) < HALF + room


## s até o bico chegar em `p` (negativo: já passou por ali).
func eta(p: Vector3, k: int, t: float) -> float:
	return leaves_at(k) - t + (p.dot(way(k)) + PORTAL) / SPEED


## O trem passa por `p` entre agora e daqui a `ahead` s?
func threatens(p: Vector3, t: float, ahead: float, room: float = 1.5) -> bool:
	var k := pass_at(t)
	if k < 0 or not in_line(p, k, room):
		return false
	var left := eta(p, k, t)
	return left < ahead and left > -LENGTH / SPEED - 0.1
