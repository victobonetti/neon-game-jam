class_name WeaponParts
extends RefCounted
## Miudezas que as armas dividem (ADR-85): punho com talas, guarda-mato, parafusos, munição.
## Peças no espaço da arma: origem na mão, −Z para a frente.


## Punho de pistola moldado: curva nas costas, sulcos para os dedos na frente e talas de borracha.
static func grip(parent: Node3D, center: Vector3, tilt: float, body: Material, rubber: Material, screw: Material, height: float = 0.12) -> void:
	var h := height * 0.5
	var b := Basis(Vector3.RIGHT, tilt)
	var outline := PackedVector2Array([Vector2(-0.025, h), Vector2(-0.025, h * 0.72), Vector2(-0.0215, h * 0.55), Vector2(-0.0255, h * 0.35),
			Vector2(-0.022, h * 0.12), Vector2(-0.026, -h * 0.1), Vector2(-0.0225, -h * 0.35), Vector2(-0.0265, -h * 0.6), Vector2(-0.026, -h),
			Vector2(0.027, -h), Vector2(0.0285, -h * 0.55), Vector2(0.024, h * 0.1), Vector2(0.021, h * 0.6), Vector2(0.027, h)])
	LowPoly.part(parent, LowPoly.plate(outline, 0.034, 0.006, Transform3D(b * LowPoly.SIDE, center)), body)
	for side: float in [-1.0, 1.0]:
		var panel := PackedVector2Array([Vector2(-0.016, h * 0.62), Vector2(-0.018, -h * 0.72), Vector2(0.019, -h * 0.78), Vector2(0.018, h * 0.3), Vector2(0.012, h * 0.6)])
		LowPoly.part(parent, LowPoly.plate(panel, 0.005, 0.002, Transform3D(b * LowPoly.SIDE, center + b * Vector3(side * 0.018, 0, 0))), rubber)
		for k in 5:  # estrias da tala
			LowPoly.part(parent, LowPoly.box(center + b * Vector3(side * 0.0208, h * (0.35 - 0.23 * k), 0.0), Vector3(0.0016, 0.003, 0.028), b * Basis(Vector3.RIGHT, 0.35)), body)
		LowPoly.part(parent, LowPoly.bolt(center + b * Vector3(side * 0.0203, h * 0.47, 0.007), b * Vector3(side, 0, 0), 0.0042, 0.0022), screw)


## Guarda-mato em arco e gatilho curvo.
static func trigger(parent: Node3D, guard: Material, steel: Material, front: float = -0.108, back: float = -0.035, top: float = -0.006, drop: float = 0.038) -> void:
	var points := PackedVector3Array([Vector3(0, top, front), Vector3(0, top - drop * 0.6, front - 0.001), Vector3(0, top - drop, front + 0.014),
			Vector3(0, top - drop, back - 0.014), Vector3(0, top - drop * 0.72, back)])
	var radii := PackedVector2Array()
	for i in points.size():
		radii.append(Vector2(0.0032, 0.006))
	LowPoly.part(parent, LowPoly.tube(points, radii, 6, 3.0, Vector3.RIGHT), guard)
	LowPoly.part(parent, LowPoly.tube(PackedVector3Array([Vector3(0, top + 0.002, -0.056), Vector3(0, top - 0.013, -0.053), Vector3(0, top - 0.027, -0.06)]),
			PackedVector2Array([Vector2(0.004, 0.004), Vector2(0.0036, 0.004), Vector2(0.0024, 0.0035)]), 6, 2.6, Vector3.RIGHT), steel)


## Cartucho: estojo de latão com aro e ponta de cobre. `dir` = para onde a bala aponta.
static func cartridge(parent: Node3D, at: Vector3, dir: Vector3, brass: Material, copper: Material, r: float = 0.0055, length: float = 0.04) -> void:
	LowPoly.part(parent, LowPoly.lathe(at, dir, PackedVector2Array([Vector2(0, 0), Vector2(0, r), Vector2(length * 0.05, r), Vector2(length * 0.07, r * 0.82),
			Vector2(length * 0.1, r * 0.95), Vector2(length * 0.6, r * 0.95), Vector2(length * 0.68, r * 0.62), Vector2(length * 0.7, r * 0.62)]), 8), brass)
	LowPoly.part(parent, LowPoly.lathe(at + dir * length * 0.7, dir, PackedVector2Array([Vector2(0, r * 0.58), Vector2(length * 0.14, r * 0.5), Vector2(length * 0.3, 0.0)]), 8), copper)


## Trilho de encaixe (picatinny): dentes ao longo de Z.
static func rail(parent: Node3D, center: Vector3, length: float, width: float, mat: Material, down: bool = false) -> void:
	var dir := -1.0 if down else 1.0
	LowPoly.part(parent, LowPoly.box(center, Vector3(width, 0.004, length)), mat)
	var n := int(length / 0.0105)
	for i in n:
		LowPoly.part(parent, LowPoly.box(center + Vector3(0, dir * 0.0035, (float(i) + 0.5 - n * 0.5) * 0.0105), Vector3(width, 0.0035, 0.0056)), mat)
