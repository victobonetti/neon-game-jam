class_name AkiraKit
extends RefCounted
## A paleta e os adesivos das armas do ADR-142: vermelho-cápsula, metal industrial gasto, borracha e néon.

const INK := Color(0.02, 0.015, 0.03)
const CAPSULE := Color(0.82, 0.045, 0.05)


static func red() -> Material:
	return LowPoly.material(CAPSULE, 0.0, 0.0, LowPoly.Finish.PAINT)


static func dark_red() -> Material:
	return LowPoly.material(CAPSULE.darkened(0.45), 0.0, 0.0, LowPoly.Finish.PAINT)


static func bone() -> Material:
	return LowPoly.material(Color(0.84, 0.81, 0.72), 0.0, 0.0, LowPoly.Finish.PAINT)


static func steel() -> Material:
	return LowPoly.material(Color(0.5, 0.51, 0.56), 0.45)


static func worn() -> Material:
	return LowPoly.material(Color(0.72, 0.7, 0.66), 0.35)


static func rubber() -> Material:
	return LowPoly.material(Color(0.09, 0.085, 0.1), 0.0, 0.0, LowPoly.Finish.RUBBER)


static func yellow() -> Material:
	return LowPoly.material(Color(1.0, 0.76, 0.1), 0.0, 0.0, LowPoly.Finish.PAINT)


static func neon(color: Color, energy: float = 2.6) -> Material:
	return LowPoly.material(color, 0.0, energy)


## Adesivo da pílula: metade vermelha, metade branca, num quadrado de papel. `xf`: X e Y no papel, Z para fora.
static func pill(parent: Node3D, xf: Transform3D, size: float) -> void:
	var paper := LowPoly.material(Color(0.93, 0.91, 0.84), 0.0, 0.0, LowPoly.Finish.CLOTH)
	LowPoly.part(parent, LowPoly.box(xf.origin, Vector3(size, size, size * 0.03), xf.basis), paper)
	var turn := xf.basis * Basis(Vector3.BACK, 0.7)
	for side: float in [-1.0, 1.0]:
		LowPoly.part(parent, LowPoly.box(xf.origin + turn * Vector3(side * size * 0.17, 0, size * 0.03), Vector3(size * 0.34, size * 0.3, size * 0.04), turn), red() if side < 0.0 else rubber())


## Etiqueta de fábrica: papel com linhas de texto.
static func label(parent: Node3D, xf: Transform3D, size: Vector2, lines: int = 3) -> void:
	LowPoly.part(parent, LowPoly.box(xf.origin, Vector3(size.x, size.y, 0.0012), xf.basis), bone())
	for k in lines:
		var w := size.x * (0.78 - 0.2 * (k % 2))
		LowPoly.part(parent, LowPoly.box(xf.origin + xf.basis * Vector3((w - size.x * 0.82) * 0.5, size.y * (0.3 - 0.6 * k / maxf(lines - 1, 1)), 0.0012), Vector3(w, size.y * 0.1, 0.0008), xf.basis), rubber())


## Faixa de perigo: listras amarelas e pretas ao longo de X.
static func hazard(parent: Node3D, xf: Transform3D, size: Vector2, stripes: int = 5) -> void:
	LowPoly.part(parent, LowPoly.box(xf.origin, Vector3(size.x, size.y, 0.0012), xf.basis), yellow())
	for k in stripes:
		var x := size.x * ((k + 0.5) / stripes - 0.5)
		LowPoly.part(parent, LowPoly.box(xf.origin + xf.basis * Vector3(x, 0, 0.001), Vector3(size.x / stripes * 0.45, size.y * 0.98, 0.0012), xf.basis), rubber())


## Cabo solto entre dois pontos, com barriga.
static func cable(parent: Node3D, a: Vector3, b: Vector3, sag: Vector3, radius: float, mat: Material) -> void:
	var points := PackedVector3Array()
	var radii := PackedVector2Array()
	for k in 7:
		var u := k / 6.0
		points.append(a.lerp(b, u) + sag * 4.0 * u * (1.0 - u))
		radii.append(Vector2(radius, radius))
	LowPoly.part(parent, LowPoly.tube(points, radii, 6), mat)
