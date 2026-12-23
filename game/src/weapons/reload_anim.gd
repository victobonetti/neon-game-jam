class_name ReloadAnim
extends RefCounted
## Recargas com as duas mãos (ADR-86): a esquerda vira a arma, a direita larga o guidão, busca o
## pente (ou o tambor) no cinto, encaixa, puxa o ferrolho e volta. Só posições: os tempos da regra
## e os momentos dos sons continuam os de sempre.
##
## `p` é a fração da recarga (0 a 1). As duas funções devolvem {pose (Transform3D somada à arma),
## xf (punho direito, espaço da moto), blend, grip, mag (Transform3D do pente na mão, espaço da
## moto, ou ausente), slide (0 a 1: ferrolho puxado)}.

const GunModel := preload("res://src/weapons/gun_model.gd")
const MgModel := preload("res://src/weapons/machine_gun_model.gd")
const POUCH := Vector3(0.17, 0.96, 0.02)  ## bolsa de pentes no cinto, à direita

## Pistola: [fração, deslocamento, giro]. Sobe para a frente do rosto e deita para a esquerda: a
## base do cabo vira para a direita, de onde vem o pente.
const PISTOL_KEYS := [
	[0.0, Vector3.ZERO, Vector3.ZERO],
	[0.09, Vector3(0.05, 0.13, 0.08), Vector3(0.5, 0.1, 0.35)],
	[0.15, Vector3(0.05, 0.155, 0.08), Vector3(0.68, 0.05, 0.3)],  # sacode: o pente cai
	[0.28, Vector3(0.06, 0.12, 0.13), Vector3(0.32, 0.25, 0.62)],
	[0.49, Vector3(0.065, 0.115, 0.13), Vector3(0.36, 0.28, 0.66)],
	[0.53, Vector3(0.05, 0.145, 0.13), Vector3(0.46, 0.24, 0.6)],  # a palma empurra o pente
	[0.62, Vector3(0.07, 0.09, 0.1), Vector3(0.1, 0.3, -0.1)],
	[0.75, Vector3(0.07, 0.09, 0.13), Vector3(0.17, 0.32, -0.16)],  # puxa o ferrolho
	[0.79, Vector3(0.06, 0.08, 0.05), Vector3(-0.08, 0.24, -0.06)],  # solta: a arma dá um pulo
	[0.92, Vector3(0.01, 0.01, 0.01), Vector3(0.04, 0.02, 0.0)],
	[1.0, Vector3.ZERO, Vector3.ZERO],
]


static func _keyed(keys: Array, p: float) -> Transform3D:
	for i in range(1, keys.size()):
		var a: Array = keys[i - 1]
		var b: Array = keys[i]
		if p <= float(b[0]):
			var t := smoothstep(0.0, 1.0, (p - float(a[0])) / (float(b[0]) - float(a[0])))
			return Transform3D(Basis.from_euler((a[2] as Vector3).lerp(b[2], t)), (a[1] as Vector3).lerp(b[1], t))
	return Transform3D.IDENTITY


static func pistol_pose(p: float) -> Transform3D:
	return _keyed(PISTOL_KEYS, p)


## Mão direita segurando um pente por baixo; `mag` é o eixo do pente (Y sobe por ele).
static func _mag_hold(mag: Transform3D, radius: float) -> Transform3D:
	var x := mag.basis.x.normalized()
	var y := mag.basis.y.normalized()
	var z := mag.basis.z.normalized()
	# Polegar para cima, palma para a esquerda, os dedos dão a volta pela frente; só a base fica na mão.
	return _wrist(mag.origin - y * 0.03, -y, x - z * 0.45, radius)


static func _wrist(c: Vector3, across: Vector3, back: Vector3, r: float) -> Transform3D:
	var RiderArms := load("res://src/characters/rider_arms_model.gd")
	return RiderArms.grip_frame(c, across, back, r)


static func _arc(a: Transform3D, b: Transform3D, t: float, lift: Vector3) -> Transform3D:
	var k := smoothstep(0.0, 1.0, t)
	var out := a.interpolate_with(b, k)
	out.origin += lift * sin(k * PI)
	return out


