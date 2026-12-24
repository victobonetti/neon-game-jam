class_name TruckMotion
extends RefCounted
## O peso do Blindado (ADR-116): suspensão mole, casco que rola e mergulha, rodas da frente em contraesterço.
## Só desenho, como o `BikeMotion`. Espaço do caminhão: −Z à frente, +X à direita.

const STEER_MAX := 0.62

var roll := 0.0  ## rad, + = casco caindo para a esquerda
var pitch := 0.0  ## rad, + = nariz para cima
var heave := 0.0  ## m
var steer := 0.0  ## rad das rodas da frente, + = esquerda
var tip := 0.0  ## −1 a 1: saindo do chão de um lado (sinal de `roll`)
var spin_front := 0.0  ## rad/s
var spin_rear := 0.0
var _v_roll := 0.0
var _v_pitch := 0.0
var _v_heave := 0.0
var _v_tip := 0.0
var _last := Vector3.ZERO
var _pull := Vector3.ZERO
var _way := 0.0
var _fresh := true


## `velocity`: m/s no espaço do caminhão. `throttle` só faz a roda de trás patinar.
func step(dt: float, velocity: Vector3, slip: float, throttle: float, radius: float) -> void:
	if dt <= 0.0:
		return
	dt = minf(dt, 0.05)
	if _fresh:
		_fresh = false
		_last = velocity
	# A força que o casco sente é a mudança da velocidade; ao girar, ela troca de lado.
	var raw := ((velocity - _last) / dt).limit_length(60.0)
	_last = velocity
	_pull = _pull.lerp(raw, 1.0 - exp(-9.0 * dt))
	var speed := velocity.length()
	_way += speed * dt
	var rough := clampf(speed / 40.0, 0.0, 1.0)
	var bump := (sin(_way * 0.55) + 0.7 * sin(_way * 1.3 + 1.0)) * 0.012 * rough
	var sway := sin(_way * 0.21) * 0.012 * rough
	# Virando para a direita o casco cai para a esquerda; atravessado, ele joga o peso para fora.
	var want_roll := clampf(_pull.x * 0.0052 + slip * 0.07 * rough, -0.17, 0.17) + sway
	var want_pitch := clampf(-_pull.z * 0.0032, -0.075, 0.065) + bump * 0.5
	for _k in 2:
		var h := dt * 0.5
		_v_roll += ((want_roll - roll) * 74.0 - _v_roll * 5.2) * h
		roll = clampf(roll + _v_roll * h, -0.24, 0.24)
		_v_pitch += ((want_pitch - pitch) * 90.0 - _v_pitch * 6.0) * h
		pitch = clampf(pitch + _v_pitch * h, -0.12, 0.12)
		_v_heave += ((bump - heave) * 130.0 - _v_heave * 7.5) * h
		heave = clampf(heave + _v_heave * h, -0.14, 0.12)
		_v_tip += (-tip * 26.0 - _v_tip * 4.5) * h
		tip = clampf(tip + _v_tip * h, -1.0, 1.0)
	# As rodas da frente apontam para onde ele de fato vai.
	var aim := clampf(atan2(-velocity.x, maxf(-velocity.z, 2.0)), -STEER_MAX, STEER_MAX) if speed > 2.0 else 0.0
	steer = lerpf(steer, aim, 1.0 - exp(-10.0 * dt))
	spin_front = -velocity.z / radius
	var burn := smoothstep(0.35, 1.2, absf(slip)) * throttle
	spin_rear = lerpf(spin_front, 75.0, burn)


## Pancada de lado (`side` −1 esquerda, +1 direita): o casco cai para o muro e volta.
func thump(side: float, power: float) -> void:
	_v_roll -= side * 1.9 * power
	_v_heave += 0.9 * power
	_v_tip -= side * 3.4 * power


## O casco em relação às rodas.
func body() -> Transform3D:
	var hinge := Vector3(0.0, 0.75, 0.0)
	return LimbIk.about(hinge, Basis(Vector3.BACK, roll) * Basis(Vector3.RIGHT, pitch)) * Transform3D(Basis.IDENTITY, Vector3(0, heave, 0))


## Caminhão inteiro sobre as rodas de um lado só.
func lean(half: float) -> Transform3D:
	if absf(tip) < 0.02:
		return Transform3D.IDENTITY
	return LimbIk.about(Vector3(-signf(tip) * half, 0.0, 0.0), Basis(Vector3.BACK, tip * 0.16))
