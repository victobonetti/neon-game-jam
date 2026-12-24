class_name BikeParts
extends RefCounted
## Peças de moto de verdade para as motos dos rivais (ADR-85), tiradas da arte original: rodas de três
## raios com disco perfurado e pinça, garfo com cartucho, balança com corrente e mola, motor aletado,
## carenagem lateral recortada. Coordenadas da moto: origem no chão, −Z à frente.

const WHEEL_R := 0.32


## Roda completa, com origem no próprio eixo para girar em volta de X. A pinça fica de fora (não gira).
static func wheel(parent: Node3D, at: Vector3, half_width: float, rim: Material, steel: Material, dark: Material, accent: Material, ink: Color) -> Node3D:
	var node := Node3D.new()
	node.position = at
	parent.add_child(node)
	var tyre := LowPoly.material(Color(0.05, 0.05, 0.06), 0.0, 0.0, LowPoly.Finish.TYRE)
	var w := half_width
	LowPoly.part(node, LowPoly.lathe(Vector3.ZERO, Vector3.RIGHT, PackedVector2Array([Vector2(-w * 0.72, 0.2), Vector2(-w * 0.95, 0.225), Vector2(-w, 0.255), Vector2(-w * 0.9, 0.283), Vector2(-w * 0.62, 0.306), Vector2(-w * 0.25, 0.319),
			Vector2(w * 0.25, 0.319), Vector2(w * 0.62, 0.306), Vector2(w * 0.9, 0.283), Vector2(w, 0.255), Vector2(w * 0.95, 0.225), Vector2(w * 0.72, 0.2)]), 30), tyre)
	# Aro com aba dos dois lados e o friso na cor da equipe.
	LowPoly.part(node, LowPoly.lathe(Vector3.ZERO, Vector3.RIGHT, PackedVector2Array([Vector2(-w * 0.8, 0.186), Vector2(-w * 0.84, 0.212), Vector2(-w * 0.7, 0.214), Vector2(w * 0.7, 0.214), Vector2(w * 0.84, 0.212), Vector2(w * 0.8, 0.186), Vector2(w * 0.4, 0.176), Vector2(-w * 0.4, 0.176), Vector2(-w * 0.8, 0.186)]), 30), rim)
	for side: float in [-1.0, 1.0]:
		LowPoly.part(node, LowPoly.lathe(Vector3(side * w * 0.8, 0, 0), Vector3(side, 0, 0), PackedVector2Array([Vector2(0, 0.207), Vector2(0.004, 0.206), Vector2(0.004, 0.198), Vector2(0, 0.197)]), 30), accent)
	# Três raios largos, vazados no meio.
	for k in 3:
		var b := Basis(Vector3.RIGHT, TAU * k / 3.0)
		for s: float in [-1.0, 1.0]:
			LowPoly.part(node, LowPoly.plate(PackedVector2Array([Vector2(s * 0.012, 0.03), Vector2(s * 0.034, 0.03), Vector2(s * 0.026, 0.1), Vector2(s * 0.05, 0.184), Vector2(s * 0.018, 0.184), Vector2(s * 0.008, 0.1)]), w * 0.95, 0.006,
					Transform3D(b * LowPoly.SIDE, Vector3.ZERO)), rim)
		LowPoly.part(node, LowPoly.box(b * Vector3(0, 0.1, 0), Vector3(w * 0.5, 0.16, 0.02), b), rim)
	LowPoly.part(node, LowPoly.lathe(Vector3(-w * 1.15, 0, 0), Vector3.RIGHT, PackedVector2Array([Vector2(0, 0), Vector2(0, 0.024), Vector2(w * 0.3, 0.026), Vector2(w * 0.34, 0.045), Vector2(w * 1.96, 0.045), Vector2(w * 2.0, 0.026), Vector2(w * 2.3, 0.024), Vector2(w * 2.3, 0)]), 16), dark)
	# Discos perfurados com aranha parafusada.
	for side: float in [-1.0, 1.0]:
		var x := side * (w * 0.98)
		LowPoly.part(node, LowPoly.lathe(Vector3(x, 0, 0), Vector3.RIGHT, PackedVector2Array([Vector2(-0.003, 0.094), Vector2(-0.003, 0.15), Vector2(0.003, 0.15), Vector2(0.003, 0.094), Vector2(-0.003, 0.094)]), 26), steel)
		LowPoly.part(node, LowPoly.lathe(Vector3(x, 0, 0), Vector3.RIGHT, PackedVector2Array([Vector2(-0.0045, 0.05), Vector2(-0.0045, 0.098), Vector2(0.0045, 0.098), Vector2(0.0045, 0.05), Vector2(-0.0045, 0.05)]), 16), dark)
		for k in 16:
			var a := TAU * k / 16.0
			var r := 0.137 if k % 2 == 0 else 0.112
			LowPoly.part(node, _disc(Vector3(x + side * 0.0034, sin(a) * r, cos(a) * r), side, 0.0062), dark)
		for k in 5:
			var a := TAU * k / 5.0
			LowPoly.part(node, LowPoly.bolt(Vector3(x + side * 0.004, sin(a) * 0.082, cos(a) * 0.082), Vector3(side, 0, 0), 0.008, 0.005), steel)
	LowPoly.part(node, LowPoly.box(Vector3(w * 0.5, -0.19, 0.03), Vector3(0.008, 0.018, 0.008)), dark)  # válvula
	LowPoly.fuse(node, [], ink)
	return node


