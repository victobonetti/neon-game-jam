class_name BikeMotion
extends RefCounted
## O peso da moto (ADR-112): suspensão, guidão, empinada e tremor do motor. Só desenho: a simulação não lê
## nada daqui. A moto dos outros (`rival_model.gd`) e o painel da primeira pessoa usam a mesma conta.
## Espaço da moto: origem no chão, −Z à frente. Curso positivo = suspensão comprimida.

const AXLE := 0.72  ## m do meio a cada eixo
const FRONT_AXLE := Vector3(0, 0.32, -AXLE)
const FORK := Vector3(0, 0.9684, 0.2494)  ## do eixo da frente para a mesa: em volta daqui o guidão vira
const ARM_PIVOT := Vector3(0, 0.42, 0.22)  ## eixo da balança
const ARM_LENGTH := 0.5
const TRAVEL := Vector2(-0.06, 0.1)  ## m: estendida, no batente
const COUNTER := 0.42  ## rad de contraesterço no cavalo de pau
const STEER_MAX := 0.5

var front := 0.0
var rear := 0.0
var steer := 0.0  ## rad, + = esquerda
var lift := 0.0  ## rad: + empina, − levanta a traseira
var wear := 0.0  ## 0 a 1: moto batida balança o guidão
var pitch := 0.0
var _speed_f := 0.0
var _speed_r := 0.0
var _speed_l := 0.0
var _air := false
var _fall := 0.0
var _way := 0.0  ## m andados: as ondas do asfalto
var _t := 0.0
var _boost := false
var _pop := 0.0
var _ratio := 0.0


## `p`: speed (m/s), accel (m/s²), yaw_rate (rad/s, + = esquerda), lean (rad), slide (0 a 1), air (bool),
## fall (m/s: descida no ar), boost (bool).
func step(dt: float, p: Dictionary) -> void:
	if dt <= 0.0:
		return
	dt = minf(dt, 0.05)
	_t += dt
	var speed: float = p.get("speed", 0.0)
	var accel: float = p.get("accel", 0.0)
	var yaw: float = p.get("yaw_rate", 0.0)
	var slide: float = p.get("slide", 0.0)
	var air: bool = p.get("air", false)
	var boost: bool = p.get("boost", false)
	_ratio = clampf(speed / 50.0, 0.0, 1.0)
	_way += speed * dt
	if air:
		_fall = maxf(0.0, p.get("fall", 0.0))
	elif _air:
		# Pouso: as duas afundam, a de trás primeiro.
		_speed_f += clampf(0.5 + _fall * 0.1, 0.5, 1.7)
		_speed_r += clampf(0.8 + _fall * 0.12, 0.8, 2.2)
	_air = air
	if boost and not _boost:
		_pop = 1.0
	_boost = boost
	_pop = maxf(0.0, _pop - dt * 1.6)
	var press := absf(p.get("lean", 0.0) as float) * 0.03
	var want_f := -0.05 if air else clampf(-accel * 0.002, -0.035, 0.08) + press + _road(_way) * _ratio
	var want_r := -0.055 if air else clampf(accel * 0.0021, -0.045, 0.05) + press + _road(_way - AXLE * 2.0) * _ratio
	# Mola passando do ponto uma vez: é isso que se lê como peso.
	for _k in 2:
		var h := dt * 0.5
		_speed_f += ((want_f - front) * 330.0 - _speed_f * 12.0) * h
		_speed_r += ((want_r - rear) * 280.0 - _speed_r * 11.0) * h
		front = clampf(front + _speed_f * h, TRAVEL.x, TRAVEL.y)
		rear = clampf(rear + _speed_r * h, TRAVEL.x, TRAVEL.y)
		var raise := 0.0
		if not air:
			raise = 0.12 * smoothstep(11.0, 19.0, accel) * (1.0 - smoothstep(12.0, 34.0, speed)) + 0.2 * _pop + (0.035 if boost else 0.0)
			raise -= 0.05 * smoothstep(30.0, 45.0, -accel) * smoothstep(8.0, 20.0, speed)
			raise *= 1.0 - 0.8 * slide
		_speed_l += ((raise - lift) * 60.0 - _speed_l * 11.0) * h
		lift = clampf(lift + _speed_l * h, -0.09, 0.3)
	pitch = (rear - front) / (AXLE * 2.0)
	var turn := clampf(atan(AXLE * 2.0 * yaw / maxf(speed, 3.0)) + yaw * 0.05, -STEER_MAX, STEER_MAX)
	turn = lerpf(turn, -signf(yaw) * COUNTER * smoothstep(0.3, 1.5, absf(yaw)), smoothstep(0.2, 0.8, slide) * smoothstep(4.0, 9.0, speed))
	steer = lerpf(steer, turn, 1.0 - exp(-11.0 * dt)) + sin(_t * 41.0) * 0.012 * wear * _ratio


## Ondulação do asfalto sob uma roda.
static func _road(at: float) -> float:
	return (sin(at * 0.9) + sin(at * 2.3 + 1.0) * 0.6 + sin(at * 0.31) * 0.8) * 0.0045


## Como o quadro da moto (tudo menos as rodas) saiu do lugar.
func body(amount: float = 1.0) -> Transform3D:
	var hinge := Vector3(0, 0, AXLE if lift > 0.0 else -AXLE)
	var up := LimbIk.about(hinge, Basis(Vector3.RIGHT, lift * amount))
	var idle := (1.0 - _ratio) * 0.0012 + 0.0004
	var hum := Vector3(sin(_t * 88.0), sin(_t * 71.0 + 1.0), 0.0) * idle * amount
	return up * Transform3D(Basis(Vector3.RIGHT, pitch * amount), Vector3(0, -(front + rear) * 0.5 * amount, 0) + hum)


## O conjunto da frente (mesa, guidão, garfo) virado.
func bars(limit: float = STEER_MAX * 2.0) -> Transform3D:
	return LimbIk.about(FRONT_AXLE, Basis(FORK, clampf(steer, -limit, limit)))


## A parte do garfo que desliza com a roda.
func slider() -> Transform3D:
	return Transform3D(Basis.IDENTITY, FORK * (front / FORK.y))


## A balança com a roda de trás.
func arm() -> Transform3D:
	return LimbIk.about(ARM_PIVOT, Basis(Vector3.RIGHT, -rear / ARM_LENGTH))
