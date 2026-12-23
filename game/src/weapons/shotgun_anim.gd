class_name ShotgunAnim
extends RefCounted
## O malabarismo da recarga (ADR-91): a mão esquerda joga a escopeta para o alto, ela gira, a mesma
## mão a pega de ponta-cabeça pelos canos, eles se abrem, a direita enfia os dois cartuchos, um
## tranco fecha e meia-volta no ar devolve o punho à mão. Só posições, no espaço da moto.

const TOSS := 0.1  ## fração da recarga em que a mão solta
const CATCH := 0.36
const OPEN := 0.41
const PUSH := 0.63  ## os cartuchos começam a entrar
const SEATED := 0.71
const SHUT := 0.78
const BACK := 0.95  ## o punho bate na mão
const TURNS := 2.0  ## voltas inteiras no alto
const MASS := Vector3(0.0, 0.02, -0.21)  ## centro de massa: é em volta dele que ela gira
const BREECH_AT := Vector3(-0.17, 1.27, -0.44)  ## onde ficam as bocas de trás ao carregar
const BARRELS_DOWN := Vector3(-0.12, -0.74, -0.6)  ## para onde os canos apontam de ponta-cabeça


## A escopeta presa pelos canos, com `open` de abertura: quem fica parado é o cano.
static func caught(open: float) -> Transform3D:
	var b := Basis.looking_at(BARRELS_DOWN.normalized(), Vector3(0.0, 0.3, 1.0))
	var barrels := Transform3D(b, BREECH_AT - b * ShotgunModel.BREECH)
	return barrels * ShotgunModel.barrel_xf(open).affine_inverse()


static func _throw(a: Transform3D, b: Transform3D, u: float, turns: float, height: float) -> Transform3D:
	var q := Basis(a.basis.get_rotation_quaternion().slerp(b.basis.get_rotation_quaternion(), u))
	var basis := Basis(Vector3.RIGHT, TAU * turns * u) * q
	var center := (a * MASS).lerp(b * MASS, u) + Vector3.UP * 4.0 * height * u * (1.0 - u)
	return Transform3D(basis, center - basis * MASS)


static func _hop(p: float, from: float, to: float) -> float:
	return clampf((p - from) / (to - from), 0.0, 1.0)


## `p`: fração da recarga. `hip`: onde ela estaria sem a recarga. Devolve {gun, open, left,
## left_grip, xf, blend, grip, shells (só enquanto estão na mão)}.
static func at(p: float, hip: Transform3D) -> Dictionary:
	var RiderArms := load("res://src/characters/rider_arms_model.gd")
	var open := smoothstep(CATCH + 0.015, OPEN, p) * (1.0 - smoothstep(SHUT - 0.05, SHUT, p))
	# O embalo: a arma desce um palmo e sobe com força até a mão abrir.
	var wind := sin(clampf(p / TOSS, 0.0, 1.0) * PI * 1.35)
	var ready := hip * Transform3D(Basis(Vector3.RIGHT, -0.32 * wind), Vector3(0.0, -0.075 * wind, 0.02 * wind))
	var gun: Transform3D
	if p < TOSS:
		gun = ready
	elif p < CATCH:
		gun = _throw(ready, caught(0.0), _hop(p, TOSS, CATCH), TURNS, 0.34)
	elif p < SHUT:
		# A mão cede com o peso, dá o tranco que abre e o tranco que fecha.
		var give := sin(_hop(p, CATCH, OPEN + 0.02) * PI) * 0.045 + exp(-pow((p - SEATED) * 34.0, 2.0)) * 0.02
		gun = caught(open).translated(Vector3.DOWN * give)
	elif p < BACK:
		gun = _throw(caught(0.0), hip, _hop(p, SHUT, BACK), 0.0, 0.12)
	else:
		gun = hip.translated(Vector3.DOWN * 0.04 * sin(_hop(p, BACK, 1.0) * PI))
	# Mão esquerda: solta, acompanha por baixo com a palma aberta, fecha nos canos.
	var frame: Transform3D = RiderArms.gun_hand_frame()
	var held := caught(0.0)
	var along := held.basis * Vector3.BACK
	var hold: Transform3D = RiderArms.grip_frame(held * ShotgunModel.HOLD, along, Vector3(-1.0, 0.1, -0.45), 0.04)
	var left := gun * frame
	var left_grip := 1.0
	if p >= TOSS and p < CATCH:
		var u := _hop(p, TOSS, CATCH)
		left = (ready * frame).interpolate_with(hold, smoothstep(0.35, 0.95, u))
		left.origin += Vector3(0.0, -0.05 * sin(u * PI), 0.0)
		left_grip = 1.0 - smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.9, 1.0, u))
	elif p >= CATCH and p < SHUT:
		left = hold
		left.origin += gun.origin - caught(open).origin
	elif p >= SHUT and p < BACK:
		var u := _hop(p, SHUT, BACK)
		left = hold.interpolate_with(hip * frame, smoothstep(0.1, 0.9, u))
		left_grip = 1.0 - smoothstep(0.0, 0.15, u) * (1.0 - smoothstep(0.88, 1.0, u))
	# Mão direita: sai do guidão, pega dois cartuchos no cinto e os enfia de uma vez.
	var seat := held * Transform3D(Basis.IDENTITY, ShotgunModel.BREECH)
	var above := seat * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.015, 0.13))
	var pouch := Transform3D(Basis.from_euler(Vector3(-0.9, 0.3, 0.0)), ReloadAnim.POUCH)
	var shells := pouch
	if p > 0.32:
		shells = ReloadAnim._arc(pouch, above, _hop(p, 0.32, PUSH - 0.02), Vector3(0.05, 0.05, 0.02))
	if p > PUSH:
		shells = above.interpolate_with(seat, smoothstep(PUSH, SEATED, p))
	var tip := shells.basis * Vector3.FORWARD
	var hand: Transform3D = RiderArms.grip_frame(shells * Vector3(0, 0, 0.004), -tip, Vector3(1.0, 0.45, 0.35), 0.024)
	if p > SEATED:
		hand.origin += Vector3(0.12, 0.05, 0.08) * smoothstep(SEATED, 0.86, p)
	var out := {"gun": gun, "open": open, "left": left, "left_grip": left_grip, "xf": hand,
			"blend": smoothstep(0.08, 0.28, p) * (1.0 - smoothstep(0.76, 0.95, p)),
			"grip": 0.8 * smoothstep(0.26, 0.32, p) * (1.0 - smoothstep(SEATED, SEATED + 0.04, p))}
	if p >= 0.3 and p < SEATED + 0.01:
		out.shells = shells
	return out