## Tampinha chapada: os furos do disco.
static func _disc(at: Vector3, side: float, r: float) -> ArrayMesh:
	return LowPoly.lathe(at, Vector3(side, 0, 0), PackedVector2Array([Vector2(0, r), Vector2(0, 0)]), 6)


## Pinça de freio dourada abraçando o disco, com pistões e parafusos.
static func caliper(parent: Node3D, center: Vector3, side: float, angle: float, gold: Material, steel: Material, hose_to: Vector3, rubber: Material) -> void:
	var b := Basis(Vector3.RIGHT, angle)
	var at := center + b * Vector3(side * 0.014, 0.0, 0.13)
	LowPoly.part(parent, LowPoly.plate(PackedVector2Array([Vector2(-0.032, -0.055), Vector2(0.018, -0.05), Vector2(0.03, -0.02), Vector2(0.03, 0.02), Vector2(0.018, 0.05), Vector2(-0.032, 0.055), Vector2(-0.022, 0.0)]), 0.034, 0.008, Transform3D(b * LowPoly.SIDE, at)), gold)
	for y: float in [-0.024, 0.024]:
		LowPoly.part(parent, LowPoly.lathe(at + b * Vector3(side * 0.015, y, 0.002), Vector3(side, 0, 0), PackedVector2Array([Vector2(0, 0.017), Vector2(0.008, 0.017), Vector2(0.01, 0.013), Vector2(0.007, 0.01), Vector2(0.007, 0)]), 12), steel)
	for y: float in [-0.045, 0.045]:
		LowPoly.part(parent, LowPoly.bolt(at + b * Vector3(side * 0.016, y, -0.014), Vector3(side, 0, 0), 0.007, 0.006), steel)
	var out := at + b * Vector3(side * 0.012, 0.05, 0.02)
	LowPoly.part(parent, LowPoly.tube(PackedVector3Array([out, out.lerp(hose_to, 0.4) + Vector3(side * 0.03, 0, 0.03), hose_to]), PackedVector2Array([Vector2.ONE * 0.006, Vector2.ONE * 0.006, Vector2.ONE * 0.006]), 6), rubber)


## Garfo dianteiro: bengala cromada em cima, cartucho grosso embaixo, mesas e tampas.
static func fork(parent: Node3D, axle: Vector3, top: Vector3, chrome: Material, leg: Material, dark: Material, lower: Node3D = null) -> void:
	lower = lower if lower != null else parent  # o cartucho desliza com a roda (ADR-112)
	for side: float in [-1.0, 1.0]:
		var a := Vector3(side * 0.105, axle.y, axle.z)
		var b := Vector3(side * 0.12, top.y, top.z)
		var dir := (b - a).normalized()
		var n := a.distance_to(b)
		LowPoly.part(lower, LowPoly.lathe(a - dir * 0.03, dir, PackedVector2Array([Vector2(0, 0), Vector2(0, 0.024), Vector2(0.02, 0.033), Vector2(0.05, 0.034), Vector2(0.06, 0.029), Vector2(n * 0.5, 0.029), Vector2(n * 0.5 + 0.006, 0.034), Vector2(n * 0.5 + 0.03, 0.034), Vector2(n * 0.5 + 0.034, 0.025)]), 16), leg)
		LowPoly.part(parent, LowPoly.lathe(a + dir * n * 0.45, dir, PackedVector2Array([Vector2(0, 0.022), Vector2(n * 0.57, 0.022), Vector2(n * 0.575, 0.026), Vector2(n * 0.6, 0.026), Vector2(n * 0.605, 0.014), Vector2(n * 0.62, 0.012), Vector2(n * 0.62, 0)]), 16), chrome)
		LowPoly.part(lower, LowPoly.bolt(a + Vector3(side * 0.03, 0.0, 0), Vector3(side, 0, 0), 0.02, 0.014), chrome)
	for t: float in [0.74, 0.95]:
		var c := axle.lerp(top, t)
		LowPoly.part(parent, LowPoly.box(Vector3(0, c.y, c.z), Vector3(0.3, 0.03, 0.07)), dark)