## `gun`: a pistola agora, no espaço da moto (já com `pistol_pose`).
static func pistol_hand(p: float, gun: Transform3D) -> Dictionary:
	var tilt := Basis(Vector3.RIGHT, GunModel.GRIP_TILT)
	var well := gun.orthonormalized() * Transform3D(tilt, GunModel.GRIP_CENTER + tilt * Vector3(0, -0.075, 0.0))
	var below := well * Transform3D(Basis.IDENTITY, Vector3(0.015, -0.12, 0.02))
	var pouch := Transform3D(Basis.from_euler(Vector3(0.5, 0.5, -0.4)), POUCH)
	var mag := pouch
	if p >= 0.26:
		mag = _arc(pouch, below, (p - 0.26) / 0.2, Vector3(0.05, 0.03, 0.0))
	if p >= 0.46:
		mag = below.interpolate_with(well, smoothstep(0.46, 0.525, p))
	var hand := _mag_hold(mag, 0.022)
	var slide := smoothstep(0.68, 0.755, p) * (1.0 - smoothstep(0.775, 0.79, p))
	if p > 0.55:
		# Por cima do ferrolho: a mão fecha nas ranhuras de trás e puxa.
		var rack := gun.orthonormalized() * _wrist(Vector3(0.0, 0.05, 0.0 + 0.035 * slide), Vector3(-0.35, 0.0, -1.0), Vector3(0.75, 0.75, 0.0), 0.024)
		var away := rack
		away.origin += Vector3(0.07, 0.03, 0.09)
		hand = _arc(hand, rack, (p - 0.55) / 0.11, Vector3(0.05, 0.03, 0.03))
		if p > 0.775:
			hand = rack.interpolate_with(away, smoothstep(0.775, 0.84, p))
	var out := {
		"xf": hand,
		"blend": smoothstep(0.03, 0.18, p) * (1.0 - smoothstep(0.83, 0.98, p)),
		"grip": (smoothstep(0.2, 0.26, p) * (1.0 - smoothstep(0.525, 0.56, p)) + smoothstep(0.64, 0.68, p) * (1.0 - smoothstep(0.775, 0.8, p))) * 0.85,
		"slide": slide,
	}
	if p >= 0.24 and p < 0.52:
		out.mag = mag
	return out


## Quanto o tambor da metralhadora desceu (0 no lugar, 1 fora). Cai, some, e sobe na mão direita.
static func drum_drop(p: float) -> float:
	return smoothstep(0.06, 0.24, p) * (1.0 - smoothstep(0.4, 0.6, p))


static func mg_pose(p: float) -> Transform3D:
	var tilt := smoothstep(0.0, 0.14, p) * (1.0 - smoothstep(0.86, 1.0, p))
	var slap := exp(-pow((p - 0.605) * 30.0, 2.0))
	var bolt := smoothstep(0.74, 0.83, p) * (1.0 - smoothstep(0.875, 0.89, p))
	var up := smoothstep(0.62, 0.72, p)
	return Transform3D(Basis(Vector3.UP, 0.3 * tilt) * Basis(Vector3.FORWARD, lerpf(-0.6, -0.1, up) * tilt) * Basis(Vector3.RIGHT, 0.22 * tilt + 0.06 * bolt - 0.05 * slap),
			Vector3(0.03 * tilt, 0.11 * tilt + 0.02 * slap, 0.05 * tilt + 0.025 * bolt))


static func mg_hand(p: float, mg: Transform3D) -> Dictionary:
	var gun := mg.orthonormalized()
	var drop := drum_drop(p)
	var hold := gun * _wrist(MgModel.DRUM + MgModel.DRUM_PATH * drop + Vector3(0.012, -0.055, 0.0), Vector3(0.0, 0.0, 1.0), Vector3(-0.3, -1.0, 0.0), 0.03)
	var bolt := smoothstep(0.75, 0.83, p) * (1.0 - smoothstep(0.875, 0.89, p))
	var lever := gun * _wrist(MgModel.BOLT_KNOB + Vector3(0, 0, 0.05 * bolt), Vector3(0.0, 1.0, -0.2), Vector3(0.75, 0.0, 0.65), 0.014)
	var hand := hold
	if p > 0.62:
		hand = _arc(hold, lever, (p - 0.62) / 0.12, Vector3(0.09, 0.02, 0.0))
	if p > 0.875:
		hand.origin += Vector3(0.08, 0.02, 0.08) * smoothstep(0.875, 0.95, p)
	return {
		"xf": hand,
		"blend": smoothstep(0.12, 0.34, p) * (1.0 - smoothstep(0.88, 0.99, p)),
		"grip": 0.45 * smoothstep(0.32, 0.4, p) * (1.0 - smoothstep(0.62, 0.66, p)) + 0.85 * smoothstep(0.7, 0.75, p) * (1.0 - smoothstep(0.87, 0.89, p)),
		"slide": bolt,
	}
