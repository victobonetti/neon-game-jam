class_name MetroTrain
extends RefCounted
## O horário do trem da LINHA ZERO (ADR-164). Conta pura sobre o relógio da luta: servidor e clientes fazem a
## mesma a partir da mesma semente, e por isso o trem não viaja pela rede.
## A cada passagem ele sorteia uma das duas linhas (`MetroField.LINES`) e o sentido, e fura o corredor em dois pontos.

const FIRST := 12.0  ## s até o primeiro: os rounds daqui são curtos
const EVERY := 25.0
const JITTER := 4.0  ## s a mais, no máximo
const WARN := 4.0  ## s de aviso antes de o bico sair da parede
const SPEED := 46.0  ## m/s
const LENGTH := 48.0
const HALF := 3.1  ## m: meia largura; o túnel tem 4 de cada lado
const REACH := 0.55  ## m a mais: a moto não é um ponto
const PORTAL := 19.0  ## m da boca do túnel até o portão por onde ele entra e sai: a pista e mais 7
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


func _draw_of(k: int) -> int:
	return int(_dice(k, 2) * 3.999)


## Qual das linhas ele usa.
func line(k: int) -> int:
	return _draw_of(k) / 2


## [ponto de onde sai, direção, distância até o portão do outro lado].
func run(k: int) -> Array:
	var ends: Array = MetroField.LINES[line(k)]
	var flip := _draw_of(k) % 2
	return course(ends[flip], ends[1 - flip])


static func course(mouth_in: int, mouth_out: int) -> Array:
	var a: Vector2 = MetroField.NODES[mouth_in][0]
	var b: Vector2 = MetroField.NODES[mouth_out][0]
	var w := (b - a).normalized()
	a -= w * PORTAL
	return [Vector3(a.x, 0.0, a.y), Vector3(w.x, 0.0, w.y), a.distance_to(b) + PORTAL]


func way(k: int) -> Vector3:
	return run(k)[1]


## O ponto da linha a `along` m do portão de entrada.
func at(k: int, along: float) -> Vector3:
	var r := run(k)
	return (r[0] as Vector3) + (r[1] as Vector3) * along


## m de `p` ao longo da linha, desde o portão de entrada.
func along(p: Vector3, k: int) -> float:
	var r := run(k)
	return (p - (r[0] as Vector3)).dot(r[1])


func crossing(k: int) -> float:
	return (float(run(k)[2]) + LENGTH) / SPEED


## A passagem que está avisando ou acontecendo em `t`; −1 = linha livre.
func pass_at(t: float) -> int:
	var k := maxi(0, floori((t - FIRST - JITTER + WARN) / EVERY))
	for i in [k, k + 1]:
		var hour := leaves_at(i)
		if t >= hour - WARN and t < hour + crossing(i):
			return i
	return -1


## 0–1 do aviso; 1 com o trem andando; −1 = linha livre.
func alarm(t: float) -> float:
	var k := pass_at(t)
	return -1.0 if k < 0 else clampf((t - leaves_at(k) + WARN) / WARN, 0.0, 1.0)


func moving(t: float) -> bool:
	return alarm(t) >= 1.0


## Onde está o bico, em m desde o portão (antes de sair, fica nele).
func nose(k: int, t: float) -> float:
	return maxf(0.0, t - leaves_at(k)) * SPEED


## O trem está em cima de `p`?
func hits(p: Vector3, t: float) -> bool:
	if not moving(t):
		return false
	var k := pass_at(t)
	var front := nose(k, t)
	var here := along(p, k)
	return in_line(p, k, REACH) and here <= front + 0.8 and here >= maxf(0.0, front - LENGTH)


## No caminho da passagem `k`, com `room` m de folga.
func in_line(p: Vector3, k: int, room: float) -> bool:
	var r := run(k)
	var w: Vector3 = r[1]
	var off := p - (r[0] as Vector3)
	return absf(off.x * -w.z + off.z * w.x) < HALF + room


## s até o bico chegar em `p` (negativo: já passou por ali).
func eta(p: Vector3, k: int, t: float) -> float:
	return leaves_at(k) - t + along(p, k) / SPEED


## O trem passa por `p` entre agora e daqui a `ahead` s?
func threatens(p: Vector3, t: float, ahead: float, room: float = 1.5) -> bool:
	var k := pass_at(t)
	if k < 0 or not in_line(p, k, room):
		return false
	var left := eta(p, k, t)
	return left < ahead and left > -LENGTH / SPEED - 0.1