## Para-lama em arco sobre a roda, de `from` a `to` (rad, 0 = para trás, π/2 = em cima).
static func fender(parent: Node3D, axle: Vector3, radius: float, half_width: float, from: float, to: float, paint: Material, trim: Material) -> void:
	var points := PackedVector3Array()
	var radii := PackedVector2Array()
	var steps := 8
	for i in steps + 1:
		var t := float(i) / steps
		var a := lerpf(from, to, t)
		points.append(axle + Vector3(0, sin(a), cos(a)) * radius)
		var taper := 1.0 - 0.45 * pow(absf(t * 2.0 - 1.0), 3.0)
		radii.append(Vector2(0.009, half_width * taper))
	LowPoly.painted(LowPoly.part(parent, LowPoly.tube(points, radii, 8, 3.4, Vector3.RIGHT), paint))
	for side: float in [-1.0, 1.0]:  # abas que descem pelos lados
		var skirt := PackedVector2Array()
		for i in 7:
			var a := lerpf(from + 0.25, to - 0.35, i / 6.0)
			skirt.append(Vector2(cos(a), sin(a)) * (radius + 0.004))
		for i in range(6, -1, -1):
			var a := lerpf(from + 0.45, to - 0.6, i / 6.0)
			skirt.append(Vector2(cos(a), sin(a)) * (radius - 0.075 + 0.03 * absf(i / 3.0 - 1.0)))
		LowPoly.part(parent, LowPoly.plate(skirt, 0.012, 0.004, Transform3D(LowPoly.SIDE, axle + Vector3(side * half_width * 0.96, 0, 0))), paint)
		LowPoly.part(parent, LowPoly.bolt(axle + Vector3(side * (half_width + 0.004), radius * 0.86, 0.0), Vector3(side, 0, 0), 0.008, 0.004), trim)


## Motor: cárter com tampas parafusadas, cilindro inclinado de aletas finas, cabeçote e coletores.
static func engine(parent: Node3D, steel: Material, dark: Material, gold: Material) -> void:
	LowPoly.part(parent, LowPoly.plate(PackedVector2Array([Vector2(-0.22, 0.3), Vector2(0.22, 0.3), Vector2(0.27, 0.38), Vector2(0.22, 0.5), Vector2(-0.12, 0.52), Vector2(-0.24, 0.42)]), 0.28, 0.02, Transform3D(LowPoly.SIDE, Vector3.ZERO)), dark)
	for side: float in [-1.0, 1.0]:
		for cover: Array in [[Vector2(0.42, 0.13), 0.082], [Vector2(0.38, -0.1), 0.062]]:
			var at := Vector3(side * 0.138, (cover[0] as Vector2).x, (cover[0] as Vector2).y)
			var r: float = cover[1]
			LowPoly.part(parent, LowPoly.lathe(at, Vector3(side, 0, 0), PackedVector2Array([Vector2(0, r * 1.08), Vector2(0.018, r * 1.08), Vector2(0.024, r), Vector2(0.034, r * 0.94), Vector2(0.036, r * 0.55), Vector2(0.044, r * 0.5), Vector2(0.044, 0)]), 20), steel)
			for k in 7:
				var a := TAU * k / 7.0
				LowPoly.part(parent, LowPoly.bolt(at + Vector3(side * 0.018, sin(a) * r * 1.03, cos(a) * r * 1.03), Vector3(side, 0, 0), 0.0075, 0.007), dark)
	var tilt := Basis(Vector3.RIGHT, 0.5)
	for k in 8:
		LowPoly.part(parent, LowPoly.box(Vector3(0, 0.52, -0.02) + tilt * Vector3(0, 0.022 * k, 0), Vector3(0.3 - 0.008 * absf(k - 3.5), 0.009, 0.2), tilt), steel)
	LowPoly.part(parent, LowPoly.box(Vector3(0, 0.6, -0.02) + tilt * Vector3(0, 0.0, 0), Vector3(0.24, 0.2, 0.16), tilt), dark)
	LowPoly.part(parent, LowPoly.box(Vector3(0, 0.52, -0.02) + tilt * Vector3(0, 0.2, 0), Vector3(0.28, 0.05, 0.21), tilt), gold)


