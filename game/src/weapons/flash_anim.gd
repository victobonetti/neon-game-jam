class_name FlashAnim
extends RefCounted
## A mão da granada (ADR-151): palma para cima, ela descansa nos dedos; aperta e ela acende; joga por cima, num
## golpe de pulso, e a mão desce para buscar a próxima. A granada sai no fim do golpe (ADR-159).

const RiderArmsModel := preload("res://src/characters/rider_arms_model.gd")

const HOLD := Vector3(-0.105, 1.205, -0.375)  ## onde ela fica, no espaço da moto
const ELBOW := Vector3(-1.0, -0.42, 0.05)  ## o cotovelo aberto: o antebraço entra de lado e não tapa a mão
const DOWN := Vector3(-0.16, -0.36, 0.12)  ## a mão fora da tela, buscando a próxima
const TIME := 0.55  ## s do arremesso inteiro
const RELEASE := 0.2  ## parte dele em que ela sai da mão: 0,11 s depois do clique
## u → [posição, giro, dedos abertos]: arma o braço para trás, chicoteia, solta e a mão segue o arremesso.
const THROW := [
	[0.0, Vector3.ZERO, Vector3.ZERO, 0.0],
	[0.13, Vector3(-0.02, 0.085, 0.07), Vector3(0.6, 0.1, -0.22), -0.4],
	[RELEASE, Vector3(0.05, 0.13, -0.13), Vector3(-0.35, -0.05, 0.05), 0.7],
	[0.34, Vector3(0.11, 0.03, -0.24), Vector3(-1.0, -0.15, 0.25), 1.0],
	[0.52, Vector3(0.1, -0.07, -0.2), Vector3(-1.1, -0.15, 0.3), 0.85],
	[1.0, Vector3(-0.16, -0.36, 0.12), Vector3(-0.3, 0.0, 0.0), 0.3],
]

## O mesmo golpe visto de fora, somado à mão esticada: a mão sobe ao lado da cabeça e chicoteia por cima do ombro.
const OUTSIDE := [
	[0.0, Vector3.ZERO],
	[0.12, Vector3(-0.12, 0.3, 0.5)],
	[RELEASE, Vector3(-0.02, 0.34, -0.02)],
	[0.34, Vector3(0.1, -0.02, -0.18)],
	[0.52, Vector3(0.14, -0.26, -0.06)],
	[1.0, Vector3.ZERO],
]


## `u`: 0 a 1 do arremesso.
static func outside(u: float) -> Vector3:
	for k in OUTSIDE.size() - 1:
		if u <= OUTSIDE[k + 1][0]:
			return (OUTSIDE[k][1] as Vector3).lerp(OUTSIDE[k + 1][1], smoothstep(OUTSIDE[k][0], OUTSIDE[k + 1][0], u))
	return Vector3.ZERO


## A palma por baixo e por trás dela, os dedos subindo pelo lado de lá e o polegar pelo de cá.
static func hand_frame() -> Transform3D:
	return RiderArmsModel.grip_frame(Vector3.ZERO, Vector3(-0.1, 0.72, 0.42), Vector3(-0.35, -0.62, -0.75), FlashModel.RADIUS - 0.004)


## Um quadro. `toss`: 1 ao jogar, volta a 0; `low`: 0 a 1, a mão esperando embaixo; `press` e `surge`: do modelo.
## Devolve {"xf": o que somar à pose, "grip": dedos (0 aberta, 1 fechada)}.
static func pose(toss: float, low: float, press: float, surge: float, time: float) -> Dictionary:
	var at := DOWN * low
	var rot := Vector3(-0.3, 0.0, 0.0) * low
	var open := 0.3 * low
	if toss > 0.0:
		var u := 1.0 - toss
		for k in THROW.size() - 1:
			if u <= THROW[k + 1][0]:
				var w := smoothstep(THROW[k][0], THROW[k + 1][0], u)
				at = (THROW[k][1] as Vector3).lerp(THROW[k + 1][1], w)
				rot = (THROW[k][2] as Vector3).lerp(THROW[k + 1][2], w)
				open = lerpf(THROW[k][3], THROW[k + 1][3], w)
				break
	# Aperta: puxa para perto, treme com a força, e o tranco da luz joga a mão para cima.
	var strain := press * (1.0 - surge) * 0.0014
	at += Vector3(-0.004, 0.012, 0.03) * press + Vector3(sin(time * 71.0), sin(time * 89.0), 0.0) * strain
	at += Vector3(0.0, 0.016, 0.012) * surge
	rot += Vector3(0.16, -0.1, 0.1) * press + Vector3(0.14, 0.0, -0.06) * surge
	return {"xf": Transform3D(Basis.from_euler(rot), at), "grip": clampf(0.42 + 0.3 * press - 0.45 * open, 0.0, 1.0)}