## Balança e corrente com coroa (em `arm`, que se mexe), amortecedor com mola e pedaleiras.
static func rear(parent: Node3D, arm: Node3D, axle: Vector3, steel: Material, dark: Material, spring: Material, rubber: Material) -> void:
	for side: float in [-1.0, 1.0]:
		LowPoly.part(arm, LowPoly.plate(PackedVector2Array([Vector2(0.22, 0.36), Vector2(0.3, 0.33), Vector2(axle.z + 0.05, axle.y - 0.034), Vector2(axle.z + 0.075, axle.y), Vector2(axle.z + 0.05, axle.y + 0.036), Vector2(0.44, 0.44), Vector2(0.24, 0.48)]), 0.036, 0.008,
				Transform3D(LowPoly.SIDE, Vector3(side * 0.125, 0, 0))), steel)
		LowPoly.part(arm, LowPoly.plate(PackedVector2Array([Vector2(0.4, 0.375), Vector2(0.55, 0.352), Vector2(0.54, 0.378), Vector2(0.42, 0.415)]), 0.04, 0.003, Transform3D(LowPoly.SIDE, Vector3(side * 0.125, 0, 0))), dark)
		LowPoly.part(arm, LowPoly.bolt(axle + Vector3(side * 0.144, 0, 0), Vector3(side, 0, 0), 0.024, 0.014), dark)
		LowPoly.part(parent, LowPoly.lathe(Vector3(side * 0.15, 0.48, 0.17), Vector3(side, 0, 0), PackedVector2Array([Vector2(0, 0.013), Vector2(0.018, 0.013), Vector2(0.02, 0.018), Vector2(0.036, 0.018), Vector2(0.038, 0.015), Vector2(0.05, 0.015), Vector2(0.052, 0.018), Vector2(0.08, 0.018), Vector2(0.084, 0)]), 10), rubber)
	# Corrente do lado esquerdo: dois lances e a coroa.
	LowPoly.part(arm, LowPoly.lathe(axle + Vector3(-0.098, 0, 0), Vector3.LEFT, PackedVector2Array([Vector2(-0.004, 0.05), Vector2(-0.004, 0.098), Vector2(0.004, 0.098), Vector2(0.004, 0.05), Vector2(-0.004, 0.05)]), 20), steel)
	for s: float in [-1.0, 1.0]:
		var a := axle + Vector3(-0.098, s * 0.096, 0.0)
		var b := Vector3(-0.098, 0.42 + s * 0.042, 0.2)
		var n := 13
		for i in n:
			var t := (i + 0.5) / n
			var dir := (b - a).normalized()
			LowPoly.part(arm, LowPoly.box(a.lerp(b, t) + Vector3(0, -0.01 * sin(t * PI), 0), Vector3(0.012 if i % 2 == 0 else 0.018, 0.014, a.distance_to(b) / n * 0.92), Basis.looking_at(dir, Vector3.UP)), dark if i % 2 == 0 else steel)
	# Amortecedor central.
	var low := Vector3(0, 0.44, 0.36)
	var high := Vector3(0, 0.76, 0.24)
	LowPoly.part(parent, LowPoly.lathe(low, high - low, PackedVector2Array([Vector2(0, 0), Vector2(0, 0.03), Vector2(0.05, 0.03), Vector2(0.054, 0.016), Vector2(0.25, 0.016), Vector2(0.254, 0.032), Vector2(0.33, 0.032), Vector2(0.33, 0)]), 12), dark)
	LowPoly.part(parent, LowPoly.coil(low + (high - low) * 0.15, low + (high - low) * 0.78, 0.036, 0.0075, 6.0), spring)


## Radiador atrás da roda da frente: moldura e colmeia.
static func radiator(parent: Node3D, center: Vector3, size: Vector2, frame: Material, core: Material, tilt: float) -> void:
	var b := Basis(Vector3.RIGHT, tilt)
	LowPoly.part(parent, LowPoly.box(center, Vector3(size.x, size.y, 0.03), b), core)
	for k in 9:
		LowPoly.part(parent, LowPoly.box(center + b * Vector3(0, size.y * (k / 8.0 - 0.5) * 0.92, -0.017), Vector3(size.x * 0.94, 0.006, 0.006), b), frame)
	for side: float in [-1.0, 1.0]:
		LowPoly.part(parent, LowPoly.box(center + b * Vector3(side * size.x * 0.5, 0, -0.004), Vector3(0.022, size.y * 1.06, 0.044), b), frame)
